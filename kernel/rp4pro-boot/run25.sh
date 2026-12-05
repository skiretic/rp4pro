#!/bin/bash
# run25.sh (in the VM): image 25 = 24 + mtu3: the xHCI host is unregistered before port0 leaves the host role and
# registered again per host session (FINDINGS U17, the dead host controller after the first USB-C detach;
# research/usb-host-dp.md s9).  Same flow as run24.sh: build23.sh 25
# via snapshot (branch rp4pro-boot25 in wt-boot23u, obj-23u rebuilt in place), pack16.sh with the tiny ramdisk,
# check23x.sh 25.  The check needs the 24 control files saved before the rebuild (ctl-24-mtu3_dr.o, ctl-24-mtu3_host.o,
# ctl-24.config, ctl-24-board.dtb, ctl-24-modules.builtin.modinfo).
# run25.log gets everything from the first second (LIVELOG=1: the compiler output too, then pack and the check), so
# `tail -f /Volumes/rp4build/out-rp4pro/run25.log` follows the whole run; check25.log holds the check alone.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run25.sh'
cd /Volumes/rp4build/out-rp4pro
cp build23.sh run-build25.snapshot.sh
echo "=== 25 build start $(date)" | tee run25.log
ok=0
if LIVELOG=1 bash ./run-build25.snapshot.sh 25 >> run25.log 2>&1; then
	echo "=== 25 pack $(date)" >> run25.log
	if ./pack16.sh 25 obj-23u initramfs-tiny.cpio >> run25.log 2>&1; then
		echo "=== 25 check $(date)" >> run25.log
		bash ./check23x.sh 25 > check25.log 2>&1 && ok=1
		cat check25.log >> run25.log
	fi
fi
if [ $ok = 1 ]; then echo "25 OK" | tee -a run25.log; else echo "25 FAILED" | tee -a run25.log; tail -8 run25.log; fi
echo "=== done $(date)" | tee -a run25.log
