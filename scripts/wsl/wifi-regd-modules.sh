#!/bin/bash
# Pack the kernel modules (REL=pkgrel) (lib/modules/<release>) into images/pmos/modules-r${REL:-10}.tar.gz
set -eu
A=$HOME/.local/var/pmbootstrap/packages/edge/aarch64/linux-postmarketos-qcom-sm8350-7.3.0-r${REL:-10}.apk
O=/mnt/c/Users/Arthur/Documents/haydn-pma/images/pmos/modules-r${REL:-10}.tar.gz
W=/tmp/regd-mods; rm -rf $W; mkdir -p $W
tar xzf "$A" -C $W 2>/dev/null || true
cd $W
M=$(find . -maxdepth 4 -type d -path '*/modules/*' -name '7.3.0*' | head -1)
echo "modules dir in apk: $M"
[ -n "$M" ] || { find . -maxdepth 3 -type d; exit 1; }
echo "kernel release dir: $(basename $M)  ko files: $(find $M -name '*.ko*' | wc -l)"
ls $M | head
tar czf "$O" --owner=0 --group=0 "${M#./}"
ls -l "$O"; sha256sum "$O"
