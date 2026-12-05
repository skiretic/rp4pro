#!/bin/bash
# run29is.sh (in the VM): the same-tree baseline for image 30 = rp4pro-boot29i built in wt-chg / obj-chg (build30.sh 29is).
# Log: run29is.log (driver), build29is.log (compiler). Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run29is.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 29is build start $(date)" | tee run29is.log
if bash ./build30.sh 29is >> run29is.log 2>&1; then echo "29is OK" | tee -a run29is.log; else echo "29is FAILED" | tee -a run29is.log; tail -8 run29is.log; fi
echo "=== done $(date)" | tee -a run29is.log
