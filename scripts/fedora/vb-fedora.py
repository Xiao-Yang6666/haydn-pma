#!/usr/bin/env python3
"""Make a Fedora vendor_boot from a pmOS one (v3 header): keep the DTB, replace
the ramdisk with an empty cpio (no initramfs: the kernel mounts root= itself)
and rewrite the command line.

  vb-fedora.py SRC_VENDOR_BOOT OUT_VENDOR_BOOT
"""
import gzip, hashlib, struct, sys

src, dst = sys.argv[1:3]
b = open(src, 'rb').read()
assert b[:8] == b'VNDRBOOT'
hv, page = struct.unpack_from('<II', b, 8)
assert hv == 3 and page == 4096, (hv, page)
rd = struct.unpack_from('<I', b, 24)[0]
dtb_sz = struct.unpack_from('<I', b, 2100)[0]
al = lambda x: (x + page - 1) // page * page
dtb = b[al(page + rd):al(page + rd) + dtb_sz]
assert dtb[:4] == b'\xd0\x0d\xfe\xed', 'dtb magic'

old = b[28:28 + 2048].split(b'\0')[0].decode()
keep = [a for a in old.split()
        if not a.startswith(('pmos', 'panic=', 'root=', 'rootfstype=', 'init='))
        and a not in ('rw', 'ro', 'rootwait')]
cmd = ' '.join(keep + ['root=PARTLABEL=userdata', 'rootfstype=ext4', 'rootwait', 'rw'])
assert len(cmd) < 2048

# newc cpio archive holding only the trailer
name = b'TRAILER!!!\0'
hdr = b'070701' + b''.join(b'%08X' % v for v in
      (0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, len(name), 0))
cpio = hdr + name
cpio += b'\0' * (-len(cpio) % 4)
cpio += b'\0' * (-len(cpio) % 512)
ramdisk = gzip.compress(cpio, mtime=0)

head = bytearray(b[:page])
struct.pack_into('<I', head, 24, len(ramdisk))
head[28:28 + 2048] = cmd.encode().ljust(2048, b'\0')
struct.pack_into('<I', head, 2100, len(dtb))
out = bytes(head) + ramdisk
out += b'\0' * (al(len(out)) - len(out))
out += dtb
out += b'\0' * (al(len(out)) - len(out))
open(dst, 'wb').write(out)
print('old cmdline:', old)
print('new cmdline:', cmd)
print(f'dtb {hashlib.sha1(dtb).hexdigest()[:10]} ramdisk={len(ramdisk)} total={len(out)}')
