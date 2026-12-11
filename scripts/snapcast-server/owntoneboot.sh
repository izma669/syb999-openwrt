#!/bin/sh
i=0
while [ $i -lt 20 ]; do
	  sh /usr/bin/owntone-select-fifo.sh
  S=$(curl -s http://127.0.0.1:3689/api/player | sed -n 's/.*"state": "\([a-z]*\)".*/\1/p')
  if [ "$S" != "play" ]; then
    { printf 'clear\n'; printf 'add "file:"\n'; printf 'random 1\n'; printf 'repeat 1\n'; printf 'play\n'; } | nc 127.0.0.1 6600 >/dev/null 2>&1
  fi
  i=$((i+1))
  sleep 15
done
