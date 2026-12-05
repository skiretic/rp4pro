#!/bin/bash
# run31b.sh (in the VM): the same-tree baseline for image 33 = rp4pro-boot31 built in wt-33 / obj-33 (build33.sh 31b).
# Log: run31b.log (driver), build31b.log (compiler). Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run31b.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 31b build start $(date)" | tee run31b.log
if bash ./build33.sh 31b >> run31b.log 2>&1; then echo "31b OK" | tee -a run31b.log; else echo "31b FAILED" | tee -a run31b.log; tail -8 run31b.log; fi
echo "=== done $(date)" | tee -a run31b.log
