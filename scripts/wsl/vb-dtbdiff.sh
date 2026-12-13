#!/bin/bash
R=/mnt/c/Users/Arthur/Documents/haydn-pma
python3 - <<'PY'
import struct
b=open('/mnt/c/Users/Arthur/Documents/haydn-pma/images/pmos/vendor_boot-cur-r11.img','rb').read()
rd=struct.unpack_from('<I',b,24)[0]; sz=struct.unpack_from('<I',b,2100)[0]
off=(4096+rd+4095)//4096*4096
open('/tmp/old.dtb','wb').write(b[off:off+sz])
PY
dtc -q -I dtb -O dts -s /tmp/old.dtb > /tmp/old.dts
dtc -q -I dtb -O dts -s /tmp/regd-apk/boot/dtbs/qcom/sm8350-xiaomi-haydn.dtb > /tmp/new.dts
diff /tmp/old.dts /tmp/new.dts | grep -vE "phandle" | head -40
