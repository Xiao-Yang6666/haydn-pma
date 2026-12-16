# Fedora KDE Plasma Mobile on haydn

Replaces the postmarketOS userspace with **Fedora 44 KDE Plasma Mobile**
(official `Fedora-KDE-Mobile-Disk-44-1.7.aarch64.raw.xz`). The kernel stays the
haydn mainline 7.3.0 build (r19 kernel, r20 DTB). No Fedora kernel can boot this
phone, so `dnf` is set to exclude kernel, grub and shim packages.

## How it boots

- `boot_a` = `images/fedora/boot-r19.img`, the same kernel as pmOS r19.
- `vendor_boot_a` = `images/fedora/vendor_boot-fedora-r20.img`, the r20 DTB
  with an **empty ramdisk** and this command line:
  `... root=PARTLABEL=userdata rootfstype=ext4 rootwait rw`.
  UFS, ext4 and devtmpfs are built into the kernel, so it mounts `userdata`
  itself and starts systemd. There is no initramfs and no dracut.
- Currently flashed instead: `images/fedora/vendor_boot-pmosinit-fedora-r20.img`.
  It is the r20 pmOS vendor_boot (pmOS initramfs) with
  `pmos_root_uuid=99c1f447-021b-46ef-86f1-d8a880168395` (the Fedora ext4 UUID).
  The initramfs mounts Fedora and hands over to its systemd. If that fails, it
  drops to the telnet debug shell (172.16.42.1:23) instead of locking you out.
- `userdata` holds one ext4 filesystem (label `fedora_root`). `x-systemd.growfs`
  grows it to the full 222 GiB on first boot.
- SELinux is disabled, because the kernel is built without it.

## Build (WSL)

```sh
bash scripts/fedora/build-rootfs.sh
python3 scripts/fedora/vb-fedora.py images/pmos/vendor_boot-r20-camrot.img \
        images/fedora/vendor_boot-fedora-r20.img
```

`build-rootfs.sh` copies the btrfs root/var/home subvolumes of the Fedora image
onto ext4. Then it adds:

| What | From |
|---|---|
| kernel modules 7.3.0 | `images/pmos/modules-r19.tar.gz` |
| haydn firmware (adsp/cdsp/slpi/modem/ipa, ath11k BDF, BT) | `firmware/` |
| GPU zap shader | `images/pmos/a660/` |
| CS35L41 amp firmware | `images/pmos/cs35l41-firmware.tar.gz` |
| modem EFS **copies** for rmtfs | `images/efs-backup/` -> `/var/lib/rmtfs-copy` |
| UCM, WirePlumber CAMSS rule | `pmaports/device/testing/*haydn*` |
| `rmtfs tqftpserv qrtr iw qbootctl` | Fedora 44 aarch64 (`podman` + `dnf --installroot`) |
| overlay | `scripts/fedora/overlay/` |

Overlay services:

- `haydn-usb-gadget.service` (early boot): NCM + ACM gadget, VID/PID
  1209:0001 (the IDs Windows already has drivers bound to from pmOS). When
  the pmOS initramfs already made a gadget, it keeps that one.
- `haydn-usb-reset.service`, started by `61-haydn-usb-reset.rules` when the
  USB-C firmware reports a partner (at boot and on replug), after
  `multi-user.target`: unbinds and binds the USB controller driver, adds the
  ACM function if missing, and rebinds the gadget. Without it the controller
  sits with the link suspended after boot and never sees the PC, even across a
  replug. The driver is `dwc3` on 7.3.0 and `dwc3-qcom` on linux-next (the
  glue and core were merged into one device). Resetting **early** in boot hung
  linux-next once, so it waits for the end of boot. It skips the reset when
  the link is already `configured`; `HAYDN_FORCE_RESET=1` overrides that.
- USB network: NetworkManager ignores gadget interfaces by default
  (`85-nm-unmanaged.rules`); `conf.d/usb0-managed.conf` makes it manage
  `usb0`. The `usb0` connection is shared mode at **172.16.42.1**, and dnsmasq
  hands the PC an address (`dnsmasq-shared.d/usb0.conf` tries 172.16.42.2
  first). USB networking is up about 30 s after power-on.
- ssh is keys only (`sshd_config.d/10-haydn-keys-only.conf`). Root uses
  `~/.ssh/haydn_phone`, over USB (`root@172.16.42.1`) or Wi-Fi
  (`root@haydn.local`). The serial login on the ACM port (`ttyGS0`) is started
  by `63-haydn-ttygs0.rules` when the port appears. Enabling it in
  `getty.target` made boot wait 45 s for a port that the pmOS gadget doesn't
  have.
- `haydn-bt-addr.service`, started by `62-haydn-bt-addr.rules`: the DT has no
  `local-bd-address`, so the controller comes up "unconfigured" and BlueZ
  ignores it. This sets a fixed public address derived from the SoC serial
  (02:94:3C:0B:C5:B0 on this phone). pmOS did the same with `bootmac`.
- Power key: `logind.conf.d/10-haydn-powerkey.conf`. Fedora powered the phone
  off on a short press at the login screen; now a short press does nothing
  there and a long press powers off. Plasma Mobile handles the key in a
  session.
- No system sleep: `sleep.conf.d/10-haydn-nosleep.conf`. Suspend has never
  worked on this phone. On linux-next, Plasma's idle suspend took Wi-Fi and
  USB down, failed after 1 min 40 s, and left the phone offline for minutes.
  logind now reports `CanSuspend=no`; the screen still blanks. Remove the file
  once suspend works.
- `rmtfs-efs-copy.service` + `modem-start.sh`: rmtfs serves the EFS from the
  file copies, then starts the modem. That is needed for Wi-Fi RX. Fedora's own
  `rmtfs.service` (which uses the real partitions) is **masked**.
  `etc/udev/rules.d/60-qcom-rmtfs.rules` tags `/dev/qcom_rmtfs_mem*` for
  systemd. Without it the unit's device dependency never shows up, and the
  modem stays offline.
- `tqftpserv`, `wifi-regdom` (FR), Wi-Fi power save off.
- `qbootctl-mark-successful`: marks slot A as booted, so the bootloader does
  not fall back to slot B.

`etc/systemd/system-preset/10-haydn.preset` keeps all of these enabled. The
first boot runs `systemctl preset-all`, which disables every unit that isn't
in a preset file, so without it none of them would start. `systemd-repart` is
masked because it only fails at every boot.

The Wi-Fi board file: the kernel loads `ath11k/WCN6855/hw2.0/board-2.bin`.
`firmware/` holds the wrong 8.8 MB pack there, so the build copies the 179836 B
`hw2.1/board-2.bin` over it.

The first user is created on the phone by **Plasma Setup** at first boot.
The image ships both Plasma Desktop and Plasma Mobile. Pick **Plasma Mobile**
in the session menu on the login screen once; it is remembered.

Output: `~/code/haydn/fedora/out/fedora-haydn.{img,simg}` + `SHA256SUMS`.

## Flash

Put the phone in fastboot (Power + Vol Down, see `RECOVERY.md`), then:

```powershell
$fb = '.\tools\platform-tools\fastboot.exe'
$o  = '\\wsl.localhost\openSUSE-Tumbleweed\home\arthur\code\haydn\fedora\out'
& $fb devices
& $fb flash boot_a        .\images\fedora\boot-r19.img
& $fb flash vendor_boot_a .\images\fedora\vendor_boot-fedora-r20.img
& $fb flash userdata      "$o\fedora-haydn.simg"
& $fb set_active a
& $fb reboot
```

Never run `fastboot -w` or `erase`, and never touch `vbmeta`/`dtbo` or the
firmware partitions.

## Going back

- pmOS: flash `images/pmos/boot-r19.img`, `vendor_boot-r20-camrot.img` and the
  pmOS rootfs `images/pmos/xiaomi-haydn.img` to `userdata` (FLASH-PHOSH.md).
- Android: `STOCK.md`.

## linux-next

`images/fedora/boot-next1.img` (= `images/pmos/boot-rnext1.img`,
7.4.0-rc7-next-20261215) and `vendor_boot-pmosinit-fedora-next1.img` (the
pmOS-initramfs Fedora vendor_boot with the linux-next DTB swapped in by
`vb-swap-dtb.py`). The modules come from `images/pmos/modules-rnext1.tar.gz`
(extract to `/`, then `depmod -a <release>`). `scripts/phone/next-prep.sh` adds
the `WCN6855/hw1.1` firmware links and the `ucm2/conf.d/sm8350` link. Both
kernels' modules can be installed side by side.

The first boot worked: Wi-Fi (5 GHz), modem, ADSP/SLPI, sound card, Plasma.
The camera does not probe on the linux-next DT (`qcom-camss: Unsupported bus
type 2`). The second boot, with the USB reset still running early in boot,
hung with a black screen and left no journal. The phone is back on 7.3.0
(`boot-r19.img` + `vendor_boot-pmosinit-fedora-r20.img`). With the reset moved
after `multi-user.target`, linux-next boots fine (2026-12-16): USB ssh at
~19 s, serial console, Bluetooth, Wi-Fi 5 GHz, modem, ADSP/SLPI.

**Audio deadlocks on linux-next.** The first playback attempt (WirePlumber)
hangs in D state together with `alsactl`, the SoundWire IRQ thread and a
runtime-PM worker. `swrm_runtime_suspend()` calls `disable_irq()` and waits
for the IRQ thread. The IRQ thread is enumerating a WCD9380 slave
(`sdw_slave_add` from `qcom_swrm_irq_handler`) and waits in `rpm_resume` for
the suspending controller. Just before that: `swrm_wait_for_rd_fifo_avail err
read underflow`, then "Slave 1 initialization failed: -5" on sdw-master-3.
Stacks: `archive/next1-audio-hang.txt`.

Write it from Fedora (verify the readback), or with fastboot:
`fastboot flash boot_a boot-next1.img`,
`fastboot flash vendor_boot_a vendor_boot-pmosinit-fedora-next1.img`.

## Notes

- Windows Firewall blocks traffic *from* the phone to the PC (ping, HTTP).
  `scripts/windows/telnet-push.ps1` pushes files to the pmOS debug shell over
  telnet instead.
- `dnf upgrade` works. `dnf.conf` excludes Fedora kernel, grub and shim
  packages. Firmware updates add `.xz` files next to the haydn ones, but the
  kernel loads the uncompressed files first.

## Not working yet on Fedora (was working on pmOS)

- **Sensors** (accelerometer, light): need `hexagonrpcd` and `libssc`, which
  Fedora doesn't package, plus `iio-sensor-proxy` with libssc support. The
  SLPI config is already staged in `/usr/share/qcom/sm8350/xiaomi/haydn`.
- **Camera**: needs the patched `libcamera` (see `docs/CAMERA.md`).
