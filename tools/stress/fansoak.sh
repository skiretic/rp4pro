#!/bin/sh
# fansoak.sh SECS - log pwm1 / cur_state / hottest big+gpu / board every 5 s while fpcheck runs 60 s on, 120 s off.
# Pass: pwm1 never changes by itself (no writes here), cur_state 0 while < 90 C. Needs /tmp/fpcheck.
N=${1:-1800}
HW=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = pwmfan ] && echo $h; done)
CD=$(for c in /sys/class/thermal/cooling_device*; do [ "$(cat $c/type)" = pwm-fan ] && echo $c; done)
zone() { for z in /sys/class/thermal/thermal_zone*; do [ "$(cat $z/type)" = "$1" ] && echo $z; done; }
B="$(zone cpu-big0-thermal) $(zone cpu-big1-thermal) $(zone cpu-big2-thermal) $(zone cpu-big3-thermal) $(zone gpu0-thermal)"
BOARD=$(zone board-thermal)
max() { m=0; for z in $B; do t=$(cat $z/temp); [ $t -gt $m ] && m=$t; done; echo $m; }
echo "== fansoak $(uname -r) ${N}s pwm1 at start $(cat $HW/pwm1)"
t0=$(cut -d. -f1 /proc/uptime); n=0
while [ $(( $(cut -d. -f1 /proc/uptime) - t0 )) -lt $N ]; do
	e=$(( $(cut -d. -f1 /proc/uptime) - t0 ))
	if [ $((e % 180)) -lt 5 ] && ! pidof fpcheck >/dev/null; then /tmp/fpcheck -t 60 >> /tmp/fansoak-fp.out 2>&1 & fi
	echo "$e pwm1=$(cat $HW/pwm1) cur=$(cat $CD/cur_state) max=$(max) board=$(cat $BOARD/temp) fp=$(pidof fpcheck >/dev/null && echo 1 || echo 0)"
	sleep 5
done
wait
echo "fpcheck events: $(grep -c 'EVENTS 0' /tmp/fansoak-fp.out) runs with 0 events, $(grep -E 'EVENTS [1-9]' /tmp/fansoak-fp.out | wc -l) with events"
echo "== fansoak done"
