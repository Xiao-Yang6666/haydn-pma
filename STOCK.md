# Going back to Android (stock = LineageOS 23.2 + Magisk)

Before the port, the phone ran **LineageOS 23.2** (Android 16, nightly
2026-10-20), rooted with **Magisk**. Not MIUI/HyperOS: no Xiaomi fastboot ROM
is kept here. If you want real MIUI, download the haydn fastboot ROM from
Xiaomi and flash it with MiFlash. That wipes everything and relocks nothing.

Everything needed lives in `stock/` (git-ignored, local only):

```
stock/
  flash/        the four slot-A images to go back to Android, ready for fastboot
    boot_a.img          = Lineage boot patched by Magisk (what was installed)
    vendor_boot_a.img   = Lineage vendor_boot (also holds Lineage Recovery)
    dtbo_a.img          = Lineage dtbo
    vbmeta_a.img        = vbmeta_a partition as dumped
    SHA256SUMS
  lineage/
    lineage-23.2-20261020-nightly-haydn-signed.zip   full ROM (sideload)
    boot.img, vbmeta.img                             unrooted Lineage images
  partitions/   zstd dump of EVERY slot-A + shared partition (2026-11-15), SHA256SUMS
```

There is a second copy on the phone, in `/home/arthur/haydn-stock` (readable by
that user only). It is on `userdata`, so **flashing `userdata` or wiping data
erases it**: it does not replace the copy on the PC. The partition dump is also
in the private repo `awoimbee/haydn-pmos`.

> **Never flash anything from `partitions/` except to repair it.** `modemst1`,
> `modemst2`, `fsg` and `persist` hold this phone's IMEI and calibration. They
> are irreplaceable, so the copies exist only for disaster recovery. Do not
> share them.

## What the port changed

Only `boot_a`, `vendor_boot_a` and `userdata` were written (plus `dtbo_a`
during early tests, restored since). `super` (the Lineage system) and the
firmware partitions were never touched.

## Restore

Enter fastboot (Power + Vol Down, see `RECOVERY.md`), then from PowerShell:

```powershell
$fb = '.\tools\platform-tools\fastboot.exe'   # from the repository folder
$s  = '.\stock'
& $fb devices
& $fb --set-active=a
& $fb flash boot_a        "$s\flash\boot_a.img"
& $fb flash vendor_boot_a "$s\flash\vendor_boot_a.img"
& $fb flash dtbo_a        "$s\flash\dtbo_a.img"
& $fb flash vbmeta_a      "$s\flash\vbmeta_a.img"
```

`userdata` currently holds Fedora, so Android cannot use it as-is. Pick one:

**A. Quick (keeps the installed Lineage system):** wipe data and boot.

```powershell
& $fb -w          # formats userdata + metadata: destroys the Fedora install
& $fb reboot
```

**B. Clean reinstall (recommended if A bootloops):** boot Lineage Recovery
(it is inside `vendor_boot_a`), factory reset, then sideload the ROM.

```powershell
& $fb reboot recovery
# On the phone: Factory reset > Format data, then Apply update > Apply from ADB
$adb = '.\tools\platform-tools\adb.exe'
& $adb sideload "$s\lineage\lineage-23.2-20261020-nightly-haydn-signed.zip"
```

After a sideload, Lineage boots unrooted. To root it again, patch
`stock/lineage/boot.img` in the Magisk app, or flash `stock/flash/boot_a.img`
(already patched, Magisk 30.7) to `boot_a`.

Not yet tested end-to-end since the port: check `fastboot devices` and
the hashes in `flash/SHA256SUMS` before flashing.
