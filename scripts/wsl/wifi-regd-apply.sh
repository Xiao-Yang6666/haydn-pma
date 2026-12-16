#!/bin/bash
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
C=$P/config-postmarketos-qcom-sm8350.aarch64
S=/tmp/ksrc-regd
cd $S
diff -u base.config .config > regd.diff || true
cp "$C" "$C.orig"
patch --no-backup-if-mismatch "$C" < regd.diff
# verify: olddefconfig of the new pmaports config == computed config (modulo toolchain)
cp "$C" .config.check
cp .config .config.want
cp .config.check .config && make -s ARCH=arm64 LLVM=1 olddefconfig
echo "=== residual (expect toolchain lines only):"
diff .config .config.want | grep '^[<>]' || echo "(none)"
cp .config.want .config
echo "=== pmaports config changes:"
diff "$C.orig" "$C" | grep -E '^[<>].*(EXPERT|CERTIFICATION|REGDB|ATH_REG|CELLULAR|RELAX)' ; rm -f "$C.orig"
sed -i 's/^pkgrel=8$/pkgrel=9/' "$P/APKBUILD"; grep '^pkgrel' "$P/APKBUILD"
cd ~/code/haydn/pmaports && git diff --stat
