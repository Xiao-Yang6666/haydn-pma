#!/bin/bash
# r14: patch 0029 enables cold boot calibration (+ fw restart) for the wcn6855 hw2.0 entry,
# as the stock cnss driver does on this WCN6851. Rollback: options ath11k cold_boot_cal=0
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
N=0029-wifi-ath11k-run-cold-boot-calibration-on-WCN6855-hw2.0.patch
bash $R/scripts/wsl/ksrc-prepare.sh >/dev/null
cd /tmp/ksrc-regd
patch -s -p1 < $P/0028-wifi-ath11k-do-not-clip-a-user-set-country-to-the-bo.patch
F=drivers/net/wireless/ath/ath11k/core.c
cp $F /tmp/core.c.orig
python3 - "$F" <<'PY'
import sys,re
p=sys.argv[1]; s=open(p).read()
i=s.index('.name = "wcn6855 hw2.0",'); j=s.index('.name = "wcn6855 hw2.1",')
blk=s[i:j]
assert blk.count('.coldboot_cal_mm = false,')==1 and blk.count('.cbcal_restart_fw = false,')==1
blk=blk.replace('.coldboot_cal_mm = false,', '/* WCN6851 (hw1.x) on SM8350: the vendor cnss driver always\n\t\t * runs a cold boot calibration and restarts the firmware.\n\t\t */\n\t\t.coldboot_cal_mm = true,')
blk=blk.replace('.cbcal_restart_fw = false,', '.cbcal_restart_fw = true,')
open(p,'w').write(s[:i]+blk+s[j:])
PY
{
cat <<'H'
From: haydn bring-up <noreply@localhost>
Subject: [PATCH] wifi: ath11k: run cold boot calibration on WCN6855 hw2.0

The WCN6851 (hw1.x, mapped onto the hw2.0 entry by patch 0009) on SM8350
phones is always cold-boot calibrated by the vendor cnss driver: firmware
is started in calibration mode, COLD_BOOT_CAL_DONE is awaited, the chip is
power cycled and host capability then reports cal_done=1.  Without it,
5 GHz RX runs at VHT MCS 1-2, NSS 1, with 11-20% FCS errors at -40 dBm.

Rollback at runtime: options ath11k cold_boot_cal=0
---
H
diff -u --label a/$F --label b/$F /tmp/core.c.orig $F || true
} > $P/$N
cat $P/$N | sed -n '/^---$/,$p'
cd $P
grep -q "$N" APKBUILD || sed -i "s|^\t0028-wifi-ath11k-do-not-clip-a-user-set-country-to-the-bo.patch$|&\n\t$N|" APKBUILD
grep -n "0028\|0029" APKBUILD | head
sed -i "s/^pkgrel=13$/pkgrel=14/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r14.log 2>&1; echo "BUILD EXIT=$?"; tail -2 ~/build-r14.log
REL=14 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=14 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
