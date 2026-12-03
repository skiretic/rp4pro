#!/bin/bash
# pack14.sh [tag] [objdir] [cpio] (defaults: 14 obj-14 initramfs-14.cpio)  -> boot-rp4pro-<tag>.img (header v2, same layout as 12/13)
set -e
cd /Volumes/rp4build/out-rp4pro
N=${1:-14}; O=${2:-obj-14}; C=${3:-initramfs-14.cpio}
gzip -9 -n -c $O/arch/arm64/boot/Image > Image-$N.gz
gzip -9 -n -c $C > initramfs-$N.cpio.gz
mkbootimg --header_version 2 \
  --kernel Image-$N.gz --ramdisk initramfs-$N.cpio.gz --dtb stock-boot/dtb --base 0 \
  --kernel_offset 0x40080000 --ramdisk_offset 0x51100000 --second_offset 0 \
  --tags_offset 0x47c80000 --dtb_offset 0x47c80000 --pagesize 2048 --os_version 12.0.0 \
  --os_patch_level 2023-08 --cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug" \
  -o boot-rp4pro-$N.img
ls -l boot-rp4pro-$N.img
sha256sum boot-rp4pro-$N.img
