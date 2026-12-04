#!/bin/bash
# check23.sh <23|23u>: check22.sh adapted to image 23 (run in the VM after build23.sh + pack16.sh <V> obj-<V> initramfs-tiny.cpio):
#   CPU DVFS mode=1, no governor/trace on the cmdline, schedutil default, the 21v driver strings, NO MT6360 led-controller.
#   header vs stock (only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL, kernel gzip FLG 0),
#   packed ramdisk = initramfs-tiny.cpio, packed kernel = obj Image, kernel_size + ramdisk_size <= 25 MiB,
#   embedded cpio = initramfs-<V>.cpio, minimal (no modules/firmware), scripts byte-identical to the sources,
#   Image cmdline marker firstboot<V>, tarball sha256 + layout + vermagic + depmod -e clean (+ UFS),
#   Wi-Fi/BT firmware sums, panfrost/clock/gamepad params, embedded DT nodes.
set -e
V=$1; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro
case "$V" in 23) USB=0 ;; 23u) USB=1 ;; *) echo "variant must be 23 or 23u"; exit 1 ;; esac
cd $R
O=$R/obj-$V
REL=$(cat rel-$V.txt)
test "$REL" = "$(cat $O/include/config/kernel.release)" || { echo "rel-$V.txt != obj release"; exit 1; }
TB=$R/mods/rp4pro-mods-$REL.tar.gz
echo "== $V rel $REL"
python3 -I $P/kernel/rp4pro-boot/compare_hdr.py $P/dumps/fw167/boot_a.bin boot-rp4pro-$V.img $P/kernel/rp4pro-boot | grep -v ' same '
python3 -I - "$R/boot-rp4pro-$V.img" "$R/initramfs-tiny.cpio" "$P/kernel/rp4pro-boot" <<'PY'
import sys, gzip, hashlib
sys.path.insert(0, sys.argv[3])
from bootimg_v2 import parse
h, d = parse(sys.argv[1]); o, n = h['_sections']['ramdisk']
rd = gzip.decompress(d[o:o+n]); c = open(sys.argv[2], 'rb').read()
print('packed ramdisk', 'MATCHES' if rd == c else 'DIFFERS FROM', 'initramfs-tiny.cpio (%d B cpio, %d B gz)' % (len(c), n))
ko, kn = h['_sections']['kernel']
print('kernel gz FLG 0x%02x' % d[ko + 3], 'sha256', hashlib.sha256(d[ko:ko+kn]).hexdigest()[:16])
s = kn + n
print('kernel_size 0x%x + ramdisk_size 0x%x = 0x%x = %d B = %.3f MiB; LK limit 26 MiB (0x1a00000) margin %d B; rule 25 MiB (0x1900000) margin %d B'
      % (kn, n, s, s, s / 1048576.0, 0x1a00000 - s, 0x1900000 - s))
if rd != c or d[ko + 3] != 0 or s > 0x1900000:
    sys.exit('FAIL: ramdisk/FLG/size')
PY
gzip -dc Image-$V.gz | cmp - $O/arch/arm64/boot/Image && echo "packed kernel = obj-$V Image"
gzip -dc $O/usr/initramfs_inc_data | cmp - initramfs-$V.cpio && echo "embedded cpio = initramfs-$V.cpio ($(stat -c %s initramfs-$V.cpio) B raw, $(gzip -9 -n -c initramfs-$V.cpio | wc -c) B gz)"
X=$(mktemp -d); trap 'rm -rf $X' EXIT
(cd $X && mkdir cpio && cd cpio && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-$V.cpio)
find $X/cpio -name '*.ko' | grep . && { echo "FAIL: .ko in the embedded cpio"; exit 1; }
test -e $X/cpio/lib/modules -o -e $X/cpio/lib/firmware -o -e $X/cpio/lib/ufs-ro && { echo "FAIL: modules/firmware dir in the embedded cpio"; exit 1; }
echo "embedded cpio minimal: $(find $X/cpio -type f | wc -l) files, no modules/firmware: $(cd $X/cpio && find . -type f | sort | tr '\n' ' ')"
I=$P/kernel/rp4pro-boot/initramfs
cmp $X/cpio/init $R/initramfs-src/init.v6.$V || { echo "FAIL: /init"; exit 1; }
test "$(diff $I/init.v6 $X/cpio/init | grep -c '^>')" = 2 || { echo "FAIL: /init differs from init.v6 by more than VARIANT"; exit 1; }
for p in "bin/usbnet $I/usbnet.v17" "bin/netroot $I/netroot.v6" "bin/netroot-switch $I/netroot-switch" "bin/rp4-fetch-mods $I/rp4-fetch-mods" \
	"bin/rp4-ufs-ro $I/rp4-ufs-ro.v6" "bin/rp4-pstore-check $I/rp4-pstore-check" "bin/ufs-ro.sh $P/kernel/ufs/ufs-ro.sh"; do
	set -- $p; cmp $X/cpio/$1 $2 || { echo "FAIL: /$1 differs from $2"; exit 1; }
done
echo "/init = init.v6 + VARIANT=$V; usbnet, netroot.v6, netroot-switch, rp4-fetch-mods, rp4-ufs-ro.v6, rp4-pstore-check, ufs-ro.sh byte-identical to the repo"
strings $O/arch/arm64/boot/Image | grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=1 modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core rp4pro.netroot=0" \
	&& echo "Image cmdline: rp4pro=firstboot$V mode=1 + UFS blacklist" || { echo "FAIL: Image cmdline"; exit 1; }
CL=$(strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot$V " | head -1)
echo "$CL" | grep -E -q 'cpufreq.default_governor|mediatek_cpufreq_mcupm.trace' && { echo "FAIL: cmdline sets a governor or trace"; exit 1; }
test "$(echo "$CL" | grep -o 'mediatek_cpufreq_mcupm.mode=[0-9]' | wc -l)" = 1 || { echo "FAIL: cpufreq mode count"; exit 1; }
grep -q '^CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y' $O/.config && grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM=y' $O/.config \
	&& echo "cmdline: no governor/trace override; .config: schedutil default, MCUPM cpufreq built in" || { echo "FAIL: governor/driver config"; exit 1; }
for s in 'trace budget used up' 'NOT FOLLOWED' 'ABOVE THE VENDOR MAXIMUM' 'target policy%u: %u -> %u kHz, idx %u'; do
	strings $O/arch/arm64/boot/Image | grep -q "$s" || { echo "FAIL: Image lacks the 21v diagnostics string '$s'"; exit 1; }
done
cmp /Volumes/rp4build/wt-boot$V/drivers/cpufreq/mediatek-cpufreq-mcupm.c /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c \
	&& echo "MCUPM driver source = 21v's (fast-switch fix + diagnostics; Image carries the diagnostics strings)" || { echo "FAIL: driver differs from 21v"; exit 1; }
strings $O/arch/arm64/boot/Image | grep -o 'rdinit=/init[^"]*firstboot[^ ]*' | head -1
strings $O/arch/arm64/boot/Image | grep -q 'not settled' && echo "Image has the cpufreq20 'not settled' check" || { echo "FAIL: cpufreq20 string"; exit 1; }
# --- tarball
(cd $R/mods && sha256sum -c rp4pro-mods-$REL.tar.gz.sha256)
mkdir $X/t && tar xzf $TB -C $X/t
bad=$(tar tzf $TB | grep -v -E "^(lib/|lib/modules/|lib/modules/$REL/.*|lib/firmware/.*|lib/ufs-ro/.*)$" || true)
test -z "$bad" || { echo "FAIL: unexpected tar entries: $bad"; exit 1; }
echo "tarball: owners $(tar tvzf $TB | awk '{print $2}' | sort -u | tr '\n' ' '), entries only lib/modules/$REL, lib/firmware, lib/ufs-ro"
NK=$(find $X/t/lib/modules -name '*.ko' | wc -l)
for m in $(find $X/t/lib -name '*.ko'); do
	test "$(/sbin/modinfo -F vermagic $m | cut -d' ' -f1)" = "$REL" || { echo "FAIL: vermagic $m"; exit 1; }
done
echo "tarball: $NK modules in lib/modules + $(ls $X/t/lib/ufs-ro/*.ko | wc -l) in lib/ufs-ro, all vermagic $REL; ufs order $(tr '\n' ' ' < $X/t/lib/ufs-ro/order)"
cp -a $X/t $X/d
/sbin/depmod -e -b $X/d -F $O/System.map $REL > $X/depmod.log 2>&1; test ! -s $X/depmod.log || { cat $X/depmod.log; echo "FAIL: depmod -e"; exit 1; }
cmp $X/d/lib/modules/$REL/modules.dep $X/t/lib/modules/$REL/modules.dep && echo "depmod -e clean; shipped modules.dep = regenerated"
mkdir -p $X/d/lib/modules/$REL/extra && cp $X/t/lib/ufs-ro/*.ko $X/d/lib/modules/$REL/extra/
/sbin/depmod -e -b $X/d -F $O/System.map $REL > $X/depmod.log 2>&1; test ! -s $X/depmod.log || { cat $X/depmod.log; echo "FAIL: depmod -e (+UFS)"; exit 1; }
echo "depmod -e clean with the UFS stack too"
grep -c . $X/t/lib/modules/$REL/modules.alias | sed 's/^/modules.alias lines: /'
grep -i ufs $X/t/lib/modules/$REL/modules.alias && { echo "FAIL: ufs alias in lib/modules"; exit 1; }
(cd $X/t && sha256sum -c --quiet /Volumes/rp4build/wifi-fw/SHA256SUMS) && echo "Wi-Fi/BT firmware in the tarball matches wifi-fw SHA256SUMS (11 files)"
cmp $X/t/lib/firmware/aw87390_acf.bin $R/fw-$V/lib/firmware/aw87390_acf.bin && echo "aw87390_acf.bin sha256 $(sha256sum $X/t/lib/firmware/aw87390_acf.bin | cut -c1-16)"
for w in connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893; do
	f=$(find $X/t -name "$w.ko"); test -n "$f" && test -z "$(/sbin/modinfo -F alias $f)" || { echo "FAIL: $w missing or aliased"; exit 1; }
done
echo "7 Wi-Fi/BT modules, no aliases"
W=$(find $X/t -name wlan_drv_gen4m_6893.ko); strings $W | grep -q RP4-REG && echo "wlan wifi19 RP4-REG strings present"
for w in rp4pro_battery regulator-haptic leds-mt6360 ledtrig-pattern ledtrig-transient hynitron_cstxxx snd-soc-aw87390 mt6893-rp4pro; do
	test -n "$(find $X/t -name "$w.ko")" || { echo "FAIL: missing $w.ko"; exit 1; }
done
echo "misc20 + touch + sound modules present"
if [ $USB = 1 ]; then
	for w in tcpci_mt6360 mt6360_charger; do
		f=$(find $X/t -name "$w.ko"); test -n "$f" && test -z "$(/sbin/modinfo -F alias $f)" || { echo "FAIL: $w missing or aliased"; exit 1; }
	done
	echo "usb-c modules tcpci_mt6360 + mt6360_charger present, no aliases"
else
	find $X/t -name 'tcpci_mt6360.ko' -o -name 'mt6360_charger.ko' | grep . && { echo "FAIL: usb-c module in 23"; exit 1; }
fi
PF=$(find $X/t -name panfrost.ko)
for p in fault_audit fault_stop_first l2_pwr_max_mhz l2_pwr_count mmu_kbase_flush memattr_impl dvfs_log ptw_uncached l2_slow_pwr clk_switch clk_trace vgpu_boost_uv vgpu_boost_min_mhz; do
	/sbin/modinfo -F parm $PF | grep -q "^$p:" || { echo "FAIL: panfrost lacks parm $p"; exit 1; }
done
echo "panfrost params 0012-0016 + clk_switch/clk_trace/vgpu_boost_uv/vgpu_boost_min_mhz present"
BI=$O/modules.builtin.modinfo
PL="clk_mt6893_topckgen.parm=mfg_park_parent clk_mt6893_apmixedsys.parm=mfgpll_vendor_postdiv retroid_pocket_gamepad.parm=invert_x retroid_pocket_gamepad.parm=invert_rx retroid_pocket_gamepad.parm=invert_y"
[ $USB = 1 ] && PL="$PL mtu3.parm=phy_host_mode"
for p in $PL; do tr '\0' '\n' < $BI | grep -q "^$p:" || { echo "FAIL: builtin modinfo lacks $p"; exit 1; }; done
echo "built-in params present: $PL"
# --- embedded DT (the tree the kernel uses)
DTS=$X/board.dts
$O/scripts/dtc/dtc -q -I dtb -O dts $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb > $DTS
for r in 7_vbuck1 vsram_others; do
	m=$(awk -v r="regulator-name = \"$r\";" 'index($0, r) {f=1; next} f && /regulator-max-microvolt/ {print; exit} f && /}/ {exit}' $DTS)
	case "$m" in *'<0xc3500>'*|*'"", "\f5"'*) ;; *) echo "FAIL: $r max not 800 mV: $m"; exit 1 ;; esac
done
for p in 'rp4pro-ramoops@200000000' 'retroid,rp4pro-adc-battery' 'regulator-haptic' 'mediatek,eint-detect-mode = <0x04>' 'ufs-disable-ah8' 'ldo_vemc_1 {' 'mediatek,mt6893-cpufreq-mcupm'; do
	grep -q "$p" $DTS || { echo "FAIL: embedded dtb lacks $p"; exit 1; }
done
grep -q 'mediatek,mt6360-led' $DTS && { echo "FAIL: embedded dtb still has the MT6360 led-controller"; exit 1; }
grep -q 'indicator' $DTS && { echo "FAIL: embedded dtb has an indicator LED"; exit 1; }
echo "embedded dtb: no MT6360 led-controller, no indicator LEDs (the handheld has none)"
US=$(awk '/ufshci@11270000 \{/{f=1} f&&/status = /{print; exit}' $DTS | tr -d '\t ;')
test "$US" = 'status="okay"' || { echo "FAIL: ufshci $US"; exit 1; }
if [ $USB = 1 ]; then
	grep -q 'mediatek,mt6360-tcpc' $DTS && grep -q 'mediatek,mt6360-chg' $DTS && grep -q 'usb-otg-vbus' $DTS || { echo "FAIL: dtb lacks tcpc/chg/otg"; exit 1; }
	echo "embedded dtb: MT6360 TCPC + charger + usb-otg-vbus present"
else
	grep -q 'mediatek,mt6360-tcpc' $DTS && { echo "FAIL: tcpc in 23"; exit 1; }
fi
echo "embedded dtb: 800 mV GPU rail ceilings, ramoops@200000000, misc20 nodes, UFS host okay + ldo_vemc_1 (21n DT)"
sha256sum boot-rp4pro-$V.img
ls -l boot-rp4pro-$V.img
echo "== $V checks PASS"
