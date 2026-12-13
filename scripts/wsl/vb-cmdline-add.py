#!/usr/bin/env python3
"""vb-cmdline-add.py src.img dst.img 'arg ...' — append args to a v3 vendor_boot cmdline."""
import sys
src, dst, extra = sys.argv[1:4]
b = bytearray(open(src, 'rb').read())
assert b[:8] == b'VNDRBOOT'
cl = b[28:28+2048].split(b'\0')[0].decode()
new = (cl.rstrip() + ' ' + extra).strip()
assert len(new) < 2048
b[28:28+2048] = new.encode().ljust(2048, b'\0')
open(dst, 'wb').write(b)
print('cmdline:', new)
