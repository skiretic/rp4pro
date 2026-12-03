#!/bin/bash
# Image 13 = image 12 (67ebb1be5) + rp4pro-fix13 (touch 0006 split read, audio 0005/0006 ADDA_DL_GAIN hold,
# DT default 8000) + rp4pro-dma (display 0008 PRIME import 1:1, gpu 0007 timeout state) + marker firstboot13
# + rp4pro-touch14 1fa807463 (touch 0007: i2c0 pads RSEL 011 + 1000 uA).
# Tree: worktree /Volumes/rp4build/wt-boot13, branch rp4pro-boot13.  Same config and tree as 12.
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build13.sh
# Modules: full `make modules` (real modpost), installed to a temp tree; the
# initramfs gets only the closure of panfrost, hynitron_cstxxx and the sound
# card modules.  Firmware aw87390_acf.bin is generated from the vendor ACF
# (vendor blob, never in git) into /lib/firmware of the initramfs.
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot13
P=/Volumes/external2/rp4pro
O=$R/obj-13
CPIO=$R/initramfs-13.cpio
L=$R/initramfs-src/list-13.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
./gen_init_cpio initramfs-src/list.txt > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config > $R/cfg13.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg13.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|CMDLINE)=" $O/.config
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build13.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-13
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst13.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro"
S=$R/modstage-13
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod13.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-13/lib/firmware
mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw13.log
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
make O=$O ARCH=arm64 -j11 Image > $R/build13p2.log 2>&1
echo "13 Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-13.cpio"
