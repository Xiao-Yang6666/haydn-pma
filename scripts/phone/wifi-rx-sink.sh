#!/bin/sh
# Temporary raw-TCP receive sink on port 5201 with per-CPU load sampling.
# Opens the port in nftables for the duration, removes it after.
nft insert rule inet filter input tcp dport 5201 accept comment \"wifi-test\" 2>/dev/null || echo "nft rule not added"
snap() { grep -E "^cpu[0-9] " /proc/stat; }
( sleep 4; snap > /tmp/s1; sleep 4; snap > /tmp/s2 ) &
timeout 60 nc -l -p 5201 > /dev/null
wait
paste /tmp/s1 /tmp/s2 | awk '{n=NF/2; t1=0;t2=0; for(i=2;i<=n;i++)t1+=$i; for(i=n+2;i<=NF;i++)t2+=$i; idle=$(n+5)-$5; t=t2-t1; printf "%s busy %3d%%  (irq %d%%, softirq %d%%)\n",$1,100*(t-idle)/t,100*($(n+7)-$7)/t,100*($(n+8)-$8)/t}'
h=$(nft -a list chain inet filter input | awk '/wifi-test/{print $NF}'); [ -n "$h" ] && nft delete rule inet filter input handle $h
nft list chain inet filter input | grep -c wifi-test
