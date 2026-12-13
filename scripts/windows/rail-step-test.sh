#!/bin/bash
# RAIL=s11|s12|c-s1 (default s12). For each level: set rail, reset RX stats, push 200 MiB, record result.
H=${H:-192.168.1.25}
SSH="/c/Windows/System32/OpenSSH/ssh.exe -o BatchMode=yes -o ConnectTimeout=5 user@$H"
SEND="C:/Users/Arthur/AppData/Local/Temp/claude/s/442432767874/scratchpad/tcpsend.ps1"
RAIL=${RAIL:-s12}
for v in "$@"; do
  echo "=== $RAIL -> $v"
  $SSH "sudo sh /tmp/rail.sh $RAIL $v" || { echo "PHONE LOST setting $v"; exit 1; }
  sleep 5
  $SSH 'sudo sh /tmp/rx-stats.sh reset' || { echo "PHONE LOST after $v"; exit 1; }
  ($SSH 'sudo sh /tmp/wifi-rx-sink.sh' > /tmp/sink.out 2>&1 &); sleep 3
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$SEND" -Ip $H -MB 200 2>&1 | tail -1
  $SSH "sudo pkill -f '[n]c -l -p 5201'; sudo sh /tmp/rx-stats.sh show; sudo sh /tmp/rail.sh $RAIL status" || { echo "PHONE LOST during $v"; exit 1; }
  grep cpu0 /tmp/sink.out
done
