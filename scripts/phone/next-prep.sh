#!/bin/sh
# One-time userspace prep for the linux-next kernel (run as root before the first boot):
#  - ath11k: Dmitry Baryshkov's WCN6851 (hw1.1) entry loads firmware from
#    WCN6855/hw1.1/ instead of hw2.0/; link the existing vendor files there.
#  - ALSA UCM: upstream sm8250.c names the SM8350 card driver "sm8350", so UCM
#    looks in conf.d/sm8350/ instead of conf.d/sm8250/.
# Both are symlinks next to the old paths, so the 7.3.0 kernel keeps working.
set -e
F=/lib/firmware/ath11k/WCN6855
if [ -d $F/hw2.0 ] && [ ! -e $F/hw1.1 ]; then
	mkdir -p $F/hw1.1
	for f in amss.bin m3.bin board-2.bin regdb.bin; do
		[ -e $F/hw2.0/$f ] && ln -sf ../hw2.0/$f $F/hw1.1/$f
	done
fi
ls -l $F/hw1.1/

U=/usr/share/alsa/ucm2/conf.d
if [ -d $U/sm8250 ] && [ ! -e $U/sm8350 ]; then
	ln -s sm8250 $U/sm8350
fi
ls -l $U/ | grep -E "sm8[23]50"
echo "prep ok"
