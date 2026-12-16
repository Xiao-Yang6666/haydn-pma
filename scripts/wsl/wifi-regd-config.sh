#!/bin/bash
# Enable ath11k user regulatory hints (iw reg set / cfg80211.ieee80211_regdom)
# in the haydn kernel config and bump pkgrel.
set -euo pipefail
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
C=$P/config-postmarketos-qcom-sm8350.aarch64
grep -nE 'CONFIG_EXPERT|CONFIG_ATH|EXTRA_REGDB|CERTIFICATION' "$C" || true
[ "${1:-}" = apply ] || exit 0
grep -q '^CONFIG_EXPERT=y' "$C" || { echo "EXPERT not enabled"; exit 1; }
if ! grep -q 'CONFIG_CFG80211_CERTIFICATION_ONUS' "$C"; then
  sed -i 's/^# CONFIG_CFG80211_DEVELOPER_WARNINGS is not set$/&\nCONFIG_CFG80211_CERTIFICATION_ONUS=y/' "$C"
  sed -i 's/^CONFIG_CFG80211_USE_KERNEL_REGDB_KEYS=y$/&\nCONFIG_CFG80211_EXTRA_REGDB_KEYDIR=""/' "$C"
fi
if ! grep -q 'CONFIG_ATH_REG_DYNAMIC_USER_REG_HINTS' "$C"; then
  sed -i 's/^# CONFIG_ATH_DEBUG is not set$/&\nCONFIG_ATH_REG_DYNAMIC_USER_REG_HINTS=y\n# CONFIG_ATH_REG_DYNAMIC_USER_CERT_TESTING is not set/' "$C"
fi
sed -i 's/^pkgrel=8$/pkgrel=9/' "$P/APKBUILD"
grep -nE 'CERTIFICATION|EXTRA_REGDB|ATH_REG|ATH_DEBUG|DEVELOPER_WARN' "$C"
grep -n '^pkgrel' "$P/APKBUILD"
