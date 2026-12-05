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
#   26  = image 25 + the microphone capture series of rp4pro-mic (build23.sh 26; branch rp4pro-boot26 in wt-boot23u,
#         obj-23u rebuilt in place, own release + tarball; all 25 checks (their branch checks name rp4pro-boot25, the
#         module comparison is made against image 25's tarball without the machine driver, the board dtb is not 24's),
#         and the 26 checks: branch = 25 + 5 commits touching only mt6893-retroid-rp4pro-audio.dtsi, mt6893-rp4pro.c and
#         rp4pro_26.config, the 4 mic commits = rp4pro-mic's by patch-id and as one diff, exported patches = the 5
#         commits, fragment = 25's with the marker, .config = the saved 25 one except CMDLINE + INITRAMFS_SOURCE, cmdline
#         and cpio = 25's except marker / VARIANT, embedded board dtb: mic-type-0/1/2 = <3> and plain bias-pull-down in
#         the MTKAIF off states, every other node and property = 25's (dtc), mt6893-rp4pro.ko has Capture_1 and the
#         calibration messages (25's has neither), every other module's code = image 25's tarball, no FP/SIMD register
#         in mt6893-rp4pro.o / .ko, builtin modinfo = 25's, every vmlinux.a member = the 25 build's (ctl-25-builtin/) or
#         explained (board dtb, cpio, IKCONFIG, release / marker strings), and every difference between the loaded
#         sections of vmlinux and the 25 build's (ctl-25-vmlinux) explained (payloads, strings, build-id, addresses into
#         the regions the bigger dtb and cpio moved).  research/audio-mic.md s5)
#   27  = image 26 + the LK takeover of research/display-adopt.md s6 part A (NOT part B) in the first CRTC0 enable: DSI0
#         stopped at a frame boundary + engine reset, OVL / RDMA / PQ vendor-stop writes by CPU, MMSYS software reset of
#         OVL0_2L / OVL0 / RDMA0 (register map inferred from MT8192/MT8186), routing removed, then the normal enable
#         (build23.sh 27; branch rp4pro-boot27 in wt-boot23u, obj-23u rebuilt in place, own release + tarball; all 26
#         checks that do not compare built objects with the 25 build (their branch checks name rp4pro-boot26), and the 27
#         checks: branch = 26 + 2 commits touching only mtk_drm_crtc.c/.h, mtk_dsi.c and rp4pro_27.config (header: one
#         appended prototype), exported patches = the commits, source order / once-only / CPU-only / no part B, .config /
#         cmdline / cpio / board dtb = 26's except marker / VARIANT, every module = image 26's (control: 25's tarball
#         fails), builtin modinfo = 26's, the fix in mtk_drm_crtc.o / mtk_dsi.o (control: the 26 build's objects fail),
#         control flow of mtk_drm_crtc_enable / mtk_dsi_lk_takeover_stop in vmlinux (control: ctl-26-vmlinux fails), no
#         FP/SIMD in the two objects (encodings + simdscan.py, positive controls), every vmlinux.a member = the 26 build's
#         except the two fix objects and the explained release / payload ones, vmlinux symbols = 26's + the fix's)
# The SIMD check of 24/25 (mtk_drm_crtc.o) is now made from the instruction encodings: its old grep pattern matched no
# instruction at all (inside a bracket expression "\]" does not escape, the pattern wanted a literal "]"), so it could
# not fail.  Control: image 23's mtk_drm_crtc.o (obj-23, built before the 23f fix) has FP/SIMD instructions.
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
26) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; HOSTREG=1; MIC=1; NC=15; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=26; OV=23u ;;
27) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; HOSTREG=1; MIC=1; TK=1; NC=17; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=27; OV=23u ;;
*) echo "variant must be 23s, 23z, 23u2, 23u3, 23v, 23f, 24, 25, 26 or 27"; exit 1 ;;
esac
ALERT=${ALERT:-0}; NC=${NC:-2}; VM=${VM:-0}; HOSTREG=${HOSTREG:-0}; MIC=${MIC:-0}; TK=${TK:-0}
cd $R
# FP/SIMD/SVE register use of an object (prints the number of such instructions), decoded from the instruction
# encodings that objdump prints (data words skipped): op0 = bits 28:25 x111 = scalar FP / Advanced SIMD data
# processing, 0010 = SVE; loads/stores (op0 x1x0) with V (bit 26) = 1 move SIMD&FP registers.
simd_count() {
	python3 -I - "$1" <<'PYSIMD'
import re, subprocess, sys
out = subprocess.run(['objdump', '-d', sys.argv[1]], capture_output=True, text=True, check=True).stdout
n = tot = 0
for l in out.split('\n'):
    m = re.match(r'\s*[0-9a-f]+:\t([0-9a-f]{8}) \t(\S+)', l)
    if not m or m.group(2).startswith('.'):
        continue
    w = int(m.group(1), 16); tot += 1
    op0 = (w >> 25) & 0xf
    if op0 & 0x7 == 0x7 or op0 == 0x2 or (op0 & 0x5 == 0x4 and w >> 26 & 1):
        n += 1
if tot == 0:
    sys.exit('FAIL: no instructions in %s' % sys.argv[1])
print(n)
PYSIMD
}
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
			# 25 = 24 + the xHCI host registered only for the host role (mtu3) + the marker.  B25 = the tip of 25:
			# HEAD when checking 25, the branch rp4pro-boot25 when checking an image built on top of it (26).
			B25=HEAD; [ $MIC = 1 ] && B25=rp4pro-boot25
			test "$(git -C $K rev-list --count rp4pro-boot24..$B25)" = 2 && test "$(git -C $K merge-base rp4pro-boot24 $B25)" = "$(git -C $K rev-parse rp4pro-boot24)" \
				|| { echo "FAIL: branch is not 24 + 2"; exit 1; }
			FL=$(git -C $K diff --name-only rp4pro-boot24 $B25 | LC_ALL=C sort | tr '\n' ' ')
			test "$FL" = "arch/arm64/configs/rp4pro_25.config drivers/usb/mtu3/mtu3.h drivers/usb/mtu3/mtu3_dr.c drivers/usb/mtu3/mtu3_dr.h drivers/usb/mtu3/mtu3_host.c " || { echo "FAIL: 24..25 touches: $FL"; exit 1; }
			test "$(git -C $K diff --name-only rp4pro-boot24 $B25~1 | LC_ALL=C sort | tr '\n' ' ')" = "drivers/usb/mtu3/mtu3.h drivers/usb/mtu3/mtu3_dr.c drivers/usb/mtu3/mtu3_dr.h drivers/usb/mtu3/mtu3_host.c " \
				&& test "$(git -C $K diff --name-only $B25~1 $B25)" = "arch/arm64/configs/rp4pro_25.config" || { echo "FAIL: the two commits are not fix + marker"; exit 1; }
			echo "rp4pro-boot25 = rp4pro-boot24 ($(git -C $K rev-parse --short=9 rp4pro-boot24)) + 2 commits (mtu3 fix, marker), files: $FL($(git -C $K diff --stat rp4pro-boot24 $B25 | tail -1 | sed 's/^ *//'))"
			test "$(git -C $K show rp4pro-boot24:arch/arm64/configs/rp4pro_24.config | grep '^CONFIG_CMDLINE=' | sed "s/rp4pro=firstboot24 /rp4pro=firstboot25 /")" = "$(git -C $K show $B25:arch/arm64/configs/rp4pro_25.config | grep '^CONFIG_CMDLINE=')" \
				&& echo "rp4pro_25.config: CONFIG_CMDLINE = 24's with the marker firstboot25" || { echo "FAIL: rp4pro_25.config differs from 24's by more than the marker"; exit 1; }
			PD=$P/kernel/rp4pro-boot/patches-run23/25
			test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
			i=0
			for c in $(git -C $K rev-list --reverse rp4pro-boot24..$B25); do
				i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
				test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
			done
			echo "exported series $PD = the 2 commits (patch-id)"
		fi
		! grep -q "general-regs-only" $K/drivers/gpu/drm/mediatek/mediatek_v2/Makefile || { echo "FAIL: mediatek_v2/Makefile still removes -mgeneral-regs-only"; exit 1; }
		NS=$(simd_count $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
		NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
		test "$NS" = 0 && test "$NS23" -gt 0 \
			&& echo "mtk_drm_crtc.o: no instruction touches a FP/SIMD/SVE register (decoded); control: image 23's object (obj-23, before the 23f fix) has $NS23" \
			|| { echo "FAIL: mtk_drm_crtc.o has $NS FP/SIMD register uses (control obj-23: $NS23)"; exit 1; }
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
		&& ! diff $X/cpio2/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(23u[23]|24|25|26|27)' \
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
	if [ $MIC = 0 ]; then
		cmp $B $R/ctl-24-board.dtb && echo "embedded board dtb byte-identical to the 24 build's (ctl-24-board.dtb, $(stat -c %s $B) B, sha256 $(sha256sum $B | cut -c1-16))" || { echo "FAIL: board dtb differs from 24's"; exit 1; }
	else
		cmp -s $B $R/ctl-24-board.dtb && { echo "FAIL: board dtb is still 24's ($V changes the audio DT)"; exit 1; }
		echo "embedded board dtb: not 24's ($V changes the audio DT; compared node by node with 25's below)"
	fi
	mkdir $X/cpio24 && (cd $X/cpio24 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-24.cpio)
	DC=$(diff -rq $X/cpio24 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio24/init and $X/cpio/init differ;" && test "$(diff $X/cpio24/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio24/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=(24|$V)" \
		&& echo "embedded cpio = image 24's except /init's two VARIANT lines (24 -> $V)" || { echo "FAIL: cpio differs from 24's: $DC"; exit 1; }
	# modules: same code as the previous image's tarball (only the release in vermagic / the module directory changes).
	# 25: image 24's.  26: image 25's, except the machine driver mt6893-rp4pro.ko that 26 changes (checked further down).
	MB=24; EXK=; [ $MIC = 1 ] && { MB=25; EXK=mt6893-rp4pro.ko; }
	RP=$(cat $R/rel-$MB.txt); TBP=$R/mods/rp4pro-mods-$RP.tar.gz
	test -s $TBP || { echo "FAIL: image $MB's tarball missing"; exit 1; }
	mkdir $X/tp && tar xzf $TBP -C $X/tp
	test "$(cd $X/t && find lib -name '*.ko' | sed "s#lib/modules/$REL/#lib/modules/REL/#" | LC_ALL=C sort)" = "$(cd $X/tp && find lib -name '*.ko' | sed "s#lib/modules/$RP/#lib/modules/REL/#" | LC_ALL=C sort)" \
		|| { echo "FAIL: module list differs from $MB's tarball"; exit 1; }
	nm=0; nx=0
	for m in $(cd $X/t && find lib -name '*.ko'); do
		mp=$(echo $m | sed "s#lib/modules/$REL/#lib/modules/$RP/#")
		if [ -n "$EXK" ] && [ "$(basename $m)" = "$EXK" ]; then nx=$((nx + 1)); continue; fi
		for sec in .text .init.text .exit.text .text.unlikely .rodata; do
			rm -f $X/a.bin $X/b.bin
			objcopy -O binary --only-section=$sec $X/t/$m $X/a.bin 2>/dev/null; objcopy -O binary --only-section=$sec $X/tp/$mp $X/b.bin 2>/dev/null
			test -e $X/a.bin || : > $X/a.bin; test -e $X/b.bin || : > $X/b.bin
			cmp -s $X/a.bin $X/b.bin || { echo "FAIL: $m section $sec differs from image $MB's module"; exit 1; }
		done
		nm=$((nm + 1))
	done
	[ -z "$EXK" ] || test $nx = 1 || { echo "FAIL: $EXK found $nx times in the tarball"; exit 1; }
	objcopy -O binary --only-section=.text $(find $X/t -name tcpci_mt6360.ko) $X/a.bin && objcopy -O binary --only-section=.text $R/modstage-23u2/lib/modules/$(cat $R/rel-23u2.txt)/kernel/drivers/usb/typec/tcpm/tcpci_mt6360.ko $X/b.bin \
		&& test -s $X/a.bin && ! cmp -s $X/a.bin $X/b.bin || { echo "FAIL: control: tcpci_mt6360.ko .text equals image 23u2's (the comparison cannot tell modules apart)"; exit 1; }
	(cd $X/t && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fwnew.txt
	(cd $X/tp && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fwprev.txt
	cmp $X/fwnew.txt $X/fwprev.txt || { echo "FAIL: firmware / ufs order differs from $MB's tarball"; exit 1; }
	echo "tarball vs image $MB's: same $((nm + nx)) modules, .text/.init.text/.exit.text/.text.unlikely/.rodata byte-identical for $nm${EXK:+ (all but $EXK)}; firmware and ufs order identical ($(wc -l < $X/fwnew.txt) files); control: tcpci_mt6360.ko .text differs from image 23u2's"
	if [ $MIC = 0 ]; then
		echo "fix: the xHCI host is unregistered before port0 leaves a host session and registered again for the next one; nothing else differs from image 24"
	else
		echo "fix of 25 (xHCI host unregistered before port0 leaves a host session) still in this build: all 25 object / vmlinux checks above passed"
	fi
fi
if [ $MIC = 1 ]; then
	# research/audio-mic.md s5: 26 = 25 + the four rp4pro-mic commits + the marker; nothing else may differ from 25
	AD=arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-audio.dtsi; MD=sound/soc/mediatek/mt8192/mt6893-rp4pro.c
	# T26 = the tip of 26: HEAD when checking 26, the branch rp4pro-boot26 when checking an image built on top of it (27)
	T26=HEAD; [ $TK = 1 ] && T26=rp4pro-boot26
	test "$REL" != "$(cat rel-25.txt)" && test "$REL" != "$(cat rel-24.txt)" || { echo "FAIL: $V release equals image 24's or 25's"; exit 1; }
	# --- branch: 25 + the mic commits (= rp4pro-mic's) + the marker
	test "$(git -C $K rev-list --count rp4pro-boot25..$T26)" = 5 && test "$(git -C $K merge-base rp4pro-boot25 $T26)" = "$(git -C $K rev-parse rp4pro-boot25)" \
		|| { echo "FAIL: branch is not 25 + 5"; exit 1; }
	FL=$(git -C $K diff --name-only rp4pro-boot25 $T26 | LC_ALL=C sort | tr '\n' ' ')
	test "$FL" = "$AD arch/arm64/configs/rp4pro_26.config $MD " || { echo "FAIL: 25..26 touches: $FL"; exit 1; }
	test "$(git -C $K rev-list --count rp4pro-boot24..rp4pro-mic)" = 4 && test "$(git -C $K merge-base rp4pro-boot24 rp4pro-mic)" = "$(git -C $K rev-parse rp4pro-boot24)" \
		|| { echo "FAIL: rp4pro-mic is not rp4pro-boot24 + 4"; exit 1; }
	set -- $(git -C $K rev-list --reverse rp4pro-boot24..rp4pro-mic)
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot25..$T26~1); do
		i=$((i + 1)); m=$1; shift
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git -C $K show $m | git patch-id --stable | cut -d' ' -f1)" \
			&& test "$(git -C $K log -1 --format=%B $c)" = "$(git -C $K log -1 --format=%B $m)" \
			|| { echo "FAIL: commit $i of 25..26 ($c) is not rp4pro-mic's $m (patch-id / message)"; exit 1; }
		echo "  mic commit $i: $(git -C $K rev-parse --short=9 $c) = rp4pro-mic $(git -C $K rev-parse --short=9 $m) (patch-id, message): $(git -C $K log -1 --format=%s $c)"
	done
	test $i = 4 || { echo "FAIL: $i mic commits"; exit 1; }
	test "$(git -C $K diff rp4pro-boot25 $T26~1)" = "$(git -C $K diff rp4pro-boot24 rp4pro-mic)" && git -C $K diff --quiet rp4pro-mic HEAD -- $AD $MD \
		|| { echo "FAIL: the cherry-picks are not rp4pro-mic's diff, or the two files differ from rp4pro-mic's"; exit 1; }
	test "$(git -C $K diff --name-only $T26~1 $T26)" = "arch/arm64/configs/rp4pro_26.config" || { echo "FAIL: last commit is not the marker"; exit 1; }
	echo "rp4pro-boot26 = rp4pro-boot25 ($(git -C $K rev-parse --short=9 rp4pro-boot25)) + 5 commits: the 4 rp4pro-mic commits (diff 25..HEAD~1 = rp4pro-boot24..rp4pro-mic byte for byte; $AD and $MD = rp4pro-mic's) + the marker; files: $FL($(git -C $K diff --stat rp4pro-boot25 $T26 | tail -1 | sed 's/^ *//'))"
	test "$(git -C $K show rp4pro-boot25:arch/arm64/configs/rp4pro_25.config | grep -v '^#' | sed 's/rp4pro=firstboot25 /rp4pro=firstboot26 /')" = "$(git -C $K show $T26:arch/arm64/configs/rp4pro_26.config | grep -v '^#')" \
		&& test "$(git -C $K show $T26:arch/arm64/configs/rp4pro_26.config | grep -c '^CONFIG_')" = 1 \
		&& echo "rp4pro_26.config: only CONFIG_CMDLINE, = rp4pro_25.config with the marker firstboot26 (comments aside)" || { echo "FAIL: rp4pro_26.config differs from 25's by more than the marker"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/26
	test "$(ls $PD/*.patch | wc -l)" = 5 || { echo "FAIL: $PD does not hold 5 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot25..$T26); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 5 commits (patch-id)"
	test "$(grep -c '^		mediatek,mic-type-[012] = <3>;' $K/$AD)" = 3 && ! grep -q 'bias-pull-down = <MTK_PUPD' $K/$AD \
		&& grep -q '"Capture_1"' $K/$MD && grep -q 'rp4pro_mtkaif_calibration' $K/$MD \
		&& echo "source: mic-type-0/1/2 = <3> in the codec node, no bias-pull-down with an R1R0 argument left in $AD; Capture_1 and the MTKAIF calibration in $MD" \
		|| { echo "FAIL: sources do not carry the mic changes"; exit 1; }
	# --- configuration, command line, cpio: 25's
	for f in ctl-25.config ctl-25-board.dtb ctl-25-modules.builtin.modinfo ctl-25-mt6893-rp4pro.o ctl-25-mt6893-rp4pro.ko ctl-25-mtu3_dr.o ctl-25-mtu3_host.o ctl-25-mtu3_core.o \
		ctl-25-mtk_drm_crtc.o ctl-25-vmlinux ctl-25-vmlinux.a.list Image-25.gz initramfs-25.cpio; do
		test -s $R/$f || { echo "FAIL: control file $f missing"; exit 1; }
	done
	(cd $R && sha256sum -c --quiet ctl-25.sha256) || { echo "FAIL: control files changed since they were saved (ctl-25.sha256)"; exit 1; }
	WANT=$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)
	D=$(diff $R/ctl-25.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && test "$(diff $R/ctl-25.config $O/.config | grep -c '^[<>]')" = 4 \
		&& test "$(diff $R/ctl-25.config $O/.config | grep '^[<>]' | sed -e 's/^[<>] //' -e 's/rp4pro=firstboot2[567] /rp4pro=firstbootX /' -e 's#/initramfs-2[567]\.cpio"#/initramfs-X.cpio"#' | sort -u | wc -l)" = 2 \
		&& echo ".config = the saved 25 build's (ctl-25.config) except CONFIG_CMDLINE (marker only) + CONFIG_INITRAMFS_SOURCE (initramfs-25 -> -26.cpio)" || { echo "FAIL: .config diff vs ctl-25.config: $D"; exit 1; }
	for o in SND_SOC_MT6893_RP4PRO SND_SOC_MT8192 SND_SOC_MT6359; do grep -q "^CONFIG_$o=m" $O/.config || { echo "FAIL: CONFIG_$o is not =m"; exit 1; }; done
	grep -q '^CONFIG_MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO=y' $O/.config || { echo "FAIL: board dtb choice"; exit 1; }
	test "$(echo "$CL" | sed "s/rp4pro=firstboot$V /rp4pro=firstboot25 /")" = "$(gzip -dc $R/Image-25.gz | strings | grep 'rp4pro=firstboot25 ' | head -1)" \
		&& echo "Image cmdline = image 25's (from Image-25.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 25's beyond the marker"; exit 1; }
	mkdir $X/cpio25 && (cd $X/cpio25 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-25.cpio)
	DC=$(diff -rq $X/cpio25 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio25/init and $X/cpio/init differ;" && test "$(diff $X/cpio25/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio25/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=(25|$V)" \
		&& echo "embedded cpio = image 25's except /init's two VARIANT lines (25 -> $V)" || { echo "FAIL: cpio differs from 25's: $DC"; exit 1; }
	# --- board DT: the two DT commits and nothing else
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $R/ctl-25-board.dtb $R/ctl-24-board.dtb && cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb \
		|| { echo "FAIL: 25's dtb != 24's, or the embedded dtb != mt6893-retroid-rp4pro-drm-gpu-audio.dtb"; exit 1; }
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-25-board.dtb > $X/board25.dts
	echo "board dtb: 25 ($(stat -c %s $R/ctl-25-board.dtb) B, = 24's) -> $V ($(stat -c %s $B) B, = mt6893-retroid-rp4pro-drm-gpu-audio.dtb); dtc diff:"
	diff -u $X/board25.dts $DTS | tail -n +3 | sed 's/^/    /' || true
	python3 -I - $X/board25.dts $DTS <<'PYDT'
import re, sys
# the 26 board dtb against 25's (both decompiled with dtc): only the MT6359 codec node and the five MTKAIF off-state
# pin groups may differ, and only in the way the two DT commits say
def parse(p):
    nodes, path = {}, []
    order = []
    for line in open(p):
        s = line.strip()
        m = re.match(r'^(\S+)\s*\{$', s)
        if m:
            path.append(m.group(1)); k = '/'.join(path[1:]) or '/'
            if k in nodes:
                sys.exit('FAIL: dtb: duplicate node %s' % k)
            nodes[k] = []; order.append(k); continue
        if s == '};':
            path.pop(); continue
        if s and not s.startswith('/dts-v1/') and path:
            nodes['/'.join(path[1:]) or '/'].append(s)
    return nodes, order
a, oa = parse(sys.argv[1])
b, ob = parse(sys.argv[2])
if oa != ob:
    sys.exit('FAIL: dtb: node list or order differs: %r' % sorted(set(oa) ^ set(ob))[:10])
changed = [k for k in oa if a[k] != b[k]]
codec = [k for k in oa if k.endswith('/audio-codec') and 'compatible = "mediatek,mt6359-codec";' in a[k]]
if len(codec) != 1:
    sys.exit('FAIL: dtb: %d mt6359-codec nodes' % len(codec))
codec = codec[0]
MIC = ['mediatek,mic-type-0 = <0x03>;', 'mediatek,mic-type-1 = <0x03>;', 'mediatek,mic-type-2 = <0x03>;']
if b[codec] != a[codec] + MIC:
    sys.exit('FAIL: dtb: codec node %s: %r -> %r' % (codec, a[codec], b[codec]))
offs = {'aud-clk-mosi-off/pins-mosi-clk': '<0xd600 0xd700>', 'aud-dat-mosi-off/pins-mosi-dat': '<0xd800 0xd900>',
        'aud-dat-mosi-ch34-off/pins-mosi-ch34': '<0xc400>', 'aud-dat-miso-off/pins-miso-dat0': '<0xda00>',
        'aud-dat-miso-ch34-off/pins-miso-ch34': '<0xc700>'}
got = {}
for k in oa:
    for t in offs:
        if k.endswith('/' + t):
            got.setdefault(t, []).append(k)
if sorted(got) != sorted(offs) or any(len(v) != 1 for v in got.values()):
    sys.exit('FAIL: dtb: off-state groups found: %r' % got)
pin = {t: v[0] for t, v in got.items()}
for t, k in pin.items():
    want = ['pinmux = %s;' % offs[t], 'input-enable;']
    if a[k] != want + ['bias-pull-down = <0x65>;'] or b[k] != want + ['bias-pull-down;']:
        sys.exit('FAIL: dtb: %s: %r -> %r' % (k, a[k], b[k]))
if sorted(changed) != sorted([codec] + list(pin.values())):
    sys.exit('FAIL: dtb: nodes changed beyond the codec and the five off states: %r' % changed)
parent = pin['aud-clk-mosi-off/pins-mosi-clk'].rsplit('/', 2)[0]
left = [k for k in ob if k.startswith(parent + '/aud-') and k.split('/')[-2].endswith('-off') and any(l.startswith('bias-pull-down =') for l in b[k])]
if left:
    sys.exit('FAIL: dtb: MTKAIF off states with a pull argument left: %r' % left)
print('dtb: %d nodes, same names and order as 25; changed: %s (+ mic-type-0/1/2 = <0x03>), and %s (bias-pull-down = <0x65> -> bias-pull-down;); no MTKAIF off state keeps a pull argument; everything else identical'
      % (len(ob), codec, ', '.join(sorted(pin[t].split('/', 1)[1] if '/' in pin[t] else pin[t] for t in pin))))
PYDT
	# --- the machine driver module
	KO=$(find $X/t -name mt6893-rp4pro.ko); KO25=$(find $X/tp -name mt6893-rp4pro.ko)
	test -n "$KO" && test -n "$KO25" && cmp $KO $R/modstage-$V/lib/modules/$REL/kernel/sound/soc/mediatek/mt8192/mt6893-rp4pro.ko || { echo "FAIL: mt6893-rp4pro.ko missing or != modstage-$V"; exit 1; }
	for s in 'Capture_1' 'mtkaif calibration skipped: AFE resume failed (%d)' 'mtkaif calibration: no test done at phase %d, cycles %d/%d/%d, monitor %#x' \
		'mtkaif calibration %s: chosen phase %d/%d/%d, cycle %d/%d/%d (swept 0..%d, last monitor %#x)'; do
		strings -a $KO | grep -q -F "$s" || { echo "FAIL: mt6893-rp4pro.ko lacks '$s'"; exit 1; }
		strings -a $KO25 | grep -q -F "$s" && { echo "FAIL: control: image 25's mt6893-rp4pro.ko has '$s'"; exit 1; }
		strings -a $R/ctl-25-mt6893-rp4pro.o | grep -q -F "$s" && { echo "FAIL: control: the 25 build's mt6893-rp4pro.o has '$s'"; exit 1; }
	done
	strings -a $KO25 | grep -qx 'Playback_1' && strings -a $KO | grep -qx 'Playback_1' || { echo "FAIL: Playback_1 missing (control module is not the card driver)"; exit 1; }
	for u in mt6359_mtkaif_calibration_enable mt6359_mtkaif_calibration_disable mt6359_set_mtkaif_calibration_phase mt8192_afe_gpio_request mtk_soundcard_common_capture_ops; do
		nm -u $KO | grep -q " U $u$" || { echo "FAIL: mt6893-rp4pro.ko does not use $u"; exit 1; }
		nm -u $KO25 | grep -q " U $u$" && { echo "FAIL: control: 25's module already uses $u"; exit 1; }
	done
	DEP=$(grep '^kernel/sound/soc/mediatek/mt8192/mt6893-rp4pro.ko:' $X/t/lib/modules/$REL/modules.dep)
	for d in snd-soc-mt6359.ko snd-soc-mt8192-afe.ko snd-soc-mtk-common.ko; do echo "$DEP" | grep -q "/$d" || { echo "FAIL: modules.dep: mt6893-rp4pro does not depend on $d"; exit 1; }; done
	echo "mt6893-rp4pro.ko (tarball = modstage): Capture_1 + the 3 mtkaif calibration messages; uses the MT6359 calibration exports, mt8192_afe_gpio_request, mtk_soundcard_common_capture_ops (25's module uses none of them; modules.dep: snd-soc-mt6359, snd-soc-mt8192-afe, snd-soc-mtk-common; depmod -e clean above); controls (image 25's module, the 25 build's object): no Capture_1, no calibration message, Playback_1 present"
	NS=$(simd_count $O/sound/soc/mediatek/mt8192/mt6893-rp4pro.o); NK=$(simd_count $KO); NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o)
	test "$NS" = 0 && test "$NK" = 0 && test "$NCT" -gt 0 \
		&& echo "mt6893-rp4pro.o and mt6893-rp4pro.ko: no instruction touches a FP/SIMD/SVE register (decoded; control aes-neonbs-core.o: $NCT)" \
		|| { echo "FAIL: mt6893-rp4pro FP/SIMD uses: .o $NS, .ko $NK (control $NCT)"; exit 1; }
	cmp -s $O/sound/soc/mediatek/mt8192/mt6893-rp4pro.o $R/ctl-25-mt6893-rp4pro.o && { echo "FAIL: mt6893-rp4pro.o not rebuilt"; exit 1; }
	# --- every other module: all sections but .modinfo (vermagic) and the build-id = image 25's
	python3 -I - $X/t $X/tp $REL $(cat rel-25.txt) mt6893-rp4pro.ko <<'PYMOD'
import os, struct, sys
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])
    return out
new, old, rn, ro, skip = sys.argv[1:6]
n = 0
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        if not f.endswith('.ko') or f == skip:
            continue
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs from 25' % f)
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from image 25\'s module' % (f, bad))
        n += 1
print('other modules: %d, every section identical to image 25\'s module except .modinfo (= 25\'s with the release replaced) and the build-id note' % n)
PYMOD
	# --- built-in: the 25 fix objects, modinfo, every vmlinux.a member
	for f in mtu3_dr mtu3_host mtu3_core; do cmp $O/drivers/usb/mtu3/$f.o $R/ctl-25-$f.o || { echo "FAIL: $f.o differs from the 25 build's"; exit 1; }; done
	cmp $BI $R/ctl-25-modules.builtin.modinfo || { echo "FAIL: builtin modinfo differs from the 25 build's"; exit 1; }
	if [ $TK = 1 ]; then
		# 27 changes mtk_drm_crtc.o (and mtk_dsi.o): its built-in objects are compared with the 26 build's further down;
		# the 26 build's objects against 25's were checked by check23x.sh 26 (check26.log)
		echo "mtu3_dr.o, mtu3_host.o, mtu3_core.o and modules.builtin.modinfo byte-identical to the 25 build's (ctl-25-*); the rest of the built-in comparison is against the 26 build (below)"
	else
	cmp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o $R/ctl-25-mtk_drm_crtc.o || { echo "FAIL: mtk_drm_crtc.o differs from the 25 build's"; exit 1; }
	echo "mtu3_dr.o, mtu3_host.o, mtu3_core.o, mtk_drm_crtc.o and modules.builtin.modinfo byte-identical to the 25 build's (ctl-25-*)"
	(cd $O && ar t vmlinux.a) > $X/members.txt
	cmp $X/members.txt $R/ctl-25-vmlinux.a.list || { echo "FAIL: vmlinux.a member list differs from the 25 build's"; exit 1; }
	python3 -I - $R/ctl-25-builtin $O $X/members.txt $R/ctl-25-board.dtb $B $R/ctl-25.config $O/.config $R/initramfs-25.cpio $R/initramfs-$V.cpio <<'PYOBJ'
import gzip, re, struct, sys
# vmlinux.a members of this build vs the 25 build (ctl-25-builtin/): which differ, and why
C, O, LIST, DTB25, DTB26, C25, C26, I25, I26 = sys.argv[1:10]
def fail(m):
    sys.exit('FAIL: objects: ' + m)
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = d[s[4]:s[4] + s[5]] if s[1] != 8 else b''
    return out
def symvals(e):
    st, ss = e['.symtab'], e['.strtab']
    out = []
    for i in range(0, len(st), 24):
        nm, info, oth, shn, val, size = struct.unpack_from('<IBBHQQ', st, i)
        out.append((ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size))
    return out
def payload_obj(m, sec, endsym, check):
    a, b = elf(C + '/' + m), elf(O + '/' + m)
    if list(a) != list(b):
        fail('%s: section lists differ' % m)
    other = [n for n in a if a[n] != b[n] and n not in sec + ['.symtab']]
    if other:
        fail('%s: sections %r differ beyond the payload' % (m, other))
    check(a, 0); check(b, 1)
    sa, sb = symvals(a), symvals(b)
    ea = [x[4] for x in sa if x[0] == endsym]; eb = [x[4] for x in sb if x[0] == endsym]
    # besides the end symbol only a mapping symbol ($d) at the payload end (or after the 8-byte IKCFG_ED marker)
    # may move with it, by the same amount
    dif = [x[0] for x, y in zip(sa, sb) if x != y and not (x[0] == '$d' and x[1:4] == y[1:4] and x[5] == y[5]
           and len(ea) == 1 and len(eb) == 1 and x[4] - ea[0] in (0, 8) and y[4] - eb[0] == x[4] - ea[0])]
    if len(sa) != len(sb) or dif != [endsym]:
        fail('%s: symbols differ beyond %s: %r' % (m, endsym, dif))
    return '%s (%s = the payload, only symbol %s differs)' % (m, '+'.join(sec), endsym)
def ref(p25, p26, i):
    return open((p25, p26)[i], 'rb').read()
def chk_dtb(e, i):
    if e['.rodata'] != ref(DTB25, DTB26, i):
        fail('chopin-dtb.o .rodata is not the board dtb')
def chk_cpio(e, i):
    if gzip.decompress(e['.init.ramfs']) != ref(I25, I26, i):
        fail('initramfs_data.o .init.ramfs does not gunzip to the cpio')
    if struct.unpack('<Q', e['.init.ramfs.info'])[0] != len(e['.init.ramfs']):
        fail('__initramfs_size is not the payload length')
cfg = {}
def chk_cfg(e, i):
    r = e['.rodata']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != ref(C25, C26, i):
        fail('configs.o payload does not gunzip to the .config')
    cfg[i] = (r[:st + 8], r[ed:ed + 8], r[ed + 8:])
def cfg_rest():
    (p0, e0, t0), (p1, e1, t1) = cfg[0], cfg[1]
    k = len(t1) - len(t0)
    if p0 != p1 or e0 != e1 or (k >= 0 and (t1[:k].strip(b'\0') or t1[k:] != t0)) or (k < 0 and (t0[:-k].strip(b'\0') or t0[-k:] != t1)):
        fail('configs.o .rodata differs outside the payload')
mem = open(LIST).read().split()
same, diff = [], []
for m in mem + ['init/version-timestamp.o', '.vmlinux.export.o']:
    (same if open(C + '/' + m, 'rb').read() == open(O + '/' + m, 'rb').read() else diff).append(m)
want = ['init/version.o', 'usr/initramfs_data.o', 'arch/arm64/kernel/pi/idreg-override.pi.o', 'arch/arm64/kernel/chopin-dtb.o',
        'kernel/sys.o', 'kernel/module/main.o', 'kernel/configs.o', 'drivers/base/firmware_loader/main.o', 'drivers/of/fdt.o',
        'init/version-timestamp.o']
if sorted(diff) != sorted(want):
    fail('differing members %r, expected %r' % (sorted(diff), sorted(want)))
for m in ('drivers/usb/mtu3/mtu3_dr.o', 'drivers/usb/mtu3/mtu3_host.o', 'drivers/usb/mtu3/mtu3_core.o',
          'drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o'):
    if m not in same:
        fail('%s differs from the 25 build' % m)
print('objects: %d vmlinux.a members (same list as the 25 build) + version-timestamp.o + .vmlinux.export.o: %d byte-identical (mtu3_dr.o, mtu3_host.o, mtu3_core.o, mtk_drm_crtc.o among them), %d differ'
      % (len(mem), len(same), len(diff)))
r25 = re.search(rb'7\.3\.4-rp4pro-(g[0-9a-f]{12})', open(C + '/init/version.o', 'rb').read()).group(1)
r26 = re.search(rb'7\.3\.4-rp4pro-(g[0-9a-f]{12})', open(O + '/init/version.o', 'rb').read()).group(1)
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
u25 = re.search(uts, open(C + '/init/version-timestamp.o', 'rb').read()).group(0)
u26 = re.search(uts, open(O + '/init/version-timestamp.o', 'rb').read()).group(0)
m25, m26 = b'rp4pro=firstboot25 ', b'rp4pro=firstboot26 '
w25, w26 = m25.decode().encode('utf-16-le'), m26.decode().encode('utf-16-le')
subs = [(r25, r26, 'release'), (m25, m26, 'marker'), (w25, w26, 'marker UTF-16'), (u25, u26, 'UTS_VERSION')]
for o, n, k in subs:
    if len(o) != len(n):
        fail('%r / %r differ in length' % (o, n))
expl = []
for m in want:
    if m == 'arch/arm64/kernel/chopin-dtb.o':
        expl.append(payload_obj(m, ['.rodata'], '_binary_chopin_board_dtb_end', chk_dtb)); continue
    if m == 'usr/initramfs_data.o':
        expl.append(payload_obj(m, ['.init.ramfs', '.init.ramfs.info'], '__irf_end', chk_cpio)); continue
    if m == 'kernel/configs.o':
        expl.append(payload_obj(m, ['.rodata'], 'kernel_config_data_end', chk_cfg)); cfg_rest(); continue
    a, b = open(C + '/' + m, 'rb').read(), open(O + '/' + m, 'rb').read()
    used = []
    for o, n, k in subs:
        if a.count(o):
            used.append('%s x%d' % (k, a.count(o)))
            a = a.replace(o, n)
    if a != b:
        fail('%s differs beyond the release / marker / UTS_VERSION strings' % m)
    expl.append('%s (%s)' % (m, ', '.join(used)))
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s, UTS_VERSION "%s" -> "%s"' % (r25.decode(), r26.decode(), u25.decode(), u26.decode()))
PYOBJ
	# --- vmlinux: the analysed vmlinux files are the packed kernels
	objcopy -O binary -R .note -R .note.gnu.build-id -R .comment -S $O/vmlinux $X/img.bin && cmp $X/img.bin $O/arch/arm64/boot/Image \
		&& objcopy -O binary -R .note -R .note.gnu.build-id -R .comment -S $R/ctl-25-vmlinux $X/img.bin && gzip -dc $R/Image-25.gz | cmp - $X/img.bin \
		&& echo "vmlinux -> Image (objcopy as arch/arm64) = this Image; ctl-25-vmlinux -> Image = image 25's kernel (Image-25.gz)" || { echo "FAIL: vmlinux / Image mismatch"; exit 1; }
	rm -f $X/img.bin
	nm -n $R/ctl-25-vmlinux > $X/nm25.txt; nm -n $O/vmlinux > $X/nm26.txt
	VX="$R/ctl-25-vmlinux $O/vmlinux $X/nm25.txt $X/nm26.txt $R/ctl-25-board.dtb $B $R/ctl-25.config $O/.config $R/initramfs-25.cpio $R/initramfs-$V.cpio"
	cat > $X/vmx.py <<'PYVMX'
import bisect, gzip, re, struct, sys
# vmlinux 25 vs 26: every difference in the loaded (SHF_ALLOC, PROGBITS) sections must be explained by
# the embedded payloads (board dtb, IKCONFIG gz, initramfs gz), the same-length release / marker / UTS_VERSION
# strings, the build-id, or an address that points into a shifted region (symbol map 25 -> 26).
V25, V26, N25, N26, DTB25, DTB26, C25, C26, I25, I26 = sys.argv[1:11]
def fail(m):
    sys.exit('FAIL: vmlinux: ' + m)
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = []
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out.append(dict(name=n, type=s[1], flags=s[2], addr=s[3], off=s[4], size=s[5]))
    return d, out
FN = []
def syms(p, fn=None):
    u, dup = {}, set()
    for l in open(p):
        f = l.split()
        if fn is not None and len(f) == 3 and f[1] in 'tT' and '$' not in f[2]:
            fn.append(int(f[0], 16))
        if len(f) == 3:
            if f[2] in u:
                dup.add(f[2])
            u[f[2]] = int(f[0], 16)
    for n in dup:
        del u[n]
    return u
a, sa = elf(V25)
b, sb = elf(V26)
CONTROL = len(sys.argv) > 11 and sys.argv[11] == 'control'
if CONTROL:
    # negative control: one bit of one instruction in the middle of .text changed in memory; must be reported
    t = [s for s in sb if s['name'] == '.text'][0]
    b = bytearray(b); b[t['off'] + (t['size'] // 2 & ~3) + 1] ^= 0x01; b = bytes(b)
if [s['name'] for s in sa] != [s['name'] for s in sb]:
    fail('section lists differ')
ALLOC, EXEC, NOBITS = 2, 4, 8
moved = []
for x, y in zip(sa, sb):
    if (x['type'], x['flags']) != (y['type'], y['flags']):
        fail('section %s type/flags differ' % x['name'])
    if (x['addr'], x['size']) != (y['addr'], y['size']):
        moved.append('%s %+d B at %+d' % (x['name'], y['size'] - x['size'], y['addr'] - x['addr']))
        if x['flags'] & EXEC:
            fail('code section %s moved or changed size' % x['name'])
print('vmlinux sections: %d, same names/types/flags; code sections (%s) same address and size; changed: %s'
      % (len(sa), ' '.join(s['name'] for s in sa if s['flags'] & EXEC), '; '.join(moved) or 'none'))
s25, s26 = syms(N25, FN), syms(N26)
FN = sorted(set(FN))
if set(s25) != set(s26):
    fail('symbol names differ: %r' % sorted(set(s25) ^ set(s26))[:10])
END = {'_binary_chopin_board_dtb_end', 'kernel_config_data_end', '__irf_end'}
pts = {}
for n, ad in s25.items():
    pts.setdefault(ad, {})[n] = s26[n] - ad
for x, y in zip(sa, sb):
    if x['flags'] & ALLOC:
        pts.setdefault(x['addr'], {})['[%s]' % x['name']] = y['addr'] - x['addr']
P, D = [], []
for ad in sorted(pts):
    ds = set(pts[ad].values())
    if len(ds) > 1:
        ds = set(v for k, v in pts[ad].items() if k not in END)
    if len(ds) != 1:
        fail('symbols at 0x%x moved by different amounts: %r' % (ad, pts[ad]))
    P.append(ad); D.append(ds.pop())
def f(x):
    i = bisect.bisect_right(P, x) - 1
    return x + D[i] if i >= 0 else None
ENDMAP = {}
for n in END:
    ENDMAP.setdefault(s25[n], set()).add(s26[n])
def fok(x25, x26):
    # x26 is where x25 went: through the symbol moves, or (an end marker of a payload) to that marker's new address
    return f(x25) == x26 or x26 in ENDMAP.get(x25, ())
runs = []
for ad, d in zip(P, D):
    if runs and runs[-1][2] == d:
        runs[-1][1] = ad; runs[-1][3] += 1
    else:
        runs.append([ad, ad, d, 1])
nz = [r for r in runs if r[2]]
print('vmlinux symbols: %d unique names in both, %d address runs; moved: %s; everything else at the same address'
      % (len(s25), len(runs), ', '.join('0x%x..0x%x %+d (%d)' % tuple(r) for r in nz)))
code = [(s['addr'], s['addr'] + s['size']) for s in sa if s['flags'] & EXEC]
for ad, d in zip(P, D):
    if d and any(lo <= ad < hi for lo, hi in code):
        fail('code symbol at 0x%x moved' % ad)
def off(secs, va):
    for s in secs:
        if s['flags'] & ALLOC and s['type'] != NOBITS and s['addr'] <= va < s['addr'] + s['size']:
            return s['off'] + va - s['addr']
    fail('0x%x not in a loaded section' % va)
# payloads
pay25, pay26 = [], []
def payload(name, lo, hi25, hi26, check):
    for d, sy, hi, secs, out, ref in ((a, s25, hi25, sa, pay25, 0), (b, s26, hi26, sb, pay26, 1)):
        o = off(secs, sy[lo])
        blob = d[o:o + sy[hi] - sy[lo]]
        check(blob, ref)
        out.append((sy[lo], sy[hi], name))
def eq_file(p25, p26, unz):
    def c(blob, ref):
        want = open((p25, p26)[ref], 'rb').read()
        got = gzip.decompress(blob) if unz else blob
        if got != want:
            fail('payload is not %s' % (p25, p26)[ref])
    return c
payload('board dtb', '_binary_chopin_board_dtb_start', '_binary_chopin_board_dtb_end', '_binary_chopin_board_dtb_end', eq_file(DTB25, DTB26, False))
payload('IKCONFIG', 'kernel_config_data', 'kernel_config_data_end', 'kernel_config_data_end', eq_file(C25, C26, True))
payload('initramfs', '__initramfs_start', '__irf_end', '__irf_end', eq_file(I25, I26, True))
for d, sy, secs, out in ((a, s25, sa, pay25), (b, s26, sb, pay26)):
    n, = struct.unpack_from('<Q', d, off(secs, sy['__initramfs_size']))
    if n != sy['__irf_end'] - sy['__initramfs_start']:
        fail('__initramfs_size %d != payload length' % n)
    out.append((sy['__initramfs_size'], sy['__initramfs_size'] + 8, '__initramfs_size'))
print('vmlinux payloads: board dtb = %s / %s, IKCONFIG gunzips to the two .config files, initramfs gunzips to the two cpios, __initramfs_size = payload length (25: %d B, 26: %d B)'
      % (DTB25.split('/')[-1], DTB26.split('/')[-1], s25['__irf_end'] - s25['__initramfs_start'], s26['__irf_end'] - s26['__initramfs_start']))
def ksyms(d, secs, sy):
    num, = struct.unpack_from('<I', d, off(secs, sy['kallsyms_num_syms']))
    no, tt, ti = off(secs, sy['kallsyms_names']), off(secs, sy['kallsyms_token_table']), off(secs, sy['kallsyms_token_index'])
    toks = []
    for k in range(256):
        t = tt + struct.unpack_from('<H', d, ti + 2 * k)[0]
        toks.append(d[t:d.index(b'\0', t)])
    names, starts, p = [], [], no
    for i in range(num):
        starts.append(p - no)
        n = d[p]; p += 1
        if n & 0x80:
            n = (n & 0x7f) | (d[p] << 7); p += 1
        names.append(b''.join(toks[t] for t in d[p:p + n])); p += n
    mo = off(secs, sy['kallsyms_markers'])
    for i in range(0, num, 256):
        if struct.unpack_from('<I', d, mo + i // 64)[0] != starts[i]:
            fail('kallsyms_markers[%d] does not point at entry %d' % (i // 256, i))
    oo, ov = off(secs, sy['kallsyms_offsets']), sy['kallsyms_offsets']
    addrs = [ov + 4 * i + struct.unpack_from('<i', d, oo + 4 * i)[0] for i in range(num)]
    so = off(secs, sy['kallsyms_seqs_of_names'])
    seqs = [d[so + 3 * i] << 16 | d[so + 3 * i + 1] << 8 | d[so + 3 * i + 2] for i in range(num)]
    return names, addrs, seqs, (sy['kallsyms_num_syms'], sy['kallsyms_seqs_of_names'] + 3 * num)
k25, k26 = ksyms(a, sa, s25), ksyms(b, sb, s26)
if len(k25[0]) != len(k26[0]):
    fail('kallsyms: %d symbols in 25, %d in 26' % (len(k25[0]), len(k26[0])))
L25 = [(n, a5) for n, a5 in zip(k25[0], k25[1])]
L26 = list(zip(k26[0], k26[1]))
def kmap(n, x):
    nm = n[1:].decode()
    return s26[nm] if nm in END and x == s25[nm] else f(x)
M = [(n, kmap(n, x)) for n, x in L25]
if sorted(M) != sorted(L26):
    fail('kallsyms: the 26 (name, address) set is not the 25 one mapped through the moves')
if any(L26[i][1] > L26[i + 1][1] for i in range(len(L26) - 1)):
    fail('kallsyms: 26 table not sorted by address')
moved = [i for i in range(len(M)) if M[i] != L26[i]]
same25 = all(any(L25[j][1] == L25[i][1] for j in (i - 1, i + 1) if 0 <= j < len(L25)) for i in moved)
if not same25:
    fail('kallsyms: entries reordered that did not share an address in 25')
if [k25[0][j] for j in k25[2]] != [k26[0][j] for j in k26[2]]:
    fail('kallsyms_seqs_of_names: name order differs')
if k25[3] != k26[3]:
    fail('kallsyms tables at different places')
print('vmlinux kallsyms (decoded: names, offsets, markers, seqs_of_names): %d symbols, 26 = 25 with addresses mapped through the moves; %d entries swap places (%s: shared one address in 25, not in 26); name order identical'
      % (len(L26), len(moved), ', '.join(sorted(set(L26[i][0][1:].decode() for i in moved)))))
pay25.append(k25[3] + ('kallsyms',)); pay26.append(k26[3] + ('kallsyms',))
def inpay(pl, x):
    return any(lo <= x < hi for lo, hi, n in pl)
# same-length strings: release, marker, UTS_VERSION
def one(d, pat):
    m = set(re.findall(pat, d))
    if len(m) != 1:
        fail('%r: %r' % (pat, m))
    return m.pop()
r25 = one(a, rb'Linux version 7\.3\.4-rp4pro-(g[0-9a-f]{12}) ')
r26 = one(b, rb'Linux version 7\.3\.4-rp4pro-(g[0-9a-f]{12}) ')
u25 = one(a, rb'\) (#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4})')
u26 = one(b, rb'\) (#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4})')
m25, m26 = b'rp4pro=firstboot25 ', b'rp4pro=firstboot26 '
a2 = bytearray(a)
subs = []
M25, M26 = m25.decode().encode('utf-16-le'), m26.decode().encode('utf-16-le')
SUBS = ((r25, r26), (m25, m26), (M25, M26), (u25, u26))
for o, n in SUBS:
    if len(o) != len(n):
        fail('%r and %r differ in length' % (o, n))
    c25, c26 = a.count(o), b.count(n)
    if c25 == 0 or c25 != c26 or a.count(n) or b.count(o):
        fail('string %r x%d in 25, %r x%d in 26' % (o, c25, n, c26))
    subs.append('%s -> %s (x%d)' % (((o.decode(), n.decode()) if o[1] else ('UTF-16 ' + o.decode('utf-16-le'), n.decode('utf-16-le'))) + (c25,)))
for o, n in SUBS:
    a2 = bytearray(bytes(a2).replace(o, n))
print('vmlinux strings substituted in 25 before the comparison: ' + '; '.join(subs))
# decoders
def sxt(v, bits):
    return v - (1 << bits) if v & (1 << (bits - 1)) else v
def dec(w, pc):
    if w & 0x9f000000 == 0x90000000:
        return 'adrp', w & 31, (pc & ~0xfff) + (sxt(((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3, 21) << 12), 0x60ffffe0
    if w & 0x9f000000 == 0x10000000:
        return 'adr', w & 31, pc + sxt(((w >> 5) & 0x7ffff) << 2 | (w >> 29) & 3, 21), 0x60ffffe0
    if w & 0xffc00000 == 0x91000000:
        return 'add', (w >> 5) & 31, (w >> 10) & 0xfff, 0x003ffc00
    if w & 0x3b000000 == 0x39000000:
        size, v, opc = w >> 30, (w >> 26) & 1, (w >> 22) & 3
        sc = 4 if (v and size == 0 and opc & 2) else size
        return 'ldst', (w >> 5) & 31, ((w >> 10) & 0xfff) << sc, 0x003ffc00
    if w & 0x3b000000 == 0x18000000:
        return 'lit', None, pc + (sxt((w >> 5) & 0x7ffff, 19) << 2), 0x00ffffe0
    return None
def word(d, o):
    return struct.unpack_from('<I', d, o)[0]
LO, HI = min(P), s25['_end']
def kaddr(x):
    return LO <= x <= HI
def insn_ok(sec25, sec26, pc):
    o25, o26 = sec25['off'] + pc - sec25['addr'], sec26['off'] + pc - sec26['addr']
    w25, w26 = word(a2, o25), word(b, o26)
    d25, d26 = dec(w25, pc), dec(w26, pc)
    if not d25 or not d26 or d25[0] != d26[0] or (w25 ^ w26) & ~d25[3]:
        return None
    k = d25[0]
    if k in ('adr', 'lit'):
        t25, t26 = d25[2], d26[2]
    else:
        j = bisect.bisect_right(FN, pc) - 1
        fs = max(FN[j] if j >= 0 else 0, sec25['addr'])
        fe = min(FN[j + 1] if j + 1 < len(FN) else 1 << 64, sec25['addr'] + sec25['size'])
        if k == 'adrp':
            rng = range(4, min(fe - pc, 16384), 4)
        else:
            rng = range(-4, -min(pc - fs + 4, 16384), -4)
        t25 = t26 = None
        for step in rng:
            q = pc + step
            e25, e26 = dec(word(a2, o25 + step), q), dec(word(b, o26 + step), q)
            if not e25 or not e26 or e25[0] != e26[0]:
                continue
            if k == 'adrp' and e25[0] in ('add', 'ldst') and e25[1] == d25[1] and e26[1] == d26[1]:
                t25, t26 = d25[2] + e25[2], d26[2] + e26[2]; break
            if k != 'adrp' and e25[0] == 'adrp' and e25[1] == d25[1] and e26[1] == d26[1]:
                t25, t26 = e25[2] + d25[2], e26[2] + d26[2]; break
        if t25 is None:
            return None
    if not kaddr(t25) or not fok(t25, t26):
        return None
    return k, t25, t26
def relr(d, secs):
    s = [x for x in secs if x['name'] == '.relr.dyn'][0]
    out, base = [], 0
    for i in range(0, s['size'], 8):
        e, = struct.unpack_from('<Q', d, s['off'] + i)
        if e & 1 == 0:
            out.append(e); base = e + 8
        else:
            for bit in range(1, 64):
                if e >> bit & 1:
                    out.append(base + (bit - 1) * 8)
            base += 63 * 8
    return out
rl25, rl26 = relr(a, sa), relr(b, sb)
if sorted(f(x) for x in rl25) != sorted(rl26):
    fail('.relr.dyn: the relocated places of 26 are not the moved places of 25')
print('vmlinux .relr.dyn: %d relative-relocation places, 26 = 25 mapped through the symbol moves' % len(rl26))
def buildid(d, sec):
    o, e = sec['off'], sec['off'] + sec['size']
    while o < e:
        nsz, dsz, typ = struct.unpack_from('<III', d, o)
        nm = d[o + 12:o + 12 + nsz]
        do = o + 12 + (nsz + 3 & ~3)
        if nm == b'GNU\0' and typ == 3:
            return sec['addr'] + do - sec['off'], sec['addr'] + do - sec['off'] + dsz
        o = do + (dsz + 3 & ~3)
    return None
stats = {}
bad = []
for x, y in zip(sa, sb):
    if not x['flags'] & ALLOC or x['type'] == NOBITS or x['name'] == '.relr.dyn':
        continue
    bid = buildid(b, y) if x['name'] == '.notes' else None
    lo25, hi25 = x['addr'], x['addr'] + x['size']
    i0 = bisect.bisect_right(P, lo25) - 1
    pieces = []
    i = i0
    while i < len(P) and P[i] < hi25:
        s = max(P[i], lo25)
        e = min(P[i + 1] if i + 1 < len(P) else hi25, hi25)
        pieces.append((s, e, D[i]))
        i += 1
    for s, e, d in pieces:
        s26 = s + d
        e26 = (e + D[bisect.bisect_right(P, e) - 1]) if e < hi25 else y['addr'] + y['size']
        o25, o26 = x['off'] + s - lo25, y['off'] + s26 - y['addr']
        L25, L26 = e - s, e26 - s26
        A, B = a2[o25:o25 + L25], b[o26:o26 + L26]
        if A == B:
            continue
        m = min(L25, L26)
        for t in range(m, max(L25, L26)):
            q25, q26 = s + t, s26 + t
            if t < L25 and A[t] and not inpay(pay25, q25):
                bad.append((x['name'], q26, 'piece shrank, 25 byte not zero')); break
            if t < L26 and B[t] and not inpay(pay26, q26):
                bad.append((x['name'], q26, 'piece grew, 26 byte not zero')); break
        if A[:m] == B[:m]:
            continue
        done = set()
        for c in range(0, m, 4096):
            if A[c:c + 4096] == B[c:c + 4096]:
                continue
            for t in range(c, min(c + 4096, m)):
                if A[t] == B[t]:
                    continue
                q25, q26 = s + t, s26 + t
                if inpay(pay25, q25) or inpay(pay26, q26):
                    stats['payload'] = stats.get('payload', 0) + 1; continue
                if bid and bid[0] <= q26 < bid[1]:
                    stats['build-id'] = stats.get('build-id', 0) + 1; continue
                if x['flags'] & EXEC:
                    pc = q26 & ~3
                    if pc in done:
                        continue
                    r = insn_ok(x, y, pc)
                    if r:
                        done.add(pc); stats['insn ' + r[0]] = stats.get('insn ' + r[0], 0) + 1; continue
                    bad.append((x['name'], pc, 'instruction %08x -> %08x' % (word(a2, x['off'] + pc - lo25), word(b, y['off'] + pc - y['addr'])))); continue
                p8, p4 = q26 & ~7, q26 & ~3
                if p8 in done or p4 in done:
                    continue
                if p8 >= s26 and p8 + 8 <= s26 + m:
                    v25, = struct.unpack_from('<Q', A, p8 - s26)
                    v26, = struct.unpack_from('<Q', B, p8 - s26)
                    if kaddr(v25) and fok(v25, v26):
                        done.add(p8); stats['pointer'] = stats.get('pointer', 0) + 1; continue
                if p4 >= s26 and p4 + 4 <= s26 + m:
                    v25, = struct.unpack_from('<i', A, p4 - s26)
                    v26, = struct.unpack_from('<i', B, p4 - s26)
                    t25 = p4 - d + v25
                    if kaddr(t25) and fok(t25, p4 + v26):
                        done.add(p4); stats['prel32'] = stats.get('prel32', 0) + 1; continue
                bad.append((x['name'], q26, 'data %s -> %s' % (A[t - t % 8:t - t % 8 + 8].hex(), B[t - t % 8:t - t % 8 + 8].hex())))
                done.add(p4)
if bad:
    for r in bad[:40]:
        print('  unexplained: %s 0x%x %s' % r)
    fail('%d unexplained differences in the loaded sections' % len(bad))
print('vmlinux loaded sections: every difference explained: ' + ', '.join('%s %d' % kv for kv in sorted(stats.items())))
PYVMX
	python3 -I $X/vmx.py $VX || exit 1
	python3 -I $X/vmx.py $VX control > $X/vmx-control.txt 2>&1 && { echo "FAIL: control: a changed .text instruction was not reported"; exit 1; }
	grep -q 'FAIL: vmlinux: 1 unexplained differences' $X/vmx-control.txt && echo "vmlinux control: one bit of one .text instruction changed in memory -> reported ($(grep unexplained: $X/vmx-control.txt | sed 's/^ *//'))" \
		|| { cat $X/vmx-control.txt; echo "FAIL: control did not fail the expected way"; exit 1; }
	echo "mic: DT mic types + plain off-state pulls, Capture_1 + MTKAIF calibration in mt6893-rp4pro.ko; nothing else differs from image 25 (release, marker, VARIANT, UTS_VERSION and what they move aside)"
	fi
	if [ $TK = 1 ]; then echo "mic (26) still in this build: branch, DT, machine driver module and the other modules checked against 25 above"; fi
fi
if [ $TK = 1 ]; then
	# research/display-adopt.md s6 part A (NOT part B): 27 = 26 + the LK takeover in the first CRTC0 enable + the marker;
	# nothing else may differ from 26
	MV=drivers/gpu/drm/mediatek/mediatek_v2
	test "$REL" != "$(cat rel-26.txt)" && test "$REL" != "$(cat rel-25.txt)" || { echo "FAIL: $V release equals image 25's or 26's"; exit 1; }
	# --- branch: 26 + fix + marker
	test "$(git -C $K rev-list --count rp4pro-boot26..HEAD)" = 2 && test "$(git -C $K merge-base rp4pro-boot26 HEAD)" = "$(git -C $K rev-parse rp4pro-boot26)" \
		|| { echo "FAIL: branch is not 26 + 2"; exit 1; }
	FL=$(git -C $K diff --name-only rp4pro-boot26 HEAD | LC_ALL=C sort | tr '\n' ' ')
	test "$FL" = "arch/arm64/configs/rp4pro_$V.config $MV/mtk_drm_crtc.c $MV/mtk_drm_crtc.h $MV/mtk_dsi.c " || { echo "FAIL: 26..$V touches: $FL"; exit 1; }
	test "$(git -C $K diff --name-only rp4pro-boot26 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$MV/mtk_drm_crtc.c $MV/mtk_drm_crtc.h $MV/mtk_dsi.c " \
		&& test "$(git -C $K diff --name-only HEAD~1 HEAD)" = "arch/arm64/configs/rp4pro_$V.config" || { echo "FAIL: the two commits are not fix + marker"; exit 1; }
	test "$(git -C $K diff --numstat rp4pro-boot26 HEAD -- $MV/mtk_drm_crtc.h | cut -f1,2)" = "$(printf '2\t0')" \
		&& test "$(git -C $K show HEAD:$MV/mtk_drm_crtc.h | tail -n 3 | head -n 2 | tail -n 1)" = "int mtk_dsi_lk_takeover_stop(struct mtk_ddp_comp *comp, char *buf, int len);" \
		&& test "$(git -C $K show HEAD:$MV/mtk_drm_crtc.h | head -n -3)" = "$(git -C $K show rp4pro-boot26:$MV/mtk_drm_crtc.h | head -n -1)" \
		|| { echo "FAIL: mtk_drm_crtc.h changes more than the prototype appended before its last line"; exit 1; }
	test "$(git -C $K diff --numstat rp4pro-boot26 HEAD -- $MV/mtk_drm_crtc.c $MV/mtk_dsi.c | awk '{d += $2} END {print d}')" = 0 \
		|| { echo "FAIL: the fix deletes lines from mtk_drm_crtc.c / mtk_dsi.c"; exit 1; }
	echo "rp4pro-boot$V = rp4pro-boot26 ($(git -C $K rev-parse --short=9 rp4pro-boot26)) + 2 commits (LK takeover fix, marker), files: $FL($(git -C $K diff --stat rp4pro-boot26 HEAD | tail -1 | sed 's/^ *//')); mtk_drm_crtc.h: one prototype (+ comment) appended before its #endif; no line removed anywhere"
	test "$(git -C $K show rp4pro-boot26:arch/arm64/configs/rp4pro_26.config | grep -v '^#' | sed 's/rp4pro=firstboot26 /rp4pro=firstboot27 /')" = "$(grep -v '^#' $K/arch/arm64/configs/rp4pro_$V.config)" \
		&& test "$(grep -c '^CONFIG_' $K/arch/arm64/configs/rp4pro_$V.config)" = 1 \
		&& echo "rp4pro_$V.config: only CONFIG_CMDLINE, = rp4pro_26.config with the marker firstboot$V (comments aside)" || { echo "FAIL: rp4pro_$V.config differs from 26's by more than the marker"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/$V
	test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot26..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 2 commits (patch-id)"
	# --- source: where it runs, once, CPU writes only; part B is not in
	EN=$(sed -n '/^void mtk_drm_crtc_enable(struct drm_crtc \*crtc)$/,/^}/p' $K/$MV/mtk_drm_crtc.c)
	lno() { echo "$EN" | grep -n -F "$1" | cut -d: -f1; }
	test "$(echo "$EN" | grep -c 'mtk_crtc_lk_takeover(mtk_crtc);')" = 1 && test "$(lno 'cmdq_mbox_enable(client->chan);')" -lt "$(lno 'mtk_crtc_lk_takeover(mtk_crtc);')" \
		&& test "$(lno 'mtk_crtc_ddp_prepare(mtk_crtc);')" -lt "$(lno 'mtk_crtc_lk_takeover(mtk_crtc);')" \
		&& test "$(lno 'mtk_crtc_lk_takeover(mtk_crtc);')" -lt "$(lno '/* 4. start trigger loop first to keep gce alive */')" \
		&& test "$(lno 'mtk_crtc_lk_takeover(mtk_crtc);')" -lt "$(lno 'mtk_crtc_connect_default_path(mtk_crtc);')" \
		&& test "$(lno 'mtk_crtc_lk_takeover(mtk_crtc);')" -lt "$(lno 'mtk_crtc_config_default_path(mtk_crtc);')" \
		&& test "$(grep -c 'mtk_crtc_lk_takeover(' $K/$MV/mtk_drm_crtc.c)" = 2 \
		&& test "$(grep -c '^	ret = mtk_dsi_lk_takeover_stop(output_comp, buf, len);$' $K/$MV/mtk_drm_crtc.c)" = 1 && test "$(grep -c '[^_]mtk_dsi_lk_takeover_stop(output' $K/$MV/mtk_drm_crtc.c)" = 1 \
		|| { echo "FAIL: source: mtk_crtc_lk_takeover() is not called exactly once, after the clock prepare + cmdq_mbox_enable and before the trigger loop / connect / config"; exit 1; }
	TKF=$(sed -n '/^static int mtk_crtc_lk_takeover_state(/,/^}/p;/^static void mtk_crtc_lk_takeover(/,/^}/p' $K/$MV/mtk_drm_crtc.c; sed -n '/^int mtk_dsi_lk_takeover_stop(/,/^}/p' $K/$MV/mtk_dsi.c)
	echo "$TKF" | grep -q '^	static bool done;$' && echo "$TKF" | grep -q '^	if (done || drm_crtc_index(crtc) != 0)$' && echo "$TKF" | grep -q '^	done = true;$' \
		&& ! echo "$TKF" | grep -E -q 'cmdq|mtk_ddp_comp_stop|mtk_ddp_write\(|mtk_ddp_comp_io_cmd|_pkt_' \
		&& echo "$TKF" | grep -q 'mtk_dsi_poll_for_idle(dsi, NULL);' \
		&& echo "$TKF" | grep -q 'dsi->data_rate = mtk_dsi_default_rate(dsi);' && echo "$TKF" | grep -q 'dsi->output_en = false;' \
		&& echo "$TKF" | grep -q 'mtk_crtc_disconnect_default_path(mtk_crtc);' \
		|| { echo "FAIL: source: the takeover is not once-only (static done, CRTC0) / CPU-only (no cmdq, no GCE handle) / missing data_rate, output_en or the disconnect"; exit 1; }
	MR=$(sed -n '/^static void mtk_crtc_lk_takeover_mmsys_reset(/,/^}/p' $K/$MV/mtk_drm_crtc.c)
	grep -q '^#define RP4_MMSYS_SW0_RST_B	0x160$' $K/$MV/mtk_drm_crtc.c \
		&& grep -q '^#define RP4_MMSYS_SW1_RST_B	0x164$' $K/$MV/mtk_drm_crtc.c && grep -q '^#define RP4_RDMA_SHADOW_UPDATE	0x0bc' $K/$MV/mtk_drm_crtc.c \
		&& echo "$MR" | grep -q 'm0 |= BIT(16);' && echo "$MR" | grep -q 'm0 |= BIT(2);' && echo "$MR" | grep -q 'm1 |= BIT(8);' \
		&& echo "$MR" | grep -q 'if (r0 != 0xffffffff || r1 != 0xffffffff) {' && ! echo "$MR" | grep -E -q 'cmdq|_pkt_' \
		&& test "$(sed -n '/^static void mtk_crtc_lk_takeover(/,/^}/p' $K/$MV/mtk_drm_crtc.c | grep -n -E 'mtk_crtc_lk_takeover_mmsys_reset\(mtk_crtc|mtk_crtc_disconnect_default_path\(mtk_crtc' | cut -d: -f2 | tr -d '\t' | cut -c1-30 | tr '\n' ' ')" = "mtk_crtc_lk_takeover_mmsys_res mtk_crtc_disconnect_default_pa " \
		|| { echo "FAIL: source: MMSYS reset (SW0 +0x160 bits 16/2, SW1 +0x164 bit 8, only from 0xffffffff, CPU only, before the disconnect)"; exit 1; }
	grep -F -A12 'compatible = "mediatek,mt6873-disp-rdma";' $DTS | grep -q 'reg = <0x00 0x14003000 ' \
		|| { echo "FAIL: the RDMA0 node is not mediatek,mt6873-disp-rdma (shadow_update_reg 0xbc assumed)"; exit 1; }
	grep -q '^	.shadow_update_reg = 0x00bc,$' <(sed -n '/^static const struct mtk_disp_rdma_data mt6873_rdma_driver_data = {$/,/^};/p' $K/$MV/mtk_disp_rdma.c) \
		&& grep -q '^#define DISP_OVL_BYPASS_SHADOW			BIT(22)$' $K/$MV/mtk_disp_ovl.c \
		|| { echo "FAIL: mt6873 RDMA shadow register is not +0xbc"; exit 1; }
	echo "source: MMSYS reset of OVL0_2L (SW0_RST_B +0x160 bit 16), OVL0 (bit 2), RDMA0 (SW1_RST_B +0x164 bit 8), only when both read 0xffffffff, CPU only, before the disconnect; OVL_EN and RDMA +0xbc (mt6873 shadow_update_reg) saved and restored"
	! grep -rqi 'underflow_storm' $K/$MV/ || { echo "FAIL: source: part B (underflow storm net) is in"; exit 1; }
	echo "source: mtk_drm_crtc_enable() calls mtk_crtc_lk_takeover() once, after mtk_crtc_ddp_prepare() + cmdq_mbox_enable() and before the trigger loop, connect and config; once per boot (static done, CRTC0 only); takeover code has no cmdq/GCE call (CPU writes, mtk_dsi_poll_for_idle(dsi, NULL)); sets data_rate, output_en = false, disconnects the default path; no part B"
	# --- controls of the 26 build
	for f in ctl-26.config ctl-26-board.dtb ctl-26-modules.builtin.modinfo ctl-26-mtk_drm_crtc.o ctl-26-mtk_dsi.o ctl-26-vmlinux ctl-26-System.map ctl-26-vmlinux.a.list Image-26.gz initramfs-26.cpio; do
		test -s $R/$f || { echo "FAIL: control file $f missing"; exit 1; }
	done
	(cd $R && sha256sum -c --quiet ctl-26.sha256) || { echo "FAIL: control files changed since they were saved (ctl-26.sha256)"; exit 1; }
	gzip -dc $R/Image-26.gz > $X/Image26 && objcopy -O binary -R .note -R .note.gnu.build-id -R .comment -S $R/ctl-26-vmlinux $X/img.bin && cmp $X/img.bin $X/Image26 \
		&& strings $R/ctl-26-vmlinux | grep -q -F "$(cat rel-26.txt)" || { echo "FAIL: ctl-26-vmlinux is not image 26's kernel"; exit 1; }
	rm -f $X/img.bin
	echo "controls: ctl-26.sha256 verified; ctl-26-vmlinux objcopies to image 26's kernel (Image-26.gz)"
	# --- configuration, command line, cpio, DT: 26's
	WANT=$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)
	D=$(diff $R/ctl-26.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && test "$(diff $R/ctl-26.config $O/.config | grep -c '^[<>]')" = 4 \
		&& test "$(diff $R/ctl-26.config $O/.config | grep '^[<>]' | sed -e 's/^[<>] //' -e 's/rp4pro=firstboot2[67] /rp4pro=firstbootX /' -e 's#/initramfs-2[67]\.cpio"#/initramfs-X.cpio"#' | sort -u | wc -l)" = 2 \
		&& echo ".config = the saved 26 build's (ctl-26.config) except CONFIG_CMDLINE (marker only) + CONFIG_INITRAMFS_SOURCE (initramfs-26 -> -$V.cpio)" || { echo "FAIL: .config diff vs ctl-26.config: $D"; exit 1; }
	test "$(echo "$CL" | sed "s/rp4pro=firstboot$V /rp4pro=firstboot26 /")" = "$(strings $X/Image26 | grep 'rp4pro=firstboot26 ' | head -1)" \
		&& echo "Image cmdline = image 26's (from Image-26.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 26's beyond the marker"; exit 1; }
	mkdir $X/cpio26 && (cd $X/cpio26 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-26.cpio)
	DC=$(diff -rq $X/cpio26 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio26/init and $X/cpio/init differ;" && test "$(diff $X/cpio26/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio26/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=(26|$V)" \
		&& echo "embedded cpio = image 26's except /init's two VARIANT lines (26 -> $V)" || { echo "FAIL: cpio differs from 26's: $DC"; exit 1; }
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $R/ctl-26-board.dtb || { echo "FAIL: board dtb differs from the 26 build's"; exit 1; }
	python3 -I - $B $X/Image26 $O/arch/arm64/boot/Image <<'PYDTB27'
import sys
d = open(sys.argv[1], 'rb').read()
old = open(sys.argv[2], 'rb').read()
new = open(sys.argv[3], 'rb').read()
a, b = old.find(d), new.find(d)
if a < 0 or b < 0:
    sys.exit('FAIL: board dtb not found inside image 26\'s kernel (%d) or this Image (%d)' % (a, b))
print("embedded board dtb byte-identical to the 26 build's (ctl-26-board.dtb, %d B) and found inside image 26's kernel (offset 0x%x) and this Image (offset 0x%x): DT unchanged" % (len(d), a, b))
PYDTB27
	# --- modules: every module = image 26's (only the release in .modinfo and the build-id differ)
	RP=$(cat $R/rel-26.txt); TBP=$R/mods/rp4pro-mods-$RP.tar.gz
	test -s $TBP || { echo "FAIL: image 26's tarball missing"; exit 1; }
	(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$RP.tar.gz.sha256) || { echo "FAIL: image 26's tarball sha256"; exit 1; }
	mkdir $X/t26 && tar xzf $TBP -C $X/t26
	cat > $X/modcmp.py <<'PYMOD27'
import os, struct, sys
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])
    return out
new, old, rn, ro, tag = sys.argv[1:6]
def kos(top, rel):
    r = {}
    for root, _, fs in os.walk(top):
        for f in fs:
            if f.endswith('.ko'):
                p = os.path.join(root, f)
                r[p[len(top):].replace('/lib/modules/%s/' % rel, '/lib/modules/REL/')] = p
    return r
a, b = kos(new, rn), kos(old, ro)
if sorted(a) != sorted(b):
    sys.exit('FAIL: module list differs from image %s\'s' % tag)
n = 0
for k in sorted(a):
    x, y = elf(a[k]), elf(b[k])
    if list(x) != list(y):
        sys.exit('FAIL: %s: section list differs from image %s\'s module' % (k, tag))
    bad = [s for s in x if x[s] != y[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and x[s] == y[s].replace(ro.encode(), rn.encode()))]
    if bad:
        sys.exit('FAIL: %s: sections %r differ from image %s\'s module' % (k, bad, tag))
    n += 1
print('modules: all %d, every section identical to image %s\'s module except .modinfo (release replaced) and the build-id note' % (n, tag))
PYMOD27
	python3 -I $X/modcmp.py $X/t $X/t26 $REL $RP 26 || exit 1
	# control: the same comparison against image 25's tarball must fail (26 changed mt6893-rp4pro.ko)
	python3 -I $X/modcmp.py $X/t $X/tp $REL $(cat rel-25.txt) 25 > $X/modcmp-control.txt 2>&1 && { echo "FAIL: control: the module comparison passed against image 25's tarball"; exit 1; }
	grep -q "^FAIL: /lib/modules/REL/kernel/sound/soc/mediatek/mt8192/mt6893-rp4pro.ko: se" $X/modcmp-control.txt && echo "module comparison control: against image 25's tarball it fails as it must ($(cut -c1-110 $X/modcmp-control.txt))" \
		|| { cat $X/modcmp-control.txt; echo "FAIL: module control did not fail on mt6893-rp4pro.ko"; exit 1; }
	(cd $X/t26 && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fw26.txt
	(cd $X/t && find lib/firmware lib/ufs-ro/order -type f | LC_ALL=C sort | xargs sha256sum) > $X/fw27.txt
	cmp $X/fw26.txt $X/fw27.txt && echo "tarball firmware and ufs order identical to image 26's ($(wc -l < $X/fw27.txt) files)" || { echo "FAIL: firmware / ufs order differs from 26's tarball"; exit 1; }
	cmp $BI $R/ctl-26-modules.builtin.modinfo && echo "modules.builtin.modinfo byte-identical to the 26 build's" || { echo "FAIL: builtin modinfo differs from the 26 build's"; exit 1; }
	# --- the fix in the objects (and not in the 26 build's: this check must fail on them)
	fixobj() {
		# $1 = mtk_drm_crtc.o, $2 = mtk_dsi.o; prints what it found, returns 1 on the first missing piece
		nm $2 | grep -q ' T mtk_dsi_lk_takeover_stop$' || { echo "no mtk_dsi_lk_takeover_stop defined in $(basename $2)"; return 1; }
		nm $1 | grep -q ' U mtk_dsi_lk_takeover_stop$' || { echo "$(basename $1) does not call mtk_dsi_lk_takeover_stop"; return 1; }
		for s in 'rp4pro: crtc0 LK takeover: found:%s' 'rp4pro: crtc0 LK takeover: stopped %s' 'rp4pro: crtc0 LK takeover: path stopped and reset, now:%s' \
			'MMSYS reset SW0_RST_B mask %#x SW1_RST_B mask %#x: asserted %#x %#x, released %#x %#x' \
			' %s EN %#x FLOW_CTRL_DBG %#x ADDCON_DBG %#x L0_RDMA_DBG %#x;'; do
			strings -a $1 | grep -q -F "$s" || { echo "$(basename $1) lacks '$s'"; return 1; }
		done
		for s in 'DSI0 START %#x MODE %#x CON %#x INTEN %#x INTSTA %#x DBG7 %#x WC %#x LC %#x' 'stopped after frame done' 'NO frame done in 50 ms'; do
			strings -a $2 | grep -q -F "$s" || { echo "$(basename $2) lacks '$s'"; return 1; }
		done
		objdump -dr $1 > $X/fixobj-crtc.txt; objdump -dr --disassemble=mtk_dsi_lk_takeover_stop $2 > $X/fixobj-dsi.txt
		for c in mtk_dsi_lk_takeover_stop mtk_crtc_disconnect_default_path mtk_ddp_write_mask_cpu; do
			grep -q "R_AARCH64_CALL26	$c\$" $X/fixobj-crtc.txt || { echo "$(basename $1): no call to $c"; return 1; }
		done
		for c in mtk_ddp_comp_get_type __const_udelay mtk_dsi_poll_for_idle mtk_dsi_poweroff mtk_dsi_default_rate; do
			grep -q -E "(R_AARCH64_CALL26	$c\$|bl	[0-9a-f]+ <$c>)" $X/fixobj-dsi.txt || { echo "mtk_dsi_lk_takeover_stop: no call to $c"; return 1; }
		done
		echo "found: mtk_dsi_lk_takeover_stop (calls mtk_ddp_comp_get_type, __const_udelay, mtk_dsi_poll_for_idle, mtk_dsi_poweroff, mtk_dsi_default_rate), called from mtk_drm_crtc.o, which also calls mtk_crtc_disconnect_default_path + mtk_ddp_write_mask_cpu; the takeover log strings"
	}
	CO=$O/$MV/mtk_drm_crtc.o; DO=$O/$MV/mtk_dsi.o
	R1=$(fixobj $CO $DO) || { echo "FAIL: fix objects: $R1"; exit 1; }
	echo "objects of this build: $R1"
	R2=$(fixobj $R/ctl-26-mtk_drm_crtc.o $R/ctl-26-mtk_dsi.o) && { echo "FAIL: control: the 26 build's objects pass the fix check ($R2)"; exit 1; }
	nm $R/ctl-26-mtk_drm_crtc.o | grep -q ' T mtk_drm_crtc_enable$' && nm $R/ctl-26-mtk_dsi.o | grep -q ' t mtk_output_dsi_enable$' || { echo "FAIL: control objects are not mtk_drm_crtc.o / mtk_dsi.o"; exit 1; }
	echo "control: the 26 build's objects (ctl-26-mtk_drm_crtc.o, ctl-26-mtk_dsi.o) fail the same check ($R2)"
	for s in 'rp4pro: crtc0 LK takeover: found:%s' 'DSI0 START %#x MODE %#x CON %#x'; do
		strings $O/arch/arm64/boot/Image | grep -q -F "$s" || { echo "FAIL: Image lacks '$s'"; exit 1; }
		strings $X/Image26 | grep -q -F "$s" && { echo "FAIL: control: image 26's kernel has '$s'"; exit 1; }
	done
	echo "Image has the takeover strings; image 26's kernel (control) has none"
	# --- vmlinux: control flow of mtk_drm_crtc_enable / mtk_dsi_lk_takeover_stop (aarch64 disassembly; the 26 kernel must fail)
	cat > $X/cfg.py <<'PYCFG'
import re, subprocess, sys
# reachability over the basic blocks of one function (direct branches only; bl/blr fall through; ret ends a path)
v = sys.argv[1]
def dis(fn):
    out = subprocess.run(['objdump', '-d', '--no-show-raw-insn', '--disassemble=' + fn, v], capture_output=True, text=True, check=True).stdout
    ins = []
    for l in out.split('\n'):
        m = re.match(r'\s*([0-9a-f]+):\t(\S+)\s*(.*)$', l)
        if m:
            ins.append((int(m.group(1), 16), m.group(2), m.group(3)))
    return ins
def succ(ins, k):
    a, op, arg = ins[k]
    nxt = [k + 1] if k + 1 < len(ins) else []
    m = re.search(r'([0-9a-f]+) <', arg)
    tgt = None
    if m and (op == 'b' or op.startswith('b.') or op in ('cbz', 'cbnz', 'tbz', 'tbnz')):
        t = int(m.group(1), 16)
        tgt = [j for j, x in enumerate(ins) if x[0] == t]
    if op == 'ret' or op == 'br':
        return [] if op == 'ret' else None
    if op == 'b':
        return tgt if tgt else []
    if tgt is not None:
        return nxt + tgt
    return nxt
def calls(ins, sym):
    return [k for k, x in enumerate(ins) if x[1] == 'bl' and x[2].endswith('<%s>' % sym)]
def reach(ins, start, goal, avoid):
    seen, st = set(), list(start)
    while st:
        k = st.pop()
        if k in seen:
            continue
        seen.add(k)
        if k in goal:
            return True
        if k in avoid:
            continue
        s = succ(ins, k)
        if s is None:
            sys.exit('FAIL: cfg: indirect branch at 0x%x' % ins[k][0])
        st.extend(s)
    return False
def fail(m):
    print('FAIL: ' + m); sys.exit(1)
en = dis('mtk_drm_crtc_enable')
if not en:
    fail('no mtk_drm_crtc_enable in vmlinux')
tk = calls(en, 'mtk_dsi_lk_takeover_stop')
if len(tk) != 1:
    fail('mtk_drm_crtc_enable calls mtk_dsi_lk_takeover_stop %d times' % len(tk))
mb, tl, cn, cf, dc = (calls(en, s) for s in ('cmdq_mbox_enable', 'mtk_crtc_start_trig_loop', 'mtk_crtc_connect_default_path', 'mtk_crtc_config_default_path', 'mtk_crtc_disconnect_default_path'))
if len(mb) != 1 or not tl or not cn or not cf or len(dc) != 1:
    fail('calls in mtk_drm_crtc_enable: cmdq_mbox_enable %d, start_trig_loop %d, connect %d, config %d, disconnect %d' % (len(mb), len(tl), len(cn), len(cf), len(dc)))
# 1. the takeover can run before the trigger loop / connect / config, and only after cmdq_mbox_enable
if not reach(en, [0], set(tk), set(tl + cn + cf)):
    fail('mtk_dsi_lk_takeover_stop is not reachable from the entry without passing the trigger loop / connect / config')
if reach(en, [0], set(tk), set(mb)):
    fail('mtk_dsi_lk_takeover_stop is reachable without passing cmdq_mbox_enable')
# 2. after it: the comps' CPU writes, the disconnect, then the normal connect + config (no second takeover)
wm = calls(en, 'mtk_ddp_write_mask_cpu')
if not wm or not reach(en, [tk[0] + 1], set(wm), set(cn + cf)):
    fail('no mtk_ddp_write_mask_cpu (OVL EN) after the DSI stop and before connect')
if not reach(en, [tk[0] + 1], set(dc), set(cn + cf + tl)):
    fail('mtk_crtc_disconnect_default_path does not follow the DSI stop before the trigger loop / connect')
us = calls(en, 'usleep_range_state')
if not us or not reach(en, [tk[0] + 1], set(us), set(cn + cf + tl)) or not reach(en, [us[0] + 1], set(dc), set(cn + cf + tl)):
    fail('no MMSYS reset hold (usleep_range_state) between the DSI stop and the disconnect')
if not reach(en, [dc[0] + 1], set(cn), set(tk)) or not reach(en, [cn[0] + 1], set(cf), set(tk)):
    fail('connect / config do not follow the disconnect')
# 3. the DSI half: frame-done wait (udelay), idle poll, engine reset (mtk_dsi_mask), clock reference drop, in that order
ds = dis('mtk_dsi_lk_takeover_stop')
seq = ['mtk_ddp_comp_get_type', '__const_udelay', 'mtk_dsi_poll_for_idle', 'mtk_dsi_mask', 'mtk_dsi_poweroff']
pos = [calls(ds, s) for s in seq]
if any(not p for p in pos):
    fail('mtk_dsi_lk_takeover_stop lacks a call to %s' % seq[[not p for p in pos].index(True)])
for i in range(len(seq) - 1):
    if not reach(ds, [p + 1 for p in pos[i]], set(pos[i + 1]), set()):
        fail('in mtk_dsi_lk_takeover_stop %s does not lead to %s' % (seq[i], seq[i + 1]))
print('vmlinux control flow: mtk_drm_crtc_enable reaches mtk_dsi_lk_takeover_stop only after cmdq_mbox_enable and before the trigger loop / connect / config; '
      'then mtk_ddp_write_mask_cpu (OVL stop), the MMSYS reset hold (usleep_range_state), mtk_crtc_disconnect_default_path, and from there connect and config; mtk_dsi_lk_takeover_stop: '
      + ' -> '.join(seq) + ' (%d + %d instructions walked)' % (len(en), len(ds)))
PYCFG
	python3 -I $X/cfg.py $O/vmlinux || exit 1
	python3 -I $X/cfg.py $R/ctl-26-vmlinux > $X/cfg-control.txt 2>&1 && { echo "FAIL: control: the 26 kernel passes the control-flow check"; exit 1; }
	grep -q '^FAIL: mtk_drm_crtc_enable calls mtk_dsi_lk_takeover_stop 0 times$' $X/cfg-control.txt \
		&& echo "control-flow control: the 26 kernel (ctl-26-vmlinux) fails it ($(cat $X/cfg-control.txt))" || { cat $X/cfg-control.txt; echo "FAIL: cfg control did not fail the expected way"; exit 1; }
	# --- no FP/SIMD in the changed objects (two scans, each with positive controls in this run)
	NC1=$(simd_count $CO); ND1=$(simd_count $DO); NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); N23=$(simd_count $R/obj-23/$MV/mtk_drm_crtc.o)
	test "$NC1" = 0 && test "$ND1" = 0 && test "$NCT" -gt 0 && test "$N23" -gt 0 \
		&& echo "encodings: mtk_drm_crtc.o $NC1, mtk_dsi.o $ND1 FP/SIMD/SVE instructions; controls aes-neonbs-core.o $NCT, image 23's mtk_drm_crtc.o $N23" \
		|| { echo "FAIL: FP/SIMD: mtk_drm_crtc.o $NC1, mtk_dsi.o $ND1 (controls $NCT, $N23)"; exit 1; }
	python3 -I $P/tools/stress/simdscan.py $CO $DO $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/$MV/mtk_drm_crtc.o > $X/simdscan.txt
	set -- $(awk '{print $1}' $X/simdscan.txt)
	test "$#" = 4 && test "$1" = 0 && test "$2" = 0 && test "$3" -gt 0 && test "$4" -gt 0 \
		&& echo "simdscan.py (objdump operands): mtk_drm_crtc.o $1, mtk_dsi.o $2; controls aes-neonbs-core.o $3, image 23's mtk_drm_crtc.o $4" \
		|| { cat $X/simdscan.txt; echo "FAIL: simdscan"; exit 1; }
	# --- every vmlinux.a member = the 26 build's, except the two fix objects and the release / marker / payload ones
	(cd $O && ar t vmlinux.a) > $X/members.txt
	cmp $X/members.txt $R/ctl-26-vmlinux.a.list || { echo "FAIL: vmlinux.a member list differs from the 26 build's"; exit 1; }
	python3 -I - $R/ctl-26-builtin $O $X/members.txt $R/ctl-26.config $O/.config $R/initramfs-26.cpio $R/initramfs-$V.cpio $V <<'PYOBJ27'
import gzip, re, struct, sys
C, O, LIST, C26, C27, I26, I27, V = sys.argv[1:9]
def fail(m):
    sys.exit('FAIL: objects: ' + m)
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = d[s[4]:s[4] + s[5]] if s[1] != 8 else b''
    return out
def symvals(e):
    st, ss = e['.symtab'], e['.strtab']
    out = []
    for i in range(0, len(st), 24):
        nm, info, oth, shn, val, size = struct.unpack_from('<IBBHQQ', st, i)
        out.append((ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size))
    return out
def payload_obj(m, sec, endsym, check):
    a, b = elf(C + '/' + m), elf(O + '/' + m)
    if list(a) != list(b):
        fail('%s: section lists differ' % m)
    other = [n for n in a if a[n] != b[n] and n not in sec + ['.symtab']]
    if other:
        fail('%s: sections %r differ beyond the payload' % (m, other))
    check(a, 0); check(b, 1)
    sa, sb = symvals(a), symvals(b)
    ea = [x[4] for x in sa if x[0] == endsym]; eb = [x[4] for x in sb if x[0] == endsym]
    dif = [x[0] for x, y in zip(sa, sb) if x != y and not (x[0] == '$d' and x[1:4] == y[1:4] and x[5] == y[5]
           and len(ea) == 1 and len(eb) == 1 and x[4] - ea[0] in (0, 8) and y[4] - eb[0] == x[4] - ea[0])]
    if len(sa) != len(sb) or dif not in ([endsym], []):
        fail('%s: symbols differ beyond %s: %r' % (m, endsym, dif))
    return '%s (%s = the payload%s)' % (m, '+'.join(sec), ', only symbol %s differs' % endsym if dif else '')
def ref(p26, p27, i):
    return open((p26, p27)[i], 'rb').read()
def chk_cpio(e, i):
    if gzip.decompress(e['.init.ramfs']) != ref(I26, I27, i):
        fail('initramfs_data.o .init.ramfs does not gunzip to the cpio')
    if struct.unpack('<Q', e['.init.ramfs.info'])[0] != len(e['.init.ramfs']):
        fail('__initramfs_size is not the payload length')
cfg = {}
def chk_cfg(e, i):
    r = e['.rodata']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != ref(C26, C27, i):
        fail('configs.o payload does not gunzip to the .config')
    cfg[i] = (r[:st + 8], r[ed:ed + 8], r[ed + 8:])
def cfg_rest():
    (p0, e0, t0), (p1, e1, t1) = cfg[0], cfg[1]
    k = len(t1) - len(t0)
    if p0 != p1 or e0 != e1 or (k >= 0 and (t1[:k].strip(b'\0') or t1[k:] != t0)) or (k < 0 and (t0[:-k].strip(b'\0') or t0[-k:] != t1)):
        fail('configs.o .rodata differs outside the payload')
mem = open(LIST).read().split()
same, diff = [], []
for m in mem + ['init/version-timestamp.o', '.vmlinux.export.o']:
    (same if open(C + '/' + m, 'rb').read() == open(O + '/' + m, 'rb').read() else diff).append(m)
FIX = ['drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o', 'drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o']
want = ['init/version.o', 'usr/initramfs_data.o', 'arch/arm64/kernel/pi/idreg-override.pi.o', 'kernel/sys.o', 'kernel/module/main.o',
        'kernel/configs.o', 'drivers/base/firmware_loader/main.o', 'drivers/of/fdt.o', 'init/version-timestamp.o'] + FIX
if sorted(diff) != sorted(want):
    fail('differing members %r, expected %r' % (sorted(diff), sorted(want)))
for m in ('arch/arm64/kernel/chopin-dtb.o', 'drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_ddp_comp.o', 'drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_drv.o',
          'drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_ovl.o', 'drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_rdma.o',
          'drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_recovery.o', 'drivers/gpu/drm/panel/panel-retroid-rp4pro.o', 'drivers/usb/mtu3/mtu3_dr.o'):
    if m not in same:
        fail('%s differs from the 26 build' % m)
print('objects: %d vmlinux.a members (same list as the 26 build) + version-timestamp.o + .vmlinux.export.o: %d byte-identical (chopin-dtb.o, the other mediatek_v2 objects, the panel driver among them), %d differ'
      % (len(mem), len(same), len(diff)))
r26 = re.search(rb'7\.3\.4-rp4pro-(g[0-9a-f]{12})', open(C + '/init/version.o', 'rb').read()).group(1)
r27 = re.search(rb'7\.3\.4-rp4pro-(g[0-9a-f]{12})', open(O + '/init/version.o', 'rb').read()).group(1)
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
u26 = re.search(uts, open(C + '/init/version-timestamp.o', 'rb').read()).group(0)
u27 = re.search(uts, open(O + '/init/version-timestamp.o', 'rb').read()).group(0)
m26, m27 = b'rp4pro=firstboot26 ', ('rp4pro=firstboot%s ' % V).encode()
w26, w27 = m26.decode().encode('utf-16-le'), m27.decode().encode('utf-16-le')
subs = [(r26, r27, 'release'), (m26, m27, 'marker'), (w26, w27, 'marker UTF-16'), (u26, u27, 'UTS_VERSION')]
for o, n, k in subs:
    if len(o) != len(n):
        fail('%r / %r differ in length' % (o, n))
expl = []
for m in want:
    if m in FIX:
        continue
    if m == 'usr/initramfs_data.o':
        expl.append(payload_obj(m, ['.init.ramfs', '.init.ramfs.info'], '__irf_end', chk_cpio)); continue
    if m == 'kernel/configs.o':
        expl.append(payload_obj(m, ['.rodata'], 'kernel_config_data_end', chk_cfg)); cfg_rest(); continue
    a, b = open(C + '/' + m, 'rb').read(), open(O + '/' + m, 'rb').read()
    used = []
    for o, n, k in subs:
        if a.count(o):
            used.append('%s x%d' % (k, a.count(o)))
            a = a.replace(o, n)
    if a != b:
        fail('%s differs beyond the release / marker / UTS_VERSION strings' % m)
    expl.append('%s (%s)' % (m, ', '.join(used)))
print('objects that differ, each explained:\n  ' + '\n  '.join(expl) + '\n  ' + '\n  '.join('%s (the fix)' % m for m in FIX))
print('objects: release %s -> %s, UTS_VERSION "%s" -> "%s"' % (r26.decode(), r27.decode(), u26.decode(), u27.decode()))
PYOBJ27
	# --- vmlinux: the packed kernel; its symbols = 26's + what the two fix objects add
	objcopy -O binary -R .note -R .note.gnu.build-id -R .comment -S $O/vmlinux $X/img.bin && cmp $X/img.bin $O/arch/arm64/boot/Image \
		&& echo "vmlinux -> Image (objcopy as arch/arm64) = this Image" || { echo "FAIL: vmlinux / Image mismatch"; exit 1; }
	rm -f $X/img.bin
	python3 -I - $R/ctl-26-vmlinux $O/vmlinux $R/ctl-26-mtk_drm_crtc.o $R/ctl-26-mtk_dsi.o $CO $DO <<'PYSYM27'
import collections, re, subprocess, sys
# nm names as a multiset; a trailing .N (compiler numbering of local statics / switch tables) is dropped, and the
# linker's Cortex-A53 erratum 843419 veneers (e843419@..., placed by layout) are not counted
def names(*fs):
    s = collections.Counter()
    for f in fs:
        for l in subprocess.run(['nm', f], capture_output=True, text=True, check=True).stdout.split('\n'):
            p = l.split()
            if len(p) == 3 and p[1] not in 'Uu' and not p[2].startswith(('$', '.L', 'e843419@')):
                s[re.sub(r'\.\d+$', '', p[2])] += 1
    return s
v26, v27, c26, d26, c27, d27 = sys.argv[1:7]
a, b = names(v26), names(v27)
oa, ob = names(c26, d26), names(c27, d27)
add, rem = b - a, a - b
if add != ob - oa or rem != oa - ob:
    sys.exit('FAIL: vmlinux symbols: added %r (objects add %r), removed %r (objects remove %r)' % (sorted(add.elements()), sorted((ob - oa).elements()), sorted(rem.elements()), sorted((oa - ob).elements())))
print('vmlinux symbols (nm names, .N suffixes dropped, erratum veneers not counted): %d in 26, %d now; added %s, removed %s: exactly what mtk_drm_crtc.o / mtk_dsi.o add and remove'
      % (sum(a.values()), sum(b.values()), sorted(add.elements()) or 'none', sorted(rem.elements()) or 'none'))
PYSYM27
	echo "LK takeover (display-adopt.md s6 part A) in mtk_drm_crtc.o + mtk_dsi.o; nothing else differs from image 26 (release, marker, VARIANT, UTS_VERSION, payloads)"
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
