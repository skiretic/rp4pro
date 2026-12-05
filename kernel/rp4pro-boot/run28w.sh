#!/bin/bash
# run28w.sh (in the VM): image 28w = 28 + one compiled-in UFS write window (CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW: LUN 2,
# LBA 206080..208127 = init_boot_a; research/handoff-integrator.md "Image 28w") + marker firstboot28w.
# Prerequisite (done once, run28r.sh): obj-23u rebuilt to image 28 (build23w.sh 28r) and its controls saved (ctl-28r-*).
# Then: branch rp4pro-boot28w checked out in wt-boot23u, build23w.sh 28w (obj-23u rebuilt in place: it no longer matches
# 28r afterwards), pack16.sh 28w obj-23u initramfs-tiny.cpio, check23w.sh 28w.
# Logs: run28w.log (build + pack + check), build28w.log (compiler), check28w.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28w.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28w build start $(date)" | tee run28w.log
ok=0
if bash ./build23w.sh 28w >> run28w.log 2>&1; then
	echo "=== 28w pack $(date)" >> run28w.log
	if ./pack16.sh 28w obj-23u initramfs-tiny.cpio >> run28w.log 2>&1; then
		echo "=== 28w check $(date)" >> run28w.log
		bash ./check23w.sh 28w > check28w.log 2>&1 && ok=1
		cat check28w.log >> run28w.log
	fi
fi
if [ $ok = 1 ]; then echo "28w OK" | tee -a run28w.log; else echo "28w FAILED" | tee -a run28w.log; tail -8 run28w.log; fi
echo "=== done $(date)" | tee -a run28w.log
