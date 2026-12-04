#!/bin/bash
# run23u2.sh (in the VM): image 23u2 = 23u + the TCPC supply rename (FINDINGS U1/U2).  Same flow as run23.sh:
# build23.sh 23u2 via snapshot (branch rp4pro-boot23u2 in wt-boot23u, obj-23u rebuilt in place), pack16.sh with
# the tiny ramdisk, check23x.sh 23u2.  Logs run23u2.log, check23u2.log in out-rp4pro.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23u2.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build23u2.snapshot.sh
echo "=== 23u2 $(date)"
if bash ./run-build23u2.snapshot.sh 23u2 > run23u2.log 2>&1 && ./pack16.sh 23u2 obj-23u initramfs-tiny.cpio >> run23u2.log 2>&1 && bash ./check23x.sh 23u2 > check23u2.log 2>&1; then echo "23u2 OK"; else echo "23u2 FAILED"; tail -8 run23u2.log; tail -8 check23u2.log 2>/dev/null; fi
echo "=== done $(date)"
