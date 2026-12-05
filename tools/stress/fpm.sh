#!/bin/sh
# fpm.sh: fpcheck 60 s throughput before vs after the MCUPM handshake, same boot (image 27z, busybox).
# Legs: pre, pre, [zmcupm.sh apply], post, post; 180 s cool-down before each leg; deep idle states stay as booted.
# Logs hottest zone + cpufreq cur/max every 10 s. Output /tmp/fpm.txt. Needs /tmp/fpcheck and /tmp/zmcupm.sh.
O=/tmp/fpm.txt; : > $O
snap() { printf "%s up=%s hot=%s" "$1" "$(cut -d' ' -f1 /proc/uptime)" "$(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)"
  for p in 0 4 7; do printf " p$p=%s/%s" $(cat /sys/devices/system/cpu/cpufreq/policy$p/scaling_cur_freq) $(cat /sys/devices/system/cpu/cpufreq/policy$p/scaling_max_freq); done; echo; }
for leg in pre pre M post post; do
  if [ $leg = M ]; then sh /tmp/zmcupm.sh apply >> $O 2>&1; continue; fi
  sleep 180; snap "$leg-start" >> $O
  /tmp/fpcheck -t 60 > /tmp/fp-$leg.out 2>&1 &
  for i in 1 2 3 4 5 6; do sleep 10; snap "$leg" >> $O; done; wait
  grep DONE /tmp/fp-$leg.out | sed "s/^/$leg /" >> $O
done
echo FPM-END >> $O
