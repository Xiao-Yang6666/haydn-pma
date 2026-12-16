#!/bin/bash
# r18: patch 0032 adds ath11k param rx_ampdu_max (cap on RX BA window / A-MPDU subframes).
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
N=0032-wifi-ath11k-add-rx_ampdu_max-module-parameter.patch
bash $R/scripts/wsl/ksrc-prepare.sh >/dev/null
cd /tmp/ksrc-regd
for p in 0028 0029 0030 0031; do patch -s -p1 < $(ls $P/$p-*.patch); done
F=drivers/net/wireless/ath/ath11k/mac.c
cp $F /tmp/mac.c.orig
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
a='	ar->hw->max_rx_aggregation_subframes = IEEE80211_MAX_AMPDU_BUF_HE;'
assert s.count(a)==1
s=s.replace(a,'''	ar->hw->max_rx_aggregation_subframes = IEEE80211_MAX_AMPDU_BUF_HE;
	if (ath11k_rx_ampdu_max)
		ar->hw->max_rx_aggregation_subframes =
			min_t(u32, ath11k_rx_ampdu_max, IEEE80211_MAX_AMPDU_BUF_HE);''')
b='static bool ath11k_no_bfee;'
assert s.count(b)==1
s=s.replace(b,'''static uint ath11k_rx_ampdu_max;
module_param_named(rx_ampdu_max, ath11k_rx_ampdu_max, uint, 0444);
MODULE_PARM_DESC(rx_ampdu_max, "Cap on RX A-MPDU subframes / BA window (0 = default)");

'''+b)
assert s.index('static uint ath11k_rx_ampdu_max;') < s.index('if (ath11k_rx_ampdu_max)')
open(p,'w').write(s)
PY
{
cat <<'H'
From: haydn bring-up <noreply@localhost>
Subject: [PATCH] wifi: ath11k: add rx_ampdu_max module parameter

Debug knob: caps hw->max_rx_aggregation_subframes, i.e. the BA window
advertised in ADDBA responses, so peers send shorter A-MPDUs.
---
H
diff -u --label a/$F --label b/$F /tmp/mac.c.orig $F || true
} > $P/$N
sed -n '/^---$/,$p' $P/$N
cd $P
grep -q "$N" APKBUILD || sed -i "s|^\t0031-wifi-ath11k-add-hw_mode_single-module-parameter.patch$|&\n\t$N|" APKBUILD
grep -n "^\s00[23][0-9]" APKBUILD
sed -i "s/^pkgrel=17$/pkgrel=18/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r18.log 2>&1; echo "BUILD EXIT=$?"; tail -1 ~/build-r18.log
REL=18 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=18 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
python3 $R/scripts/wsl/vb-cmdline-add.py $R/images/pmos/vendor_boot-r12.img $R/images/pmos/vendor_boot-r18-ampdu8.img ath11k.rx_ampdu_max=8 | tail -1
