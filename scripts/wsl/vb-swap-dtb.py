#!/usr/bin/env python3
"""Replace only the DTB in a v3 vendor_boot image (keeps header, cmdline, ramdisk)."""
import struct, sys, hashlib
src, dtb_path, dst = sys.argv[1:4]
b = open(src, 'rb').read()
assert b[:8] == b'VNDRBOOT'
hv, page = struct.unpack_from('<II', b, 8)
assert hv == 3 and page == 4096, (hv, page)
rd = struct.unpack_from('<I', b, 24)[0]
dtb_sz = struct.unpack_from('<I', b, 2100)[0]
al = lambda x: (x + page - 1) // page * page
rd_off = page
dtb_off = al(rd_off + rd)
old = b[dtb_off:dtb_off + dtb_sz]
assert old[:4] == b'\xd0\x0d\xfe\xed', 'old dtb magic'
dtb = open(dtb_path, 'rb').read()
assert dtb[:4] == b'\xd0\x0d\xfe\xed'
head = bytearray(b[:page]); struct.pack_into('<I', head, 2100, len(dtb))
out = bytes(head) + b[rd_off:rd_off + rd]
out += b'\0' * (al(len(out)) - len(out))
assert len(out) == dtb_off
out += dtb; out += b'\0' * (al(len(out)) - len(out))
open(dst, 'wb').write(out)
print('cmdline:', b[28:28+2048].split(b'\0')[0].decode())
print(f'ramdisk={rd} old_dtb={dtb_sz} {hashlib.sha1(old).hexdigest()[:10]} new_dtb={len(dtb)} total={len(out)}')
