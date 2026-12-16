#!/bin/bash
set -eu
P=~/code/haydn/pmaports/device/testing/linux-postmarketos-qcom-sm8350
F=$P/sm8350-xiaomi-haydn.dts
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
if 'rmtfs_mem: memory@9f000000' in s: print('already'); sys.exit()
a='/delete-node/ &pil_modem_mem;\n'
assert s.count(a)==1
s=s.replace(a, a+'/delete-node/ &rmtfs_mem;\n')
b='''		pil_modem_mem: memory@8f000000 {
			reg = <0 0x8f000000 0 0x10000000>;
			no-map;
		};
'''
assert s.count(b)==1
s=s.replace(b, b+'''
		/*
		 * The haydn modem region ends at 0x9f000000, so the SoC default
		 * rmtfs buffer (0x9b800000) would sit inside it and TZ rejects the
		 * modem image. The modem also asks for 3 MiB, as stock reserves.
		 */
		rmtfs_mem: memory@9f000000 {
			compatible = "qcom,rmtfs-mem";
			reg = <0 0x9f000000 0 0x300000>;
			no-map;

			qcom,client-id = <1>;
			qcom,vmid = <QCOM_SCM_VMID_MSS_MSA>;
		};
''')
open(p,'w').write(s); print('patched')
PY
grep -n "QCOM_SCM_VMID\|#include" $F | head
cd ~/code/haydn/pmaports && git diff --stat -- device/testing/linux-postmarketos-qcom-sm8350/sm8350-xiaomi-haydn.dts
