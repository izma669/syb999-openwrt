#!/bin/sh
# Audio pipeline: per-input SoX rate -v resample, then amix to one fixed-format FIFO.
# Inputs are raw S16_LE stereo FIFOs.
. /lib/functions.sh

CONF=audio_pipeline
OUT=/tmp/snapfifo_pipeline
PIDFILE=/var/run/audio_pipeline.pid

get_conf() {
	config_load "$CONF"
	config_get_bool ENABLED main enabled 0
	config_get RATE main rate 48000
	config_get_bool NORMALIZE main normalize 0
	config_get_bool OWNTONE_ENABLED main owntone_enabled 1
	config_get OWNTONE_PATH main owntone_path /tmp/snapfifo
	config_get OWNTONE_RATE main owntone_rate 44100
	config_get_bool AIRPLAY_ENABLED main airplay_enabled 0
	config_get AIRPLAY_PATH main airplay_path /tmp/snapfifo_airplay
	config_get AIRPLAY_RATE main airplay_rate 44100
	config_get_bool DLNA_ENABLED main dlna_enabled 0
	config_get DLNA_PATH main dlna_path /tmp/snapfifo_dlna
	config_get DLNA_RATE main dlna_rate 44100
}

build_args() {
	INPUTS=""
	FILTER=""
	N=0
	SOX_PIDS=""
	SINGLE_PATH=""
	SINGLE_RATE=""
	add_input() {
		local name="$1" path="$2" rate="$3" tmp
		[ -n "$path" ] || return 0
		[ -p "$path" ] || [ -e "$path" ] || return 0
		if [ "$N" = "0" ]; then
			SINGLE_PATH="$path"
			SINGLE_RATE="$rate"
		fi
		if [ "$rate" = "$RATE" ]; then
			INPUTS="$INPUTS -f s16le -ar $RATE -ac 2 -i $path"
		else
			tmp="/tmp/ap_${name}.fifo"
			rm -f "$tmp"
			mkfifo "$tmp" 2>/dev/null || return 0
			sox -q -t raw -r "$rate" -e signed-integer -b 16 -c 2 "$path" \
				-t raw -r "$RATE" -e signed-integer -b 16 -c 2 "$tmp" \
				rate -v >>/tmp/audio_pipeline.log 2>&1 &
			SOX_PIDS="$SOX_PIDS $!"
			INPUTS="$INPUTS -f s16le -ar $RATE -ac 2 -i $tmp"
		fi
		FILTER="$FILTER[${N}:a]apad[a${N}];"
		N=$((N + 1))
	}
	[ "$OWNTONE_ENABLED" = "1" ] && add_input owntone "$OWNTONE_PATH" "$OWNTONE_RATE"
	[ "$AIRPLAY_ENABLED" = "1" ] && add_input airplay "$AIRPLAY_PATH" "$AIRPLAY_RATE"
	[ "$DLNA_ENABLED" = "1" ] && add_input dlna "$DLNA_PATH" "$DLNA_RATE"

	[ "$N" -gt 0 ] || return 1
	local mixes=""
	local i=0
	while [ "$i" -lt "$N" ]; do mixes="${mixes}[a${i}]"; i=$((i + 1)); done
	FILTER="${FILTER}${mixes}amix=inputs=${N}:duration=longest:normalize=${NORMALIZE}[out]"
	echo "$SOX_PIDS" > /var/run/audio_pipeline_sox.pids
	return 0
}

start_auto() {
	# Keep the output FIFO open for Snapserver even while SoX restarts.
	( exec 3>"$OUT"; while :; do sleep 3600; done ) &
	echo $! > /var/run/audio_pipeline_holder.pid
	LAST_RATE=""
	SOX_PID=""
	while :; do
		wget -qO /tmp/ap-player.json http://127.0.0.1:3689/api/player 2>/dev/null
		local item track rate
		item=$(/usr/bin/jsonfilter -i /tmp/ap-player.json -e '@.item_id' 2>/dev/null)
		rate=""
		if [ -n "$item" ] && [ "$item" != "0" ]; then
			wget -qO /tmp/ap-queue.json http://127.0.0.1:3689/api/queue 2>/dev/null
			track=$(/usr/bin/jsonfilter -i /tmp/ap-queue.json -e "@.items[@.id=$item].track_id" 2>/dev/null)
			if [ -n "$track" ]; then
				wget -qO /tmp/ap-track.json "http://127.0.0.1:3689/api/library/tracks/$track" 2>/dev/null
				rate=$(/usr/bin/jsonfilter -i /tmp/ap-track.json -e '@.samplerate' 2>/dev/null)
			fi
		fi
		case "$rate" in
			44100|48000|96000) ;;
			*) rate="" ;;
		esac
		if [ -n "$rate" ]; then
			if [ "$rate" != "$LAST_RATE" ] || ! kill -0 "$SOX_PID" 2>/dev/null; then
				[ -n "$SOX_PID" ] && kill "$SOX_PID" 2>/dev/null
				sox -q -t raw -r "$rate" -e signed-integer -b 16 -c 2 "$OWNTONE_PATH" \
					-t raw -r "$RATE" -e signed-integer -b 16 -c 2 "$OUT" \
					rate -v >>/tmp/audio_pipeline.log 2>&1 &
				SOX_PID=$!
				LAST_RATE="$rate"
				logger -t audio_pipeline "auto: $rate -> $RATE (sox pid $SOX_PID)"
			fi
		fi
		sleep 1
	done
}

start() {
	get_conf
	[ "$ENABLED" = "1" ] || return 0
	stop
	rm -f "$OUT"
	[ -p "$OUT" ] || mkfifo "$OUT" 2>/dev/null

	if [ "$OWNTONE_ENABLED" = "1" ] && [ "$AIRPLAY_ENABLED" = "0" ] && 	   [ "$DLNA_ENABLED" = "0" ] && [ "$OWNTONE_PATH" = "/tmp/snapfifo" ]; then
		start_auto
		return
	fi

	# Single Owntone input at a different rate: let SoX write the final FIFO
	# directly, no FFmpeg/amix in the path.
	if [ "$OWNTONE_ENABLED" = "1" ] && [ "$AIRPLAY_ENABLED" = "0" ] && \
	   [ "$DLNA_ENABLED" = "0" ] && [ "$OWNTONE_RATE" != "$RATE" ]; then
		exec sox -q -t raw -r "$OWNTONE_RATE" -e signed-integer -b 16 -c 2 "$OWNTONE_PATH" \
			-t raw -r "$RATE" -e signed-integer -b 16 -c 2 "$OUT" rate -v
	fi

	build_args || {
		logger -t audio_pipeline "no enabled input FIFO"
		return 1
	}
	if [ "$N" = "1" ] && [ "$SINGLE_RATE" = "$RATE" ]; then
		exec cat "$SINGLE_PATH" > "$OUT"
	fi

	ffmpeg -nostdin -y -hide_banner -loglevel warning \
		$INPUTS \
		-filter_complex "$FILTER" \
		-map "[out]" -f s16le -ar "$RATE" -ac 2 "$OUT" \
		>>/tmp/audio_pipeline.log 2>&1
	stop
	logger -t audio_pipeline "stopped"
}

stop() {
	[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
	[ -f /var/run/audio_pipeline_sox.pids ] && \
		for p in $(cat /var/run/audio_pipeline_sox.pids); do kill "$p" 2>/dev/null; done
	rm -f "$PIDFILE" /var/run/audio_pipeline_sox.pids
	[ -f /var/run/audio_pipeline_holder.pid ] && kill "$(cat /var/run/audio_pipeline_holder.pid)" 2>/dev/null
	rm -f /var/run/audio_pipeline_holder.pid
	pkill -9 -f 'ffmpeg .*snapfifo_pipeline' 2>/dev/null
	pkill -9 -f 'sox .*ap_.*fifo' 2>/dev/null
}

apply_snapserver() {
	# Switch Snapserver to the single pipeline stream.
	[ -f /etc/snapserver.conf.pre-pipeline ] || \
		cp -f /etc/snapserver.conf /etc/snapserver.conf.pre-pipeline
	cat > /etc/snapserver.conf <<EOF
[server]
host = 0.0.0.0
port = 1704

[http]
enabled = true
port = 1780
doc_root = /usr/share/snapserver/snapweb/

[stream]
source = pipe://${OUT}?name=default&sampleformat=${RATE}:16:2&codec=pcm
codec = pcm
buffer = 1000

[logging]
filter = *:info
EOF
}

switch_groups() {
	sleep 2
	wget -qO /tmp/ap-status.json --post-data='{"id":1,"jsonrpc":"2.0","method":"Server.GetStatus"}' http://127.0.0.1:1780/jsonrpc 2>/dev/null
	for gid in $(/usr/bin/jsonfilter -i /tmp/ap-status.json -e '@.result.server.groups[*].id' 2>/dev/null); do
		wget -qO /dev/null --post-data="{\"id\":1,\"jsonrpc\":\"2.0\",\"method\":\"Group.SetStream\",\"params\":{\"id\":\"$gid\",\"stream_id\":\"default\"}}" http://127.0.0.1:1780/jsonrpc 2>/dev/null
	done
}

restore_snapserver() {
	[ -f /etc/snapserver.conf.pre-pipeline ] && \
		cp -f /etc/snapserver.conf.pre-pipeline /etc/snapserver.conf
	/etc/init.d/snapserver restart >/dev/null 2>&1
}

case "$1" in
	start) start ;;
	stop) stop ;;
	apply)
		get_conf
		if [ "$ENABLED" = "1" ]; then
			# The rate router also reads /tmp/snapfifo; it must not compete
			# with the pipeline for the same source.
			/etc/init.d/snapfifo-router stop >/dev/null 2>&1
			/etc/init.d/snapfifo-router disable >/dev/null 2>&1
			/etc/init.d/snapserver stop >/dev/null 2>&1
			apply_snapserver
			/etc/init.d/audio_pipeline restart >/dev/null 2>&1
			sleep 1
			/etc/init.d/snapserver start >/dev/null 2>&1
			switch_groups
		else
			stop
			restore_snapserver
		fi
		;;
	*) echo "usage: $0 start|stop|apply" >&2; exit 1 ;;
esac
