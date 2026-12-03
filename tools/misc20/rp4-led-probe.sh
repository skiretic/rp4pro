#!/bin/sh
# rp4-led-probe.sh status | on N [seconds]  - find which MT6360 current sink has an LED.
# MT6360 PMU (i2c 0x34): RGBEN 0x80 (bit7..4 = ISNK1..ISNK4/ML enable, bit3 CHRINDSEL:
# 0 = ISNK1 driven by the charger = hardware charge light), ISNKn current 0x81..0x84
# (bits 4:0; ISNK1-3 2 mA/step, ISNK4/ML 5 mA/step).  "on N" lights sink N at 6 mA (5 mA
# for 4) for a few seconds and then writes the saved RGBEN/ISNKn back, so the charger
# indicator mode of ISNK1 is restored.  Busybox or Debian (needs i2cget/i2cset).
BUS=""
for d in /sys/bus/i2c/devices/*-0034; do
	[ -e "$d" ] && BUS=$(basename "$d" | cut -d- -f1)
done
[ -n "$BUS" ] || { echo "no MT6360 (x-0034) on any i2c bus"; exit 1; }
rd() { i2cget -f -y "$BUS" 0x34 "$1"; }
wr() { i2cset -f -y "$BUS" 0x34 "$1" "$2"; }
case "$1" in
status)
	R=$(rd 0x80)
	echo "RGBEN=$R (en ISNK1..4 = $(( (R>>7)&1 ))$(( (R>>6)&1 ))$(( (R>>5)&1 ))$(( (R>>4)&1 )), CHRINDSEL=$(( (R>>3)&1 )) [0 = ISNK1 hw charge light])"
	echo "ISNK1=$(rd 0x81) ISNK2=$(rd 0x82) ISNK3=$(rd 0x83) ISNK4=$(rd 0x84)  CHG_STAT=$(rd 0x4a)"
	;;
on)
	N=$2; T=${3:-3}
	case "$N" in 1|2|3|4) ;; *) echo "usage: $0 on 1..4 [seconds]"; exit 1 ;; esac
	REG=$((0x80 + N)); BIT=$((1 << (8 - N)))
	R0=$(rd 0x80); I0=$(rd $REG)
	CUR=3; [ "$N" = 4 ] && CUR=1
	R1=$(( (R0 | BIT) ))
	[ "$N" = 1 ] && R1=$(( R1 | 0x08 ))
	echo "ISNK$N on for $T s (RGBEN $R0 -> $(printf 0x%02x $R1), ISNK$N $I0 -> $(printf 0x%02x $(( (I0 & 0xe0) | CUR ))))"
	wr $REG $(( (I0 & 0xe0) | CUR ))
	wr 0x80 $R1
	sleep "$T"
	wr 0x80 $R0
	wr $REG $I0
	echo "restored RGBEN=$(rd 0x80) ISNK$N=$(rd $REG)"
	;;
*)
	echo "usage: $0 status | on N [seconds]"; exit 1 ;;
esac
