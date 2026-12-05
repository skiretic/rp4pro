#!/bin/bash
# run28a.sh (in the VM): image 28a = 28e + the SVS/EEM apply step (mediatek_cpufreq_mcupm.eem=2: calibrated table to MCUPM at
# INIT_PTBL when every check passes; research/handoff-integrator.md "Image 28a") + marker firstboot28a.  build28a.sh 28a (branch
# rp4pro-boot28a in wt-svs, obj-svs rebuilt in place from the 28e state whose files are in ctl-28e-*), pack16.sh 28a obj-svs
# initramfs-tiny.cpio, check28a.sh 28a.
# Logs: run28a.log (build + pack + check), build28a.log (compiler), check28a.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28a.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28a build start $(date)" | tee run28a.log
ok=0
if bash ./build28a.sh 28a >> run28a.log 2>&1; then
	echo "=== 28a pack $(date)" >> run28a.log
	if ./pack16.sh 28a obj-svs initramfs-tiny.cpio >> run28a.log 2>&1; then
		echo "=== 28a check $(date)" >> run28a.log
		bash ./check28a.sh 28a > check28a.log 2>&1 && ok=1
		cat check28a.log >> run28a.log
	fi
fi
if [ $ok = 1 ]; then echo "28a OK" | tee -a run28a.log; else echo "28a FAILED" | tee -a run28a.log; tail -8 run28a.log; fi
echo "=== done $(date)" | tee -a run28a.log
