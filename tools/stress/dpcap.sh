#!/system/bin/sh
# dpcap.sh - stage 0 (research/dp-altmode.md) stock capture, read-only, runs detached on rooted stock so the
# USB cable can be moved from the Mac to the PM1562 and back:
#   adb push dpcap.sh /data/local/tmp/; adb shell su -c 'nohup sh /data/local/tmp/dpcap.sh 300 >/dev/null 2>&1 &'
# For N seconds (default 300): kernel log appended continuously, a GPIO dump + typec/power_supply state every 5 s.
# Output in /data/local/tmp/dpcap/ (pull after reconnecting to the Mac).
N=${1:-300}; O=/data/local/tmp/dpcap; mkdir -p $O
G=$(find /sys -name mt_gpio 2>/dev/null | head -1); echo "mt_gpio=$G" > $O/info.txt
getprop ro.build.fingerprint >> $O/info.txt
dmesg > $O/dmesg-before.txt
(cat /proc/kmsg > $O/kmsg.txt) & KP=$!
end=$(( $(cut -d. -f1 /proc/uptime) + N ))
while [ $(cut -d. -f1 /proc/uptime) -lt $end ]; do
	t=$(cut -d' ' -f1 /proc/uptime)
	{ echo "== $t"; [ -n "$G" ] && grep -E "^ *(10[0-9]|11[0-3]|152)[: ]" $G
	  for p in /sys/class/typec/port*; do echo "$p $(cat $p/data_role $p/power_role 2>/dev/null | tr '\n' ' ')"; done
	  ls /sys/class/typec 2>/dev/null | tr '\n' ' '; echo
	  for s in /sys/class/power_supply/*; do echo "$s $(cat $s/online 2>/dev/null)"; done; } >> $O/state.txt
	sleep 5
done
kill $KP; dmesg > $O/dmesg-after.txt; [ -n "$G" ] && cat $G > $O/gpio-full-end.txt
echo done > $O/DONE
