#!/bin/bash
# run28s.sh (in the VM): step 1 of the 28e build.  obj-svs is new (fresh tree for the 28e agent); build rp4pro-boot28 in
# it (wt-svs HEAD = rp4pro-boot28, build28e.sh 28s: same branch / marker / cpio as image 28, outputs that never overwrite
# image 28's), then save its controls (save-ctl-28s.sh).  Logs: run28s.log, build28s.log.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28s.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28s build start $(date)" | tee run28s.log
ok=0
if bash ./build28e.sh 28s >> run28s.log 2>&1; then
	bash ./save-ctl-28s.sh >> run28s.log 2>&1 && ok=1
fi
if [ $ok = 1 ]; then echo "28s OK" | tee -a run28s.log; else echo "28s FAILED" | tee -a run28s.log; tail -8 run28s.log; fi
echo "=== done $(date)" | tee -a run28s.log
