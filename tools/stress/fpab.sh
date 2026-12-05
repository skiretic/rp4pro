#!/bin/sh
# fpab.sh: fpcheck 60 s throughput A/B with the deep idle states 1-3 on vs off (busybox), each leg after a
# 180 s cool-down; logs hottest zone and the cpufreq max/cur of each policy every 10 s. Output /tmp/fpab.txt.
O=/tmp/fpab.txt; : > $O
st() { for c in /sys/devices/system/cpu/cpu[0-7]; do for i in 1 2 3; do echo $1 > $c/cpuidle/state$i/disable; done; done; }
snap() { printf "%s up=%s hot=%s" "$1" "$(cut -d' ' -f1 /proc/uptime)" "$(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)"
  for p in 0 4 7; do printf " p$p=%s/%s" $(cat /sys/devices/system/cpu/cpufreq/policy$p/scaling_cur_freq) $(cat /sys/devices/system/cpu/cpufreq/policy$p/scaling_max_freq); done; echo; }
for leg in on off on off; do
  [ $leg = on ] && st 0 || st 1
  sleep 180; snap "$leg-start" >> $O
  /tmp/fpcheck -t 60 > /tmp/fp-$leg.out 2>&1 &
  for i in 1 2 3 4 5 6; do sleep 10; snap "$leg" >> $O; done; wait
  grep DONE /tmp/fp-$leg.out | sed "s/^/$leg /" >> $O
done
st 0; echo FPAB-END >> $O
