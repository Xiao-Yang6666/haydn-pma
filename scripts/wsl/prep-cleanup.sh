#!/bin/bash
# Same steps as prep-730-deploy.sh, but from the xiaomi-haydn-cleanup package
# (its own DTB), into images/cleanup so the existing images stay untouched.
set -e
PKG=$(ls -t /home/arthur/.local/var/pmbootstrap/packages/edge/aarch64/linux-postmarketos-qcom-sm8350-7.3.0-r*.apk | head -1)
R=/mnt/c/Users/Arthur/Documents/haydn-pma
OUT=$R/images/cleanup
mkdir -p "$OUT"
echo "== package: $PKG ($(date -r "$PKG"))"
rm -rf /tmp/kpkg-cleanup && mkdir -p /tmp/kpkg-cleanup
tar -xzf "$PKG" -C /tmp/kpkg-cleanup --warning=no-unknown-keyword 2>/dev/null
D=/tmp/kpkg-cleanup/boot/dtbs/qcom/sm8350-xiaomi-haydn.dtb
echo "== dtb checks"
dtc -I dtb -O dts "$D" 2>/dev/null | grep -E 'compatible = "(qcom,pm8350b-haptics|focaltech,fts|qcom,sm8350-sndcard)"' | sort | uniq -c
python3 "$R/scripts/wsl/splice-dtb.py" "$R/images/pmos/vendor_boot-gpu.img" "$D" "$OUT/vendor_boot-unsafe.img"
CMDLINE='clk_ignore_unused pd_ignore_unused fw_devlink=permissive console=tty0 loglevel=4 console=ttyMSM0,115200n8 earlycon=qcom_geni,0x98c000  pmos_root_uuid=9cdf2586-f9da-46b7-a07c-e854a0962cf7 pmos_rootfsopts=defaults'
python3 "$R/scripts/wsl/patch-vendor-cmdline.py" "$OUT/vendor_boot-unsafe.img" "$OUT/vendor_boot.img" "$CMDLINE"
rm -f "$OUT/vendor_boot-unsafe.img"
python3 "$R/scripts/wsl/mk-boot-v3.py" "$R/images/pmos/boot.img" /tmp/kpkg-cleanup/boot/vmlinuz "$OUT/boot.img"
( cd /tmp/kpkg-cleanup/usr/lib/modules && ls && tar czf "$OUT/modules.tar.gz" . )
cp /tmp/kpkg-cleanup/usr/share/kernel/*/kernel.release "$OUT/kernel.release"
cat "$OUT/kernel.release"
ls -l "$OUT"
sha256sum "$OUT"/*.img
