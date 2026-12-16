# Xiaomi Mi 11i (haydn / SM8350) mainline postmarketOS bring-up

Working notes, kernel patch tracking and on-device test scripts for the
mainline Linux port of the Xiaomi Mi 11i (`haydn`, SM8350, aka Redmi K40
Pro / Mi 11X Pro) running postmarketOS.

## Status (December 2026)

Mainline **7.3.0** boots and is usable on hardware:

- **Display**: MSM DRM (DPU 7.0, DSI 5nm) + Samsung EA8079 DSC panel.
- **Touch**: FocalTech FT5652 over SPI, calibrated.
- **Storage / USB**: UFS, USB composite gadget (NCM + ACM).
- **Wi-Fi / Bluetooth**: WCN6855 (ath11k + hci_qca).
- **Audio**: WCD938x + two CS35L41 amplifiers on the tertiary MI2S.
- **Haptics**: PM8350B HV haptics driver.
- **Sensors**: LSM6DST accelerometer/gyro + ambient light through the
  SLPI (`hexagonrpcd` + libssc); screen rotation mount matrix fixed.
- **Camera**: SM8350 CAMSS (Spectra 580) working; the Sony IMX355
  ultra-wide captures 3280x2464 RAW10 frames. The main S5KHM2, macro
  S5K5E9YX04 and front S5K3T2 still need mainline drivers.
- **NFC**: NXP SN100 is detected by `neard`, but the chip does not answer
  NCI yet (needs the vendor firmware-download handshake).
- **Modem**: blocked on TrustZone PAS authentication.

## Repositories

- Kernel/device packages: <https://github.com/awoimbee/pmaports-haydn>
  (branch `xiaomi-haydn-testing`).
- Same repository, branch `mr-docs`: the published documentation mirror.
- This repository: the lab notebook, scripts and initial merge-request
  patches.

## Layout

```
docs/         bring-up notes, per-subsystem status (start with NOTES.md)
scripts/
  phone/      on-device test / capture / recovery scripts (POSIX sh)
  wsl/        host-side build helpers (DTB, boot images, raw conversion)
  windows/    PowerShell helpers (USB, serial, flashing)
mr/           initial merge-request patches and description
RECOVERY.md   what to do if the phone hangs during bring-up
STOCK.md      going back to Android (LineageOS 23.2) and where the backups are
```

Local-only (git-ignored) folders: `images/` (known-good pmOS boot images,
firmware, EFS backup), `stock/` (Android images, ROM, full partition dump),
`archive/` (old debug captures). The WSL side lives in `~/code/haydn/`
(`linux-sm8250-7.3.0`, `pmaports`, `pmbootstrap`, `haydn-pmos` = private
device-dump repo).

The device dump, vendor firmware, boot images, build outputs and personal
test pictures are deliberately **not** part of this repository.

## Using the scripts

The Windows and WSL helpers expect the phone password in the
`PHONE_PASS` environment variable (it is not stored in the repo):

```powershell
$env:PHONE_PASS = '...'
.\scripts\windows\phonectl.ps1 -Script .\scripts\phone\some-script.sh
```

```sh
export PHONE_PASS='...'
scripts/wsl/phone.sh run scripts/phone/some-script.sh
```

The phone is reachable at `172.16.42.1` over the USB NCM gadget.

## Capturing a photo (ultra-wide)

```sh
sh scripts/phone/capture-imx355.sh /tmp/frame.raw     # on the phone
python3 scripts/wsl/raw10_2png.py frame.raw frame.png 3280 2464 4112 RGGB
```

See `docs/CAMERA.md` for the full pipeline, kernel patches and limitations.

## Recovery

`RECOVERY.md` describes the fastboot recovery path and
`scripts/windows/recover-fastboot.ps1` restores the last known-good boot
and vendor_boot images.
