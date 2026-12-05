#!/bin/bash
# run27z.sh (in the VM): image 27z = 27 (26 + display LK takeover, research/display-adopt.md s6 part A) + the six deep-sleep
# commits of 26z (cherry-picked from rp4pro-boot26z: cpuidle-psci linux,s2idle-state hook, idle states s2idle + default-off,
# mtk_wdt.sleep_guard, SYST broadcast timer; test aids cpuidle_psci.s2idle_trace and timer_mediatek.s2idle_wake_ms, both 0 as
# built) + marker firstboot27z.  research/suspend.md s9.  Same flow as run26z.sh: build23z2.sh 27z (branch rp4pro-boot27z in
# wt-boot23z, obj-23z rebuilt in place: it no longer matches 26z, whose objects are kept in ctl-26z-*), pack16.sh 27z obj-23z
# initramfs-tiny.cpio, check23z2.sh 27z.  The check compares against image 27 through copies of the 27 build's files made
# read-only from obj-23u (ctl-27.config, ctl-27-board.dtb, ctl-27-modules.builtin.modinfo, ctl-27-mtk_drm_crtc.o,
# ctl-27-mtk_dsi.o, ctl-27-vmlinux, ctl-27-System.map, ctl-27-vmlinux.a.list, sums ctl-27.sha256; ctl-27-builtin/, sums
# ctl-27-builtin.sha256), Image-27.gz, initramfs-27.cpio and 27's tarball; the 26 build's objects (ctl-26-*) are the
# negative control for the display fix.  obj-23u / wt-boot23u (image 27's build) are only read.
# Logs: run27z.log (build + pack + check), build27z.log (compiler), check27z.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run27z.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 27z build start $(date)" | tee run27z.log
ok=0
if bash ./build23z2.sh 27z >> run27z.log 2>&1; then
	echo "=== 27z pack $(date)" >> run27z.log
	if ./pack16.sh 27z obj-23z initramfs-tiny.cpio >> run27z.log 2>&1; then
		echo "=== 27z check $(date)" >> run27z.log
		bash ./check23z2.sh 27z > check27z.log 2>&1 && ok=1
		cat check27z.log >> run27z.log
	fi
fi
if [ $ok = 1 ]; then echo "27z OK" | tee -a run27z.log; else echo "27z FAILED" | tee -a run27z.log; tail -8 run27z.log; fi
echo "=== done $(date)" | tee -a run27z.log
