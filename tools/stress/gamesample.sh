#!/bin/bash
# sample.sh SECS: CPU/GPU frequency residency and emulator thread placement while a game runs
S=${1:-20}; P=$(pgrep -f "^retroarch " | head -1); G=$(ls -d /sys/class/devfreq/*mali* | head -1)
snap() { for p in /sys/devices/system/cpu/cpufreq/policy*; do sed "s/^/$(basename $p) /" $p/stats/time_in_state; done; }
snap > /tmp/tis0; cp $G/trans_stat /tmp/g0 2>/dev/null
: > /tmp/psr; : > /tmp/gf; end=$(( $(date +%s) + S ))
for t in /proc/$P/task/*; do echo "$(basename $t) $(awk '{print $14+$15}' $t/stat)"; done > /tmp/cpu0
while [ $(date +%s) -lt $end ]; do
	for t in /proc/$P/task/*; do awk -v n="$(cat $t/comm 2>/dev/null)" '{print n, $39, $3}' $t/stat 2>/dev/null; done >> /tmp/psr
	cat $G/cur_freq >> /tmp/gf
	sleep 0.1
done
snap > /tmp/tis1
echo "== CPU frequency residency over $S s (MHz: percent), per cluster"
paste /tmp/tis0 /tmp/tis1 | awk '{d=$6-$3; pol=$1; f=$2/1000; tot[pol]+=d; v[pol" "f]=d} END {for (k in v) {split(k,a," "); if (v[k]>0) printf "%s %5d MHz %5.1f%%\n", a[1], a[2], 100*v[k]/tot[a[1]]}}' | sort -k1,1 -k2,2n
echo "== GPU frequency samples (MHz: count)"; awk '{c[$1/1000000]++} END {for (f in c) printf "%4d MHz %d\n", f, c[f]}' /tmp/gf | sort -n
echo "== busiest emulator threads: CPU ticks used, and which cores they ran on (samples while running)"
for t in /proc/$P/task/*; do echo "$(basename $t) $(awk '{print $14+$15}' $t/stat) $(cat $t/comm)"; done > /tmp/cpu1
join /tmp/cpu0 /tmp/cpu1 | awk '{print $3-$2, $4}' | sort -rn | head -6
echo "-- core placement of threads in state R (name: cpu=count)"
awk '$3=="R" {c[$1" cpu"$2]++} END {for (k in c) print c[k], k}' /tmp/psr | sort -rn | head -14
echo "== temps max $(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)"
