#!/bin/bash
# Drop debug patches 0030-0032 and the pmr735a_l7 test hunk; pkgrel 19; build.
set -eu
P=~/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
cd $P
for n in 0030 0031 0032; do
  f=$(ls $n-*.patch); sed -i "/^\t$f$/d" APKBUILD; rm -f "$f"; echo "dropped $f"
done
python3 - sm8350-xiaomi-haydn.dts <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
c='''		/*
		 * WLAN antenna switch: the vendor DT uses this as
		 * wlan-ant-switch-supply (fixed 2.8 V) and cnss enables it with
		 * the other WCN rails.  Nothing in mainline consumes it, so keep
		 * it on; without it 5 GHz RX runs at MCS 0-2 with ~11% FCS errors.
		 */
'''
m='''			regulator-max-microvolt = <2800000>;
			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
			regulator-always-on;
		};'''
assert s.count(c)==1 and s.count(m)==1
s=s.replace(c,'').replace(m,'''			regulator-max-microvolt = <2800000>;
		};''')
open(p,'w').write(s); print('l7 hunk reverted')
PY
sed -i 's/^pkgrel=.*/pkgrel=19/' APKBUILD
grep -n "^pkgrel\|^\t00[23][0-9]" APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
git diff --stat
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r19.log 2>&1; echo "BUILD EXIT=$?"; tail -1 ~/build-r19.log
R=/mnt/c/Users/Arthur/Documents/haydn-pma
REL=19 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=19 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
