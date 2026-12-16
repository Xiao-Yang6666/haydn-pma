#!/bin/bash
set -eu
P=$HOME/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
cd $P
python3 - <<'PY'
import re
p="sm8350-xiaomi-haydn.dts"; s=open(p).read()
s2=re.sub(r'/ \{\n\t/\*\n\t \* TEST ONLY: sysfs knob for pm8350_s12.*?\n\};\n\n', '', s, flags=re.S)
assert s2!=s and "regulator-test-s12" not in s2
open(p,"w").write(s2)
PY
C=config-postmarketos-qcom-sm8350.aarch64
sed -i 's/^CONFIG_REGULATOR_VIRTUAL_CONSUMER=y$/# CONFIG_REGULATOR_VIRTUAL_CONSUMER is not set/' $C
grep -n "REGULATOR_VIRTUAL_CONSUMER" $C
cd ~/code/haydn/pmaports && ~/code/haydn/pmbootstrap/pmbootstrap.py -y checksum linux-postmarketos-qcom-sm8350 >/dev/null 2>&1 && echo checksum-ok
git -C ~/code/haydn/pmaports diff --stat
