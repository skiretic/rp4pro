#!/bin/bash
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/mt6891-linux
cd $R
./gen_init_cpio initramfs-src/list.txt > initramfs.cpio
cp initramfs.cpio initramfs-gpu.cpio
cd $K
make O=$R/obj ARCH=arm64 rp4pro_defconfig >/dev/null 2>&1
make O=$R/obj ARCH=arm64 -j11 Image mediatek/mt6893-retroid-rp4pro.dtb > $R/build12b.log 2>&1
echo "8b built"
rm -rf $R/obj-gpu
cp -a $R/obj $R/obj-gpu
make O=$R/obj-gpu ARCH=arm64 rp4pro_defconfig rp4pro_gpu.config > $R/cfg12c.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|DRM_SCHED|DRM_GEM_SHMEM_HELPER|IOMMU_IO_PGTABLE_LPAE|MT6893_EMBEDDED_DTB_RP4PRO_GPU|INITRAMFS_SOURCE|PM_DEVFREQ)=" $R/obj-gpu/.config
make O=$R/obj-gpu ARCH=arm64 -j11 Image mediatek/mt6893-retroid-rp4pro-gpu.dtb > $R/build12c.log 2>&1
echo "8c Image pass 1 built"
