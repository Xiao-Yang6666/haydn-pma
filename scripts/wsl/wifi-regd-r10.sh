#!/bin/bash
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
cd $P
grep -q 0028-wifi-ath11k APKBUILD || sed -i 's/^\t0027-arm64-dts-qcom-sm8350-use-the-SM8350-CAMSS-SID-group.patch$/&\n\t0028-wifi-ath11k-do-not-clip-a-user-set-country-to-the-bo.patch/' APKBUILD
sed -i 's/^pkgrel=9$/pkgrel=10/' APKBUILD
grep -n '^pkgrel\|0027\|0028' APKBUILD | head
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 2>&1 | tail -1
grep -c 0028 $P/APKBUILD
