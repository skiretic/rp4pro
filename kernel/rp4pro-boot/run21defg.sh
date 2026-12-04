#!/bin/bash
# sequential: 21f first, then 21d, 21e, 21g (snapshot of build21x.sh, so edits cannot hit a running build)
cd /Volumes/rp4build/out-rp4pro
for v in "$@"; do
  echo "=== $v"
  if bash ./run-build21x.snapshot.sh $v > run$v.log 2>&1 && ./pack16.sh $v obj-$v initramfs-$v.cpio >> run$v.log 2>&1; then echo "$v OK"; else echo "$v FAILED"; tail -5 run$v.log; fi
done
