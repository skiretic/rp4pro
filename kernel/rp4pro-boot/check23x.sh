#!/bin/bash
# check23x.sh <23s|23z>: check23.sh for the two image-23 variants (run in the VM after the build + pack16.sh <V> obj-<V> initramfs-tiny.cpio):
#   23s = image 23 + init v7 SD boot (build23s.sh; tree wt-boot23, release = image 23's, 23's tarball; adds check22s.sh's
#         SD checks: init.v7, rp4-sdboot, static aarch64 rp4-sdmap, SD boot path built in)
#   23z = image 23 + the rp4pro-sleep21 deep-sleep commits (build23.sh 23z; tree wt-boot23z, own release + tarball; adds the
#         sleep checks: s2idle-state/default-off on the six idle states, SYST broadcast timer node, mtk_wdt.sleep_guard,
#         cpuidle-psci enter_s2idle hook, mem_sleep_default=s2idle, PM_DEBUG)
#   23u2 = image 23u + the TCPC supply rename (build23.sh 23u2; branch rp4pro-boot23u2 in wt-boot23u, obj-23u rebuilt in
#         place, own release + tarball; adds check23.sh's 23u checks (USB=1) and the fix checks: no vbus-supply below any
#         i2c bus node of the embedded dtb, tcpc otg-vbus-supply -> the usb-otg-vbus regulator node, tcpci_mt6360.ko
#         asks for "otg-vbus" and has no bare "vbus" id)
#   23u3 = image 23u2 + the TCPC power-status alert unmasked + the gadget pullup kept across mtu3_stop() (build23.sh 23u3;
#         branch rp4pro-boot23u3 in wt-boot23u, obj-23u rebuilt in place, own release + tarball; all 23u2 checks, and the
#         23u3 checks: branch = 23u2 + 3 commits touching only tcpci_mt6360.c, mtu3_core.c and rp4pro_23u3.config, cmdline =
#         23u2's with the marker changed, embedded cpio = 23u2's except /init's VARIANT, tcpci_mt6360.ko writes ALERT_MASK
#         (0x12) = 0x7f in mt6360_tcpc_probe (disassembly; 23u2's module writes 0x7d: control) and carries the "alert mask"
#         log string, mtu3_stop() in vmlinux and in mtu3_core.o sets the softconnect bit again after mtu3_dev_on_off()
#         (disassembly; control = ctl-23u2-mtu3_core.o, the object of the 23u2 build).  FINDINGS U4/U5 + the gadget loss)
#   23v = image 23u2 (NOT 23u3) + the MCUPM cpufreq vmargin DIAGNOSTIC (build23.sh 23v; branch rp4pro-boot23v in wt-boot23u,
#         obj-23u rebuilt in place, own release + tarball; all 23u2 checks except "driver = 21v's", and the 23v checks:
#         branch = 23u2 + 2 commits touching only the driver and rp4pro_23v.config, 23u2's driver = 21v's, fragment and
#         Image cmdline = 23u2's with the marker and no vmargin, .config = 23u2's (regenerated from the same tree) and
#         = the saved 23u3 one except CMDLINE + INITRAMFS_SOURCE, board dtb byte-identical to the 23u3 build's and found
#         inside image 23u2's kernel, cpio = 23u2's except VARIANT, vmlinux: vmargin = 0 and vmargin_mask = 0xf as
#         built, parameters + strings present (control object of the 23u3 build has none), exported patches = the two
#         commits, tools/stress/vmargin-ut.sh on the driver source (N = 0 writes image 23u2's table words).
#         research/cpu-glitch.md s6)
#   24  = image 23u3 + the display driver fix of 23f + CPU capacities (build23.sh 24; branch rp4pro-boot24 in wt-boot23u,
#         obj-23u rebuilt in place; all 23u3 checks, branch = 23u3 + 3, no SIMD/FP register in mtk_drm_crtc.o)
#   25  = image 24 + mtu3: the xHCI host is unregistered before port0 leaves the host role and registered again per host
#         session (build23.sh 25; branch rp4pro-boot25 in wt-boot23u, obj-23u rebuilt in place, own release + tarball; all
#         24 checks, and the 25 checks: branch = 24 + 2 commits touching only mtu3.h, mtu3_dr.c, mtu3_dr.h, mtu3_host.c
#         and rp4pro_25.config, exported patches = the two commits, cmdline = 24's with the marker, .config = the saved 24
#         one except CMDLINE + INITRAMFS_SOURCE, board dtb byte-identical to 24's, cpio = 24's except VARIANT, every
#         module's code = image 24's, vmlinux: ssusb_mode_sw_work() calls ssusb_host_unregister() before any other call
#         of the device branch and ssusb_host_register() after the host branch's port switch, the two functions call
#         of_platform_depopulate() / of_platform_populate(), ssusb_host_init() is 24's (host registered at probe),
#         mtu3.host_unregister exists and is 1 as built (controls: the mtu3_dr.o / mtu3_host.o / builtin modinfo of the
#         24 build have none of it).  FINDINGS U17, research/usb-host-dp.md s9)
# Everything below is check23.sh's list:
#   CPU DVFS mode=1, no governor/trace on the cmdline, schedutil default, the 21v driver strings, NO MT6360 led-controller.
#   header vs stock (only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL, kernel gzip FLG 0),
#   packed ramdisk = initramfs-tiny.cpio, packed kernel = obj Image, kernel_size + ramdisk_size <= 25 MiB,
#   embedded cpio = initramfs-<V>.cpio, minimal (no modules/firmware), scripts byte-identical to the sources,
#   Image cmdline marker firstboot<V>, tarball sha256 + layout + vermagic + depmod -e clean (+ UFS),
#   Wi-Fi/BT firmware sums, panfrost/clock/gamepad params, embedded DT nodes.
set -e
V=$1; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro
case "$V" in
23s) USB=0; SD=1; SLEEP=0; FIX=0; INIT=v7; K=/Volumes/rp4build/wt-boot23; TV=23; OV=23s ;;
23z) USB=0; SD=0; SLEEP=1; FIX=0; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=23z; OV=23z ;;
23u2) USB=1; SD=0; SLEEP=0; FIX=1; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23u2; OV=23u ;;
23u3) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; NC=5; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23u3; OV=23u ;;
23v) USB=1; SD=0; SLEEP=0; FIX=1; VM=1; NC=4; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23v; OV=23u ;;
23f) USB=1; SD=0; SLEEP=0; FIX=1; NC=4; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23f; OV=23u ;;
24) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; NC=8; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=24; OV=23u ;;
25) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; HOSTREG=1; NC=10; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=25; OV=23u ;;
*) echo "variant must be 23s, 23z, 23u2, 23u3, 23v, 23f, 24 or 25"; exit 1 ;;
esac
ALERT=${ALERT:-0}; NC=${NC:-2}; VM=${VM:-0}; HOSTREG=${HOSTREG:-0}
cd $R
O=$R/obj-$OV
REL=$(cat rel-$V.txt)
test "$REL" = "$(cat $O/include/config/kernel.release)" || { echo "rel-$V.txt != obj release"; exit 1; }
case "$REL" in *-dirty|*+) echo "FAIL: release $REL is dirty"; exit 1 ;; esac
if [ $SD = 1 ]; then
	test "$REL" = "$(cat rel-23.txt)" || { echo "FAIL: 23s release $REL != image 23's"; exit 1; }
	echo "23s release = image 23's: uses 23's modules tarball"
else
	test "$REL" != "$(cat rel-23.txt)" || { echo "FAIL: $V release equals image 23's"; exit 1; }
fi
if [ $FIX = 1 ]; then
	test "$REL" != "$(cat rel-23u.txt)" || { echo "FAIL: $V release equals image 23u's"; exit 1; }
	test "$(git -C $K branch --show-current)" = rp4pro-boot$V || { echo "FAIL: $K is not on rp4pro-boot$V"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "$V release = HEAD of rp4pro-boot$V ($H), differs from 23's and 23u's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	test "$(git -C $K rev-list --count rp4pro-boot23u..HEAD)" = $NC && test "$(git -C $K merge-base rp4pro-boot23u HEAD)" = "$(git -C $K rev-parse rp4pro-boot23u)" \
		&& echo "rp4pro-boot$V = rp4pro-boot23u + $NC commits: $(git -C $K diff --stat rp4pro-boot23u HEAD | tail -1 | sed 's/^ *//')" || { echo "FAIL: branch is not 23u + $NC"; exit 1; }
fi
if [ $ALERT = 1 ]; then
	test "$REL" != "$(cat rel-23u2.txt)" || { echo "FAIL: $V release equals image 23u2's"; exit 1; }
	if [ $V = 23u3 ]; then
		test "$(git -C $K rev-list --count rp4pro-boot23u2..HEAD)" = 3 && test "$(git -C $K merge-base rp4pro-boot23u2 HEAD)" = "$(git -C $K rev-parse rp4pro-boot23u2)" \
			|| { echo "FAIL: branch is not 23u2 + 3"; exit 1; }
		FL=$(git -C $K diff --name-only rp4pro-boot23u2 HEAD | LC_ALL=C sort | tr '\n' ' ')
		test "$FL" = "arch/arm64/configs/rp4pro_23u3.config drivers/usb/mtu3/mtu3_core.c drivers/usb/typec/tcpm/tcpci_mt6360.c " || { echo "FAIL: 23u2..23u3 touches: $FL"; exit 1; }
		echo "rp4pro-boot23u3 = rp4pro-boot23u2 + 3 commits, files: $FL($(git -C $K diff --stat rp4pro-boot23u2 HEAD | tail -1 | sed 's/^ *//'))"
		test "$(git -C $K show rp4pro-boot23u2:arch/arm64/configs/rp4pro_23u2.config | grep '^CONFIG_CMDLINE=' | sed 's/rp4pro=firstboot23u2 /rp4pro=firstboot23u3 /')" = "$(grep '^CONFIG_CMDLINE=' $K/arch/arm64/configs/rp4pro_23u3.config)" \
			&& test "$(grep -c '^CONFIG_' $K/arch/arm64/configs/rp4pro_23u3.config)" = 1 \
			&& echo "rp4pro_23u3.config: only CONFIG_CMDLINE, = 23u2's with the marker firstboot23u3" || { echo "FAIL: rp4pro_23u3.config differs from 23u2's by more than the marker"; exit 1; }
	else
		# 24 = 23u3 + the display driver fix (cherry-pick of 23f's e2c3a5ba4) + CPU capacities + the marker
		B24=HEAD; [ $HOSTREG = 1 ] && B24=rp4pro-boot24
		test "$(git -C $K rev-list --count rp4pro-boot23u3..$B24)" = 3 && test "$(git -C $K merge-base rp4pro-boot23u3 $B24)" = "$(git -C $K rev-parse rp4pro-boot23u3)" \
			|| { echo "FAIL: branch is not 23u3 + 3"; exit 1; }
		FL=$(git -C $K diff --name-only rp4pro-boot23u3 $B24 | LC_ALL=C sort | tr '\n' ' ')
		test "$FL" = "arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-cpufreq.dtsi arch/arm64/configs/rp4pro_24.config drivers/gpu/drm/mediatek/mediatek_v2/Makefile drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.c drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.h " || { echo "FAIL: 23u3..24 touches: $FL"; exit 1; }
		test "$(git -C $K show rp4pro-boot23f~1 | git patch-id --stable | cut -d' ' -f1)" = "$(git -C $K show $B24~2 | git patch-id --stable | cut -d' ' -f1)" || { echo "FAIL: display fix is not 23f's commit"; exit 1; }
		echo "rp4pro-boot24 = rp4pro-boot23u3 + 3 commits (display fix = 23f's by patch-id, capacities, marker), files: $FL"
		test "$(git -C $K show rp4pro-boot23u3:arch/arm64/configs/rp4pro_23u3.config | grep '^CONFIG_CMDLINE=' | sed "s/rp4pro=firstboot23u3 /rp4pro=firstboot$V /")" = "$(grep '^CONFIG_CMDLINE=' $K/arch/arm64/configs/rp4pro_$V.config)" \
			&& test "$(grep -c '^CONFIG_' $K/arch/arm64/configs/rp4pro_$V.config)" = 1 \
			&& echo "rp4pro_$V.config: only CONFIG_CMDLINE, = 23u3's with the marker firstboot$V" || { echo "FAIL: rp4pro_$V.config differs from 23u3's by more than the marker"; exit 1; }
		if [ $HOSTREG = 1 ]; then
			# 25 = 24 + the xHCI host registered only for the host role (mtu3) + the marker
			test "$(git -C $K rev-list --count rp4pro-boot24..HEAD)" = 2 && test "$(git -C $K merge-base rp4pro-boot24 HEAD)" = "$(git -C $K rev-parse rp4pro-boot24)" \
				|| { echo "FAIL: branch is not 24 + 2"; exit 1; }
			FL=$(git -C $K diff --name-only rp4pro-boot24 HEAD | LC_ALL=C sort | tr '\n' ' ')
			test "$FL" = "arch/arm64/configs/rp4pro_$V.config drivers/usb/mtu3/mtu3.h drivers/usb/mtu3/mtu3_dr.c drivers/usb/mtu3/mtu3_dr.h drivers/usb/mtu3/mtu3_host.c " || { echo "FAIL: 24..$V touches: $FL"; exit 1; }
			test "$(git -C $K diff --name-only rp4pro-boot24 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "drivers/usb/mtu3/mtu3.h drivers/usb/mtu3/mtu3_dr.c drivers/usb/mtu3/mtu3_dr.h drivers/usb/mtu3/mtu3_host.c " \
				&& test "$(git -C $K diff --name-only HEAD~1 HEAD)" = "arch/arm64/configs/rp4pro_$V.config" || { echo "FAIL: the two commits are not fix + marker"; exit 1; }
			echo "rp4pro-boot$V = rp4pro-boot24 ($(git -C $K rev-parse --short=9 rp4pro-boot24)) + 2 commits (mtu3 fix, marker), files: $FL($(git -C $K diff --stat rp4pro-boot24 HEAD | tail -1 | sed 's/^ *//'))"
			test "$(git -C $K show rp4pro-boot24:arch/arm64/configs/rp4pro_24.config | grep '^CONFIG_CMDLINE=' | sed "s/rp4pro=firstboot24 /rp4pro=firstboot$V /")" = "$(grep '^CONFIG_CMDLINE=' $K/arch/arm64/configs/rp4pro_$V.config)" \
				&& echo "rp4pro_$V.config: CONFIG_CMDLINE = 24's with the marker firstboot$V" || { echo "FAIL: rp4pro_$V.config differs from 24's by more than the marker"; exit 1; }
			PD=$P/kernel/rp4pro-boot/patches-run23/$V
			test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
			i=0
			for c in $(git -C $K rev-list --reverse rp4pro-boot24..HEAD); do
				i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
				test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
			done
			echo "exported series $PD = the 2 commits (patch-id)"
		fi
		! grep -q "general-regs-only" $K/drivers/gpu/drm/mediatek/mediatek_v2/Makefile || { echo "FAIL: mediatek_v2/Makefile still removes -mgeneral-regs-only"; exit 1; }
		NS=$(objdump -d --no-show-raw-insn $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o | grep -c -E "[[:space:],\[(]([vqd]([0-9]|[12][0-9]|3[01]))([ .,\])]|$)" || true)
		test "$NS" = 0 && echo "mtk_drm_crtc.o: no instruction touches a SIMD/FP register" || { echo "FAIL: mtk_drm_crtc.o has $NS SIMD/FP register uses"; exit 1; }
		for n in 0:227 1:227 2:227 3:227 4:876 5:876 6:876 7:1024; do
			grep -q "^&cpu${n%%:*} { capacity-dmips-mhz = <${n##*:}>; };$" $K/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-cpufreq.dtsi || { echo "FAIL: capacity of cpu${n%%:*}"; exit 1; }
		done
		echo "capacity-dmips-mhz 227 x4, 876 x3, 1024 in the board dtsi (stock live.dts values)"
	fi
fi
if [ $VM = 1 ]; then
	DRV=drivers/cpufreq/mediatek-cpufreq-mcupm.c
	test "$REL" != "$(cat rel-23u2.txt)" && test "$REL" != "$(cat rel-23u3.txt)" || { echo "FAIL: $V release equals image 23u2's or 23u3's"; exit 1; }
	test "$(git -C $K rev-list --count rp4pro-boot23u2..HEAD)" = 2 && test "$(git -C $K merge-base rp4pro-boot23u2 HEAD)" = "$(git -C $K rev-parse rp4pro-boot23u2)" \
		&& ! git -C $K merge-base --is-ancestor rp4pro-boot23u3 HEAD || { echo "FAIL: branch is not 23u2 + 2 (or contains 23u3)"; exit 1; }
	FL=$(git -C $K diff --name-only rp4pro-boot23u2 HEAD | LC_ALL=C sort | tr '\n' ' ')
	test "$FL" = "arch/arm64/configs/rp4pro_$V.config $DRV " || { echo "FAIL: 23u2..$V touches: $FL"; exit 1; }
	echo "rp4pro-boot$V = rp4pro-boot23u2 ($(git -C $K rev-parse --short=9 rp4pro-boot23u2)) + 2 commits, not on 23u3; files: $FL($(git -C $K diff --stat rp4pro-boot23u2 HEAD | tail -1 | sed 's/^ *//'))"
	test "$(git -C $K show rp4pro-boot23u2:arch/arm64/configs/rp4pro_23u2.config | grep '^CONFIG_CMDLINE=' | sed "s/rp4pro=firstboot23u2 /rp4pro=firstboot$V /")" = "$(grep '^CONFIG_CMDLINE=' $K/arch/arm64/configs/rp4pro_$V.config)" \
		&& test "$(grep -c '^CONFIG_' $K/arch/arm64/configs/rp4pro_$V.config)" = 1 && ! grep '^CONFIG_' $K/arch/arm64/configs/rp4pro_$V.config | grep -q vmargin \
		&& echo "rp4pro_$V.config: only CONFIG_CMDLINE, = 23u2's with the marker firstboot$V, no vmargin" || { echo "FAIL: rp4pro_$V.config differs from 23u2's by more than the marker"; exit 1; }
	git -C $K show rp4pro-boot23u2:$DRV | cmp - /Volumes/rp4build/wt-boot21v/$DRV && echo "23u2's MCUPM driver = 21v's (the tested one); $V adds only the vmargin commit to it" || { echo "FAIL: 23u2 driver != 21v"; exit 1; }
	git -C $K diff --quiet rp4pro-boot23u2 HEAD -- arch/arm64/boot/dts && git -C $K diff --quiet rp4pro-boot23u2 rp4pro-boot23u3 -- arch/arm64/boot/dts \
		&& echo "no DT source change: 23u2 = 23u3 = $V under arch/arm64/boot/dts" || { echo "FAIL: DT sources differ"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/$V
	test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot23u2..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 2 commits (patch-id)"
	sh $P/tools/stress/vmargin-ut.sh $K/$DRV || { echo "FAIL: vmargin unit test"; exit 1; }
fi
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
gzip -dc Image-$V.gz | cmp - $O/arch/arm64/boot/Image && echo "packed kernel = obj-$OV Image"
gzip -dc $O/usr/initramfs_inc_data | cmp - initramfs-$V.cpio && echo "embedded cpio = initramfs-$V.cpio ($(stat -c %s initramfs-$V.cpio) B raw, $(gzip -9 -n -c initramfs-$V.cpio | wc -c) B gz)"
X=$(mktemp -d); trap 'rm -rf $X' EXIT
(cd $X && mkdir cpio && cd cpio && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-$V.cpio)
find $X/cpio -name '*.ko' | grep . && { echo "FAIL: .ko in the embedded cpio"; exit 1; }
test -e $X/cpio/lib/modules -o -e $X/cpio/lib/firmware -o -e $X/cpio/lib/ufs-ro && { echo "FAIL: modules/firmware dir in the embedded cpio"; exit 1; }
echo "embedded cpio minimal: $(find $X/cpio -type f | wc -l) files, no modules/firmware: $(cd $X/cpio && find . -type f | sort | tr '\n' ' ')"
I=$P/kernel/rp4pro-boot/initramfs
cmp $X/cpio/init $R/initramfs-src/init.$INIT.$V || { echo "FAIL: /init"; exit 1; }
test "$(diff $I/init.$INIT $X/cpio/init | grep -c '^>')" = 2 || { echo "FAIL: /init differs from init.$INIT by more than VARIANT"; exit 1; }
for p in "bin/usbnet $I/usbnet.v17" "bin/netroot $I/netroot.v6" "bin/netroot-switch $I/netroot-switch" "bin/rp4-fetch-mods $I/rp4-fetch-mods" \
	"bin/rp4-ufs-ro $I/rp4-ufs-ro.v6" "bin/rp4-pstore-check $I/rp4-pstore-check" "bin/ufs-ro.sh $P/kernel/ufs/ufs-ro.sh"; do
	set -- $p; cmp $X/cpio/$1 $2 || { echo "FAIL: /$1 differs from $2"; exit 1; }
done
echo "/init = init.$INIT + VARIANT=$V; usbnet, netroot.v6, netroot-switch, rp4-fetch-mods, rp4-ufs-ro.v6, rp4-pstore-check, ufs-ro.sh byte-identical to the repo"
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
if [ $VM = 1 ]; then
	echo "MCUPM driver source = 21v's + the vmargin commit (checked above; Image carries the 21v diagnostics strings)"
else
cmp $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c \
	&& echo "MCUPM driver source = 21v's (fast-switch fix + diagnostics; Image carries the diagnostics strings)" || { echo "FAIL: driver differs from 21v"; exit 1; }
fi
strings $O/arch/arm64/boot/Image | grep -o 'rdinit=/init[^"]*firstboot[^ ]*' | head -1
if [ $SD = 1 ]; then
	cmp $X/cpio/bin/rp4-sdboot $I/rp4-sdboot || { echo "FAIL: /bin/rp4-sdboot differs from the repo"; exit 1; }
	cmp $X/cpio/bin/rp4-sdmap initramfs-src/rp4-sdmap.$V && test "$(od -An -tx1 -j18 -N2 $X/cpio/bin/rp4-sdmap | tr -d ' ')" = b700 \
		&& ! readelf -l $X/cpio/bin/rp4-sdmap | grep -q INTERP && echo "rp4-sdboot = repo; rp4-sdmap: aarch64, static, = initramfs-src/rp4-sdmap.$V ($(stat -c %s $X/cpio/bin/rp4-sdmap) B)" \
		|| { echo "FAIL: rp4-sdmap"; exit 1; }
	test -d $X/cpio/sdroot || { echo "FAIL: no /sdroot in the cpio"; exit 1; }
	for o in EXFAT_FS BLK_DEV_LOOP SQUASHFS SQUASHFS_XZ OVERLAY_FS EXT4_FS JBD2 MMC_MTK MMC_BLOCK KEYBOARD_MTK_KPD BLK_DEV_WRITE_MOUNTED; do
		grep -q "^CONFIG_$o=y" $O/.config || { echo "FAIL: CONFIG_$o not =y"; exit 1; }
	done
	echo "SD boot path built in: EXFAT_FS BLK_DEV_LOOP SQUASHFS(+XZ) OVERLAY_FS EXT4_FS JBD2 MMC_MTK MMC_BLOCK KEYBOARD_MTK_KPD BLK_DEV_WRITE_MOUNTED"
	D=$(diff $R/obj-23/.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)" \
		&& echo ".config = obj-23's except CONFIG_CMDLINE (marker) + CONFIG_INITRAMFS_SOURCE" || { echo "FAIL: .config diff vs obj-23: $D"; exit 1; }
	test "$(strings $O/arch/arm64/boot/Image | grep 'rp4pro=firstboot23s ' | head -1 | sed 's/firstboot23s /firstboot23 /')" = "$(strings $R/obj-23/arch/arm64/boot/Image | grep 'rp4pro=firstboot23 ' | head -1)" \
		&& echo "Image cmdline = image 23's with only the marker changed" || { echo "FAIL: cmdline differs from 23 beyond the marker"; exit 1; }
fi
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
cmp $X/t/lib/firmware/aw87390_acf.bin $R/fw-$TV/lib/firmware/aw87390_acf.bin || { echo "FAIL: aw87390_acf.bin != fw-$TV"; exit 1; }; echo "aw87390_acf.bin sha256 $(sha256sum $X/t/lib/firmware/aw87390_acf.bin | cut -c1-16)"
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
if [ $SLEEP = 1 ]; then
	test "$(grep -c 'linux,s2idle-state' $DTS)" = 6 || { echo "FAIL: linux,s2idle-state count $(grep -c 'linux,s2idle-state' $DTS) != 6"; exit 1; }
	test "$(grep -c 'linux,cpuidle-default-off' $DTS)" = 6 || { echo "FAIL: linux,cpuidle-default-off count != 6"; exit 1; }
	test "$(grep -c '"arm,idle-state"' $DTS)" = 6 || { echo "FAIL: arm,idle-state count != 6"; exit 1; }
	echo "embedded dtb: 6 idle states arm,idle-state + linux,cpuidle-default-off + linux,s2idle-state"
	ST=$(awk '/sys_timer@10017000 \{/{f=1} f{print} f&&/\};/{exit}' $DTS)
	echo "$ST" | grep -q 'mediatek,mt6765-timer' || { echo "FAIL: sys_timer lacks mediatek,mt6765-timer"; echo "$ST"; exit 1; }
	echo "$ST" | grep -q 'status = "disabled"' && { echo "FAIL: sys_timer disabled"; exit 1; }
	grep -q 'rp4-clk13m' $DTS && grep -q 'clock-frequency = <0xc65d40>' $DTS || { echo "FAIL: 13 MHz rp4-clk13m fixed clock missing"; exit 1; }
	echo "embedded dtb: sys_timer@10017000 = SYST broadcast (mt6765-timer compatible, 13 MHz rp4-clk13m)"
	tr '\0' '\n' < $BI | grep -q '^mtk_wdt.parm=sleep_guard:' || { echo "FAIL: mtk_wdt.sleep_guard param missing"; exit 1; }
	grep -q 'sleep_guard' $K/drivers/watchdog/mtk_wdt.c && grep -q 'linux,s2idle-state' $K/drivers/cpuidle/cpuidle-psci.c || { echo "FAIL: sleep sources missing"; exit 1; }
	strings $O/vmlinux | grep -q 'linux,s2idle-state' || { echo "FAIL: vmlinux lacks the s2idle-state property name"; exit 1; }
	grep -q '^CONFIG_MTK_TIMER=y' $O/.config && grep -q '^CONFIG_ARM_PSCI_CPUIDLE=y' $O/.config && grep -q '^CONFIG_PM_DEBUG=y' $O/.config && grep -q '^CONFIG_SUSPEND=y' $O/.config \
		|| { echo "FAIL: sleep config (MTK_TIMER, ARM_PSCI_CPUIDLE, PM_DEBUG, SUSPEND)"; exit 1; }
	strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot$V " | grep -q 'mem_sleep_default=s2idle ' || { echo "FAIL: cmdline lacks mem_sleep_default=s2idle"; exit 1; }
	echo "sleep: mtk_wdt.sleep_guard param, cpuidle-psci s2idle-state hook, MTK_TIMER/ARM_PSCI_CPUIDLE/PM_DEBUG/SUSPEND =y, mem_sleep_default=s2idle"
fi
if [ $FIX = 1 ]; then
	# FINDINGS U1/U2: i2c-mt65xx asks for an optional "vbus" bus regulator and the regulator core searches every
	# descendant of the bus node for vbus-supply; 23u's tcpc vbus-supply kept i2c5 (and the MT6360 behind it) deferred.
	python3 -I - "$DTS" <<'PY'
import re, sys
path = []; sup = []; ph = {}; name = {}
for line in open(sys.argv[1]):
    s = line.strip()
    m = re.match(r'^(\S+)\s*\{$', s)
    if m:
        path.append(m.group(1)); continue
    if s == '};':
        path.pop(); continue
    p = '/' + '/'.join(path[1:])
    m = re.match(r'^(\S+-supply) = <(0x[0-9a-f]+)>;$', s)
    if m:
        sup.append((p, m.group(1), int(m.group(2), 16)))
    m = re.match(r'^phandle = <(0x[0-9a-f]+)>;$', s)
    if m:
        ph[int(m.group(1), 16)] = p
    m = re.match(r'^regulator-name = "(.*)";$', s)
    if m:
        name[p] = m.group(1)
bus = [x for x in sup if re.search(r'/i2c[^/]*/', x[0])]
print('embedded dtb: %d *-supply properties, %d of them below an i2c bus node:' % (len(sup), len(bus)))
for p, n, h in bus:
    print('  %s %s -> %s (%s)' % (p, n, ph.get(h), name.get(ph.get(h))))
bad = [x for x in sup if x[1] == 'vbus-supply']
if bad:
    sys.exit('FAIL: vbus-supply present: %r' % bad)
print('no "vbus-supply" property anywhere in the embedded dtb (so none below i2c5@11f00000 or any other i2c bus)')
if not any(p.lower().startswith('/i2c5@11f00000/') for p, n, h in bus):
    sys.exit('FAIL: no supply below i2c5@11f00000 (tcpc otg-vbus-supply expected)')
t = [x for x in sup if x[0].lower() == '/i2c5@11f00000/pmic@34/tcpc']
if len(t) != 1 or t[0][1] != 'otg-vbus-supply':
    sys.exit('FAIL: tcpc supplies: %r' % t)
tgt = ph.get(t[0][2])
if tgt is None or tgt.lower() != '/i2c5@11f00000/pmic@34/charger/usb-otg-vbus-regulator' or name.get(tgt) != 'usb-otg-vbus':
    sys.exit('FAIL: tcpc otg-vbus-supply -> %r (%r)' % (tgt, name.get(tgt)))
print('tcpc: otg-vbus-supply = <0x%x> -> %s, regulator-name "%s"' % (t[0][2], tgt, name[tgt]))
PY
	KO=$(find $X/t -name tcpci_mt6360.ko)
	strings -a $KO | grep -qx 'otg-vbus' || { echo "FAIL: tcpci_mt6360.ko lacks the otg-vbus supply id"; exit 1; }
	strings -a $KO | grep -qx 'vbus' && { echo "FAIL: tcpci_mt6360.ko still has a bare vbus id"; exit 1; }
	strings -a $R/modstage-23u/lib/modules/$(cat rel-23u.txt)/kernel/drivers/usb/typec/tcpm/tcpci_mt6360.ko | grep -qx 'vbus' \
		&& echo "control: image 23u's tcpci_mt6360.ko does have the bare vbus id (the check tells the two apart)" || echo "note: 23u control module not available or without a bare vbus string"
	echo "tcpci_mt6360.ko (tarball): supply id strings: $(strings -a $KO | grep -i 'vbus' | grep -v 'VBUS source' | tr '\n' '|')"
	grep -q 'devm_regulator_get_optional(&pdev->dev, "otg-vbus")' $K/drivers/usb/typec/tcpm/tcpci_mt6360.c && ! grep -q 'regulator_get[a-z_]*(&pdev->dev, "vbus")' $K/drivers/usb/typec/tcpm/tcpci_mt6360.c \
		&& grep -q 'otg-vbus-supply = <&otg_vbus>;' $K/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-usbc.dtsi || { echo "FAIL: source does not carry the rename"; exit 1; }
	grep -q '^CONFIG_I2C_MT65XX=y' $O/.config && grep -q 'devm_regulator_get_optional(&pdev->dev, "vbus")' $K/drivers/i2c/busses/i2c-mt65xx.c \
		&& echo "fix: source has the otg-vbus lookup + property; i2c-mt65xx (built in) still asks for its optional vbus bus regulator, now -ENODEV as on image 23" \
		|| { echo "FAIL: i2c-mt65xx not built in or its vbus lookup moved"; exit 1; }
fi
if [ $ALERT = 1 ]; then
	# FINDINGS U4/U5: tcpci_init() wants the power-status alert (controls_vbus) but only stores its mask; the glue driver
	# wrote ALERT_MASK 0x007d (no TCPC_ALERT_POWER_STATUS), so TCPM got no VBUS event as a source.  23u3 writes 0x007f.
	mkdir $X/cpio2 && (cd $X/cpio2 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-23u2.cpio)
	DC=$(diff -rq $X/cpio2 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio2/init and $X/cpio/init differ;" && test "$(diff $X/cpio2/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio2/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(23u[23]|24|25)' \
		&& echo "embedded cpio = image 23u2's except /init's two VARIANT lines (23u2 -> $V)" || { echo "FAIL: cpio differs from 23u2's: $DC"; exit 1; }
	KO=$(find $X/t -name tcpci_mt6360.ko)
	KO2=$R/modstage-23u2/lib/modules/$(cat rel-23u2.txt)/kernel/drivers/usb/typec/tcpm/tcpci_mt6360.ko
	cmp $KO $R/modstage-$V/lib/modules/$REL/kernel/drivers/usb/typec/tcpm/tcpci_mt6360.ko || { echo "FAIL: tarball tcpci_mt6360.ko != modstage-$V"; exit 1; }
	strings -a $KO | grep -qx 'alert mask 0x%04x (power status on)' || { echo "FAIL: tcpci_mt6360.ko lacks the alert mask log string"; exit 1; }
	python3 -I - "$KO" "$KO2" <<'PYALERT'
import re, subprocess, sys
def mask_write(ko):
    d = subprocess.run(['objdump', '-d', '--no-show-raw-insn', ko], capture_output=True, text=True, check=True).stdout
    m = re.search(r'<mt6360_tcpc_probe>:\n(.*?)\n\n', d + '\n\n', re.S)
    if not m:
        sys.exit('FAIL: no mt6360_tcpc_probe in %s' % ko)
    ins = [l.split('\t', 1)[1].strip() for l in m.group(1).split('\n') if '\t' in l]
    calls = [i for i, l in enumerate(ins) if re.match(r'bl\s+\S+ <regmap_raw_write>', l)]
    if len(calls) != 1:
        sys.exit('FAIL: %d regmap_raw_write calls in mt6360_tcpc_probe of %s' % (len(calls), ko))
    win = ins[max(0, calls[0] - 8):calls[0]]
    # mt6360_tcpc_write16(regmap, TCPC_ALERT_MASK, v): w1 = 0x12 (register), x3 = 2 (bytes), v in a w register stored to the stack
    if not any(re.match(r'mov\s+w1, #0x12\b', l) for l in win) or not any(re.match(r'mov\s+x3, #0x2\b', l) for l in win):
        sys.exit('FAIL: the regmap_raw_write in mt6360_tcpc_probe is not a 2-byte write to 0x12: %r' % win)
    vals = []
    for l in win:
        v = re.match(r'mov\s+(w\d+), #(0x[0-9a-f]+)', l)
        if v and v.group(1) != 'w1' and any(re.match(r'strh\s+%s, \[sp' % v.group(1), x) for x in win):
            vals.append(int(v.group(2), 16))
    if len(vals) != 1:
        sys.exit('FAIL: mask constant not found: %r' % win)
    allc = set(int(x, 16) for l in ins for x in re.findall(r'mov\s+[wx]\d+, #(0x[0-9a-f]+)', l))
    return vals[0], allc
new, cn = mask_write(sys.argv[1])
old, co = mask_write(sys.argv[2])
print('tcpci_mt6360.ko mt6360_tcpc_probe: regmap_raw_write(reg 0x12 TCPC_ALERT_MASK, 2 bytes) value 0x%04x; image 23u2 module (control): 0x%04x' % (new, old))
if new != 0x7f or 0x7d in cn:
    sys.exit('FAIL: 23u3 module does not write ALERT_MASK 0x007f')
if old != 0x7d or 0x7f in co:
    sys.exit('FAIL: control: the 23u2 module does not write 0x007d (the check cannot tell the two apart)')
if new ^ old != 0x02:
    sys.exit('FAIL: the two masks do not differ by TCPC_ALERT_POWER_STATUS (bit 1) only')
print("ALERT_MASK 0x007f = 23u2's 0x007d + bit 1 (TCPC_ALERT_POWER_STATUS); no 0x7d constant left in the probe function")
PYALERT
	strings -a $KO2 | grep -q 'alert mask' && { echo "FAIL: control: the 23u2 module has the alert mask string"; exit 1; }
	S6=$K/drivers/usb/typec/tcpm/tcpci_mt6360.c
	grep -q '^				 TCPC_ALERT_POWER_STATUS)$' $S6 && grep -A1 'mt6360_tcpc_write16(mti->tdata.regmap, TCPC_ALERT_MASK,$' $S6 | grep -q 'MT6360_ALERT_MASK);' \
		|| { echo "FAIL: source does not carry the alert mask fix"; exit 1; }
	T=$K/drivers/usb/typec/tcpm; T23=/Volumes/rp4build/wt-boot23/drivers/usb/typec/tcpm
	grep -q 'tcpci->controls_vbus = true;' $T/tcpci.c && grep -q 'reg |= TCPC_ALERT_POWER_STATUS;' $T/tcpci.c && grep -q 'tcpci->alert_mask = reg;' $T/tcpci.c \
		&& cmp -s $T/tcpci.c $T23/tcpci.c && cmp -s $T/tcpm.c $T23/tcpm.c \
		&& grep -q '^CONFIG_TYPEC_TCPCI=y' $O/.config && grep -q '^CONFIG_TYPEC_TCPM=y' $O/.config \
		&& echo "fix: source has MT6360_ALERT_MASK with TCPC_ALERT_POWER_STATUS; tcpci.c (controls_vbus, alert_mask only stored) and tcpm.c (both built in) = image 23's, untouched" \
		|| { echo "FAIL: tcpci.c/tcpm.c changed, not built in, or no longer match the fix's assumptions"; exit 1; }
	# Gadget loss after a host session (run23u2/10-back-to-mac.txt): mtu3_dev_on_off() clears softconnect (chopin), so
	# mtu3_stop() dropped the gadget's pullup request and mtu3_start() came back without it.  23u3 sets it again.
	M=$K/drivers/usb/mtu3
	grep -q '^	mtu->softconnect = is_on;$' $M/mtu3_core.c && test "$(grep -c '^		mtu->softconnect = 1;$' $M/mtu3_core.c)" = 1 \
		&& sed -n '/^void mtu3_stop/,/^}/p' $M/mtu3_core.c | grep -q '^		mtu->softconnect = 1;$' \
		&& sed -n '/^void mtu3_start/,/^}/p' $M/mtu3_core.c | grep -A1 '^	if (mtu->softconnect)$' | grep -q 'mtu3_dev_on_off(mtu, 1);' \
		|| { echo "FAIL: mtu3_core.c does not carry the pullup fix (or mtu3_dev_on_off/mtu3_start changed)"; exit 1; }
	MF="drivers/usb/mtu3/mtu3_core.c "; [ $HOSTREG = 1 ] && MF="drivers/usb/mtu3/mtu3.h drivers/usb/mtu3/mtu3_core.c drivers/usb/mtu3/mtu3_dr.c drivers/usb/mtu3/mtu3_dr.h drivers/usb/mtu3/mtu3_host.c "
	test "$(git -C $K diff --name-only rp4pro-boot23u HEAD -- drivers/usb/mtu3 | LC_ALL=C sort | tr '\n' ' ')" = "$MF" || { echo "FAIL: mtu3 files changed since 23u"; exit 1; }
	[ $HOSTREG = 1 ] && { git -C $K diff --quiet rp4pro-boot24 HEAD -- drivers/usb/mtu3/mtu3_core.c drivers/usb/host drivers/usb/core drivers/usb/typec drivers/usb/roles drivers/phy || { echo "FAIL: mtu3_core.c / xhci / usb core / typec / phy changed since 24"; exit 1; }; }
	grep -q '^CONFIG_USB_MTU3=y' $O/.config && grep -q '^CONFIG_USB_MTU3_DUAL_ROLE=y' $O/.config || { echo "FAIL: mtu3 not built in / not dual role"; exit 1; }
	objdump -d --no-show-raw-insn --disassemble=mtu3_stop $O/vmlinux > $X/stop-vmlinux.txt
	objdump -d --no-show-raw-insn --disassemble=mtu3_stop $O/drivers/usb/mtu3/mtu3_core.o > $X/stop-obj.txt
	objdump -d --no-show-raw-insn --disassemble=mtu3_stop $R/ctl-23u2-mtu3_core.o > $X/stop-ctl.txt
	python3 -I - $X/stop-vmlinux.txt $X/stop-obj.txt $X/stop-ctl.txt <<'PYSTOP'
import re, sys
def look(path):
    ins = [l.split('\t', 1)[1].strip() for l in open(path) if re.match(r'\s*[0-9a-f]+:\t', l)]
    if not ins or not any('mtu3_dev_on_off' in l for l in ins):
        sys.exit('FAIL: no mtu3_stop with a mtu3_dev_on_off call in %s' % path)
    # softconnect is tested with tbnz/tbz wN, #B; the fix sets the same bit again: orr wN, wN, #(1 << B)
    bits = set(int(m.group(1)) for l in ins for m in [re.match(r'tbn?z\s+w\d+, #(\d+),', l)] if m)
    if len(bits) != 1:
        sys.exit('FAIL: softconnect test not found in %s: %r' % (path, ins))
    b = bits.pop()
    i = max(i for i, l in enumerate(ins) if 'mtu3_dev_on_off' in l)
    after = ins[i + 1:i + 8]
    sets = any(re.match(r'orr\s+w\d+, w\d+, #0x%x\b' % (1 << b), l) for l in after) and any(re.match(r'strb\s', l) for l in after)
    return b, len(ins), sets
v = look(sys.argv[1]); o = look(sys.argv[2]); c = look(sys.argv[3])
print('mtu3_stop: softconnect = bit %d; set again after mtu3_dev_on_off(): vmlinux %s (%d insns), mtu3_core.o %s (%d), 23u2 control object %s (%d)'
      % (v[0], v[2], v[1], o[2], o[1], c[2], c[1]))
if not v[2] or not o[2]:
    sys.exit('FAIL: the built mtu3_stop does not restore softconnect')
if c[2]:
    sys.exit('FAIL: control: the 23u2 object already restores softconnect (the check cannot tell the two apart)')
PYSTOP
	echo "fix: mtu3_stop() (built in) keeps the gadget's pullup request across the host role; mtu3_dev_on_off()/mtu3_start() as in 23u2"
fi
if [ $HOSTREG = 1 ]; then
	# FINDINGS U17: image 24's role work took port0 away from the xHC (IDDIG, PHY mode, U2 port PDN/DIS + HOST_SEL) while
	# the hub driver was still tearing the unplugged device down; the Configure Endpoint command never completed and the
	# HCD was dead for the rest of the boot.  25 unregisters the xHCI platform device first and registers it per host session.
	M=$K/drivers/usb/mtu3
	sed -n '/^	case USB_ROLE_DEVICE:$/,/^		break;$/p' $M/mtu3_dr.c | grep -v '^		[/ ]\*' > $X/case-dev.txt
	sed -n '/^	case USB_ROLE_HOST:$/,/^		break;$/p' $M/mtu3_dr.c | grep -v '^		[/ ]\*' > $X/case-host.txt
	test "$(sed -n 2p $X/case-dev.txt)" = "		if (otg_sx->host_session)" && test "$(sed -n 3p $X/case-dev.txt)" = "			ssusb_host_unregister(ssusb);" \
		&& test "$(sed -n 4p $X/case-dev.txt)" = "		ssusb_set_force_mode(ssusb, MTU3_DR_FORCE_DEVICE);" && test "$(grep -c 'ssusb_host_' $X/case-dev.txt)" = 1 \
		&& test "$(tail -n 2 $X/case-host.txt | head -n 1)" = "		ssusb_host_register(ssusb);" && test "$(grep -c 'ssusb_host_' $X/case-host.txt)" = 1 \
		&& test "$(tail -n 3 $X/case-host.txt | head -n 1)" = "		otg_sx->host_session = true;" \
		&& test "$(grep -n 'switch_port_to_host(ssusb);' $X/case-host.txt | cut -d: -f1)" -lt "$(grep -n 'ssusb_host_register(ssusb);' $X/case-host.txt | cut -d: -f1)" \
		&& echo "source: ssusb_mode_sw_work(): device case starts with ssusb_host_unregister() (if a host session was entered), host case ends with host_session = true + ssusb_host_register() (after switch_port_to_host())" \
		|| { echo "FAIL: mtu3_dr.c role cases do not carry the fix"; cat $X/case-dev.txt $X/case-host.txt; exit 1; }
	test "$(grep -c 'host_session' $M/mtu3_dr.c)" = 4 && test "$(grep -c 'host_session = true;' $M/mtu3_dr.c)" = 2 \
		&& sed -n '/^int ssusb_otg_switch_init/,/^}/p' $M/mtu3_dr.c | grep -A2 'otg_sx->host_session = !(otg_sx->role_sw_used &&$' | tr -d '\n\t' | grep -q 'usb_get_role_switch_default_mode(ssusb->dev) ==USB_DR_MODE_PERIPHERAL);' \
		&& sed -n '/^static void ssusb_mode_sw_work/,/^	dev_info/p' $M/mtu3_dr.c | grep -A1 'if (desired_role == USB_ROLE_HOST)$' | grep -q 'otg_sx->host_session = true;' \
		&& echo "source: host_session starts false only for a role switch resting in the device role (the probe-time host survives the boot-time switch, as on 24), true once host is entered or asked for" \
		|| { echo "FAIL: host_session handling in mtu3_dr.c"; exit 1; }
	grep -q '^static bool host_unregister = true;$' $M/mtu3_host.c && grep -q '^module_param(host_unregister, bool, 0644);$' $M/mtu3_host.c \
		&& sed -n '/^void ssusb_host_unregister/,/^}/p' $M/mtu3_host.c | grep -q 'of_platform_depopulate(dev);' \
		&& sed -n '/^int ssusb_host_register/,/^}/p' $M/mtu3_host.c | grep -q 'of_platform_populate(dev->of_node, NULL, NULL, dev);' \
		&& test "$(sed -n '/^int ssusb_host_init/,/^}/p' $M/mtu3_host.c)" = "$(git -C $K show rp4pro-boot24:drivers/usb/mtu3/mtu3_host.c | sed -n '/^int ssusb_host_init/,/^}/p')" \
		|| { echo "FAIL: mtu3_host.c does not carry the fix (or ssusb_host_init changed)"; exit 1; }
	# the objects of this build against the objects of the 24 build (saved before obj-23u was rebuilt)
	for f in ctl-24-mtu3_dr.o ctl-24-mtu3_host.o ctl-24.config ctl-24-board.dtb ctl-24-modules.builtin.modinfo Image-24.gz initramfs-24.cpio; do
		test -s $R/$f || { echo "FAIL: control file $f missing"; exit 1; }
	done
	test "$(nm $O/drivers/usb/mtu3/mtu3_dr.o | grep -E ' U ssusb_host_(un)?register$' | wc -l)" = 2 \
		&& test "$(nm $O/drivers/usb/mtu3/mtu3_host.o | grep -E ' T ssusb_host_(un)?register$' | wc -l)" = 2 \
		&& nm $O/drivers/usb/mtu3/mtu3_host.o | grep -q ' U of_platform_depopulate$' \
		|| { echo "FAIL: mtu3_dr.o / mtu3_host.o of this build lack the register/unregister symbols"; exit 1; }
	nm $R/ctl-24-mtu3_dr.o $R/ctl-24-mtu3_host.o | grep -E 'ssusb_host_(un)?register|host_unregister' \
		&& { echo "FAIL: control: the 24 objects already have the symbols"; exit 1; }
	NR=$(objdump -dr $O/drivers/usb/mtu3/mtu3_dr.o | grep -c 'R_AARCH64_CALL26.*usb_get_role_switch_default_mode' || true)
	NR24=$(objdump -dr $R/ctl-24-mtu3_dr.o | grep -c 'R_AARCH64_CALL26.*usb_get_role_switch_default_mode' || true)
	test "$NR" = $((NR24 + 1)) && test "$NR24" -ge 1 || { echo "FAIL: mtu3_dr.o calls usb_get_role_switch_default_mode $NR times, 24's $NR24 (want one more: host_session)"; exit 1; }
	nm $R/ctl-24-mtu3_dr.o | grep -q ' t ssusb_mode_sw_work$' && nm $R/ctl-24-mtu3_host.o | grep -q ' T ssusb_host_init$' || { echo "FAIL: control objects are not mtu3_dr.o / mtu3_host.o"; exit 1; }
	echo "objects: mtu3_dr.o calls ssusb_host_register/unregister and asks the role switch's default mode $NR times (24: $NR24), mtu3_host.o defines them; the 24 build's objects (ctl-24-mtu3_dr.o, ctl-24-mtu3_host.o): none"
	for f in ssusb_mode_sw_work ssusb_host_register ssusb_host_unregister ssusb_host_init; do
		objdump -d --no-show-raw-insn --disassemble=$f $O/vmlinux > $X/dis-$f.txt
	done
	nm $O/vmlinux > $X/nm.txt
	python3 -I - $X $O/vmlinux <<'PYHOST'
import re, subprocess, sys
X, v = sys.argv[1], sys.argv[2]
def load(fn):
    ins = []
    for l in open('%s/dis-%s.txt' % (X, fn)):
        m = re.match(r'\s*([0-9a-f]+):\t(.*)$', l)
        if m:
            ins.append((int(m.group(1), 16), ' '.join(m.group(2).split('//')[0].split())))
    if not ins:
        sys.exit('FAIL: no %s in vmlinux' % fn)
    return ins
def call(t):
    m = re.match(r'bl [0-9a-f]+ <([^>+]+)>$', t)
    return m.group(1) if m else None
def calls(fn):
    return [call(t) for a, t in load(fn) if call(t)]
ins = load('ssusb_mode_sw_work')
at = {a: i for i, (a, t) in enumerate(ins)}
def ubr(t):          # unconditional branch inside the function -> target address
    m = re.match(r'b ([0-9a-f]+) <ssusb_mode_sw_work\+', t)
    return int(m.group(1), 16) if m else None
def cbr(t):          # conditional branch -> target address
    m = re.match(r'(?:b\.\w+|cbn?z \w+,|tbn?z \w+, #\d+,) ([0-9a-f]+) <ssusb_mode_sw_work\+', t)
    return int(m.group(1), 16) if m else None
def walk(i, stop):   # forward from instruction i, following unconditional branches, not taking conditional ones
    seen = []
    while True:
        a, t = ins[i]
        if t == 'ret':
            sys.exit('FAIL: reached ret before %s: %r' % (stop, seen))
        c = call(t)
        if c:
            seen.append(c)
            if c == stop:
                return seen, i
        i = at[ubr(t)] if ubr(t) is not None else i + 1
def back(i):         # previous call in straight-line code before instruction i (no branch may intervene)
    i -= 1
    while not call(ins[i][1]):
        if ubr(ins[i][1]) is not None or cbr(ins[i][1]) is not None or ins[i][1] == 'ret':
            return None, i
        i -= 1
    return call(ins[i][1]), i
U = [i for i, (a, t) in enumerate(ins) if call(t) == 'ssusb_host_unregister']
R = [i for i, (a, t) in enumerate(ins) if call(t) == 'ssusb_host_register']
if len(U) != 1 or len(R) != 1:
    sys.exit('FAIL: ssusb_mode_sw_work does not call unregister and register exactly once')
U, R = U[0], R[0]
# device branch: after the unregister the first call is ssusb_set_force_mode(DEVICE), then the port switch, mtu3_start()
dev, e = walk(U + 1, 'mtu3_start')
if dev[0] != 'ssusb_set_force_mode' or 'ssusb_check_clocks' not in dev or 'readl' not in dev or 'ssusb_host_register' in dev:
    sys.exit('FAIL: device branch after the unregister: %r' % dev)
# the unregister is conditional on one byte (host_session); the test sits between __pm_runtime_resume and ssusb_set_force_mode
blk = U
while blk > 0 and not call(ins[blk - 1][1]) and ubr(ins[blk - 1][1]) is None and cbr(ins[blk - 1][1]) is None and ins[blk - 1][1] != 'ret':
    blk -= 1
tests = [i for i, (a, t) in enumerate(ins) if re.match(r'tbnz w\d+, #0,', t) and cbr(t) is not None and ins[blk][0] <= cbr(t) <= ins[U][0]]
if len(tests) != 1:
    sys.exit('FAIL: no single "tbnz wN, #0" branch into the unregister block (%d found)' % len(tests))
C = tests[0]
m = re.match(r'ldrb (w\d+), \[(x\d+), #(\d+)\]$', ins[C - 1][1])
if not m or not ins[C][1].startswith('tbnz %s, #0,' % m.group(1)):
    sys.exit('FAIL: the branch into the unregister block does not test a byte loaded just before it: %r %r' % (ins[C - 1], ins[C]))
flag = (m.group(2), m.group(3))
nxt, j = walk(C + 1, 'ssusb_set_force_mode')
if nxt != ['ssusb_set_force_mode'] or walk(j, 'mtu3_start')[1] != e:
    sys.exit('FAIL: the not-taken path of the host_session test does not go straight to the device switch: %r' % nxt)
prev = [back(C - 1)[0]]
for i, (a, t) in enumerate(ins):          # every branch that joins between the runtime-PM call and the test
    tgt = ubr(t) if ubr(t) is not None else cbr(t)
    if tgt is not None and back(C - 1)[1] < at[tgt] <= C and i != C:
        prev.append(back(i)[0])
if any(p != '__pm_runtime_resume' for p in prev):
    sys.exit('FAIL: calls before the host_session test: %r' % prev)
print('vmlinux ssusb_mode_sw_work, device branch: __pm_runtime_resume (%d entries), test of byte [%s, #%s] (host_session), ssusb_host_unregister, %s'
      % (len(prev), flag[0], flag[1], ', '.join(dev)))
# host branch: mtu3_stop(), the port switch, host_session = 1, the register, then the runtime-PM put
st = [i for i in range(R) if call(ins[i][1]) == 'mtu3_stop']
if len(st) != 1:
    sys.exit('FAIL: mtu3_stop calls before the register: %d' % len(st))
host, r2 = walk(st[0], 'ssusb_host_register')
pc, pi = back(R)
stores = [ins[i][1] for i in range(pi + 1, R) if re.match(r'strb w\d+, \[%s, #%s\]$' % flag, ins[i][1])]
if r2 != R or 'ssusb_check_clocks' not in host or 'readl' not in host or 'ssusb_host_unregister' in host or pc != 'ssusb_set_vbus' or len(stores) != 1 \
   or walk(R + 1, '__pm_runtime_idle')[0] != ['__pm_runtime_idle']:
    sys.exit('FAIL: host branch: %r, before the register %r, stores %r' % (host, pc, stores))
print('vmlinux ssusb_mode_sw_work, host branch: %s (after "%s" = host_session set), __pm_runtime_idle' % (', '.join(host), stores[0]))
if 'of_platform_depopulate' not in calls('ssusb_host_unregister') or 'of_platform_populate' not in calls('ssusb_host_register'):
    sys.exit('FAIL: ssusb_host_unregister/register do not call of_platform_depopulate/populate')
i = calls('ssusb_host_init')
if 'usb_get_role_switch_default_mode' in i or 'of_platform_populate' not in i or 'ssusb_host_register' in i:
    sys.exit('FAIL: ssusb_host_init: %r' % i)
print('vmlinux: ssusb_host_unregister -> of_platform_depopulate, ssusb_host_register -> of_platform_populate, ssusb_host_init -> of_platform_populate unconditionally (host registered at probe, as on 24)')
syms = {}
for l in open(X + '/nm.txt'):
    f = l.split()
    if len(f) == 3 and f[2] in ('host_unregister', 'phy_host_mode'):
        syms.setdefault(f[2], []).append((int(f[0], 16), f[1]))
if sorted(syms) != ['host_unregister', 'phy_host_mode'] or any(len(x) != 1 for x in syms.values()):
    sys.exit('FAIL: parameter symbols in vmlinux: %r' % syms)
def byte(addr):
    o = subprocess.run(['objdump', '-s', '--start-address=0x%x' % addr, '--stop-address=0x%x' % (addr + 1), v],
                       capture_output=True, text=True, check=True).stdout
    m = re.search(r'^ %x ([0-9a-f]{2})' % addr, o, re.M)
    return int(m.group(1), 16) if m else None
for n in ('host_unregister', 'phy_host_mode'):
    a, t = syms[n][0]
    b = byte(a)
    print('vmlinux: %s at 0x%x, section type %r, initial value %r' % (n, a, t, b))
    if t not in 'dD' or b != 1:
        sys.exit('FAIL: %s is not 1 as built' % n)
PYHOST
	tr '\0' '\n' < $BI | grep -q '^mtu3.parm=host_unregister:' && tr '\0' '\n' < $BI | grep -q '^mtu3.parmtype=host_unregister:bool$' || { echo "FAIL: builtin modinfo lacks mtu3.host_unregister"; exit 1; }
	tr '\0' '\n' < $R/ctl-24-modules.builtin.modinfo | grep -q 'host_unregister' && { echo "FAIL: control: 24's builtin modinfo has host_unregister"; exit 1; }
	tr '\0' '\n' < $R/ctl-24-modules.builtin.modinfo | grep -q '^mtu3.parm=phy_host_mode:' || { echo "FAIL: control modinfo is not a 23u-line one"; exit 1; }
	for s in 'xHCI host registered' 'xHCI host unregistered' 'xHCI host register failed: %d'; do
		strings $O/arch/arm64/boot/Image | grep -q -F "$s" || { echo "FAIL: Image lacks '$s'"; exit 1; }
		gzip -dc $R/Image-24.gz | strings | grep -q -F "$s" && { echo "FAIL: control: image 24's kernel has '$s'"; exit 1; }
	done
	echo "mtu3.host_unregister (bool, 0644) in the builtin modinfo, 1 as built; the three xHCI host log strings in the Image; image 24's kernel and modinfo (controls): none"
	# nothing else differs from image 24
	test "$(echo "$CL" | sed "s/rp4pro=firstboot$V /rp4pro=firstboot24 /")" = "$(gzip -dc $R/Image-24.gz | strings | grep 'rp4pro=firstboot24 ' | head -1)" \
		&& echo "Image cmdline = image 24's (from Image-24.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 24's beyond the marker"; exit 1; }
	WANT=$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)
	D=$(diff $R/ctl-24.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && test "$(diff $R/ctl-24.config $O/.config | grep -c '^[<>]')" = 4 \
		&& echo ".config = the saved 24 build's (ctl-24.config) except CONFIG_CMDLINE (marker) + CONFIG_INITRAMFS_SOURCE (4 diff lines)" || { echo "FAIL: .config diff vs ctl-24.config: $D"; exit 1; }
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $R/ctl-24-board.dtb && echo "embedded board dtb byte-identical to the 24 build's (ctl-24-board.dtb, $(stat -c %s $B) B, sha256 $(sha256sum $B | cut -c1-16))" || { echo "FAIL: board dtb differs from 24's"; exit 1; }
	mkdir $X/cpio24 && (cd $X/cpio24 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-24.cpio)
	DC=$(diff -rq $X/cpio24 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio24/init and $X/cpio/init differ;" && test "$(diff $X/cpio24/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio24/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=(24|$V)" \
		&& echo "embedded cpio = image 24's except /init's two VARIANT lines (24 -> $V)" || { echo "FAIL: cpio differs from 24's: $DC"; exit 1; }
	# modules: same code as image 24's tarball (only the release in vermagic / the module directory changes)
	R24=$(cat $R/rel-24.txt); TB24=$R/mods/rp4pro-mods-$R24.tar.gz
	test -s $TB24 || { echo "FAIL: image 24's tarball missing"; exit 1; }
	mkdir $X/t24 && tar xzf $TB24 -C $X/t24
	test "$(cd $X/t && find lib -name '*.ko' | sed "s#lib/modules/$REL/#lib/modules/REL/#" | LC_ALL=C sort)" = "$(cd $X/t24 && find lib -name '*.ko' | sed "s#lib/modules/$R24/#lib/modules/REL/#" | LC_ALL=C sort)" \
		|| { echo "FAIL: module list differs from 24's tarball"; exit 1; }
	nm=0
	for m in $(cd $X/t && find lib -name '*.ko'); do
		m24=$(echo $m | sed "s#lib/modules/$REL/#lib/modules/$R24/#")
		for sec in .text .init.text .exit.text .text.unlikely .rodata; do
			rm -f $X/a.bin $X/b.bin
			objcopy -O binary --only-section=$sec $X/t/$m $X/a.bin 2>/dev/null; objcopy -O binary --only-section=$sec $X/t24/$m24 $X/b.bin 2>/dev/null
			test -e $X/a.bin || : > $X/a.bin; test -e $X/b.bin || : > $X/b.bin
			cmp -s $X/a.bin $X/b.bin || { echo "FAIL: $m section $sec differs from image 24's module"; exit 1; }
		done
		nm=$((nm + 1))
	done
	objcopy -O binary --only-section=.text $(find $X/t -name tcpci_mt6360.ko) $X/a.bin && objcopy -O binary --only-section=.text $R/modstage-23u2/lib/modules/$(cat $R/rel-23u2.txt)/kernel/drivers/usb/typec/tcpm/tcpci_mt6360.ko $X/b.bin \
		&& test -s $X/a.bin && ! cmp -s $X/a.bin $X/b.bin || { echo "FAIL: control: tcpci_mt6360.ko .text equals image 23u2's (the comparison cannot tell modules apart)"; exit 1; }
	(cd $X/t && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fw25.txt
	(cd $X/t24 && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fw24.txt
	cmp $X/fw25.txt $X/fw24.txt || { echo "FAIL: firmware / ufs order differs from 24's tarball"; exit 1; }
	echo "tarball vs image 24's: same $nm modules, .text/.init.text/.exit.text/.text.unlikely/.rodata byte-identical; firmware and ufs order identical ($(wc -l < $X/fw25.txt) files); control: tcpci_mt6360.ko .text differs from image 23u2's"
	echo "fix: the xHCI host is unregistered before port0 leaves a host session and registered again for the next one; nothing else differs from image 24"
fi
if [ $VM = 1 ]; then
	# research/cpu-glitch.md s6: the diagnostic must be OFF as built, and nothing but the driver, the marker and the release may differ from 23u2
	echo "$CL" | grep -q 'vmargin' && { echo "FAIL: Image cmdline carries a vmargin"; exit 1; }
	test "$(echo "$CL" | sed "s/rp4pro=firstboot$V /rp4pro=firstboot23u2 /")" = "$(gzip -dc Image-23u2.gz | strings | grep 'rp4pro=firstboot23u2 ' | head -1)" \
		&& echo "Image cmdline = image 23u2's (from Image-23u2.gz) with only the marker changed; no vmargin on it" || { echo "FAIL: cmdline differs from 23u2's beyond the marker"; exit 1; }
	# .config: 23u2's, regenerated from this tree (the 23u2 fragment is on the branch) exactly as build23.sh does
	C2=$X/cfg23u2; mkdir $C2
	make -C $K O=$C2 ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_usb.config rp4pro_23u2.config rp4pro_ufs_mod.config > $X/cfg23u2.log 2>&1 \
		&& $K/scripts/config --file $C2/.config --set-str INITRAMFS_SOURCE $R/initramfs-23u2.cpio && make -C $K O=$C2 ARCH=arm64 olddefconfig >> $X/cfg23u2.log 2>&1 \
		|| { tail -5 $X/cfg23u2.log; echo "FAIL: could not regenerate the 23u2 .config"; exit 1; }
	WANT=$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)
	D=$(diff $C2/.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && test "$(diff $C2/.config $O/.config | grep -c '^[<>]')" = 4 \
		&& echo ".config = 23u2's (regenerated: same fragments, 23u2 marker) except CONFIG_CMDLINE (marker) + CONFIG_INITRAMFS_SOURCE (4 diff lines)" || { echo "FAIL: .config diff vs 23u2: $D"; exit 1; }
	test "$(diff $C2/.config $O/.config | grep '^[<>] CONFIG_CMDLINE' | sed -e 's/^[<>] //' -e 's/firstboot23u2 /firstbootX /' -e "s/firstboot$V /firstbootX /" | sort -u | wc -l)" = 1 || { echo "FAIL: CONFIG_CMDLINE differs beyond the marker"; exit 1; }
	D=$(diff ctl-23u3.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && echo ".config = the saved 23u3 build's (ctl-23u3.config) except the same two lines" || { echo "FAIL: .config diff vs ctl-23u3.config: $D"; exit 1; }
	# DT: the board dtb the kernel embeds
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B ctl-23u3-board.dtb && echo "embedded board dtb byte-identical to the 23u3 build's (ctl-23u3-board.dtb, $(stat -c %s $B) B, sha256 $(sha256sum $B | cut -c1-16))" || { echo "FAIL: board dtb differs from the 23u3 build's"; exit 1; }
	python3 -I - $B Image-23u2.gz $O/arch/arm64/boot/Image <<'PYDTB'
import gzip, sys
d = open(sys.argv[1], 'rb').read()
old = gzip.open(sys.argv[2], 'rb').read()
new = open(sys.argv[3], 'rb').read()
a, b = old.find(d), new.find(d)
if a < 0 or b < 0:
    sys.exit('FAIL: board dtb not found inside the 23u2 Image (%d) or the new Image (%d)' % (a, b))
print("embedded board dtb found byte-identical inside image 23u2's kernel (offset 0x%x) and inside this Image (offset 0x%x): DT unchanged" % (a, b))
PYDTB
	mkdir $X/cpio2 && (cd $X/cpio2 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-23u2.cpio)
	DC=$(diff -rq $X/cpio2 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio2/init and $X/cpio/init differ;" && test "$(diff $X/cpio2/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio2/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=(23u2|$V)" \
		&& echo "embedded cpio = image 23u2's except /init's two VARIANT lines (23u2 -> $V)" || { echo "FAIL: cpio differs from 23u2's: $DC"; exit 1; }
	# the diagnostic as built
	for p in vmargin vmargin_mask; do tr '\0' '\n' < $BI | grep -q "^mediatek_cpufreq_mcupm.parm=$p:" || { echo "FAIL: builtin modinfo lacks mediatek_cpufreq_mcupm.$p"; exit 1; }; done
	for s in 'DIAGNOSTIC vmargin %u mask 0x%x' 'vmargin off (%u mask 0x%x): stock table' 'not touching it' 'vtable %s'; do
		strings $O/arch/arm64/boot/Image | grep -q -F "$s" || { echo "FAIL: Image lacks the vmargin string '$s'"; exit 1; }
		strings -a ctl-23u3-mcupm.o | grep -q -F "$s" && { echo "FAIL: control: the 23u3 driver object has '$s'"; exit 1; }
	done
	strings -a ctl-23u3-mcupm.o | grep -q 'NOT FOLLOWED' || { echo "FAIL: control object is not the MCUPM driver"; exit 1; }
	echo "Image: parameters mediatek_cpufreq_mcupm.vmargin + .vmargin_mask and the vmargin strings present; control (driver object of the 23u3 build = 23u2's source): none"
	python3 -I - $O/vmlinux <<'PYVM'
import re, subprocess, sys
v = sys.argv[1]
syms = {}
for l in subprocess.run(['nm', v], capture_output=True, text=True, check=True).stdout.split('\n'):
    f = l.split()
    if len(f) == 3 and f[2] in ('vmargin', 'vmargin_mask'):
        syms.setdefault(f[2], []).append((int(f[0], 16), f[1]))
if sorted(syms) != ['vmargin', 'vmargin_mask'] or any(len(x) != 1 for x in syms.values()):
    sys.exit('FAIL: vmargin symbols in vmlinux: %r' % syms)
def word(addr):
    o = subprocess.run(['objdump', '-s', '--start-address=0x%x' % addr, '--stop-address=0x%x' % (addr + 4), v],
                       capture_output=True, text=True, check=True).stdout
    m = re.search(r'^ %x ([0-9a-f]{8})' % addr, o, re.M)
    return int.from_bytes(bytes.fromhex(m.group(1)), 'little') if m else None
(a0, t0), (a1, t1) = syms['vmargin'][0], syms['vmargin_mask'][0]
w1 = word(a1)
print('vmlinux: vmargin at 0x%x in section type %r (bss = 0 at boot), vmargin_mask at 0x%x type %r initial value 0x%x' % (a0, t0, a1, t1, -1 if w1 is None else w1))
if t0 not in 'bB' or t1 not in 'dD' or w1 != 0xf:
    sys.exit('FAIL: vmargin is not zero-initialised or vmargin_mask is not 0xf as built')
PYVM
	grep -q '^CONFIG_DEBUG_FS=y' $O/.config || { echo "FAIL: DEBUG_FS off (no run-time switch)"; exit 1; }
	echo "vmargin diagnostic: off as built (vmargin 0, mask 0xf, not on the cmdline), run-time switch = debugfs mtk-mcupm-cpufreq/vmargin"
fi
sha256sum boot-rp4pro-$V.img
ls -l boot-rp4pro-$V.img
echo "== $V checks PASS"
