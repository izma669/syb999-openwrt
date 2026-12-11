#!/bin/sh
# Snapcast stream switch by source sample rate
rate="$1"
case "$rate" in
	44100) stream="camilla44" ;;
	48000) stream="camilla48" ;;
	96000) stream="camilla96" ;;
	*) exit 0 ;;
esac
status="/tmp/snap-status.json"
wget -qO "$status" --post-data='{"id":1,"jsonrpc":"2.0","method":"Server.GetStatus"}' http://127.0.0.1:1780/jsonrpc 2>/dev/null || exit 1
for gid in $(/usr/bin/jsonfilter -i "$status" -e '@.result.server.groups[*].id' 2>/dev/null); do
	body="{\"id\":1,\"jsonrpc\":\"2.0\",\"method\":\"Group.SetStream\",\"params\":{\"id\":\"$gid\",\"stream_id\":\"$stream\"}}"
	wget -qO /dev/null --post-data="$body" http://127.0.0.1:1780/jsonrpc 2>/dev/null
done
exit 0
