#!/bin/sh
# chgro.sh - read-only charger snapshot (no writes anywhere).
# Usage: chgro.sh [watch_secs]   (watch_secs > 0: then log battery voltage/status every 30 s)
# Reads: pinctrl state of GPIO5 (SGM41513 IRQ) and GPIO127 (SGM41513 nCE),
#        MT6360 charger regs 0x11-0x1d + 0x4a via regmap debugfs (no i2c traffic beyond the driver's own cache/read),
#        power_supply sysfs.
echo "== $(date +%T) uptime $(cut -d' ' -f1 /proc/uptime) $(uname -r)"
echo "== pins 5 / 127"
grep -hE '^pin (5|127) ' /sys/kernel/debug/pinctrl/*/pins 2>/dev/null
for f in /sys/kernel/debug/pinctrl/*/pinconf-pins; do grep -hE '^pin (5|127) ' "$f" 2>/dev/null; done
grep -hE 'gpio-(5|127) ' /sys/kernel/debug/gpio 2>/dev/null
echo "== MT6360 regmap (0x34)"
R=$(ls -d /sys/kernel/debug/regmap/*-0034* 2>/dev/null | head -1)
if [ -n "$R" ] && [ -r "$R/registers" ]; then
	echo "regmap: $R"
	cat "$R/registers" | grep -E '^0(1[1-9a-d]|4a):'
else
	echo "no regmap debugfs for 0x34"
fi
echo "== power_supply"
for p in /sys/class/power_supply/*; do
	echo "-- $p"
	for a in type status online present voltage_now current_now capacity charge_type constant_charge_current constant_charge_voltage input_current_limit health; do
		[ -r "$p/$a" ] && echo "$a=$(cat $p/$a 2>/dev/null)"
	done
done
N=${1:-0}
[ "$N" -gt 0 ] 2>/dev/null || exit 0
B=$(ls -d /sys/class/power_supply/* | while read p; do [ "$(cat $p/type 2>/dev/null)" = Battery ] && echo $p; done | head -1)
echo "== watch $B ${N}s"
end=$(( $(cut -d. -f1 /proc/uptime) + N ))
while [ "$(cut -d. -f1 /proc/uptime)" -lt "$end" ]; do
	echo "$(date +%T) V=$(cat $B/voltage_now) I=$(cat $B/current_now 2>/dev/null) st=$(cat $B/status) cap=$(cat $B/capacity 2>/dev/null)"
	sleep 30
done
