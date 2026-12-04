#!/bin/bash
# run23s.sh (on the Mac): clone obj-23 -> obj-23s (APFS clone, keeps mtimes), then in the VM: build23s.sh,
# pack16.sh 23s obj-23s initramfs-tiny.cpio, check23x.sh 23s.  Logs run23s.log, check23s.log in out-rp4pro.
set -e
R=/Volumes/rp4build/out-rp4pro
cd $R
test -e obj-23s || cp -cpR obj-23 obj-23s
orb -m debian bash -c "cd $R && bash ./build23s.sh > run23s.log 2>&1 && ./pack16.sh 23s obj-23s initramfs-tiny.cpio >> run23s.log 2>&1 && bash ./check23x.sh 23s > check23s.log 2>&1" \
	&& echo "23s OK" || { echo "23s FAILED"; tail -8 run23s.log; tail -8 check23s.log 2>/dev/null; exit 1; }
tail -3 check23s.log
