#!/bin/bash
# run23f.sh (in the VM): image 23f = 23u2 (NOT 23u3) + the display driver fix (no SIMD in kernel
# context; research/cpu-glitch.md s7).  Same flow as run23u3.sh: build23.sh 23f via snapshot (branch rp4pro-boot23f in
# wt-boot23u, obj-23u rebuilt in place), pack16.sh with the tiny ramdisk, check23x.sh 23f.
# run23f.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run23f.log` follows the whole run; check23f.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23f.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build23f.snapshot.sh
echo "=== 23f build start $(date)" | tee run23f.log
ok=0
if LIVELOG=1 bash ./run-build23f.snapshot.sh 23f >> run23f.log 2>&1; then
	echo "=== 23f pack $(date)" >> run23f.log
	if ./pack16.sh 23f obj-23u initramfs-tiny.cpio >> run23f.log 2>&1; then
		echo "=== 23f check $(date)" >> run23f.log
		bash ./check23x.sh 23f > check23f.log 2>&1 && ok=1
		cat check23f.log >> run23f.log
	fi
fi
if [ $ok = 1 ]; then echo "23f OK" | tee -a run23f.log; else echo "23f FAILED" | tee -a run23f.log; tail -8 run23f.log; fi
echo "=== done $(date)" | tee -a run23f.log
