#!/bin/bash
# run28e.sh (in the VM): image 28e = 28 + the SVS/EEM INIT02 calculation in the MCUPM cpufreq driver, compute and log only
# (research/handoff-integrator.md "Image 28e") + marker firstboot28e.  build28e.sh 28e (branch rp4pro-boot28e in wt-svs, obj-svs
# rebuilt in place from the 28s baseline whose files are in ctl-28s-*), pack16.sh 28e obj-svs initramfs-tiny.cpio, check28e.sh 28e.
# Logs: run28e.log (build + pack + check), build28e.log (compiler), check28e.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28e.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28e build start $(date)" | tee run28e.log
ok=0
if bash ./build28e.sh 28e >> run28e.log 2>&1; then
	echo "=== 28e pack $(date)" >> run28e.log
	if ./pack16.sh 28e obj-svs initramfs-tiny.cpio >> run28e.log 2>&1; then
		echo "=== 28e check $(date)" >> run28e.log
		bash ./check28e.sh 28e > check28e.log 2>&1 && ok=1
		cat check28e.log >> run28e.log
	fi
fi
if [ $ok = 1 ]; then echo "28e OK" | tee -a run28e.log; else echo "28e FAILED" | tee -a run28e.log; tail -8 run28e.log; fi
echo "=== done $(date)" | tee -a run28e.log
