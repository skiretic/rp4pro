#!/bin/sh
# ztest.sh SECS [STATES] [DELAY]: one s2idle cycle with an RTC wake after SECS (suspend.md s8.3 step 2, s9.5).
# STATES = idle states to enable on all CPUs (default "4"; "1" = cpuoff only, "1 2" = + clusteroff, "3" = mcusysoff,
# "4" = SPM s2idle); DELAY = seconds to wait before suspending (time to unplug USB).  Result in /tmp/z-last.txt.
# Optional environment (v2, 2026-12-04):
#   ZGUARD=0|1   mtk_wdt sleep guard (default 1).  It only protects states 1-2: for states 3-4 TF-A stops TOPRGU
#                itself when it hands the SoC to the SPM (suspend.md Z4), so a dead SPM sleep needs the power key.
#   ZRTC=0|1     set the RTC wake alarm at +SECS (default 1); 0 = no RTC alarm (SYST-only or key wake).
#   ZSYST=ms     image 23z2 only: SoC system timer wake alarm (timer_mediatek.s2idle_wake_ms), default 0 = off.
#   ZTRACE=n     image 23z2 only: budget of traced s2idle PSCI entries (cpuidle_psci.s2idle_trace), default 48.
#   ZPT=0|1      pm_print_times (default 0; 1 = the per-device callback log of run 23z, about 170 KB).
# With ZGUARD=1 keep SECS and ZSYST below 25 s: any longer sleep is reset by the guard.
S=${1:-20}; ST=${2:-4}; D=${3:-0}; O=/tmp/z-last.txt
G=${ZGUARD:-1}; RTC=${ZRTC:-1}; SY=${ZSYST:-0}; TR=${ZTRACE:-48}; PT=${ZPT:-0}
B=/sys/devices/system/cpu
PT_F=/sys/module/cpuidle_psci/parameters/s2idle_trace; SY_F=/sys/module/timer_mediatek/parameters/s2idle_wake_ms
spm() { for o in 0x634 0x640 0x638 0x17c 0x110 0x160 0x114 0x84c; do printf "%s=%s " $o $(busybox devmem $((0x10006000+o)) 32); done; echo; }
lat() { for o in 0x800 0x808 0x810 0x814 0x820 0x828 0x82c 0x830 0x834 0x838 0x83c 0x840 0x844 0x848; do printf "%s=%s " $o $(busybox devmem $((0x10006000+o)) 32); done; echo; }
rgu() { printf "MODE=%s LEN=%s STA=%s NONRST2=%s" $(busybox devmem 0x10007000 32) $(busybox devmem 0x10007004 32) $(busybox devmem 0x1000700c 32) $(busybox devmem 0x10007024 32); echo; }
mbox() { for a in 0x1031fec0 0x1031fed0 0x1031fed8 0x1031fedc 0x1031fee0; do printf "%s " $(busybox devmem $a 32); done; echo; }
use() { for n in 1 2 3 4; do printf "s%s:" $n; for c in 0 1 2 3 4 5 6 7; do printf "%s/%s " $(cat $B/cpu$c/cpuidle/state$n/s2idle/usage) $(cat $B/cpu$c/cpuidle/state$n/rejected 2>/dev/null || echo -); done; done; echo; }
alloff() { for c in $B/cpu[0-7]/cpuidle; do for n in 1 2 3 4; do echo 1 > $c/state$n/disable; done; done; }
{
echo "ztest v2 secs=$S states='$ST' delay=$D guard=$G rtc=$RTC syst_ms=$SY trace=$TR uptime=$(cut -d' ' -f1 /proc/uptime) rel=$(uname -r)"
echo N > /sys/module/printk/parameters/console_suspend
echo $G > /sys/module/mtk_wdt/parameters/sleep_guard
echo $PT > /sys/power/pm_print_times
echo 1 > /sys/power/pm_debug_messages 2>/dev/null
[ -e $PT_F ] && echo $TR > $PT_F || echo "no s2idle_trace parameter (image older than 23z2)"
if [ -e $SY_F ]; then echo $SY > $SY_F; elif [ "$SY" != 0 ]; then echo "no s2idle_wake_ms parameter (image older than 23z2): ZSYST ignored"; fi
alloff; for c in $B/cpu[0-7]/cpuidle; do for n in $ST; do echo 0 > $c/state$n/disable; done; done
echo "spm before: $(spm)"
echo "spm latch before: $(lat)"
echo "rgu before: $(rgu)"
echo "mbox3 before (AP_READY PWR_CTRL_EN BUCK ARMPLL TASK_STA): $(mbox)"
echo "s2idle usage/rejected before: $(use)"
[ "$D" -gt 0 ] && sleep $D
echo 0 > /sys/class/rtc/rtc0/wakealarm 2>/dev/null
[ "$RTC" = 1 ] && echo +$S > /sys/class/rtc/rtc0/wakealarm
t0=$(cut -d' ' -f1 /proc/uptime); r0=$(cat /sys/class/rtc/rtc0/since_epoch)
echo "ztest: freeze states '$ST' rtc=$RTC/$S s syst=$SY ms guard=$G at rtc $r0" > /dev/kmsg
echo freeze > /sys/power/state; rc=$?
t1=$(cut -d' ' -f1 /proc/uptime); r1=$(cat /sys/class/rtc/rtc0/since_epoch)
alloff
echo 0 > /sys/module/mtk_wdt/parameters/sleep_guard
[ -e $SY_F ] && echo 0 > $SY_F
[ -e $PT_F ] && echo 0 > $PT_F
echo 0 > /sys/class/rtc/rtc0/wakealarm 2>/dev/null
echo "freeze rc=$rc uptime $t0 -> $t1, rtc elapsed $((r1-r0)) s"
echo "spm after:  $(spm)"
echo "spm latch after:  $(lat)"
echo "rgu after:  $(rgu)"
echo "mbox3 after:  $(mbox)"
echo "s2idle usage/rejected after:  $(use)"
echo "wakeup irq: $(cat /sys/power/pm_wakeup_irq 2>/dev/null) last_failed: $(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null) success=$(cat /sys/power/suspend_stats/success 2>/dev/null) fail=$(cat /sys/power/suspend_stats/fail 2>/dev/null)"
dmesg | grep -a -E "PM: (suspend|resume|Wake)|s2idle|CHOPIN-(ABORT|WAKEUP)|wake alarm|sleep guard|Freezing|Restarting|ztest:" | tail -40
echo ZTEST-END
} > $O 2>&1
