#!/bin/bash
# vendor_boot r13: current (r11) DTB + pmr735a_l7 always-on + virtual consumer on pm8350_s12.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
python3 - <<'PY'
import struct
b=open('/mnt/c/Users/Arthur/Documents/haydn-pma/images/pmos/vendor_boot-cur-r11.img','rb').read()
rd=struct.unpack_from('<I',b,24)[0]; sz=struct.unpack_from('<I',b,2100)[0]
off=(4096+rd+4095)//4096*4096
open('/tmp/old.dtb','wb').write(b[off:off+sz])
PY
dtc -q -I dtb -O dts /tmp/old.dtb > /tmp/r13.dts
python3 - <<'PY'
import re
s=open('/tmp/r13.dts').read()
k='regulator-name = "pmr735a_l7";'
assert s.count(k)==1
s=s.replace(k, k+'\n\t\t\t\t\tregulator-always-on;\n\t\t\t\t\tregulator-initial-mode = <0x03>;')
# phandle of pm8350_s12
i=s.index('regulator-name = "pm8350_s12";')
blk=s[i:s.index('};',i)]
ph=re.search(r'phandle = <(0x[0-9a-f]+)>;', blk).group(1)
print("pm8350_s12 phandle", ph)
s += "\n/ {\n\tregulator-test-s12 {\n\t\tcompatible = \"regulator-virtual-consumer\";\n\t\tdefault-supply = <%s>;\n\t};\n};\n" % ph
open('/tmp/r13.dts','w').write(s)
PY
dtc -q -I dts -O dtb -o /tmp/r13.dtb /tmp/r13.dts
dtc -q -I dtb -O dts -s /tmp/old.dtb > /tmp/old-s.dts
dtc -q -I dtb -O dts -s /tmp/r13.dtb > /tmp/r13-s.dts
diff /tmp/old-s.dts /tmp/r13-s.dts || true
python3 $R/scripts/wsl/vb-swap-dtb.py $R/images/pmos/vendor_boot-cur-r11.img /tmp/r13.dtb $R/images/pmos/vendor_boot-r13.img | tail -1
sha256sum $R/images/pmos/vendor_boot-r13.img
