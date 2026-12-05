#!/bin/bash
# run32dp.sh (in the VM): image 32dp = 30 + U11 + USB-C DP alt mode stages S1+S2 (research/handoff-integrator.md "Image 32dp")
# + marker firstboot32dp.  build32dp.sh 32dp (branch rp4pro-boot32dp in wt-32dp, obj-32dp rebuilt in place from the 30d
# baseline whose files are in ctl-30d-*), pack16.sh 32dp obj-32dp initramfs-tiny.cpio, check32dp.sh 32dp.
# Logs: run32dp.log (build + pack + check), build32dp.log (compiler), check32dp.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run32dp.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 32dp build start $(date)" | tee run32dp.log
ok=0
if bash ./build32dp.sh 32dp >> run32dp.log 2>&1; then
	echo "=== 32dp pack $(date)" >> run32dp.log
	if ./pack16.sh 32dp obj-32dp initramfs-tiny.cpio >> run32dp.log 2>&1; then
		echo "=== 32dp check $(date)" >> run32dp.log
		bash ./check32dp.sh 32dp > check32dp.log 2>&1 && ok=1
		cat check32dp.log >> run32dp.log
	fi
fi
if [ $ok = 1 ]; then echo "32dp OK" | tee -a run32dp.log; else echo "32dp FAILED" | tee -a run32dp.log; tail -8 run32dp.log; fi
echo "=== done $(date)" | tee -a run32dp.log
