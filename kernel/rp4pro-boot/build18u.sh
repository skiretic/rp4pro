#!/bin/bash
# Image 18u = image 18 (rp4pro-boot18) + UFS read-only, LOCKED, as modules that nothing autoloads.
# Branch rp4pro-ufs20 (worktree /Volumes/rp4build/wt-ufs20) = rp4pro-boot18 + 13u UFS commits + ro lock + 18u fragment.
# Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_ufs_mod.config (ufs LAST).
# initramfs = image 18's file list (same init.v4, usbnet.v17, rp4-pstore-check.18, firmware, module set rebuilt for
# this release) + /bin/ufs-ro.sh + /bin/rp4-ufs-ro + /lib/ufs-ro/{order,*.ko} (OUTSIDE /lib/modules: no modalias).
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build18u.sh ; then ./pack16.sh 18u obj-ufs20 initramfs-18u.cpio
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-ufs20
P=/Volumes/external2/rp4pro
O=$R/obj-ufs20
CPIO=$R/initramfs-18u.cpio
L=$R/initramfs-src/list-18u.txt
B=$R/initramfs-src/list-18u-base.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
# image 18's sources, unchanged and identical to the repo
cmp $P/kernel/rp4pro-boot/initramfs/init.v4 initramfs-src/init.v4 || { echo "init.v4 differs from the repo"; exit 1; }
cmp $P/kernel/rp4pro-boot/initramfs/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
cmp $P/kernel/rp4pro-boot/initramfs/rp4-pstore-check initramfs-src/rp4-pstore-check.18 || echo "NOTE: repo rp4-pstore-check changed since image 18; 18u keeps image 18's copy"
cp $P/kernel/ufs/ufs-ro.sh initramfs-src/ufs-ro.sh.18u
cp $P/kernel/ufs/rp4-ufs-ro initramfs-src/rp4-ufs-ro.18u
$R/initramfs-src/busybox sh -n initramfs-src/ufs-ro.sh.18u && $R/initramfs-src/busybox sh -n initramfs-src/rp4-ufs-ro.18u && echo "ufs scripts syntax ok"
sed -e 's#^file /init .*#file /init /Volumes/rp4build/out-rp4pro/initramfs-src/init.v4 0755 0 0#' \
    -e 's#^file /bin/usbnet .*#file /bin/usbnet /Volumes/rp4build/out-rp4pro/initramfs-src/usbnet.v17 0755 0 0#' \
    initramfs-src/list.txt > $B
echo "file /bin/rp4-pstore-check /Volumes/rp4build/out-rp4pro/initramfs-src/rp4-pstore-check.18 0755 0 0" >> $B
cmp $B initramfs-src/list-18-base.txt && echo "base list = image 18's"
./gen_init_cpio $B > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_ufs_mod.config > $R/cfg18u.log 2>&1
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg18u.log 2>&1
grep -E "^CONFIG_(SCSI_UFS[A-Z_0-9]*|PHY_MTK_UFS|RPMB|CHR_DEV_SG|BLK_DEV_SD|INITRAMFS_SOURCE|CMDLINE)=" $O/.config
grep -q 'rp4pro=firstboot18u modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core ' $O/.config || { echo "cmdline lacks 18u marker/blacklist"; exit 1; }
for o in pstore.compress=none ramoops.record_size=0x10000 panic=10 ramoops.ecc=16 ramoops.mem_address=0x200000000 mem_sleep_default=s2idle; do
	grep -q "$o " $O/.config || { echo "cmdline lacks $o"; exit 1; }
done
for o in SCSI_UFSHCD SCSI_UFSHCD_PLATFORM SCSI_UFS_MEDIATEK PHY_MTK_UFS MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF; do
	grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }
done
grep -q '^CONFIG_SCSI_UFS_RP4PRO_RO_LOCK=y' $O/.config || { echo "ro lock not set"; exit 1; }
for o in SCSI_UFS_BSG SCSI_UFS_CRYPTO SCSI_UFS_HWMON SCSI_UFS_FAULT_INJECTION RPMB CHR_DEV_SG; do
	grep -q "^CONFIG_$o=y" $O/.config && { echo "CONFIG_$o is on"; exit 1; }
done
# image 18 vs 18u config: only the UFS lines and the cmdline may differ
diff <(grep -v -E 'UFS|CMDLINE=|INITRAMFS_SOURCE' $R/obj-18/.config) <(grep -v -E 'UFS|CMDLINE=|INITRAMFS_SOURCE' $O/.config) > $R/cfgdiff18u.txt || true
echo "config diff vs 18 (non-UFS lines): $(grep -c '^[<>]' $R/cfgdiff18u.txt)"; cat $R/cfgdiff18u.txt
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build18u.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-18u
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst18u.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro wlan_drv_gen4m_6893 bt_drv_6893"
S=$R/modstage-18u
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
find $S -name '*ufs*' | grep . && { echo "UFS module in the /lib/modules closure"; exit 1; }
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod18u.log
test ! -s $R/depmod18u.log || { echo "depmod -e not clean"; exit 1; }
# UFS stack: closure of ufs-mediatek + phy-mtk-ufs, load order from modprobe, kept OUTSIDE /lib/modules
U=$R/ufsstage-18u
rm -rf $U; mkdir -p $U
for w in phy-mtk-ufs ufs-mediatek; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | awk '!seen[$0]++' > $U/paths
cat $U/paths
: > $U/order
while read f; do b=$(basename $f .ko); cp $f $U/$b.ko; echo $b >> $U/order; done < $U/paths
rm $U/paths
# ufshcd-core first, ufs-mediatek last, nothing else than the four
LC_ALL=C sort $U/order | tr '\n' ' ' | grep -qx 'phy-mtk-ufs ufs-mediatek ufshcd-core ufshcd-pltfrm ' || { echo "unexpected UFS closure: $(cat $U/order)"; exit 1; }
if [ "$(head -n 1 $U/order)" != ufshcd-core ] || [ "$(tail -n 1 $U/order)" != ufs-mediatek ]; then
	# phy first is fine too; force core first, host last
	printf 'ufshcd-core\nufshcd-pltfrm\nphy-mtk-ufs\nufs-mediatek\n' > $U/order
fi
echo "ufs order: $(cat $U/order | tr '\n' ' ')"
# symbols: the four UFS modules on top of the stage resolve completely
X=$R/ufscheck-18u; rm -rf $X; cp -a $S $X; mkdir -p $X/lib/modules/$REL/extra; cp $U/*.ko $X/lib/modules/$REL/extra/
/sbin/depmod -e -b $X -F $O/System.map $REL 2>&1 | tee $R/depmod18u-ufs.log
test ! -s $R/depmod18u-ufs.log || { echo "UFS modules: depmod -e not clean"; exit 1; }
rm -rf $X
for m in $U/*.ko $(find $S -name '*.ko' | sort); do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
/sbin/modinfo -F parm $U/ufshcd-core.ko | grep -E 'wp_|conservative'
FW=$R/fw-18u/lib/firmware
rm -rf $R/fw-18u; mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw18u.log
WFW=/Volumes/rp4build/wifi-fw/lib/firmware
test -s $WFW/mediatek/mt6893/WIFI || { echo "no wifi firmware tree at $WFW"; exit 1; }
cp -a $WFW/. $FW/
(cd /Volumes/rp4build/wifi-fw && sha256sum -c --quiet SHA256SUMS) && echo "wifi-fw SHA256SUMS ok"
diff -r $R/fw-18/lib/firmware $FW && echo "firmware tree = image 18's"
cp $B $L
{
echo "dir /lib 0755 0 0"
echo "dir /lib/firmware 0755 0 0"
cd $FW
find . -mindepth 1 -type d | sort | while read d; do echo "dir /lib/firmware/${d#./} 0755 0 0"; done
find . -type f | sort | while read f; do echo "file /lib/firmware/${f#./} $FW/${f#./} 0644 0 0"; done
echo "dir /lib/modules 0755 0 0"
cd $S
find lib/modules -mindepth 1 -type d | sort | while read d; do echo "dir /$d 0755 0 0"; done
find lib/modules -type f | sort | while read f; do echo "file /$f $S/$f 0644 0 0"; done
echo "dir /lib/ufs-ro 0755 0 0"
echo "file /lib/ufs-ro/order $U/order 0644 0 0"
for f in $(ls $U/*.ko | sort); do echo "file /lib/ufs-ro/$(basename $f) $f 0644 0 0"; done
echo "file /bin/ufs-ro.sh $R/initramfs-src/ufs-ro.sh.18u 0755 0 0"
echo "file /bin/rp4-ufs-ro $R/initramfs-src/rp4-ufs-ro.18u 0755 0 0"
} >> $L
cd $R
./gen_init_cpio $L > $CPIO
ls -l $CPIO
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build18up2.log 2>&1
echo "18u Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-18u.cpio"
