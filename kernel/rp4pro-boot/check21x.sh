#!/bin/bash
# check21x.sh <V>: header vs stock, dtb section, ramdisk = cpio (as the 21/21n checks)
set -e
V=$1; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro
cd $R
python3 -I $P/kernel/rp4pro-boot/compare_hdr.py $P/dumps/fw167/boot_a.bin boot-rp4pro-$V.img $P/kernel/rp4pro-boot | grep -v ' same '
python3 -I - "$R/boot-rp4pro-$V.img" "$R/initramfs-$V.cpio" "$P/kernel/rp4pro-boot" <<'PY'
import sys, gzip, hashlib
sys.path.insert(0, sys.argv[3])
from bootimg_v2 import parse
h, d = parse(sys.argv[1]); o, n = h['_sections']['ramdisk']
rd = gzip.decompress(d[o:o+n]); c = open(sys.argv[2], 'rb').read()
print('packed ramdisk', 'MATCHES' if rd == c else 'DIFFERS FROM', 'the cpio')
ko, kn = h['_sections']['kernel']
print('kernel gz sha256', hashlib.sha256(d[ko:ko+kn]).hexdigest()[:16])
PY
gzip -dc Image-$V.gz | cmp - obj-$V/arch/arm64/boot/Image && echo "packed kernel = obj-$V Image"
sha256sum boot-rp4pro-$V.img
