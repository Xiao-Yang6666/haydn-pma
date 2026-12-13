#!/usr/bin/env python3
# Phone crystal error vs NTP: compare CLOCK_MONOTONIC_RAW span with NTP server span.
import socket, struct, time, sys
span = int(sys.argv[1]) if len(sys.argv) > 1 else 1200
srv = sys.argv[2] if len(sys.argv) > 2 else "pool.ntp.org"
ip = socket.gethostbyname(srv)          # keep the same server for both samples
def sample():
    best = None
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(3)
    for _ in range(8):
        t0 = time.clock_gettime(time.CLOCK_MONOTONIC_RAW)
        s.sendto(b"\x1b" + 47 * b"\0", (ip, 123)); d, _a = s.recvfrom(48)
        t1 = time.clock_gettime(time.CLOCK_MONOTONIC_RAW)
        sec, frac = struct.unpack("!II", d[40:48])
        if best is None or t1 - t0 < best[2]:
            best = ((t0 + t1) / 2, sec + frac / 2**32, t1 - t0)
        time.sleep(1)
    return best
a = sample(); time.sleep(span); b = sample()
draw, dsrv = b[0] - a[0], b[1] - a[1]
with open("/tmp/xo-ntp.txt", "w") as f:
    f.write("server %s span %.1f s rtt %.4f/%.4f\nphone raw clock error vs NTP: %+.1f ppm (+/- %.1f)\n"
            % (ip, dsrv, a[2], b[2], (draw - dsrv) / dsrv * 1e6, (a[2] + b[2]) / 2 / dsrv * 1e6))
