#!/bin/sh
# ztest.sh SECS [STATES] [DELAY]: one s2idle cycle with an RTC wake after SECS (suspend.md s8.3 step 2).
# STATES = idle states to enable on all CPUs (default "4"); DELAY = seconds to wait before suspending
# (time to unplug USB). Result in /tmp/z-last.txt. Watchdog sleep guard on: a hang resets in <= 31 s.
S=${1:-20}; ST=${2:-4}; D=${3:-0}; O=/tmp/z-last.txt
spm() { for o in 0x634 0x640 0x638 0x17c 0x110 0x160 0x114 0x84c; do printf "%s=%s " $o $(busybox devmem $((0x10006000+o)) 32); done; echo; }
{
echo "ztest secs=$S states=$ST delay=$D uptime=$(cut -d' ' -f1 /proc/uptime)"
echo N > /sys/module/printk/parameters/console_suspend
echo 1 > /sys/module/mtk_wdt/parameters/sleep_guard
echo 1 > /sys/power/pm_print_times
for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle; do for n in 1 2 3 4; do echo 1 > $c/state$n/disable; done; for n in $ST; do echo 0 > $c/state$n/disable; done; done
echo "spm before: $(spm)"
echo "usage before: $(cat /sys/devices/system/cpu/cpu*/cpuidle/state4/s2idle/usage | tr '\n' ' ')"
[ "$D" -gt 0 ] && sleep $D
echo 0 > /sys/class/rtc/rtc0/wakealarm 2>/dev/null
echo +$S > /sys/class/rtc/rtc0/wakealarm
t0=$(cut -d' ' -f1 /proc/uptime); r0=$(cat /sys/class/rtc/rtc0/since_epoch)
echo freeze > /sys/power/state; rc=$?
t1=$(cut -d' ' -f1 /proc/uptime); r1=$(cat /sys/class/rtc/rtc0/since_epoch)
echo "freeze rc=$rc uptime $t0 -> $t1, rtc elapsed $((r1-r0)) s"
echo "spm after:  $(spm)"
echo "usage after:  $(cat /sys/devices/system/cpu/cpu*/cpuidle/state4/s2idle/usage | tr '\n' ' ')"
for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle; do for n in 1 2 3 4; do echo 1 > $c/state$n/disable; done; done
echo 0 > /sys/module/mtk_wdt/parameters/sleep_guard
echo "wakeup: $(cat /sys/power/pm_wakeup_irq 2>/dev/null) last_failed: $(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null) success=$(cat /sys/power/suspend_stats/success 2>/dev/null) fail=$(cat /sys/power/suspend_stats/fail 2>/dev/null)"
dmesg | grep -E "PM:|suspend|s2idle|wakeup|wdt|Freezing|Restarting" | tail -14
echo ZTEST-END
} > $O 2>&1
