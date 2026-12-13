#!/bin/bash
# Build images/pmos/boot-r${REL:-10}.img (kernel-only boot v3) from a kernel apk (REL=pkgrel, default 10).
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
A=$(ls ~/.local/var/pmbootstrap/packages/edge/aarch64/linux-postmarketos-qcom-sm8350-7.3.0-r${REL:-10}.apk)
W=/tmp/regd-apk; rm -rf $W; mkdir -p $W
tar xzf "$A" -C $W 2>/dev/null || true
ls -l $W/boot/
K=$W/boot/vmlinuz; [ -e $K ] || K=$(ls $W/boot/vmlinuz* | head -1)
# boot v3 wants gzip; vmlinuz from pmOS may be raw Image
if [ "$(head -c2 $K | xxd -p)" != "1f8b" ]; then gzip -9 -n -c $K > $W/Image.gz; K=$W/Image.gz; fi
(zcat $K | strings | grep -m1 "Linux version") || true
python3 $R/scripts/wsl/mk-boot-v3.py $R/images/pmos/boot-new.img $K $R/images/pmos/boot-r${REL:-10}.img
sha256sum $R/images/pmos/boot-r${REL:-10}.img
