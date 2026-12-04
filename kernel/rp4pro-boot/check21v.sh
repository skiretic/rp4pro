#!/bin/bash
# check21v.sh: checks for image 21v (run in the VM after build21v.sh + pack16.sh 21v obj-21v initramfs-tiny.cpio)
#   header vs stock (only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL), kernel gzip FLG 0,
#   packed ramdisk = initramfs-tiny.cpio, packed kernel = obj Image, kernel_size + ramdisk_size <= 25 MiB (M18),
#   embedded cpio = initramfs-21v.cpio with the same file list as image 21's (modulo the kernel release),
#   Image cmdline, config = obj-21's apart from the cmdline and the cpio path, dtb = obj-21's.
set -e
V=21v; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro
cd $R
O=$R/obj-$V
REL=$(cat $O/include/config/kernel.release)
echo "== $V rel $REL"
python3 -I $P/kernel/rp4pro-boot/compare_hdr.py $P/dumps/fw167/boot_a.bin boot-rp4pro-$V.img $P/kernel/rp4pro-boot | grep -v ' same '
python3 -I - "$R/boot-rp4pro-$V.img" "$R/initramfs-tiny.cpio" "$P/kernel/rp4pro-boot" <<'PY'
import sys, gzip, hashlib
sys.path.insert(0, sys.argv[3])
from bootimg_v2 import parse
h, d = parse(sys.argv[1]); o, n = h['_sections']['ramdisk']
rd = gzip.decompress(d[o:o+n]); c = open(sys.argv[2], 'rb').read()
print('packed ramdisk', 'MATCHES' if rd == c else 'DIFFERS FROM', 'initramfs-tiny.cpio (%d B cpio, %d B gz)' % (len(c), n))
ko, kn = h['_sections']['kernel']
print('kernel gz FLG 0x%02x' % d[ko + 3], 'sha256', hashlib.sha256(d[ko:ko+kn]).hexdigest()[:16])
s = kn + n
print('kernel_size 0x%x + ramdisk_size 0x%x = 0x%x = %d B = %.3f MiB; LK limit 26 MiB (0x1a00000) margin %d B; rule 25 MiB (0x1900000) margin %d B'
      % (kn, n, s, s, s / 1048576.0, 0x1a00000 - s, 0x1900000 - s))
if rd != c or d[ko + 3] != 0 or s > 0x1900000:
    sys.exit('FAIL: ramdisk/FLG/size')
PY
gzip -dc Image-$V.gz | cmp - $O/arch/arm64/boot/Image && echo "packed kernel = obj-$V Image"
gzip -dc $O/usr/initramfs_inc_data | cmp - initramfs-$V.cpio && echo "embedded cpio = initramfs-$V.cpio ($(stat -c %s initramfs-$V.cpio) B raw, $(gzip -9 -n -c initramfs-$V.cpio | wc -c) B gz)"
REL21=$(cat $R/obj-21/include/config/kernel.release)
diff <(cpio -t --quiet < initramfs-21.cpio | sed "s/$REL21/REL/" | sort) <(cpio -t --quiet < initramfs-$V.cpio | sed "s/$REL/REL/" | sort) && echo "cpio file list = image 21's (modulo the release dir), $(cpio -t --quiet < initramfs-$V.cpio | wc -l) entries"
strings $O/arch/arm64/boot/Image | grep -o "cpufreq.default_governor=userspace mediatek_cpufreq_mcupm.trace=240 rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=1 modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core rp4pro.netroot=0" | head -1 | grep . || { echo "FAIL: Image cmdline"; exit 1; }
D=$(diff <(grep -v -E '^CONFIG_(CMDLINE|INITRAMFS_SOURCE)=' $R/obj-21/.config) <(grep -v -E '^CONFIG_(CMDLINE|INITRAMFS_SOURCE)=' $O/.config) || true)
test -z "$D" && echo "config = obj-21's apart from CMDLINE and INITRAMFS_SOURCE" || { echo "FAIL: config differs from obj-21:"; echo "$D"; exit 1; }
cmp $R/obj-21/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb && echo "dtb = obj-21's"
NK=$(cpio -t --quiet < initramfs-$V.cpio | grep -c '\.ko$')
echo "$NK modules in the embedded cpio"
sha256sum boot-rp4pro-$V.img
ls -l boot-rp4pro-$V.img
