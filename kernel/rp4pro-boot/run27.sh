#!/bin/bash
# run27.sh (in the VM): image 27 = 26 + display fix A of research/display-adopt.md s6: the first CRTC0 enable stops and
# resets the path LK left streaming (DSI0 to command mode at a frame boundary + engine reset, OVL / RDMA / PQ stopped and
# reset by CPU writes, mutex and mmsys routing removed) before the normal enable reprograms it and the encoder enable does
# the full DSI bring-up; the panel stays adopted.  NOT fix B (the underflow-storm safety net): one change per image.
# Same flow as run26.sh: build23.sh 27 via snapshot (branch rp4pro-boot27 in wt-boot23u, obj-23u rebuilt in place),
# pack16.sh with the tiny ramdisk, check23x.sh 27.  The check needs the 26 control files saved before the rebuild
# (ctl-26.config, ctl-26-board.dtb, ctl-26-modules.builtin.modinfo, ctl-26-mtk_drm_crtc.o, ctl-26-mtk_dsi.o and the other
# ctl-26-mtk_*.o, ctl-26-vmlinux, ctl-26-System.map, ctl-26-vmlinux.a.list, sums in ctl-26.sha256, ctl-26-builtin/ =
# every vmlinux.a member of the 26 build) and still the 24 / 25 ones the older checks use (ctl-24-*, ctl-25-*).
# run27.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run27.log` follows the whole run; check27.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run27.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build27.snapshot.sh
echo "=== 27 build start $(date)" | tee run27.log
ok=0
if LIVELOG=1 bash ./run-build27.snapshot.sh 27 >> run27.log 2>&1; then
	echo "=== 27 pack $(date)" >> run27.log
	if ./pack16.sh 27 obj-23u initramfs-tiny.cpio >> run27.log 2>&1; then
		echo "=== 27 check $(date)" >> run27.log
		bash ./check23x.sh 27 > check27.log 2>&1 && ok=1
		cat check27.log >> run27.log
	fi
fi
if [ $ok = 1 ]; then echo "27 OK" | tee -a run27.log; else echo "27 FAILED" | tee -a run27.log; tail -8 run27.log; fi
echo "=== done $(date)" | tee -a run27.log
