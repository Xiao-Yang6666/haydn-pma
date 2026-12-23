#!/usr/bin/env python3
"""Extract partitions from an Android OTA zip (payload.bin, full updates only).

  payload-extract.py OTA.zip OUTDIR PARTITION...

Every operation's data hash and the final partition hash are checked.
"""
import bz2, hashlib, lzma, os, struct, sys, zipfile


def varint(b, i):
    v = s = 0
    while True:
        c = b[i]; i += 1
        v |= (c & 0x7f) << s; s += 7
        if c < 0x80:
            return v, i


def fields(b):
    """Yield (field number, value) of one protobuf message."""
    i = 0
    while i < len(b):
        k, i = varint(b, i)
        t = k & 7
        if t == 0:
            v, i = varint(b, i)
        elif t == 2:
            n, i = varint(b, i); v = b[i:i + n]; i += n
        elif t == 1:
            v = b[i:i + 8]; i += 8
        elif t == 5:
            v = b[i:i + 4]; i += 4
        else:
            sys.exit(f'unsupported protobuf wire type {t}')
        yield k >> 3, v


def one(b, n, default=None):
    return next((v for k, v in fields(b) if k == n), default)


ota, outdir, *want = sys.argv[1:]
os.makedirs(outdir, exist_ok=True)
with zipfile.ZipFile(ota) as z, z.open('payload.bin') as f:
    magic, ver, msize, ssize = struct.unpack('>4sQQI', f.read(24))
    assert magic == b'CrAU' and ver == 2, 'not a v2 payload'
    man = f.read(msize)
    base = 24 + msize + ssize
    bs = one(man, 3, 4096)
    found = set()
    for k, part in fields(man):
        if k != 13:
            continue
        name = one(part, 1).decode()
        if name not in want:
            continue
        found.add(name)
        info = one(part, 7)
        path = os.path.join(outdir, name + '.img')
        with open(path, 'wb') as o:
            o.truncate(one(info, 1))
            for k2, op in fields(part):
                if k2 != 8:
                    continue
                typ = one(op, 1, 0)
                if typ in (6, 7):        # ZERO, DISCARD
                    continue
                f.seek(base + one(op, 2, 0))
                d = f.read(one(op, 3))
                assert hashlib.sha256(d).digest() == one(op, 8), 'bad data hash'
                if typ == 1:
                    d = bz2.decompress(d)
                elif typ == 8:
                    d = lzma.decompress(d)
                elif typ != 0:
                    sys.exit(f'{name}: operation {typ} needs a full OTA')
                p = 0
                for k3, ext in fields(op):
                    if k3 != 6:
                        continue
                    n = one(ext, 2) * bs
                    o.seek(one(ext, 1, 0) * bs); o.write(d[p:p + n]); p += n
        h = hashlib.sha256()
        with open(path, 'rb') as o:
            while c := o.read(1 << 22):
                h.update(c)
        assert h.digest() == one(info, 2), f'{name}: bad partition hash'
        print(f'{name}: {os.path.getsize(path)} bytes, hash ok')
    if set(want) - found:
        sys.exit(f'not in the OTA: {sorted(set(want) - found)}')
