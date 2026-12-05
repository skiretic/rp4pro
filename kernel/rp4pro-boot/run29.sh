#!/bin/bash
# run29.sh (in the VM): image 29 = 28 + the fan default (QUIET 77 from boot, one 90 C emergency trip, pwm-fan duty =
# max(pwm1, cooling floor)) + the board NTC thermal zone (research/handoff-integrator.md "Image 29") + marker firstboot29.
# build23z2.sh 29 (branch rp4pro-boot29 in wt-boot23z, obj-23z rebuilt in place: it no longer matches 28, whose files were
# saved first by save-ctl-28.sh into ctl-28-*), pack16.sh 29 obj-23z initramfs-tiny.cpio, check23z2.sh 29.
# Logs: run29.log (build + pack + check), build29.log (compiler), check29.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run29.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 29 build start $(date)" | tee run29.log
ok=0
if bash ./build23z2.sh 29 >> run29.log 2>&1; then
	echo "=== 29 pack $(date)" >> run29.log
	if ./pack16.sh 29 obj-23z initramfs-tiny.cpio >> run29.log 2>&1; then
		echo "=== 29 check $(date)" >> run29.log
		bash ./check23z2.sh 29 > check29.log 2>&1 && ok=1
		cat check29.log >> run29.log
	fi
fi
if [ $ok = 1 ]; then echo "29 OK" | tee -a run29.log; else echo "29 FAILED" | tee -a run29.log; tail -8 run29.log; fi
echo "=== done $(date)" | tee -a run29.log
