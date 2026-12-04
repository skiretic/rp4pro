#!/bin/bash
# Image 21v: image 21 + the MCUPM cpufreq fast-switch fix and diagnostics (research/cpufreq-fan.md s7).
# Derived from build21.sh (same checks, same initramfs content, same module set); only the tree, the
# variant and the cmdline fragment differ:
#   21v = rp4pro-boot21v (wt-boot21v, LOCAL ONLY) = rp4pro-boot21 c83f90cee + a20b8aad7 (fast switch
#         table lookup) + e0c242841 (state/fwlog/trace diagnostics) + 7f519649c (rp4pro_21v.config:
#         rp4pro=firstboot21v, mediatek_cpufreq_mcupm.mode=1, cpufreq.default_governor=userspace,
#         mediatek_cpufreq_mcupm.trace=240).
# Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config
#         rp4pro_21v.config rp4pro_ufs_mod.config.  Own obj dir obj-21v.
# The EMBEDDED initramfs is image 21's (modules + firmware, 5.2 MB gz); the boot image must be packed
# with the 512-byte tiny ramdisk (FINDINGS M18: kernel_size + ramdisk_size <= 25 MiB):
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build21v.sh'
#      orb -m debian bash -c 'cd /Volumes/rp4build/out-rp4pro && ./pack16.sh 21v obj-21v initramfs-tiny.cpio'
set -e
V=${1:-21v}
case "$V" in
21v) FRAG=rp4pro_21v.config; MODE=1 ;;
*) echo "variant must be 21v"; exit 1 ;;
esac
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot21v
P=/Volumes/external2/rp4pro
O=$R/obj-$V
CPIO=$R/initramfs-$V.cpio
L=$R/initramfs-src/list-$V.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
# init v5 with VARIANT=$V only (repo init.v5 stays the image-19 file)
sed -e "s/^VARIANT=19\$/VARIANT=$V/" -e "s/^VARIANT=19; /VARIANT=$V; /" $P/kernel/rp4pro-boot/initramfs/init.v5 > initramfs-src/init.v5.$V
chmod 0755 initramfs-src/init.v5.$V
D=$(diff $P/kernel/rp4pro-boot/initramfs/init.v5 initramfs-src/init.v5.$V | grep '^[<>]' || true)
test "$(echo "$D" | grep -c '^>')" = 2 && ! echo "$D" | grep '^>' | grep -v "VARIANT=$V" && echo "init.v5.$V = init.v5 with VARIANT=$V (2 lines)" || { echo "init.v5.$V diff unexpected:"; echo "$D"; exit 1; }
cmp $P/kernel/rp4pro-boot/initramfs/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
# own copy per image (18's left intact)
cp $P/kernel/rp4pro-boot/initramfs/rp4-pstore-check initramfs-src/rp4-pstore-check.$V
cp $P/kernel/ufs/ufs-ro.sh initramfs-src/ufs-ro.sh.$V
cp $P/kernel/ufs/rp4-ufs-ro initramfs-src/rp4-ufs-ro.$V
$R/initramfs-src/busybox sh -n initramfs-src/ufs-ro.sh.$V && $R/initramfs-src/busybox sh -n initramfs-src/rp4-ufs-ro.$V && echo "ufs scripts syntax ok"
$R/initramfs-src/busybox sh -n initramfs-src/init.v5.$V && $R/initramfs-src/busybox sh -n initramfs-src/usbnet.v17 && $R/initramfs-src/busybox sh -n initramfs-src/rp4-pstore-check.$V && echo "v5 scripts syntax ok"
B=$R/initramfs-src/list-$V-base.txt
sed -e "s#^file /init .*#file /init /Volumes/rp4build/out-rp4pro/initramfs-src/init.v5.$V 0755 0 0#" \
    -e 's#^file /bin/usbnet .*#file /bin/usbnet /Volumes/rp4build/out-rp4pro/initramfs-src/usbnet.v17 0755 0 0#' \
    initramfs-src/list.txt > $B
echo "file /bin/rp4-pstore-check /Volumes/rp4build/out-rp4pro/initramfs-src/rp4-pstore-check.$V 0755 0 0" >> $B
grep -q "init.v5.$V" $B && grep -q 'usbnet.v17' $B || { echo "list-$V-base substitution failed"; exit 1; }
./gen_init_cpio $B > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config $FRAG rp4pro_ufs_mod.config > $R/cfg$V.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg$V.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|CMDLINE)=" $O/.config
grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=$MODE " $O/.config || { echo "cmdline lacks 'rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=$MODE'"; exit 1; }
test "$(grep -o 'mediatek_cpufreq_mcupm.mode=[0-9]' $O/.config | wc -l)" = 1 || { echo "cmdline has more than one cpufreq mode"; exit 1; }
grep -q ' cpufreq.default_governor=userspace mediatek_cpufreq_mcupm.trace=240 rp4pro=firstboot21v ' $O/.config || { echo "cmdline lacks the 21v governor/trace tokens"; exit 1; }
grep -q '^CONFIG_CPU_FREQ_GOV_USERSPACE=y' $O/.config && grep -q '^CONFIG_CPU_FREQ_GOV_SCHEDUTIL=y' $O/.config && grep -q '^CONFIG_CPU_FREQ_GOV_PERFORMANCE=y' $O/.config || { echo "userspace/schedutil/performance governors not built in"; exit 1; }
grep -q 'pstore.compress=none ' $O/.config || { echo "cmdline lacks pstore.compress=none"; exit 1; }
grep -q 'ramoops.record_size=0x10000 ' $O/.config || { echo "cmdline lacks record_size 0x10000"; exit 1; }
grep -q 'panic=10 ' $O/.config || { echo "cmdline lacks panic=10"; exit 1; }
grep -q 'ramoops.ecc=16 ' $O/.config || { echo "cmdline lacks ramoops.ecc=16"; exit 1; }
grep -q 'ramoops.mem_address=0x200000000 ' $O/.config || { echo "cmdline lacks ramoops.mem_address=0x200000000"; exit 1; }
grep -q 'mem_sleep_default=s2idle ' $O/.config || { echo "cmdline lacks mem_sleep_default=s2idle"; exit 1; }
grep -E "^CONFIG_(ARM_MEDIATEK_CPUFREQ_MCUPM|MEDIATEK_WATCHDOG|WATCHDOG_SYSFS|WATCHDOG_HANDLE_BOOT_ENABLED|PANIC_ON_OOPS|PANIC_TIMEOUT|SOFTLOCKUP_DETECTOR|BOOTPARAM_SOFTLOCKUP_PANIC|HARDLOCKUP_DETECTOR|BOOTPARAM_HARDLOCKUP_PANIC|DETECT_HUNG_TASK|DEFAULT_HUNG_TASK_TIMEOUT|BOOTPARAM_HUNG_TASK_PANIC|POWER_RESET_MT6359|PM_DEBUG|PM_SLEEP_DEBUG|MTK_COMBO|MTK_COMBO_WIFI|MTK_COMBO_BT|MTK_BTIF|BT|CFG80211|RFKILL|UHID)=" $O/.config
for o in MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
# misc20
for o in BATTERY_RP4PRO_ADC INPUT_REGULATOR_HAPTIC LEDS_MT6360 LEDS_TRIGGER_PATTERN LEDS_TRIGGER_TRANSIENT; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
grep -q '^CONFIG_CHARGER_MT6360=y\|^CONFIG_CHARGER_MT6360=m' $O/.config && { echo "MT6360 charger cell driver enabled (must stay off)"; exit 1; }
# UFS (18u rules)
grep -E "^CONFIG_(SCSI_UFS[A-Z_0-9]*|PHY_MTK_UFS|RPMB|CHR_DEV_SG|BLK_DEV_SD)=" $O/.config
grep -q 'modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core ' $O/.config || { echo "cmdline lacks the UFS blacklist"; exit 1; }
for o in SCSI_UFSHCD SCSI_UFSHCD_PLATFORM SCSI_UFS_MEDIATEK PHY_MTK_UFS; do
	grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }
done
grep -q '^CONFIG_SCSI_UFS_RP4PRO_RO_LOCK=y' $O/.config || { echo "ro lock not set"; exit 1; }
for o in SCSI_UFS_BSG SCSI_UFS_CRYPTO SCSI_UFS_HWMON SCSI_UFS_FAULT_INJECTION RPMB CHR_DEV_SG; do
	grep -q "^CONFIG_$o=y" $O/.config && { echo "CONFIG_$o is on"; exit 1; }
done
grep -q '^CONFIG_PM_SLEEP_DEBUG=y' $O/.config || { echo "PM_SLEEP_DEBUG off: CHOPIN gate would compile to false"; exit 1; }
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build$V.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-$V
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst$V.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro wlan_drv_gen4m_6893 bt_drv_6893 rp4pro_battery regulator-haptic leds-mt6360 ledtrig-pattern ledtrig-transient"
S=$R/modstage-$V
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
find $S -name '*ufs*' | grep . && { echo "UFS module in the /lib/modules closure"; exit 1; }
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod$V.log
test ! -s $R/depmod$V.log || { echo "depmod -e not clean"; exit 1; }
# UFS stack: closure of ufs-mediatek + phy-mtk-ufs, kept OUTSIDE /lib/modules (as build18u.sh)
U=$R/ufsstage-$V
rm -rf $U; mkdir -p $U
for w in phy-mtk-ufs ufs-mediatek; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | awk '!seen[$0]++' > $U/paths
: > $U/order
while read f; do b=$(basename $f .ko); cp $f $U/$b.ko; echo $b >> $U/order; done < $U/paths
rm $U/paths
LC_ALL=C sort $U/order | tr '\n' ' ' | grep -qx 'phy-mtk-ufs ufs-mediatek ufshcd-core ufshcd-pltfrm ' || { echo "unexpected UFS closure: $(cat $U/order)"; exit 1; }
if [ "$(head -n 1 $U/order)" != ufshcd-core ] || [ "$(tail -n 1 $U/order)" != ufs-mediatek ]; then
	printf 'ufshcd-core\nufshcd-pltfrm\nphy-mtk-ufs\nufs-mediatek\n' > $U/order
fi
echo "ufs order: $(cat $U/order | tr '\n' ' ')"
X=$R/ufscheck-$V; rm -rf $X; cp -a $S $X; mkdir -p $X/lib/modules/$REL/extra; cp $U/*.ko $X/lib/modules/$REL/extra/
/sbin/depmod -e -b $X -F $O/System.map $REL 2>&1 | tee $R/depmod$V-ufs.log
test ! -s $R/depmod$V-ufs.log || { echo "UFS modules: depmod -e not clean"; exit 1; }
rm -rf $X
for m in $U/*.ko; do echo "$(basename $m): vermagic=$(/sbin/modinfo -F vermagic $m)"; done
/sbin/modinfo -F parm $U/ufshcd-core.ko | grep -E 'wp_|conservative'
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-$V/lib/firmware
rm -rf $R/fw-$V; mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw$V.log
sha256sum $FW/aw87390_acf.bin
# Wi-Fi/BT firmware + nvdata (tools/wifi-firmware.sh output; VENDOR BLOBS, never in git)
WFW=/Volumes/rp4build/wifi-fw/lib/firmware
test -s $WFW/mediatek/mt6893/WIFI || { echo "no wifi firmware tree at $WFW"; exit 1; }
cp -a $WFW/. $FW/
(cd /Volumes/rp4build/wifi-fw && sha256sum -c --quiet SHA256SUMS) && echo "wifi-fw SHA256SUMS ok"
for w in connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893; do
	f=$(find $S -name "$w.ko"); test -n "$f" || { echo "missing $w.ko"; exit 1; }
	a=$(/sbin/modinfo -F alias $f); test -z "$a" || { echo "$w has aliases: $a"; exit 1; }
done
echo "7 wifi/bt modules present, no aliases"
for w in rp4pro_battery regulator-haptic leds-mt6360 ledtrig-pattern ledtrig-transient; do
	f=$(find $S -name "$w.ko"); test -n "$f" || { echo "missing $w.ko"; exit 1; }
done
echo "misc20 modules present (OF aliases: $(for w in rp4pro_battery regulator-haptic leds-mt6360; do /sbin/modinfo -F alias $(find $S -name "$w.ko") | grep -c '^of:'; done | tr '\n' ' '))"
P21=$(find $S -name panfrost.ko)
for p in fault_audit fault_stop_first l2_pwr_max_mhz l2_pwr_count mmu_kbase_flush memattr_impl dvfs_log ptw_uncached l2_slow_pwr; do
	/sbin/modinfo -F parm $P21 | grep -q "^$p:" || { echo "panfrost lacks parm $p"; exit 1; }
done
echo "panfrost 0012-0016 params present"
for p in clk_switch clk_trace vgpu_boost_uv vgpu_boost_min_mhz; do
	/sbin/modinfo -F parm $P21 | grep -q "^$p:" || { echo "panfrost lacks parm $p (0017/0020)"; exit 1; }
done
/sbin/modinfo -F parm $P21 | grep -E "^(clk_switch|clk_trace|vgpu_boost_uv|vgpu_boost_min_mhz):"
echo "panfrost 0017/0020 params present"
grep -q 'panfrost_clk_switch = 1;' $K/drivers/gpu/drm/panfrost/panfrost_device.c && echo "clk_switch default 1 in source" || { echo "clk_switch default not 1"; exit 1; }
BI=$O/modules.builtin.modinfo
for p in clk_mt6893_topckgen.parm=mfg_park_parent clk_mt6893_apmixedsys.parm=mfgpll_vendor_postdiv retroid_pocket_gamepad.parm=invert_x retroid_pocket_gamepad.parm=invert_rx retroid_pocket_gamepad.parm=invert_y; do
	tr '\0' '\n' < $BI | grep -q "^$p:" || { echo "builtin modinfo lacks $p"; exit 1; }
done
tr '\0' '\n' < $BI | grep -E "^(clk_mt6893_topckgen.parm=mfg_park_parent|clk_mt6893_apmixedsys.parm=mfgpll_vendor_postdiv|retroid_pocket_gamepad.parm=invert_)"
echo "built-in 0018/0019 + gamepad invert params present"
DTB=$O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb
DTS=$R/dtb$V.dts
$O/scripts/dtc/dtc -q -I dtb -O dts $DTB > $DTS
# 800000 = 0x000c3500; dtc may print those bytes as the string list "", "\f5"
for r in 7_vbuck1 vsram_others; do
	m=$(awk -v r="regulator-name = \"$r\";" 'index($0, r) {f=1; next} f && /regulator-max-microvolt/ {print; exit} f && /}/ {exit}' $DTS)
	case "$m" in
	*'<0xc3500>'*|*'"", "\f5"'*) echo "dtb $r max 800 mV: $m" ;;
	*) echo "dtb: $r max not 800 mV: '$m'"; exit 1 ;;
	esac
done
grep -q 'rp4pro-ramoops@200000000' $DTS && echo "dtb has rp4pro-ramoops@200000000" || { echo "dtb lacks ramoops at 0x200000000"; exit 1; }
for p in 'retroid,rp4pro-adc-battery' 'ocv-capacity-table-0' 'regulator-haptic' 'mediatek,mt6360-led' 'mediatek,eint-detect-mode = <0x04>' 'ufs-disable-ah8'; do
	grep -q "$p" $DTS || { echo "dtb lacks $p"; exit 1; }
done
echo "dtb: battery, vibrator, mt6360 leds, accdet eint mode, ufs present"
W21=$(find $S -name wlan_drv_gen4m_6893.ko)
strings $W21 | grep -q 'RP4-REG' || { echo "wlan lacks RP4-REG strings (wifi19 0001)"; exit 1; }
echo "wlan wifi19 strings present ($(strings $W21 | grep -c 'RP4-REG') RP4-REG)"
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
echo "file /bin/ufs-ro.sh $R/initramfs-src/ufs-ro.sh.$V 0755 0 0"
echo "file /bin/rp4-ufs-ro $R/initramfs-src/rp4-ufs-ro.$V 0755 0 0"
} >> $L
cd $R
./gen_init_cpio $L > $CPIO
ls -l $CPIO
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build${V}p2.log 2>&1
echo "$V Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-$V.cpio"
strings $O/arch/arm64/boot/Image | grep -o "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=$MODE modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core rp4pro.netroot=0" | head -1 | grep -q . && echo "Image cmdline: firstboot$V mode=$MODE + UFS blacklist" || { echo "Image lacks the $V cmdline"; exit 1; }
strings $O/arch/arm64/boot/Image | grep -q 'not settled' && echo "Image has the e9593511e 'not settled' check" || { echo "Image lacks the cpufreq20 check string"; exit 1; }
strings $O/arch/arm64/boot/Image | grep -o "cpufreq.default_governor=userspace mediatek_cpufreq_mcupm.trace=240 rp4pro=firstboot$V" | head -1 | grep -q . && echo "Image cmdline: userspace governor default, trace=240" || { echo "Image lacks the governor/trace tokens"; exit 1; }
for s in 'NOT FOLLOWED' 'trace budget used up' 'target policy%u: %u -> %u kHz, idx %u'; do
	strings $O/arch/arm64/boot/Image | grep -q -F "$s" || { echo "Image lacks the 21v diagnostics string '$s'"; exit 1; }
done
echo "Image has the 21v diagnostics strings"
grep -q 'cpufreq_table_find_index_l(policy, target_freq, false)' $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c && ! grep -q 'index = cpufreq_table_find_index_dl' $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c && echo "driver source: fast switch uses cpufreq_table_find_index_l" || { echo "driver source lacks the fast switch fix"; exit 1; }
