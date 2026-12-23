#!/bin/bash
# Build the haydn kernel: linux-next + kernel/patches + kernel/haydn.config.
#
# Needs clang, lld, llvm, make, bison, flex, bc, openssl/elfutils headers.
# Results go to build/out/:
#   boot.img            flash to boot_a
#   vendor_boot.img     flash to vendor_boot_a (DTB + command line)
#   modules.tar.gz      used by scripts/fedora/build-rootfs.sh
#   kernel-release
#
# Usage: kernel/build.sh
#   KERNEL_TREE   where to put the source (default ~/haydn/linux-next-build)
#   KERNEL_REMOTE git remote to fetch the tag from
set -euo pipefail

R=$(cd "$(dirname "$0")/.." && pwd)
TAG=$(cat "$R/kernel/TAG")
T=${KERNEL_TREE:-$HOME/haydn/linux-next-build}
REMOTE=${KERNEL_REMOTE:-https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git}
O=${OUT:-$R/build/out}
MAKE="make -C $T ARCH=arm64 LLVM=1 -j$(nproc)"

if [ ! -e "$T/.git" ]; then
	git init -q "$T"
	git -C "$T" fetch --depth 1 "$REMOTE" "refs/tags/$TAG:refs/tags/$TAG"
	git -C "$T" checkout -q "$TAG"
fi
if [ ! -e "$T/.haydn-patched" ]; then
	[ -z "$(git -C "$T" status --porcelain)" ] ||
		{ echo "$T has local changes, not patching it" >&2; exit 1; }
	# Applied without committing: a commit would change the kernel release.
	while read -r p; do
		echo "patch $p"
		git -C "$T" apply "$R/kernel/patches/$p"
	done < "$R/kernel/patches/series"
	touch "$T/.haydn-patched"
fi

cp "$R/kernel/haydn.config" "$T/.config"
$MAKE olddefconfig
$MAKE Image.gz modules qcom/sm8350-xiaomi-haydn.dtb

mkdir -p "$O"
V=$($MAKE -s kernelrelease)
M=$(mktemp -d)
trap 'rm -rf "$M"' EXIT
# The rootfs build runs depmod.
$MAKE -s INSTALL_MOD_PATH="$M" INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install
rm -f "$M/lib/modules/$V/build" "$M/lib/modules/$V/source"
tar czf "$O/modules.tar.gz" --owner=0 --group=0 -C "$M" \
	--transform 's#^lib/#usr/lib/#' "lib/modules/$V"
echo "$V" > "$O/kernel-release"

python3 "$R/scripts/mkbootimg.py" boot "$T/arch/arm64/boot/Image.gz" "$O/boot.img"
python3 "$R/scripts/mkbootimg.py" vendor_boot \
	"$T/arch/arm64/boot/dts/qcom/sm8350-xiaomi-haydn.dtb" "$O/vendor_boot.img"
(cd "$O" && sha256sum boot.img vendor_boot.img modules.tar.gz | tee SHA256SUMS)
echo "kernel $V"
