#!/bin/bash
# Run from the Mac every few minutes.  Once the phone answers on USB networking,
# apply the r2 UCM once (with automatic rollback to r1) and log the result.
R=/mnt/c/Users/Arthur/Documents/haydn-pma
LOG=$R/logs/ucm-r2-apply.log
DONE=$R/logs/ucm-r2-apply.done
[ -e "$DONE" ] && exit 0
timeout 4 bash -c '</dev/tcp/172.16.42.1/22' 2>/dev/null || exit 0
mkdir -p "$R/logs"
{
	echo "=== $(date)"
	P=/home/arthur/.local/var/pmbootstrap/packages/edge/aarch64
	/home/arthur/phone.sh put "$P/alsa-ucm-conf-xiaomi-haydn-1-r2.apk" /tmp/ucm-r2.apk &&
	/home/arthur/phone.sh put "$P/alsa-ucm-conf-xiaomi-haydn-1-r1.apk" /tmp/ucm-r1.apk &&
	tr -d '\r' < "$R/scripts/phone/ucm-r2-apply.sh" > /tmp/ucm-r2-apply.sh &&
	/home/arthur/phone.sh run /tmp/ucm-r2-apply.sh
	echo "=== exit $?"
} > "$LOG" 2>&1
grep -qE '== r2 OK|rolling back' "$LOG" && date > "$DONE"
