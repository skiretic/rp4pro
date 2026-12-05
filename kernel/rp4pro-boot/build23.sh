#!/bin/bash
# Images 23 / 23u (= build22.sh with the 23 trees, fragments and CPU DVFS mode=1).
#   23  = rp4pro-boot23 (wt-boot23) = rp4pro-boot22 (21n feature set, option B) + the MCUPM fast-switch
#         fix (ac90e46c0 = a20b8aad7) + diagnostics (e4362eb8e = e0c242841, trace 0) + no MT6360
#         led-controller (c6ca6d22b, replaces 22's 10ac23bdb) + rp4pro_23.config (firstboot23, mode=1,
#         schedutil = the defconfig default).
#   23u = rp4pro-boot23u (wt-boot23u) = 23 + the 22u USB-C host picks (mtu3 PHY host mode, tcpci_mt6360
#         vbus supply, MT6360 TCPC + charger/OTG boost DT, tcpci_mt6360 + mt6360_charger =m without
#         modalias) + rp4pro_23u.config (firstboot23u).
#   23z = rp4pro-boot23z (wt-boot23z) = 23 + the four rp4pro-sleep21 deep-sleep commits (cpuidle-psci
#         linux,s2idle-state hook, s2idle-state on the six idle states, mtk_wdt.sleep_guard, SYST broadcast
#         timer) + rp4pro_23z.config (firstboot23z).  Checked with check23x.sh 23z (obj-23z = APFS clone of obj-23).
#   23u2 = rp4pro-boot23u2 = 23u + the TCPC supply rename (vbus-supply -> otg-vbus-supply; FINDINGS U1/U2: 23u's
#         vbus-supply below i2c5 was taken for the bus regulator, i2c5 and the MT6360 never probed) +
#         rp4pro_23u2.config (firstboot23u2).  No tree or obj dir of its own (disk): branch rp4pro-boot23u2 is
#         checked out in wt-boot23u and obj-23u is rebuilt in place, so obj-23u no longer matches image 23u.
#         Pack: pack16.sh 23u2 obj-23u initramfs-tiny.cpio; check: check23x.sh 23u2 (run23u2.sh does all three).
#   23u3 = rp4pro-boot23u3 = 23u2 + the TCPC power-status alert unmasked in tcpci_mt6360 (ALERT_MASK 0x007f, was
#         0x007d; FINDINGS U4/U5: TCPM got no VBUS event as a source, SRC_ATTACHED timed out every 480 ms) +
#         mtu3_stop() keeps the gadget's pullup request (23u2: no gadget after a host session) +
#         rp4pro_23u3.config (firstboot23u3).  Same tree and obj dir as 23u2 (branch rp4pro-boot23u3 checked out in
#         wt-boot23u, obj-23u rebuilt in place: it no longer matches 23u2).  run23u3.sh = build + pack16.sh 23u3
#         obj-23u initramfs-tiny.cpio + check23x.sh 23u3.
#   23v = rp4pro-boot23v = 23u2 (NOT 23u3) + the MCUPM cpufreq voltage-margin DIAGNOSTIC (vmargin, research/cpu-glitch.md
#         s6: off by default = stock table at boot, switched at run time through debugfs mtk-mcupm-cpufreq/vmargin) +
#         rp4pro_23v.config (firstboot23v, cmdline = 23u2's with the marker).  Same tree and obj dir (branch
#         rp4pro-boot23v checked out in wt-boot23u, obj-23u rebuilt in place: it no longer matches 23u3).  The driver is
#         no longer 21v's: the check below wants 23u2's driver = 21v's and the branch = 23u2 + driver + fragment.
#         run23v.sh = build (LIVELOG=1: compiler output also in run23v.log) + pack16.sh 23v obj-23u
#         initramfs-tiny.cpio + check23x.sh 23v.
#   23f = rp4pro-boot23f = 23u2 (NOT 23u3, NOT 23v) + the display driver fix (mtk_drm_crtc.c built -mgeneral-regs-only
#         again, Msync 46.1 fps check in integers: the file used SIMD registers in kernel context and zeroed v31 of
#         user tasks at 60 Hz = the compute glitch, research/cpu-glitch.md s7) + rp4pro_23f.config (firstboot23f).
#         Same tree and obj dir (branch rp4pro-boot23f in wt-boot23u, obj-23u rebuilt in place).  run23f.sh.
#   24  = rp4pro-boot24 = 23u3 + the display driver fix of 23f (cherry-pick) + CPU capacities from the stock DT
#         (capacity-dmips-mhz 227/876/1024 in mt6893-retroid-rp4pro-cpufreq.dtsi) + rp4pro_24.config (firstboot24).
#         Same tree and obj dir (branch rp4pro-boot24 in wt-boot23u, obj-23u rebuilt in place).  run24.sh.
#   25  = rp4pro-boot25 = 24 + mtu3: the xHCI host is unregistered before port0 leaves the host role and registered
#         again per host session (FINDINGS U17: on image 24 the host controller died on the first USB-C detach, the
#         role work took port0 away under the device teardown; research/usb-host-dp.md s9) + rp4pro_25.config (firstboot25).  Same tree and obj dir (branch rp4pro-boot25 in
#         wt-boot23u, obj-23u rebuilt in place: it no longer matches 24; the 24 control files are ctl-24-*).  run25.sh.
#   26  = rp4pro-boot26 = 25 + the microphone series of rp4pro-mic (cherry-picks: MT6359 mic types DCC and plain
#         pull-down for the MTKAIF off states in mt6893-retroid-rp4pro-audio.dtsi, the Capture_1 front end and the MTKAIF
#         calibration at card init in the machine driver mt6893-rp4pro.c; research/audio-mic.md s5) + rp4pro_26.config
#         (firstboot26).  Same tree and obj dir (branch rp4pro-boot26 in wt-boot23u, obj-23u rebuilt in place: it no
#         longer matches 25; the 25 control files are ctl-25-* and the 25 build's built-in objects ctl-25-builtin/).  run26.sh.
#   27  = rp4pro-boot27 = 26 + display: the first CRTC0 enable stops and resets the path LK left streaming before it
#         reprograms it (DSI0 to command mode at a frame boundary + engine reset, OVL / RDMA / PQ stopped and reset by CPU,
#         mutex and mmsys routing removed, then the full DSI bring-up; the panel stays adopted; research/display-adopt.md
#         s6 part A, NOT part B) + rp4pro_27.config (firstboot27).  Same tree and obj dir (branch rp4pro-boot27 in
#         wt-boot23u, obj-23u rebuilt in place: it no longer matches 26; the 26 control files are ctl-26-* and the 26
#         build's built-in objects ctl-26-builtin/).  run27.sh.
# Option B: the EMBEDDED initramfs is minimal (init.v6, busybox, usbnet, netroot.v6, netroot-switch,
# rp4-* tools, ufs-ro.sh; no modules, no firmware), the boot image packs the 512-byte tiny ramdisk
# (pack16.sh <V> obj-<V> initramfs-tiny.cpio), and modules + firmware + the UFS ro stack go into
#   $R/mods/rp4pro-mods-<kernel release>.tar.gz (+ .sha256)
# which /bin/rp4-fetch-mods installs at run time (microSD /mnt/sd/rp4pro/ or the rootfs http server).
# The tarball holds VENDOR FIRMWARE: never in git, never in a public place.
# One kernel pass (the cpio does not depend on the modules any more).
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23.sh 23 23u'
#      (= build23.sh, ./pack16.sh <V> obj-<V> initramfs-tiny.cpio, ./check23.sh <V>)
set -e
V=${1:-23}
MODE=1
case "$V" in
23)  USB=0; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_23.config rp4pro_ufs_mod.config" ;;
23u) USB=1; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23u.config rp4pro_ufs_mod.config" ;;
23z) USB=0; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_23z.config rp4pro_ufs_mod.config" ;;
23u2) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23u2.config rp4pro_ufs_mod.config" ;;
23u3) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23u3.config rp4pro_ufs_mod.config" ;;
23v) USB=1; KV=23u; OV=23u; VM=1; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23v.config rp4pro_ufs_mod.config" ;;
23f) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23f.config rp4pro_ufs_mod.config" ;;
24) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_24.config rp4pro_ufs_mod.config" ;;
25) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_25.config rp4pro_ufs_mod.config" ;;
26) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_26.config rp4pro_ufs_mod.config" ;;
27) USB=1; KV=23u; OV=23u; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_27.config rp4pro_ufs_mod.config" ;;
*) echo "variant must be 23, 23u, 23u2, 23u3, 23v, 23f, 24, 25, 26, 27 or 23z"; exit 1 ;;
esac
VM=${VM:-0}
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot${KV:-$V}
P=/Volumes/external2/rp4pro
I=$P/kernel/rp4pro-boot/initramfs
O=$R/obj-${OV:-$V}
CPIO=$R/initramfs-$V.cpio
L=$R/initramfs-src/list-$V.txt
BB=$R/initramfs-src/busybox
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
# wt-boot23u carries two branches (23u, 23u2): build only the one that is checked out
test "$(git branch --show-current)" = "rp4pro-boot$V" || { echo "$K is on $(git branch --show-current), not rp4pro-boot$V"; exit 1; }
cd $R
# --- initramfs sources: own copies per image (older images' files left intact)
sed -e "s/^VARIANT=19\$/VARIANT=$V/" -e "s/^VARIANT=19; /VARIANT=$V; /" $I/init.v6 > initramfs-src/init.v6.$V
D=$(diff $I/init.v6 initramfs-src/init.v6.$V | grep '^[<>]' || true)
test "$(echo "$D" | grep -c '^>')" = 2 && ! echo "$D" | grep '^>' | grep -v "VARIANT=$V" && echo "init.v6.$V = init.v6 with VARIANT=$V (2 lines)" || { echo "init.v6.$V diff unexpected:"; echo "$D"; exit 1; }
cmp $I/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
cmp $I/netroot-switch initramfs-src/netroot-switch || { echo "netroot-switch differs from the repo"; exit 1; }
cp $I/netroot.v6 initramfs-src/netroot.v6.$V
cp $I/rp4-fetch-mods initramfs-src/rp4-fetch-mods.$V
cp $I/rp4-ufs-ro.v6 initramfs-src/rp4-ufs-ro.v6.$V
cp $I/rp4-pstore-check initramfs-src/rp4-pstore-check.$V
cp $P/kernel/ufs/ufs-ro.sh initramfs-src/ufs-ro.sh.$V
for f in init.v6.$V usbnet.v17 netroot.v6.$V netroot-switch rp4-fetch-mods.$V rp4-ufs-ro.v6.$V rp4-pstore-check.$V ufs-ro.sh.$V; do
	$BB sh -n initramfs-src/$f || { echo "syntax error in $f"; exit 1; }
done
echo "v6 scripts syntax ok"
chmod 0755 initramfs-src/init.v6.$V initramfs-src/netroot.v6.$V initramfs-src/rp4-fetch-mods.$V initramfs-src/rp4-ufs-ro.v6.$V
sed -e "s#^file /init .*#file /init $R/initramfs-src/init.v6.$V 0755 0 0#" \
    -e "s#^file /bin/usbnet .*#file /bin/usbnet $R/initramfs-src/usbnet.v17 0755 0 0#" \
    -e "s#^file /bin/netroot .*#file /bin/netroot $R/initramfs-src/netroot.v6.$V 0755 0 0#" \
    initramfs-src/list.txt > $L
cat >> $L <<EOF
file /bin/rp4-pstore-check $R/initramfs-src/rp4-pstore-check.$V 0755 0 0
file /bin/rp4-fetch-mods $R/initramfs-src/rp4-fetch-mods.$V 0755 0 0
file /bin/rp4-ufs-ro $R/initramfs-src/rp4-ufs-ro.v6.$V 0755 0 0
file /bin/ufs-ro.sh $R/initramfs-src/ufs-ro.sh.$V 0755 0 0
dir /lib 0755 0 0
EOF
grep -q "init.v6.$V" $L && grep -q 'usbnet.v17' $L && grep -q "netroot.v6.$V" $L || { echo "list-$V substitution failed"; exit 1; }
grep -E '/lib/(modules|firmware|ufs-ro)|\.ko ' $L && { echo "list-$V carries modules/firmware"; exit 1; }
./gen_init_cpio $L > $CPIO
ls -l $CPIO
# --- kernel config
cd $K
make O=$O ARCH=arm64 $CFGS > $R/cfg$V.log 2>&1
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg$V.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND_SOC_MT6893_RP4PRO|INPUT_UINPUT|RD_GZIP|CMDLINE)=" $O/.config
grep -q "^CONFIG_INITRAMFS_SOURCE=\"$CPIO\"" $O/.config || { echo "INITRAMFS_SOURCE not $CPIO"; exit 1; }
grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=$MODE " $O/.config || { echo "cmdline lacks 'rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=$MODE'"; exit 1; }
test "$(grep -o 'mediatek_cpufreq_mcupm.mode=[0-9]' $O/.config | wc -l)" = 1 || { echo "cmdline has more than one cpufreq mode"; exit 1; }
for s in 'pstore.compress=none ' 'ramoops.record_size=0x10000 ' 'panic=10 ' 'ramoops.ecc=16 ' 'ramoops.mem_address=0x200000000 ' 'mem_sleep_default=s2idle ' 'rdinit=/init ' 'modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core '; do
	grep -q "$s" $O/.config || { echo "cmdline lacks '$s'"; exit 1; }
done
for o in MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF BATTERY_RP4PRO_ADC INPUT_REGULATOR_HAPTIC LEDS_MT6360 LEDS_TRIGGER_PATTERN LEDS_TRIGGER_TRANSIENT SCSI_UFSHCD SCSI_UFSHCD_PLATFORM SCSI_UFS_MEDIATEK PHY_MTK_UFS; do
	grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }
done
grep -q '^CONFIG_SCSI_UFS_RP4PRO_RO_LOCK=y' $O/.config || { echo "ro lock not set"; exit 1; }
for o in SCSI_UFS_BSG SCSI_UFS_CRYPTO SCSI_UFS_HWMON SCSI_UFS_FAULT_INJECTION RPMB CHR_DEV_SG; do
	grep -q "^CONFIG_$o=y" $O/.config && { echo "CONFIG_$o is on"; exit 1; }
done
grep -E -q 'cpufreq.default_governor|mediatek_cpufreq_mcupm.trace' $O/.config && { echo "cmdline sets a governor or a trace budget (23: neither)"; exit 1; }
grep -q '^CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y' $O/.config || { echo "default governor is not schedutil"; exit 1; }
grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM=y' $O/.config || { echo "MCUPM cpufreq not built in"; exit 1; }
if [ $VM = 1 ]; then
	# 23v: the tested driver (21v's = 23u2's) + the vmargin diagnostic, and nothing else on top of 23u2
	git -C $K show rp4pro-boot23u2:drivers/cpufreq/mediatek-cpufreq-mcupm.c | cmp - /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "23u2's MCUPM driver differs from 21v's"; exit 1; }
	test "$(git -C $K diff --name-only rp4pro-boot23u2 HEAD | LC_ALL=C sort | tr '\n' ' ')" = "arch/arm64/configs/rp4pro_$V.config drivers/cpufreq/mediatek-cpufreq-mcupm.c " || { echo "rp4pro-boot$V touches more than the driver and its fragment"; exit 1; }
	grep -q 'vmargin' $O/.config && { echo "cmdline carries a vmargin ($V boots with the stock table)"; exit 1; }
	grep -q '^static unsigned int vmargin;$' $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "vmargin default is not 0"; exit 1; }
else
	cmp $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "MCUPM driver differs from 21v's (the tested one)"; exit 1; }
fi
grep -q 'cpufreq_table_find_index_l(policy, target_freq, false)' $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "fast-switch fix missing"; exit 1; }
if [ $VM = 1 ]; then echo "cpufreq: mode=$MODE, schedutil default, no trace, driver = 21v's (fix + diagnostics) + vmargin diagnostic (default 0, not on the cmdline)"
else echo "cpufreq: mode=$MODE, schedutil default, no trace, driver = 21v's (fix + diagnostics)"; fi
grep -q '^CONFIG_PM_SLEEP_DEBUG=y' $O/.config || { echo "PM_SLEEP_DEBUG off: CHOPIN gate would compile to false"; exit 1; }
for o in USB_MTU3_DUAL_ROLE USB_XHCI_MTK TYPEC_TCPM TYPEC_TCPCI USB_ROLE_SWITCH USB_CONFIGFS_ACM USB_CONFIGFS_ECM SQUASHFS BLK_DEV_LOOP OVERLAY_FS RD_GZIP; do
	grep -q "^CONFIG_$o=y" $O/.config || { echo "CONFIG_$o is not =y (busybox/netroot path needs it built in)"; exit 1; }
done
if [ $USB = 1 ]; then
	for o in TYPEC_MT6360 CHARGER_MT6360; do grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }; done
	echo "usb-c: TYPEC_MT6360=m CHARGER_MT6360=m"
else
	grep -q '^CONFIG_CHARGER_MT6360=[ym]' $O/.config && { echo "MT6360 charger cell driver enabled in 23 (must stay off)"; exit 1; }
	grep -q '^CONFIG_TYPEC_MT6360=[ym]' $O/.config && { echo "TYPEC_MT6360 enabled in 23"; exit 1; }
	echo "23: no MT6360 charger / TCPC drivers (as 21n)"
fi
# --- build (single pass: the cpio is final already)
if [ -n "$LIVELOG" ]; then
	# compiler output on stdout too (run23v.sh: the owner follows run<V>.log with tail -f)
	make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb 2>&1 | tee $R/build$V.log
	test "${PIPESTATUS[0]}" = 0 || { echo "kernel build failed"; exit 1; }
else
	make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build$V.log 2>&1
fi
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL"
case "$REL" in *-dirty|*+) echo "release $REL is dirty"; exit 1 ;; esac
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-$V.cpio"
T=$R/modfull-$V
rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $R/modinst$V.log 2>&1
# modules_install of this tree can skip modules.builtin (seen on 22); take it from the obj dir
for f in modules.builtin modules.builtin.modinfo modules.order; do
	test -s $T/lib/modules/$REL/$f || { cp $O/$f $T/lib/modules/$REL/$f; echo "copied $f from obj-$V"; }
done
/sbin/depmod -b $T -F $O/System.map $REL
WANT="panfrost hynitron_cstxxx snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro wlan_drv_gen4m_6893 bt_drv_6893 rp4pro_battery regulator-haptic leds-mt6360 ledtrig-pattern ledtrig-transient"
[ $USB = 1 ] && WANT="$WANT tcpci_mt6360 mt6360_charger"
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
# UFS stack: closure of ufs-mediatek + phy-mtk-ufs, kept OUTSIDE /lib/modules (lib/ufs-ro in the tarball)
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
/sbin/modinfo -F parm $U/ufshcd-core.ko | grep -E 'wp_|conservative'
# firmware (VENDOR BLOBS, never in git)
FW=$R/fw-$V/lib/firmware
rm -rf $R/fw-$V; mkdir -p $FW
python3 -I $P/tools/aw87390-acf.py /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin $FW/aw87390_acf.bin > $R/fw$V.log
sha256sum $FW/aw87390_acf.bin
WFW=/Volumes/rp4build/wifi-fw/lib/firmware
test -s $WFW/mediatek/mt6893/WIFI || { echo "no wifi firmware tree at $WFW"; exit 1; }
cp -a $WFW/. $FW/
(cd /Volumes/rp4build/wifi-fw && sha256sum -c --quiet SHA256SUMS) && echo "wifi-fw SHA256SUMS ok"
for w in connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893; do
	f=$(find $S -name "$w.ko"); test -n "$f" || { echo "missing $w.ko"; exit 1; }
	a=$(/sbin/modinfo -F alias $f); test -z "$a" || { echo "$w has aliases: $a"; exit 1; }
done
echo "7 wifi/bt modules present, no aliases"
if [ $USB = 1 ]; then
	for w in tcpci_mt6360 mt6360_charger; do
		f=$(find $S -name "$w.ko"); test -n "$f" || { echo "missing $w.ko"; exit 1; }
		a=$(/sbin/modinfo -F alias $f); test -z "$a" || { echo "$w has aliases: $a"; exit 1; }
	done
	echo "usb-c modules present, no aliases"
fi
# --- the tarball: lib/modules/<rel>, lib/firmware, lib/ufs-ro (root-owned, fixed mtime, gzip -n)
M=$R/mods-stage-$V
rm -rf $M; mkdir -p $M/lib/modules $M/lib/ufs-ro
cp -a $S/lib/modules/$REL $M/lib/modules/
cp -a $R/fw-$V/lib/firmware $M/lib/
cp $U/order $U/*.ko $M/lib/ufs-ro/
find $M -type d -exec chmod 0755 {} +
find $M -type f -exec chmod 0644 {} +
mkdir -p $R/mods
TB=$R/mods/rp4pro-mods-$REL.tar.gz
(cd $M && tar --format=ustar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf - lib) | gzip -9 -n > $TB
(cd $R/mods && sha256sum rp4pro-mods-$REL.tar.gz > rp4pro-mods-$REL.tar.gz.sha256)
ls -l $TB; cat $TB.sha256
cp $TB.sha256 $R/mods-$V.sha256
echo "$REL" > $R/rel-$V.txt
echo "$V built: rel $REL, tarball $TB"
