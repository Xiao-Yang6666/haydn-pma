#!/usr/bin/env python3
"""Build the two Android boot images (header v3) for haydn.

  mkbootimg.py boot IMAGE.gz OUT.img
  mkbootimg.py vendor_boot BOARD.dtb OUT.img [extra cmdline...]

boot         gzip kernel only, no ramdisk.
vendor_boot  DTB and command line. The ramdisk is an empty cpio: UFS, ext4 and
             devtmpfs are built into the kernel, so it mounts the root
             filesystem itself.

Keep root= on the command line. Without it the bootloader appends
"ro init=/init", which only works with an initramfs.
"""
import gzip, struct, sys

PAGE = 4096
CMDLINE = ('clk_ignore_unused pd_ignore_unused fw_devlink=permissive '
           'console=tty0 loglevel=4 console=ttyMSM0,115200n8 '
           'earlycon=qcom_geni,0x98c000 '
           'softlockup_panic=1 hardlockup_panic=1 watchdog_thresh=5 '
           'root=PARTLABEL=userdata rootfstype=ext4 rootwait rw')


def pad(b):
    return b + b'\0' * (-len(b) % PAGE)


def empty_cpio():
    name = b'TRAILER!!!\0'
    b = b'070701' + b''.join(b'%08X' % v for v in
        (0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, len(name), 0)) + name
    return gzip.compress(b + b'\0' * (-len(b) % 512), mtime=0)


def boot(kernel):
    assert kernel[:2] == b'\x1f\x8b', 'the kernel must be Image.gz'
    # magic, kernel size, ramdisk size, os version, header size, reserved,
    # header version, cmdline
    hdr = struct.pack('<8s4I16xI1536s', b'ANDROID!', len(kernel), 0, 0,
                      1580, 3, b'')
    return pad(hdr) + pad(kernel)


def vendor_boot(dtb, cmdline):
    assert dtb[:4] == b'\xd0\x0d\xfe\xed', 'not a DTB'
    cmd = cmdline.encode()
    assert len(cmd) < 2048, 'command line too long'
    rd = empty_cpio()
    # magic, header version, page size, kernel addr, ramdisk addr, ramdisk
    # size, cmdline, tags addr, name, header size, dtb size, dtb addr
    hdr = struct.pack('<8s5I2048sI16sIIQ', b'VNDRBOOT', 3, PAGE, 0x8000,
                      0x1000000, len(rd), cmd, 0x100, b'', 2112, len(dtb),
                      0x1f00000)
    return pad(hdr) + pad(rd) + pad(dtb)


if len(sys.argv) < 4 or sys.argv[1] not in ('boot', 'vendor_boot'):
    sys.exit(__doc__)
kind, src, dst, *extra = sys.argv[1:]
data = open(src, 'rb').read()
img = boot(data) if kind == 'boot' else vendor_boot(data, ' '.join([CMDLINE, *extra]))
open(dst, 'wb').write(img)
print(f'{dst}: {len(img)} bytes')
