#!/bin/bash
# PC side: build boot image + modules tarball for pkgrel $1 and install them on the phone.
set -eu
REL=$1; H=${2:-192.168.1.25}
R=/c/Users/Arthur/Documents/haydn-pma
SSH="/c/Windows/System32/OpenSSH/ssh.exe -o BatchMode=yes user@$H"
SCP="/c/Windows/System32/OpenSSH/scp.exe -q -o BatchMode=yes"
powershell.exe -NoProfile -Command "wsl -d openSUSE-Tumbleweed -- bash -c 'REL=$REL bash /mnt/c/Users/Arthur/Documents/haydn-pma/scripts/wsl/wifi-regd-bootimg.sh && REL=$REL bash /mnt/c/Users/Arthur/Documents/haydn-pma/scripts/wsl/wifi-regd-modules.sh'" | tail -3
cd $R
$SCP images/pmos/boot-r$REL.img images/pmos/modules-r$REL.tar.gz scripts/phone/install-kernel.sh user@$H:/tmp/
$SSH "sudo sh /tmp/install-kernel.sh $REL"
