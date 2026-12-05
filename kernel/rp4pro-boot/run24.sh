#!/bin/bash
# run24.sh (in the VM): image 24 = 23u2 (NOT 23u3) + the display driver fix (no SIMD in kernel
# context; research/cpu-glitch.md s7).  Same flow as run23u3.sh: build23.sh 24 via snapshot (branch rp4pro-boot24 in
# wt-boot23u, obj-23u rebuilt in place), pack16.sh with the tiny ramdisk, check23x.sh 24.
# run24.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run24.log` follows the whole run; check24.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run24.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build24.snapshot.sh
echo "=== 24 build start $(date)" | tee run24.log
ok=0
if LIVELOG=1 bash ./run-build24.snapshot.sh 24 >> run24.log 2>&1; then
	echo "=== 24 pack $(date)" >> run24.log
	if ./pack16.sh 24 obj-23u initramfs-tiny.cpio >> run24.log 2>&1; then
		echo "=== 24 check $(date)" >> run24.log
		bash ./check23x.sh 24 > check24.log 2>&1 && ok=1
		cat check24.log >> run24.log
	fi
fi
if [ $ok = 1 ]; then echo "24 OK" | tee -a run24.log; else echo "24 FAILED" | tee -a run24.log; tail -8 run24.log; fi
echo "=== done $(date)" | tee -a run24.log
