#!/bin/sh
# dp32cap.sh SECS - image 32dp USB-C DP side capture (read-only; no i2cset, no role writes).
# Snapshots every 10 s to /tmp/dp32/: tcpm log, typec sysfs, crossbar state/regs, GPIO112/113, power_supply; dmesg at the end.
N=${1:-240}; O=/tmp/dp32; mkdir -p $O
mount -t debugfs none /sys/kernel/debug 2>/dev/null
B=$(basename $(ls -d /sys/devices/platform/11f01000.i2c6/i2c-*) | cut -d- -f2); D=/sys/bus/i2c/devices/$B-0050
t0=$(cut -d. -f1 /proc/uptime)
while [ $(( $(cut -d. -f1 /proc/uptime) - t0 )) -lt $N ]; do
	{ echo "===== t=$(( $(cut -d. -f1 /proc/uptime) - t0 )) up=$(cut -d' ' -f1 /proc/uptime)"
	  for f in data_role power_role; do echo "$f: $(cat /sys/class/typec/port0/$f 2>&1)"; done
	  ls /sys/bus/typec/devices/ 2>&1 | tr '\n' ' '; echo
	  for a in /sys/bus/typec/devices/port0-partner.*; do [ -d $a ] || continue; echo "$a svid=$(cat $a/svid 2>/dev/null) vdo=$(cat $a/vdo 2>/dev/null) active=$(cat $a/active 2>/dev/null)"
	    [ -d $a/displayport ] && echo "  dp conf=[$(cat $a/displayport/configuration)] pin=[$(cat $a/displayport/pin_assignment)] hpd=$(cat $a/displayport/hpd 2>/dev/null)"; done
	  echo "xbar state: $(cat $D/state 2>&1)"; echo "xbar regs: $(cat $D/regs 2>&1)"
	  grep -E 'gpio-11[23] ' /sys/kernel/debug/gpio
	  for s in /sys/class/power_supply/*; do echo "$s online=$(cat $s/online 2>/dev/null) v=$(cat $s/voltage_now 2>/dev/null) i=$(cat $s/current_max 2>/dev/null)"; done
	} >> $O/state.txt
	cat /sys/kernel/debug/usb/tcpm-*/log >> $O/tcpm.txt 2>/dev/null
	sleep 10
done
dmesg > $O/dmesg.txt; echo done > $O/DONE
