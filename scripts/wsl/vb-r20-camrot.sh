#!/bin/bash
# r20 vendor_boot: r19b DTB with the IMX355 ultra-wide rotation fixed (90 -> 270).
# libcamera's Rotation is the counter-clockwise correction (Android orientation
# = 360 - Rotation); a raw frame is upright with the phone in landscape, USB-C
# on the right, so in portrait the image needs 90 deg clockwise = Rotation 270.
set -eu
R=/mnt/c/Users/Arthur/Documents/haydn-pma
SRC=$R/images/pmos/vendor_boot-r19b-rmtfs.img
OUT=$R/images/pmos/vendor_boot-r20-camrot.img
N=/soc@0/cci@ac50000/i2c-bus@1/camera@1a
python3 - "$SRC" /tmp/r19b.dtb <<'PY'
import sys, struct
b = open(sys.argv[1], 'rb').read()
assert b[:8] == b'VNDRBOOT'
ver, page, _k, _r, rd = struct.unpack_from('<5I', b, 8)
o = 28 + 2048 + 4 + 16
hsz, dsz = struct.unpack_from('<2I', b, o)
al = lambda x: (x + page - 1) // page * page
off = al(hsz) + al(rd)
open(sys.argv[2], 'wb').write(b[off:off+dsz])
PY
cp /tmp/r19b.dtb /tmp/r20.dtb
echo "before: rotation=$(fdtget /tmp/r20.dtb $N rotation) orientation=$(fdtget /tmp/r20.dtb $N orientation)"
fdtput -t u /tmp/r20.dtb $N rotation 270
echo "after:  rotation=$(fdtget /tmp/r20.dtb $N rotation)"
diff <(dtc -q -I dtb -O dts -s /tmp/r19b.dtb) <(dtc -q -I dtb -O dts -s /tmp/r20.dtb) || true
python3 $R/scripts/wsl/vb-swap-dtb.py $SRC /tmp/r20.dtb $OUT | tail -1
sha256sum $OUT
