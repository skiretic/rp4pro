#!/bin/sh
# fan29.sh - image 29 fan / board-sensor test (handoff "Image 29" steps 3-5). Needs /tmp/fpcheck.
# Logs every 1 s: pwm1, cooling cur_state, hottest cpu-big / gpu zone, board zone, board ADC mV.
# 3: pwm1 0/77/128/182 each 60 s idle + 60 s under fpcheck; must hold, cur_state 0.
# 5: emergency trip option A: pwm1 0, cpu-big0 active trip 5 C under its temp -> expect 255/cur 3,
#    pwm1 write 77 during it -> stays 255; restore 90000 -> back to 77 / cur 0.
# Restores pwm1_enable 1, pwm1 77, all active trips 90000 at the end.
HW=$(for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = pwmfan ] && echo $h; done)
CD=$(for c in /sys/class/thermal/cooling_device*; do [ "$(cat $c/type)" = pwm-fan ] && echo $c; done)
ADC=$(ls /sys/bus/iio/devices/iio:device*/in_voltage0_input | head -1)
zone() { for z in /sys/class/thermal/thermal_zone*; do [ "$(cat $z/type)" = "$1" ] && echo $z; done; }
BIG0=$(zone cpu-big0-thermal); BOARD=$(zone board-thermal)
BIGS="$(zone cpu-big0-thermal) $(zone cpu-big1-thermal) $(zone cpu-big2-thermal) $(zone cpu-big3-thermal)"
GPUS="$(zone gpu0-thermal) $(zone gpu1-thermal)"
max() { m=0; for z in "$@"; do t=$(cat $z/temp); [ $t -gt $m ] && m=$t; done; echo $m; }
sample() { echo "$(date +%T) $1 pwm1=$(cat $HW/pwm1) en=$(cat $HW/pwm1_enable) cur=$(cat $CD/cur_state) big=$(max $BIGS) gpu=$(max $GPUS) board=$(cat $BOARD/temp) adc=$(cat $ADC)"; }
hold() { i=0; while [ $i -lt $2 ]; do sample "$1"; sleep 1; i=$((i+1)); done; }
trips() { for z in $BIGS; do echo $1 > $z/trip_point_5_temp; done; for z in $GPUS; do echo $1 > $z/trip_point_0_temp; done; }
echo "== fan29 $(uname -r) HW=$HW CD=$CD BIG0=$BIG0 BOARD=$BOARD ADC=$ADC"
trips 90000
for v in ${FAN_VALUES:-0 77 128 182}; do
	echo $v > $HW/pwm1
	hold "s3 pwm=$v idle" 60
	/tmp/fpcheck -t 60 > /tmp/fan29-fp-$v.out 2>&1 &
	hold "s3 pwm=$v load" 60
	wait; echo "fpcheck pwm=$v: $(tail -1 /tmp/fan29-fp-$v.out)"
done
echo 0 > $HW/pwm1; echo 3 > $HW/pwm1_enable; hold "s3 en=3 pwm=0" 10
echo 1 > $HW/pwm1_enable; echo 0 > $HW/pwm1; hold "s5 pre" 5
T=$(cat $BIG0/temp); echo "s5 lower $BIG0 trip 5 to $((T-5000))"
echo $((T-5000)) > $BIG0/trip_point_5_temp; hold "s5 tripped" 8
echo 77 > $HW/pwm1; hold "s5 wrote77" 5
echo 90000 > $BIG0/trip_point_5_temp; hold "s5 restored" 15
trips 90000; echo 1 > $HW/pwm1_enable; echo 77 > $HW/pwm1; sample "end"
echo "== fan29 done"
