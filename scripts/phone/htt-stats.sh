#!/bin/sh
# Root. htt-stats.sh <type>... — dump ath11k firmware HTT stats of the given types.
D=/sys/kernel/debug/ath11k/pci-0000:01:00.0/mac0
for t in "$@"; do
  echo "##### type $t"
  echo $t > $D/htt_stats_type && cat $D/htt_stats 2>&1 | head -${LINES_MAX:-80}
done
echo 0 > $D/htt_stats_type
