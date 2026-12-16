#!/bin/bash
# r15 (TEST): r14 + CONFIG_REGULATOR_VIRTUAL_CONSUMER=y; vendor_boot DTB = r12 DTB + test
# consumers on pm8350_s11, pm8350_s12, pm8350c_s1. Probe changes nothing.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
C=$P/config-postmarketos-qcom-sm8350.aarch64
sed -i 's/^# CONFIG_REGULATOR_VIRTUAL_CONSUMER is not set$/CONFIG_REGULATOR_VIRTUAL_CONSUMER=y/' $C
grep -n "REGULATOR_VIRTUAL_CONSUMER" $C
cd $P; sed -i "s/^pkgrel=14$/pkgrel=15/" APKBUILD; grep ^pkgrel APKBUILD
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1
~/code/haydn/pmbootstrap/pmbootstrap.py -y build --force linux-postmarketos-qcom-sm8350 > ~/build-r15.log 2>&1; echo "BUILD EXIT=$?"; tail -1 ~/build-r15.log
REL=15 bash $R/scripts/wsl/wifi-regd-bootimg.sh | tail -1
REL=15 bash $R/scripts/wsl/wifi-regd-modules.sh | tail -1
zcat /tmp/regd-apk/boot/vmlinuz | strings | grep -c regulator-virtual-consumer
# DTB: start from the r12 vendor_boot DTB (r11 DTB + pmr735a_l7 always-on)
python3 - <<'PY'
import struct
b=open('/mnt/c/Users/Arthur/Documents/haydn-pma/images/pmos/vendor_boot-r12.img','rb').read()
rd=struct.unpack_from('<I',b,24)[0]; sz=struct.unpack_from('<I',b,2100)[0]
off=(4096+rd+4095)//4096*4096
open('/tmp/r12.dtb','wb').write(b[off:off+sz])
PY
dtc -q -I dtb -O dts /tmp/r12.dtb > /tmp/r15.dts
python3 - <<'PY'
import re
s=open('/tmp/r15.dts').read()
def ph(name):
    i=s.index('regulator-name = "%s";'%name); blk=s[i:s.index('};',i)]
    return re.search(r'phandle = <(0x[0-9a-f]+)>;',blk).group(1)
add="\n/ {\n"
for n,lab in (("pm8350_s11","s11"),("pm8350_s12","s12"),("pm8350c_s1","c-s1")):
    add+='\tregulator-test-%s {\n\t\tcompatible = "regulator-virtual-consumer";\n\t\tdefault-supply = <%s>;\n\t};\n'%(lab,ph(n))
    print(n, ph(n))
add+="};\n"
open('/tmp/r15.dts','w').write(s+add)
PY
dtc -q -I dts -O dtb -o /tmp/r15.dtb /tmp/r15.dts
dtc -q -I dtb -O dts -s /tmp/r12.dtb > /tmp/a.dts; dtc -q -I dtb -O dts -s /tmp/r15.dtb > /tmp/b.dts; diff /tmp/a.dts /tmp/b.dts || true
python3 $R/scripts/wsl/vb-swap-dtb.py $R/images/pmos/vendor_boot-r12.img /tmp/r15.dtb $R/images/pmos/vendor_boot-r15.img | tail -1
