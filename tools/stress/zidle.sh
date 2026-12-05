#!/bin/sh
# zidle.sh STATE "CPUS" SECS: RUNTIME test of one cpuidle state (suspend.md s9.5, step R1-R3).
#   STATE 1 = cpuoff, 2 = clusteroff, 3 = mcusysoff (never 4: s2idle only).  CPUS = list like "7" or "1 2 3 4 5 6 7"
#   or "0 1 2 3 4 5 6 7".  The state is enabled on those CPUs for SECS seconds and disabled again.
# No sleep, no watchdog change: the kernel keeps feeding TOPRGU, a full hang resets after <= 31 s (states 1-2;
# state 3 hands the SoC to the SPM idle path, where TF-A stops TOPRGU and arms the SPM watchdog instead).
# Result in /tmp/zi-last.txt and on stdout.  Marks go to /dev/kmsg so pstore shows how far it got.
ST=${1:-1}; CPUS=${2:-7}; SECS=${3:-20}; O=/tmp/zi-last.txt
case "$ST" in 1|2|3) ;; *) echo "STATE must be 1, 2 or 3"; exit 1 ;; esac
B=/sys/devices/system/cpu
mark() { echo "zidle: $*" > /dev/kmsg 2>/dev/null; }
row() { for c in $CPUS; do d=$B/cpu$c/cpuidle/state$ST; printf "cpu%s:%s/%s/%s " $c $(cat $d/usage) $(cat $d/time) $(cat $d/rejected 2>/dev/null || echo -); done; echo; }
mbox() { for a in 0x1031fec0 0x1031fed0 0x1031fed8 0x1031fedc 0x1031fee0; do printf "%s " $(busybox devmem $a 32); done; echo; }
rgu() { printf "MODE=%s NONRST2=%s\n" $(busybox devmem 0x10007000 32) $(busybox devmem 0x10007024 32); }
syst() { grep -i -E "10017000|sys_timer|clkevt" /proc/interrupts | awk '{s=0; for(i=2;i<=9;i++) s+=$i; print $1 s " (" $NF ")"}' | tr '\n' ' '; echo; }
off() { for c in $CPUS; do echo 1 > $B/cpu$c/cpuidle/state$ST/disable; done; }
trap 'off; mark "aborted, state$ST off"; exit 1' INT TERM
{
echo "zidle state$ST ($(cat $B/cpu0/cpuidle/state$ST/name)) cpus='$CPUS' secs=$SECS uptime=$(cut -d' ' -f1 /proc/uptime) rel=$(uname -r)"
echo "broadcast: $(cat /sys/devices/system/clockevents/broadcast/current_device)  syst irqs: $(syst)"
echo "mbox3 before (AP_READY PWR_CTRL_EN BUCK ARMPLL TASK_STA): $(mbox)"
echo "rgu before: $(rgu)"
echo "usage/time_us/rejected before: $(row)"
mark "state$ST on, cpus $CPUS, $SECS s"
for c in $CPUS; do echo 0 > $B/cpu$c/cpuidle/state$ST/disable; done
t=0
while [ $t -lt $SECS ]; do
	# timer sanity on the first listed CPU: 5 x 200 ms sleeps must take about 1 s
	c1=${CPUS%% *}; m=$(printf "%x" $((1 << c1)))
	a=$(cut -d' ' -f1 /proc/uptime); for i in 1 2 3 4 5; do taskset $m usleep 200000; done; b=$(cut -d' ' -f1 /proc/uptime)
	t=$((t + 1))
	[ $((t % 5)) = 0 ] && { mark "alive $t s"; echo "t=$t s: 5x200ms on cpu$c1 took $(awk "BEGIN{printf \"%.2f\", $b-$a}") s; $(row)"; }
done
off
mark "state$ST off"
echo "usage/time_us/rejected after:  $(row)"
echo "mbox3 after:  $(mbox)"
echo "rgu after:  $(rgu)"
echo "syst irqs: $(syst)"
dmesg | grep -a -i -E "psci|cpuidle|rcu|stall|lockup|SError|Unable|BUG|WARN|clkevt" | tail -8
echo ZIDLE-END
} 2>&1 | tee $O
