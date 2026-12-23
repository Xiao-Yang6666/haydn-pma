#!/bin/bash
# Build a Fedora KDE Plasma Mobile rootfs for the Xiaomi Mi 11i (haydn).
#
# Takes the official Fedora-KDE-Mobile-Disk aarch64 image, copies its btrfs
# root (root/var/home subvolumes) onto an ext4 filesystem (the haydn kernel
# mounts it directly, no initramfs), and adds:
#   - the kernel modules           build/out/       (kernel/build.sh)
#   - the phone's firmware         build/firmware/  (scripts/firmware/extract.sh)
#   - copies of the modem EFS      images/efs-backup/ (see docs/FEDORA.md)
#   - rmtfs, tqftpserv, qrtr, iw and qbootctl from Fedora
#   - scripts/fedora/overlay/: USB networking, ssh, audio config, Wi-Fi tweaks
#
# Output:
#   $WORK/fedora-haydn.img      raw ext4, label fedora_root
#   build/out/fedora-haydn.simg  Android sparse image, for fastboot
#
# Needs sudo, podman, btrfs, e2fsprogs and img2simg.
# Usage (Linux or WSL): scripts/fedora/build-rootfs.sh
#   PUBKEY  ssh public key for root (default ~/.ssh/haydn_phone.pub)
#   WORK    downloads and scratch space (default ~/haydn/fedora)
#   EFS     directory with modem_fs1, modem_fs2, modem_fsg, modem_fsc
set -euo pipefail

R=$(cd "$(dirname "$0")/../.." && pwd)
K=${KERNEL_OUT:-$R/build/out}
FIRMWARE=${FIRMWARE:-$R/build/firmware}
EFS=${EFS:-$R/images/efs-backup}
W=${WORK:-$HOME/haydn/fedora}
OUT=${OUT:-$R/build/out}
PUBKEY=${PUBKEY:-$HOME/.ssh/haydn_phone.pub}
SIZE=${SIZE:-10G}
IMG=$W/fedora-haydn.img
SRC=/mnt/fedsrc
DST=/mnt/fedroot

FEDORA=Fedora-KDE-Mobile-Disk-44-1.7.aarch64.raw.xz
FEDORA_SHA=e09f24daa40d2e0e1331dddd28e6af4e97784fea87005fb74759523dce6a475a
FEDORA_URL=https://download.fedoraproject.org/pub/fedora/linux/releases/44/Spins/aarch64/images
RAW=$W/fedora.raw

for f in "$K/modules.tar.gz" "$K/kernel-release" "$FIRMWARE/usr/lib/firmware" \
	"$EFS"/modem_fs{1,2,g,c} "$PUBKEY"; do
	[ -e "$f" ] || { echo "missing $f" >&2; exit 1; }
done
KREL=$(cat "$K/kernel-release")

mkdir -p "$OUT" "$W/dl"
if [ ! -f "$RAW" ]; then
	[ -f "$W/dl/$FEDORA" ] || curl -fL -o "$W/dl/$FEDORA" "$FEDORA_URL/$FEDORA"
	echo "$FEDORA_SHA  $W/dl/$FEDORA" | sha256sum -c
	xz -dkT0 -c "$W/dl/$FEDORA" > "$RAW.part"
	mv "$RAW.part" "$RAW"
fi

cleanup() {
	sudo umount "$DST" 2>/dev/null || true
	sudo umount "$SRC" 2>/dev/null || true
	[ -n "${LOOP:-}" ] && sudo losetup -d "$LOOP" 2>/dev/null || true
}
trap cleanup EXIT

echo "== source"
sudo umount "$SRC" 2>/dev/null || true
for l in $(sudo losetup -j "$RAW" -O NAME -n); do sudo losetup -d "$l"; done
LOOP=$(sudo losetup -Pf --show -r "$RAW")
sudo udevadm settle 2>/dev/null || sleep 1
sudo mkdir -p "$SRC" "$DST"
sudo modprobe btrfs 2>/dev/null || true
sudo mount -o ro "${LOOP}p3" "$SRC" || { sleep 2; sudo mount -o ro "${LOOP}p3" "$SRC"; }

echo "== target ($SIZE ext4)"
rm -f "$IMG"
truncate -s "$SIZE" "$IMG"
mkfs.ext4 -q -L fedora_root -b 4096 "$IMG"
sudo mount -o loop "$IMG" "$DST"

echo "== copy root, var, home"
sudo cp -a "$SRC"/root/. "$DST"/
sudo cp -a "$SRC"/var/. "$DST"/var/
sudo cp -a "$SRC"/home/. "$DST"/home/
sudo rm -rf "$DST"/boot/* "$DST"/lost+found/* 2>/dev/null || true

echo "== fstab, selinux, dnf, hostname"
sudo tee "$DST"/etc/fstab >/dev/null <<'EOF'
# Fedora on the userdata partition (UFS sda34); kernel mounts it as root=.
PARTLABEL=userdata  /  ext4  x-systemd.growfs,defaults,noatime  0 1
EOF
# The haydn kernel has no SELinux; keep userspace from trying to relabel.
sudo sed -i 's/^SELINUX=.*/SELINUX=disabled/' "$DST"/etc/selinux/config
sudo rm -f "$DST"/.autorelabel
grep -q '^excludepkgs=' "$DST"/etc/dnf/dnf.conf ||
	printf '%s\n' '# haydn: the kernel is the linux-next build flashed to boot_a/vendor_boot_a' \
		'excludepkgs=kernel kernel-core kernel-modules* kernel-uki* grub2* shim*' |
	sudo tee -a "$DST"/etc/dnf/dnf.conf >/dev/null
echo haydn | sudo tee "$DST"/etc/hostname >/dev/null

echo "== kernel modules $KREL"
sudo tar xzf "$K/modules.tar.gz" -C "$DST" --no-same-owner
sudo depmod -b "$DST" "$KREL"

echo "== firmware"
# Fedora's own files are .xz. The kernel tries the uncompressed name first, so
# the phone's files win, also after a linux-firmware update.
sudo cp -r --no-preserve=mode,ownership "$FIRMWARE"/usr/. "$DST"/usr/

echo "== rmtfs EFS copies (never the real partitions)"
sudo install -d -m700 "$DST"/var/lib/rmtfs-copy
sudo install -m600 "$EFS"/modem_fs{1,2,g,c} "$DST"/var/lib/rmtfs-copy/

echo "== Fedora packages (aarch64, no scriptlets)"
# Only what the first boot needs. Bigger packages drag in a partial KDE upgrade
# here, with its scriptlets skipped: install those on the phone.
sudo podman run --rm -v "$DST":/sysroot:z docker.io/library/fedora:44 \
	dnf -y -q --forcearch=aarch64 --installroot=/sysroot --use-host-config \
	--setopt=tsflags=noscripts --setopt=install_weak_deps=False \
	install rmtfs tqftpserv qrtr iw qbootctl

echo "== overlay"
# Install file by file: only touch the overlay's own files, never the Fedora
# symlinks next to them (their absolute targets would resolve on the *host*).
OV=$R/scripts/fedora/overlay
(cd "$OV" && find . -type f -printf '%P\n') | while IFS= read -r f; do
	case $f in
	usr/local/bin/*) m=755 ;;
	*.nmconnection) m=600 ;;
	*) m=644 ;;
	esac
	sudo install -D -o root -g root -m "$m" "$OV/$f" "$DST/$f"
done
UNITS=$(cd "$OV" && ls etc/systemd/system/*.service)
for b in rmtfs qbootctl; do
	p=$(cd "$DST" && ls usr/bin/$b usr/sbin/$b 2>/dev/null | head -1)
	[ -n "$p" ] || { echo "missing $b binary" >&2; exit 1; }
	for u in $UNITS; do sudo sed -i "s#/usr/s\?bin/$b #/$p #" "$DST/$u"; done
done

echo "== ssh key for root (key only; sshd also listens on Wi-Fi)"
sudo install -d -m700 "$DST"/root/.ssh
sudo install -m600 "$PUBKEY" "$DST"/root/.ssh/authorized_keys

echo "== systemd units"
SC="sudo systemctl --root=$DST"
$SC enable haydn-usb-gadget.service sshd.service tqftpserv.service \
	rmtfs-efs-copy.service qbootctl-mark-successful.service
# serial-getty@ttyGS0 is started by 63-haydn-ttygs0.rules when the port exists.
$SC enable wifi-regdom.service 2>/dev/null || true
# The packaged rmtfs.service serves the real EFS partitions: never run it.
$SC mask rmtfs.service
# userdata is already the whole partition; repart only fails at every boot.
$SC mask systemd-repart.service
# Services that only fail or waste time on this phone.
$SC disable abrtd.service abrt-journal-core.service abrt-oops.service \
	abrt-vmcore.service abrt-xorg.service vmtoolsd.service smartd.service \
	mdmonitor.service auditd.service audit-rules.service 2>/dev/null || true

echo "== shrink + sparse"
sudo umount "$DST"
e2fsck -fy "$IMG" >/dev/null || [ $? -le 1 ]
resize2fs -M "$IMG" >/dev/null
blocks=$(dumpe2fs -h "$IMG" 2>/dev/null | awk -F: '/^Block count/{print $2+0}')
truncate -s $((blocks * 4096)) "$IMG"
img2simg "$IMG" "$OUT"/fedora-haydn.simg

( cd "$OUT" && sha256sum fedora-haydn.simg > SHA256SUMS.rootfs )
ls -lh "$IMG" "$OUT"/fedora-haydn.simg
echo "done"
