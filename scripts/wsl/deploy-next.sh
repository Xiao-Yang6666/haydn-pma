#!/bin/bash
# Deploy a linux-next build (from next-images.sh) to the phone over USB networking.
#   PHONE_PASS=... REL=next1 bash scripts/wsl/deploy-next.sh
# 1. backs up the live boot_a + vendor_boot_a to images/pmos/backup-<date>/
# 2. links the hw1.1 Wi-Fi firmware and the sm8350 UCM dir (next-prep.sh)
# 3. writes boot_a + modules (no reboot), then vendor_boot_a (reboots)
# Only boot_a and vendor_boot_a are written. Recovery: RECOVERY.md, with the
# backup images from step 1.
set -euo pipefail
R=/mnt/c/Users/Arthur/Documents/haydn-pma
REL=${REL:?set REL, e.g. REL=next1}
: "${PHONE_PASS:?set PHONE_PASS}"
PH="bash $R/scripts/wsl/phone.sh"
I=$R/images/pmos
for f in boot-r$REL.img modules-r$REL.tar.gz vendor_boot-r$REL.img; do
	[ -f "$I/$f" ] || { echo "missing $I/$f (run next-images.sh)"; exit 1; }
done

B=$I/backup-$(date +%Y%m%d-%H%M)
mkdir -p "$B"
echo "== backup live boot partitions -> $B"
$PH run "$R/scripts/phone/backup-boot.sh" | tee "$B/phone.txt"
$PH get /tmp/backup-boot_a.img "$B/boot_a.img"
$PH get /tmp/backup-vendor_boot_a.img "$B/vendor_boot_a.img"
(cd "$B" && sha256sum boot_a.img vendor_boot_a.img)
grep -q "$(cd "$B" && sha256sum boot_a.img | cut -d' ' -f1)" "$B/phone.txt" || { echo "boot_a backup hash mismatch"; exit 1; }
grep -q "$(cd "$B" && sha256sum vendor_boot_a.img | cut -d' ' -f1)" "$B/phone.txt" || { echo "vendor_boot_a backup hash mismatch"; exit 1; }

echo "== userspace prep"
$PH run "$R/scripts/phone/next-prep.sh"

echo "== copy images"
$PH put "$I/boot-r$REL.img" /tmp/boot-r$REL.img
$PH put "$I/modules-r$REL.tar.gz" /tmp/modules-r$REL.tar.gz
$PH put "$I/vendor_boot-r$REL.img" /tmp/vendor_boot-r$REL.img

echo "== boot_a + modules"
b=$(base64 -w0 "$R/scripts/phone/install-kernel.sh")
printf 'echo %s | base64 -d > /tmp/install-kernel.sh\nsh /tmp/install-kernel.sh %s noreboot\n' "$b" "$REL" > /tmp/_inst.sh
$PH run /tmp/_inst.sh

echo "== vendor_boot_a (reboots)"
b=$(base64 -w0 "$R/scripts/phone/flash-vendorboot.sh")
printf 'echo %s | base64 -d > /tmp/flash-vendorboot.sh\nsh /tmp/flash-vendorboot.sh /tmp/vendor_boot-r%s.img\n' "$b" "$REL" > /tmp/_vb.sh
$PH run /tmp/_vb.sh
echo "== done; the phone is rebooting into linux-next. Backup in $B"
