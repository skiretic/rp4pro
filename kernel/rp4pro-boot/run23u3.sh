#!/bin/bash
# run23u3.sh (in the VM): image 23u3 = 23u2 + the TCPC power-status alert unmasked (FINDINGS U4/U5) + the gadget
# pullup kept across mtu3_stop() (no gadget after a host session on 23u2).  Same flow as
# run23u2.sh: build23.sh 23u3 via snapshot (branch rp4pro-boot23u3 in wt-boot23u, obj-23u rebuilt in place),
# pack16.sh with the tiny ramdisk, check23x.sh 23u3.  Logs run23u3.log, check23u3.log in out-rp4pro.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23u3.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build23u3.snapshot.sh
echo "=== 23u3 $(date)"
if bash ./run-build23u3.snapshot.sh 23u3 > run23u3.log 2>&1 && ./pack16.sh 23u3 obj-23u initramfs-tiny.cpio >> run23u3.log 2>&1 && bash ./check23x.sh 23u3 > check23u3.log 2>&1; then echo "23u3 OK"; else echo "23u3 FAILED"; tail -8 run23u3.log; tail -8 check23u3.log 2>/dev/null; fi
echo "=== done $(date)"
