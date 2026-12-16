#!/bin/sh
# Install a kernel-only boot image + matching modules, then reboot.
# Usage (as root): install-kernel.sh <rel> [noreboot]
#   expects /tmp/boot-r<rel>.img and /tmp/modules-r<rel>.tar.gz
# The kernel release (e.g. 7.3.0, 7.4.0-rc7) is read from the modules tarball.
set -e
R=$1; B=/tmp/boot-r$R.img; M=/tmp/modules-r$R.tar.gz
[ -f "$B" ] && [ -f "$M" ] || { echo "missing $B or $M"; exit 1; }
V=$(tar tzf "$M" | sed -n 's#^\(\./\)\{0,1\}\(usr/\)\{0,1\}lib/modules/\([^/]*\)/.*#\3#p' | head -1)
[ -n "$V" ] || { echo "no lib/modules/<release>/ in $M"; exit 1; }
echo "== modules tarball is for $V"
P=$(readlink -f /dev/disk/by-partlabel/boot_a)
echo "== boot_a = $P"
dd if="$B" of="$P" bs=1048576 conv=fsync 2>/dev/null; sync
got=$(head -c "$(stat -c%s "$B")" "$P" | sha256sum | cut -d' ' -f1)
want=$(sha256sum "$B" | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "READBACK MISMATCH $got != $want"; exit 1; }
echo "readback ok $want"
echo "== modules"
cur=$(uname -r)
rm -rf "/usr/lib/modules/$V.prev"
[ -d "/usr/lib/modules/$V" ] && mv "/usr/lib/modules/$V" "/usr/lib/modules/$V.prev"
tar xzf "$M" -C /
depmod "$V"
echo "modules $V installed (running kernel was $cur; modules of other releases are untouched)"
[ "${2:-}" = noreboot ] || { echo rebooting; (sleep 1; reboot) & }
