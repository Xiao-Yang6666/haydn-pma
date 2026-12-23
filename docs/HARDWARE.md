# Hardware notes

What was learned while bringing up mainline Linux on this phone, mostly things
the device tree and the drivers do not explain. The board DTS is in
`kernel/patches/0016-haydn-dts.patch`.

## Boot

- The boot images use header v3. `boot_a` holds the gzip kernel,
  `vendor_boot_a` the DTB, ramdisk and command line.
- The bootloader appends its own options. If the command line has no `root=`,
  that includes `ro init=/init`, which needs an initramfs.
- The early console is `earlycon=qcom_geni,0x98c000`. The downstream name
  `msm_geni_serial` silently gives no output. `ttyMSM0` also needs
  `&qupv3_id_0` enabled.
- **GPIO 52-59 are protected.** Reading one hangs the SoC, and gpiolib reads
  every pin's direction at probe. Hence `gpio-reserved-ranges = <52 8>`.
- Partitions: `boot_a` = sde12, `vendor_boot_a` = sde23, `userdata` = sda34,
  `oops` = sda15. Use `/dev/disk/by-partlabel/`.

## Display

Samsung EA8079, 1080x2400, 120 Hz, DSI command mode with DSC 1.1 (540x8 slices,
8 bpp). TE is GPIO 82, reset GPIO 24. Supplies: `pm8350c_l12` (1.88 V),
`pm8350c_l13` (3.0 V), AVDD switched by GPIO 12.

- The init sequence must end with a non-zero brightness (register 0x51).
- Do not send a second PPS: the one in the vendor init sequence is right.
- The camera hole is a 49 px circle centred at (540, 52). The screen corners
  have a 126 px radius.

## Touch

FocalTech FT5652 on SPI (`spi11`, 6 MHz), IRQ GPIO 23, reset GPIO 22, VDD
switched by GPIO 132, I/O `pm8350c_l2`. It speaks FocalTech's own framed SPI
protocol, so `edt-ft5x06` cannot drive it.

- Read the report as **one 90-byte burst from register 0x01**. Shorter reads
  return all 0xff with a valid CRC and leave the interrupt asserted. A burst
  from 0x00 always decodes as "no touch".
- Use a falling edge interrupt. A level interrupt can storm.
- Do not reset the chip at probe. Right after a reset it answers junk IDs.
- Coordinates are 16x the panel resolution.
- `/sys/kernel/debug/focaltech_fts` shows the state and gives register access.

## Wi-Fi and Bluetooth

The chip is a WCN6851, an early WCN6855 that reports hw1.1, on PCIe0 (Gen2 x1).

- `vddaon` is `pmr735a_s2`, not `pm8350_s11`. With the wrong rail the PCIe link
  never trains.
- **The modem must be running for good Wi-Fi reception.** Without it RX is
  30-50 Mbit/s with many frame errors; with it about 190 Mbit/s.
- The modem only authenticates when the rmtfs buffer lies outside its own
  region: `0x9f000000`, 3 MiB.
- The firmware must be the phone's. linux-firmware's `amss.bin` does not boot
  this chip. With `num_vdevs = 4` the phone's firmware crashes.
- The board file is `bd_k11gl_2.elf`.
- The board's default country is CN, which hides 5 GHz channels 100-144. Patch
  0005 lets `iw reg set` override it.
- Bluetooth uses a 4-wire UART on GPIO 68-71. `hci_qca` has to wait for the
  power sequencer (patch 0004).
- Do not raise the Wi-Fi supply voltages at boot, it panics. `pm8350_s12` also
  feeds the UFS supply. It made no difference to speed either.

## Audio

WCD9380 codec on SoundWire, two CS35L41 amplifiers on I2C8 (loudspeaker and
earpiece).

- The amplifiers are on the **tertiary** MI2S: GPIO 120 (SCK), 122 (WS), 121
  and 124 (data). They listen on data line 1.
- They need the bit clock rate set as PLL reference (patch 0008), otherwise
  they never power up.
- The microphone is DMIC0 on the VA macro: `arecord -D hw:0,2 -c 1 -r 48000`.
- The working mixer setup is the UCM profile in the overlay.

## Camera

| Module | Sensor | Mainline driver |
|---|---|---|
| ultra-wide | Sony IMX355 | yes |
| main | Samsung S5KHM2, 108 MP | no |
| macro | Samsung S5K5E9YX04 | no |
| front | Samsung S5K3T2 | no |

IMX355: CCI1 master 1, address 0x1a, CSIPHY1, MCLK3 (GPIO 103), reset GPIO 117,
rails `pm8008i_l4`, `pm8350c_l10` and `pm8008i_l6`.

- GPIO 33 must be high before the PM8008 camera PMIC answers. Its interrupt
  pin is not connected (patch 0010).
- The CAMSS IOMMU entry must be `<&apps_smmu 0x800 0x440>`. The per-stream list
  used on SM8250 resets the phone at the first frame.
- Lanes count from 1 on both ends of the CSIPHY link.
- For raw capture the pixel format is `pRAA`. Another Bayer order makes
  `STREAMON` fail with `EPIPE`.
- `rotation = <270>` is right.

Raw test, as root on the phone, then on the PC:

```sh
sh capture-imx355.sh /tmp/frame.raw
python3 scripts/camera/raw10_2png.py frame.raw frame.png 3280 2464 4112 RGGB
```

The flash LED is on channel 2 of the PM8350C flash controller
(`/sys/class/leds/white:flash-0`). The other channels are not connected.

## Vibration

LRA on the PM8350B haptics block, driven by an input force-feedback driver
(patch 0003): 1670 mV, 5.88 ms period. The boost supply is switched through the
PMK8350 SDAM, so `CONFIG_NVMEM_SPMI_SDAM` is needed.

## Sensors

LSM6DST accelerometer and gyroscope, TCS3701/TCS3408 light and proximity, all
behind the SLPI. They need `hexagonrpcd`, `libssc`, and `iio-sensor-proxy` built
with libssc support. Fedora has neither of the first two.

- `hexagonrpcd` serves a flat tree. `extract.sh` puts the vendor configuration
  in `/usr/share/qcom/sm8350/xiaomi/haydn`. The registry
  (`sensors/registry/registry` on the `persist` partition) is specific to each
  phone and is not collected.
- The service also has to provide `socinfo` files (`soc_id` 415, `hw_platform`
  MTP, ...) that mainline does not expose.
- `/dev/fastrpc-*` needs a udev rule to be usable by the service's user.
- The vendor mount matrix is all zeros. The right one is minus identity.

## NFC

NXP SN100 on I2C15, address 0x28, IRQ GPIO 87, enable GPIO 62, firmware GPIO 86.
The driver binds, but the chip does not acknowledge I2C. The missing piece may
be its reference clock (CLKREQ is GPIO 63) or a firmware download.

## Power

Interconnect and power votes stay at the boot maximum until every consumer has a
driver. That is why the video clock controller and crypto engine drivers are
enabled in `haydn.config`, and why `&ice` is disabled in the DTS. Check with:

```sh
grep -L 1 $(find /sys/devices -name state_synced)   # should print nothing
```

Do not enable `&cdsp`: it hung the boot when it was tried.
