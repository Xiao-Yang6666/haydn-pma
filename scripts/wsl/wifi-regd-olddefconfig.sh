#!/bin/bash
# Compute the config delta for EXPERT + CFG80211_CERTIFICATION_ONUS +
# ATH_REG_DYNAMIC_USER_REG_HINTS on a pristine pmaports source tree.
set -euo pipefail
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
C=$P/config-postmarketos-qcom-sm8350.aarch64
T=$(ls ~/.local/var/pmbootstrap/cache_distfiles/linux-postmarketos-qcom-sm8350-545d0bd*.tar.gz 2>/dev/null | head -1 || true)
[ -n "$T" ] || { echo "no 545d0bd source tarball in the pmbootstrap distfiles cache; run pmbootstrap checksum/build first" >&2; exit 1; }
echo "source: $T"
S=/tmp/ksrc-regd; rm -rf $S; mkdir -p $S
tar xzf "$T" -C $S --strip-components=1
cd $S
for p in "$P"/0*.patch; do patch -s -p1 -N < "$p" || { echo "FAILED: $p"; exit 1; }; done
echo "patches applied: $(ls "$P"/0*.patch | wc -l)"
cp "$C" .config
make -s ARCH=arm64 LLVM=1 olddefconfig
cp .config base.config
scripts/config -e EXPERT -e CFG80211_CERTIFICATION_ONUS
make -s ARCH=arm64 LLVM=1 olddefconfig
scripts/config -e ATH_REG_DYNAMIC_USER_REG_HINTS
make -s ARCH=arm64 LLVM=1 olddefconfig
echo "=== pmaports config vs its own olddefconfig (should be toolchain lines only):"
diff "$C" base.config | grep '^[<>]' | head -20
echo "=== change introduced by the wifi options:"
diff base.config .config | grep '^[<>]'
