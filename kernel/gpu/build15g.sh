#!/bin/bash
# Image 15g (GPU diag/fix) = image 14 (rp4pro-boot14 8fcddddac) + rp4pro-gpu15 panfrost 0008-0011. Marker stays firstboot14.
# dtsi mbox0/mbox1 IRQ/cooling maps; mode=0 = read-only, NOT 0007/mode=1) + rp4pro-wdt (mtk_wdt boot-enabled
# mode, toprgu without bark irq, lockup/hung-task panic, panic=10, ramoops.ecc=16) + marker firstboot14.
# Tree: worktree /Volumes/rp4build/wt-gpu15, branch rp4pro-gpu15.
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build15g.sh ; then ./pack14.sh 15g obj-15g initramfs-15g.cpio
# Modules: full `make modules` (real modpost), installed to a temp tree; the
# initramfs gets only the closure of panfrost, hynitron_cstxxx and the sound
# card modules.  Firmware aw87390_acf.bin is generated from the vendor ACF
# (vendor blob, never in git) into /lib/firmware of the initramfs.
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-gpu15
P=/Volumes/external2/rp4pro
O=$R/obj-15g
CPIO=$R/initramfs-15g.cpio
L=$R/initramfs-src/list-15g.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
./gen_init_cpio initramfs-src/list.txt > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config > $R/cfg15g.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg15g.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|CMDLINE)=" $O/.config
grep -q 'rp4pro=firstboot14' $O/.config || { echo "marker not firstboot14"; exit 1; }
grep -q 'panic=10 ' $O/.config || { echo "cmdline lacks panic=10"; exit 1; }
grep -q 'ramoops.ecc=16 ' $O/.config || { echo "cmdline lacks ramoops.ecc=16"; exit 1; }
grep -q 'mediatek_cpufreq_mcupm.mode' $O/.config && { echo "cmdline sets a cpufreq mode"; exit 1; }
grep -E "^CONFIG_(ARM_MEDIATEK_CPUFREQ_MCUPM|MEDIATEK_WATCHDOG|WATCHDOG_SYSFS|WATCHDOG_HANDLE_BOOT_ENABLED|PANIC_ON_OOPS|PANIC_TIMEOUT|SOFTLOCKUP_DETECTOR|BOOTPARAM_SOFTLOCKUP_PANIC|HARDLOCKUP_DETECTOR|BOOTPARAM_HARDLOCKUP_PANIC|DETECT_HUNG_TASK|DEFAULT_HUNG_TASK_TIMEOUT|BOOTPARAM_HUNG_TASK_PANIC)=" $O/.config
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build15g.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-15g
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst15g.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro"
S=$R/modstage-15g
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod15g.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-15g/lib/firmware
mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw15g.log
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
make O=$O ARCH=arm64 -j11 Image > $R/build15gp2.log 2>&1
echo "15g Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-15g.cpio"
