# Fedora on the Xiaomi Mi 11i (haydn)

Everything needed to build and flash **Fedora 44 KDE Plasma Mobile** with a
**mainline (linux-next) kernel** on the Xiaomi Mi 11i / Redmi K40 Pro+
(`haydn`, Snapdragon 888 / SM8350).

## What works

| | State |
|---|---|
| Display (120 Hz), brightness, GPU, touch | works |
| UFS storage, battery, charging, USB-C | works |
| USB network (172.16.42.1), serial console, ssh | works |
| Wi-Fi (2.4 and 5 GHz), Bluetooth | works |
| Ultra-wide camera (Sony IMX355) | works in libcamera |
| Vibration, camera flash LED | driver included; not retested on Fedora |
| Sound | **unreliable**: the sound card is missing on most boots |
| Sensors (rotation, light) | not on Fedora yet, `hexagonrpcd` is not packaged |
| Main, macro and front cameras | no mainline driver |
| NFC | chip detected, does not answer |
| Suspend | does not work, so it is disabled |

See [docs/FEDORA.md](docs/FEDORA.md) for known problems, and for what has not
been tested on the phone yet.

## Build

On Linux or WSL:

```sh
kernel/build.sh                  # linux-next + patches -> boot.img, vendor_boot.img, modules
scripts/firmware/extract.sh      # firmware from your own phone's partitions
scripts/fedora/build-rootfs.sh   # Fedora image -> fedora-haydn.simg
```

Results go to `build/out/`. Flashing is described in
[docs/FEDORA.md](docs/FEDORA.md#flash).

## Layout

```
kernel/            TAG (linux-next version), patches/, haydn.config, build.sh
scripts/
  mkbootimg.py     makes boot.img and vendor_boot.img
  fedora/          rootfs build and the files it adds to Fedora (overlay/)
  firmware/        firmware extraction and expected hashes
  camera/          raw capture test
docs/
  FEDORA.md        build, flash, services, known problems
  HARDWARE.md      pins, rails, protocols and traps found during bring-up
RECOVERY.md        when the phone does not boot
STOCK.md           going back to Android
```

Not in the repository, because it is proprietary or specific to one phone:
firmware, modem EFS copies, Android partition dumps, ssh keys. The scripts
expect them in the git-ignored folders `stock/`, `images/efs-backup/` and
`build/`.

The earlier work on Linux 7.3 and postmarketOS is in the git history, up to
commit `f537d7c`.

## Patches

`kernel/patches/` holds one patch per topic, applied in the order of `series`.
Each one names its author. Those by Vladimir Zapolskiy (camera) and Dmitry
Baryshkov (Wi-Fi) are pending upstream and link to the mailing list; local
changes to them are listed in the header.
