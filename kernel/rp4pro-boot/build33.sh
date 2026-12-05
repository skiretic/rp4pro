#!/bin/bash
# build33.sh = build31.sh (copy made 2026-12-05 by the image-33 agent; build31.sh / build32dp.sh are not edited) with only
# the two cases of image 33, both in the image-33 agent's OWN tree and obj dir, /Volumes/rp4build/wt-33 (branch
# rp4pro-boot33) and /Volumes/rp4build/out-rp4pro/obj-33 (fresh):
#   31b = rp4pro-boot31 built in obj-33 (wt-33 HEAD must be exactly rp4pro-boot31's commit, before the 33 commits exist).
#         Same marker firstboot31 and init VARIANT=31 as image 31; the cpio must come out equal to initramfs-31.cpio and that
#         file itself is embedded.  Outputs never overwrite image 31's: mods-31b/ (NOT mods/), rel-31b.txt, modfull-31b,
#         fw-31b, ...  No boot image is packed from it; it is the same-tree baseline for 33 (save-ctl-31b.sh -> ctl-31b-*).
#   33  = rp4pro-boot33 = rp4pro-boot31 + the code commits of 32dp (cherry-picks of 5a660476c U11, b31b49e59 rp4pro-dpxbar,
#         cb0e589a6 usbc dtsi) + the PR_Swap fix (source PDO flags DRP | USB comm | DRD as stock's dpm_caps) +
#         rp4pro_33.config (firstboot33, eem=2, CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y).  obj-33 rebuilt in place from 31b.
#         run33.sh = build33.sh 33 + pack16.sh 33 obj-33 initramfs-tiny.cpio + check33.sh 33.
# What follows is build31.sh's text from here on (its history notes kept).
# build31.sh header: 30s = rp4pro-boot30 in obj-31; 31 = rp4pro-boot30 + SVS/EEM (28e/28a picks + rule change) + rp4pro_31.config.
# What follows is build30.sh's text from here on (its history notes kept).
# What follows is build23z2.sh's text (its history notes kept).
# build23z2.sh = build23.sh + the 23z2 variant (copy made 2026-12-04 so that build23.sh is not edited while another
# build uses it):  23z2 = rp4pro-boot23z2 = 23z + cpuidle_psci.s2idle_trace + timer_mediatek.s2idle_wake_ms (both
# default off) + rp4pro_23z2.config (firstboot23z2).  No tree or obj dir of its own (disk): branch rp4pro-boot23z2
# is checked out in wt-boot23z and obj-23z is rebuilt in place (incremental; it no longer matches 23z afterwards).
# Pack: pack16.sh 23z2 obj-23z initramfs-tiny.cpio; check: check23z2.sh (run23z2.sh does all three).
# 26z (added 2026-12-05) = rp4pro-boot26z = rp4pro-boot26 (25 + microphone capture) + the six sleep commits of 23z / 23z2
#   (cherry-picks: cpuidle-psci s2idle-state hook, idle states s2idle + default-off, mtk_wdt.sleep_guard, SYST broadcast
#   timer, cpuidle_psci.s2idle_trace, timer_mediatek.s2idle_wake_ms) + rp4pro_26z.config (firstboot26z; cmdline = 26's
#   with the marker).  USB=1 like 26.  Same tree and obj dir as 23z2 (branch rp4pro-boot26z checked out in wt-boot23z,
#   obj-23z rebuilt in place: it no longer matches 23z2; 23z2 controls in ctl-23z2/).  run26z.sh = build + pack16.sh 26z
#   obj-23z initramfs-tiny.cpio + check23z2.sh 26z.
# 27z (added 2026-12-05) = rp4pro-boot27z = rp4pro-boot27 (26 + display LK takeover) + the same six sleep commits
#   (cherry-picked from rp4pro-boot26z, not its marker) + rp4pro_27z.config (firstboot27z; cmdline = 27's with the
#   marker).  USB=1.  Branch rp4pro-boot27z checked out in wt-boot23z, obj-23z rebuilt in place (no longer 26z's; 26z's
#   objects saved in ctl-26z-*; 27's build stays in obj-23u, its objects copied to ctl-27-*).  run27z.sh = build +
#   pack16.sh 27z obj-23z initramfs-tiny.cpio + check23z2.sh 27z.
# 28 (added 2026-12-05) = rp4pro-boot28 = rp4pro-boot27z + the MCUPM boot handshake / CPU-off idle states default
#   (drivers/soc/mediatek/mtk-mcupm-lp.c, CONFIG_MTK_MCUPM_LP=y) + rp4pro_28.config (firstboot28; cmdline = 27z's with the
#   marker, + CONFIG_MTK_MCUPM_LP=y).  USB=1.  Branch rp4pro-boot28 checked out in wt-boot23z, obj-23z rebuilt in place
#   (no longer 27z's; 27z's objects saved in ctl-27z-* by save-ctl-27z.sh).  run28.sh = build + pack16.sh 28 obj-23z
#   initramfs-tiny.cpio + check23z2.sh 28.
# 29 (added 2026-12-05) = rp4pro-boot29 = rp4pro-boot28 + the fan default (pwm-fan duty = max(pwm1, cooling floor), QUIET
#   77 from boot, one 90 C emergency trip on cpu-big0..3 / gpu0..1) + the board NTC zone (AUXADC + ntc_thermistor built in)
#   + rp4pro_29.config (firstboot29; cmdline = 28's with the marker, + CONFIG_MEDIATEK_MT6577_AUXADC=y,
#   CONFIG_SENSORS_NTC_THERMISTOR=y).  USB=1.  Branch rp4pro-boot29 checked out in wt-boot23z, obj-23z rebuilt in place
#   (no longer 28's; 28's objects saved in ctl-28-* by save-ctl-28.sh).  run29.sh = build + pack16.sh 29 obj-23z
#   initramfs-tiny.cpio + check23z2.sh 29.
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
#         rp4pro_23u3.config (firstboot23u3).  Same tree and obj dir as 23u2 (branch rp4pro-boot23u3 checked out in
#         wt-boot23u, obj-23u rebuilt in place: it no longer matches 23u2).  run23u3.sh = build + pack16.sh 23u3
#         obj-23u initramfs-tiny.cpio + check23x.sh 23u3.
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
31b) USB=1; BR=31; MK=31; MODS=mods-31b; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_31.config rp4pro_ufs_mod.config" ;;
33) USB=1; BR=33; MK=33; CFGS="rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_33.config rp4pro_ufs_mod.config" ;;
*) echo "variant must be 31b or 33"; exit 1 ;;
esac
R=/Volumes/rp4build/out-rp4pro
BR=${BR:-$V}; MK=${MK:-$V}; MODS=${MODS:-mods}; WW=${WW:-0}
K=/Volumes/rp4build/wt-33
P=/Volumes/external2/rp4pro
I=$P/kernel/rp4pro-boot/initramfs
O=$R/obj-33
CPIO=$R/initramfs-$V.cpio
L=$R/initramfs-src/list-$V.txt
BB=$R/initramfs-src/busybox
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
# wt-boot23u carries two branches (23u, 23u2): build only the one that is checked out
if [ $V = 31b ]; then
	test "$(git rev-parse HEAD)" = "$(git rev-parse rp4pro-boot31)" || { echo "31b: $K HEAD $(git rev-parse --short HEAD) is not rp4pro-boot31"; exit 1; }
else
	test "$(git branch --show-current)" = "rp4pro-boot$BR" || { echo "$K is on $(git branch --show-current), not rp4pro-boot$BR"; exit 1; }
fi
cd $R
# --- initramfs sources: own copies per image (older images' files left intact)
sed -e "s/^VARIANT=19\$/VARIANT=$MK/" -e "s/^VARIANT=19; /VARIANT=$MK; /" $I/init.v6 > initramfs-src/init.v6.$V
D=$(diff $I/init.v6 initramfs-src/init.v6.$V | grep '^[<>]' || true)
test "$(echo "$D" | grep -c '^>')" = 2 && ! echo "$D" | grep '^>' | grep -v "VARIANT=$MK" && echo "init.v6.$V = init.v6 with VARIANT=$MK (2 lines)" || { echo "init.v6.$V diff unexpected:"; echo "$D"; exit 1; }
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
if [ $V = 31b ]; then
	# same file contents, modes and names as image 31's cpio (mtimes differ: gen_init_cpio stamps source mtimes);
	# then embed image 31's own cpio file, so obj-33 gets the same INITRAMFS_SOURCE and payload as image 31
	XC=$(mktemp -d); mkdir $XC/a $XC/b
	(cd $XC/a && cpio -id --quiet --nonmatching 'dev/*' < $CPIO) && (cd $XC/b && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-31.cpio)
	diff -r --no-dereference $XC/a $XC/b && test "$(cd $XC/a && find . -printf '%m %y %p %l\n' | LC_ALL=C sort)" = "$(cd $XC/b && find . -printf '%m %y %p %l\n' | LC_ALL=C sort)" \
		&& test "$(cpio -it --quiet < $CPIO | LC_ALL=C sort)" = "$(cpio -it --quiet < $R/initramfs-31.cpio | LC_ALL=C sort)" \
		&& echo "31b cpio = initramfs-31.cpio in names, modes, links and contents; embedding initramfs-31.cpio itself" || { echo "31b cpio differs from image 31's"; rm -rf $XC; exit 1; }
	rm -rf $XC
	CPIO=$R/initramfs-31.cpio
fi
ls -l $CPIO
# --- kernel config
cd $K
make O=$O ARCH=arm64 $CFGS > $R/cfg$V.log 2>&1
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig >> $R/cfg$V.log 2>&1
grep -E "^CONFIG_(DRM_PANFROST|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO|INITRAMFS_SOURCE|TOUCHSCREEN_HYNITRON_CSTXXX|SND_SOC_MT6893_RP4PRO|INPUT_UINPUT|RD_GZIP|CMDLINE)=" $O/.config
grep -q "^CONFIG_INITRAMFS_SOURCE=\"$CPIO\"" $O/.config || { echo "INITRAMFS_SOURCE not $CPIO"; exit 1; }
grep -q "rp4pro=firstboot$MK mediatek_cpufreq_mcupm.mode=$MODE " $O/.config || { echo "cmdline lacks 'rp4pro=firstboot$MK mediatek_cpufreq_mcupm.mode=$MODE'"; exit 1; }
test "$(grep -o 'mediatek_cpufreq_mcupm.mode=[0-9]' $O/.config | wc -l)" = 1 || { echo "cmdline has more than one cpufreq mode"; exit 1; }
for s in 'pstore.compress=none ' 'ramoops.record_size=0x10000 ' 'panic=10 ' 'ramoops.ecc=16 ' 'ramoops.mem_address=0x200000000 ' 'mem_sleep_default=s2idle ' 'rdinit=/init ' 'modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core '; do
	grep -q "$s" $O/.config || { echo "cmdline lacks '$s'"; exit 1; }
done
for o in MTK_COMBO MTK_COMBO_WIFI MTK_COMBO_BT MTK_BTIF BATTERY_RP4PRO_ADC INPUT_REGULATOR_HAPTIC LEDS_MT6360 LEDS_TRIGGER_PATTERN LEDS_TRIGGER_TRANSIENT SCSI_UFSHCD SCSI_UFSHCD_PLATFORM SCSI_UFS_MEDIATEK PHY_MTK_UFS; do
	grep -q "^CONFIG_$o=m" $O/.config || { echo "CONFIG_$o is not =m"; exit 1; }
done
grep -q '^CONFIG_SCSI_UFS_RP4PRO_RO_LOCK=y' $O/.config || { echo "ro lock not set"; exit 1; }
grep -q '^CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y' $O/.config && { echo "$V: write window option set"; exit 1; }
grep -q "mediatek_cpufreq_mcupm.mode=$MODE mediatek_cpufreq_mcupm.eem=2 " $O/.config || { echo "$V: cmdline lacks 'mediatek_cpufreq_mcupm.eem=2' after the mode"; exit 1; }
test "$(grep -o 'mediatek_cpufreq_mcupm.eem=[0-9]' $O/.config | wc -l)" = 1 || { echo "$V: more than one eem= on the cmdline"; exit 1; }
echo "$V: cmdline carries mediatek_cpufreq_mcupm.eem=2 (compute and apply, as 31)"
grep -q '^CONFIG_CHARGER_RP4PRO_SGM41513=y' $O/.config || { echo "$V: CONFIG_CHARGER_RP4PRO_SGM41513 is not =y"; exit 1; }
echo "$V: SGM41513 guard built in (as 30)"
grep -q '^CONFIG_TYPEC_DP_ALTMODE=m' $O/.config || { echo "$V: CONFIG_TYPEC_DP_ALTMODE is not =m"; exit 1; }
if [ $V = 33 ]; then
	grep -q '^CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y' $O/.config || { echo "33: CONFIG_TYPEC_MUX_RP4PRO_DPXBAR is not =y"; exit 1; }
	echo "33: rp4pro-dpxbar built in, typec_displayport =m"
else
	grep -q '^CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=' $O/.config && { echo "$V: dpxbar set"; exit 1; }
fi
for o in SCSI_UFS_BSG SCSI_UFS_CRYPTO SCSI_UFS_HWMON SCSI_UFS_FAULT_INJECTION RPMB CHR_DEV_SG; do
	grep -q "^CONFIG_$o=y" $O/.config && { echo "CONFIG_$o is on"; exit 1; }
done
grep -E -q 'cpufreq.default_governor|mediatek_cpufreq_mcupm.trace' $O/.config && { echo "cmdline sets a governor or a trace budget (23: neither)"; exit 1; }
grep -q '^CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y' $O/.config || { echo "default governor is not schedutil"; exit 1; }
grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM=y' $O/.config || { echo "MCUPM cpufreq not built in"; exit 1; }
if [ $V = 33 ]; then
	# 33 changes only the usbc dtsi, the mux Kconfig/Makefile/driver, tcpci_mt6360.c and adds the fragment against 31
	test "$(git -C $K diff --name-only rp4pro-boot31 HEAD | LC_ALL=C sort | tr '\n' ' ')" = "arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-usbc.dtsi arch/arm64/configs/rp4pro_33.config drivers/usb/typec/mux/Kconfig drivers/usb/typec/mux/Makefile drivers/usb/typec/mux/rp4pro-dpxbar.c drivers/usb/typec/tcpm/tcpci_mt6360.c " || { echo "33 touches other files than the 6 named"; exit 1; }
	echo "33: only usbc.dtsi, the fragment, mux Kconfig/Makefile/driver and tcpci_mt6360.c differ from 31"
fi
cmp $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c /Volumes/rp4build/wt-31/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "MCUPM driver differs from 31's"; exit 1; }
grep -q 'cpufreq_table_find_index_l(policy, target_freq, false)' $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c || { echo "fast-switch fix missing"; exit 1; }
echo "cpufreq: mode=$MODE, schedutil default, no trace"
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
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $R/build$V.log 2>&1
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
[ $V = 33 ] && WANT="$WANT typec_displayport"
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
mkdir -p $R/$MODS
TB=$R/$MODS/rp4pro-mods-$REL.tar.gz
(cd $M && tar --format=ustar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf - lib) | gzip -9 -n > $TB
(cd $R/$MODS && sha256sum rp4pro-mods-$REL.tar.gz > rp4pro-mods-$REL.tar.gz.sha256)
ls -l $TB; cat $TB.sha256
cp $TB.sha256 $R/mods-$V.sha256
echo "$REL" > $R/rel-$V.txt
echo "$V built: rel $REL, tarball $TB"
