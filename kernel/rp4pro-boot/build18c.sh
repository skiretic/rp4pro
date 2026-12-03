#!/bin/bash
# Image 18c = image 18 + MCUPM CPU DVFS at boot (research/cpufreq-fan.md section 6).
# Tree: worktree /Volumes/rp4build/wt-cpufreq20, branch rp4pro-cpufreq20 = rp4pro-boot18 +
# e9593511e (vsram check = stock MCUPM start state) + aa8423a80 (rp4pro_mcupm_dvfs.config:
# marker firstboot18c + mediatek_cpufreq_mcupm.mode=1).  initramfs identical in content to 18
# (own copies: init.v4.18c, rp4-pstore-check.18c, list-18c*, modfull/modstage/fw-18c).
# Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_mcupm_dvfs.config.
# Run: orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build18c.sh ; then ./pack16.sh 18c obj-18c initramfs-18c.cpio
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-cpufreq20
P=/Volumes/external2/rp4pro
O=$R/obj-18c
CPIO=$R/initramfs-18c.cpio
L=$R/initramfs-src/list-18c.txt
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
cd $R
cp $P/kernel/rp4pro-boot/initramfs/init.v4 initramfs-src/init.v4.18c
cmp $P/kernel/rp4pro-boot/initramfs/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
# keep image 17's copy intact: the 18 one gets its own name
cp $P/kernel/rp4pro-boot/initramfs/rp4-pstore-check initramfs-src/rp4-pstore-check.18c
$R/initramfs-src/busybox sh -n initramfs-src/init.v4.18c && $R/initramfs-src/busybox sh -n initramfs-src/usbnet.v17 && $R/initramfs-src/busybox sh -n initramfs-src/rp4-pstore-check.18c && echo "v4 scripts syntax ok"
B=$R/initramfs-src/list-18c-base.txt
sed -e 's#^file /init .*#file /init /Volumes/rp4build/out-rp4pro/initramfs-src/init.v4.18c 0755 0 0#' \
    -e 's#^file /bin/usbnet .*#file /bin/usbnet /Volumes/rp4build/out-rp4pro/initramfs-src/usbnet.v17 0755 0 0#' \
    initramfs-src/list.txt > $B
echo "file /bin/rp4-pstore-check /Volumes/rp4build/out-rp4pro/initramfs-src/rp4-pstore-check.18c 0755 0 0" >> $B
grep -q 'init.v4.18c' $B && grep -q 'usbnet.v17' $B || { echo "list-18-base substitution failed"; exit 1; }
./gen_init_cpio $B > $CPIO
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_mcupm_dvfs.config > $R/cfg18c.log 2>&1
# the fragment pins initramfs-11.cpio; point this build at its own cpio (O= dir only, tree stays clean)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg18c.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|DRM_MEDIATEK_V2|DRM_PANEL_RETROID_RP4PRO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND|SND_SOC|SND_SOC_MT8192|SND_SOC_MT6893_RP4PRO|SND_SOC_MT6359|SND_SOC_MT6359_ACCDET|SND_SOC_AW87390|MTK_SCPSYS_PM_DOMAINS|INPUT_UINPUT|INPUT_MISC|CMDLINE)=" $O/.config
grep -q 'rp4pro=firstboot18c ' $O/.config || { echo "marker not firstboot18c"; exit 1; }
grep -q 'pstore.compress=none ' $O/.config || { echo "cmdline lacks pstore.compress=none"; exit 1; }
grep -q 'ramoops.record_size=0x10000 ' $O/.config || { echo "cmdline lacks record_size 0x10000"; exit 1; }
grep -q 'panic=10 ' $O/.config || { echo "cmdline lacks panic=10"; exit 1; }
grep -q 'ramoops.ecc=16 ' $O/.config || { echo "cmdline lacks ramoops.ecc=16"; exit 1; }
grep -q 'ramoops.mem_address=0x200000000 ' $O/.config || { echo "cmdline lacks ramoops.mem_address=0x200000000"; exit 1; }
grep -q 'mem_sleep_default=s2idle ' $O/.config || { echo "cmdline lacks mem_sleep_default=s2idle"; exit 1; }
grep -q 'mediatek_cpufreq_mcupm.mode=1 ' $O/.config || { echo "cmdline lacks mode=1"; exit 1; }
grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ=y' $O/.config && { echo "direct mediatek-cpufreq is on"; exit 1; }
grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM=y' $O/.config || { echo "MCUPM cpufreq not built in"; exit 1; }
grep -E "^CONFIG_(ARM_MEDIATEK_CPUFREQ_MCUPM|MEDIATEK_WATCHDOG|WATCHDOG_SYSFS|WATCHDOG_HANDLE_BOOT_ENABLED|PANIC_ON_OOPS|PANIC_TIMEOUT|SOFTLOCKUP_DETECTOR|BOOTPARAM_SOFTLOCKUP_PANIC|HARDLOCKUP_DETECTOR|BOOTPARAM_HARDLOCKUP_PANIC|DETECT_HUNG_TASK|DEFAULT_HUNG_TASK_TIMEOUT|BOOTPARAM_HUNG_TASK_PANIC|POWER_RESET_MT6359|PM_DEBUG|PM_SLEEP_DEBUG|MTK_COMBO|MTK_COMBO_WIFI|MTK_COMBO_BT|MTK_BTIF|BT|CFG80211|RFKILL|UHID)=" $O/.config
for o in MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build18c.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
T=$R/modfull-18c
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst18c.log 2>&1
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro wlan_drv_gen4m_6893 bt_drv_6893"
S=$R/modstage-18c
rm -rf $S
for w in $WANT; do
	/sbin/modprobe -d $T -S $REL --show-depends $w | awk '$1=="insmod"{print $2}'
done | sort -u | while read f; do
	rel=${f#$T/}
	mkdir -p $S/$(dirname $rel)
	cp $f $S/$rel
done
cp $T/lib/modules/$REL/modules.order $T/lib/modules/$REL/modules.builtin $T/lib/modules/$REL/modules.builtin.modinfo $S/lib/modules/$REL/
/sbin/depmod -e -b $S -F $O/System.map $REL 2>&1 | tee $R/depmod18c.log
find $S -name '*.ko' | sort | while read m; do
	echo "$(basename $m): depends=$(/sbin/modinfo -F depends $m) vermagic=$(/sbin/modinfo -F vermagic $m)"
done
FW=$R/fw-18c/lib/firmware
rm -rf $R/fw-18c; mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw18c.log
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
make O=$O ARCH=arm64 -j11 Image > $R/build18cp2.log 2>&1
echo "18c Image pass 2 built rel $(cat $O/include/config/kernel.release)"
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-18c.cpio"
