#!/bin/bash
# Minimal r12 DTB: the DTB currently booted + always-on/HPM on pmr735a_l7 only.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
dtc -q -I dtb -O dts /tmp/old.dtb > /tmp/min.dts
python3 - <<'PY'
s=open('/tmp/min.dts').read()
k='regulator-name = "pmr735a_l7";'
assert s.count(k)==1
s=s.replace(k, k+'\n\t\t\t\t\tregulator-always-on;\n\t\t\t\t\tregulator-initial-mode = <0x03>;')
open('/tmp/min.dts','w').write(s)
PY
dtc -q -I dts -O dtb -o /tmp/min.dtb /tmp/min.dts
dtc -q -I dtb -O dts -s /tmp/min.dtb > /tmp/min-s.dts
diff /tmp/old.dts /tmp/min-s.dts || true
python3 $R/scripts/wsl/vb-swap-dtb.py $R/images/pmos/vendor_boot-cur-r11.img /tmp/min.dtb $R/images/pmos/vendor_boot-r12.img | tail -1
sha256sum $R/images/pmos/vendor_boot-r12.img
