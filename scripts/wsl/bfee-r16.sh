#!/bin/bash
# r16: patch 0030 adds ath11k module param no_bfee (do not advertise/enable VHT/HE SU+MU beamformee).
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
N=0030-wifi-ath11k-add-no_bfee-module-parameter.patch
bash $R/scripts/wsl/ksrc-prepare.sh >/dev/null
cd /tmp/ksrc-regd
for p in 0028 0029; do patch -s -p1 < $(ls $P/$p-*.patch); done
F=drivers/net/wireless/ath/ath11k/mac.c
cp $F /tmp/mac.c.orig
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
a='static int ath11k_mac_set_txbf_conf(struct ath11k_vif *arvif)\n{'
assert s.count(a)==1
s=s.replace(a,'''static bool ath11k_no_bfee;
module_param_named(no_bfee, ath11k_no_bfee, bool, 0444);
MODULE_PARM_DESC(no_bfee, "Do not advertise or enable SU/MU beamformee");

'''+a)
b='''	u32 vht_cap = ar->pdev->cap.vht_cap;
	u32 vdev_param = WMI_VDEV_PARAM_TXBF;
'''
assert s.count(b)==1
s=s.replace(b,b+'''
	if (ath11k_no_bfee)
		vht_cap &= ~(IEEE80211_VHT_CAP_SU_BEAMFORMEE_CAPABLE |
			     IEEE80211_VHT_CAP_MU_BEAMFORMEE_CAPABLE);
''')
c='''	subfer = !!(*vht_cap & (IEEE80211_VHT_CAP_SU_BEAMFORMER_CAPABLE));
	subfee = !!(*vht_cap & (IEEE80211_VHT_CAP_SU_BEAMFORMEE_CAPABLE));
'''
assert s.count(c)==1
s=s.replace(c,'''	if (ath11k_no_bfee)
		*vht_cap &= ~(IEEE80211_VHT_CAP_SU_BEAMFORMEE_CAPABLE |
			      IEEE80211_VHT_CAP_MU_BEAMFORMEE_CAPABLE);

'''+c)
open(p,'w').write(s)
PY
{
cat <<'H'
From: haydn bring-up <noreply@localhost>
Subject: [PATCH] wifi: ath11k: add no_bfee module parameter

Debug knob: with no_bfee=1 the VHT SU/MU beamformee capabilities are
neither advertised nor enabled in the vdev TXBF parameter, so the AP
does not sound and beamform towards this station.
---
H
diff -u --label a/$F --label b/$F /tmp/mac.c.orig $F || true
} > $P/$N
sed -n '/^---$/,$p' $P/$N
cd $P
grep -q "$N" APKBUILD || sed -i "s|^\t0029-wifi-ath11k-run-cold-boot-calibration-on-WCN6855-hw2.0.patch$|&\n\t$N|" APKBUILD
grep -n "^\s00[23][0-9]" APKBUILD
sed -i "s/^pkgrel=15$/pkgrel=16/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r16.log 2>&1; echo "BUILD EXIT=$?"; tail -1 ~/build-r16.log
REL=16 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=16 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
