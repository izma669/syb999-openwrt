#!/bin/sh
# Audio pipeline: per-input SoXR resample, then amix to one fixed-format FIFO.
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
	add_input() {
		local name="$1" path="$2" rate="$3"
		[ -n "$path" ] || return 0
		[ -p "$path" ] || [ -e "$path" ] || return 0
		INPUTS="$INPUTS -f s16le -ar $rate -ac 2 -i $path"
		FILTER="$FILTER[${N}:a]aresample=${RATE},apad[a${N}];"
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
	return 0
}

start() {
	get_conf
	[ "$ENABLED" = "1" ] || return 0
	build_args || {
		logger -t audio_pipeline "no enabled input FIFO"
		return 1
	}
	stop
	rm -f "$OUT"
	# Create output FIFO; Snapserver may create it too.
	[ -p "$OUT" ] || mkfifo "$OUT" 2>/dev/null

	ffmpeg -nostdin -y -hide_banner -loglevel warning \
		$INPUTS \
		-filter_complex "$FILTER" \
		-map "[out]" -f s16le -ar "$RATE" -ac 2 "$OUT" \
		>>/tmp/audio_pipeline.log 2>&1
	logger -t audio_pipeline "stopped"
}

stop() {
	[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
	rm -f "$PIDFILE"
	# Also stop an orphan from a previous run.
	pgrep -f 'audio_pipeline|snapfifo_pipeline' >/dev/null 2>&1 && \
		pkill -f 'ffmpeg .*snapfifo_pipeline' 2>/dev/null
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
	/etc/init.d/snapserver restart >/dev/null 2>&1
	sleep 2
	# Point every existing group at the single pipeline stream.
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
	apply) get_conf; if [ "$ENABLED" = "1" ]; then apply_snapserver; /etc/init.d/audio_pipeline restart >/dev/null 2>&1; else stop; restore_snapserver; fi ;;
	*) echo "usage: $0 start|stop|apply" >&2; exit 1 ;;
esac
