#!/bin/bash
# run30d.sh (in the VM): the same-tree baseline for image 32dp = rp4pro-boot30 built in wt-32dp / obj-32dp (build32dp.sh 30d).
# Log: run30d.log (driver), build30d.log (compiler). Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run30d.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 30d build start $(date)" | tee run30d.log
if bash ./build32dp.sh 30d >> run30d.log 2>&1; then echo "30d OK" | tee -a run30d.log; else echo "30d FAILED" | tee -a run30d.log; tail -8 run30d.log; fi
echo "=== done $(date)" | tee -a run30d.log
