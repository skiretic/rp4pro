#!/bin/bash
# sequential build + pack (tiny ramdisk) + check for 22 and 22u (snapshot of build22.sh)
cd /Volumes/rp4build/out-rp4pro
for v in "$@"; do
  echo "=== $v $(date)"
  if bash ./run-build22.snapshot.sh $v > run$v.log 2>&1 && ./pack16.sh $v obj-$v initramfs-tiny.cpio >> run$v.log 2>&1 && ./check22.sh $v > check$v.log 2>&1; then echo "$v OK"; else echo "$v FAILED"; tail -8 run$v.log; tail -8 check$v.log 2>/dev/null; fi
done
echo "=== done $(date)"
