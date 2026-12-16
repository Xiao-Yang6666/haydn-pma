#!/bin/bash
cd ~/code/haydn/haydn-pmos/dump/firmware
mkdir -p /tmp/vf
m=$(tar tzf vendor-etc.tar.gz 2>/dev/null | grep -E "wifi/WCNSS_qcom_cfg.ini$" | head -1)
echo "member: $m"
tar xzf vendor-etc.tar.gz -C /tmp/vf "$m"
f=$(find /tmp/vf -path "*etc/wifi/WCNSS_qcom_cfg.ini" | head -1); ls -l "$f"
cp "$f" /mnt/c/Users/Arthur/AppData/Local/Temp/claude/s/442432767874/scratchpad/WCNSS_qcom_cfg.ini
grep -vE "^\s*#|^\s*$" "$f" | grep -iE "chain|2x2|nss|ldpc|stbc|txbf|bf|vht|rx|ant|cal|dbs|band" | head -60
