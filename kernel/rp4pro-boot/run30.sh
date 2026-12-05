#!/bin/bash
# run30.sh (in the VM): image 30 = 29i + the SGM41513 second charger kept off at boot (rp4pro-sgm41513, built in; research/
# handoff-integrator.md "Image 30") + marker firstboot30.  build30.sh 30 (branch rp4pro-boot30 in wt-chg, obj-chg rebuilt in place
# from the 29is baseline whose files are in ctl-29is-*), pack16.sh 30 obj-chg initramfs-tiny.cpio, check30.sh 30.
# Logs: run30.log (build + pack + check), build30.log (compiler), check30.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run30.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 30 build start $(date)" | tee run30.log
ok=0
if bash ./build30.sh 30 >> run30.log 2>&1; then
	echo "=== 30 pack $(date)" >> run30.log
	if ./pack16.sh 30 obj-chg initramfs-tiny.cpio >> run30.log 2>&1; then
		echo "=== 30 check $(date)" >> run30.log
		bash ./check30.sh 30 > check30.log 2>&1 && ok=1
		cat check30.log >> run30.log
	fi
fi
if [ $ok = 1 ]; then echo "30 OK" | tee -a run30.log; else echo "30 FAILED" | tee -a run30.log; tail -8 run30.log; fi
echo "=== done $(date)" | tee -a run30.log
