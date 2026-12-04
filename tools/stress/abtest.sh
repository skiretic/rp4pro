#!/bin/sh
# on the handheld: A/B/A of cpucheck2 under schedutil / performance / schedutil, log to /tmp/abtest.log
L=/tmp/abtest.log; : > $L
gov() { for p in /sys/devices/system/cpu/cpufreq/policy*; do echo $1 > $p/scaling_governor; done; }
run() {
  gov $1; sleep 1
  echo "=== $(date +%T) governor $1 ($(cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor | tr '\n' ' ')) trans $(cat /sys/devices/system/cpu/cpufreq/policy*/stats/total_trans | tr '\n' ' ') maxT $(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)" >> $L
  python3 /tmp/cpucheck2.py $2 2 >> $L 2>&1
  echo "    end $(date +%T) trans $(cat /sys/devices/system/cpu/cpufreq/policy*/stats/total_trans | tr '\n' ' ') maxT $(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)" >> $L
}
run schedutil 240; run performance 240; run schedutil 240
gov schedutil
echo "=== DONE $(date +%T)" >> $L
