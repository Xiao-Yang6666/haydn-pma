#!/bin/bash
# r13: CONFIG_REGULATOR_VIRTUAL_CONSUMER=y + a test consumer on pm8350_s12 (WCN rfa 1.3 V).
# Probe changes nothing; voltage only moves when min/max are written in sysfs.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
bash $R/scripts/wsl/kcfg-delta.sh REGULATOR_VIRTUAL_CONSUMER
cd $P
python3 - <<'PY'
p="sm8350-xiaomi-haydn.dts"; s=open(p).read()
if "regulator-test-s12" not in s:
    anchor="/delete-node/ &xbl_aop_mem;"
    assert s.count(anchor)==1
    node='''/ {
	/*
	 * TEST ONLY: sysfs knob for pm8350_s12 (WCN6855 rfa 1.3 V input) to
	 * test RF rail headroom at runtime.  Does nothing until min/max are
	 * written; capped by the rail's own 1224..1360 mV constraints.
	 */
	regulator-test-s12 {
		compatible = "regulator-virtual-consumer";
		default-supply = <&pm8350_s12>;
	};
};

'''
    s=s.replace(anchor, node+anchor); open(p,"w").write(s)
PY
grep -n -B3 "regulator-name = \"pm8350_s12\"" sm8350-xiaomi-haydn.dts | head -5
sed -i "s/^pkgrel=12$/pkgrel=13/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r13.log 2>&1; echo "BUILD EXIT=$?"; tail -2 ~/build-r13.log
REL=13 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=13 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
zcat /tmp/regd-apk/boot/vmlinuz 2>/dev/null | strings | grep -c regulator-virtual-consumer || true
