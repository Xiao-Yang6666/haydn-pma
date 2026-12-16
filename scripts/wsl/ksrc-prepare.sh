#!/bin/bash
# Unpack the pmaports kernel source + patches 0001-0027 into /tmp/ksrc-regd
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
T=$(ls ~/.local/var/pmbootstrap/cache_distfiles/linux-postmarketos-qcom-sm8350-545d0bd*.tar.gz)
S=/tmp/ksrc-regd; rm -rf $S; mkdir -p $S
tar xzf "$T" -C $S --strip-components=1
cd $S
n=0; for p in "$P"/00[01]*.patch "$P"/002[0-7]*.patch; do patch -s -p1 -N < "$p"; n=$((n+1)); done
echo "applied $n patches"
