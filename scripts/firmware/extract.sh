#!/bin/bash
# Collect the phone's proprietary firmware into build/firmware/, laid out like
# the root filesystem. None of it may be redistributed, so the repo only has
# this script and the expected hashes (firmware.sha256).
#
# Inputs, from your own phone (see STOCK.md):
#   modem_a, bluetooth_a   partition dumps (.img or .img.zst)
#   LineageOS OTA zip      for the vendor partition
#
# Usage: scripts/firmware/extract.sh [PARTITION_DIR] [OTA_ZIP]
set -euo pipefail

R=$(cd "$(dirname "$0")/../.." && pwd)
H=$R/scripts/firmware
PARTS=${1:-$R/stock/partitions}
OTA=${2:-$(ls "$R"/stock/lineage/lineage-*-haydn-signed.zip | head -1)}
OUT=${FIRMWARE:-$R/build/firmware}
W=$(mktemp -d)

cleanup() {
	for m in modem bluetooth vendor; do sudo umount "$W/m/$m" 2>/dev/null || true; done
	rm -rf "$W/img"; rmdir "$W"/m/* "$W/m" "$W" 2>/dev/null || true
}
trap cleanup EXIT

mkdir -p "$W/img" "$W"/m/{modem,bluetooth,vendor}
for p in modem bluetooth; do
	if [ -f "$PARTS/${p}_a.img" ]; then
		cp "$PARTS/${p}_a.img" "$W/img/$p.img"
	else
		zstd -dq "$PARTS/${p}_a.img.zst" -o "$W/img/$p.img"
	fi
done
python3 "$H/payload-extract.py" "$OTA" "$W/img" vendor
for p in modem bluetooth vendor; do sudo mount -o ro,loop "$W/img/$p.img" "$W/m/$p"; done
MODEM=$W/m/modem/image BT=$W/m/bluetooth/image VENDOR=$W/m/vendor

rm -rf "$OUT"
FW=$OUT/usr/lib/firmware
Q=$FW/qcom/sm8350/xiaomi/haydn
WL=$FW/ath11k/WCN6855/hw1.1
S=$OUT/usr/share/qcom/sm8350/xiaomi/haydn
mkdir -p "$Q" "$WL" "$FW/qca" "$S/dsp/sdsp" "$S/sensors/config"

# Remote processors (split images) and their service descriptions.
for f in adsp cdsp modem slpi; do cp "$MODEM/$f".{mdt,b[0-9][0-9]} "$Q/"; done
cp "$MODEM"/{adspr,adspua,battmgr,cdspr,modemr,slpir}.jsn "$FW/qcom/"
cp "$VENDOR"/firmware/ipa_fws.{mdt,b0[0-4]} "$Q/"
cp "$VENDOR"/firmware/a660_zap.{mdt,b0[0-2]} "$Q/"
# Wi-Fi. linux-firmware's amss.bin does not boot this chip (WCN6851).
cp "$MODEM"/{amss,m3,regdb}.bin "$WL/"
python3 "$H/mkboard2.py" "$MODEM/bd_k11gl_2.elf" "$WL/board-2.bin"
# Bluetooth
cp "$BT"/hpbtfw{10,21}.tlv "$BT"/hpnv{10,21,21g}.b* "$FW/qca/"
# Speaker amplifiers
cp "$VENDOR"/firmware/cs35l41-dsp1-spk-prot-revb2.wmfw "$FW/cs35l41-dsp1-spk-prot.wmfw"
cp "$VENDOR"/firmware/cs35l41-dsp1-spk-prot.bin "$FW/"
# Sensor (SLPI) configuration, for hexagonrpcd once Fedora has it.
cp "$VENDOR"/etc/sensors/config/*.json "$S/sensors/config/"
cp "$VENDOR"/etc/sensors/sns_reg_config "$S/sensors/"
chmod -R u=rwX,go=rX "$OUT"

if (cd "$OUT" && sha256sum --quiet -c "$H/firmware.sha256"); then
	echo "$OUT: $(wc -l < "$H/firmware.sha256") files, all match the tested set"
else
	echo "warning: some files differ from the set this port was tested with" >&2
fi
