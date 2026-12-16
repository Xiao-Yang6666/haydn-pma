#!/bin/bash
# Usage: kcfg-delta.sh SYMBOL... (enables each CONFIG_SYMBOL via olddefconfig
# on a pristine patched tree and patches the pmaports config with the delta)
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
C=$P/config-postmarketos-qcom-sm8350.aarch64
bash /mnt/c/Users/Arthur/Documents/haydn-pma/scripts/wsl/ksrc-prepare.sh
cd /tmp/ksrc-regd
patch -s -p1 < $P/0028-wifi-ath11k-do-not-clip-a-user-set-country-to-the-bo.patch
cp "$C" .config && make -s ARCH=arm64 LLVM=1 olddefconfig && cp .config base.config
for s in "$@"; do scripts/config -e "$s"; done
make -s ARCH=arm64 LLVM=1 olddefconfig
for s in "$@"; do grep -q "^CONFIG_$s=y" .config || { echo "could not enable $s"; exit 1; }; done
diff -u base.config .config > delta.diff || true
grep '^[-+]CONFIG\|^[-+]# CONFIG' delta.diff || true
patch --no-backup-if-mismatch -s "$C" < delta.diff
echo patched
