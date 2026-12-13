#!/usr/bin/env python3
# Root. Log WCN firmware pdev "Cycle count" against CLOCK_MONOTONIC_RAW every 5 s for N samples.
import sys, time, re
F = "/sys/kernel/debug/ath11k/pci-0000:01:00.0/mac0/fw_stats/pdev_stats"
n = int(sys.argv[1]) if len(sys.argv) > 1 else 120
with open("/tmp/wcn-clock.txt", "w") as out:
    for i in range(n):
        t0 = time.clock_gettime(time.CLOCK_MONOTONIC_RAW)
        s = open(F).read()
        t1 = time.clock_gettime(time.CLOCK_MONOTONIC_RAW)
        cc = int(re.search(r"Cycle count\s+(\d+)", s).group(1))
        out.write("%.6f %.6f %d\n" % (t0, t1, cc)); out.flush()
        time.sleep(5)
