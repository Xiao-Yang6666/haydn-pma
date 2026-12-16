#!/bin/bash
# Build a Fedora KDE Plasma Mobile rootfs for the Xiaomi Mi 11i (haydn).
#
# Takes the official Fedora-KDE-Mobile-Disk aarch64 image, copies its btrfs
# root (root/var/home subvolumes) onto an ext4 filesystem (the haydn kernel
# boots it directly, no initramfs), and adds:
#   - the haydn 7.3.0 kernel modules (images/pmos/modules-r19.tar.gz)
#   - haydn firmware (firmware/, a660 zap, cs35l41, EFS copies for rmtfs)
#   - rmtfs, tqftpserv, qrtr, iw, qbootctl from Fedora 44 (aarch64)
#   - USB gadget networking + ssh (key ~/.ssh/haydn_phone.pub), UCM, Wi-Fi tweaks
#
# Output: ~/code/haydn/fedora/out/fedora-haydn.img (raw ext4, label fedora_root)
#         ~/code/haydn/fedora/out/fedora-haydn.simg (Android sparse, for fastboot)
#
# Usage (WSL): bash scripts/fedora/build-rootfs.sh
set -euo pipefail

R=/mnt/c/Users/Arthur/Documents/haydn-pma
W=$HOME/code/haydn/fedora
PMA=$HOME/code/haydn/pmaports/device/testing
RAW=$W/fedora.raw
OUT=$W/out
IMG=$OUT/fedora-haydn.img
SRC=/mnt/fedsrc
DST=/mnt/fedroot
SIZE=${SIZE:-10G}
KREL=7.3.0
MODULES=${MODULES:-$R/images/pmos/modules-r19.tar.gz}
PUBKEY=${PUBKEY:-/mnt/c/Users/Arthur/.ssh/haydn_phone.pub}

mkdir -p "$OUT"
[ -f "$RAW" ] || xz -dkT0 -c "$W"/dl/Fedora-KDE-Mobile-Disk-44-*.aarch64.raw.xz > "$RAW"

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
	printf '%s\n' '# haydn: the kernel is the mainline 7.3.0 build flashed to boot_a/vendor_boot_a' \
		'excludepkgs=kernel kernel-core kernel-modules* kernel-uki* grub2* shim*' |
	sudo tee -a "$DST"/etc/dnf/dnf.conf >/dev/null
echo haydn | sudo tee "$DST"/etc/hostname >/dev/null

echo "== kernel modules $KREL"
sudo tar xzf "$MODULES" -C "$DST" --no-same-owner
sudo depmod -b "$DST" "$KREL"

echo "== firmware"
FW=$DST/usr/lib/firmware
sudo cp -r "$R"/firmware/ath11k "$R"/firmware/qca "$R"/firmware/qcom "$FW"/
sudo cp "$R"/images/pmos/a660/a660_zap.* "$FW"/qcom/sm8350/xiaomi/haydn/
sudo tar xzf "$R"/images/pmos/cs35l41-firmware.tar.gz -C "$FW" --no-same-owner
# Uncompressed haydn files win over Fedora's .xz ones; drop the shadowed ones.
for f in $(cd "$R"/firmware && find ath11k qca qcom -type f); do sudo rm -f "$FW/$f.xz"; done
# The 7.3.0 kernel loads the WCN6851 board file from hw2.0, but firmware/ holds
# the wrong 8.8 MB bdwlan pack there. The working one (from bd_k11gl_2.elf) is
# in hw2.1.
sudo cp "$R"/firmware/ath11k/WCN6855/hw2.1/board-2.bin "$FW"/ath11k/WCN6855/hw2.0/board-2.bin
# Sensor (SLPI) configuration for hexagonrpcd, kept for when it is packaged.
sudo mkdir -p "$DST"/usr/share/qcom/sm8350/xiaomi/haydn
sudo tar xzf "$R"/images/pmos/haydn-hexagonfs.tar.gz -C "$DST"/usr/share/qcom/sm8350/xiaomi/haydn --no-same-owner
sudo chown -R root:root "$FW" "$DST"/usr/share/qcom

echo "== rmtfs EFS copies (never the real partitions)"
sudo install -d -m700 "$DST"/var/lib/rmtfs-copy
sudo install -m600 "$R"/images/efs-backup/modem_fs* "$DST"/var/lib/rmtfs-copy/

echo "== Fedora packages (aarch64, no scriptlets)"
sudo podman run --rm -v "$DST":/sysroot:z docker.io/library/fedora:44 \
	dnf -y -q --forcearch=aarch64 --installroot=/sysroot --use-host-config \
	--setopt=tsflags=noscripts --setopt=install_weak_deps=False \
	install rmtfs tqftpserv qrtr iw qbootctl

echo "== overlay"
sudo cp -r "$R"/scripts/fedora/overlay/. "$DST"/
sudo chmod 755 "$DST"/usr/local/bin/*
sudo chmod 600 "$DST"/etc/NetworkManager/system-connections/usb0.nmconnection
# Only touch the overlay's own files: /etc/systemd/system also holds Fedora
# symlinks with absolute targets, which would resolve to *host* files here.
OV=$(cd "$R"/scripts/fedora/overlay && find . -type f | sed 's#^\./##')
for f in $OV; do
	sudo chown -h root:root "$DST/$f"
	case $f in
	usr/local/bin/*) sudo chmod 755 "$DST/$f" ;;
	*.nmconnection) sudo chmod 600 "$DST/$f" ;;
	*) sudo chmod 644 "$DST/$f" ;;   # files come from NTFS with +x
	esac
done
UNITS=$(cd "$R"/scripts/fedora/overlay && ls etc/systemd/system/*.service)
for b in rmtfs qbootctl; do
	p=$(cd "$DST" && ls usr/bin/$b usr/sbin/$b 2>/dev/null | head -1)
	[ -n "$p" ] || { echo "missing $b binary" >&2; exit 1; }
	for u in $UNITS; do sudo sed -i "s#/usr/s\?bin/$b #/$p #" "$DST/$u"; done
done
# UCM and WirePlumber rules from the pmaports packages.
sudo install -Dm644 "$PMA"/alsa-ucm-conf-xiaomi-haydn/Xiaomi_Mi_11i.conf \
	"$DST/usr/share/alsa/ucm2/conf.d/sm8250/Xiaomi Mi 11i.conf"
sudo install -Dm644 "$PMA"/alsa-ucm-conf-xiaomi-haydn/HiFi.conf \
	"$DST"/usr/share/alsa/ucm2/Xiaomi/Mi11i/HiFi.conf
sudo install -Dm644 "$PMA"/device-xiaomi-haydn/51-camss-hide-raw-nodes.conf \
	"$DST"/usr/share/wireplumber/wireplumber.conf.d/51-camss-hide-raw-nodes.conf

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
( cd "$OUT" && sha256sum fedora-haydn.img fedora-haydn.simg > SHA256SUMS )
ls -lh "$OUT"
echo "done"
