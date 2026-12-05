#!/bin/bash
# run26.sh (in the VM): image 26 = 25 + the microphone capture series of rp4pro-mic (MT6359 mic types DCC, plain
# pull-down for the MTKAIF off states, the Capture_1 front end, the MTKAIF calibration at card init;
# research/audio-mic.md s5).  Same flow as run25.sh: build23.sh 26
# via snapshot (branch rp4pro-boot26 in wt-boot23u, obj-23u rebuilt in place), pack16.sh with the tiny ramdisk,
# check23x.sh 26.  The check needs the 25 control files saved before the rebuild (ctl-25.config, ctl-25-board.dtb,
# ctl-25-mt6893-rp4pro.o/.ko, ctl-25-mtu3_dr.o/_host.o/_core.o, ctl-25-mtk_drm_crtc.o, ctl-25-modules.builtin.modinfo,
# ctl-25-vmlinux, ctl-25-System.map, ctl-25-vmlinux.a.list, ctl-25-builtin/ = every vmlinux.a member of the 25 build)
# and still the 24 ones the 25 checks use (ctl-24-*).
# run26.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run26.log` follows the whole run; check26.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run26.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build26.snapshot.sh
echo "=== 26 build start $(date)" | tee run26.log
ok=0
if LIVELOG=1 bash ./run-build26.snapshot.sh 26 >> run26.log 2>&1; then
	echo "=== 26 pack $(date)" >> run26.log
	if ./pack16.sh 26 obj-23u initramfs-tiny.cpio >> run26.log 2>&1; then
		echo "=== 26 check $(date)" >> run26.log
		bash ./check23x.sh 26 > check26.log 2>&1 && ok=1
		cat check26.log >> run26.log
	fi
fi
if [ $ok = 1 ]; then echo "26 OK" | tee -a run26.log; else echo "26 FAILED" | tee -a run26.log; tail -8 run26.log; fi
echo "=== done $(date)" | tee -a run26.log
