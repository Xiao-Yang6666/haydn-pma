#!/bin/sh
# Dump the live boot_a and vendor_boot_a to /tmp (readable by user) for a PC-side backup.
set -e
for p in boot_a vendor_boot_a; do
	dd if=/dev/disk/by-partlabel/$p of=/tmp/backup-$p.img bs=1048576 2>/dev/null
	chmod 644 /tmp/backup-$p.img
	sha256sum /tmp/backup-$p.img
done
uname -r
