#!/bin/bash
# run23z2.sh (in the VM): image 23z2 = 23z + s2idle trace + SYST wake alarm (research/suspend.md s9).  Same flow as
# run23u2.sh: build23z2.sh 23z2 (branch rp4pro-boot23z2 in wt-boot23z, obj-23z rebuilt in place), pack16.sh with the
# tiny ramdisk, check23z2.sh 23z2.  Logs run23z2.log, check23z2.log in out-rp4pro.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23z2.sh'
cd /Volumes/rp4build/out-rp4pro
# keep 23z's .config for the comparison in check23z2.sh (only once: obj-23z is rebuilt in place)
if [ ! -s config-23z.txt ]; then
	grep -q 'rp4pro=firstboot23z ' obj-23z/.config || { echo "obj-23z/.config is not 23z's and config-23z.txt is missing"; exit 1; }
	cp obj-23z/.config config-23z.txt
fi
echo "=== 23z2 $(date)"
if bash ./build23z2.sh 23z2 > run23z2.log 2>&1 && ./pack16.sh 23z2 obj-23z initramfs-tiny.cpio >> run23z2.log 2>&1 && bash ./check23z2.sh 23z2 > check23z2.log 2>&1; then echo "23z2 OK"; else echo "23z2 FAILED"; tail -8 run23z2.log; tail -8 check23z2.log 2>/dev/null; fi
echo "=== done $(date)"
