#!/usr/bin/env python3
"""Pack one Wi-Fi board file into an ath11k board-2.bin.

  mkboard2.py bd_k11gl_2.elf board-2.bin

The names are the lookup keys ath11k tries for this phone, most specific first.
"""
import struct, sys

NAMES = (b'bus=pci,vendor=17cb,device=1103,subsystem-vendor=17cb,'
         b'subsystem-device=0108,qmi-chip-id=0,qmi-board-id=255',
         b'bus=pci,qmi-chip-id=0',
         b'bus=pci')


def ie(kind, data):
    return struct.pack('<II', kind, len(data)) + data + b'\0' * (-len(data) % 4)


board = open(sys.argv[1], 'rb').read()
magic = b'QCA-ATH11K-BOARD\0'
out = magic + b'\0' * (-len(magic) % 4)
for name in NAMES:
    out += ie(0, ie(0, name) + ie(1, board))
open(sys.argv[2], 'wb').write(out)
