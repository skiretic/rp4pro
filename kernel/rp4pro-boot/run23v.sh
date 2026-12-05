#!/bin/bash
# run23v.sh (in the VM): image 23v = 23u2 (NOT 23u3) + the MCUPM cpufreq voltage-margin diagnostic (vmargin, off by
# default; research/cpu-glitch.md s6).  Same flow as run23u3.sh: build23.sh 23v via snapshot (branch rp4pro-boot23v in
# wt-boot23u, obj-23u rebuilt in place), pack16.sh with the tiny ramdisk, check23x.sh 23v.
# run23v.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run23v.log` follows the whole run; check23v.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23v.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build23v.snapshot.sh
echo "=== 23v build start $(date)" | tee run23v.log
ok=0
if LIVELOG=1 bash ./run-build23v.snapshot.sh 23v >> run23v.log 2>&1; then
	echo "=== 23v pack $(date)" >> run23v.log
	if ./pack16.sh 23v obj-23u initramfs-tiny.cpio >> run23v.log 2>&1; then
		echo "=== 23v check $(date)" >> run23v.log
		bash ./check23x.sh 23v > check23v.log 2>&1 && ok=1
		cat check23v.log >> run23v.log
	fi
fi
if [ $ok = 1 ]; then echo "23v OK" | tee -a run23v.log; else echo "23v FAILED" | tee -a run23v.log; tail -8 run23v.log; fi
echo "=== done $(date)" | tee -a run23v.log
