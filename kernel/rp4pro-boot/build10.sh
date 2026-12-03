#!/bin/bash
# Image 10 = image 9 + display stage B (mediatek_v2 DRM, rp4pro_drm_gpu.config, tree drm-gpu).
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/mt6891-linux
O=$R/obj-drm-gpu
cd $R
./gen_init_cpio initramfs-src/list.txt > initramfs-gpu.cpio
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu.config > $R/cfg10.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|DRM_SIMPLEDRM|INITRAMFS_SOURCE|PWM_MEDIATEK|SENSORS_PWM_FAN|ARM_MEDIATEK_CPUFREQ|ARM_MEDIATEK_CPUFREQ_MCUPM|TOUCHSCREEN_HYNITRON_CSTXXX|CMDLINE)=" $O/.config
M="drivers/gpu/drm/scheduler/gpu-sched.ko drivers/gpu/drm/panfrost/panfrost.ko drivers/input/touchscreen/hynitron_cstxxx.ko"
make O=$O ARCH=arm64 -j11 Image mediatek/mt6893-retroid-rp4pro-drm-gpu.dtb $M KBUILD_MODPOST_WARN=1 > $R/build10.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
S=$R/modstage-10
rm -rf $S
for m in $M; do
	mkdir -p $S/lib/modules/$REL/kernel/$(dirname $m)
	cp $O/$m $S/lib/modules/$REL/kernel/$m
	strip --strip-debug $S/lib/modules/$REL/kernel/$m
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $S/lib/modules/$REL/kernel/$m) vermagic=$(/sbin/modinfo -F vermagic $S/lib/modules/$REL/kernel/$m)"
done
/sbin/depmod -b $S -F $O/System.map $REL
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
ls -l initramfs-gpu.cpio
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build10b.log 2>&1
echo "10 Image pass 2 built rel $(cat $O/include/config/kernel.release)"
