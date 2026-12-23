#!/bin/sh
# Start the modem remoteproc if it is not running yet.
sleep 2
for d in /sys/class/remoteproc/remoteproc*; do
	if [ "$(cat "$d/name")" = modem ]; then
		[ "$(cat "$d/state")" = running ] || echo start > "$d/state"
	fi
done
