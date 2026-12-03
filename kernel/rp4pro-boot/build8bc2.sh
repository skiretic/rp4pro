#!/bin/bash
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/mt6891-linux
cd $K
true
echo "8b rebuilt"
make O=$R/obj-gpu ARCH=arm64 -j11 Image mediatek/mt6893-retroid-rp4pro-gpu.dtb drivers/gpu/drm/scheduler/gpu-sched.ko drivers/gpu/drm/panfrost/panfrost.ko KBUILD_MODPOST_WARN=1 > $R/build13c.log 2>&1
REL=$(cat $R/obj-gpu/include/config/kernel.release)
echo "rel $REL"
S=$R/modstage-8c
rm -rf $S; mkdir -p $S/lib/modules/$REL/kernel/drivers/gpu/drm/scheduler $S/lib/modules/$REL/kernel/drivers/gpu/drm/panfrost
cp $R/obj-gpu/drivers/gpu/drm/scheduler/gpu-sched.ko $S/lib/modules/$REL/kernel/drivers/gpu/drm/scheduler/
cp $R/obj-gpu/drivers/gpu/drm/panfrost/panfrost.ko $S/lib/modules/$REL/kernel/drivers/gpu/drm/panfrost/
strip --strip-debug $S/lib/modules/$REL/kernel/drivers/gpu/drm/*/*.ko
for m in $S/lib/modules/$REL/kernel/drivers/gpu/drm/*/*.ko; do echo "$(basename $m): depends=$(modinfo -F depends $m) vermagic=$(modinfo -F vermagic $m)"; done
/sbin/depmod -b $S -F $R/obj-gpu/System.map $REL
cat $S/lib/modules/$REL/modules.dep
cp $R/initramfs-src/list.txt $R/initramfs-src/list-gpu.txt
{
echo "dir /lib 0755 0 0"
echo "dir /lib/modules 0755 0 0"
cd $S
find lib/modules -mindepth 1 -type d | sort | while read d; do echo "dir /$d 0755 0 0"; done
find lib/modules -type f | sort | while read f; do echo "file /$f $S/$f 0644 0 0"; done
} >> $R/initramfs-src/list-gpu.txt
cd $R
./gen_init_cpio initramfs-src/list-gpu.txt > initramfs-gpu.cpio
ls -l initramfs.cpio initramfs-gpu.cpio
cd $K
make O=$R/obj-gpu ARCH=arm64 -j11 Image > $R/build13c2.log 2>&1
echo "8c Image pass 2 built rel $(cat $R/obj-gpu/include/config/kernel.release)"
