#!/bin/bash
# t6v.sh [none|copy] [LEGS...] - the voltage-margin A/B of research/cpu-glitch.md s6, run from the MAC against
# image 23v (boot-rp4pro-23v.img; the driver's debugfs vmargin file must exist).  Same leg as t12.sh: setup, 12 s,
# glitchprobe 110 s (-m all, 8 pinned workers) on the handheld + 600 logins on port 2222 from the Mac.
# Needs on the handheld (after t0.sh's prep): /tmp/glitchprobe, /tmp/glitchctl.sh, /tmp/railwatch.py (THIS repo's
# versions: glitchctl.sh with vmargin, railwatch.py with the CSRAM table), sshd2 running.
# Load: none (default; today's T1-none failed too) or copy (the full copy load of t12.sh; remounts /mnt/sd rw,
# writes /mnt/sd/glitchtmp, removes it and remounts ro at the end).
# Every setup: restore (vmargin 0 = no CSRAM write when it is already 0), the margin, then EVERY cluster through
# another OPP (fix low, then the leg's frequencies / governor) so the firmware re-evaluates the rails, then
# railwatch 5 s --all (does the firmware run the effective table?).  THP stays at always (restore).
# Legs, in this order unless named on the command line:
#   mid-off    fix 1350000 1740000 1632000, margin never touched since boot (the baseline; run this FIRST after boot)
#   mid-4      + vmargin 4 all (25 mV)
#   mid-max    + vmargin max all (every OPP at its cluster's top voltage: LL/CCI 1000 mV, L/B 1050 mV)
#   mid-maxlittle  + vmargin max little (LL + CCI only = rail vproc2, where cpu1-3 are)
#   mid-off2   margin back to 0 (the EEM flag has been used by now: compare with mid-off)
#   perf-off   performance governor, margin 0 (LL 2000 / L, B 2600 MHz: OPP 0, which the margin cannot raise)
#   perf-max   performance governor, vmargin max all (only CCI below its OPP 0 can change, if at all)
#   mid-flag   vmargin 0 all force = the EEM update flag alone with the stock table (control for mid-off2)
# Only by name: mid-n<N> = vmargin N all (N 0..64, for bisecting), mid-maxbig = vmargin max big (L + B = rail vproc1).
# Result table: research/captures/glitch1/T6V-progress.txt, per leg T6V-<leg>-{setup,logins,probe}.txt.
# Stop rule as T12: hottest zone > 80 C -> sh /tmp/glitchctl.sh restore; sh /tmp/glitchctl.sh gov userspace.
cd /Volumes/external2/rp4pro; C=research/captures/glitch1; P=$C/T6V-progress.txt
K=~/.ssh/rp4pro_ed25519; H=root@10.55.0.1
LOAD=none
case "$1" in none|copy) LOAD=$1; shift ;; esac
R() { for t in 1 2 3 4 5 6 7 8; do ssh -i $K -o BatchMode=yes -o ConnectTimeout=8 $H "$@" && return 0; sleep 1; done; return 1; }
say() { echo "$(date +%T) $*" | tee -a $P; }
G='sh /tmp/glitchctl.sh'
MID="$G fix 500000 437000 659000 > /dev/null; $G fix 1350000 1740000 1632000"
PERF="$G fix 500000 437000 659000 > /dev/null; $G gov performance"
RW='sleep 1; python3 /tmp/railwatch.py 5 20 --all'
stopload() { [ $LOAD = copy ] || return 0; [ -n "$LP" ] && kill $LP 2>/dev/null; LP=; pkill -f copyload.py 2>/dev/null; R 'pkill -x dd 2>/dev/null; true'; }
startload() {
	LP=
	[ $LOAD = copy ] && { python3 tools/stress/copyload.py /Volumes/rp4build/rocknix-card/rocknix.img $H /mnt/sd/glitchtmp 135 > $C/T6V-copyload-$1.txt 2>&1 & LP=$!; }
}
leg() {	# leg NAME SETUP...
	n=$1; shift
	R "sh /tmp/glitchctl.sh restore > /dev/null 2>&1; $*" > $C/T6V-$n-setup.txt 2>&1
	startload $n; sleep 12
	R "nohup /tmp/glitchprobe -t 110 -m all -l /tmp/gp-V$n.log > /tmp/gp-V$n.txt 2>&1 &"
	sh tools/stress/loginloop.sh 600 2222 > $C/T6V-$n-logins.txt 2>&1
	sleep 3; R "cat /tmp/gp-V$n.txt" > $C/T6V-$n-probe.txt 2>/dev/null
	stopload
	lf=$(grep RESULT $C/T6V-$n-logins.txt | sed 's/.*: //'); ev=$(grep -c '^EVENT' $C/T6V-$n-probe.txt)
	cpus=$(grep '^EVENT' $C/T6V-$n-probe.txt | grep -o ' cpu=[0-9]*' | sort | uniq -c | tr -s ' ' | tr '\n' ',')
	st=$(R 'echo "$(cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor | tr "\n" "/") $(head -n 1 /sys/kernel/debug/mtk-mcupm-cpufreq/vmargin | cut -d" " -f1-4) maxT=$(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)"')
	rail=$(grep -E '^vproc[12] |margin to the table' $C/T6V-$n-setup.txt | sed 's/ steady samples.*//' | tr -s ' ' | tr '\n' ' ')
	say "$(printf '%-13s load=%-4s logins: %-26s probe events: %-3s %s | %s | %s' "$n" "$LOAD" "$lf" "$ev" "$cpus" "$st" "$rail")"
	sleep 5
}
one() {
	case $1 in
	mid-off)       leg $1 "$G vmargin; $MID; $RW" ;;
	mid-4)         leg $1 "$G vmargin 4 all; $MID; $RW" ;;
	mid-max)       leg $1 "$G vmargin max all; $MID; $RW" ;;
	mid-maxlittle) leg $1 "$G vmargin max little; $MID; $RW" ;;
	mid-off2)      leg $1 "$G vmargin off all; $MID; $RW" ;;
	perf-off)      leg $1 "$G vmargin off all; $PERF; $RW" ;;
	perf-max)      leg $1 "$G vmargin max all; $PERF; $RW" ;;
	mid-flag)      leg $1 "$G vmargin 0 all force; $MID; $RW" ;;
	mid-maxbig)    leg $1 "$G vmargin max big; $MID; $RW" ;;
	mid-n[0-9]*)   leg $1 "$G vmargin ${1#mid-n} all; $MID; $RW" ;;
	*) echo "unknown leg $1"; exit 2 ;;
	esac
}
R 'test -e /sys/kernel/debug/mtk-mcupm-cpufreq/vmargin' || { echo "no vmargin file on the handheld: not image 23v"; exit 1; }
say "T6V start on $(R 'uname -r'), load $LOAD; $(R 'head -n 1 /sys/kernel/debug/mtk-mcupm-cpufreq/vmargin')"
[ $LOAD = copy ] && R 'mount -o remount,rw /mnt/sd && mkdir -p /mnt/sd/glitchtmp'
[ $# -gt 0 ] || set -- mid-off mid-4 mid-max mid-maxlittle mid-off2 perf-off perf-max mid-flag
for l in "$@"; do one $l; done
R 'sh /tmp/glitchctl.sh restore' >> $P 2>&1
[ $LOAD = copy ] && R 'rm -rf /mnt/sd/glitchtmp; sync; mount -o remount,ro /mnt/sd; findmnt -no OPTIONS /mnt/sd | cut -c1-2' >> $P 2>&1
R 'for f in /tmp/gp-V*.log; do echo "== $f"; cat $f; done' > $C/T6V-all-probe-logs.txt 2>/dev/null
R 'dmesg | grep -i vmargin' > $C/T6V-dmesg-vmargin.txt 2>/dev/null
say "T6V DONE"
