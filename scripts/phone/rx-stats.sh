#!/bin/sh
# Root. rx-stats.sh reset|show — ath11k per-station RX histogram, as a delta since "reset".
F=$(ls /sys/kernel/debug/ieee80211/phy0/netdev:wlp1s0/stations/*/rx_stats 2>/dev/null | head -1)
[ -n "$F" ] || { echo "no rx_stats (enable ext_rx_stats and reconnect)"; exit 1; }
raw() { awk '/FCS ok/{ok=$NF} /FCS error/{er=$NF}
  /^MCS\(0-11\)/{sub(/MCS\(12\):/,"",$3); m=""; for(i=3;i<=14;i++) m=m" "$i}
  /^NSS\(1-8\)/{sub(/NSS\(1-8\):/,"",$1); n1=$1; n2=$2}
  END{print ok, er, n1, n2 m}' "$F"; }
if [ "$1" = reset ]; then raw > /tmp/rxs0; exit 0; fi
raw > /tmp/rxs1
paste -d' ' /tmp/rxs0 /tmp/rxs1 | awk '{n=NF/2; for(i=1;i<=n;i++) d[i]=$(i+n)-$i
  t=d[1]+d[2]; m=""; for(i=5;i<=n;i++) m=m" "d[i]
  printf "FCS err %.1f%% (%d/%d)  NSS1/2 %d/%d  MCS0-11:%s\n", t?100*d[2]/t:0, d[2], t, d[3], d[4], m}'
iw dev wlp1s0 station dump | grep -E "signal:" | head -1 | tr -s "\t " " "
