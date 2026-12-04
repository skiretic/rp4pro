#!/bin/bash
# check22s.sh: checks for image 22s (run in the VM after build22s.sh + pack16.sh 22s obj-22s initramfs-tiny.cpio)
#   header vs stock, tiny ramdisk, kernel_size + ramdisk_size <= 25 MiB, packed kernel = obj Image,
#   embedded cpio = initramfs-22s.cpio (minimal, scripts byte-identical to the repo, rp4-sdmap static aarch64
#   built from the repo source), Image cmdline marker firstboot22s, release = image 22's, 22's tarball sha256.
set -e
V=22s; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro; I=$P/kernel/rp4pro-boot/initramfs
cd $R
O=$R/obj-$V
REL=$(cat rel-$V.txt)
test "$REL" = "$(cat $O/include/config/kernel.release)" && test "$REL" = "$(cat rel-22.txt)" || { echo "FAIL: release"; exit 1; }
echo "== $V rel $REL (= image 22)"
python3 -I $P/kernel/rp4pro-boot/compare_hdr.py $P/dumps/fw167/boot_a.bin boot-rp4pro-$V.img $P/kernel/rp4pro-boot | grep -v ' same '
python3 -I - "$R/boot-rp4pro-$V.img" "$R/initramfs-tiny.cpio" "$P/kernel/rp4pro-boot" <<'PY'
import sys, gzip
sys.path.insert(0, sys.argv[3])
from bootimg_v2 import parse
h, d = parse(sys.argv[1]); o, n = h['_sections']['ramdisk']
rd = gzip.decompress(d[o:o+n]); c = open(sys.argv[2], 'rb').read()
print('packed ramdisk', 'MATCHES' if rd == c else 'DIFFERS FROM', 'initramfs-tiny.cpio')
ko, kn = h['_sections']['kernel']
s = kn + n
print('kernel gz FLG 0x%02x; kernel_size 0x%x + ramdisk_size 0x%x = %d B = %.3f MiB; rule 25 MiB margin %d B'
      % (d[ko + 3], kn, n, s, s / 1048576.0, 0x1900000 - s))
if rd != c or d[ko + 3] != 0 or s > 0x1900000:
    sys.exit('FAIL: ramdisk/FLG/size')
PY
gzip -dc Image-$V.gz | cmp - $O/arch/arm64/boot/Image && echo "packed kernel = obj-$V Image"
gzip -dc $O/usr/initramfs_inc_data | cmp - initramfs-$V.cpio && echo "embedded cpio = initramfs-$V.cpio"
X=$(mktemp -d); trap 'rm -rf $X' EXIT
(cd $X && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-$V.cpio)
find $X -name '*.ko' | grep . && { echo "FAIL: .ko in the cpio"; exit 1; }
test -e $X/lib/modules -o -e $X/lib/firmware && { echo "FAIL: modules/firmware in the cpio"; exit 1; }
test "$(diff $I/init.v7 $X/init | grep -c '^>')" = 2 || { echo "FAIL: /init != init.v7 + VARIANT"; exit 1; }
for p in "bin/usbnet $I/usbnet.v17" "bin/netroot $I/netroot.v6" "bin/netroot-switch $I/netroot-switch" "bin/rp4-fetch-mods $I/rp4-fetch-mods" \
	"bin/rp4-ufs-ro $I/rp4-ufs-ro.v6" "bin/rp4-pstore-check $I/rp4-pstore-check" "bin/ufs-ro.sh $P/kernel/ufs/ufs-ro.sh" "bin/rp4-sdboot $I/rp4-sdboot"; do
	set -- $p; cmp $X/$1 $2 || { echo "FAIL: /$1 differs from $2"; exit 1; }
done
cmp $X/bin/rp4-sdmap initramfs-src/rp4-sdmap.$V && test "$(od -An -tx1 -j18 -N2 $X/bin/rp4-sdmap | tr -d ' ')" = b700 \
	&& ! readelf -l $X/bin/rp4-sdmap | grep -q INTERP && echo "rp4-sdmap: aarch64, static, = initramfs-src/rp4-sdmap.$V ($(stat -c %s $X/bin/rp4-sdmap) B)" \
	|| { echo "FAIL: rp4-sdmap"; exit 1; }
echo "/init = init.v7 + VARIANT; netroot/usbnet/switch/fetch-mods/ufs-ro/pstore-check/rp4-sdboot byte-identical to the repo"
strings $O/arch/arm64/boot/Image | grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=0 modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core rp4pro.netroot=0" \
	&& echo "Image cmdline: rp4pro=firstboot$V mode=0 + UFS blacklist" || { echo "FAIL: Image cmdline"; exit 1; }
(cd $R/mods && sha256sum -c rp4pro-mods-$REL.tar.gz.sha256)
for o in EXFAT_FS BLK_DEV_LOOP SQUASHFS SQUASHFS_XZ OVERLAY_FS EXT4_FS JBD2 MMC_MTK MMC_BLOCK KEYBOARD_MTK_KPD BLK_DEV_WRITE_MOUNTED; do
	grep -q "^CONFIG_$o=y" $O/.config || { echo "FAIL: CONFIG_$o not =y"; exit 1; }
done
echo "SD boot path built in: EXFAT_FS BLK_DEV_LOOP SQUASHFS(+XZ) OVERLAY_FS EXT4_FS JBD2 MMC_MTK MMC_BLOCK KEYBOARD_MTK_KPD BLK_DEV_WRITE_MOUNTED"
echo "boot-rp4pro-$V.img sha256 $(sha256sum boot-rp4pro-$V.img | cut -d' ' -f1) ($(stat -c %s boot-rp4pro-$V.img) B)"
echo "CHECK $V PASS"
