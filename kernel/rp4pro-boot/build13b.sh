#!/bin/bash
# Image 13b = image 12 + CPU DVFS through MCUPM at boot (stage C).
# Tree: worktree /Volumes/rp4build/wt-cpufreqc, branch rp4pro-cpufreq-c
# (image 12 HEAD 67ebb1be5 + driver rework + cpufreq dtsi + rp4pro_mcupm_dvfs.config).
# Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_mcupm_dvfs.config
# (cmdline marker firstboot13b + mediatek_cpufreq_mcupm.mode=1).
# Same initramfs content as 12 (list.txt + firmware + module closure), own files.
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build13b.sh
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-cpufreqc
P=/Volumes/external2/rp4pro
O=$R/obj-13b
CPIO=$R/initramfs-13b.cpio
L=$R/initramfs-src/list-13b.txt
N=13b
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
./gen_init_cpio initramfs-src/list.txt > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_mcupm_dvfs.config > $R/cfg$N.log 2>&1
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg$N.log 2>&1
grep -E "^CONFIG_(MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|ARM_MEDIATEK_CPUFREQ_MCUPM|ARM_MEDIATEK_CPUFREQ|CPU_FREQ_DEFAULT_GOV_[A-Z]*|INITRAMFS_SOURCE|INPUT_UINPUT|CMDLINE)=" $O/.config
grep -q 'mediatek_cpufreq_mcupm.mode=1' $O/.config || { echo "cmdline lacks mode=1"; exit 1; }
grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ=y' $O/.config && { echo "direct mediatek-cpufreq is on"; exit 1; }
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build$N.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-$N
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst$N.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro"
S=$R/modstage-$N
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod$N.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-$N/lib/firmware
mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw$N.log
sha256sum $FW/aw87390_acf.bin
cp $R/initramfs-src/list.txt $L
{
echo "dir /lib 0755 0 0"
echo "dir /lib/firmware 0755 0 0"
echo "file /lib/firmware/aw87390_acf.bin $FW/aw87390_acf.bin 0644 0 0"
echo "dir /lib/modules 0755 0 0"
cd $S
find lib/modules -mindepth 1 -type d | sort | while read d; do echo "dir /$d 0755 0 0"; done
find lib/modules -type f | sort | while read f; do echo "file /$f $S/$f 0644 0 0"; done
} >> $L
cd $R
./gen_init_cpio $L > $CPIO
ls -l $CPIO
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build${N}b.log 2>&1
echo "$N Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-$N.cpio"
# pack (handoff-integrator.md section 3)
cd $R
gzip -9 -n -c $O/arch/arm64/boot/Image > Image-$N.gz
gzip -9 -n -c $CPIO > initramfs-$N.cpio.gz
mkbootimg --header_version 2 \
  --kernel Image-$N.gz --ramdisk initramfs-$N.cpio.gz --dtb stock-boot/dtb --base 0 \
  --kernel_offset 0x40080000 --ramdisk_offset 0x51100000 --second_offset 0 \
  --tags_offset 0x47c80000 --dtb_offset 0x47c80000 --pagesize 2048 --os_version 12.0.0 \
  --os_patch_level 2023-08 --cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug" \
  -o boot-rp4pro-$N.img
sha256sum boot-rp4pro-$N.img
