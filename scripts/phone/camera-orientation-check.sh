#!/bin/sh
NODE=$(media-ctl -d /dev/media0 -p 2>/dev/null | awk '/entity [0-9]+: imx355/{f=1} f&&/device node name/{print $NF; exit}')
echo "sensor: $NODE"
v4l2-ctl -d "$NODE" --list-ctrls 2>&1 | grep -iE 'orientation|rotation'
