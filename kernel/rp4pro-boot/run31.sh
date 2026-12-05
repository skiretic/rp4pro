#!/bin/bash
# run31.sh (in the VM): image 31 = 30 + SVS/EEM applied at DVFS start (eem=2, image-31 rules; handoff-integrator.md
# "Image 31") + marker firstboot31.  build31.sh 31 (branch rp4pro-boot31 in wt-31, obj-31 rebuilt in place
# from the 30s baseline in ctl-30s-*), pack16.sh 31 obj-31 initramfs-tiny.cpio, check31.sh 31.
# Logs: run31.log (build + pack + check), build31.log (compiler), check31.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run31.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 31 build start $(date)" | tee run31.log
ok=0
if bash ./build31.sh 31 >> run31.log 2>&1; then
	echo "=== 31 pack $(date)" >> run31.log
	if ./pack16.sh 31 obj-31 initramfs-tiny.cpio >> run31.log 2>&1; then
		echo "=== 31 check $(date)" >> run31.log
		bash ./check31.sh 31 > check31.log 2>&1 && ok=1
		cat check31.log >> run31.log
	fi
fi
if [ $ok = 1 ]; then echo "31 OK" | tee -a run31.log; else echo "31 FAILED" | tee -a run31.log; tail -8 run31.log; fi
echo "=== done $(date)" | tee -a run31.log
