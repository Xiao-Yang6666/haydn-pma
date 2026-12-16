#!/bin/bash
# r12: keep pmr735a_l7 (WLAN antenna switch, stock wlan-ant-switch-supply, fixed 2.8 V) on.
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
cd $P
python3 - <<'PY'
p="sm8350-xiaomi-haydn.dts"
s=open(p).read()
old='''		pmr735a_l7: ldo7 {
			regulator-name = "pmr735a_l7";
			regulator-min-microvolt = <2800000>;
			regulator-max-microvolt = <2800000>;
		};'''
new='''		/*
		 * WLAN antenna switch: the vendor DT uses this as
		 * wlan-ant-switch-supply (fixed 2.8 V) and cnss enables it with
		 * the other WCN rails.  Nothing in mainline consumes it, so keep
		 * it on; without it 5 GHz RX runs at MCS 0-2 with ~11% FCS errors.
		 */
		pmr735a_l7: ldo7 {
			regulator-name = "pmr735a_l7";
			regulator-min-microvolt = <2800000>;
			regulator-max-microvolt = <2800000>;
			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
			regulator-always-on;
		};'''
assert s.count(old)==1
open(p,"w").write(s.replace(old,new))
PY
grep -q RPMH_REGULATOR_MODE_HPM sm8350-xiaomi-haydn.dts && grep -q "qcom,rpmh-regulator.h" sm8350-xiaomi-haydn.dts && echo "header ok"
sed -i "s/^pkgrel=11$/pkgrel=12/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r12.log 2>&1; echo "BUILD EXIT=$?"; tail -2 ~/build-r12.log
REL=12 bash /mnt/c/Users/Arthur/Documents/haydn-pma/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=12 bash /mnt/c/Users/Arthur/Documents/haydn-pma/scripts/wsl/wifi-regd-modules.sh | tail -1
