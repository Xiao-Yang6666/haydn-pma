#!/bin/bash
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
W=/tmp/regd-apk   # extracted r12 apk from wifi-regd-bootimg.sh (REL=12)
D=$(find $W -name 'sm8350-xiaomi-haydn.dtb' | head -1); echo "dtb: $D"
command -v dtc >/dev/null && dtc -I dtb -O dts "$D" 2>/dev/null | grep -B3 -A6 'pmr735a_l7"' | grep -E "name|always|mode" || true
python3 $R/scripts/wsl/vb-swap-dtb.py $R/images/pmos/vendor_boot-cur-r11.img "$D" $R/images/pmos/vendor_boot-r12.img
sha256sum $R/images/pmos/vendor_boot-r12.img
