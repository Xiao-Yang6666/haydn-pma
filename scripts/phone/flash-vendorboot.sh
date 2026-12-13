#!/bin/sh
# Usage (root): flash-vendorboot.sh /tmp/image.img  -> writes vendor_boot_a, verifies, reboots
set -e
I=$1; P=$(readlink -f /dev/disk/by-partlabel/vendor_boot_a)
dd if="$I" of="$P" bs=1048576 conv=fsync 2>/dev/null; sync
got=$(head -c "$(stat -c%s "$I")" "$P" | sha256sum | cut -d' ' -f1); want=$(sha256sum "$I" | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "READBACK MISMATCH"; exit 1; }
echo "vendor_boot_a ($P) readback ok $want"; (sleep 1; reboot) &
