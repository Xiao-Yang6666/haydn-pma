#!/bin/sh
# Root. rail.sh <s11|s12|c-s1> <microvolts>|status  — request a WCN supply rail via its test consumer.
# Limits = mainline min .. stock cnss vote.
case "$1" in
  s11)  N=pm8350_s11; LO=752000;  HI=1012000 ;;
  s12)  N=pm8350_s12; LO=1224000; HI=1350000 ;;
  c-s1) N=pm8350c_s1; LO=1808000; HI=1904000 ;;
  *) echo "usage: rail.sh s11|s12|c-s1 uV|status"; exit 1 ;;
esac
D=/sys/devices/platform/regulator-test-$1; [ -d $D ] || { echo "no test consumer for $1"; exit 1; }
R=$(for r in /sys/class/regulator/regulator.*; do [ "$(cat $r/name)" = $N ] && echo $r; done)
if [ "$2" != status ]; then
  v=$2; [ "$v" -ge $LO ] && [ "$v" -le $HI ] || { echo "refusing $v for $N ($LO..$HI)"; exit 1; }
  echo $HI > $D/max_microvolts; echo "$v" > $D/min_microvolts
fi
echo "$N: request $(cat $D/min_microvolts)..$(cat $D/max_microvolts)  rail now $(cat $R/microvolts) uV"
