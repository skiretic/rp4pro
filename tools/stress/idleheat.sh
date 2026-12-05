#!/bin/sh
# idleheat.sh SECS: idle temperature A/B at the busybox stage. Phase off = deep idle states 1-3 disabled,
# phase on = states 1-3 enabled (state 4 untouched); SECS per phase, one sample of every thermal zone per 5 s.
# Output /tmp/idleheat.txt; ends with the states restored to disabled.
S=${1:-240}; O=/tmp/idleheat.txt
set_states() { for c in /sys/devices/system/cpu/cpu[0-7]; do for i in 1 2 3; do echo $1 > $c/cpuidle/state$i/disable; done; done; }
sample() { printf "%s %s" "$1" "$(cut -d' ' -f1 /proc/uptime)"; for z in /sys/class/thermal/thermal_zone*; do printf " %s" $(cat $z/temp); done; echo; }
: > $O; for z in /sys/class/thermal/thermal_zone*; do printf "%s " $(cat $z/type); done >> $O; echo >> $O
for ph in off on; do
  [ $ph = off ] && set_states 1 || set_states 0
  n=0; while [ $n -lt $S ]; do sample $ph >> $O; sleep 5; n=$((n+5)); done
done
set_states 1; echo IDLEHEAT-END >> $O
