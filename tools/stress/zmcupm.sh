#!/bin/sh
# zmcupm.sh [apply|apply-sspm]: MCUPM cpu-pm mailbox (mbox3, suspend.md S23/S24, s9.5 step M).
# Without an argument: read-only dump of the MCUPM slots.
# "apply" = the vendor kernel's boot handshake (4.19 mtk_lp_plat_apmcu_mbox.c mtk_wait_mbox_init_done +
# mtk_notify_subsys_ap_ready), done by hand, only if TASK_STA reads 1 (INIT) and uptime >= 60 s:
#   ARMPLL_MODE = 2 (MCUPM_ARMPLL_OFF), BUCK_MODE = 2 (MCUPM_BUCK_OFF_MODE),
#   PWR_CTRL_EN = 7 (MCUSYS 1 | BUCK 2 | ARMPLL 4; CM 8 not set: no CM_MGR here), AP_READY = 1.
# Expected afterwards: TASK_STA 2 (INIT_FINISH) or 3 (WAIT) = what the vendor calls "MCUPM ready".
# It lets MCUPM switch the CPU bucks and the ARM PLLs off in MCUSYS-off: OWNER GO NEEDED.  The vendor TF-A does not
# do this handshake (BL31 only has set/get of BUCK_MODE and ARMPLL_MODE and get of PWR_CTRL_EN, suspend.md Z6).
# "apply-sspm" = "apply" preceded by the vendor's SSPM AP_READY write (SSPM mbox3 slot 17 = 0x10480044, address
# derived, never accessed under mainline: a bus access to the SSPM block may fault).  Only if "apply" is not enough.
A=0x1031fec0
rd() { busybox devmem $(printf "0x%x" $(($A + 4 * $1))) 32; }
wr() { busybox devmem $(printf "0x%x" $(($A + 4 * $1))) 32 $2; }
dump() { echo "AP_READY=$(rd 0) PWR_CTRL_EN=$(rd 4) L3_MODE=$(rd 5) BUCK_MODE=$(rd 6) ARMPLL_MODE=$(rd 7) TASK_STA=$(rd 8) WAKEUP_CPU=$(rd 12)"; }
dump
case "$1" in apply|apply-sspm) ;; *) exit 0 ;; esac
[ "$(rd 8)" = 0x00000001 ] || { echo "TASK_STA is not 1 (INIT): nothing written"; exit 1; }
[ "$(cut -d. -f1 /proc/uptime)" -ge 60 ] || { echo "uptime < 60 s: wait (the vendor kernel does, S23)"; exit 1; }
echo "zmcupm: $1" > /dev/kmsg
[ "$1" = apply-sspm ] && busybox devmem 0x10480044 32 1
wr 7 2; wr 6 2; wr 4 7; wr 0 1
for i in 1 2 3; do sleep 1; dump; done
