#!/bin/bash
# run26z.sh (in the VM): image 26z = 26 (25 + microphone capture) + the deep-sleep commits of 23z and 23z2
# (rp4pro-sleep21 groundwork: cpuidle-psci linux,s2idle-state hook, idle states s2idle + default-off, mtk_wdt.sleep_guard,
# SYST broadcast timer; test aids cpuidle_psci.s2idle_trace and timer_mediatek.s2idle_wake_ms, both 0 as built) +
# marker firstboot26z.  research/suspend.md s9.  Same flow as run23z2.sh: build23z2.sh 26z (branch rp4pro-boot26z in
# wt-boot23z, obj-23z rebuilt in place: it no longer matches 23z2, whose objects of interest are kept in ctl-23z2/),
# pack16.sh 26z obj-23z initramfs-tiny.cpio, check23z2.sh 26z.  The check compares against image 26 through the control
# files of the 26 build (ctl-26.config, ctl-26-board.dtb, ctl-26-modules.builtin.modinfo, ctl-26-mtk_drm_crtc.o,
# ctl-26-vmlinux, ctl-26-vmlinux.a.list, ctl-26-builtin/, sums ctl-26.sha256), Image-26.gz, initramfs-26.cpio and 26's tarball.
# Logs: run26z.log (build + pack + check), build26z.log (compiler), check26z.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run26z.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 26z build start $(date)" | tee run26z.log
ok=0
if bash ./build23z2.sh 26z >> run26z.log 2>&1; then
	echo "=== 26z pack $(date)" >> run26z.log
	if ./pack16.sh 26z obj-23z initramfs-tiny.cpio >> run26z.log 2>&1; then
		echo "=== 26z check $(date)" >> run26z.log
		bash ./check23z2.sh 26z > check26z.log 2>&1 && ok=1
		cat check26z.log >> run26z.log
	fi
fi
if [ $ok = 1 ]; then echo "26z OK" | tee -a run26z.log; else echo "26z FAILED" | tee -a run26z.log; tail -8 run26z.log; fi
echo "=== done $(date)" | tee -a run26z.log
