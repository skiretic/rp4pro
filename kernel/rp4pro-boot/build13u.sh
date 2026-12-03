#!/bin/bash
# Image 13u = image 13 (incl. touch 0007) + rp4pro-ufs (write guard 6f304db82, DT read-only 30f88ea35) with UFS as MODULES,
# not loaded at boot (rp4pro_ufs_mod.config: =m, marker firstboot13u, modprobe.blacklist for udev).
# Tree: worktree /Volumes/rp4build/wt-boot13u, branch rp4pro-boot13u.  Tree drm-gpu-audio as 12/13.
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build13u.sh
# Modules: full `make modules` (real modpost), installed to a temp tree; the
# initramfs gets only the closure of panfrost, hynitron_cstxxx and the sound
# card modules.  Firmware aw87390_acf.bin is generated from the vendor ACF
# (vendor blob, never in git) into /lib/firmware of the initramfs.
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot13u
P=/Volumes/external2/rp4pro
O=$R/obj-13u
CPIO=$R/initramfs-13u.cpio
L=$R/initramfs-src/list-13u.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
./gen_init_cpio initramfs-src/list.txt > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_ufs_mod.config > $R/cfg13u.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg13u.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|SCSI_UFSHCD|SCSI_UFSHCD_PLATFORM|SCSI_UFS_MEDIATEK|PHY_MTK_UFS|SCSI_UFS_BSG|SCSI_UFS_CRYPTO|CMDLINE)=" $O/.config
grep -q 'rp4pro=firstboot13u modprobe.blacklist=ufs_mediatek,phy_mtk_ufs ' $O/.config || { echo "cmdline lacks 13u marker/blacklist"; exit 1; }
grep -q '^CONFIG_SCSI_UFS_MEDIATEK=m' $O/.config && grep -q '^CONFIG_PHY_MTK_UFS=m' $O/.config || { echo "UFS not =m"; exit 1; }
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build13u.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-13u
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst13u.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro ufs-mediatek phy-mtk-ufs"
S=$R/modstage-13u
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod13u.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-13u/lib/firmware
mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw13u.log
sha256sum $FW/aw87390_acf.bin
cp $R/initramfs-src/list.txt $L
{
echo "dir /lib 0755 0 0"
echo "dir /lib/firmware 0755 0 0"
echo "file /lib/firmware/aw87390_acf.bin $FW/aw87390_acf.bin 0644 0 0"
echo "file /bin/ufs-ro.sh $P/kernel/ufs/ufs-ro.sh 0755 0 0"
echo "dir /lib/modules 0755 0 0"
cd $S
find lib/modules -mindepth 1 -type d | sort | while read d; do echo "dir /$d 0755 0 0"; done
find lib/modules -type f | sort | while read f; do echo "file /$f $S/$f 0644 0 0"; done
} >> $L
cd $R
./gen_init_cpio $L > $CPIO
ls -l $CPIO
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build13up2.log 2>&1
echo "13u Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-13u.cpio"
