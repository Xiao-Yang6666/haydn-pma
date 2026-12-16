#!/bin/bash
# Package a linux-next build for the phone:
#   images/pmos/boot-r<REL>.img          kernel-only boot v3 (header from boot-new.img)
#   images/pmos/modules-r<REL>.tar.gz    usr/lib/modules/<release>
#   images/pmos/vendor_boot-r<REL>.img   r20 vendor_boot with the new DTB swapped in
# Usage: REL=next1 bash scripts/wsl/next-images.sh
set -euo pipefail
R=/mnt/c/Users/Arthur/Documents/haydn-pma
K=${KERNEL_TREE:-$HOME/code/haydn/linux-next}
REL=${REL:?set REL, e.g. REL=next1}
VB_SRC=${VB_SRC:-$R/images/pmos/vendor_boot-r20-camrot.img}
O=$R/images/pmos

cd "$K"
V=$(make -s ARCH=arm64 LLVM=1 kernelrelease)
echo "== kernel release $V"
(zcat arch/arm64/boot/Image.gz | strings | grep -m1 "Linux version") || true

echo "== boot.img"
python3 "$R/scripts/wsl/mk-boot-v3.py" "$O/boot-new.img" arch/arm64/boot/Image.gz "$O/boot-r$REL.img"

echo "== modules"
W=/tmp/next-mods-$REL; rm -rf "$W"; mkdir -p "$W"
# host depmod may look in /usr/lib/modules only; the phone runs depmod on install
make -s ARCH=arm64 LLVM=1 INSTALL_MOD_PATH="$W" INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install
MD=$W/lib/modules/$V
rm -f "$MD/build" "$MD/source"
echo "ko files: $(find "$MD" -name '*.ko*' | wc -l)"
# pmOS is merged-usr: ship the files under usr/lib/modules
tar czf "$O/modules-r$REL.tar.gz" --owner=0 --group=0 -C "$W" \
	--transform 's#^lib/#usr/lib/#' "lib/modules/$V"

echo "== vendor_boot (DTB swap on $(basename "$VB_SRC"))"
python3 "$R/scripts/wsl/vb-swap-dtb.py" "$VB_SRC" \
	arch/arm64/boot/dts/qcom/sm8350-xiaomi-haydn.dtb "$O/vendor_boot-r$REL.img"

ls -l "$O/boot-r$REL.img" "$O/modules-r$REL.tar.gz" "$O/vendor_boot-r$REL.img"
sha256sum "$O/boot-r$REL.img" "$O/modules-r$REL.tar.gz" "$O/vendor_boot-r$REL.img"
