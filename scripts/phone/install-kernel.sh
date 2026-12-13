#!/bin/sh
# Install a kernel-only boot image + matching modules, then reboot.
# Usage (as root): install-kernel.sh <rel>   expects /tmp/boot-r<rel>.img and /tmp/modules-r<rel>.tar.gz
set -e
R=$1; B=/tmp/boot-r$R.img; M=/tmp/modules-r$R.tar.gz
[ -f "$B" ] && [ -f "$M" ] || { echo "missing $B or $M"; exit 1; }
P=$(readlink -f /dev/disk/by-partlabel/boot_a)
echo "== boot_a = $P"
dd if="$B" of="$P" bs=1048576 conv=fsync 2>/dev/null; sync
got=$(head -c "$(stat -c%s "$B")" "$P" | sha256sum | cut -d' ' -f1)
want=$(sha256sum "$B" | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "READBACK MISMATCH $got != $want"; exit 1; }
echo "readback ok $want"
echo "== modules"
cur=$(uname -v | sed -n 's/^#\([0-9]*\)-.*/\1/p')
rm -rf /usr/lib/modules/7.3.0.prev
[ -d /usr/lib/modules/7.3.0 ] && mv /usr/lib/modules/7.3.0 /usr/lib/modules/7.3.0.prev
tar xzf "$M" -C /
depmod 7.3.0
echo "modules installed (previous kept as 7.3.0.prev, was build #$cur)"
[ "${2:-}" = noreboot ] || { echo rebooting; (sleep 1; reboot) & }
