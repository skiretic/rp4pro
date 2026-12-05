#!/system/bin/sh
# eemcap.sh - read-only capture of stock Android's EEM/SVS state (run as root on rooted stock):
#   adb push eemcap.sh /data/local/tmp/; adb shell su -c 'sh /data/local/tmp/eemcap.sh' > out.txt
# Reads every readable file under /proc/eem (and /proc/cpuhvfs, /proc/mcupm if present), cpufreq and thermal,
# idle and again after 30 s of 8x busy loops. Writes nothing outside /data/local/tmp.
snap() {
	echo "===== $1 $(date +%T) uptime $(cut -d' ' -f1 /proc/uptime)"
	for d in /proc/eem /proc/cpuhvfs /proc/mcupm /proc/mcdi /proc/cpufreq; do
		[ -d $d ] || continue
		find $d -type f 2>/dev/null | sort | while read f; do
			echo "--- $f"; timeout 3 cat "$f" 2>&1 | head -200
		done
	done
	echo "--- cpufreq"
	for c in /sys/devices/system/cpu/cpu[0-7]; do echo "$c $(cat $c/cpufreq/scaling_cur_freq 2>/dev/null) $(cat $c/cpufreq/scaling_governor 2>/dev/null)"; done
	echo "--- thermal"
	for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type) $(cat $z/temp)"; done
}
echo "== eemcap $(getprop ro.build.fingerprint) $(uname -r)"
snap idle
i=0; while [ $i -lt 8 ]; do (while :; do :; done) & i=$((i+1)); done
sleep 30
snap load30s
kill $(jobs -p) 2>/dev/null
echo "== eemcap done"
