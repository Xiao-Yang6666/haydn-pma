#!/bin/sh
# Read-only Wi-Fi link-rate diagnostic for haydn (ath11k / WCN6851).
IW=$(command -v iw)
echo "=== kernel"; uname -r
echo "=== nmcli"; nmcli -f GENERAL.STATE,GENERAL.CONNECTION device show wlp1s0 2>&1 | head -3
nmcli -f IN-USE,SSID,BSSID,CHAN,RATE,SIGNAL,SECURITY device wifi list 2>&1 | grep -E '^\*|IN-USE'
echo "=== iw present: ${IW:-no}"
if [ -n "$IW" ]; then
  echo "=== iw link"; iw dev wlp1s0 link
  echo "=== iw station"; iw dev wlp1s0 station dump | grep -E 'signal|bitrate|tx retries|tx failed|expected'
  echo "=== power save"; iw dev wlp1s0 get power_save
  echo "=== reg"; iw reg get | head -20
  echo "=== phy caps (HT/VHT/HE)"; iw phy phy0 info | grep -E 'Capabilities|HT20/HT40|VHT|HE Iftypes|MCS|Band|Max RX|short GI|80 MHz|160' | head -60
  echo "=== interface"; iw dev wlp1s0 info
fi
echo "=== sysfs rate"; cat /sys/class/net/wlp1s0/speed 2>&1
echo "=== ath11k module params"; for p in /sys/module/ath11k*/parameters/*; do echo "$p=$(cat $p 2>/dev/null)"; done
echo "=== pcie link"; for d in /sys/bus/pci/devices/0000:01:00.0; do cat $d/current_link_speed $d/current_link_width $d/max_link_speed 2>&1; done
echo "=== debugfs"; mount | grep -q debugfs || mount -t debugfs none /sys/kernel/debug
D=$(ls -d /sys/kernel/debug/ath11k/*/ 2>/dev/null | head -1); echo "$D"; ls "$D" 2>&1
[ -d "$D" ] && cat "$D/soc_dp_stats" 2>/dev/null | head -30
for s in /sys/kernel/debug/ieee80211/phy0/netdev:wlp1s0/stations/*/; do
  echo "--- station $s"; ls $s
  cat $s/rx_stats 2>/dev/null | head -60
  cat $s/ht_capa $s/vht_capa $s/he_capa 2>/dev/null | head -40
done
echo "=== dmesg ath11k (last 40)"; dmesg | grep -iE 'ath11k|wlp1s0|cfg80211|regdom' | tail -40
echo "=== bss info"; [ -n "$IW" ] && iw dev wlp1s0 scan dump 2>/dev/null | awk '/^BSS/{p=0} /associated/{p=1} p' | grep -E 'BSS|freq|signal|HT operation|VHT operation|HE|channel width|secondary|primary channel|\* STA channel width' | head -30
echo "=== regulators"; for r in /sys/class/regulator/*; do n=$(cat $r/name 2>/dev/null); case "$n" in *s11*|*s12*|*s2*|*wlan*|*wcn*|*l2*) echo "$n $(cat $r/microvolts 2>/dev/null) $(cat $r/state 2>/dev/null)";; esac; done
