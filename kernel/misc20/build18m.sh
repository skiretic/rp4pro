#!/bin/bash
# Image 18m = image 18 (rp4pro-boot18) + misc20 features (branch rp4pro-misc20, worktree
# /Volumes/rp4build/wt-misc20): rp4pro-adc-battery, ACCDET EINT mode pinned, regulator-haptic
# vibrator, MT6360 LED sinks; marker firstboot18m.  Same initramfs recipe as build18.sh
# (init.v4, usbnet.v17, rp4-pstore-check) under 18m names, plus the three new modules in the
# module stage (copied to the rootfs by netroot; Debian udev autoloads them by OF alias).
# Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config.
# Own object dir obj-misc20.  Shared files in out-rp4pro are only read (busybox, list.txt,
# gen_init_cpio, stock-boot/dtb, audio-vendor, wifi-fw).
# Run: orb -m debian bash -c /Volumes/external2/rp4pro/kernel/misc20/build18m.sh
#      then: /Volumes/external2/rp4pro/kernel/rp4pro-boot/pack16.sh 18m obj-misc20 initramfs-18m.cpio
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-misc20
P=/Volumes/external2/rp4pro
O=$R/obj-misc20
CPIO=$R/initramfs-18m.cpio
L=$R/initramfs-src/list-18m.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
cp $P/kernel/rp4pro-boot/initramfs/init.v4 initramfs-src/init.v4-18m
cmp $P/kernel/rp4pro-boot/initramfs/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
cp $P/kernel/rp4pro-boot/initramfs/rp4-pstore-check initramfs-src/rp4-pstore-check.18m
$R/initramfs-src/busybox sh -n initramfs-src/init.v4-18m && $R/initramfs-src/busybox sh -n initramfs-src/usbnet.v17 && $R/initramfs-src/busybox sh -n initramfs-src/rp4-pstore-check.18m && echo "v4 scripts syntax ok"
B=$R/initramfs-src/list-18m-base.txt
sed -e 's#^file /init .*#file /init /Volumes/rp4build/out-rp4pro/initramfs-src/init.v4-18m 0755 0 0#' \
    -e 's#^file /bin/usbnet .*#file /bin/usbnet /Volumes/rp4build/out-rp4pro/initramfs-src/usbnet.v17 0755 0 0#' \
    initramfs-src/list.txt > $B
echo "file /bin/rp4-pstore-check /Volumes/rp4build/out-rp4pro/initramfs-src/rp4-pstore-check.18m 0755 0 0" >> $B
grep -q 'init.v4-18m' $B && grep -q 'usbnet.v17' $B || { echo "list-18m-base substitution failed"; exit 1; }
./gen_init_cpio $B > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config > $R/cfg18m.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg18m.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|CMDLINE)=" $O/.config
grep -q 'rp4pro=firstboot18m ' $O/.config || { echo "marker not firstboot18m"; exit 1; }
grep -q 'pstore.compress=none ' $O/.config || { echo "cmdline lacks pstore.compress=none"; exit 1; }
grep -q 'ramoops.record_size=0x10000 ' $O/.config || { echo "cmdline lacks record_size 0x10000"; exit 1; }
grep -q 'panic=10 ' $O/.config || { echo "cmdline lacks panic=10"; exit 1; }
grep -q 'ramoops.ecc=16 ' $O/.config || { echo "cmdline lacks ramoops.ecc=16"; exit 1; }
grep -q 'ramoops.mem_address=0x200000000 ' $O/.config || { echo "cmdline lacks ramoops.mem_address=0x200000000"; exit 1; }
grep -q 'mem_sleep_default=s2idle ' $O/.config || { echo "cmdline lacks mem_sleep_default=s2idle"; exit 1; }
grep -q 'mediatek_cpufreq_mcupm.mode' $O/.config && { echo "cmdline sets a cpufreq mode"; exit 1; }
grep -E "^CONFIG_(ARM_MEDIATEK_CPUFREQ_MCUPM|MEDIATEK_WATCHDOG|WATCHDOG_SYSFS|WATCHDOG_HANDLE_BOOT_ENABLED|PANIC_ON_OOPS|PANIC_TIMEOUT|SOFTLOCKUP_DETECTOR|BOOTPARAM_SOFTLOCKUP_PANIC|HARDLOCKUP_DETECTOR|BOOTPARAM_HARDLOCKUP_PANIC|DETECT_HUNG_TASK|DEFAULT_HUNG_TASK_TIMEOUT|BOOTPARAM_HUNG_TASK_PANIC|POWER_RESET_MT6359|PM_DEBUG|PM_SLEEP_DEBUG|MTK_COMBO|MTK_COMBO_WIFI|MTK_COMBO_BT|MTK_BTIF|BT|CFG80211|RFKILL|UHID)=" $O/.config
for o in BATTERY_RP4PRO_ADC INPUT_REGULATOR_HAPTIC LEDS_MT6360 LEDS_TRIGGER_PATTERN LEDS_TRIGGER_TRANSIENT; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
grep -q '^CONFIG_CHARGER_MT6360=y\|^CONFIG_CHARGER_MT6360=m' $O/.config && { echo "MT6360 charger cell driver enabled (must stay off)"; exit 1; }
for o in MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build18m.log 2>&1
REL=$(cat $O/include/config/kernel.release)
DTB=$O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb
$O/scripts/dtc/dtc -q -I dtb -O dts $DTB > $R/dtb18m.dts
for p in 'retroid,rp4pro-adc-battery' 'ocv-capacity-table-0' 'regulator-haptic' 'mediatek,mt6360-led' 'mediatek,eint-detect-mode = <0x04>'; do
	grep -q "$p" $R/dtb18m.dts || { echo "dtb lacks $p"; exit 1; }
done
echo "dtb: battery, vibrator, mt6360 leds, accdet eint mode present"
echo "rel $REL"
T=$R/modfull-18m
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst18m.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro wlan_drv_gen4m_6893 bt_drv_6893 rp4pro_battery regulator-haptic leds-mt6360 ledtrig-pattern ledtrig-transient"
S=$R/modstage-18m
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod18m.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-18m/lib/firmware
rm -rf $R/fw-18m; mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw18m.log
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
} >> $L
cd $R
./gen_init_cpio $L > $CPIO
ls -l $CPIO
cd $K
make O=$O ARCH=arm64 -j11 Image > $R/build18mp2.log 2>&1
echo "18m Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-18m.cpio"
