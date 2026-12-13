#!/bin/bash
# r19 vendor_boot: r12 DTB with rmtfs moved out of the modem region (0x9b800000 -> 0x9f000000, size 0x300000 as stock).
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
SRC=$R/images/pmos/vendor_boot-r12.img
python3 - "$SRC" /tmp/r12.dtb <<'PY'
import sys, struct
b = open(sys.argv[1], 'rb').read()
assert b[:8] == b'VNDRBOOT'
ver, page, _k, _r, rd = struct.unpack_from('<5I', b, 8)
o = 28 + 2048 + 4 + 16
hsz, dsz = struct.unpack_from('<2I', b, o)
al = lambda x: (x + page - 1) // page * page
off = al(hsz) + al(rd)
open(sys.argv[2], 'wb').write(b[off:off+dsz])
print('v%d page %d dtb %d bytes at %d' % (ver, page, dsz, off))
PY
dtc -q -I dtb -O dts /tmp/r12.dtb > /tmp/r12.dts
python3 - <<'PY'
s = open('/tmp/r12.dts').read()
a = 'memory@9b800000 {'
assert s.count(a) == 1
i = s.index(a); j = s.index('};', i)
blk = s[i:j]
old = 'reg = <0x00 0x9b800000 0x00 0x280000>;'
assert blk.count(old) == 1, blk
blk = blk.replace(a, 'memory@9f000000 {').replace(old, 'reg = <0x00 0x9f000000 0x00 0x300000>;')
s = s[:i] + blk + s[j:]
open('/tmp/r19.dts', 'w').write(s)
print(blk)
PY
dtc -q -I dts -O dtb -o /tmp/r19.dtb /tmp/r19.dts
diff <(dtc -q -I dtb -O dts -s /tmp/r12.dtb) <(dtc -q -I dtb -O dts -s /tmp/r19.dtb) || true
python3 $R/scripts/wsl/vb-swap-dtb.py $SRC /tmp/r19.dtb $R/images/pmos/vendor_boot-r19b-rmtfs.img | tail -1
sha256sum $R/images/pmos/vendor_boot-r19b-rmtfs.img
