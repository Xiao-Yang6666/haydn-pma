#!/bin/sh
# Run as root on the phone: persist regulatory country + Wi-Fi power save off,
# and fix ownership/permissions of the ath11k firmware tree.
set -e
cat > /etc/systemd/system/wifi-regdom.service <<'U'
[Unit]
Description=Set Wi-Fi regulatory country (FR) before NetworkManager
BindsTo=sys-subsystem-net-devices-wlp1s0.device
After=sys-subsystem-net-devices-wlp1s0.device
Before=NetworkManager.service

[Service]
Type=oneshot
ExecStart=/usr/sbin/iw reg set FR
RemainAfterExit=yes

[Install]
WantedBy=sys-subsystem-net-devices-wlp1s0.device
U
mkdir -p /etc/NetworkManager/conf.d
printf '[connection]\n# 2 = disable Wi-Fi power save (ath11k PS adds 50-300 ms latency)\nwifi.powersave = 2\n' > /etc/NetworkManager/conf.d/wifi-powersave-off.conf
systemctl daemon-reload
systemctl enable wifi-regdom.service
F=/lib/firmware/ath11k
chown -R root:root $F
find $F -type d -exec chmod 755 {} +
find $F -type f -exec chmod 644 {} +
ls -ld $F $F/WCN6855 $F/WCN6855/hw2.0
