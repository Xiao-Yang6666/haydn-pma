#!/bin/bash
# r17: patch 0031 adds ath11k param hw_mode_single (SINGLE instead of DBS); drop VIRTUAL_CONSUMER.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
N=0031-wifi-ath11k-add-hw_mode_single-module-parameter.patch
C=$P/config-postmarketos-qcom-sm8350.aarch64
sed -i 's/^CONFIG_REGULATOR_VIRTUAL_CONSUMER=y$/# CONFIG_REGULATOR_VIRTUAL_CONSUMER is not set/' $C
bash $R/scripts/wsl/ksrc-prepare.sh >/dev/null
cd /tmp/ksrc-regd
for p in 0028 0029 0030; do patch -s -p1 < $(ls $P/$p-*.patch); done
F=drivers/net/wireless/ath/ath11k/core.c
cp $F /tmp/core.c.orig
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
a='''	/* put hardware to DBS mode */
	if (ab->hw_params.single_pdev_only && ab->hw_params.num_rxdma_per_pdev > 1) {
		ret = ath11k_wmi_set_hw_mode(ab, WMI_HOST_HW_MODE_DBS);'''
assert s.count(a)==1
s=s.replace(a,'''	/* put hardware to DBS mode (or single MAC mode if requested) */
	if (ab->hw_params.single_pdev_only && ab->hw_params.num_rxdma_per_pdev > 1) {
		ret = ath11k_wmi_set_hw_mode(ab, ath11k_hw_mode_single ?
					     WMI_HOST_HW_MODE_SINGLE :
					     WMI_HOST_HW_MODE_DBS);''')
b='module_param_named(ftm_mode, ath11k_ftm_mode, bool, 0444);'
assert s.count(b)==1
s=s.replace(b,b+'''

static bool ath11k_hw_mode_single;
module_param_named(hw_mode_single, ath11k_hw_mode_single, bool, 0444);
MODULE_PARM_DESC(hw_mode_single, "Use single MAC hw mode instead of DBS on single-pdev chips");''')
open(p,'w').write(s)
PY
python3 - "$F" <<'PY'
import sys
s=open(sys.argv[1]).read()
# param must be declared before use in ath11k_core_start
assert s.index('static bool ath11k_hw_mode_single;') < s.index('ath11k_hw_mode_single ?')
PY
{
cat <<'H'
From: haydn bring-up <noreply@localhost>
Subject: [PATCH] wifi: ath11k: add hw_mode_single module parameter

Debug knob: with hw_mode_single=1, single-pdev chips with two rxdma rings
(QCA6390/WCN6855) are put into WMI_HOST_HW_MODE_SINGLE instead of DBS,
as the vendor host driver does by default.
---
H
diff -u --label a/$F --label b/$F /tmp/core.c.orig $F || true
} > $P/$N
sed -n '/^---$/,$p' $P/$N
cd $P
grep -q "$N" APKBUILD || sed -i "s|^\t0030-wifi-ath11k-add-no_bfee-module-parameter.patch$|&\n\t$N|" APKBUILD
grep -n "^\s00[23][0-9]" APKBUILD
sed -i "s/^pkgrel=16$/pkgrel=17/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r17.log 2>&1; echo "BUILD EXIT=$?"; tail -1 ~/build-r17.log
REL=17 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=17 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
