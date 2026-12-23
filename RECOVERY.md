# When the phone does not boot

The bootloader does not fall back to the other slot after a hang, so a bad
kernel or DTB has to be replaced by hand from fastboot. Fastboot itself is not
touched by anything in this repository.

## Enter fastboot

1. Unplug USB.
2. Hold **Volume Down + Power** for 10-15 s until the screen shows `FASTBOOT`.
   Keep holding through the "unlocked" warning.
3. Plug USB back in and check: `fastboot devices` prints a serial number.

`reboot bootloader` does not work from this kernel. The buttons are the only
way in.

## Flash the last images that worked

```powershell
fastboot flash boot_a        boot.img
fastboot flash vendor_boot_a vendor_boot.img
fastboot reboot
```

Keep a copy of every pair that booted. Only write `boot_a`, `vendor_boot_a` and
`userdata`: never `erase`, never `-w`, never a firmware partition.

## Find out what happened

- The USB network and ssh come up about 20-30 s after power-on, also when the
  screen stays black.
- The previous boot's log, if it got as far as systemd: `journalctl -b -1`.
- Kernel panics are **not** saved anywhere yet. The bootloader passes `mtdoops`
  options for the `oops` partition, but `block2mtd` and `mtdoops` are modules
  that nothing loads.
- ramoops does not work: the bootloader initialises the memory again at every
  reset.
- To boot with a different command line, build another `vendor_boot.img`:
  `scripts/mkbootimg.py vendor_boot board.dtb out.img extra options`.

## Known ways to hang this phone

- Reading a TLMM pin in 52-59. Keep `gpio-reserved-ranges = <52 8>`.
- Resetting the USB controller early in boot.
- Raising the Wi-Fi supply voltages through `regulator-min-microvolt` at boot.
- A camera `iommus` entry other than `<&apps_smmu 0x800 0x440>`.
