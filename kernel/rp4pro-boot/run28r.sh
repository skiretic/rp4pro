#!/bin/bash
# run28r.sh (in the VM): step 1 of the 28w write-proof build.  obj-23u held image 27; rebuild it to image 28
# (branch rp4pro-boot28 checked out in wt-boot23u, build23w.sh 28r: same branch / marker / cpio as image 28, outputs
# that never overwrite image 28's), then save its controls (save-ctl-28r.sh).  Logs: run28r.log, build28r.log.
# Run: git -C /Volumes/rp4build/wt-boot23u checkout rp4pro-boot28 && orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28r.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28r build start $(date)" | tee run28r.log
ok=0
if bash ./build23w.sh 28r >> run28r.log 2>&1; then
	bash ./save-ctl-28r.sh >> run28r.log 2>&1 && ok=1
fi
if [ $ok = 1 ]; then echo "28r OK" | tee -a run28r.log; else echo "28r FAILED" | tee -a run28r.log; tail -8 run28r.log; fi
echo "=== done $(date)" | tee -a run28r.log
