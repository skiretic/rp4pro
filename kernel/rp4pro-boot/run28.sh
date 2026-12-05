#!/bin/bash
# run28.sh (in the VM): image 28 = 27z + the MCUPM boot handshake and the CPU-off idle states on by default
# (drivers/soc/mediatek/mtk-mcupm-lp.c, CONFIG_MTK_MCUPM_LP=y; research/handoff-integrator.md "Image 28") + marker firstboot28.
# build23z2.sh 28 (branch rp4pro-boot28 in wt-boot23z, obj-23z rebuilt in place: it no longer matches 27z, whose files were
# saved first by save-ctl-27z.sh into ctl-27z-*), pack16.sh 28 obj-23z initramfs-tiny.cpio, check23z2.sh 28.
# Logs: run28.log (build + pack + check), build28.log (compiler), check28.log (check alone).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28.sh'
cd /Volumes/rp4build/out-rp4pro
echo "=== 28 build start $(date)" | tee run28.log
ok=0
if bash ./build23z2.sh 28 >> run28.log 2>&1; then
	echo "=== 28 pack $(date)" >> run28.log
	if ./pack16.sh 28 obj-23z initramfs-tiny.cpio >> run28.log 2>&1; then
		echo "=== 28 check $(date)" >> run28.log
		bash ./check23z2.sh 28 > check28.log 2>&1 && ok=1
		cat check28.log >> run28.log
	fi
fi
if [ $ok = 1 ]; then echo "28 OK" | tee -a run28.log; else echo "28 FAILED" | tee -a run28.log; tail -8 run28.log; fi
echo "=== done $(date)" | tee -a run28.log
