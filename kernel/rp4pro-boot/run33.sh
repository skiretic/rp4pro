#!/bin/bash
# run33.sh (in the VM): image 33 = 31 (SVS apply) + 32dp code (U11, DP alt mode S1+S2) + source PDO flags (handoff-integrator.md "Image 33")
# + marker firstboot33.  build33.sh 33 (branch rp4pro-boot33 in wt-33, obj-33 rebuilt in place from the 31b
# baseline whose files are in ctl-31b-*), pack16.sh 33 obj-33 initramfs-tiny.cpio, check33.sh 33.
# Logs: run33.log (build + pack + check), build33.log (compiler), check33.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run33.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 33 build start $(date)" | tee run33.log
ok=0
if bash ./build33.sh 33 >> run33.log 2>&1; then
	echo "=== 33 pack $(date)" >> run33.log
	if ./pack16.sh 33 obj-33 initramfs-tiny.cpio >> run33.log 2>&1; then
		echo "=== 33 check $(date)" >> run33.log
		bash ./check33.sh 33 > check33.log 2>&1 && ok=1
		cat check33.log >> run33.log
	fi
fi
if [ $ok = 1 ]; then echo "33 OK" | tee -a run33.log; else echo "33 FAILED" | tee -a run33.log; tail -8 run33.log; fi
echo "=== done $(date)" | tee -a run33.log
