#!/usr/bin/env python3
"""Create pmaports patch 0028: ath11k honours an explicit user country."""
import pathlib, subprocess, sys
src = pathlib.Path('/tmp/ksrc-regd/drivers/net/wireless/ath/ath11k/reg.c')
orig = src.read_text()
new = orig

a = """	/* Set the country code to the firmware and will receive
	 * the WMI_REG_CHAN_LIST_CC EVENT for updating the
	 * reg info
	 */
	if (ar->ab->hw_params.current_cc_support) {"""
b = """	/* Mark the request before sending it: the WMI_REG_CHAN_LIST_CC
	 * event it triggers may be handled before this function returns.
	 */
	ar->regdom_set_by_user = true;

	/* Set the country code to the firmware and will receive
	 * the WMI_REG_CHAN_LIST_CC EVENT for updating the
	 * reg info
	 */
	if (ar->ab->hw_params.current_cc_support) {"""
assert new.count(a) == 1; new = new.replace(a, b)

a = """	ath11k_mac_11d_scan_stop(ar);
	ar->regdom_set_by_user = true;
}"""
b = """	ath11k_mac_11d_scan_stop(ar);
}"""
assert new.count(a) == 1; new = new.replace(a, b)

a = """	if (ab->default_regd[pdev_idx] &&
	    !ath11k_reg_is_world_alpha((char *)
		ab->default_regd[pdev_idx]->alpha2) &&
	    !ath11k_reg_is_world_alpha((char *)reg_info->alpha2))
		intersect = true;

	ar = ab->pdevs[pdev_idx].ar;
"""
b = """	ar = ab->pdevs[pdev_idx].ar;

	/* When user regulatory hints are enabled (the integrator took the
	 * certification onus) and the user explicitly chose a country, that
	 * country is authoritative: do not clip it to the board's factory
	 * default, which on some boards is a country other than the one the
	 * device is used in.
	 */
	if (ab->default_regd[pdev_idx] &&
	    !ath11k_reg_is_world_alpha((char *)
		ab->default_regd[pdev_idx]->alpha2) &&
	    !ath11k_reg_is_world_alpha((char *)reg_info->alpha2) &&
	    !(IS_ENABLED(CONFIG_ATH_REG_DYNAMIC_USER_REG_HINTS) &&
	      ar->regdom_set_by_user))
		intersect = true;

"""
assert new.count(a) == 1; new = new.replace(a, b)

out = pathlib.Path('/tmp/regd-patch'); out.mkdir(exist_ok=True)
(out/'a').mkdir(exist_ok=True); (out/'b').mkdir(exist_ok=True)
rel = 'drivers/net/wireless/ath/ath11k/reg.c'
for d, t in (('a', orig), ('b', new)):
    p = out/d/rel; p.parent.mkdir(parents=True, exist_ok=True); p.write_text(t)
diff = subprocess.run(['diff', '-u', '--label', 'a/'+rel, '--label', 'b/'+rel,
                       str(out/'a'/rel), str(out/'b'/rel)], capture_output=True, text=True).stdout
hdr = """From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
From: =?UTF-8?q?Arthur=20Woimb=C3=A9e?= <arthur.woimbee@gmail.com>
Date: Fri, 11 Dec 2026 12:00:00 +0000
Subject: [PATCH] wifi: ath11k: do not clip a user-set country to the board
 default
MIME-Version: 1.0
Content-Type: text/plain; charset=UTF-8
Content-Transfer-Encoding: 8bit

When the firmware's boot regulatory domain is a real country, ath11k
intersects every later country update with it.  The Xiaomi Mi 11i
(haydn) board data defaults to CN, so a user in France who sets FR gets
FR intersected with CN: 5470-5725 MHz (channels 100-144) is never
usable, and access points on those channels are invisible.

With CONFIG_ATH_REG_DYNAMIC_USER_REG_HINTS the integrator has accepted
the certification onus and user hints are honoured, so let an explicit
user choice stand on its own.  Country changes that do not come from the
user (firmware 11d) keep the intersection.

Set regdom_set_by_user before sending the country to the firmware: the
resulting WMI_REG_CHAN_LIST_CC event can be processed before the
notifier returns.

Signed-off-by: Arthur Woimbée <arthur.woimbee@gmail.com>
---
"""
dst = pathlib.Path(sys.argv[1])
dst.write_text(hdr + diff + '-- \n2.47.0\n')
src.write_text(new)
print(diff)
