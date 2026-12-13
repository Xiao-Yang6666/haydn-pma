#!/bin/bash
cd /tmp/ksrc-regd/arch/arm64/boot/dts/qcom
grep -l -E "qcom,wcn6855-pmu|qcom,qca6490-pmu|qcom,wcn6750-pmu|qcom,qca6390-pmu" *.dts | while read f; do
  c=$(awk '/qcom,(wcn6855|qca6490|wcn6750|qca6390)-pmu/{on=1} on&&/clocks/{print; exit} on&&/^\t};/{exit}' "$f")
  echo "$f: ${c:-<no clocks>}"
done | head -30
