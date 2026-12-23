# Fedora KDE Plasma Mobile on haydn

The userspace is the official Fedora 44 KDE Mobile image. The kernel is
linux-next (`kernel/TAG`) with the patches in `kernel/patches/`. Fedora's own
kernels cannot boot this phone, so `dnf` is set to skip kernel, grub and shim
packages. Everything else updates normally with `dnf upgrade`.

## How it boots

- `boot_a`: the gzip kernel, nothing else.
- `vendor_boot_a`: the DTB, the command line, and an empty ramdisk. UFS, ext4
  and devtmpfs are built in, so the kernel mounts `userdata`
  (`root=PARTLABEL=userdata`) and starts systemd. There is no initramfs, grub or
  dracut.
- `userdata`: one ext4 filesystem, grown to the full partition on first boot.
- SELinux is off, because the kernel is built without it.

> **Not tested yet with linux-next.** The same layout (empty ramdisk, direct
> `root=`) booted Fedora with the previous kernel. The phone currently runs an
> older `vendor_boot` that goes through a postmarketOS initramfs before handing
> over to Fedora; that image is not in this repository. Keep it as a fallback
> when flashing the new pair for the first time.

## Build

You need Linux or WSL with clang, lld, llvm, make, bison, flex, bc and the
OpenSSL and elfutils headers for the kernel, and sudo, podman, btrfs, e2fsprogs,
zstd and img2simg for the rest. Allow about 60 GB of disk space.

### 1. Kernel

```sh
kernel/build.sh
```

It fetches the linux-next tag into `~/haydn/linux-next-build`, applies the
patches and writes `boot.img`, `vendor_boot.img` and `modules.tar.gz` to
`build/out/`. The patches are applied without committing them, because a commit
would change the kernel release and with it the module directory. If the tag is
gone from linux-next, set `KERNEL_REMOTE` to a tree that still has it, such as
linux-next-history.

### 2. Firmware

```sh
scripts/firmware/extract.sh
```

It needs `stock/partitions/{modem,bluetooth}_a.img.zst` and a LineageOS zip in
`stock/lineage/`, both from your own phone (see `STOCK.md`), and writes to
`build/firmware/`. `firmware.sha256` lists the files this port was tested with.

### 3. Modem EFS copies

The modem needs its EFS partitions, and Wi-Fi needs the modem. To keep the real
partitions safe, the phone only ever uses file copies of them. They contain the
IMEI: never publish them. Make them once from your own dump:

```sh
mkdir -p images/efs-backup
zstd -d stock/partitions/modemst1.img.zst -o images/efs-backup/modem_fs1
zstd -d stock/partitions/modemst2.img.zst -o images/efs-backup/modem_fs2
zstd -d stock/partitions/fsg.img.zst      -o images/efs-backup/modem_fsg
zstd -d stock/partitions/fsc.img.zst      -o images/efs-backup/modem_fsc
```

### 4. Root filesystem

```sh
ssh-keygen -t ed25519 -f ~/.ssh/haydn_phone      # once
scripts/fedora/build-rootfs.sh
```

It downloads the Fedora image (2.8 GB, checksum verified) and writes
`build/out/fedora-haydn.simg`. Set `PUBKEY` if your key is elsewhere.

## Flash

This erases everything on `userdata`. Enter fastboot (`RECOVERY.md`), then from
the repository folder:

```powershell
fastboot flash boot_a        build/out/boot.img
fastboot flash vendor_boot_a build/out/vendor_boot.img
fastboot flash userdata      build/out/fedora-haydn.simg
fastboot set_active a
fastboot reboot
```

Never run `fastboot -w` or `erase`, and never write `vbmeta`, `dtbo` or the
firmware partitions.

Plasma Setup creates the user at first boot. The image has both Plasma Desktop
and Plasma Mobile: pick **Plasma Mobile** once in the login screen's session
menu.

Then, on the phone, update Fedora and add the camera app and tools:

```sh
sudo dnf upgrade
sudo dnf install plasma-camera libcamera-tools v4l-utils
```

## Update only the kernel

From the running phone, without touching the data. Copy `boot.img`,
`vendor_boot.img` and `modules.tar.gz` to `/var/tmp`, then as root:

```sh
cd /var/tmp
tar xzf modules.tar.gz -C / --no-same-owner
rm -rf /lib/modules/$(uname -r)/updates          # modules added by hand, if any
depmod -a $(tar tzf modules.tar.gz | head -1 | cut -d/ -f4)
for p in boot vendor_boot; do
	dd if=$p.img of=/dev/disk/by-partlabel/${p}_a bs=1M conv=fsync
	cmp -n $(stat -c %s $p.img) $p.img /dev/disk/by-partlabel/${p}_a && echo "$p ok"
done
```

Reboot only when both say `ok`, and keep the previous pair of images on the PC.
A kernel that hangs can only be replaced from fastboot.

## What the overlay adds

`scripts/fedora/overlay/` is copied over the Fedora image.

- **USB network and serial**: `haydn-usb-gadget.service` creates an NCM + ACM
  gadget early in boot. The phone is `172.16.42.1` and gives the PC
  `172.16.42.2`. A login runs on the serial port. `haydn-usb-reset.service`
  resets the USB controller once boot has finished, and on replug. Without that
  the controller never sees the PC. It must not run earlier, that hung the
  phone.
- **ssh**: keys only. Root accepts the key given at build time, over USB
  (`root@172.16.42.1`) and Wi-Fi (`root@haydn.local`).
- **Modem**: `rmtfs-efs-copy.service` serves the EFS copies and starts the
  modem. Fedora's `rmtfs.service`, which uses the real partitions, is masked.
- **Bluetooth address**: `haydn-bt-addr.service` sets a fixed address derived
  from the serial number. Without one BlueZ ignores the controller.
- **Wi-Fi**: `wifi-regdom.service` sets the country to **FR**; change it if you
  live elsewhere. Wi-Fi power saving is off.
- **Slot**: `qbootctl-mark-successful.service` marks slot A as good.
- **Power key**: a short press does nothing on the login screen, a long press
  powers off.
- **No suspend**: it takes Wi-Fi and USB down, fails after more than a minute
  and leaves the phone offline. The screen still turns off.
- **Audio and camera**: the UCM profile, and a WirePlumber rule that hides the
  raw camera nodes.
- `10-haydn.preset` keeps the services enabled. First boot runs
  `systemctl preset-all`, which disables anything not listed in a preset.

## Known problems

- **Sound is unreliable.** The WCD9380 fails to initialise at every boot
  (`Slave 1 initialization failed: -5`), and on 4 of 5 boots checked there was
  no sound card. When there is one, the first playback can deadlock:
  `swrm_runtime_suspend()` waits for the SoundWire interrupt thread, which waits
  for the suspending controller to resume.
- **Idle power is about 2 W** with the screen off. The SoC never enters its deep
  idle states: the `cxsd`, `aosd` and `ddr` counters stay at 0. The command line
  still has `clk_ignore_unused pd_ignore_unused`.
- **Camera**: Fedora's libcamera 0.7.2 has no IMX355 tuning, so colours use
  generic defaults. As root `cam` fails, because the 32 MB CMA heap is too
  small; the logged-in user works. `plasma-camera` has not been tried in a
  session yet.
- **Sensors** do not work, see [HARDWARE.md](HARDWARE.md#sensors).
- **Windows firewall** blocks connections from the phone to the PC. Connections
  from the PC to the phone work.
