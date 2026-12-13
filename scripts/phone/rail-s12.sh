#!/bin/sh
# Root. rail-s12.sh <microvolts>|status — request pm8350_s12 via the test consumer.
# Capped to 1224000..1350000 here (rail constraint max is 1360000).
D=$(ls -d /sys/devices/platform/regulator-test-s12 2>/dev/null) || { echo "no test consumer"; exit 1; }
R=$(for r in /sys/class/regulator/regulator.*; do [ "$(cat $r/name)" = pm8350_s12 ] && echo $r; done)
if [ "$1" != status ]; then
  v=$1
  [ "$v" -ge 1224000 ] && [ "$v" -le 1350000 ] || { echo "refusing $v"; exit 1; }
  echo 1360000 > $D/max_microvolts
  echo "$v" > $D/min_microvolts
fi
echo "request min=$(cat $D/min_microvolts) max=$(cat $D/max_microvolts)  rail now $(cat $R/microvolts) uV"
