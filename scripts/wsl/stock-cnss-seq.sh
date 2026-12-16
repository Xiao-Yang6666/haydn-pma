#!/bin/bash
cd ~/code/haydn/haydn-pmos/dump
grep -a -E "cnss|ueventd: firmware: loading '(bd|regdb|amss|m3|qca)" info/dmesg.txt \
 | grep -a -vE "Regulator|regulator|Got clk|pinctrl|wlan: \[" \
 | grep -a -E "^\[ +([0-9]|1[0-5])\." | cut -c1-170 | sed -n "${1:-1},${2:-90}p"
