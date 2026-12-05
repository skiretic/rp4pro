#!/bin/bash
# run30s.sh (in the VM): the same-tree baseline for image 31 = rp4pro-boot30 built in wt-31 / obj-31 (build31.sh 30s).
# Log: run30s.log (driver), build30s.log (compiler). Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run30s.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 30s build start $(date)" | tee run30s.log
if bash ./build31.sh 30s >> run30s.log 2>&1; then echo "30s OK" | tee -a run30s.log; else echo "30s FAILED" | tee -a run30s.log; tail -8 run30s.log; fi
echo "=== done $(date)" | tee -a run30s.log
