# Sensors (SLPI / fastrpc) — working setup

The sensors are LSM6DST (accelerometer + gyro), TCS3408/TCS3701 (ALS +
proximity), SX932X (SAR), VL53L1 (ToF), BU27030 (ALS) and BU52053 (hall),
all behind the **SLPI** (`remoteproc2`, `/dev/fastrpc-sdsp`).  The sensor
service runs inside the SLPI firmware; the AP talks to it through `libssc`
over QRTR and serves the DSP's configuration/registry files through
`hexagonrpcd`.

Verified working (2026-12-01): accelerometer, gyroscope and ambient light
report live values; `iio-sensor-proxy` exposes `HasAccelerometer` and
`HasAmbientLight`.

## Stack

```
hexagonrpcd hexagonrpcd-systemd hexagonrpcd-udev iio-sensor-proxy
```

`hexagonrpcd-sdsp.service` runs
`hexagonrpcd -f /dev/fastrpc-sdsp -d sdsp -s -R /usr/share/qcom/sm8350/xiaomi/haydn/`
as user `fastrpc`.  `hexagonrpcd-udev` owns `/dev/fastrpc-*` for that user.

The pmaports package `hexagonrpcd-conf-xiaomi-haydn` installs the config,
the systemd drop-in (for `-R`), the `socinfo` values and enables the
service.  It is a dependency of `device-xiaomi-haydn`.

## HexagonFS layout (flat, not Android-shaped)

`hexagonrpcd` maps a **flat** tree under `-R`; it does not accept an
Android-shaped tree (`vendor/etc/...`, `mnt/vendor/persist/...`):

| serve at (`-R` root) | copy from (device) |
|---|---|
| `sensors/config/` | `/vendor/etc/sensors/config/` |
| `sensors/registry/` | `/mnt/vendor/persist/sensors/registry/registry/` (contents) |
| `sensors/sns_reg.conf` | `/vendor/etc/sensors/sns_reg_config` |
| `socinfo/` | values below (shipped by the package) |
| `dsp/sdsp/` | `/vendor/dsp/sdsp/` (empty on haydn, not needed) |

```sh
BASE=/usr/share/qcom/sm8350/xiaomi/haydn
mkdir -p "$BASE/sensors/registry"
cp /vendor/etc/sensors/sns_reg_config        "$BASE/sensors/sns_reg.conf"
cp -r /vendor/etc/sensors/config            "$BASE/sensors/"
cp -r /mnt/vendor/persist/sensors/registry/registry/. "$BASE/sensors/registry/"
chown -R root:fastrpc "$BASE"/sensors "$BASE"/socinfo
chmod -R a+rX        "$BASE"/sensors "$BASE"/socinfo
```

The registry files are mode `0600` on the persist partition: without the
`chown root:fastrpc` + `chmod a+rX` step the DSP gets `Permission denied`
on every registry entry and `sensor_process` crashes in `SNS_REG_TASK`.

## Why `socinfo` is required

`sns_reg.conf` tells the DSP to read six `/sys/devices/soc0` attributes:

```
hw_platform, platform_subtype, platform_subtype_id,
platform_version, soc_id, revision
```

Mainline's `qcom_socinfo` only exposes `family`, `machine`, `revision` and
`soc_id`; the four platform attributes do not exist.  Without them the DSP
falls back to the (unimplemented) `sns_registry_get_property()` reverse
interface, prints

```
Could not find local interface sns_registry
Unsupported handle: 4294967295
```

and the sensor PD aborts.  The package ships the values as plain files in
`/usr/share/qcom/sm8350/xiaomi/haydn/socinfo/` (`soc_id=415`, `MTP`, …),
which `hexagonrpcd` serves at `/sys/devices/soc0/`.

## Verification

```sh
systemctl status hexagonrpcd-sdsp
ssccli --sensor accelerometer --timeout 5
ssccli --sensor gyroscope --timeout 5
ssccli --sensor light --timeout 5
busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy \
    net.hadess.SensorProxy HasAccelerometer
monitor-sensor           # from iio-sensor-proxy, needs a real session
```

`libssc` talks to the SSC QMI service (QRTR service 400).  `/sys/bus/qrtr`
does not exist on mainline SM8350; the service is reached through the
`IPCRTR` rpmsg endpoints, so that is expected.

## Screen rotation / mount matrix

The vendor registry (`lsm6dso_0_platform.placement`) and the sensor config
JSON (`sensors/config/sm8350_lsm6dso_0.json`) ship an **all-zero mount
matrix**.  libssc then falls back to identity and logs:

    Mount matrix provided by firmware is all 0, falling back to identity matrix!

On the Mi 11i the DSP accelerometer/gyro axes are the **negative** of what
iio-sensor-proxy expects (iio-sensor-proxy wants gravity-down: top-up is
-Y).  With the identity matrix the screen rotation and the gyro "up" are
inverted, so the device is always upside down.

Fix: set the accelerometer placement to **-identity** (all three axes
negated), i.e. the first 3x3 matrix is:

    -1  0  0
     0 -1  0
     0  0 -1

in both files, then restart `hexagonrpcd-sdsp` (or reboot).  The helper
`scripts/phone/accel-mount-fix.sh` does this and is called from
`sensor-install.sh`.  After the fix libssc reports the matrix and the
orientation follows the screen; landscape left/right can be checked by
holding the phone with the right edge down (expect `left-up`).

## Boot: fastrpc permissions and start order (2026-12-13)

The sensors had been dead since the 2026-12-05 `apk upgrade`
(hexagonrpcd 0.3.2 -> 0.4.0): `hexagonrpcd-udev` 0.4.0 ships **no udev
rule**, so `/dev/fastrpc-*` stayed `root:root 0600` and the service looped
on `Could not open FastRPC node (/dev/fastrpc-sdsp): Permission denied`.
`iio-sensor-proxy` then reported `HasAccelerometer false` and the screen
never rotated.

`hexagonrpcd-conf-xiaomi-haydn` r2 now installs:

* `/usr/lib/udev/rules.d/70-fastrpc-xiaomi-haydn.rules`:
  `SUBSYSTEM=="misc", KERNEL=="fastrpc-*", GROUP="fastrpc", MODE="0660"`;
* a drop-in `20-wait-device.conf` with
  `Requires=`/`After=dev-fastrpc\x2dsdsp.device`.  The SLPI creates the
  node ~8 s into boot; without the dependency the unit's
  `ConditionPathExists=/dev/fastrpc-sdsp` fails once and is never retried.

Verified after a reboot, phone standing on its long edge, USB-C on the
right: `X=-9.54 Y=-0.04 Z=-1.10 m/s^2`, `monitor-sensor` -> `right-up`,
which is correct.

### Gyroscope axes and offset

libssc applies the firmware mount matrix (the `-identity` above) to the
**accelerometer only**; gyro readings are passed through as the DSP sends
them.  The DSP output is the Android frame (`lsm6dso_0_platform.orient` is
`+x +y +z`, and the accelerometer's pre-matrix values follow the Android
convention), so the gyro axes are right-handed device axes and must **not**
be negated.  At rest on a warm radiator the gyro reads about
`(0.004, 0.026, 0.012) rad/s` (s.d. ~0.015): an uncalibrated bias of up to
1.5 deg/s on Y.  libssc does not use the DSP's `gyro_cal` stream, so
consumers have to remove the bias themselves.  `ssccli` 0.4.4 prints the
unit as `m/s`; it is rad/s.  `ssccli ... | tail` prints nothing if
`timeout` kills it first (stdout is block-buffered); let `--timeout` end it.

## Known limitations

* `hexagonrpcd` 0.4.0 cannot serve `sns_reg_version` / `temp.json` next to
  the registry directory and rejects writes ("Tried to open ... for
  writing"): harmless, the pre-parsed registry is used read-only.
* The gyroscope is available through `libssc`/`ssccli` but
  `iio-sensor-proxy` has no gyro D-Bus interface, so nothing in the
  desktop consumes it yet.
* Proximity/SAR/ToF report through SSC but are not wired to any UI.
