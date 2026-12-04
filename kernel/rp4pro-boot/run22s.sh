#!/bin/bash
# run22s.sh (on the Mac): clone obj-22 -> obj-22s (APFS clone, keeps mtimes), then in the VM: build22s.sh,
# pack16.sh 22s obj-22s initramfs-tiny.cpio, check22s.sh.  Logs run22s.log, check22s.log in out-rp4pro.
set -e
R=/Volumes/rp4build/out-rp4pro
cd $R
test -e obj-22s || cp -cpR obj-22 obj-22s
orb -m debian bash -c "cd $R && bash ./build22s.sh > run22s.log 2>&1 && ./pack16.sh 22s obj-22s initramfs-tiny.cpio >> run22s.log 2>&1 && bash ./check22s.sh > check22s.log 2>&1" \
	&& echo "22s OK" || { echo "22s FAILED"; tail -8 run22s.log; tail -8 check22s.log 2>/dev/null; exit 1; }
tail -3 check22s.log
