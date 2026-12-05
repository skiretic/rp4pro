#!/bin/bash
# run29i.sh (in the VM): image 29i = 29 + the i2c3 bus enabled for userspace reads of the SGM41513 charger (DT only, no child
# node, no driver; research/handoff-integrator.md "Image 29i") + marker firstboot29i.
# build23z2.sh 29i (branch rp4pro-boot29i in wt-boot23z, obj-23z rebuilt in place: it no longer matches 29, whose files were
# saved first by save-ctl-29.sh into ctl-29-*), pack16.sh 29i obj-23z initramfs-tiny.cpio, check23z2.sh 29i.
# Logs: run29i.log (build + pack + check), build29i.log (compiler), check29i.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run29i.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 29i build start $(date)" | tee run29i.log
ok=0
if bash ./build23z2.sh 29i >> run29i.log 2>&1; then
	echo "=== 29i pack $(date)" >> run29i.log
	if ./pack16.sh 29i obj-23z initramfs-tiny.cpio >> run29i.log 2>&1; then
		echo "=== 29i check $(date)" >> run29i.log
		bash ./check23z2.sh 29i > check29i.log 2>&1 && ok=1
		cat check29i.log >> run29i.log
	fi
fi
if [ $ok = 1 ]; then echo "29i OK" | tee -a run29i.log; else echo "29i FAILED" | tee -a run29i.log; tail -8 run29i.log; fi
echo "=== done $(date)" | tee -a run29i.log
