#!/bin/sh
# Root. Installs wifi-cbcal-guard: if Wi-Fi is not connected 180 s after boot and
# cold boot calibration is still enabled, disable it (modprobe option) and reboot once.
set -e
mkdir -p /usr/local/sbin
cat > /usr/local/sbin/wifi-cbcal-guard <<'G'
#!/bin/sh
sleep 180
C=/etc/modprobe.d/ath11k-nocal.conf
[ -f $C ] && exit 0
iw dev wlp1s0 link 2>/dev/null | grep -q "Connected to" && exit 0
echo "options ath11k cold_boot_cal=0" > $C
logger -t wifi-cbcal-guard "Wi-Fi down 180 s after boot: disabled cold_boot_cal, rebooting"
dmesg | grep -i ath11k > /var/log/wifi-cbcal-guard.dmesg 2>&1 || true
sync; reboot
G
chmod 755 /usr/local/sbin/wifi-cbcal-guard
cat > /etc/systemd/system/wifi-cbcal-guard.service <<'U'
[Unit]
Description=Fall back to no ath11k cold boot calibration if Wi-Fi does not come up
After=NetworkManager.service

[Service]
Type=simple
ExecStart=/usr/local/sbin/wifi-cbcal-guard

[Install]
WantedBy=multi-user.target
U
mkdir -p /usr/local/sbin
systemctl daemon-reload; systemctl enable wifi-cbcal-guard.service
echo guard installed
