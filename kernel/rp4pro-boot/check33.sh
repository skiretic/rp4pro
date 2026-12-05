#!/bin/bash
# check33.sh = check31.sh (copy made 2026-12-05 by the image-33 agent; check31.sh / check32dp.sh are not edited) + the 33 variant:
# 33 = image 31 (30 + SVS/EEM applied, eem=2) + the code commits of image 32dp (cherry-picks of 5a660476c U11, b31b49e59
#   rp4pro-dpxbar, cb0e589a6 usbc dtsi: DP alt mode USB-C side) + the PR_Swap fix (connector source-pdos gain stock's
#   Source_Capabilities flags dual-role power | USB comm | dual-role data) + rp4pro_33.config (firstboot33, eem=2,
#   CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y), built by build33.sh 33 in the image-33 agent's own tree /Volumes/rp4build/wt-33 and obj
#   dir obj-33.  Base = rp4pro-boot31 built in the same tree and obj dir first (build33.sh 31b; save-ctl-31b.sh -> ctl-31b-*),
#   so the objects compare byte for byte; 31b is compared with image 31's own build (obj-31, read only); the 32dp parts are
#   compared with image 32dp's build (obj-32dp and its tarball, read only).  The common checks (SLEEP=1, USB=1; cmdline with
#   eem=2) plus the 33 block (Z33=1, check33-block.sh).  Every new test is run once on something that must fail it.
# What follows is check31.sh's text (its history notes kept).
# check31.sh = check30.sh (copy made 2026-12-05 by the image-31 agent; check30.sh / check28a.sh are not edited) + the 31 variant:
# 31 = image 30 + the SVS/EEM code of 28e + 28a (cherry-picks of cd61f702f and 63dd92aaa) + the image-31 rule change (the 100 mV
#   rule -> a 200 mV nonsense bound in the EEM object and in the driver's own check; the LIMITVALS line INFO, no longer an apply
#   blocker) + rp4pro_31.config (firstboot31, mediatek_cpufreq_mcupm.eem=2), built by build31.sh 31 in the image-31 agent's own
#   tree /Volumes/rp4build/wt-31 and obj dir obj-31.  Base = rp4pro-boot30 built in the same tree and obj dir first (build31.sh
#   30s; save-ctl-30s.sh -> ctl-30s-*), so the objects compare byte for byte; 30s is compared with image 30's own build (obj-chg,
#   read only).  The common checks (SLEEP=1, USB=1; cmdline with eem=2) plus the 31 block (Z31=1, check31-block.sh +
#   check31-objs.sh): release = HEAD; branch = 30 + the 2 picks (patch-id) + the rule commit + the marker; source = 28a's except
#   the listed rule lines; fragment / .config / cmdline / cpio = 30's + the intended lines; dtb = 30's, svs disabled; vmlinux.a =
#   30s's + the EEM object, every other member identical or explained; both cpufreq objects compared function by function with
#   28a's (obj-svs, read only, copied to ctl-28a-cpufreq/); FP/SIMD 0 with positive controls; symbols / modules = 30's; host
#   tests apply-ut31 / eem-ut31 (28e's real values accepted) with mutant controls.  Every new test is run once on something that
#   must fail it.
# What follows is check30.sh's text (its history notes kept).
# check30.sh = check23z2.sh (copy made 2026-12-05 by the image-30 agent; check23z2.sh is not edited) + the 30 variant:
# 30 = image 29i + rp4pro-sgm41513 (drivers/power/supply/rp4pro-sgm41513.c, built in: the SGM41513 second charger at i2c3 0x1a
#   put into a fixed safe state at probe, CHG_CONFIG 0 / watchdog off / VREG 4.208 V) + DT child charger@1a + rp4pro_30.config
#   (marker firstboot30), built by build30.sh 30 in the image-30 agent's own tree /Volumes/rp4build/wt-chg and obj dir obj-chg.
#   Base = rp4pro-boot29i built in the same tree and obj dir first (build30.sh 29is; save-ctl-29is.sh -> ctl-29is-*), so the
#   objects compare byte for byte; 29is is compared with image 29i's own build (obj-23z, read only).  The common checks
#   (SLEEP=1, USB=1) plus the 30 block (Z30=1, check30-block.sh): release = HEAD; branch = 29i + the 3 named commits; Kconfig /
#   Makefile added lines only; the driver run against an emulated register file (9 scenarios, exact writes; 4 mutants fail);
#   its undefined symbols whitelisted (no GPIO / IRQ / power_supply); DT change = comments + the child node; fragment /
#   .config / cmdline / cpio = 29i's except the intended lines; dtb = 29is's + exactly charger@1a; vmlinux.a = 29is's + the
#   new object, every other member identical or explained; FP/SIMD 0 with positive controls; vmlinux symbols and modules =
#   29is's.  Every new test is run once on something that must fail it.
# What follows is check23z2.sh's text (its history notes kept).
# check23z2.sh = check23x.sh + the 23z2 variant (copy made 2026-12-04, check23x.sh left untouched): 23z's checks
# (SLEEP=1) on obj-23z rebuilt in place from branch rp4pro-boot23z2, plus: release = HEAD, branch = 23z + 3 commits
# touching only cpuidle-psci.c, timer-mediatek.c and rp4pro_23z2.config, both test-aid parameters built in and not on
# the cmdline, .config = 23z's except the marker and the cpio path (config-23z.txt = obj-23z/.config saved by run23z2.sh before the build).
# 26z (added 2026-12-05): image 26 + the six sleep commits of 23z / 23z2 + marker firstboot26z, built by build23z2.sh 26z in
#   wt-boot23z / obj-23z.  SLEEP=1 and USB=1 checks of this script, plus the 26z block (Z26=1, near the end): release = HEAD,
#   branch = rp4pro-boot26 + 7 (the 6 picks = 23z's 4 sleep commits + 23z2's 2 by patch-id and message, the 3 C files =
#   23z2's, last = marker only), exported series, fragment / .config / cmdline / cpio = 26's except marker / cpio path /
#   VARIANT, board dtb = 26's except the two sleep DT commits (node diff, same change as 23 -> 23z2), sleep items present in
#   the built objects / modinfo / vmlinux / dtb and absent from the 26 build's (negative control: the same test on 26's
#   control files must find none), mtk_drm_crtc.o without FP/SIMD (decoded + tools/stress/simdscan.py, positive controls
#   obj-23's pre-fix object and aes-neonbs-core.o) and identical to 26's, no FP/SIMD in the changed objects, every other
#   vmlinux.a member = the 26 build's (ctl-26-builtin/; debug info stripped, obj/tree paths of the same length mapped) or
#   explained, every module = image 26's except .modinfo release and build-id.
# 27z (added 2026-12-05): image 27 (26 + display LK takeover) + the same six sleep commits (cherry-picked from rp4pro-boot26z)
#   + marker firstboot27z, built by build23z2.sh 27z in wt-boot23z / obj-23z.  The 26z block runs with base BV=27 instead of
#   26 (branch = rp4pro-boot27 + 7, the 6 picks = 26z's and 23z / 23z2's by patch-id and message; fragment / .config /
#   cmdline / cpio = 27's except marker; dtb = 27's + the sleep DT change; sleep items absent from 27's objects; every
#   vmlinux.a member = the 27 build's (ctl-27-builtin/, copied read-only from obj-23u) or explained; modules = 27's), plus
#   the 27z block (Z27=1): the display fix of 27 still in mtk_drm_crtc.o / mtk_dsi.o / vmlinux (symbols, calls, strings,
#   control flow; controls: the 26 build's objects and vmlinux fail), both objects = 27's, no FP/SIMD in them or any
#   changed object (encodings + simdscan.py, positive controls), and = 26z where the two images should agree (board dtb,
#   builtin modinfo, sleep objects; ctl-26z-* saved from obj-23z before the rebuild).
# 28 (added 2026-12-05): image 27z + the MCUPM boot handshake / CPU-off idle states on by default
#   (drivers/soc/mediatek/mtk-mcupm-lp.c, CONFIG_MTK_MCUPM_LP=y) + marker firstboot28, built by build23z2.sh 28 in wt-boot23z /
#   obj-23z.  The common checks (SLEEP=1, USB=1) plus the 28 block (Z28=1): release = HEAD, branch = rp4pro-boot27z + the 2
#   named commits touching only Kconfig / Makefile / mtk-mcupm-lp.c and rp4pro_28.config, exported series; .config = 27z's
#   except marker / cpio path + CONFIG_MTK_MCUPM_LP=y; cmdline / cpio = 27z's except marker / VARIANT; board dtb, every module,
#   every vmlinux.a member (except the release / marker / payload ones, each explained) byte-identical to 27z's (ctl-27z-*,
#   saved by save-ctl-27z.sh); the new code (modinfo params, strings, symbols, calls, .data defaults, the handshake store
#   order, the gate's control flow in vmlinux) present, and absent from the 27z build; no FP/SIMD in the new or any changed
#   object (encodings + simdscan.py, positive controls).  Every new test is run once on something that must fail it.
# 29 (added 2026-12-05): image 28 + the fan default (pwm-fan duty = max(pwm1, cooling floor); DT QUIET 77 at boot, one 90 C
#   emergency trip on cpu-big0..3 / gpu0..1) + the board NTC zone (AUXADC + ntc_thermistor built in) + marker firstboot29,
#   built by build23z2.sh 29 in wt-boot23z / obj-23z.  The common checks plus the 29 block (Z29=1): release = HEAD, branch =
#   rp4pro-boot28 + the 3 named commits (fan: pwm-fan.c + 3 DT files, rp4pro.dts comments only; board zone: thermal.dtsi;
#   marker: rp4pro_29.config), exported series; .config = 28's except marker / cpio path / AUXADC m -> y / NTC -> y; cmdline /
#   cpio = 28's except marker / VARIANT; dtb = 28's except the fan / thermal / AUXADC nodes (structured dtb compare, phandle
#   renumbering accepted only for the same target path; normalized and raw dtc diffs written to dt29.diff / dt29-raw.diff);
#   the new code (log string, the max() csel in both pwm-fan paths, the two drivers built in) present and absent from the 28
#   build; vmlinux.a = 28's + the two drivers, every other member = 28's or explained (chopin-dtb.o = the new dtb, pwm-fan.o,
#   payload / release ones); no FP/SIMD in any changed or new object (encodings + simdscan.py, positive controls); modules
#   = 28's.  Every new test is run once on something that must fail it.
# 29i (added 2026-12-05): image 29 + the i2c3 bus enabled for userspace reads of the SGM41513 charger at 0x1a (DT only: &i2c3
#   okay, clocks imp_iic_wrap_e / APDMA / infra_ao I2C3, pins GPIO160/161; NO child node, no driver, GPIO127 / GPIO5 untouched)
#   + marker firstboot29i, built by build23z2.sh 29i in wt-boot23z / obj-23z.  The common checks plus the 29i block (Z29I=1):
#   release = HEAD, branch = rp4pro-boot29 + the 2 named commits (rp4pro.dts additions = exactly the &pio i2c3-pins group and
#   the &i2c3 override; rp4pro_29i.config = 29's + marker), exported series; no adapter class on i2c-mt65xx (no detect scan);
#   .config = 29's except marker / cpio path; cmdline / cpio = 29's except marker / VARIANT; dtb = 29's except the i2c3
#   properties and the new pins group (structured compare, exact values, no i2c3 child, no GPIO5 / GPIO127 pinmux or
#   reference); vmlinux.a members = 29's, every member byte-identical except chopin-dtb.o (= the new dtb) and the release /
#   payload ones (each explained), the i2c / clock / pinctrl objects named one by one; no FP/SIMD in any changed or i2c path
#   object (encodings + simdscan.py, positive controls); vmlinux symbols and modules = 29's.  Every new test is run once on
#   something that must fail it.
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
#   23u3 = image 23u2 + the TCPC power-status alert unmasked (build23.sh 23u3; branch rp4pro-boot23u3 in wt-boot23u, obj-23u
#         rebuilt in place, own release + tarball; all 23u2 checks, and the alert checks: branch = 23u2 + 2 commits touching
#         only tcpci_mt6360.c and rp4pro_23u3.config, cmdline = 23u2's with the marker changed, embedded cpio = 23u2's except
#         /init's VARIANT, tcpci_mt6360.ko writes ALERT_MASK (0x12) = 0x7f in mt6360_tcpc_probe (disassembly; 23u2's module
#         writes 0x7d: control) and carries the "alert mask" log string.  FINDINGS U4/U5)
# Everything below is check23.sh's list:
#   CPU DVFS mode=1, no governor/trace on the cmdline, schedutil default, the 21v driver strings, NO MT6360 led-controller.
#   header vs stock (only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL, kernel gzip FLG 0),
#   packed ramdisk = initramfs-tiny.cpio, packed kernel = obj Image, kernel_size + ramdisk_size <= 25 MiB,
#   embedded cpio = initramfs-<V>.cpio, minimal (no modules/firmware), scripts byte-identical to the sources,
#   Image cmdline marker firstboot<V>, tarball sha256 + layout + vermagic + depmod -e clean (+ UFS),
#   Wi-Fi/BT firmware sums, panfrost/clock/gamepad params, embedded DT nodes.
set -e
V=$1; R=/Volumes/rp4build/out-rp4pro; P=/Volumes/external2/rp4pro
Z2=0; Z26=0; Z27=0; Z28=0; Z29=0; Z29I=0; Z30=0; Z31=0; Z33=0; BV=26; EEMCL=
case "$V" in
23s) USB=0; SD=1; SLEEP=0; FIX=0; INIT=v7; K=/Volumes/rp4build/wt-boot23; TV=23; OV=23s ;;
23z) USB=0; SD=0; SLEEP=1; FIX=0; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=23z; OV=23z ;;
23u2) USB=1; SD=0; SLEEP=0; FIX=1; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23u2; OV=23u ;;
23u3) USB=1; SD=0; SLEEP=0; FIX=1; ALERT=1; NC=4; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=23u3; OV=23u ;;
23z2) USB=0; SD=0; SLEEP=1; FIX=0; Z2=1; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=23z2; OV=23z ;;
26z) USB=1; SD=0; SLEEP=1; FIX=0; Z26=1; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=26z; OV=23z ;;
27z) USB=1; SD=0; SLEEP=1; FIX=0; Z26=1; Z27=1; BV=27; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=27z; OV=23z ;;
28) USB=1; SD=0; SLEEP=1; FIX=0; Z28=1; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=28; OV=23z ;;
29) USB=1; SD=0; SLEEP=1; FIX=0; Z29=1; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=29; OV=23z ;;
29i) USB=1; SD=0; SLEEP=1; FIX=0; Z29I=1; INIT=v6; K=/Volumes/rp4build/wt-boot23z; TV=29i; OV=23z ;;
30) USB=1; SD=0; SLEEP=1; FIX=0; Z30=1; INIT=v6; K=/Volumes/rp4build/wt-chg; TV=30; OV=chg ;;
31) USB=1; SD=0; SLEEP=1; FIX=0; Z31=1; EEMCL=' mediatek_cpufreq_mcupm.eem=2'; INIT=v6; K=/Volumes/rp4build/wt-31; TV=31; OV=31 ;;
33) USB=1; SD=0; SLEEP=1; FIX=0; Z33=1; EEMCL=' mediatek_cpufreq_mcupm.eem=2'; INIT=v6; K=/Volumes/rp4build/wt-33; TV=33; OV=33 ;;
*) echo "variant must be 23s, 23z, 23u2, 23u3, 23z2, 26z, 27z, 28, 29, 29i, 30, 31 or 33"; exit 1 ;;
esac
ALERT=${ALERT:-0}; NC=${NC:-2}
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
	test "$(git -C $K rev-list --count rp4pro-boot23u2..HEAD)" = 2 && test "$(git -C $K merge-base rp4pro-boot23u2 HEAD)" = "$(git -C $K rev-parse rp4pro-boot23u2)" \
		|| { echo "FAIL: branch is not 23u2 + 2"; exit 1; }
	FL=$(git -C $K diff --name-only rp4pro-boot23u2 HEAD | LC_ALL=C sort | tr '\n' ' ')
	test "$FL" = "arch/arm64/configs/rp4pro_23u3.config drivers/usb/typec/tcpm/tcpci_mt6360.c " || { echo "FAIL: 23u2..23u3 touches: $FL"; exit 1; }
	echo "rp4pro-boot23u3 = rp4pro-boot23u2 + 2 commits, files: $FL($(git -C $K diff --stat rp4pro-boot23u2 HEAD | tail -1 | sed 's/^ *//'))"
	test "$(git -C $K show rp4pro-boot23u2:arch/arm64/configs/rp4pro_23u2.config | grep '^CONFIG_CMDLINE=' | sed 's/rp4pro=firstboot23u2 /rp4pro=firstboot23u3 /')" = "$(grep '^CONFIG_CMDLINE=' $K/arch/arm64/configs/rp4pro_23u3.config)" \
		&& test "$(grep -c '^CONFIG_' $K/arch/arm64/configs/rp4pro_23u3.config)" = 1 \
		&& echo "rp4pro_23u3.config: only CONFIG_CMDLINE, = 23u2's with the marker firstboot23u3" || { echo "FAIL: rp4pro_23u3.config differs from 23u2's by more than the marker"; exit 1; }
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
strings $O/arch/arm64/boot/Image | grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=1$EEMCL modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core rp4pro.netroot=0" \
	&& echo "Image cmdline: rp4pro=firstboot$V mode=1$EEMCL + UFS blacklist" || { echo "FAIL: Image cmdline"; exit 1; }
CL=$(strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot$V " | head -1)
echo "$CL" | grep -E -q 'cpufreq.default_governor|mediatek_cpufreq_mcupm.trace' && { echo "FAIL: cmdline sets a governor or trace"; exit 1; }
test "$(echo "$CL" | grep -o 'mediatek_cpufreq_mcupm.mode=[0-9]' | wc -l)" = 1 || { echo "FAIL: cpufreq mode count"; exit 1; }
grep -q '^CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y' $O/.config && grep -q '^CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM=y' $O/.config \
	&& echo "cmdline: no governor/trace override; .config: schedutil default, MCUPM cpufreq built in" || { echo "FAIL: governor/driver config"; exit 1; }
for s in 'trace budget used up' 'NOT FOLLOWED' 'ABOVE THE VENDOR MAXIMUM' 'target policy%u: %u -> %u kHz, idx %u'; do
	strings $O/arch/arm64/boot/Image | grep -q "$s" || { echo "FAIL: Image lacks the 21v diagnostics string '$s'"; exit 1; }
done
if [ $Z31 = 1 ] || [ $Z33 = 1 ]; then
	# 31's (and 33's) driver = 28a's (the 28e hook + the 28a apply step) with the rule lines changed: checked line by line in the 31 block
	git -C $K show rp4pro-boot30:drivers/cpufreq/mediatek-cpufreq-mcupm.c | cmp - /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c \
		&& git -C $K show rp4pro-boot28:drivers/cpufreq/mediatek-cpufreq-mcupm.c | cmp - /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c \
		&& echo "MCUPM driver: 30's = 28's = 21v's; 31's changes (the 28e/28a picks + the rule lines) are checked in the 31 block" || { echo "FAIL: 30 driver base"; exit 1; }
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
if [ $Z2 = 1 ]; then
	# 23z2 = 23z + two default-off test aids (research/suspend.md s9)
	test "$REL" != "$(cat rel-23z.txt)" || { echo "FAIL: 23z2 release equals image 23z's"; exit 1; }
	test "$(git -C $K branch --show-current)" = rp4pro-boot23z2 || { echo "FAIL: $K is not on rp4pro-boot23z2"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "23z2 release = HEAD of rp4pro-boot23z2 ($H), differs from 23's and 23z's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	test "$(git -C $K rev-list --count rp4pro-boot23z..HEAD)" = 3 && test "$(git -C $K merge-base rp4pro-boot23z HEAD)" = "$(git -C $K rev-parse rp4pro-boot23z)" \
		&& echo "rp4pro-boot23z2 = rp4pro-boot23z + 3 commits: $(git -C $K diff --stat rp4pro-boot23z HEAD | tail -1 | sed 's/^ *//')" || { echo "FAIL: branch is not 23z + 3"; exit 1; }
	test "$(git -C $K diff --name-only rp4pro-boot23z HEAD | LC_ALL=C sort | tr '\n' ' ')" = "arch/arm64/configs/rp4pro_23z2.config drivers/clocksource/timer-mediatek.c drivers/cpuidle/cpuidle-psci.c " \
		|| { echo "FAIL: 23z2 touches other files: $(git -C $K diff --name-only rp4pro-boot23z HEAD | tr '\n' ' ')"; exit 1; }
	tr '\0' '\n' < $BI | grep -q '^cpuidle_psci.parm=s2idle_trace:' || { echo "FAIL: cpuidle_psci.s2idle_trace param missing"; exit 1; }
	tr '\0' '\n' < $BI | grep -q '^timer_mediatek.parm=s2idle_wake_ms:' || { echo "FAIL: timer_mediatek.s2idle_wake_ms param missing"; exit 1; }
	tr '\0' '\n' < $BI | grep -q '^timer_mediatek.parmtype=s2idle_wake_ms:uint' || { echo "FAIL: s2idle_wake_ms is not uint"; exit 1; }
	strings $O/vmlinux | grep -q 's2idle: cpu%u -> state%d' && strings $O/vmlinux | grep -q 'system timer wake alarm fired' || { echo "FAIL: vmlinux lacks the test-aid strings"; exit 1; }
	strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot$V " | grep -E -q 's2idle_trace|s2idle_wake_ms' && { echo "FAIL: cmdline switches a test aid on"; exit 1; }
	D=$(diff <(grep -v -E '^CONFIG_(CMDLINE|INITRAMFS_SOURCE)=' $R/config-23z.txt) <(grep -v -E '^CONFIG_(CMDLINE|INITRAMFS_SOURCE)=' $O/.config) || true)
	test -z "$D" && grep -q '^CONFIG_INITRAMFS_SOURCE="/Volumes/rp4build/out-rp4pro/initramfs-23z2.cpio"' $O/.config \
		&& echo ".config = image 23z's except CONFIG_CMDLINE (marker firstboot23z2) and CONFIG_INITRAMFS_SOURCE (initramfs-23z2.cpio)" || { echo "FAIL: .config differs from 23z's:"; echo "$D" | head; exit 1; }
	echo "23z2: cpuidle_psci.s2idle_trace + timer_mediatek.s2idle_wake_ms built in, both default 0 (not on the cmdline)"
fi
if [ $Z26 = 1 ]; then
	# 26z = image 26 + the deep-sleep commits of 23z (4) and 23z2 (2) + marker (research/suspend.md s9)
	# 27z = image 27 + the same six commits (picked from 26z) + marker: everything below with BV=27 for 26
	test "$V" = "${BV}z" || { echo "FAIL: variant $V is not base $BV + z"; exit 1; }
	SRC="drivers/cpuidle/cpuidle-psci.c drivers/clocksource/timer-mediatek.c drivers/watchdog/mtk_wdt.c"
	DTS0=arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro.dts
	for r in 26 23z2 27 26z; do
		[ $r = $V ] && continue; test -s rel-$r.txt || continue
		test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: $V release equals image $r's"; exit 1; }
	done
	test "$(git -C $K branch --show-current)" = rp4pro-boot$V || { echo "FAIL: $K is not on rp4pro-boot$V"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "$V release = HEAD of rp4pro-boot$V ($H), differs from 26's, 23z2's, 27's and 26z's (those that exist)" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	# --- branch: BV + the 6 sleep commits (= 23z's 4 + 23z2's 2; for 27z also = 26z's 6) + the marker
	test "$(git -C $K rev-list --count rp4pro-boot$BV..HEAD)" = 7 && test "$(git -C $K merge-base rp4pro-boot$BV HEAD)" = "$(git -C $K rev-parse rp4pro-boot$BV)" \
		|| { echo "FAIL: branch is not rp4pro-boot$BV + 7"; exit 1; }
	if [ $Z27 = 1 ]; then
		test "$(git -C $K rev-list --count rp4pro-boot26..rp4pro-boot26z)" = 7 && test "$(git -C $K diff --name-only rp4pro-boot26z~1 rp4pro-boot26z)" = arch/arm64/configs/rp4pro_26z.config \
			|| { echo "FAIL: rp4pro-boot26z is not 26 + 6 + marker"; exit 1; }
		Z26P=$(git -C $K rev-list --reverse rp4pro-boot26..rp4pro-boot26z~1)
	fi
	test "$(git -C $K rev-list --count rp4pro-boot23..rp4pro-boot23z)" = 5 && test "$(git -C $K rev-list --count rp4pro-boot23z..rp4pro-boot23z2)" = 3 \
		&& test "$(git -C $K diff --name-only rp4pro-boot23z~1 rp4pro-boot23z)" = arch/arm64/configs/rp4pro_23z.config \
		&& test "$(git -C $K diff --name-only rp4pro-boot23z2~1 rp4pro-boot23z2)" = arch/arm64/configs/rp4pro_23z2.config \
		|| { echo "FAIL: 23z / 23z2 are not 23 + 4 + marker / 23z + 2 + marker"; exit 1; }
	set -- $(git -C $K rev-list --reverse rp4pro-boot23..rp4pro-boot23z~1) $(git -C $K rev-list --reverse rp4pro-boot23z..rp4pro-boot23z2~1)
	test $# = 6 || { echo "FAIL: $# sleep commits in 23z / 23z2"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot$BV..HEAD~1); do
		i=$((i + 1)); m=$1; shift
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git -C $K show $m | git patch-id --stable | cut -d' ' -f1)" \
			&& test "$(git -C $K log -1 --format=%B $c)" = "$(git -C $K log -1 --format=%B $m)" \
			|| { echo "FAIL: commit $i of $BV..$V ($c) is not $m (patch-id / message)"; exit 1; }
		Z26M=
		if [ $Z27 = 1 ]; then
			m2=$(echo $Z26P | tr ' ' '\n' | sed -n ${i}p)
			test -n "$m2" && test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git -C $K show $m2 | git patch-id --stable | cut -d' ' -f1)" \
				&& test "$(git -C $K log -1 --format=%B $c)" = "$(git -C $K log -1 --format=%B $m2)" \
				|| { echo "FAIL: commit $i of 27..27z ($c) is not 26z's $m2 (patch-id / message)"; exit 1; }
			Z26M=" = 26z's $(git -C $K rev-parse --short=9 $m2)"
		fi
		echo "  sleep commit $i: $(git -C $K rev-parse --short=9 $c)$Z26M = $(git -C $K rev-parse --short=9 $m) (patch-id, message): $(git -C $K log -1 --format=%s $c)"
	done
	test $i = 6 || { echo "FAIL: $i sleep commits"; exit 1; }
	FL=$(git -C $K diff --name-only rp4pro-boot$BV HEAD | LC_ALL=C sort | tr '\n' ' ')
	test "$FL" = "$DTS0 arch/arm64/configs/rp4pro_$V.config $(echo $SRC | tr ' ' '\n' | LC_ALL=C sort | tr '\n' ' ')" || { echo "FAIL: $BV..$V touches: $FL"; exit 1; }
	git -C $K diff --quiet rp4pro-boot23z2 HEAD -- $SRC || { echo "FAIL: the three sleep C files differ from 23z2's"; exit 1; }
	for f in $SRC; do git -C $K diff --quiet rp4pro-boot23 rp4pro-boot$BV -- $f || { echo "FAIL: $f changed between 23 and $BV (pick base differs)"; exit 1; }; done
	test "$(git -C $K diff -U0 rp4pro-boot23 rp4pro-boot23z2 -- $DTS0 | grep '^[-+][^-+]')" = "$(git -C $K diff -U0 rp4pro-boot$BV HEAD -- $DTS0 | grep '^[-+][^-+]')" \
		|| { echo "FAIL: the DT change $BV -> $V is not 23 -> 23z2's"; exit 1; }
	if [ $Z27 = 1 ]; then
		git -C $K diff --quiet rp4pro-boot26z HEAD -- $SRC $DTS0 || { echo "FAIL: the sleep files differ from 26z's"; exit 1; }
		git -C $K diff --quiet rp4pro-boot26 rp4pro-boot27 -- $SRC $DTS0 || { echo "FAIL: 26 -> 27 touched a sleep file"; exit 1; }
		test "$(git -C $K diff rp4pro-boot26 rp4pro-boot26z~1)" = "$(git -C $K diff rp4pro-boot27 HEAD~1)" || { echo "FAIL: diff 27..27z~1 != 26..26z~1"; exit 1; }
		echo "27z sleep changes = 26z's: $SRC $DTS0 = rp4pro-boot26z's; diff rp4pro-boot27..HEAD~1 = diff rp4pro-boot26..rp4pro-boot26z~1 byte for byte"
	fi
	test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_$V.config || { echo "FAIL: last commit is not the marker"; exit 1; }
	echo "rp4pro-boot$V = rp4pro-boot$BV ($(git -C $K rev-parse --short=9 rp4pro-boot$BV)) + 7 commits: the 6 sleep commits of 23z / 23z2 + the marker; $SRC = 23z2's byte for byte (none changed 23 -> $BV); $DTS0: same changed lines as 23 -> 23z2; files: $FL($(git -C $K diff --stat rp4pro-boot$BV HEAD | tail -1 | sed 's/^ *//'))"
	test "$(git -C $K show rp4pro-boot$BV:arch/arm64/configs/rp4pro_$BV.config | grep '^CONFIG_' | sed "s/rp4pro=firstboot$BV /rp4pro=firstboot$V /")" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_$V.config | grep '^CONFIG_')" \
		&& test "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_$V.config | grep -c '^CONFIG_')" = 1 \
		&& echo "rp4pro_$V.config: only CONFIG_CMDLINE, = rp4pro_$BV.config's with the marker firstboot$V (no config change for the sleep commits)" || { echo "FAIL: rp4pro_$V.config differs from $BV's by more than the marker"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/$V
	test "$(ls $PD/*.patch | wc -l)" = 7 || { echo "FAIL: $PD does not hold 7 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse rp4pro-boot$BV..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 7 commits (patch-id)"
	# --- controls of the BV build (26: obj-23u is image 27's now; 27: copied from obj-23u) and of the 23z2 build
	for f in ctl-$BV.config ctl-$BV-board.dtb ctl-$BV-modules.builtin.modinfo ctl-$BV-mtk_drm_crtc.o ctl-$BV-vmlinux ctl-$BV-vmlinux.a.list Image-$BV.gz initramfs-$BV.cpio \
		mods/rp4pro-mods-$(cat rel-$BV.txt).tar.gz; do
		test -s $R/$f || { echo "FAIL: control file $f missing"; exit 1; }
	done
	(cd $R && sha256sum -c --quiet ctl-$BV.sha256) || { echo "FAIL: $BV control files changed since they were saved (ctl-$BV.sha256)"; exit 1; }
	(cd $R/ctl-23z2 && sha256sum -c --quiet ../ctl-23z2.sha256) || { echo "FAIL: 23z2 control files changed (ctl-23z2.sha256)"; exit 1; }
	(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-$BV.txt).tar.gz.sha256) || { echo "FAIL: image $BV's tarball"; exit 1; }
	echo "controls: ctl-$BV.sha256 and ctl-23z2.sha256 verify; image $BV's tarball verifies"
	if [ $Z27 = 1 ]; then
		(cd $R && sha256sum -c --quiet ctl-26.sha256 && sha256sum -c --quiet ctl-26z.sha256) || { echo "FAIL: ctl-26 / ctl-26z control files changed"; exit 1; }
		(cd $R/ctl-27-builtin && sha256sum -c --quiet ../ctl-27-builtin.sha256) && (cd $R/ctl-26z-builtin && sha256sum -c --quiet ../ctl-26z-builtin.sha256) \
			|| { echo "FAIL: ctl-27-builtin / ctl-26z-builtin changed since they were saved"; exit 1; }
		test "$(wc -l < $R/ctl-27-builtin.sha256)" = 4638 && test "$(wc -l < $R/ctl-26z-builtin.sha256)" = 4638 || { echo "FAIL: builtin control sums do not list 4638 files"; exit 1; }
		gzip -dc $R/Image-27.gz | strings | grep -q 'rp4pro=firstboot27 ' || { echo "FAIL: Image-27.gz is not firstboot27"; exit 1; }
		if gzip -dc $R/Image-27.gz | cmp -s - $R/obj-23u/arch/arm64/boot/Image && cmp -s $R/ctl-27-vmlinux $R/obj-23u/vmlinux && cmp -s $R/ctl-27.config $R/obj-23u/.config; then
			echo "controls: obj-23u still holds image 27's build (Image = Image-27.gz) and ctl-27-vmlinux / ctl-27.config = its files"
		else
			echo "note: obj-23u changed since ctl-27-* were copied; the check uses ctl-27-* (sums verified)"
		fi
		echo "controls: ctl-26.sha256, ctl-26z.sha256, ctl-27-builtin.sha256 (4638 files), ctl-26z-builtin.sha256 (4638) verify"
	fi
	# --- configuration, command line, cpio: 26's
	WANT=$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)
	D=$(diff $R/ctl-$BV.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
	test "$D" = "$WANT" && test "$(diff $R/ctl-$BV.config $O/.config | grep -c '^[<>]')" = 4 \
		&& test "$(diff $R/ctl-$BV.config $O/.config | grep '^[<>]' | sed -e 's/^[<>] //' -e "s/rp4pro=firstboot${BV}z\{0,1\} /rp4pro=firstbootX /" -e "s#/initramfs-${BV}z\{0,1\}\.cpio\"#/initramfs-X.cpio\"#" | sort -u | wc -l)" = 2 \
		&& echo ".config = the $BV build's (ctl-$BV.config) except CONFIG_CMDLINE (marker only) + CONFIG_INITRAMFS_SOURCE (initramfs-$BV -> -$V.cpio)" || { echo "FAIL: .config diff vs ctl-$BV.config: $D"; exit 1; }
	test "$(echo "$CL" | sed "s/rp4pro=firstboot$V /rp4pro=firstboot$BV /")" = "$(gzip -dc $R/Image-$BV.gz | strings | grep "rp4pro=firstboot$BV " | head -1)" \
		&& echo "Image cmdline = image $BV's (from Image-$BV.gz) with only the marker changed" || { echo "FAIL: cmdline differs from $BV's beyond the marker"; exit 1; }
	mkdir $X/cpio26 && (cd $X/cpio26 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-$BV.cpio)
	DC=$(diff -rq $X/cpio26 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio26/init and $X/cpio/init differ;" && test "$(diff $X/cpio26/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio26/init $X/cpio/init | grep '^[<>]' | grep -v -E "VARIANT=($BV|$V)" \
		&& echo "embedded cpio = image $BV's except /init's two VARIANT lines ($BV -> $V)" || { echo "FAIL: cpio differs from $BV's: $DC"; exit 1; }
	# --- board DT: BV's + the two sleep DT commits, and the same change as 23 -> 23z2
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != mt6893-retroid-rp4pro-drm-gpu-audio.dtb"; exit 1; }
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-$BV-board.dtb > $X/board26.dts
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/obj-23/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb > $X/board23.dts
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-23z2/rp4pro-drm-gpu-audio-board.dtb > $X/board23z2.dts
	echo "board dtb: $BV ($(stat -c %s $R/ctl-$BV-board.dtb) B) -> $V ($(stat -c %s $B) B); dtc diff:"
	diff -u $X/board26.dts $DTS | tail -n +3 | sed 's/^/    /' || true
	python3 -I - $X/board26.dts $DTS $X/board23.dts $X/board23z2.dts "$BV -> $V" <<'PYDT'
import re, sys
def parse(p):
    nodes, path, order = {}, [], []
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
IDLE = ['cpuoff_l', 'cpuoff_b', 'clusteroff_l', 'clusteroff_b', 'mcusysoff', 's2idle']
def sleepdiff(pa, pb, tag):
    a, oa = parse(pa); b, ob = parse(pb)
    new = [k for k in ob if k not in a]
    gone = [k for k in oa if k not in b]
    if gone or new != ['rp4-clk13m']:
        sys.exit('FAIL: dtb %s: nodes removed %r / added %r (want only rp4-clk13m added)' % (tag, gone, new))
    if [k for k in ob if k != 'rp4-clk13m'] != oa:
        sys.exit('FAIL: dtb %s: node order differs' % tag)
    # dtc numbers phandles in tree order, so the new clock node renumbers the later ones: map them by node path
    def phs(n, o):
        out = {}
        for k in o:
            p = [l for l in n[k] if l.startswith('phandle = ')]
            if p:
                out[k] = int(p[0].split('<')[1].split('>')[0], 16)
        return out
    pa_, pb_ = phs(a, oa), phs(b, ob)
    if sorted(pa_) != sorted(k for k in pb_ if k != 'rp4-clk13m') or 'rp4-clk13m' not in pb_:
        sys.exit('FAIL: dtb %s: nodes with a phandle differ' % tag)
    f = {pa_[k]: pb_[k] for k in pa_}
    if len(set(pb_.values())) != len(pb_):
        sys.exit('FAIL: dtb %s: duplicate phandles' % tag)
    phv = '0x%x' % pb_['rp4-clk13m']
    renum = sum(1 for k in f if f[k] != k)
    want = ['compatible = "fixed-clock";', '#clock-cells = <0x00>;', 'clock-frequency = <0xc65d40>;', 'clock-output-names = "clk13m";', 'phandle = <%s>;' % phv]
    if b['rp4-clk13m'] != want:
        sys.exit('FAIL: dtb %s: rp4-clk13m = %r' % (tag, b['rp4-clk13m']))
    nmap = [0]
    def lmap(la, lb):
        # la (old) and lb (new) the same property once phandles are mapped: every <cell> token equal or the mapped phandle
        if la == lb:
            return True
        ta, tb = re.split(r'(0x[0-9a-f]+)', la), re.split(r'(0x[0-9a-f]+)', lb)
        if len(ta) != len(tb):
            return False
        for i, (x, y) in enumerate(zip(ta, tb)):
            if x == y:
                continue
            if i % 2 == 0 or '<' not in ''.join(ta[:i]) or int(x, 16) not in f or f[int(x, 16)] != int(y, 16):
                return False
        nmap[0] += 1
        return True
    def same(xa, xb):
        return len(xa) == len(xb) and all(lmap(p, q) for p, q in zip(xa, xb))
    st = [k for k in oa if '"arm,idle-state"' in ' '.join(a[k])]
    if len(st) != 6:
        sys.exit('FAIL: dtb %s: %d arm,idle-state nodes' % (tag, len(st)))
    for k in st:
        if 'linux,s2idle-state;' in a[k] or not same(a[k] + ['linux,s2idle-state;'], b[k]) or 'linux,cpuidle-default-off;' not in b[k]:
            sys.exit('FAIL: dtb %s: idle state %s: %r -> %r' % (tag, k, a[k], b[k]))
    t = [k for k in oa if k.startswith('sys_timer@10017000')]
    if len(t) != 1:
        sys.exit('FAIL: dtb %s: sys_timer nodes %r' % (tag, t))
    t = t[0]
    rest_a = [l for l in a[t] if not l.startswith(('compatible = ', 'reg-names = ', 'clocks = '))]
    rest_b = [l for l in b[t] if not l.startswith(('compatible = ', 'clocks = '))]
    if not same(rest_a, rest_b) or 'compatible = "mediatek,mt6893-timer", "mediatek,mt6765-timer";' not in b[t] \
            or 'clocks = <%s>;' % phv not in b[t] or any(l.startswith('reg-names') for l in b[t]):
        sys.exit('FAIL: dtb %s: sys_timer %r -> %r' % (tag, a[t], b[t]))
    other = [k for k in oa if k not in st and k != t and not same(a[k], b[k])]
    if other:
        sys.exit('FAIL: dtb %s: nodes changed beyond the idle states and the sys_timer: %r' % (tag, other[:10]))
    return len(ob), st, t, phv, a[t], b[t], renum, nmap[0]
n, st, t, phv, ta, tb, rn, nm = sleepdiff(sys.argv[1], sys.argv[2], sys.argv[5])
n2, st2, t2, phv2, ta2, tb2, rn2, nm2 = sleepdiff(sys.argv[3], sys.argv[4], '23 -> 23z2')
print('dtb ' + sys.argv[5] + ': %d nodes, same names and order plus rp4-clk13m (fixed-clock 13 MHz "clk13m", phandle %s); dtc numbers phandles in tree order, so %d later phandles moved up by one and %d property lines differ only by such a mapped phandle cell; the 6 idle states (%s) gained linux,s2idle-state (default-off kept); %s: %r -> %r; every other node and property identical up to the phandle map'
      % (n, phv, rn, nm, ', '.join(k.split('/')[-1] for k in st), t, ta, tb))
print('dtb 23 -> 23z2 (the images the commits came from, same test): passes too (%d nodes, phandle %s, %d phandles renumbered, %d lines mapped)' % (n2, phv2, rn2, nm2))
PYDT
	# --- the sleep items: present in this build, absent from the BV build (negative control on BV's files)
	cat > $X/sleepitems.py <<'PYSL'
import re, subprocess, sys
# sleepitems.py <cpuidle-psci.o> <timer-mediatek.o> <mtk_wdt.o> <builtin.modinfo> <vmlinux> <board dts>: count the sleep items present
co, to, wo, mi, vm, dts = sys.argv[1:7]
def strs(p):
    return subprocess.run(['strings', '-a', p], capture_output=True, text=True, check=True).stdout.split('\n')
def syms(p):
    return set(l.split()[-1] for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n') if l.strip())
mod = open(mi, 'rb').read().split(b'\0')
d = open(dts).read()
s_co, s_to, s_wo, s_vm = strs(co), strs(to), strs(wo), strs(vm)
y_co, y_to, y_wo, y_vm = syms(co), syms(to), syms(wo), syms(vm)
items = [
    ('modinfo cpuidle_psci.parm=s2idle_trace', any(x.startswith(b'cpuidle_psci.parm=s2idle_trace:') for x in mod)),
    ('modinfo timer_mediatek.parm=s2idle_wake_ms (uint)', b'timer_mediatek.parmtype=s2idle_wake_ms:uint' in mod),
    ('modinfo mtk_wdt.parm=sleep_guard (bool)', b'mtk_wdt.parmtype=sleep_guard:bool' in mod),
    ('cpuidle-psci.o: "linux,s2idle-state" + psci_enter_s2idle_flat', 'linux,s2idle-state' in s_co and 'psci_enter_s2idle_flat' in y_co),
    ('cpuidle-psci.o: s2idle trace strings + __param_s2idle_trace', any('s2idle: cpu%u -> state%d' in x for x in s_co) and '__param_s2idle_trace' in y_co),
    ('timer-mediatek.o: "system timer wake alarm fired" + __param_s2idle_wake_ms', any('system timer wake alarm fired' in x for x in s_to) and '__param_s2idle_wake_ms' in y_to),
    ('mtk_wdt.o: __param_sleep_guard', '__param_sleep_guard' in y_wo),
    ('vmlinux: psci_enter_s2idle_flat, __param_s2idle_trace, __param_s2idle_wake_ms, __param_sleep_guard',
     {'psci_enter_s2idle_flat', '__param_s2idle_trace', '__param_s2idle_wake_ms', '__param_sleep_guard'} <= y_vm),
    ('vmlinux: the trace and wake alarm strings', any('s2idle: cpu%u -> state%d' in x for x in s_vm) and any('system timer wake alarm fired' in x for x in s_vm)),
    ('dtb: 6x linux,s2idle-state', d.count('linux,s2idle-state;') == 6),
    ('dtb: sys_timer@10017000 mediatek,mt6765-timer + rp4-clk13m', 'mediatek,mt6765-timer' in d and 'rp4-clk13m {' in d),
]
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYSL
	OB=$O; CB=$R/ctl-$BV-builtin
	python3 -I $X/sleepitems.py $OB/drivers/cpuidle/cpuidle-psci.o $OB/drivers/clocksource/timer-mediatek.o $OB/drivers/watchdog/mtk_wdt.o $BI $O/vmlinux $DTS > $X/sl26z.txt
	python3 -I $X/sleepitems.py $CB/drivers/cpuidle/cpuidle-psci.o $CB/drivers/clocksource/timer-mediatek.o $CB/drivers/watchdog/mtk_wdt.o $R/ctl-$BV-modules.builtin.modinfo $R/ctl-$BV-vmlinux $X/board26.dts > $X/sl26.txt
	echo "sleep items in this build ($V):"; cat $X/sl26z.txt
	echo "the same test on the $BV build's files (ctl-$BV-*; negative control, must find none):"; cat $X/sl26.txt
	grep -qx 'PRESENT 11 OF 11' $X/sl26z.txt || { echo "FAIL: sleep items missing from the $V build"; exit 1; }
	grep -qx 'PRESENT 0 OF 11' $X/sl26.txt || { echo "FAIL: control: the $BV build already has sleep items (the test cannot tell the two apart)"; exit 1; }
	python3 -I - $O/vmlinux <<'PYBSS'
import subprocess, sys
want = {'psci_s2idle_trace', 's2idle_wake_ms', 'sleep_guard'}
got = {}
for l in subprocess.run(['nm', sys.argv[1]], capture_output=True, text=True, check=True).stdout.split('\n'):
    f = l.split()
    if len(f) == 3 and f[2] in want:
        got.setdefault(f[2], []).append(f[1])
if sorted(got) != sorted(want) or any(v != ['b'] for v in got.values()):
    sys.exit('FAIL: test-aid variables in vmlinux: %r (want each once in .bss = 0 at boot)' % got)
print('vmlinux: psci_s2idle_trace, s2idle_wake_ms, sleep_guard each once, in .bss (0 at boot: no trace, no SYST alarm, no guard until written)')
PYBSS
	strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot$V " | grep -E -q 's2idle_trace|s2idle_wake_ms|sleep_guard' && { echo "FAIL: cmdline switches a test aid on"; exit 1; }
	echo "cmdline: no s2idle_trace / s2idle_wake_ms / sleep_guard (all off at boot)"
	# --- FP/SIMD: the 23f display fix (mtk_drm_crtc.o) and every changed object
	DC=drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o
	NS=$(simd_count $O/$DC); NS23=$(simd_count $R/obj-23/$DC); NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o)
	test "$NS" = 0 && test "$NS23" -gt 0 && test "$NCT" -gt 0 \
		&& echo "mtk_drm_crtc.o: no instruction touches a FP/SIMD/SVE register (decoded from the encodings); positive controls: image 23's pre-fix object $NS23, aes-neonbs-core.o $NCT" \
		|| { echo "FAIL: mtk_drm_crtc.o FP/SIMD $NS (controls 23: $NS23, aes: $NCT)"; exit 1; }
	SS=$(python3 -I $P/tools/stress/simdscan.py $O/$DC $R/obj-23/$DC)
	echo "$SS" | sed 's/^/  simdscan.py: /'
	test "$(echo "$SS" | sed -n 1p | cut -d' ' -f1)" = 0 && test "$(echo "$SS" | sed -n 2p | cut -d' ' -f1)" -gt 0 \
		&& echo "tools/stress/simdscan.py agrees: 0 in this mtk_drm_crtc.o, > 0 in image 23's pre-fix object" || { echo "FAIL: simdscan.py"; exit 1; }
	if [ $Z27 = 1 ]; then
		DD=drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o
		ND=$(simd_count $O/$DD); SD2=$(python3 -I $P/tools/stress/simdscan.py $O/$DD | cut -d' ' -f1)
		test "$ND" = 0 && test "$SD2" = 0 && echo "mtk_dsi.o (27's fix): 0 FP/SIMD/SVE instructions (encodings), 0 by simdscan.py" || { echo "FAIL: mtk_dsi.o FP/SIMD $ND / simdscan $SD2"; exit 1; }
	fi
fi
if [ $Z26 = 1 ]; then
	# --- built-in: every vmlinux.a member against the 26 build's (ctl-26-builtin/).  The two builds ran in different
	# obj dirs / trees whose paths have the same length (obj-23u / obj-23z, wt-boot23u / wt-boot23z) and only the
	# DWARF debug info names them, so both sides are compared with debug info stripped (objcopy --strip-debug) and the
	# 26 side's paths mapped; the sleep objects are compared with the 23z2 build's in full (same tree and obj dir).
	(cd $O && ar t vmlinux.a) > $X/members.txt
	cmp $X/members.txt $R/ctl-$BV-vmlinux.a.list || { echo "FAIL: vmlinux.a member list differs from the $BV build's"; exit 1; }
	mkdir -p $X/sa $X/sb
	: > $X/differ.txt
	for m in $(cat $X/members.txt) init/version-timestamp.o .vmlinux.export.o; do
		cmp -s $R/ctl-$BV-builtin/$m $O/$m && continue
		f=$(echo $m | tr '/' '%')
		objcopy --strip-debug $R/ctl-$BV-builtin/$m $X/sa/$f && objcopy --strip-debug $O/$m $X/sb/$f || { echo "FAIL: objcopy $m"; exit 1; }
		python3 -I -c "import sys; a=open(sys.argv[1],'rb').read().replace(b'obj-23u',b'obj-23z').replace(b'wt-boot23u',b'wt-boot23z'); sys.exit(a != open(sys.argv[2],'rb').read())" $X/sa/$f $X/sb/$f \
			|| echo $m >> $X/differ.txt
	done
	for f in cpuidle-psci timer-mediatek mtk_wdt; do
		m=$(grep "/$f.o$" $X/members.txt); cmp $O/$m $R/ctl-23z2/$f.o || { echo "FAIL: $m differs from the 23z2 build's"; exit 1; }
	done
	echo "sleep objects cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o byte-identical to the 23z2 build's (ctl-23z2/, same sources, same tree and obj dir)"
	python3 -I - $X/sa $X/sb $X/differ.txt $X/members.txt $R/ctl-$BV-board.dtb $B $R/ctl-$BV.config $O/.config $R/initramfs-$BV.cpio $R/initramfs-$V.cpio $(cat rel-$BV.txt) $REL $BV $V <<'PYOBJ'
import gzip, re, struct, subprocess, sys
SA, SB, DIFF, LIST, DTB26, DTBZ, C26, CZ, I26, IZ, R26, RZ, BV, VZ = sys.argv[1:15]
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
        out[n] = dict(type=s[1], flags=s[2], data=d[s[4]:s[4] + s[5]] if s[1] != 8 else b'', size=s[5])
    return out
def norm(b):
    return b.replace(b'obj-23u', b'obj-23z').replace(b'wt-boot23u', b'wt-boot23z')
def pair(m):
    f = m.replace('/', '%')
    a = elf(SA + '/' + f); b = elf(SB + '/' + f)
    for s in a.values():
        s['data'] = norm(s['data'])
    if list(a) != list(b):
        fail('%s: section lists differ' % m)
    for n in a:
        if (a[n]['type'], a[n]['flags']) != (b[n]['type'], b[n]['flags']):
            fail('%s: section %s type/flags differ' % (m, n))
    return a, b
def syms(e):
    st, ss = e['.symtab']['data'], e['.strtab']['data']
    out = []
    for i in range(0, len(st), 24):
        nm, info, oth, shn, val, size = struct.unpack_from('<IBBHQQ', st, i)
        out.append((ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size))
    return out
def secnames(e):
    return list(e)
diff = open(DIFF).read().split()
SLEEP = ['drivers/cpuidle/cpuidle-psci.o', 'drivers/clocksource/timer-mediatek.o', 'drivers/watchdog/mtk_wdt.o']
PAY = {'arch/arm64/kernel/chopin-dtb.o', 'usr/initramfs_data.o', 'kernel/configs.o'}
STR = {'init/version.o', 'init/version-timestamp.o', 'kernel/sys.o', 'kernel/module/main.o', 'drivers/base/firmware_loader/main.o',
       'drivers/of/fdt.o', 'arch/arm64/kernel/pi/idreg-override.pi.o'}
VDSO = 'arch/arm64/kernel/vdso-wrap.o'
want = set(SLEEP) | PAY | STR | {VDSO}
if set(diff) != want:
    fail('differing members %r, expected %r (missing %r, extra %r)' % (sorted(diff), sorted(want), sorted(want - set(diff)), sorted(set(diff) - want)))
mem = open(LIST).read().split()
print('objects: %d vmlinux.a members (same list as the %s build) + version-timestamp.o + .vmlinux.export.o: %d identical to the %s build\'s (debug info stripped, paths mapped), %d differ'
      % (len(mem), BV, len(mem) + 2 - len(diff), BV, len(diff)))
expl = ['%s (sleep source)' % m for m in SLEEP]
def one_sec_payload(m, sec, check, endsym):
    a, b = pair(m)
    other = [n for n in a if a[n]['data'] != b[n]['data'] and n not in sec + ['.symtab']]
    if other:
        fail('%s: sections %r differ beyond the payload' % (m, other))
    check(a, 0); check(b, 1)
    sa, sb = syms(a), syms(b)
    d = [x[0] for x, y in zip(sa, sb) if x != y]
    if len(sa) != len(sb) or any(n not in (endsym, '$d') for n in d) or endsym not in d:
        fail('%s: symbols differ beyond %s: %r' % (m, endsym, d))
    expl.append('%s (%s = the payload; only %s moves)' % (m, '+'.join(sec), endsym))
def ref(p, q, i):
    return open((p, q)[i], 'rb').read()
def chk_dtb(e, i):
    if e['.rodata']['data'] != ref(DTB26, DTBZ, i):
        fail('chopin-dtb.o .rodata is not the board dtb')
def chk_cpio(e, i):
    if gzip.decompress(e['.init.ramfs']['data']) != ref(I26, IZ, i):
        fail('initramfs_data.o payload is not the cpio')
    if struct.unpack('<Q', e['.init.ramfs.info']['data'])[0] != len(e['.init.ramfs']['data']):
        fail('__initramfs_size != payload length')
def chk_cfg(e, i):
    r = e['.rodata']['data']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != ref(C26, CZ, i):
        fail('configs.o payload is not the .config')
one_sec_payload('arch/arm64/kernel/chopin-dtb.o', ['.rodata'], chk_dtb, '_binary_chopin_board_dtb_end')
one_sec_payload('usr/initramfs_data.o', ['.init.ramfs', '.init.ramfs.info'], chk_cpio, '__irf_end')
one_sec_payload('kernel/configs.o', ['.rodata'], chk_cfg, 'kernel_config_data_end')
# vdso image: only the 20-byte GNU build-id of the embedded vdso.so may differ
a, b = pair(VDSO)
other = [n for n in a if a[n]['data'] != b[n]['data'] and n != '.rodata']
x, y = a['.rodata']['data'], b['.rodata']['data']
idx = [i for i in range(min(len(x), len(y))) if x[i] != y[i]]
k = x.find(b'\x04\x00\x00\x00\x14\x00\x00\x00\x03\x00\x00\x00GNU\x00')
if other or len(x) != len(y) or k < 0 or x.find(b'\x04\x00\x00\x00\x14\x00\x00\x00\x03\x00\x00\x00GNU\x00', k + 1) >= 0 or not idx or min(idx) < k + 16 or max(idx) >= k + 36:
    fail('%s differs beyond the vdso build-id (%r, %d bytes)' % (VDSO, other, len(idx)))
expl.append('%s (%d bytes, all inside the embedded vdso.so GNU build-id; the vdso code is the same)' % (VDSO, len(idx)))
# release, UTS_VERSION (same length) and the marker (26z is one byte longer)
r26, rz = R26.encode(), RZ.encode()
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
ua, = set(re.findall(uts, open(SA + '/init%version-timestamp.o', 'rb').read()))
ub, = set(re.findall(uts, open(SB + '/init%version-timestamp.o', 'rb').read()))
mk26, mkz = ('rp4pro=firstboot%s ' % BV).encode(), ('rp4pro=firstboot%s ' % VZ).encode()
SUBS = [(r26, rz), (ua, ub), (mk26, mkz)]
if len(r26) != len(rz):
    fail('release lengths differ')
def sub(x):
    for o, n in SUBS:
        x = x.replace(o, n)
    return x
def subfix(x):
    for o, n in SUBS:
        d = len(n) - len(o)
        x = x.replace(o + b'\0' * d, n) if d > 0 else x.replace(o, n + b'\0' * -d)
    return x
def strtab(x):
    out, i = [], 0
    for s in x.split(b'\0'):
        if s:
            out.append((i, s))
        i += len(s) + 1
    return out
for m in sorted(STR):
    a, b = pair(m)
    used = []
    for n in a:
        x, y = a[n]['data'], b[n]['data']
        if x == y:
            continue
        if n == '.symtab':
            continue
        for o, nn in SUBS:
            if o in x:
                used.append('%s %s x%d' % (n, {r26: 'release', ua: 'UTS_VERSION', mk26: 'marker'}[o], x.count(o)))
        if sub(x) == y:
            continue
        if len(x) == len(y) and subfix(x) == y:
            used.append('%s (fixed-size fields: the substituted strings keep their slots, NUL padding absorbs the length change)' % n)
            continue
        if a[n]['flags'] & 0x20 and len(x) == len(y) and [(i, sub(s)) for i, s in strtab(x)] == strtab(y):
            used.append('%s (string section, the longer marker string ate one byte of alignment padding)' % n)
            continue
        fail('%s: section %s differs beyond the release / UTS / marker strings' % (m, n))
    sa, sb = syms(a), syms(b)
    if len(sa) != len(sb):
        fail('%s: symbol count differs' % m)
    names = list(a)
    def occ(x):
        # (position, length change) of every substituted string in the original section bytes
        return [(i.start(), len(nn) - len(o)) for o, nn in SUBS if len(nn) != len(o) for i in re.finditer(re.escape(o), x)]
    for x, y in zip(sa, sb):
        if x == y:
            continue
        # a symbol may only move / grow by the length change of the substituted strings (marker +1, UTS_VERSION
        # build counter) before / inside it in its own section
        oc = occ(a[names[x[3]]]['data']) if 0 < x[3] < len(names) else []
        nv = x[4] + sum(dl for p, dl in oc if p < x[4])
        ns = x[5] + sum(dl for p, dl in oc if x[4] <= p < x[4] + x[5])
        if x[:4] != y[:4] or (nv, ns) != y[4:6]:
            fail('%s: symbol %r -> %r' % (m, x, y))
        used.append('symbol %s %s' % (x[0], ('size %d -> %d' % (x[5], y[5])) if x[4] == y[4] else ('at %d -> %d, size %d -> %d' % (x[4], y[4], x[5], y[5]))))
    if not used:
        fail('%s: differs but nothing found' % m)
    expl.append('%s (%s)' % (m, '; '.join(used)))
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s; UTS_VERSION "%s" -> "%s"; marker firstboot%s -> firstboot%s' % (R26, RZ, ua.decode(), ub.decode(), BV, VZ))
# FP/SIMD in every changed object with code (decoded from the encodings): the sleep objects none; the others as in 26
def simd(p):
    out = subprocess.run(['objdump', '-d', p], capture_output=True, text=True, check=True).stdout
    n = tot = 0
    for l in out.split('\n'):
        mm = re.match(r'\s*[0-9a-f]+:\t([0-9a-f]{8}) \t(\S+)', l)
        if not mm or mm.group(2).startswith('.'):
            continue
        w = int(mm.group(1), 16); tot += 1
        op0 = (w >> 25) & 0xf
        if op0 & 0x7 == 0x7 or op0 == 0x2 or (op0 & 0x5 == 0x4 and w >> 26 & 1):
            n += 1
    return n, tot
res = []
for m in sorted(want):
    f = m.replace('/', '%')
    nb, tb = simd(SB + '/' + f); na, ta = simd(SA + '/' + f)
    if tb == 0:
        continue
    if m in SLEEP and nb:
        fail('%s: %d FP/SIMD instructions' % (m, nb))
    if nb != na:
        fail('%s: %d FP/SIMD instructions, %s build %d' % (m, nb, BV, na))
    if VZ == '27z' and nb:
        fail('%s: %d FP/SIMD instructions (27z: none allowed in a changed object)' % (m, nb))
    res.append('%s %d/%d' % (m.split('/')[-1], nb, tb))
print('FP/SIMD/SVE instructions in the changed objects with code (%s count / instructions; = the %s build\'s count): ' % (VZ, BV) + ', '.join(res))
PYOBJ
	# --- modules: every section of every module = image BV's except .modinfo (release) and the build-id
	mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$(cat rel-$BV.txt).tar.gz -C $X/tp
	test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-$BV.txt)#REL#" | LC_ALL=C sort)" \
		|| { echo "FAIL: tarball file list differs from image $BV's"; exit 1; }
	python3 -I - $X/t $X/tp $REL $(cat rel-$BV.txt) $BV <<'PYMOD'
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
new, old, rn, ro, bv = sys.argv[1:6]
n = same_other = 0
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        if not f.endswith('.ko'):
            continue
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs from %s' % (f, bv))
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from image %s\'s module' % (f, bad, bv))
        n += 1
print('modules: %d (lib/modules + lib/ufs-ro), every section identical to image %s\'s module except .modinfo (= %s\'s with the release replaced) and the build-id note; same file list as %s\'s tarball' % (n, bv, bv, bv))
PYMOD
	for f in modules.dep modules.alias modules.symbols modules.softdep; do
		test -e $X/t/lib/modules/$REL/$f || continue
		cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$(cat rel-$BV.txt)/$f || { echo "FAIL: $f differs from $BV's"; exit 1; }
	done
	{
		diff <(tr '\0' '\n' < $R/ctl-$BV-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
		grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs $BV: $(grep '^<' $X/bi.txt | head -3)"; exit 1; }
		test "$(grep '^>' $X/bi.txt | sed 's/^> //' | cut -d= -f1 | LC_ALL=C sort -u | tr '\n' ' ')" = "cpuidle_psci.parm mtk_wdt.parm mtk_wdt.parmtype timer_mediatek.parm timer_mediatek.parmtype " \
			|| { echo "FAIL: builtin modinfo gained more than the three sleep parameters: $(cat $X/bi.txt)"; exit 1; }
		echo "modules.builtin.modinfo = the $BV build's + $(grep -c '^>' $X/bi.txt) lines (no line removed): $(grep '^>' $X/bi.txt | sed 's/^> //' | cut -d: -f1 | tr '\n' ' ')(cpuidle_psci.s2idle_trace is a module_param_cb: no parmtype)"; }
	for o in mtk_drm_crtc mtk_dsi; do
		[ $o = mtk_dsi ] && [ $Z27 = 0 ] && continue
		cmp -s $O/drivers/gpu/drm/mediatek/mediatek_v2/$o.o $R/ctl-$BV-$o.o && echo "$o.o byte-identical to ctl-$BV-$o.o" \
			|| { grep -qx drivers/gpu/drm/mediatek/mediatek_v2/$o.o $X/differ.txt && { echo "FAIL: $o.o differs from $BV's"; exit 1; }; echo "$o.o = the $BV build's (debug info stripped, paths mapped; in the identical set above)"; }
	done
	echo "$V: the 23z / 23z2 sleep commits on top of image $BV; built in, default off; nothing else differs from image $BV (release, marker, VARIANT, UTS_VERSION, vdso build-id and what the bigger dtb / cpio carry)"
fi
if [ $Z27 = 1 ]; then
	# --- 27z: the display fix of image 27 (LK takeover, research/display-adopt.md s6 part A) is still in this build, and
	# 27z = 26z wherever the two should agree.  Same object / string / call tests as check23x.sh 27, with the 26 build's
	# objects and vmlinux as the negative control (they must fail).
	MV=drivers/gpu/drm/mediatek/mediatek_v2
	fixobj() {
		# $1 = mtk_drm_crtc.o, $2 = mtk_dsi.o; prints what it found, returns 1 on the first missing piece
		nm $2 | grep -q ' T mtk_dsi_lk_takeover_stop$' || { echo "no mtk_dsi_lk_takeover_stop defined in $(basename $2)"; return 1; }
		nm $1 | grep -q ' U mtk_dsi_lk_takeover_stop$' || { echo "$(basename $1) does not call mtk_dsi_lk_takeover_stop"; return 1; }
		nm $1 | grep -q ' t mtk_crtc_lk_takeover_state' || { echo "$(basename $1) lacks mtk_crtc_lk_takeover_state"; return 1; }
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
		echo "found: mtk_dsi_lk_takeover_stop (calls mtk_ddp_comp_get_type, __const_udelay, mtk_dsi_poll_for_idle, mtk_dsi_poweroff, mtk_dsi_default_rate), called from mtk_drm_crtc.o, which has mtk_crtc_lk_takeover_state and calls mtk_crtc_disconnect_default_path + mtk_ddp_write_mask_cpu; the takeover log strings"
	}
	CO=$O/$MV/mtk_drm_crtc.o; DO=$O/$MV/mtk_dsi.o
	R1=$(fixobj $CO $DO) || { echo "FAIL: display fix objects: $R1"; exit 1; }
	echo "display fix (27) in this build's objects: $R1"
	R1=$(fixobj $R/ctl-27-mtk_drm_crtc.o $R/ctl-27-mtk_dsi.o) || { echo "FAIL: the 27 control objects fail the fix check: $R1"; exit 1; }
	echo "the same check passes on the 27 build's objects (ctl-27-mtk_drm_crtc.o / ctl-27-mtk_dsi.o)"
	R2=$(fixobj $R/ctl-26-mtk_drm_crtc.o $R/ctl-26-mtk_dsi.o) && { echo "FAIL: control: the 26 build's objects pass the fix check ($R2)"; exit 1; }
	echo "control: the 26 build's objects (ctl-26-mtk_drm_crtc.o / ctl-26-mtk_dsi.o, no fix) fail it ($R2)"
	for o in mtk_drm_crtc mtk_dsi; do
		grep -qx $MV/$o.o $X/differ.txt && { echo "FAIL: $o.o differs from the 27 build's"; exit 1; }
	done
	echo "mtk_drm_crtc.o and mtk_dsi.o = the 27 build's (in the identical set: debug info stripped, paths mapped)"
	gzip -dc $R/Image-26.gz > $X/Image26
	for s in 'rp4pro: crtc0 LK takeover: found:%s' 'DSI0 START %#x MODE %#x CON %#x'; do
		strings $O/arch/arm64/boot/Image | grep -q -F "$s" || { echo "FAIL: Image lacks '$s'"; exit 1; }
		strings $X/Image26 | grep -q -F "$s" && { echo "FAIL: control: image 26's kernel has '$s'"; exit 1; }
	done
	echo "Image has the takeover strings; image 26's kernel (control) has none"
	python3 -I - $R/ctl-27-vmlinux $O/vmlinux <<'PYSYMZ'
import subprocess, sys
def names(p):
    return set(l.split()[-1] for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n') if len(l.split()) == 3)
a, b = names(sys.argv[1]), names(sys.argv[2])
want = {'mtk_crtc_lk_takeover_state.constprop.0.isra.0', 'mtk_dsi_lk_takeover_stop'}
if not want <= a or not want <= b:
    sys.exit('FAIL: vmlinux takeover symbols: 27 %r, 27z %r' % (sorted(want & a), sorted(want & b)))
import re
# __initcall__kmod_<mod>__<counter>_<line>_<fn><level>: counter and line move when the file itself changes (the sleep
# files cpuidle-psci.c and mtk_wdt.c); such a rename is allowed only for those two modules, same function and level
def ic(x):
    m = re.match(r'__initcall__kmod_(cpuidle_psci|mtk_wdt)__\d+_\d+_(\w+)$', x)
    return ('IC', m.group(1), m.group(2)) if m else None
ra = {ic(x): x for x in a - b if ic(x)}; rb = {ic(x): x for x in b - a if ic(x)}
if sorted(ra) != sorted(rb):
    sys.exit('FAIL: initcall renames do not pair: %r / %r' % (ra, rb))
gone = sorted(x for x in a - b if not ic(x))
new = sorted(x for x in b - a if not ic(x))
print('vmlinux: initcalls renamed only by counter/line in the changed sleep files: %s' % ', '.join('%s -> %s' % (ra[k], rb[k]) for k in sorted(ra)))
exp_new = {'psci_enter_s2idle_flat', '__param_s2idle_trace', '__param_s2idle_wake_ms', '__param_sleep_guard',
           'psci_s2idle_trace', 's2idle_wake_ms', 'sleep_guard'}
if gone:
    sys.exit('FAIL: vmlinux symbols of 27 missing in 27z: %r' % gone[:20])
if not exp_new <= set(new):
    sys.exit('FAIL: vmlinux lacks sleep symbols: %r' % sorted(exp_new - set(new)))
print('vmlinux symbols: every symbol name of 27 (ctl-27-vmlinux) is in 27z, incl. mtk_crtc_lk_takeover_state(.constprop.0.isra.0) / mtk_dsi_lk_takeover_stop; 27z adds %d: %s' % (len(new), ' '.join(new)))
PYSYMZ
	# vmlinux control flow of the takeover (check23x.sh 27's cfg test): 27z and 27 pass, 26 fails
	cat > $X/cfg.py <<'PYCFG'
import re, subprocess, sys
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
if not reach(en, [0], set(tk), set(tl + cn + cf)):
    fail('mtk_dsi_lk_takeover_stop is not reachable from the entry without passing the trigger loop / connect / config')
if reach(en, [0], set(tk), set(mb)):
    fail('mtk_dsi_lk_takeover_stop is reachable without passing cmdq_mbox_enable')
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
ds = dis('mtk_dsi_lk_takeover_stop')
seq = ['mtk_ddp_comp_get_type', '__const_udelay', 'mtk_dsi_poll_for_idle', 'mtk_dsi_mask', 'mtk_dsi_poweroff']
pos = [calls(ds, s) for s in seq]
if any(not p for p in pos):
    fail('mtk_dsi_lk_takeover_stop lacks a call to %s' % seq[[not p for p in pos].index(True)])
for i in range(len(seq) - 1):
    if not reach(ds, [p + 1 for p in pos[i]], set(pos[i + 1]), set()):
        fail('in mtk_dsi_lk_takeover_stop %s does not lead to %s' % (seq[i], seq[i + 1]))
print('vmlinux control flow: mtk_drm_crtc_enable reaches mtk_dsi_lk_takeover_stop only after cmdq_mbox_enable and before the trigger loop / connect / config; '
      'then mtk_ddp_write_mask_cpu, the MMSYS reset hold, mtk_crtc_disconnect_default_path, then connect and config; mtk_dsi_lk_takeover_stop: '
      + ' -> '.join(seq) + ' (%d + %d instructions walked)' % (len(en), len(ds)))
PYCFG
	python3 -I $X/cfg.py $O/vmlinux || exit 1
	python3 -I $X/cfg.py $R/ctl-27-vmlinux > $X/cfg27.txt 2>&1 || { cat $X/cfg27.txt; echo "FAIL: the 27 kernel (ctl-27-vmlinux) fails the control-flow check"; exit 1; }
	echo "the same control-flow check passes on the 27 kernel (ctl-27-vmlinux)"
	python3 -I $X/cfg.py $R/ctl-26-vmlinux > $X/cfg-control.txt 2>&1 && { echo "FAIL: control: the 26 kernel passes the control-flow check"; exit 1; }
	grep -q '^FAIL: mtk_drm_crtc_enable calls mtk_dsi_lk_takeover_stop 0 times$' $X/cfg-control.txt \
		&& echo "control-flow control: the 26 kernel (ctl-26-vmlinux) fails it ($(cat $X/cfg-control.txt))" || { cat $X/cfg-control.txt; echo "FAIL: cfg control did not fail the expected way"; exit 1; }
	# --- tools/stress/simdscan.py over every changed object with code + the two fix objects (positive controls in the same run)
	: > $X/simdlist.txt
	for m in $(cat $X/differ.txt) $MV/mtk_drm_crtc.o $MV/mtk_dsi.o; do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' && echo $O/$m >> $X/simdlist.txt
	done
	python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/$MV/mtk_drm_crtc.o > $X/simdscan.txt
	NL=$(wc -l < $X/simdlist.txt)
	test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
	BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
	test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD registers in a changed object: $BAD"; exit 1; }
	set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
	test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
	echo "simdscan.py: 0 FP/SIMD register operands in each of $NL objects = the changed objects with code + the two fix objects ($(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s ", a[n]}')); positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
	# --- 27z = 26z where they should agree (26z's build saved in ctl-26z-* before obj-23z was rebuilt)
	cmp $B $R/ctl-26z-board.dtb && echo "board dtb byte-identical to 26z's (ctl-26z-board.dtb)" || { echo "FAIL: board dtb differs from 26z's"; exit 1; }
	cmp $R/ctl-26-board.dtb $R/ctl-27-board.dtb && echo "  (27's board dtb = 26's, so the sleep DT change is the same on both bases)" || { echo "FAIL: ctl-27-board.dtb != ctl-26-board.dtb"; exit 1; }
	cmp $BI $R/ctl-26z-modules.builtin.modinfo && cmp $R/ctl-26-modules.builtin.modinfo $R/ctl-27-modules.builtin.modinfo \
		&& echo "modules.builtin.modinfo = 26z's (and 27's = 26's)" || { echo "FAIL: builtin modinfo differs from 26z's"; exit 1; }
	for f in drivers/cpuidle/cpuidle-psci.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o; do
		cmp $O/$f $R/ctl-26z-builtin/$f || { echo "FAIL: $f differs from 26z's"; exit 1; }
	done
	echo "cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o byte-identical to 26z's (ctl-26z-builtin/, same tree and obj dir)"
	echo "27z: image 27 (display LK takeover intact, objects = 27's) + 26z's sleep commits (objects, dtb, builtin params = 26z's)"
fi
if [ $Z28 = 1 ]; then
	# --- 28 = 27z + the MCUPM boot handshake and the CPU-off idle states on by default (drivers/soc/mediatek/mtk-mcupm-lp.c,
	# CONFIG_MTK_MCUPM_LP=y) + marker firstboot28.  Base = the 27z build, whose files were saved from obj-23z before the
	# rebuild (save-ctl-27z.sh: ctl-27z-*, sums ctl-27z.sha256, ctl-27z-builtin.sha256).  Every new test below is also run
	# once on something that must fail it (27, 27z or a deliberately changed copy); the check stops if that control passes.
	B27=rp4pro-boot27z; NF=drivers/soc/mediatek/mtk-mcupm-lp.c; NO=drivers/soc/mediatek/mtk-mcupm-lp.o
	F1="drivers/soc/mediatek/Kconfig drivers/soc/mediatek/Makefile $NF"
	for r in 26 26z 27 27z; do
		test -s rel-$r.txt || continue
		test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 28 release equals image $r's"; exit 1; }
	done
	test "$(git -C $K branch --show-current)" = rp4pro-boot28 || { echo "FAIL: $K is not on rp4pro-boot28"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "28 release = HEAD of rp4pro-boot28 ($H), differs from 26's, 26z's, 27's and 27z's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	# --- branch = 27z + exactly the two named commits
	brchk() {
		local b=$1 n
		n=$(git -C $K rev-list --count $b..HEAD)
		test "$n" = 2 || { echo "HEAD is $b + $n commits, not + 2"; return 1; }
		test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
		test "$(git -C $K diff --name-only HEAD~2 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$F1 " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
		test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_28.config || { echo "commit 2 is not the marker fragment alone"; return 1; }
		test "$(git -C $K log -1 --format=%s HEAD~1)" = "soc: mediatek: mt6893: MCUPM boot handshake, CPU-off idle states on by default (rp4pro local)" \
			&& test "$(git -C $K log -1 --format=%s HEAD)" = "arm64: configs: rp4pro: marker firstboot28 (27z + MCUPM handshake, CPU-off idle states on by default)" \
			|| { echo "commit subjects differ"; return 1; }
		echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~1) ($F1) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_28.config)"
	}
	BR=$(brchk $B27) || { echo "FAIL: branch: $BR"; exit 1; }
	echo "branch: $BR; $(git -C $K diff --stat $B27 HEAD | tail -1 | sed 's/^ *//')"
	BR=$(brchk rp4pro-boot27) && { echo "FAIL: control: the branch check passes with base rp4pro-boot27"; exit 1; }
	echo "  control: the same branch check with base rp4pro-boot27 fails ($BR)"
	git -C $K diff $B27 HEAD -- drivers/soc/mediatek/Kconfig drivers/soc/mediatek/Makefile | grep -q '^-[^-]' && { echo "FAIL: Kconfig / Makefile lose a line"; exit 1; }
	test "$(git -C $K diff $B27 HEAD -- drivers/soc/mediatek/Makefile | grep '^+[^+]')" = '+obj-$(CONFIG_MTK_MCUPM_LP) += mtk-mcupm-lp.o' || { echo "FAIL: Makefile change"; exit 1; }
	test "$(git -C $K diff $B27 HEAD -- drivers/soc/mediatek/Kconfig | grep '^+[^+]' | grep -c '^+config ')" = 1 && git -C $K diff $B27 HEAD -- drivers/soc/mediatek/Kconfig | grep -q '^+config MTK_MCUPM_LP$' \
		&& git -C $K diff $B27 HEAD -- drivers/soc/mediatek/Kconfig | grep -q '^+	bool "' || { echo "FAIL: Kconfig change is not one new bool symbol MTK_MCUPM_LP"; exit 1; }
	git -C $K show $B27:$NF > /dev/null 2>&1 && { echo "FAIL: $NF exists in 27z"; exit 1; }
	echo "Kconfig: one new bool symbol MTK_MCUPM_LP, Makefile: one added line, no line removed; $NF is new"
	test "$(git -C $K show $B27:arch/arm64/configs/rp4pro_27z.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot27z /rp4pro=firstboot28 /'; echo CONFIG_MTK_MCUPM_LP=y)" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_')" \
		&& echo "rp4pro_28.config: CONFIG_CMDLINE = rp4pro_27z.config's with the marker firstboot28, + CONFIG_MTK_MCUPM_LP=y, nothing else" || { echo "FAIL: rp4pro_28.config"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/28
	test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse $B27..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 2 commits (patch-id)"
	# --- the 27z controls
	(cd $R && sha256sum -c --quiet ctl-27z.sha256) || { echo "FAIL: ctl-27z.sha256"; exit 1; }
	(cd $R/ctl-27z-builtin && sha256sum -c --quiet ../ctl-27z-builtin.sha256) && test "$(wc -l < $R/ctl-27z-builtin.sha256)" = 4638 || { echo "FAIL: ctl-27z-builtin"; exit 1; }
	(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-27z.txt).tar.gz.sha256) || { echo "FAIL: 27z tarball"; exit 1; }
	test "$(sha256sum $R/boot-rp4pro-27z.img | cut -d' ' -f1)" = dbae445b758f842990c7702c7b1772c8d8eacaa980c5c1f75a87de9c21e05ecc || { echo "FAIL: boot-rp4pro-27z.img is not dbae445b"; exit 1; }
	gzip -dc $R/Image-27z.gz | strings | grep -q 'rp4pro=firstboot27z ' || { echo "FAIL: Image-27z.gz is not firstboot27z"; exit 1; }
	echo "controls: ctl-27z.sha256 (incl. Image-27z.gz, initramfs-27z.cpio, boot-rp4pro-27z.img dbae445b), ctl-27z-builtin.sha256 (4638 files) and 27z's tarball verify"
	# --- configuration: 27z's + the intended lines
	cat > $X/cfg28.py <<'PYC'
import re, sys
def rd(p):
    d = {}
    for l in open(p):
        l = l.rstrip('\n')
        m = re.match(r'^(CONFIG_\w+)=', l) or re.match(r'^# (CONFIG_\w+) is not set$', l)
        if m:
            if m.group(1) in d:
                sys.exit('FAIL: %s twice in %s' % (m.group(1), p))
            d[m.group(1)] = l
    return d
a, b = rd(sys.argv[1]), rd(sys.argv[2])
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(k for k in a if k in b and a[k] != b[k])
if gone or new != ['CONFIG_MTK_MCUPM_LP'] or b['CONFIG_MTK_MCUPM_LP'] != 'CONFIG_MTK_MCUPM_LP=y' or chg != ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot27z ', 'rp4pro=firstboot28 ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot28 ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker firstboot27z -> firstboot28')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-27z.cpio"', '/initramfs-28.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-27z -> -28.cpio')
print('.config = %s (%d symbols) except CONFIG_CMDLINE (marker firstboot27z -> firstboot28), CONFIG_INITRAMFS_SOURCE (initramfs-27z -> -28.cpio), + CONFIG_MTK_MCUPM_LP=y' % (sys.argv[1].split('/')[-1], len(a)))
PYC
	python3 -I $X/cfg28.py $R/ctl-27z.config $O/.config || exit 1
	python3 -I $X/cfg28.py $R/ctl-27.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 27's config"; exit 1; }
	echo "  control: the same config check against ctl-27.config fails ($(cat $X/cfgc.txt))"
	test "$(echo "$CL" | sed 's/rp4pro=firstboot28 /rp4pro=firstboot27z /')" = "$(gzip -dc $R/Image-27z.gz | strings | grep 'rp4pro=firstboot27z ' | head -1)" \
		&& echo "Image cmdline = image 27z's (from Image-27z.gz) with only the marker changed; no mtk_mcupm_lp parameter on it (defaults on)" || { echo "FAIL: cmdline differs from 27z's beyond the marker"; exit 1; }
	echo "$CL" | grep -q 'mtk_mcupm_lp' && { echo "FAIL: cmdline sets an mtk_mcupm_lp parameter"; exit 1; }
	mkdir $X/cpio27z && (cd $X/cpio27z && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-27z.cpio)
	DC=$(diff -rq $X/cpio27z $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio27z/init and $X/cpio/init differ;" && test "$(diff $X/cpio27z/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio27z/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(27z|28)' \
		&& echo "embedded cpio = image 27z's except /init's two VARIANT lines (27z -> 28)" || { echo "FAIL: cpio differs from 27z's: $DC"; exit 1; }
	# --- device tree: byte-identical to 27z's
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
	cmp $B $R/ctl-27z-board.dtb && echo "board dtb byte-identical to 27z's (ctl-27z-board.dtb): the six idle states still linux,cpuidle-default-off" || { echo "FAIL: board dtb differs from 27z's"; exit 1; }
	cmp -s $B $R/ctl-27-board.dtb && { echo "FAIL: control: board dtb equals 27's (the compare cannot tell 27 and 27z apart)"; exit 1; }
	echo "  control: the same compare against 27's board dtb (ctl-27-board.dtb, no sleep DT change) fails"
	git -C $K diff --quiet $B27 HEAD -- arch/arm64/boot/dts || { echo "FAIL: DT sources changed"; exit 1; }
	# --- the new code in the built objects, absent from the 27z build (negative control)
	cat > $X/mcupm28.py <<'PYN'
import re, subprocess, sys
# mcupm28.py <mtk-mcupm-lp.o or -> <builtin.modinfo> <vmlinux> <Image> [<objdump -dr text to use instead of the object's>]
ob, mi, vm, im = sys.argv[1:5]
alt = sys.argv[5] if len(sys.argv) > 5 else None
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def strs(p):
    return run('strings', '-a', p).split('\n')
def has(ss, s):
    return any(s in x for x in ss)
items = []
mod = open(mi, 'rb').read().split(b'\0')
items.append(('modinfo mtk_mcupm_lp.parmtype=handshake:bool and deep_idle:bool',
              b'mtk_mcupm_lp.parmtype=handshake:bool' in mod and b'mtk_mcupm_lp.parmtype=deep_idle:bool' in mod))
LOG = ['rp4pro-mcupm: wrote ARMPLL_MODE 2, BUCK_MODE 2, PWR_CTRL_EN 0x7, AP_READY 1 (TASK_STA was 1)',
       'rp4pro-mcupm: %s: AP_READY %#x PWR_CTRL_EN %#x BUCK_MODE %#x ARMPLL_MODE %#x TASK_STA %#x',
       'rp4pro-mcupm: cpuidle: enabled cpuoff/clusteroff/mcusysoff: %u states on %u CPUs',
       'rp4pro-mcupm: TASK_STA %#x, not 1 (INIT) after %d s: nothing written',
       'rp4pro-mcupm: MCUPM ready: TASK_STA %#x, %d s after the handshake']
NAMES = ['mediatek,mcupm', 'mbox3_base', 'mediatek,mt6893', 'cpuoff_l', 'cpuoff_b', 'clusteroff_l', 'clusteroff_b', 'mcusysoff', 'rp4pro_mcupm_lp']
if ob != '-':
    so = strs(ob)
    sy = run('nm', ob)
    dr = open(alt).read() if alt else run('objdump', '-dr', ob)
    items.append(('object: log strings and the DT / idle-state names', all(has(so, s) for s in LOG + NAMES)))
    need = ['mcupm_lp_thread', 'mcupm_lp_init', '__param_handshake', '__param_deep_idle', 'mbox3']
    calls = ['cpuidle_pause_and_lock', 'cpuidle_resume_and_unlock', 'cpuidle_get_cpu_driver', 'kthread_create_on_node', 'of_iomap',
             'of_property_match_string', 'of_address_to_resource', 'msleep', 'ktime_get_coarse_with_offset']
    items.append(('object: symbols %s and calls to %s' % (', '.join(need), ', '.join(calls)),
                  all(re.search(r' %s$' % n, sy, re.M) for n in need) and all(re.search(r'R_AARCH64_CALL26\s+%s$' % c, dr, re.M) for c in calls)))
    # .data: handshake and deep_idle are 1 at boot
    import os, tempfile
    fd, t = tempfile.mkstemp(suffix='.bin'); os.close(fd)
    subprocess.run(['objcopy', '-O', 'binary', '--only-section=.data', ob, t], capture_output=True, check=True)
    d = open(t, 'rb').read(); os.unlink(t)
    so_ = {l.split()[2]: int(l.split()[0], 16) for l in sy.split('\n') if len(l.split()) == 3 and l.split()[1] == 'd'}
    items.append(('object: .data handshake = 1, deep_idle = 1',
                  'handshake' in so_ and 'deep_idle' in so_ and d[so_['handshake']] == 1 and d[so_['deep_idle']] == 1))
    # the handshake stores in mcupm_lp_thread, in program order: mbox3 base loaded from .bss (mbox3), TASK_STA (+0x20) read and
    # compared with 1 (b.ne away), then str 2 -> +0x1c (ARMPLL_MODE), 2 -> +0x18 (BUCK_MODE), 7 -> +0x10 (PWR_CTRL_EN),
    # 1 -> +0x0 (AP_READY), each behind a dmb oshst (writel); no other store to the mailbox in the function
    m = re.search(r'<mcupm_lp_thread>:\n(.*?)(\n\n|\Z)', dr, re.S)
    seq, ok = [], False
    if m:
        lines = m.group(1).split('\n')
        val, base, addr, ld, sta_ok, bar = {}, {}, set(), None, False, False
        def kill(r):
            n = r[1:]
            val.pop(n, None); base.pop('x' + n, None); addr.discard('x' + n)
        NODEST = ('str', 'strb', 'strh', 'stp', 'cmp', 'cmn', 'tst', 'b', 'cbz', 'cbnz', 'tbz', 'tbnz', 'dmb', 'nop', 'ret', 'paciasp', 'autiasp', 'bl')
        for i, l in enumerate(lines):
            if ': R_AARCH64_' in l:
                continue
            mm = re.match(r'\s*[0-9a-f]+:\t[0-9a-f]{8} \t(\S+)\s*(.*)$', l)
            if not mm:
                continue
            op, arg = mm.group(1), mm.group(2).split('//')[0].strip()
            rel = lines[i + 1] if i + 1 < len(lines) and ': R_AARCH64_' in lines[i + 1] else ''
            dst = re.match(r'([wx]\d+)', arg)
            if op == 'bl':
                for r in range(19):
                    kill('x%d' % r)
                continue
            if op == 'ldp':
                for r in re.findall(r'([wx]\d+)', arg)[:2]:
                    kill(r)
                continue
            if dst and not op.startswith('b.') and op not in NODEST:
                d = dst.group(1); src_base = None
                x = re.match(r'(x\d+), \[(x\d+)\]$', arg)
                if op == 'ldr' and x and x.group(2) in addr:
                    src_base = ('b', 0)
                elif op == 'ldr' and 'LDST64_ABS_LO12_NC\t.bss' in rel:
                    src_base = ('b', 0)
                elif op == 'add' and 'ADD_ABS_LO12_NC\t.bss' in rel:
                    src_base = ('a', None)
                x2 = re.match(r'(x\d+), (x\d+), #(0x[0-9a-f]+)$', arg)
                bo = base.get(x2.group(2)) if op == 'add' and x2 and not rel else None
                y = re.match(r'w(\d+), \[(x\d+)\]$', arg)
                is_sta = op == 'ldr' and y and base.get(y.group(2)) == 0x20
                r = re.match(r'([wx]\d+), #(0x[0-9a-f]+|\d+)$', arg)
                kill(d)
                if src_base and src_base[0] == 'b':
                    base[d] = 0
                elif src_base:
                    addr.add(d)
                elif bo is not None:
                    base[d] = bo + int(x2.group(3), 16)
                elif op == 'mov' and r:
                    val[d[1:]] = int(r.group(2), 0)
                if is_sta:
                    ld = ('ld', d[1:])
                continue
            if op == 'cmp' and re.match(r'w(\d+), #0x1$', arg):
                ld = ('cmp', ld[1]) if ld and ld[0] == 'ld' and re.match(r'w(\d+)', arg).group(1) == ld[1] else None
            elif op == 'b.ne' and ld and ld[0] == 'cmp':
                val[ld[1]] = 1; sta_ok = True; ld = None
            elif op == 'dmb' and arg == 'oshst':
                bar = True
            elif op == 'str':
                x = re.match(r'w(\d+), \[(x\d+)\]$', arg)
                if x and x.group(2) in base:
                    seq.append((base[x.group(2)], val.get(x.group(1)), sta_ok, bar))
                elif re.search(r'\[(x\d+)', arg) and re.search(r'\[(x\d+)', arg).group(1) in base:
                    seq.append((None, None, sta_ok, bar))
                bar = False
        ok = [s[:2] for s in seq] == [(0x1c, 2), (0x18, 2), (0x10, 7), (0x0, 1)] and all(s[2] and s[3] for s in seq)
    items.append(('mcupm_lp_thread: TASK_STA (+0x20) == 1 tested, then writel ARMPLL_MODE(+0x1c)=2, BUCK_MODE(+0x18)=2, PWR_CTRL_EN(+0x10)=7, AP_READY(+0x0)=1 in this order, nothing else stored to the mailbox (found %s)'
                  % ', '.join('+%s=%s' % ('?' if o is None else hex(o), v) for o, v, s, b in seq), ok))
else:
    for n in ('object: log strings', 'object: symbols and calls', 'object: .data defaults', 'mcupm_lp_thread: handshake stores'):
        items.append((n + ' (no object in this build)', False))
sv = run('nm', vm)
items.append(('vmlinux: mcupm_lp_thread, mcupm_lp_init, __param_handshake, __param_deep_idle, __initcall__kmod_mtk_mcupm_lp__*_mcupm_lp_init7',
              all(re.search(r' %s$' % n, sv, re.M) for n in ['mcupm_lp_thread', 'mcupm_lp_init', '__param_handshake', '__param_deep_idle'])
              and re.search(r' __initcall__kmod_mtk_mcupm_lp__\d+_\d+_mcupm_lp_init7$', sv, re.M) is not None))
items.append(('vmlinux: the log strings', all(has(strs(vm), s) for s in LOG)))
items.append(('Image: the log strings', all(has(strs(im), s) for s in LOG)))
# vmlinux control flow: the idle states are enabled (cpuidle_pause_and_lock) only after a boottime read and a msleep
dis = run('objdump', '-d', '--no-show-raw-insn', '--disassemble=mcupm_lp_thread', vm)
ins = []
for l in dis.split('\n'):
    mm = re.match(r'\s*([0-9a-f]+):\t(\S+)\s*(.*)$', l)
    if mm:
        ins.append((int(mm.group(1), 16), mm.group(2), mm.group(3)))
def calls_(s):
    return [k for k, x in enumerate(ins) if x[1] == 'bl' and x[2].endswith('<%s>' % s)]
def succ(k):
    a, op, arg = ins[k]
    nxt = [k + 1] if k + 1 < len(ins) else []
    mm = re.search(r'([0-9a-f]+) <', arg)
    if op == 'ret':
        return []
    if op == 'br':
        return None
    if mm and (op == 'b' or op.startswith('b.') or op in ('cbz', 'cbnz', 'tbz', 'tbnz')):
        t = [j for j, x in enumerate(ins) if x[0] == int(mm.group(1), 16)]
        return t if op == 'b' else nxt + t
    return nxt
def reach(start, goal, avoid):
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
        s = succ(k)
        if s is None:
            return True
        st.extend(s)
    return False
pl, kt, ms = calls_('cpuidle_pause_and_lock'), calls_('ktime_get_coarse_with_offset'), calls_('msleep')
cf = bool(ins) and len(pl) == 1 and kt and ms and reach([0], set(pl), set()) and not reach([0], set(pl), set(kt)) and not reach([0], set(pl), set(ms))
items.append(('vmlinux mcupm_lp_thread: cpuidle_pause_and_lock reachable, but only through ktime_get_coarse_with_offset (boottime) and msleep', cf))
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYN
	gzip -dc $R/Image-27z.gz > $X/Image27z
	python3 -I $X/mcupm28.py $O/$NO $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n28.txt
	python3 -I $X/mcupm28.py - $R/ctl-27z-modules.builtin.modinfo $R/ctl-27z-vmlinux $X/Image27z > $X/n27z.txt
	objdump -dr $O/$NO | sed -e 's/add	x0, x0, #0x1c$/add	x0, x0, #0xTMP/' -e 's/add	x0, x0, #0x18$/add	x0, x0, #0x1c/' -e 's/add	x0, x0, #0xTMP$/add	x0, x0, #0x18/' > $X/swapped.txt
	cmp -s <(objdump -dr $O/$NO) $X/swapped.txt && { echo "FAIL: store-order control: the swap changed nothing"; exit 1; }
	python3 -I $X/mcupm28.py $O/$NO $BI $O/vmlinux $O/arch/arm64/boot/Image $X/swapped.txt > $X/nswap.txt
	echo "new code in this build (28):"; cat $X/n28.txt
	echo "the same test on the 27z build's files (ctl-27z-*, Image-27z.gz; negative control, must find none):"; cat $X/n27z.txt
	grep -qx 'PRESENT 9 OF 9' $X/n28.txt || { echo "FAIL: new code missing from the 28 build"; exit 1; }
	grep -qx 'PRESENT 0 OF 9' $X/n27z.txt || { echo "FAIL: control: the 27z build has items of the new code"; exit 1; }
	grep -q '^  ABSENT  mcupm_lp_thread: TASK_STA' $X/nswap.txt && grep -qx 'PRESENT 8 OF 9' $X/nswap.txt \
		&& echo "  control: the store-order test on a disassembly with the ARMPLL_MODE / BUCK_MODE offsets swapped fails ($(grep 'mcupm_lp_thread: TASK_STA' $X/nswap.txt | sed 's/.*(found/found/'))" \
		|| { cat $X/nswap.txt; echo "FAIL: store-order control did not fail"; exit 1; }
	python3 -I - $O/vmlinux <<'PYD'
import subprocess, sys
got = {}
for l in subprocess.run(['nm', sys.argv[1]], capture_output=True, text=True, check=True).stdout.split('\n'):
    f = l.split()
    if len(f) == 3 and f[2] in ('handshake', 'deep_idle', 'mbox3'):
        got.setdefault(f[2], []).append(f[1])
if got != {'handshake': ['d'], 'deep_idle': ['d'], 'mbox3': ['b']}:
    sys.exit('FAIL: vmlinux handshake / deep_idle / mbox3: %r' % got)
print('vmlinux: handshake, deep_idle each once in .data (1 at boot, see the object test), mbox3 in .bss')
PYD
	# --- FP/SIMD: the new object and every changed object with code; positive controls in the same run
	NS=$(simd_count $O/$NO); NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
	test "$NS" = 0 && test "$NCT" -gt 0 && test "$NS23" -gt 0 \
		&& echo "mtk-mcupm-lp.o: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$NO | grep -c -E '^ +[0-9a-f]+:') instructions); positive controls aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23" \
		|| { echo "FAIL: mtk-mcupm-lp.o FP/SIMD $NS (controls $NCT / $NS23)"; exit 1; }
	# --- built-in objects: the member list = 27z's + mtk-mcupm-lp.o; every other member = 27z's or explained
	(cd $O && ar t vmlinux.a) > $X/members.txt
	test "$(diff $R/ctl-27z-vmlinux.a.list $X/members.txt | grep '^[<>]')" = "> $NO" || { echo "FAIL: vmlinux.a members differ from 27z's beyond $NO: $(diff $R/ctl-27z-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
	echo "vmlinux.a: $(wc -l < $X/members.txt) members = 27z's $(wc -l < $R/ctl-27z-vmlinux.a.list) + $NO"
	cat > $X/objs28.py <<'PYO'
import gzip, re, struct, subprocess, sys
# objs28.py <ctl builtin dir> <obj dir> <member list> <ctl dtb> <dtb> <ctl config> <config> <ctl cpio> <cpio> <rel a> <rel b> <ma> <mb>
CA, OB, LIST, DTA, DTB, CFA, CFB, IA, IB, RA, RB, MA, MB = sys.argv[1:14]
def fail(m):
    sys.exit('FAIL: objects: ' + m)
def strip(p):
    import os, tempfile
    fd, t = tempfile.mkstemp(suffix='.o'); os.close(fd)
    try:
        subprocess.run(['objcopy', '--strip-debug', p, t], capture_output=True, check=True)
        return open(t, 'rb').read()
    finally:
        os.unlink(t)
def elf(d):
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = dict(type=s[1], flags=s[2], data=d[s[4]:s[4] + s[5]] if s[1] != 8 else b'', size=s[5])
    return out
def syms(e):
    st, ss = e['.symtab']['data'], e['.strtab']['data']
    return [(ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size) for nm, info, oth, shn, val, size in
            (struct.unpack_from('<IBBHQQ', st, i) for i in range(0, len(st), 24))]
mem = open(LIST).read().split()
NEWO = 'drivers/soc/mediatek/mtk-mcupm-lp.o'
diff = []
for m in [x for x in mem if x != NEWO] + ['init/version-timestamp.o', '.vmlinux.export.o']:
    a, b = open(CA + '/' + m, 'rb').read(), open(OB + '/' + m, 'rb').read()
    if a != b:
        diff.append(m)
PAY = {'usr/initramfs_data.o', 'kernel/configs.o'}
STR = {'init/version.o', 'init/version-timestamp.o', 'kernel/sys.o', 'kernel/module/main.o', 'drivers/base/firmware_loader/main.o',
       'drivers/of/fdt.o', 'arch/arm64/kernel/pi/idreg-override.pi.o'}
if not set(diff) <= PAY | STR or not PAY <= set(diff):
    fail('differing members %r, allowed %r (payload ones required)' % (sorted(diff), sorted(PAY | STR)))
print('objects: %d members (without the new one) + version-timestamp.o + .vmlinux.export.o: %d byte-identical to the 27z build\'s (same tree and obj dir, debug info included), %d differ'
      % (len(mem) - 1, len(mem) + 1 - len(diff), len(diff)))
expl = []
def pair(m):
    a, b = elf(strip(CA + '/' + m)), elf(strip(OB + '/' + m))
    if list(a) != list(b):
        fail('%s: section lists differ' % m)
    for n in a:
        if (a[n]['type'], a[n]['flags']) != (b[n]['type'], b[n]['flags']):
            fail('%s: section %s type/flags differ' % (m, n))
    return a, b
def payload(m, sec, check, endsym):
    a, b = pair(m)
    other = [n for n in a if a[n]['data'] != b[n]['data'] and n not in sec + ['.symtab']]
    if other:
        fail('%s: sections %r differ beyond the payload' % (m, other))
    check(a, 0); check(b, 1)
    sa, sb = syms(a), syms(b)
    d = [x[0] for x, y in zip(sa, sb) if x != y]
    if len(sa) != len(sb) or any(n not in (endsym, '$d') for n in d):
        fail('%s: symbols differ beyond %s: %r' % (m, endsym, d))
    expl.append('%s (%s = the payload; only %s may move)' % (m, '+'.join(sec), endsym))
def chk_cpio(e, i):
    if gzip.decompress(e['.init.ramfs']['data']) != open((IA, IB)[i], 'rb').read():
        fail('initramfs_data.o payload is not the cpio')
    if struct.unpack('<Q', e['.init.ramfs.info']['data'])[0] != len(e['.init.ramfs']['data']):
        fail('__initramfs_size != payload length')
def chk_cfg(e, i):
    r = e['.rodata']['data']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != open((CFA, CFB)[i], 'rb').read():
        fail('configs.o payload is not the .config')
payload('usr/initramfs_data.o', ['.init.ramfs', '.init.ramfs.info'], chk_cpio, '__irf_end')
def configs_o(m):
    # kernel/configs.o: .rodata = "IKCFG_ST" + gzip(.config) + "IKCFG_ED" + the proc_ops struct (8-aligned).  One more config
    # line makes the payload longer, so the struct, the relocations into it and the symbols after the payload move by the
    # same aligned shift; everything else must be equal.
    a, b = pair(m)
    chk_cfg(a, 0); chk_cfg(b, 1)
    ra_, rb_ = a['.rodata']['data'], b['.rodata']['data']
    sa_, sb_ = ra_.index(b'IKCFG_ST'), rb_.index(b'IKCFG_ST')
    ea, eb = ra_.index(b'IKCFG_ED'), rb_.index(b'IKCFG_ED')
    al = lambda x: (x + 7) & ~7
    ta, tb = al(ea + 8), al(eb + 8)
    sh = tb - ta
    if sa_ != sb_ or ra_[:sa_] != rb_[:sb_] or ra_[ea:ta] != b'IKCFG_ED' + b'\0' * (ta - ea - 8) or rb_[eb:tb] != b'IKCFG_ED' + b'\0' * (tb - eb - 8) or ra_[ta:] != rb_[tb:]:
        fail('%s: .rodata differs beyond the payload and the shifted tail' % m)
    names = list(a)
    rod = names.index('.rodata')
    sya, syb = syms(a), syms(b)
    if len(sya) != len(syb):
        fail('%s: symbol count differs' % m)
    secsym, moved = set(), []
    for i, (x, y) in enumerate(zip(sya, syb)):
        if x[3] == rod and x[1] & 0xf == 3:
            secsym.add(i)
        if x == y:
            continue
        if x[:4] != y[:4] or x[5] != y[5] or x[3] != rod:
            fail('%s: symbol %r -> %r' % (m, x, y))
        if x[0] == 'kernel_config_data_end' and (x[4], y[4]) == (ea, eb):
            moved.append(x[0]); continue
        if x[0] == '$d' and (x[4], y[4]) == (ea + 8, eb + 8):
            moved.append('$d (end of IKCFG_ED)'); continue
        if x[4] >= ta and y[4] == x[4] + sh:
            moved.append(x[0]); continue
        fail('%s: symbol %r -> %r' % (m, x, y))
    for n in names:
        if n in ('.rodata', '.symtab') or a[n]['data'] == b[n]['data']:
            continue
        if not n.startswith('.rela'):
            fail('%s: section %s differs' % (m, n))
        tgt = n[5:]
        A, B = a[n]['data'], b[n]['data']
        if len(A) != len(B):
            fail('%s: %s entry count differs' % (m, n))
        for i in range(0, len(A), 24):
            oa, ia, aa = struct.unpack_from('<QQq', A, i)
            ob, ib, ab = struct.unpack_from('<QQq', B, i)
            if ia != ib:
                fail('%s: %s entry %d symbol/type differs' % (m, n, i // 24))
            if ob != (oa + sh if tgt == '.rodata' and oa >= ta else oa):
                fail('%s: %s entry %d offset %#x -> %#x' % (m, n, i // 24, oa, ob))
            if ab != (aa + sh if (ia >> 32) in secsym and aa >= ta else aa):
                fail('%s: %s entry %d addend %#x -> %#x' % (m, n, i // 24, aa, ab))
    expl.append('%s (.rodata = IKCFG_ST + gzip of each build\'s .config + IKCFG_ED; the proc_ops tail, the relocations into it and the symbols after the payload moved by %+d: %s)' % (m, sh, ', '.join(moved)))
configs_o('kernel/configs.o')
ra, rb = RA.encode(), RB.encode()
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
ua, = set(re.findall(uts, open(CA + '/init/version-timestamp.o', 'rb').read()))
ub, = set(re.findall(uts, open(OB + '/init/version-timestamp.o', 'rb').read()))
mka, mkb = ('rp4pro=firstboot%s ' % MA).encode(), ('rp4pro=firstboot%s ' % MB).encode()
SUBS = [(ra, rb), (ua, ub), (mka, mkb)]
if len(ra) != len(rb):
    fail('release lengths differ')
def sub(x):
    for o, n in SUBS:
        x = x.replace(o, n)
    return x
def subfix(x):
    for o, n in SUBS:
        d = len(n) - len(o)
        x = x.replace(o + b'\0' * d, n) if d > 0 else x.replace(o, n + b'\0' * -d)
    return x
def strtab(x):
    out, i = [], 0
    for s in x.split(b'\0'):
        if s:
            out.append((i, s))
        i += len(s) + 1
    return out
for m in sorted(set(diff) & STR):
    a, b = pair(m)
    used = []
    for n in a:
        x, y = a[n]['data'], b[n]['data']
        if x == y or n == '.symtab':
            continue
        for o, nn in SUBS:
            if o in x:
                used.append('%s %s x%d' % (n, {ra: 'release', ua: 'UTS_VERSION', mka: 'marker'}[o], x.count(o)))
        if sub(x) == y:
            continue
        if len(x) == len(y) and subfix(x) == y:
            used.append('%s (fixed-size fields: the substituted strings keep their slots, NUL padding absorbs the length change)' % n)
            continue
        if a[n]['flags'] & 0x20 and len(x) == len(y) and [(i, sub(s)) for i, s in strtab(x)] == strtab(y):
            used.append('%s (string section, the shorter marker string left one byte of padding)' % n)
            continue
        fail('%s: section %s differs beyond the release / UTS / marker strings' % (m, n))
    sa, sb = syms(a), syms(b)
    if len(sa) != len(sb):
        fail('%s: symbol count differs' % m)
    names = list(a)
    def occ(x):
        return [(i.start(), len(nn) - len(o)) for o, nn in SUBS if len(nn) != len(o) for i in re.finditer(re.escape(o), x)]
    for x, y in zip(sa, sb):
        if x == y:
            continue
        oc = occ(a[names[x[3]]]['data']) if 0 < x[3] < len(names) else []
        nv = x[4] + sum(dl for p, dl in oc if p < x[4])
        ns = x[5] + sum(dl for p, dl in oc if x[4] <= p < x[4] + x[5])
        if x[:4] != y[:4] or (nv, ns) != y[4:6]:
            fail('%s: symbol %r -> %r' % (m, x, y))
        used.append('symbol %s %s' % (x[0], ('size %d -> %d' % (x[5], y[5])) if x[4] == y[4] else ('at %d -> %d, size %d -> %d' % (x[4], y[4], x[5], y[5]))))
    if not used:
        fail('%s: differs but nothing found' % m)
    expl.append('%s (%s)' % (m, '; '.join(used)))
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s; UTS_VERSION "%s" -> "%s"; marker firstboot%s -> firstboot%s' % (RA, RB, ua.decode(), ub.decode(), MA, MB))
for m in diff:
    print('DIFFERS %s' % m)
PYO
	python3 -I $X/objs28.py $R/ctl-27z-builtin $O $X/members.txt $R/ctl-27z-board.dtb $B $R/ctl-27z.config $O/.config $R/initramfs-27z.cpio $R/initramfs-28.cpio \
		$(cat rel-27z.txt) $REL 27z 28 > $X/objs28.txt || { cat $X/objs28.txt; exit 1; }
	grep -v '^DIFFERS ' $X/objs28.txt
	grep '^DIFFERS ' $X/objs28.txt | cut -d' ' -f2 > $X/differ.txt
	# control: the same member test with one changed .text byte in a copy of kernel/sys.o must fail
	mkdir -p $X/mut/kernel && cp -a $O/kernel/sys.o $X/mut/kernel/sys.o
	python3 -I - $X/mut/kernel/sys.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT
	mkdir -p $X/ob2 && for m in $(cat $X/members.txt) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob2/$(dirname $m); ln -s $O/$m $X/ob2/$m; done
	rm $X/ob2/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob2/kernel/sys.o
	python3 -I $X/objs28.py $R/ctl-27z-builtin $X/ob2 $X/members.txt $R/ctl-27z-board.dtb $B $R/ctl-27z.config $O/.config $R/initramfs-27z.cpio $R/initramfs-28.cpio \
		$(cat rel-27z.txt) $REL 27z 28 > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
	grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
		|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
	for f in drivers/cpuidle/cpuidle-psci.o drivers/cpuidle/dt_idle_states.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o \
		drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o arch/arm64/kernel/chopin-dtb.o; do
		cmp $O/$f $R/ctl-27z-builtin/$f || { echo "FAIL: $f differs from 27z's"; exit 1; }
	done
	cmp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o $R/ctl-27z-mtk_drm_crtc.o && cmp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o $R/ctl-27z-mtk_dsi.o || { echo "FAIL: display fix objects"; exit 1; }
	echo "unchanged and byte-identical to 27z's: cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o (27's display fix), mediatek-cpufreq-mcupm.o, chopin-dtb.o (board dtb)"
	# --- simdscan.py over the new object + every changed object with code, positive controls in the same run
	: > $X/simdlist.txt
	for m in $NO $(cat $X/differ.txt); do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' && echo $O/$m >> $X/simdlist.txt
	done
	for m in $(cat $X/differ.txt); do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || continue
		a=$(simd_count $O/$m); b=$(simd_count $R/ctl-27z-builtin/$m)
		test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 27z's $b"; exit 1; }
		echo "  $m: FP/SIMD instructions $a = 27z's $b (encodings)"
	done
	python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
	NL=$(wc -l < $X/simdlist.txt)
	test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
	test "$(head -n 1 $X/simdscan.txt | cut -d' ' -f1)" = 0 || { echo "FAIL: simdscan finds FP/SIMD in mtk-mcupm-lp.o: $(head -n 1 $X/simdscan.txt)"; exit 1; }
	BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
	set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
	test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
	echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
	test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed object: $BAD"; exit 1; }
	# --- vmlinux symbols: 27z's + the new driver's (and linker erratum-843419 veneers)
	python3 -I - $R/ctl-27z-vmlinux $O/vmlinux <<'PYSY'
import re, subprocess, sys
def names(p):
    return set(l.split()[-1] for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n') if len(l.split()) == 3)
a, b = names(sys.argv[1]), names(sys.argv[2])
gone, new = sorted(a - b), sorted(b - a)
want = {'mcupm_lp_thread', 'mcupm_lp_init', 'mbox3', 'mbox3_log', 'handshake', 'deep_idle', '__param_handshake', '__param_deep_idle',
        '__param_str_handshake', '__param_str_deep_idle'}
odd = [x for x in new if x not in want and not re.match(r'__initcall__kmod_mtk_mcupm_lp__\d+_\d+_mcupm_lp_init7$', x) and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
if gone or odd or not want <= set(new):
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r, missing %r' % (gone[:10], odd[:10], sorted(want - set(new))))
print('vmlinux symbol names: all of 27z\'s kept; new: %s' % ' '.join(new))
PYSY
	# --- modules: identical to 27z's except .modinfo release and the build-id; control: one flipped byte must fail
	mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$(cat rel-27z.txt).tar.gz -C $X/tp
	test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-27z.txt)#REL#" | LC_ALL=C sort)" \
		|| { echo "FAIL: tarball file list differs from 27z's"; exit 1; }
	cat > $X/mods28.py <<'PYMOD'
import os, struct, sys
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    return {d[so + s[0]:d.index(b'\0', so + s[0])].decode(): (d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])) for s in sh}
new, old, rn, ro = sys.argv[1:5]
n = 0
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        if not f.endswith('.ko'):
            continue
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs from 27z' % f)
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from image 27z\'s module' % (f, bad))
        n += 1
print('modules: %d (lib/modules + lib/ufs-ro), every section identical to image 27z\'s module except .modinfo (release) and the build-id note; same file list as 27z\'s tarball' % n)
PYMOD
	python3 -I $X/mods28.py $X/t $X/tp $REL $(cat rel-27z.txt) || exit 1
	cp -a $X/t $X/tm
	KM=$(find $X/tm -name panfrost.ko)
	python3 -I - $KM <<'PYMUT2'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT2
	python3 -I $X/mods28.py $X/tm $X/tp $REL $(cat rel-27z.txt) > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
	echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
	for f in modules.dep modules.alias modules.symbols modules.softdep modules.builtin modules.order; do
		test -e $X/t/lib/modules/$REL/$f || continue
		cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$(cat rel-27z.txt)/$f || { echo "FAIL: $f differs from 27z's"; exit 1; }
	done
	echo "modules.dep / alias / symbols / builtin / order = 27z's"
	diff <(tr '\0' '\n' < $R/ctl-27z-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
	grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 27z"; exit 1; }
	test "$(grep '^>' $X/bi.txt | sed 's/^> //' | cut -d: -f1 | LC_ALL=C sort | tr '\n' ' ')" = "mtk_mcupm_lp.parm=deep_idle mtk_mcupm_lp.parm=handshake mtk_mcupm_lp.parmtype=deep_idle mtk_mcupm_lp.parmtype=handshake " \
		|| { echo "FAIL: builtin modinfo gained more than the two parameters: $(cat $X/bi.txt)"; exit 1; }
	echo "modules.builtin.modinfo = 27z's + 4 lines: $(grep '^>' $X/bi.txt | sed 's/^> //' | cut -d: -f1 | tr '\n' ' ')"
	echo "28: image 27z + the MCUPM handshake / idle-state gate (one new built-in object, one new config symbol); DT, modules and every other object = 27z's"
fi
if [ $Z29 = 1 ]; then
	# --- 29 = 28 + the fan default (pwm-fan duty = max(pwm1, cooling floor); DT: QUIET 77 at boot, one 90 C emergency trip on
	# cpu-big0..3 / gpu0..1) + the board NTC zone (AUXADC + ntc_thermistor built in) + marker firstboot29.  Base = the 28 build,
	# whose files were saved from obj-23z before the rebuild (save-ctl-28.sh: ctl-28-*, sums ctl-28.sha256, ctl-28-builtin.sha256).
	# Every new test below is also run once on something that must fail it (27z, 28 or a deliberately changed copy).
	B28=rp4pro-boot28; DD=arch/arm64/boot/dts/mediatek
	F1="$DD/mt6893-retroid-rp4pro-fan-pwm.dtsi $DD/mt6893-retroid-rp4pro-gpu.dtsi $DD/mt6893-retroid-rp4pro.dts drivers/hwmon/pwm-fan.c"
	F2="$DD/mt6893-retroid-rp4pro-thermal.dtsi"
	NOF=drivers/hwmon/pwm-fan.o; NOA=drivers/iio/adc/mt6577_auxadc.o; NON=drivers/hwmon/ntc_thermistor.o
	for r in 26 26z 27 27z 28; do
		test -s rel-$r.txt || continue
		test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 29 release equals image $r's"; exit 1; }
	done
	test "$(git -C $K branch --show-current)" = rp4pro-boot29 || { echo "FAIL: $K is not on rp4pro-boot29"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "29 release = HEAD of rp4pro-boot29 ($H), differs from 26's, 26z's, 27's, 27z's and 28's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	# --- branch = 28 + exactly the three named commits, each touching only its files
	brchk29() {
		local b=$1 n
		n=$(git -C $K rev-list --count $b..HEAD)
		test "$n" = 3 || { echo "HEAD is $b + $n commits, not + 3"; return 1; }
		test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
		test "$(git -C $K diff --name-only HEAD~3 HEAD~2 | LC_ALL=C sort | tr '\n' ' ')" = "$F1 " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~3 HEAD~2 | tr '\n' ' ')"; return 1; }
		test "$(git -C $K diff --name-only HEAD~2 HEAD~1)" = "$F2" || { echo "commit 2 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
		test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_29.config || { echo "commit 3 is not the marker fragment alone"; return 1; }
		test "$(git -C $K log -1 --format=%s HEAD~2)" = "hwmon: pwm-fan, arm64: dts: rp4pro: fan at stock QUIET from boot, die trips only for emergencies (rp4pro local)" \
			&& test "$(git -C $K log -1 --format=%s HEAD~1)" = "arm64: dts: rp4pro: board temperature zone on the stock mtktsAP NTC (rp4pro local)" \
			&& test "$(git -C $K log -1 --format=%s HEAD)" = "arm64: configs: rp4pro: marker firstboot29 (28 + fan at stock QUIET with a 90 C emergency trip, board temperature zone)" \
			|| { echo "commit subjects differ"; return 1; }
		echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~2) (fan: pwm-fan.c, fan-pwm.dtsi, gpu.dtsi, rp4pro.dts) + $(git -C $K rev-parse --short=9 HEAD~1) (board zone: thermal.dtsi) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_29.config)"
	}
	BR=$(brchk29 $B28) || { echo "FAIL: branch: $BR"; exit 1; }
	echo "branch: $BR; $(git -C $K diff --stat $B28 HEAD | tail -1 | sed 's/^ *//')"
	BR=$(brchk29 rp4pro-boot27z) && { echo "FAIL: control: the branch check passes with base rp4pro-boot27z"; exit 1; }
	echo "  control: the same branch check with base rp4pro-boot27z fails ($BR)"
	RD=$(git -C $K diff -U0 $B28 HEAD -- $DD/mt6893-retroid-rp4pro.dts | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
	test -n "$RD" && ! echo "$RD" | grep -v -E '^[-+] \* ' && echo "mt6893-retroid-rp4pro.dts: comment lines only ($(echo "$RD" | grep -c '^-') -, $(echo "$RD" | grep -c '^+') +)" \
		|| { echo "FAIL: mt6893-retroid-rp4pro.dts changes more than comment lines: $RD"; exit 1; }
	RC=$(git -C $K diff -U0 rp4pro-boot27z $B28 -- $DD/mt6893-retroid-rp4pro.dts $DD/mt6893-retroid-rp4pro-gpu.dtsi | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ' || true)
	test -z "$RC" || { echo "FAIL: control assumption: 27z..28 already touched the DT"; exit 1; }
	git -C $K diff -U0 $B28 HEAD -- $DD/mt6893-retroid-rp4pro-gpu.dtsi | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ' > $X/gpud.txt
	grep -v -E '^[-+] \* ' $X/gpud.txt | grep -E '^-' | grep -v -E 'fan|temperature = <(50|60|70)000>|hysteresis = <5000>|type = "active"|cooling-device = <&fan [123] [123]>|^-	*};?$|^-$' \
		&& { echo "FAIL: gpu.dtsi removes lines other than the fan trips / maps"; exit 1; }
	grep -v -E '^[-+] \* ' $X/gpud.txt | grep -E '^\+' | grep -v -E 'fan_emergency|map-fan-emergency \{$|temperature = <90000>|hysteresis = <20000>|^\+	+type = "active";$' \
		&& { echo "FAIL: gpu.dtsi adds lines other than the emergency trip / map"; exit 1; }
	echo "gpu.dtsi: only the fan trips / maps replaced (and the comment above them); the mali passive / hot / critical trips untouched"
	test "$(git -C $K show $B28:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot28 /rp4pro=firstboot29 /'; printf 'CONFIG_MEDIATEK_MT6577_AUXADC=y\nCONFIG_SENSORS_NTC_THERMISTOR=y\n')" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_29.config | grep '^CONFIG_')" \
		&& echo "rp4pro_29.config: rp4pro_28.config's CONFIG lines with the marker firstboot29, + CONFIG_MEDIATEK_MT6577_AUXADC=y, CONFIG_SENSORS_NTC_THERMISTOR=y, nothing else" || { echo "FAIL: rp4pro_29.config"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/29
	test "$(ls $PD/*.patch | wc -l)" = 3 || { echo "FAIL: $PD does not hold 3 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse $B28..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 3 commits (patch-id)"
	# --- the 28 controls
	(cd $R && sha256sum -c --quiet ctl-28.sha256) || { echo "FAIL: ctl-28.sha256"; exit 1; }
	(cd $R/ctl-28-builtin && sha256sum -c --quiet ../ctl-28-builtin.sha256) && test "$(wc -l < $R/ctl-28-builtin.sha256)" = 4639 || { echo "FAIL: ctl-28-builtin"; exit 1; }
	(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-28.txt).tar.gz.sha256) || { echo "FAIL: 28 tarball"; exit 1; }
	test "$(sha256sum $R/boot-rp4pro-28.img | cut -d' ' -f1)" = 43ebbbd4eefc9c9de72c0dfc18b0d3ea432fec482ad7f3db8c49302a4d155f29 || { echo "FAIL: boot-rp4pro-28.img is not 43ebbbd4"; exit 1; }
	gzip -dc $R/Image-28.gz | strings | grep -q 'rp4pro=firstboot28 ' || { echo "FAIL: Image-28.gz is not firstboot28"; exit 1; }
	echo "controls: ctl-28.sha256 (incl. Image-28.gz, initramfs-28.cpio, boot-rp4pro-28.img 43ebbbd4), ctl-28-builtin.sha256 (4639 files) and 28's tarball verify"
	# --- configuration: 28's + the intended lines
	cat > $X/cfg29.py <<'PYC'
import re, sys
def rd(p):
    d = {}
    for l in open(p):
        l = l.rstrip('\n')
        m = re.match(r'^(CONFIG_\w+)=', l) or re.match(r'^# (CONFIG_\w+) is not set$', l)
        if m:
            if m.group(1) in d:
                sys.exit('FAIL: %s twice in %s' % (m.group(1), p))
            d[m.group(1)] = l
    return d
a, b = rd(sys.argv[1]), rd(sys.argv[2])
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(k for k in a if k in b and a[k] != b[k])
want = ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE', 'CONFIG_MEDIATEK_MT6577_AUXADC', 'CONFIG_SENSORS_NTC_THERMISTOR']
if gone or new or chg != want:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
if (a['CONFIG_MEDIATEK_MT6577_AUXADC'], b['CONFIG_MEDIATEK_MT6577_AUXADC']) != ('CONFIG_MEDIATEK_MT6577_AUXADC=m', 'CONFIG_MEDIATEK_MT6577_AUXADC=y') \
        or (a['CONFIG_SENSORS_NTC_THERMISTOR'], b['CONFIG_SENSORS_NTC_THERMISTOR']) != ('# CONFIG_SENSORS_NTC_THERMISTOR is not set', 'CONFIG_SENSORS_NTC_THERMISTOR=y'):
    sys.exit('FAIL: config: AUXADC / NTC lines %r %r' % (b['CONFIG_MEDIATEK_MT6577_AUXADC'], b['CONFIG_SENSORS_NTC_THERMISTOR']))
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot28 ', 'rp4pro=firstboot29 ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot29 ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker firstboot28 -> firstboot29')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-28.cpio"', '/initramfs-29.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-28 -> -29.cpio')
print('.config = %s (%d symbols) except CONFIG_CMDLINE (marker firstboot28 -> firstboot29), CONFIG_INITRAMFS_SOURCE (initramfs-28 -> -29.cpio), CONFIG_MEDIATEK_MT6577_AUXADC m -> y, CONFIG_SENSORS_NTC_THERMISTOR not set -> y' % (sys.argv[1].split('/')[-1], len(a)))
PYC
	python3 -I $X/cfg29.py $R/ctl-28.config $O/.config || exit 1
	python3 -I $X/cfg29.py $R/ctl-27z.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 27z's config"; exit 1; }
	echo "  control: the same config check against ctl-27z.config fails ($(cat $X/cfgc.txt))"
	test "$(echo "$CL" | sed 's/rp4pro=firstboot29 /rp4pro=firstboot28 /')" = "$(gzip -dc $R/Image-28.gz | strings | grep 'rp4pro=firstboot28 ' | head -1)" \
		&& echo "Image cmdline = image 28's (from Image-28.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 28's beyond the marker"; exit 1; }
	mkdir $X/cpio28 && (cd $X/cpio28 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-28.cpio)
	DC=$(diff -rq $X/cpio28 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio28/init and $X/cpio/init differ;" && test "$(diff $X/cpio28/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio28/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(28|29)' \
		&& echo "embedded cpio = image 28's except /init's two VARIANT lines (28 -> 29)" || { echo "FAIL: cpio differs from 28's: $DC"; exit 1; }
	# --- device tree: 28's except the fan / thermal / AUXADC nodes (structured compare of the two dtbs; phandle renumbering
	# accepted only where both values point to the same node path)
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
	cat > $X/dt29.py <<'PYDT'
import struct, sys
# dt29.py <old dtb> <new dtb> [<normalized old out> <normalized new out>]
# Structured compare of two flattened device trees (image 28's board dtb vs 29's).  Phandle values are renumbered by dtc
# when referenced nodes come and go, so a property cell that differs is accepted only when both values are phandles of
# nodes with the same path in their own tree.  Everything else must be equal except the listed changes, whose new values
# are checked exactly.  Exit 1 with FAIL on any other difference or on a missing expected change.
def parse(p):
    d = open(p, 'rb').read()
    magic, tot, ost, ostr, orsv, ver, lcv, cpu, sstr, sst = struct.unpack_from('>10I', d, 0)
    if magic != 0xd00dfeed:
        sys.exit('FAIL: dt: %s is not a dtb' % p)
    rsv, i = [], orsv
    while True:
        a, n = struct.unpack_from('>QQ', d, i); i += 16
        if a == 0 and n == 0:
            break
        rsv.append((a, n))
    nodes, order, stack, i = {}, {}, [], ost
    while True:
        tok, = struct.unpack_from('>I', d, i); i += 4
        if tok == 1:
            e = d.index(b'\0', i); name = d[i:e].decode(); i = (e + 4) & ~3
            path = '/' if not stack else (stack[-1].rstrip('/') + '/' + name)
            if stack:
                order[stack[-1]].append(path)
            stack.append(path); nodes[path] = {}; order[path] = []
        elif tok == 2:
            stack.pop()
        elif tok == 3:
            ln, no = struct.unpack_from('>II', d, i); i += 8
            e = d.index(b'\0', ostr + no); pn = d[ostr + no:e].decode()
            nodes[stack[-1]][pn] = (d[i:i + ln], i); i = (i + ln + 3) & ~3
        elif tok == 4:
            continue
        elif tok == 9:
            break
        else:
            sys.exit('FAIL: dt: bad token %d in %s' % (tok, p))
    ph = {}
    for p_, pr in nodes.items():
        if 'phandle' in pr:
            v, = struct.unpack('>I', pr['phandle'][0])
            if v in ph:
                sys.exit('FAIL: dt: phandle %#x twice' % v)
            ph[v] = p_
    return dict(nodes=nodes, order=order, ph=ph, rsv=rsv, cpu=cpu, ver=ver)
def cells(b):
    return list(struct.unpack('>%dI' % (len(b) // 4), b)) if len(b) % 4 == 0 else None
def u32(t, p, n):
    v = cells(t['nodes'][p][n][0])
    return v[0] if v and len(v) == 1 else None
A, B = parse(sys.argv[1]), parse(sys.argv[2])
fails = []
def fail(m):
    fails.append(m)
if (A['rsv'], A['cpu'], A['ver']) != (B['rsv'], B['cpu'], B['ver']):
    fail('header / memreserve differ')
na, nb = A['nodes'], B['nodes']
ZF = ['cpu-big0', 'cpu-big1', 'cpu-big2', 'cpu-big3', 'gpu0', 'gpu1']
want_rm, want_add = set(), set()
for z in ZF:
    for k in ('low', 'mid', 'full'):
        want_rm.add('/thermal-zones/%s-thermal/trips/trip-fan-%s' % (z, k))
        want_rm.add('/thermal-zones/%s-thermal/cooling-maps/map-fan-%s' % (z, k))
    want_add.add('/thermal-zones/%s-thermal/trips/trip-fan-emergency' % z)
    want_add.add('/thermal-zones/%s-thermal/cooling-maps/map-fan-emergency' % z)
NTC, BZ, AUX, FAN, INFRA = '/thermistor-board', '/thermal-zones/board-thermal', '/auxadc@11001000', '/pwm-fan', '/infracfg_ao@10001000'
want_add |= {NTC, BZ}
rm, add = set(na) - set(nb), set(nb) - set(na)
if rm != want_rm:
    fail('removed nodes %r, expected %r' % (sorted(rm - want_rm), sorted(want_rm - rm)))
if add != want_add:
    fail('added nodes: unexpected %r, missing %r' % (sorted(add - want_add), sorted(want_add - add)))
# common nodes: same child order, same property names, values equal modulo renumbered phandles
renum, changed = 0, {}
for p in sorted(set(na) & set(nb)):
    if [c for c in A['order'][p] if c in nb] != [c for c in B['order'][p] if c in na]:
        fail('%s: child order differs' % p)
    pa, pb = na[p], nb[p]
    if list(pa) != list(pb):
        fail('%s: property names %r -> %r' % (p, list(pa), list(pb)))
        continue
    for n in pa:
        x, y = pa[n][0], pb[n][0]
        if n == 'phandle' or x == y:
            continue
        cx, cy = cells(x), cells(y)
        if cx is not None and cy is not None and len(cx) == len(cy):
            bad = [i for i, (u, v) in enumerate(zip(cx, cy)) if u != v and not (u in A['ph'] and v in B['ph'] and A['ph'][u] == B['ph'][v])]
            if not bad:
                renum += 1
                continue
        changed[(p, n)] = (x, y)
def strs(b):
    return b.rstrip(b'\0').split(b'\0')
want_chg = {(FAN, 'cooling-levels'), (AUX, 'compatible'), (AUX, 'clocks')}
if set(changed) != want_chg:
    fail('changed properties %r, expected %r' % (sorted(changed), sorted(want_chg)))
else:
    if cells(changed[(FAN, 'cooling-levels')][1]) != [77, 128, 191, 255] or cells(changed[(FAN, 'cooling-levels')][0]) != [0, 77, 140, 255]:
        fail('pwm-fan cooling-levels %r' % cells(changed[(FAN, 'cooling-levels')][1]))
    if strs(changed[(AUX, 'compatible')][1]) != [b'mediatek,mt6893-auxadc', b'mediatek,mt8173-auxadc']:
        fail('auxadc compatible %r' % changed[(AUX, 'compatible')][1])
    ca, cb = cells(changed[(AUX, 'clocks')][0]), cells(changed[(AUX, 'clocks')][1])
    if len(cb) != 2 or B['ph'].get(cb[0]) != INFRA or cb[1] != 26 or A['ph'].get(ca[0]) != INFRA:
        fail('auxadc clocks %r (old %r)' % (cb, ca))
    if strs(nb[AUX]['clock-names'][0]) != [b'main']:
        fail('auxadc clock-names')
def ref(t, p, n, idx=0):
    c = cells(t['nodes'][p][n][0])
    return t['ph'].get(c[idx]) if c else None
# added nodes, exact contents
if not fails:
    for z in ZF:
        tp = '/thermal-zones/%s-thermal/trips/trip-fan-emergency' % z
        mp = '/thermal-zones/%s-thermal/cooling-maps/map-fan-emergency' % z
        t = nb[tp]
        if sorted(t) != ['hysteresis', 'phandle', 'temperature', 'type'] or u32(B, tp, 'temperature') != 90000 or u32(B, tp, 'hysteresis') != 20000 or t['type'][0] != b'active\0':
            fail('%s: %r' % (tp, {k: v[0] for k, v in t.items()}))
        m = nb[mp]; cd = cells(m['cooling-device'][0])
        if sorted(m) != ['cooling-device', 'trip'] or ref(B, mp, 'trip') != tp or len(cd) != 3 or B['ph'].get(cd[0]) != FAN or cd[1:] != [3, 3]:
            fail('%s: %r' % (mp, {k: v[0] for k, v in m.items()}))
    t = nb[NTC]
    io = cells(t['io-channels'][0])
    if sorted(t) != ['#thermal-sensor-cells', 'compatible', 'io-channels', 'phandle', 'pulldown-ohm', 'pullup-ohm', 'pullup-uv'] \
            or strs(t['compatible'][0]) != [b'murata,ncp03wf104'] or len(io) != 2 or B['ph'].get(io[0]) != AUX or io[1] != 0 \
            or u32(B, NTC, 'pullup-uv') != 1800000 or u32(B, NTC, 'pullup-ohm') != 100000 or u32(B, NTC, 'pulldown-ohm') != 0 or u32(B, NTC, '#thermal-sensor-cells') != 0:
        fail('%s: %r' % (NTC, {k: v[0] for k, v in t.items()}))
    t = nb[BZ]
    if sorted(t) != ['polling-delay', 'polling-delay-passive', 'thermal-sensors'] or B['order'][BZ] or u32(B, BZ, 'polling-delay') != 5000 \
            or u32(B, BZ, 'polling-delay-passive') != 0 or len(cells(t['thermal-sensors'][0])) != 1 or ref(B, BZ, 'thermal-sensors') != NTC:
        fail('%s: %r children %r' % (BZ, {k: v[0] for k, v in t.items()}, B['order'][BZ]))
    if '#io-channel-cells' not in nb[AUX] or u32(B, AUX, '#io-channel-cells') != 1:
        fail('auxadc #io-channel-cells')
# whole-tree invariants of the new dtb: the only active trips are the six emergency trips, the only fan maps their maps
act = sorted(p for p, pr in nb.items() if 'type' in pr and pr['type'][0] == b'active\0')
if act != sorted('/thermal-zones/%s-thermal/trips/trip-fan-emergency' % z for z in ZF):
    fail('active trips in the new dtb: %r' % act)
fan_ph = [v for v, p in B['ph'].items() if p == FAN]
fm = sorted(p for p, pr in nb.items() if 'cooling-device' in pr and cells(pr['cooling-device'][0])[0] in fan_ph)
if fm != sorted('/thermal-zones/%s-thermal/cooling-maps/map-fan-emergency' % z for z in ZF):
    fail('fan cooling maps in the new dtb: %r' % fm)
if fails:
    for f in fails:
        print('FAIL: dt: ' + f)
    sys.exit(1)
print('dtb: %d nodes -> %d; removed %d (trip-fan-low/mid/full + map-fan-low/mid/full on cpu-big0..3, gpu0..1); added %d (trip-fan-emergency 90000/20000 active + map-fan-emergency <&pwm-fan 3 3> on the same six zones, %s, %s)'
      % (len(na), len(nb), len(rm), len(add), NTC, BZ))
print('dtb: changed properties exactly: pwm-fan cooling-levels <0 77 140 255> -> <77 128 191 255>; auxadc compatible mt6768-auxadc -> mt6893-auxadc, mt8173-auxadc; auxadc clocks <&infracfg_ao 0x25> -> <&infracfg_ao 26> (CLK_INFRA_AO_AUXADC)')
print('dtb: thermistor-board murata,ncp03wf104 io-channels <&auxadc 0> pullup 1800000 uV / 100000 ohm, pulldown 0, ground-connected; board-thermal polling 5000 / passive 0, no trips, no cooling maps')
print('dtb: every other node and property equal (%d property values differ only by renumbered phandles that point to the same node path); the only active trips and fan maps are the six emergency ones' % renum)
# normalized renderings for a readable diff: renumbered phandle cells (value differs, same target path) and the known
# reference cells (trip, cooling-device, io-channels, thermal-sensors, clocks: first cell) written as &path, the rest in hex
if len(sys.argv) > 4:
    REFS = {'trip': [0], 'cooling-device': [0], 'io-channels': [0], 'thermal-sensors': [0], 'clocks': [0]}
    def render(t, other, out):
        lines = []
        for p in sorted(t['nodes']):
            lines.append('%s {' % p)
            for n, (v, _) in t['nodes'][p].items():
                if n == 'phandle':
                    lines.append('\t%s = <phandle>;' % n); continue
                c = cells(v)
                if v.endswith(b'\0') and all(32 <= ch < 127 for s in strs(v) for ch in s) and all(strs(v)):
                    lines.append('\t%s = %s;' % (n, ', '.join('"%s"' % s.decode() for s in strs(v)))); continue
                if c is None:
                    lines.append('\t%s = [%s];' % (n, v.hex())); continue
                ov = other['nodes'].get(p, {}).get(n, (None,))[0]
                oc = cells(ov) if ov is not None else None
                r = []
                for i, x in enumerate(c):
                    if x in t['ph'] and ((oc and len(oc) == len(c) and oc[i] != x and oc[i] in other['ph'] and other['ph'][oc[i]] == t['ph'][x]) or (n in REFS and i in REFS[n])):
                        r.append('&' + t['ph'][x])
                    else:
                        r.append('%#x' % x)
                lines.append('\t%s = <%s>;' % (n, ' '.join(r)))
            lines.append('};')
        open(out, 'w').write('\n'.join(lines) + '\n')
    render(A, B, sys.argv[3]); render(B, A, sys.argv[4])
PYDT
	python3 -I $X/dt29.py $R/ctl-28-board.dtb $B $R/dt29-28.txt $R/dt29-29.txt || exit 1
	diff -u $R/dt29-28.txt $R/dt29-29.txt > $R/dt29.diff || true
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-28-board.dtb > $X/d28.dts; $O/scripts/dtc/dtc -q -I dtb -O dts $B > $X/d29.dts
	diff -u $X/d28.dts $X/d29.dts > $R/dt29-raw.diff || true
	echo "dtb: normalized diff out-rp4pro/dt29.diff ($(grep -c '^[-+][^-+]' $R/dt29.diff) lines), raw dtc -O dts diff out-rp4pro/dt29-raw.diff ($(grep -c '^[-+][^-+]' $R/dt29-raw.diff) lines, most of them renumbered phandles)"
	python3 -I $X/dt29.py $R/ctl-28-board.dtb $R/ctl-28-board.dtb > $X/dtc1.txt 2>&1 && { echo "FAIL: control: the dt check passes on 28's dtb against itself"; exit 1; }
	echo "  control: the same dt check with 28's dtb as the new one fails ($(head -1 $X/dtc1.txt))"
	python3 -I - $B $X/mut.dtb <<'PYMD'
import struct, sys
d = bytearray(open(sys.argv[1], 'rb').read())
ost, ostr = struct.unpack_from('>II', d, 8)
i, depth, name, hit = ost, [], None, None
while True:
    t, = struct.unpack_from('>I', d, i); i += 4
    if t == 1:
        e = d.index(b'\0', i); depth.append(d[i:e].decode()); i = (e + 4) & ~3
    elif t == 2:
        depth.pop()
    elif t == 3:
        ln, no = struct.unpack_from('>II', d, i); i += 8
        pn = d[ostr + no:d.index(b'\0', ostr + no)].decode()
        if depth == ['', 'thermal-zones', 'cpu-big0-thermal', 'trips', 'trip-alert'] and pn == 'temperature':
            hit = i
        i = (i + ln + 3) & ~3
    elif t == 9:
        break
d[hit + 3] ^= 0x01
open(sys.argv[2], 'wb').write(d)
PYMD
	python3 -I $X/dt29.py $R/ctl-28-board.dtb $X/mut.dtb > $X/dtc2.txt 2>&1 && { echo "FAIL: control: the dt check passes with cpu-big0 trip-alert temperature changed by 1"; exit 1; }
	echo "  control: the same dt check on a copy of 29's dtb with cpu-big0's 82 C passive trip changed by 1 mC fails ($(head -1 $X/dtc2.txt))"
	# --- the new code in the built objects, absent from the 28 build (negative control)
	cat > $X/fan29.py <<'PYN'
import re, subprocess, sys
# fan29.py <pwm-fan.o> <builtin.modinfo> <vmlinux> <Image> [<objdump -dr text to use instead of the object's>]
ob, mi, vm, im = sys.argv[1:5]
alt = sys.argv[5] if len(sys.argv) > 5 else None
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def strs(p):
    return run('strings', '-a', p).split('\n')
LOG = 'rp4pro: duty = max(pwm1, cooling floor), pwm1 %u at boot, full until a thermal zone binds'
so, sv, si = strs(ob), strs(vm), strs(im)
mod = open(mi, 'rb').read().split(b'\0')
items = [('pwm-fan.o: log string "%s"' % LOG, any(LOG in x for x in so)),
         ('vmlinux: the same log string', any(LOG in x for x in sv)),
         ('Image: the same log string', any(LOG in x for x in si))]
dis = open(alt).read() if alt else run('objdump', '-dr', ob)
funcs, cur = {}, None
for l in dis.split('\n'):
    m = re.match(r'^[0-9a-f]+ <([^>]+)>:$', l)
    if m:
        cur = m.group(1); funcs[cur] = []; continue
    if cur and l.strip():
        funcs[cur].append(l)
def calls(f, tgt):
    return any(re.search(r'R_AARCH64_CALL26\s+%s$' % re.escape(tgt), l) for l in funcs.get(f, []))
def csel_hs(f):
    return any(re.search(r'\tcsel\t\S+, \S+, \S+, (hs|cs)\b', l) for l in funcs.get(f, []))
# duty = max(pwm1, cooling-levels[state]) compiles (pwm_fan_apply and __set_pwm inlined) to an unsigned cmp + csel ..., hs (= cs) in
# both callers; image 28's pwm-fan.o has no csel in either function
items.append(('pwm-fan.o: pwm_fan_set_cur_state (thermal) takes max(pwm1, cooling level): csel ..., hs', csel_hs('pwm_fan_set_cur_state')))
items.append(('pwm-fan.o: pwm_fan_write (pwm1) takes max(pwm1, cooling floor): csel ..., hs', csel_hs('pwm_fan_write')))
items.append(('builtin modinfo: mt6577_auxadc and ntc_thermistor built in (of aliases for mediatek,mt8173-auxadc and murata,ncp03wf104)',
              any(x.startswith(b'mt6577_auxadc.') and b'mediatek,mt8173-auxadc' in x for x in mod) and any(x.startswith(b'ntc_thermistor.') and b'murata,ncp03wf104' in x for x in mod)))
items.append(('vmlinux: the two match strings and "Thermistor type: %s successfully probed."', any(x == 'murata,ncp03wf104' for x in sv) and any(x == 'mediatek,mt8173-auxadc' for x in sv) and any('successfully probed' in x and 'Thermistor' in x for x in sv)))
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYN
	gzip -dc $R/Image-28.gz > $X/Image28
	python3 -I $X/fan29.py $O/$NOF $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n29.txt
	python3 -I $X/fan29.py $R/ctl-28-builtin/$NOF $R/ctl-28-modules.builtin.modinfo $R/ctl-28-vmlinux $X/Image28 > $X/n28.txt
	objdump -dr $O/$NOF | awk '/<pwm_fan_set_cur_state>:$/{f=1} /^$/{f=0} {if (f) sub(/\tcsel\t/, "\tmov\t"); print}' > $X/nocsel.txt
	cmp -s <(objdump -dr $O/$NOF) $X/nocsel.txt && { echo "FAIL: csel control: the edit changed nothing"; exit 1; }
	python3 -I $X/fan29.py $O/$NOF $BI $O/vmlinux $O/arch/arm64/boot/Image $X/nocsel.txt > $X/nnocsel.txt
	echo "new code in this build (29):"; cat $X/n29.txt
	echo "the same test on the 28 build's files (ctl-28-*, Image-28.gz; negative control, must find none):"; cat $X/n28.txt
	grep -qx 'PRESENT 7 OF 7' $X/n29.txt || { echo "FAIL: new code missing from the 29 build"; exit 1; }
	grep -qx 'PRESENT 0 OF 7' $X/n28.txt || { echo "FAIL: control: the 28 build has items of the new code"; exit 1; }
	grep -q '^  ABSENT  pwm-fan.o: pwm_fan_set_cur_state (thermal) takes max' $X/nnocsel.txt && grep -qx 'PRESENT 6 OF 7' $X/nnocsel.txt \
		&& echo "  control: the max test on a disassembly with pwm_fan_set_cur_state's csel replaced by mov fails" || { cat $X/nnocsel.txt; echo "FAIL: csel control did not fail"; exit 1; }
	# --- FP/SIMD: the changed and the two new objects; positive controls in the same run
	NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
	for m in $NOF $NOA $NON; do
		n=$(simd_count $O/$m)
		test "$n" = 0 && test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: $m FP/SIMD $n (controls $NCT / $NS23)"; exit 1; }
		echo "$m: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$m | grep -c -E '^ +[0-9a-f]+:') instructions)"
	done
	echo "  positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
	# --- built-in objects: the member list = 28's + the two new drivers; every other member = 28's or explained
	(cd $O && ar t vmlinux.a) > $X/members.txt
	test "$(diff $R/ctl-28-vmlinux.a.list $X/members.txt | grep '^[<>]' | LC_ALL=C sort | tr '\n' ' ')" = "> $NON > $NOA " || { echo "FAIL: vmlinux.a members differ from 28's beyond $NOA $NON: $(diff $R/ctl-28-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
	echo "vmlinux.a: $(wc -l < $X/members.txt) members = 28's $(wc -l < $R/ctl-28-vmlinux.a.list) + $NOA + $NON"
	cat > $X/objs29.py <<'PYO'
import gzip, re, struct, subprocess, sys
# objs29.py <ctl builtin dir> <obj dir> <member list> <ctl dtb> <dtb> <ctl config> <config> <ctl cpio> <cpio> <rel a> <rel b> <ma> <mb>
CA, OB, LIST, DTA, DTB, CFA, CFB, IA, IB, RA, RB, MA, MB = sys.argv[1:14]
def fail(m):
    sys.exit('FAIL: objects: ' + m)
def strip(p):
    import os, tempfile
    fd, t = tempfile.mkstemp(suffix='.o'); os.close(fd)
    try:
        subprocess.run(['objcopy', '--strip-debug', p, t], capture_output=True, check=True)
        return open(t, 'rb').read()
    finally:
        os.unlink(t)
def elf(d):
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    out = {}
    for s in sh:
        n = d[so + s[0]:d.index(b'\0', so + s[0])].decode()
        out[n] = dict(type=s[1], flags=s[2], data=d[s[4]:s[4] + s[5]] if s[1] != 8 else b'', size=s[5])
    return out
def syms(e):
    st, ss = e['.symtab']['data'], e['.strtab']['data']
    return [(ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size) for nm, info, oth, shn, val, size in
            (struct.unpack_from('<IBBHQQ', st, i) for i in range(0, len(st), 24))]
mem = open(LIST).read().split()
NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}
diff = []
for m in [x for x in mem if x not in NEWO] + ['init/version-timestamp.o', '.vmlinux.export.o']:
    a, b = open(CA + '/' + m, 'rb').read(), open(OB + '/' + m, 'rb').read()
    if a != b:
        diff.append(m)
PAY = {'usr/initramfs_data.o', 'kernel/configs.o'}
STR = {'init/version.o', 'init/version-timestamp.o', 'kernel/sys.o', 'kernel/module/main.o', 'drivers/base/firmware_loader/main.o',
       'drivers/of/fdt.o', 'arch/arm64/kernel/pi/idreg-override.pi.o'}
DTO, FANO, EXO = 'arch/arm64/kernel/chopin-dtb.o', 'drivers/hwmon/pwm-fan.o', '.vmlinux.export.o'
REQ = PAY | {DTO, FANO, EXO}
if not set(diff) <= REQ | STR or not REQ <= set(diff):
    fail('differing members %r, allowed %r (payload ones, chopin-dtb.o, pwm-fan.o and .vmlinux.export.o required)' % (sorted(diff), sorted(REQ | STR)))
print('objects: %d members (without the 2 new ones) + version-timestamp.o + .vmlinux.export.o: %d byte-identical to the 28 build\'s (same tree and obj dir, debug info included), %d differ'
      % (len(mem) - 2, len(mem) - len(diff), len(diff)))
expl = []
def pair(m):
    a, b = elf(strip(CA + '/' + m)), elf(strip(OB + '/' + m))
    if list(a) != list(b):
        fail('%s: section lists differ' % m)
    for n in a:
        if (a[n]['type'], a[n]['flags']) != (b[n]['type'], b[n]['flags']):
            fail('%s: section %s type/flags differ' % (m, n))
    return a, b
def payload(m, sec, check, endsym):
    a, b = pair(m)
    other = [n for n in a if a[n]['data'] != b[n]['data'] and n not in sec + ['.symtab']]
    if other:
        fail('%s: sections %r differ beyond the payload' % (m, other))
    check(a, 0); check(b, 1)
    sa, sb = syms(a), syms(b)
    d = [x[0] for x, y in zip(sa, sb) if x != y]
    if len(sa) != len(sb) or any(n not in (endsym, '$d') for n in d):
        fail('%s: symbols differ beyond %s: %r' % (m, endsym, d))
    expl.append('%s (%s = the payload; only %s may move)' % (m, '+'.join(sec), endsym))
def chk_cpio(e, i):
    if gzip.decompress(e['.init.ramfs']['data']) != open((IA, IB)[i], 'rb').read():
        fail('initramfs_data.o payload is not the cpio')
    if struct.unpack('<Q', e['.init.ramfs.info']['data'])[0] != len(e['.init.ramfs']['data']):
        fail('__initramfs_size != payload length')
def chk_cfg(e, i):
    r = e['.rodata']['data']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != open((CFA, CFB)[i], 'rb').read():
        fail('configs.o payload is not the .config')
payload('usr/initramfs_data.o', ['.init.ramfs', '.init.ramfs.info'], chk_cpio, '__irf_end')
def chk_dtb(e, i):
    if e['.rodata']['data'] != open((DTA, DTB)[i], 'rb').read():
        fail('chopin-dtb.o payload is not the dtb')
payload(DTO, ['.rodata'], chk_dtb, '_binary_chopin_board_dtb_end')
expl.append('%s (the code change of commit 1, see the tests above)' % FANO)
def export_o(m):
    # .vmlinux.export.o (modpost's .vmlinux.export.c): the ksymtab entries plus MODULE_INFO alias strings of every built-in
    # module.  The two newly built-in drivers add their of: aliases to .modinfo; the __UNIQUE_ID_modinfo_<counter> symbols
    # after them are renumbered.  Everything else must be equal: every other section's data, every relocation (compared by
    # symbol name), every other symbol (by name and attributes).
    a, b = pair(m)
    sa, sb = syms(a), syms(b)
    names = list(a)
    for n in names:
        if n in ('.modinfo', '.symtab', '.strtab') or n.startswith('.rela'):
            continue
        if a[n]['data'] != b[n]['data']:
            fail('%s: section %s differs' % (m, n))
    ma, mb = a['.modinfo']['data'].split(b'\0'), b['.modinfo']['data'].split(b'\0')
    add = [x for x in mb if x not in ma]
    if [x for x in mb if x in set(ma)] != ma or not add or any(not re.match(rb'^(mt6577_auxadc|ntc_thermistor)\.alias=(of:N\*T\*C|platform:)', x) for x in add):
        fail('%s: .modinfo differs beyond added mt6577_auxadc / ntc_thermistor aliases' % m)
    if len(set(mb)) != len(mb) - mb.count(b''):
        pass
    for n in names:
        if not n.startswith('.rela'):
            continue
        def ent(e, s_):
            d = e[n]['data']
            return [(o_, s_[i >> 32][0] if not s_[i >> 32][0].startswith('__UNIQUE_ID_modinfo') else '<modinfo>', i & 0xffffffff, ad) for o_, i, ad in (struct.unpack_from('<QQq', d, k) for k in range(0, len(d), 24))]
        if n != '.rela.modinfo' and ent(a, sa) != ent(b, sb):
            fail('%s: %s differs beyond symbol renumbering' % (m, n))
    mi = names.index('.modinfo')
    pa = {x[0]: (x[1], x[2], x[3], x[4], x[5]) for x in sa if not x[0].startswith('__UNIQUE_ID_modinfo')}
    pb = {x[0]: (x[1], x[2], x[3], x[4], x[5]) for x in sb if not x[0].startswith('__UNIQUE_ID_modinfo')}
    ua = [x for x in sa if x[0].startswith('__UNIQUE_ID_modinfo')]; ub = [x for x in sb if x[0].startswith('__UNIQUE_ID_modinfo')]
    if pa != pb or any(x[3] != mi for x in ua + ub) or len(ub) - len(ua) != len(add):
        fail('%s: symbols differ beyond the __UNIQUE_ID_modinfo ones (%d -> %d, %d strings added)' % (m, len(ua), len(ub), len(add)))
    expl.append('%s (.modinfo + %d alias strings (of: + platform:) of mt6577_auxadc / ntc_thermistor, now built in; %d __UNIQUE_ID_modinfo symbols renumbered; ksymtab sections, relocations by name and all other symbols equal)' % (m, len(add), len(ub)))
export_o(EXO)
def configs_o(m):
    # kernel/configs.o: .rodata = "IKCFG_ST" + gzip(.config) + "IKCFG_ED" + the proc_ops struct (8-aligned).  One more config
    # line makes the payload longer, so the struct, the relocations into it and the symbols after the payload move by the
    # same aligned shift; everything else must be equal.
    a, b = pair(m)
    chk_cfg(a, 0); chk_cfg(b, 1)
    ra_, rb_ = a['.rodata']['data'], b['.rodata']['data']
    sa_, sb_ = ra_.index(b'IKCFG_ST'), rb_.index(b'IKCFG_ST')
    ea, eb = ra_.index(b'IKCFG_ED'), rb_.index(b'IKCFG_ED')
    al = lambda x: (x + 7) & ~7
    ta, tb = al(ea + 8), al(eb + 8)
    sh = tb - ta
    if sa_ != sb_ or ra_[:sa_] != rb_[:sb_] or ra_[ea:ta] != b'IKCFG_ED' + b'\0' * (ta - ea - 8) or rb_[eb:tb] != b'IKCFG_ED' + b'\0' * (tb - eb - 8) or ra_[ta:] != rb_[tb:]:
        fail('%s: .rodata differs beyond the payload and the shifted tail' % m)
    names = list(a)
    rod = names.index('.rodata')
    sya, syb = syms(a), syms(b)
    if len(sya) != len(syb):
        fail('%s: symbol count differs' % m)
    secsym, moved = set(), []
    for i, (x, y) in enumerate(zip(sya, syb)):
        if x[3] == rod and x[1] & 0xf == 3:
            secsym.add(i)
        if x == y:
            continue
        if x[:4] != y[:4] or x[5] != y[5] or x[3] != rod:
            fail('%s: symbol %r -> %r' % (m, x, y))
        if x[0] == 'kernel_config_data_end' and (x[4], y[4]) == (ea, eb):
            moved.append(x[0]); continue
        if x[0] == '$d' and (x[4], y[4]) == (ea + 8, eb + 8):
            moved.append('$d (end of IKCFG_ED)'); continue
        if x[4] >= ta and y[4] == x[4] + sh:
            moved.append(x[0]); continue
        fail('%s: symbol %r -> %r' % (m, x, y))
    for n in names:
        if n in ('.rodata', '.symtab') or a[n]['data'] == b[n]['data']:
            continue
        if not n.startswith('.rela'):
            fail('%s: section %s differs' % (m, n))
        tgt = n[5:]
        A, B = a[n]['data'], b[n]['data']
        if len(A) != len(B):
            fail('%s: %s entry count differs' % (m, n))
        for i in range(0, len(A), 24):
            oa, ia, aa = struct.unpack_from('<QQq', A, i)
            ob, ib, ab = struct.unpack_from('<QQq', B, i)
            if ia != ib:
                fail('%s: %s entry %d symbol/type differs' % (m, n, i // 24))
            if ob != (oa + sh if tgt == '.rodata' and oa >= ta else oa):
                fail('%s: %s entry %d offset %#x -> %#x' % (m, n, i // 24, oa, ob))
            if ab != (aa + sh if (ia >> 32) in secsym and aa >= ta else aa):
                fail('%s: %s entry %d addend %#x -> %#x' % (m, n, i // 24, aa, ab))
    expl.append('%s (.rodata = IKCFG_ST + gzip of each build\'s .config + IKCFG_ED; the proc_ops tail, the relocations into it and the symbols after the payload moved by %+d: %s)' % (m, sh, ', '.join(moved)))
configs_o('kernel/configs.o')
ra, rb = RA.encode(), RB.encode()
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
ua, = set(re.findall(uts, open(CA + '/init/version-timestamp.o', 'rb').read()))
ub, = set(re.findall(uts, open(OB + '/init/version-timestamp.o', 'rb').read()))
mka, mkb = ('rp4pro=firstboot%s ' % MA).encode(), ('rp4pro=firstboot%s ' % MB).encode()
SUBS = [(ra, rb), (ua, ub), (mka, mkb)]
if len(ra) != len(rb):
    fail('release lengths differ')
def sub(x):
    for o, n in SUBS:
        x = x.replace(o, n)
    return x
def subfix(x):
    for o, n in SUBS:
        d = len(n) - len(o)
        x = x.replace(o + b'\0' * d, n) if d > 0 else x.replace(o, n + b'\0' * -d)
    return x
def strtab(x):
    out, i = [], 0
    for s in x.split(b'\0'):
        if s:
            out.append((i, s))
        i += len(s) + 1
    return out
for m in sorted(set(diff) & STR):
    a, b = pair(m)
    used = []
    for n in a:
        x, y = a[n]['data'], b[n]['data']
        if x == y or n == '.symtab':
            continue
        for o, nn in SUBS:
            if o in x:
                used.append('%s %s x%d' % (n, {ra: 'release', ua: 'UTS_VERSION', mka: 'marker'}[o], x.count(o)))
        if sub(x) == y:
            continue
        if len(x) == len(y) and subfix(x) == y:
            used.append('%s (fixed-size fields: the substituted strings keep their slots, NUL padding absorbs the length change)' % n)
            continue
        if a[n]['flags'] & 0x20 and len(x) == len(y) and [(i, sub(s)) for i, s in strtab(x)] == strtab(y):
            used.append('%s (string section, the shorter marker string left one byte of padding)' % n)
            continue
        fail('%s: section %s differs beyond the release / UTS / marker strings' % (m, n))
    sa, sb = syms(a), syms(b)
    if len(sa) != len(sb):
        fail('%s: symbol count differs' % m)
    names = list(a)
    def occ(x):
        return [(i.start(), len(nn) - len(o)) for o, nn in SUBS if len(nn) != len(o) for i in re.finditer(re.escape(o), x)]
    for x, y in zip(sa, sb):
        if x == y:
            continue
        oc = occ(a[names[x[3]]]['data']) if 0 < x[3] < len(names) else []
        nv = x[4] + sum(dl for p, dl in oc if p < x[4])
        ns = x[5] + sum(dl for p, dl in oc if x[4] <= p < x[4] + x[5])
        if x[:4] != y[:4] or (nv, ns) != y[4:6]:
            fail('%s: symbol %r -> %r' % (m, x, y))
        used.append('symbol %s %s' % (x[0], ('size %d -> %d' % (x[5], y[5])) if x[4] == y[4] else ('at %d -> %d, size %d -> %d' % (x[4], y[4], x[5], y[5]))))
    if not used:
        fail('%s: differs but nothing found' % m)
    expl.append('%s (%s)' % (m, '; '.join(used)))
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s; UTS_VERSION "%s" -> "%s"; marker firstboot%s -> firstboot%s' % (RA, RB, ua.decode(), ub.decode(), MA, MB))
for m in diff:
    print('DIFFERS %s' % m)
PYO
	python3 -I $X/objs29.py $R/ctl-28-builtin $O $X/members.txt $R/ctl-28-board.dtb $B $R/ctl-28.config $O/.config $R/initramfs-28.cpio $R/initramfs-29.cpio \
		$(cat rel-28.txt) $REL 28 29 > $X/objs29.txt || { cat $X/objs29.txt; exit 1; }
	grep -v '^DIFFERS ' $X/objs29.txt
	grep '^DIFFERS ' $X/objs29.txt | cut -d' ' -f2 > $X/differ.txt
	mkdir -p $X/mut/kernel && cp -a $O/kernel/sys.o $X/mut/kernel/sys.o
	python3 -I - $X/mut/kernel/sys.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT
	mkdir -p $X/ob2 && for m in $(cat $X/members.txt) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob2/$(dirname $m); ln -s $O/$m $X/ob2/$m; done
	rm $X/ob2/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob2/kernel/sys.o
	python3 -I $X/objs29.py $R/ctl-28-builtin $X/ob2 $X/members.txt $R/ctl-28-board.dtb $B $R/ctl-28.config $O/.config $R/initramfs-28.cpio $R/initramfs-29.cpio \
		$(cat rel-28.txt) $REL 28 29 > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
	grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
		|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
	# control: chopin-dtb.o with the old dtb's bytes must fail the payload explanation (= the dtb test of objs29.py)
	python3 -I $X/objs29.py $R/ctl-28-builtin $O $X/members.txt $R/ctl-28-board.dtb $R/ctl-28-board.dtb $R/ctl-28.config $O/.config $R/initramfs-28.cpio $R/initramfs-29.cpio \
		$(cat rel-28.txt) $REL 28 29 > $X/objdtb.txt 2>&1 && { echo "FAIL: control: the member test passes with 28's dtb given as 29's"; exit 1; }
	grep -q '^FAIL: objects: chopin-dtb.o payload is not the dtb' $X/objdtb.txt && echo "  control: the same member test with 28's dtb named as 29's fails ($(tail -1 $X/objdtb.txt))" \
		|| { cat $X/objdtb.txt; echo "FAIL: chopin-dtb control failed in an unexpected way"; exit 1; }
	for f in drivers/soc/mediatek/mtk-mcupm-lp.o drivers/cpuidle/cpuidle-psci.o drivers/cpuidle/dt_idle_states.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o \
		drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o \
		drivers/thermal/thermal_core.o drivers/thermal/thermal_of.o drivers/thermal/gov_step_wise.o drivers/thermal/thermal_helpers.o drivers/hwmon/hwmon.o drivers/pwm/pwm-mediatek.o; do
		cmp $O/$f $R/ctl-28-builtin/$f || { echo "FAIL: $f differs from 28's"; exit 1; }
	done
	cmp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o $R/ctl-28-mtk_drm_crtc.o && cmp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o $R/ctl-28-mtk_dsi.o || { echo "FAIL: display fix objects"; exit 1; }
	echo "unchanged and byte-identical to 28's: mtk-mcupm-lp.o (28), cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o (27), mediatek-cpufreq-mcupm.o, thermal_core.o, thermal_of.o, gov_step_wise.o, thermal_helpers.o, hwmon.o, pwm-mediatek.o"
	# --- FP/SIMD over every changed object with code: same count as 28's (encodings) and simdscan.py, positive controls
	: > $X/simdlist.txt
	for m in $NOF $NOA $NON $(cat $X/differ.txt); do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' && echo $O/$m >> $X/simdlist.txt
	done
	for m in $(cat $X/differ.txt); do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || continue
		a=$(simd_count $O/$m); b=$(simd_count $R/ctl-28-builtin/$m)
		test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 28's $b"; exit 1; }
		echo "  $m: FP/SIMD instructions $a = 28's $b (encodings)"
	done
	python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
	NL=$(wc -l < $X/simdlist.txt)
	test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
	BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
	set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
	test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
	echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
	test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed object: $BAD"; exit 1; }
	# --- vmlinux symbols: 28's, minus pwm-fan.o's old local names, plus names defined by the three objects (and veneers)
	python3 -I - $R/ctl-28-vmlinux $O/vmlinux $R/ctl-28-builtin/$NOF $O/$NOF $O/$NOA $O/$NON <<'PYSY'
import re, subprocess, sys
def names(p, defined=True):
    out = set()
    for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n'):
        f = l.split()
        if len(f) == 3:
            out.add(f[2])
    return out
a, b = names(sys.argv[1]), names(sys.argv[2])
oldf, newf = names(sys.argv[3]), names(sys.argv[4])
newobj = newf | names(sys.argv[5]) | names(sys.argv[6])
gone, new = sorted(a - b), sorted(b - a)
badg = [x for x in gone if x not in oldf and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
odd = [x for x in new if x not in newobj and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
if badg or odd or 'ntc_thermistor_probe' not in b or 'mt6577_auxadc_probe' not in new:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (badg[:10], odd[:10]))
print('vmlinux symbol names: 28\'s kept except %d of pwm-fan.o\'s old local names (%s); %d new, each defined in pwm-fan.o, mt6577_auxadc.o or ntc_thermistor.o (or a linker veneer)'
      % (len(gone), ' '.join(gone) or '-', len(new)))
PYSY
	# --- modules: identical to 28's except .modinfo release and the build-id; control: one flipped byte must fail
	mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$(cat rel-28.txt).tar.gz -C $X/tp
	test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-28.txt)#REL#" | LC_ALL=C sort)" \
		|| { echo "FAIL: tarball file list differs from 28's"; exit 1; }
	cat > $X/mods29.py <<'PYMOD'
import os, struct, sys
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    return {d[so + s[0]:d.index(b'\0', so + s[0])].decode(): (d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])) for s in sh}
new, old, rn, ro = sys.argv[1:5]
n = 0
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        if not f.endswith('.ko'):
            continue
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs from 28' % f)
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from image 28\'s module' % (f, bad))
        n += 1
print('modules: %d (lib/modules + lib/ufs-ro), every section identical to image 28\'s module except .modinfo (release) and the build-id note; same file list as 28\'s tarball' % n)
PYMOD
	python3 -I $X/mods29.py $X/t $X/tp $REL $(cat rel-28.txt) || exit 1
	cp -a $X/t $X/tm
	KM=$(find $X/tm -name panfrost.ko)
	python3 -I - $KM <<'PYMUT2'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT2
	python3 -I $X/mods29.py $X/tm $X/tp $REL $(cat rel-28.txt) > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
	echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
	R28=$(cat rel-28.txt)
	for f in modules.dep modules.alias modules.symbols modules.softdep; do
		test -e $X/t/lib/modules/$REL/$f || continue
		cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R28/$f || { echo "FAIL: $f differs from 28's"; exit 1; }
	done
	D=$(diff $X/tp/lib/modules/$R28/modules.builtin $X/t/lib/modules/$REL/modules.builtin | grep '^[<>]' | LC_ALL=C sort | tr '\n' ' ')
	test "$D" = "> kernel/drivers/hwmon/ntc_thermistor.ko > kernel/drivers/iio/adc/mt6577_auxadc.ko " || { echo "FAIL: modules.builtin vs 28: $D"; exit 1; }
	D=$(diff $X/tp/lib/modules/$R28/modules.order $X/t/lib/modules/$REL/modules.order | grep '^[<>]' | tr '\n' ' ')
	test "$D" = "< kernel/drivers/iio/adc/mt6577_auxadc.ko " || test "$D" = "< drivers/iio/adc/mt6577_auxadc.o " || { echo "FAIL: modules.order vs 28: $D"; exit 1; }
	echo "modules.dep / alias / symbols = 28's; modules.builtin = 28's + ntc_thermistor, mt6577_auxadc; modules.order = 28's without mt6577_auxadc (now built in)"
	diff <(tr '\0' '\n' < $R/ctl-28-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
	grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 28"; exit 1; }
	grep '^>' $X/bi.txt | grep -v -E '^> (mt6577_auxadc|ntc_thermistor)\.' && { echo "FAIL: builtin modinfo gained lines of other modules"; exit 1; }
	echo "modules.builtin.modinfo = 28's + $(grep -c '^>' $X/bi.txt) lines, all mt6577_auxadc.* / ntc_thermistor.*"
	echo "29: image 28 + the fan default (pwm-fan.o, DT fan trips) + the board NTC zone (DT, two drivers built in); every other object, the modules and the rest of the DT = 28's"
fi
if [ $Z29I = 1 ]; then
	# --- 29i = 29 + the i2c3 bus enabled for userspace reads of the SGM41513 charger at 0x1a (DT only: &i2c3 okay, clocks,
	# pins; NO child node, no driver, GPIO127 / GPIO5 untouched) + marker firstboot29i.  Base = the 29 build, whose files were
	# saved from obj-23z before the rebuild (save-ctl-29.sh: ctl-29-*, sums ctl-29.sha256, ctl-29-builtin.sha256).
	# Every new test below is also run once on something that must fail it (28, 29 or a deliberately changed copy).
	B29=rp4pro-boot29; DD=arch/arm64/boot/dts/mediatek; RDTS=$DD/mt6893-retroid-rp4pro.dts
	for r in 26 26z 27 27z 28 29; do
		test -s rel-$r.txt || continue
		test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 29i release equals image $r's"; exit 1; }
	done
	test "$(git -C $K branch --show-current)" = rp4pro-boot29i || { echo "FAIL: $K is not on rp4pro-boot29i"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "29i release = HEAD of rp4pro-boot29i ($H), differs from 26's, 26z's, 27's, 27z's, 28's and 29's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	# --- branch = 29 + exactly the two named commits, each touching only its file
	brchk29i() {
		local b=$1 n
		n=$(git -C $K rev-list --count $b..HEAD)
		test "$n" = 2 || { echo "HEAD is $b + $n commits, not + 2"; return 1; }
		test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
		test "$(git -C $K diff --name-only HEAD~2 HEAD~1)" = "$RDTS" || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
		test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_29i.config || { echo "commit 2 is not the marker fragment alone"; return 1; }
		test "$(git -C $K log -1 --format=%s HEAD~1)" = "arm64: dts: rp4pro: i2c3 bus for userspace reads of the SGM41513 charger (rp4pro local)" \
			&& test "$(git -C $K log -1 --format=%s HEAD)" = "arm64: configs: rp4pro: marker firstboot29i (29 + i2c3 bus for SGM41513 reads)" \
			|| { echo "commit subjects differ"; return 1; }
		echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~1) (i2c3: rp4pro.dts) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_29i.config)"
	}
	BR=$(brchk29i $B29) || { echo "FAIL: branch: $BR"; exit 1; }
	echo "branch: $BR; $(git -C $K diff --stat $B29 HEAD | tail -1 | sed 's/^ *//')"
	BR=$(brchk29i rp4pro-boot28) && { echo "FAIL: control: the branch check passes with base rp4pro-boot28"; exit 1; }
	echo "  control: the same branch check with base rp4pro-boot28 fails ($BR)"
	# --- the DT source change: additions only, an &pio i2c3-pins group and an &i2c3 override, no child node, no compatible,
	# no reg, no gpios, no GPIO127 / GPIO5 pinmux
	cat > $X/dts29i.py <<'PYS'
import re, sys
# dts29i.py <unified diff of rp4pro.dts, -U0>: the change must add lines only, and its non-comment lines must be exactly the
# &pio { i2c3-pins } group and the &i2c3 override below.
d = open(sys.argv[1]).read().split('\n')
body = [l for l in d if l[:1] in '+-' and not l.startswith(('+++', '---'))]
rem = [l for l in body if l.startswith('-')]
add = [l[1:] for l in body if l.startswith('+')]
code, inc = [], False
for l in add:
    s = l.strip()
    if inc:
        if '*/' in s:
            inc = False
        continue
    if s.startswith('/*'):
        inc = '*/' not in s
        continue
    s = re.sub(r'/\*.*?\*/', '', s).strip()
    if s:
        code.append(s)
want = ['&pio {', 'i2c3_pins: i2c3-pins {', 'pins-bus {', 'pinmux = <0xa001>, <0xa101>;', 'bias-pull-up = <MTK_PULL_SET_RSEL_011>;',
        'drive-strength-microamp = <1000>;', '};', '};', '};',
        '&i2c3 {', 'status = "okay";', 'clock-frequency = <100000>;', 'clocks = <&imp_iic_wrap_e CLK_IMP_IIC_WRAP_E_AP_I2C3>,',
        '<&infracfg_ao CLK_INFRA_AO_APDMA>,', '<&infracfg_ao CLK_INFRA_AO_I2C3>;', 'clock-names = "main", "dma", "arb";',
        'pinctrl-names = "default";', 'pinctrl-0 = <&i2c3_pins>;', '};']
bad = [s for s in code if re.search(r'compatible|reg\s*=|gpios|@|interrupt|127|0x7f|<&pio', s)]
if rem or code != want or bad:
    sys.exit('FAIL: rp4pro.dts change: %d removed lines, code %r, forbidden %r' % (len(rem), code if code != want else 'ok', bad))
print('rp4pro.dts: %d lines added, 0 removed; code = &pio i2c3-pins (GPIO160/161 function 1, RSEL 3, 1000 uA) + &i2c3 (okay, 100 kHz, clocks main/dma/arb, pinctrl), no child node / compatible / reg / gpios / GPIO127' % len(add))
PYS
	git -C $K diff -U0 $B29 HEAD -- $RDTS > $X/dts29i.diff
	python3 -I $X/dts29i.py $X/dts29i.diff || exit 1
	git -C $K diff -U0 rp4pro-boot28 $B29 -- $RDTS > $X/dts28.diff
	python3 -I $X/dts29i.py $X/dts28.diff > $X/dtsc1.txt 2>&1 && { echo "FAIL: control: the dts test passes on 28..29's rp4pro.dts change"; exit 1; }
	echo "  control: the same dts test on 28..29's rp4pro.dts change (comment edits) fails ($(cat $X/dtsc1.txt | cut -c1-90))"
	sed 's/^+	status = "okay";$/+	status = "okay";\n+	charger@1a { compatible = "sgm,sgm41513"; reg = <0x1a>; };/' $X/dts29i.diff > $X/dts29i-mut.diff
	cmp -s $X/dts29i.diff $X/dts29i-mut.diff && { echo "FAIL: dts mutation changed nothing"; exit 1; }
	python3 -I $X/dts29i.py $X/dts29i-mut.diff > $X/dtsc2.txt 2>&1 && { echo "FAIL: control: the dts test passes with a charger child node added"; exit 1; }
	echo "  control: the same dts test with a 'charger@1a { compatible ...; reg = <0x1a>; }' line added fails ($(cut -c1-60 $X/dtsc2.txt))"
	test "$(git -C $K show $B29:arch/arm64/configs/rp4pro_29.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot29 /rp4pro=firstboot29i /')" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_29i.config | grep '^CONFIG_')" \
		&& echo "rp4pro_29i.config: rp4pro_29.config's CONFIG lines with the marker firstboot29i, nothing else" || { echo "FAIL: rp4pro_29i.config"; exit 1; }
	test "$(git -C $K show rp4pro-boot28:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_' | sed 's/rp4pro=firstboot28 /rp4pro=firstboot29i /')" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_29i.config | grep '^CONFIG_')" \
		&& { echo "FAIL: control: the fragment test passes against 28's fragment"; exit 1; }
	echo "  control: the same fragment test against rp4pro_28.config fails"
	PD=$P/kernel/rp4pro-boot/patches-run23/29i
	test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse $B29..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 2 commits (patch-id)"
	# --- the bus driver and core: no adapter class on i2c-mt65xx (so i2c_detect returns before any address) and the
	# class gate in i2c_detect; control: the same grep finds the class assignment in i2c-i801.c
	test "$(grep -c -E '(adap|adapter)\.class' $K/drivers/i2c/busses/i2c-mt65xx.c)" = 0 || { echo "FAIL: i2c-mt65xx sets an adapter class"; exit 1; }
	test "$(grep -c -E '(adap|adapter)\.class' $K/drivers/i2c/busses/i2c-i801.c)" -gt 0 || { echo "FAIL: control: the class grep cannot see i2c-i801's class"; exit 1; }
	grep -q 'if (!(adapter->class & driver->class))' $K/drivers/i2c/i2c-core-base.c || { echo "FAIL: i2c_detect class gate not found"; exit 1; }
	echo "i2c-mt65xx.c sets no adapter class (control: the same grep finds i2c-i801.c's); i2c_detect returns when adapter->class & driver->class = 0"
	# --- the 29 controls
	(cd $R && sha256sum -c --quiet ctl-29.sha256) || { echo "FAIL: ctl-29.sha256"; exit 1; }
	(cd $R/ctl-29-builtin && sha256sum -c --quiet ../ctl-29-builtin.sha256) && test "$(wc -l < $R/ctl-29-builtin.sha256)" = 4641 || { echo "FAIL: ctl-29-builtin"; exit 1; }
	(cd $R/mods && sha256sum -c --quiet rp4pro-mods-$(cat $R/rel-29.txt).tar.gz.sha256) || { echo "FAIL: 29 tarball"; exit 1; }
	test "$(sha256sum $R/boot-rp4pro-29.img | cut -d' ' -f1)" = 13c44f7dc1dbae80c272de1575fb63148fef9b0455cb5b26b93735e353b3b843 || { echo "FAIL: boot-rp4pro-29.img is not 13c44f7d"; exit 1; }
	gzip -dc $R/Image-29.gz | strings | grep -q 'rp4pro=firstboot29 ' || { echo "FAIL: Image-29.gz is not firstboot29"; exit 1; }
	echo "controls: ctl-29.sha256 (incl. Image-29.gz, initramfs-29.cpio, boot-rp4pro-29.img 13c44f7d), ctl-29-builtin.sha256 (4641 files) and 29's tarball verify"
	# --- configuration: 29's except the marker and the cpio path; i2c-dev and the bus driver built in
	cat > $X/cfg29i.py <<'PYC'
import re, sys
def rd(p):
    d = {}
    for l in open(p):
        l = l.rstrip('\n')
        m = re.match(r'^(CONFIG_\w+)=', l) or re.match(r'^# (CONFIG_\w+) is not set$', l)
        if m:
            if m.group(1) in d:
                sys.exit('FAIL: %s twice in %s' % (m.group(1), p))
            d[m.group(1)] = l
    return d
a, b = rd(sys.argv[1]), rd(sys.argv[2])
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(k for k in a if k in b and a[k] != b[k])
if gone or new or chg != ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: removed %r, added %r, changed %r' % (gone, new, chg))
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot29 ', 'rp4pro=firstboot29i ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot29i ') != 1:
    sys.exit('FAIL: config: CONFIG_CMDLINE differs beyond the marker firstboot29 -> firstboot29i')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/initramfs-29.cpio"', '/initramfs-29i.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('FAIL: config: INITRAMFS_SOURCE is not initramfs-29 -> -29i.cpio')
for k in ('CONFIG_I2C_CHARDEV', 'CONFIG_I2C_MT65XX', 'CONFIG_COMMON_CLK_MT6893_IMP_IIC_WRAP', 'CONFIG_PINCTRL_MT6893'):
    if b.get(k) != k + '=y':
        sys.exit('FAIL: config: %s is %r, not =y' % (k, b.get(k)))
for k in ('CONFIG_CHARGER_SGM41542', 'CONFIG_CHARGER_BQ256XX', 'CONFIG_CHARGER_BQ24190', 'CONFIG_CHARGER_BQ2515X'):
    if b.get(k, '# %s is not set' % k) != '# %s is not set' % k:
        sys.exit('FAIL: config: %s is %r' % (k, b[k]))
print('.config = %s (%d symbols) except CONFIG_CMDLINE (marker firstboot29 -> firstboot29i) and CONFIG_INITRAMFS_SOURCE (initramfs-29 -> -29i.cpio); I2C_CHARDEV, I2C_MT65XX, COMMON_CLK_MT6893_IMP_IIC_WRAP, PINCTRL_MT6893 =y; SGM41542 / BQ256XX / BQ24190 / BQ2515X charger drivers not set' % (sys.argv[1].split('/')[-1], len(a)))
PYC
	python3 -I $X/cfg29i.py $R/ctl-29.config $O/.config || exit 1
	python3 -I $X/cfg29i.py $R/ctl-28.config $O/.config > $X/cfgc.txt 2>&1 && { echo "FAIL: control: the config check passes against 28's config"; exit 1; }
	echo "  control: the same config check against ctl-28.config fails ($(cat $X/cfgc.txt))"
	test "$(echo "$CL" | sed 's/rp4pro=firstboot29i /rp4pro=firstboot29 /')" = "$(gzip -dc $R/Image-29.gz | strings | grep 'rp4pro=firstboot29 ' | head -1)" \
		&& echo "Image cmdline = image 29's (from Image-29.gz) with only the marker changed" || { echo "FAIL: cmdline differs from 29's beyond the marker"; exit 1; }
	mkdir $X/cpio29 && (cd $X/cpio29 && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-29.cpio)
	DC=$(diff -rq $X/cpio29 $X/cpio | tr '\n' ';')
	test "$DC" = "Files $X/cpio29/init and $X/cpio/init differ;" && test "$(diff $X/cpio29/init $X/cpio/init | grep -c '^[<>]')" = 4 \
		&& ! diff $X/cpio29/init $X/cpio/init | grep '^[<>]' | grep -v -E 'VARIANT=(29|29i)' \
		&& echo "embedded cpio = image 29's except /init's two VARIANT lines (29 -> 29i)" || { echo "FAIL: cpio differs from 29's: $DC"; exit 1; }
	# --- device tree: 29's except the i2c3 node's properties and the new i2c3-pins group (structured compare)
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp $B $O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb || { echo "FAIL: embedded dtb != built dtb"; exit 1; }
	cat > $X/dt29i.py <<'PYDT'
import struct, sys
# dt29i.py <old dtb> <new dtb>: image 29's board dtb vs 29i's.  Every node and property equal (phandle cells may differ only
# when both values point to nodes with the same path) except: /i2c3@11CB0000 status / clock-frequency / clocks /
# clock-names changed and pinctrl-names / pinctrl-0 added; one new node group <pinctrl>/i2c3-pins/pins-bus.  The new values
# are checked exactly, plus whole-tree invariants: i2c3 has no child node, no pinmux of GPIO5 or GPIO127 anywhere, no
# property that references (&pio 5) or (&pio 127).
def parse(p):
    d = open(p, 'rb').read()
    magic, tot, ost, ostr, orsv, ver, lcv, cpu, sstr, sst = struct.unpack_from('>10I', d, 0)
    if magic != 0xd00dfeed:
        sys.exit('FAIL: dt: %s is not a dtb' % p)
    rsv, i = [], orsv
    while True:
        a, n = struct.unpack_from('>QQ', d, i); i += 16
        if a == 0 and n == 0:
            break
        rsv.append((a, n))
    nodes, order, stack, i = {}, {}, [], ost
    while True:
        tok, = struct.unpack_from('>I', d, i); i += 4
        if tok == 1:
            e = d.index(b'\0', i); name = d[i:e].decode(); i = (e + 4) & ~3
            path = '/' if not stack else (stack[-1].rstrip('/') + '/' + name)
            if stack:
                order[stack[-1]].append(path)
            stack.append(path); nodes[path] = {}; order[path] = []
        elif tok == 2:
            stack.pop()
        elif tok == 3:
            ln, no = struct.unpack_from('>II', d, i); i += 8
            e = d.index(b'\0', ostr + no); pn = d[ostr + no:e].decode()
            nodes[stack[-1]][pn] = d[i:i + ln]; i = (i + ln + 3) & ~3
        elif tok == 4:
            continue
        elif tok == 9:
            break
        else:
            sys.exit('FAIL: dt: bad token %d in %s' % (tok, p))
    ph = {}
    for p_, pr in nodes.items():
        if 'phandle' in pr:
            v, = struct.unpack('>I', pr['phandle'])
            if v in ph:
                sys.exit('FAIL: dt: phandle %#x twice' % v)
            ph[v] = p_
    return dict(nodes=nodes, order=order, ph=ph, rsv=rsv, cpu=cpu, ver=ver)
def cells(b):
    return list(struct.unpack('>%dI' % (len(b) // 4), b)) if len(b) % 4 == 0 else None
def strs(b):
    return b.rstrip(b'\0').split(b'\0')
A, B = parse(sys.argv[1]), parse(sys.argv[2])
fails = []
fail = fails.append
if (A['rsv'], A['cpu'], A['ver']) != (B['rsv'], B['cpu'], B['ver']):
    fail('header / memreserve differ')
na, nb = A['nodes'], B['nodes']
I2C3, WRAPE, INFRA = '/i2c3@11CB0000', '/imp_iic_wrap_e@11cb2000', '/infracfg_ao@10001000'
pio = [p for p in nb if 'gpio-controller' in nb[p] and 'pinctrl' in p.split('/')[-1]]
if len(pio) != 1:
    fail('pinctrl node %r' % pio)
PIO = pio[0] if pio else '?'
GRP, PB = PIO + '/i2c3-pins', PIO + '/i2c3-pins/pins-bus'
rm, add = set(na) - set(nb), set(nb) - set(na)
if rm or add != {GRP, PB}:
    fail('removed nodes %r, added %r (expected %r)' % (sorted(rm), sorted(add), [GRP, PB]))
if I2C3 not in na or I2C3 not in nb:
    fail('no %s' % I2C3)
renum, changed = 0, {}
for p in sorted(set(na) & set(nb)):
    if [c for c in A['order'][p] if c in nb] != [c for c in B['order'][p] if c in na]:
        fail('%s: child order differs' % p)
    pa, pb = na[p], nb[p]
    if p == I2C3:
        extra = [k for k in pb if k not in pa]
        if [k for k in pa if k not in pb] or extra != ['pinctrl-names', 'pinctrl-0'] or [k for k in pb if k in pa] != list(pa):
            fail('%s: property names %r -> %r' % (p, list(pa), list(pb)))
    elif list(pa) != list(pb):
        fail('%s: property names %r -> %r' % (p, list(pa), list(pb)))
        continue
    for n in pa:
        if n not in pb:
            continue
        x, y = pa[n], pb[n]
        if n == 'phandle' or x == y:
            continue
        cx, cy = cells(x), cells(y)
        if cx is not None and cy is not None and len(cx) == len(cy):
            if not [i for i, (u, v) in enumerate(zip(cx, cy)) if u != v and not (u in A['ph'] and v in B['ph'] and A['ph'][u] == B['ph'][v])]:
                renum += 1
                continue
        changed[(p, n)] = (x, y)
want = {(I2C3, 'status'), (I2C3, 'clock-frequency'), (I2C3, 'clocks'), (I2C3, 'clock-names')}
if set(changed) != want:
    fail('changed properties %r, expected %r' % (sorted(changed), sorted(want)))
if not fails:
    a3, b3 = na[I2C3], nb[I2C3]
    if a3['status'] != b'disabled\0' or b3['status'] != b'okay\0':
        fail('i2c3 status %r -> %r' % (a3['status'], b3['status']))
    if cells(a3['clock-frequency']) != [400000] or cells(b3['clock-frequency']) != [100000]:
        fail('i2c3 clock-frequency %r -> %r' % (cells(a3['clock-frequency']), cells(b3['clock-frequency'])))
    ca, cb = cells(a3['clocks']), cells(b3['clocks'])
    if [A['ph'].get(ca[0]), ca[1], A['ph'].get(ca[2]), ca[3]] != [INFRA, 8, INFRA, 73]:
        fail('i2c3 old clocks %r' % ca)
    if len(cb) != 6 or [B['ph'].get(cb[0]), cb[1], B['ph'].get(cb[2]), cb[3], B['ph'].get(cb[4]), cb[5]] != [WRAPE, 0, INFRA, 73, INFRA, 8]:
        fail('i2c3 clocks %r' % cb)
    if strs(a3['clock-names']) != [b'main', b'dma'] or strs(b3['clock-names']) != [b'main', b'dma', b'arb']:
        fail('i2c3 clock-names %r' % b3['clock-names'])
    if strs(b3['pinctrl-names']) != [b'default'] or len(cells(b3['pinctrl-0'])) != 1 or B['ph'].get(cells(b3['pinctrl-0'])[0]) != GRP:
        fail('i2c3 pinctrl %r %r' % (b3['pinctrl-names'], b3['pinctrl-0']))
    if sorted(nb[GRP]) != ['phandle'] or B['order'][GRP] != [PB] or B['order'][PB]:
        fail('%s: %r children %r' % (GRP, sorted(nb[GRP]), B['order'][GRP]))
    pbp = nb[PB]
    if sorted(pbp) != ['bias-pull-up', 'drive-strength-microamp', 'pinmux'] or cells(pbp['pinmux']) != [0xa001, 0xa101] \
            or cells(pbp['bias-pull-up']) != [203] or cells(pbp['drive-strength-microamp']) != [1000]:
        fail('%s: %r' % (PB, {k: v for k, v in pbp.items()}))
    if WRAPE not in nb or cells(nb[WRAPE].get('#clock-cells', b'')) != [1] or 'disabled' in nb[WRAPE].get('status', b'').decode():
        fail('imp_iic_wrap_e provider node')
# whole-tree invariants of the new dtb
if B['order'].get(I2C3):
    fail('i2c3 has child nodes %r' % B['order'][I2C3])
pio_ph = [v for v, p in B['ph'].items() if p == PIO]
for p, pr in nb.items():
    if 'pinmux' in pr:
        pins = [c >> 8 for c in cells(pr['pinmux'])]
        if 5 in pins or 127 in pins:
            fail('%s pinmux touches GPIO5 / GPIO127: %r' % (p, [hex(c) for c in cells(pr['pinmux'])]))
    for n, v in pr.items():
        c = cells(v)
        if not c or n in ('pinmux', 'phandle', 'reg') or 'pinctrl-' in n:
            continue
        for i in range(len(c) - 1):
            if c[i] in pio_ph and c[i + 1] in (5, 127):
                fail('%s %s references <&pio %d>' % (p, n, c[i + 1]))
if fails:
    for f in fails:
        print('FAIL: dt: ' + f)
    sys.exit(1)
print('dtb: %d nodes -> %d; added exactly %s and %s (pinmux <0xa001 0xa101> = GPIO160/161 function 1, bias-pull-up 203 = RSEL_011, 1000 uA)' % (len(na), len(nb), GRP, PB))
print('dtb: %s: status disabled -> okay, clock-frequency 400000 -> 100000, clocks <&infracfg_ao 8 &infracfg_ao 73> -> <&imp_iic_wrap_e 0 &infracfg_ao 73 &infracfg_ao 8>, clock-names main,dma -> main,dma,arb, + pinctrl-names "default", pinctrl-0 = <&i2c3-pins>; no child node' % I2C3)
print('dtb: every other node and property equal (%d property values differ only by renumbered phandles that point to the same node path); no pinmux of GPIO5 / GPIO127 and no <&pio 5> / <&pio 127> reference anywhere in the new tree' % renum)
PYDT
	python3 -I $X/dt29i.py $R/ctl-29-board.dtb $B || exit 1
	$O/scripts/dtc/dtc -q -I dtb -O dts $R/ctl-29-board.dtb > $X/d29.dts; $O/scripts/dtc/dtc -q -I dtb -O dts $B > $X/d29i.dts
	diff -u $X/d29.dts $X/d29i.dts > $R/dt29i-raw.diff || true
	echo "dtb: raw dtc -O dts diff out-rp4pro/dt29i-raw.diff ($(grep -c '^[-+][^-+]' $R/dt29i-raw.diff) lines)"
	python3 -I $X/dt29i.py $R/ctl-29-board.dtb $R/ctl-29-board.dtb > $X/dtc1.txt 2>&1 && { echo "FAIL: control: the dt check passes on 29's dtb against itself"; exit 1; }
	echo "  control: the same dt check with 29's dtb as the new one fails ($(head -1 $X/dtc1.txt | cut -c1-120))"
	cat > $X/dtmut.py <<'PYMD'
import struct, sys
# dtmut.py <in> <out> <node path components, '/'-joined, without the leading ''> <property> <byte offset> <new byte>
d = bytearray(open(sys.argv[1], 'rb').read())
want, prop, off, val = sys.argv[3].split('/'), sys.argv[4], int(sys.argv[5]), int(sys.argv[6], 0)
ost, ostr = struct.unpack_from('>II', d, 8)
i, depth, hit = ost, [], None
while True:
    t, = struct.unpack_from('>I', d, i); i += 4
    if t == 1:
        e = d.index(b'\0', i); depth.append(d[i:e].decode()); i = (e + 4) & ~3
    elif t == 2:
        depth.pop()
    elif t == 3:
        ln, no = struct.unpack_from('>II', d, i); i += 8
        pn = d[ostr + no:d.index(b'\0', ostr + no)].decode()
        if depth[1:] == want and pn == prop:
            hit = i
        i = (i + ln + 3) & ~3
    elif t == 9:
        break
if hit is None:
    sys.exit('mutation target not found')
d[hit + off] = val
open(sys.argv[2], 'wb').write(d)
PYMD
	python3 -I - $B $X/mut1.dtb <<'PYM1'
import struct, sys
d = bytearray(open(sys.argv[1], 'rb').read()); ost, ostr = struct.unpack_from('>II', d, 8)
i, depth, hit = ost, [], None
while True:
    t, = struct.unpack_from('>I', d, i); i += 4
    if t == 1:
        e = d.index(b'\0', i); depth.append(d[i:e].decode()); i = (e + 4) & ~3
    elif t == 2:
        depth.pop()
    elif t == 3:
        ln, no = struct.unpack_from('>II', d, i); i += 8
        if depth == ['', 'thermal-zones', 'cpu-big0-thermal', 'trips', 'trip-alert'] and d[ostr + no:d.index(b'\0', ostr + no)] == b'temperature':
            hit = i
        i = (i + ln + 3) & ~3
    elif t == 9:
        break
d[hit + 3] ^= 0x01
open(sys.argv[2], 'wb').write(d)
PYM1
	python3 -I $X/dt29i.py $R/ctl-29-board.dtb $X/mut1.dtb > $X/dtc2.txt 2>&1 && { echo "FAIL: control: the dt check passes with cpu-big0 trip-alert temperature changed by 1"; exit 1; }
	echo "  control: the same dt check on a copy of 29i's dtb with cpu-big0's 82 C passive trip changed by 1 mC fails ($(head -1 $X/dtc2.txt | cut -c1-120))"
	PIOP=$(python3 -I - $B <<'PYP'
import struct, sys
d = open(sys.argv[1], 'rb').read(); ost, ostr = struct.unpack_from('>II', d, 8)
i, depth = ost, []
while True:
    t, = struct.unpack_from('>I', d, i); i += 4
    if t == 1:
        e = d.index(b'\0', i); depth.append(d[i:e].decode()); i = (e + 4) & ~3
    elif t == 2:
        depth.pop()
    elif t == 3:
        ln, no = struct.unpack_from('>II', d, i); i += 8; i = (i + ln + 3) & ~3
        if depth[-1:] == ['i2c3-pins']:
            print(depth[1]); break
    elif t == 9:
        break
PYP
)
	test -n "$PIOP" || { echo "FAIL: pinctrl node of i2c3-pins not found"; exit 1; }
	python3 -I $X/dtmut.py $B $X/mut2.dtb $PIOP/i2c3-pins/pins-bus pinmux 2 0x7f || { echo "FAIL: mutation 2"; exit 1; }
	python3 -I $X/dt29i.py $R/ctl-29-board.dtb $X/mut2.dtb > $X/dtc3.txt 2>&1 && { echo "FAIL: control: the dt check passes with the SCL pinmux moved to GPIO127"; exit 1; }
	grep -q 'GPIO5 / GPIO127' $X/dtc3.txt && echo "  control: the same dt check on a copy of 29i's dtb with pinmux 0xa001 -> 0x7f01 (GPIO127) fails ($(grep 'GPIO127' $X/dtc3.txt | head -1 | cut -c1-110))" \
		|| { cat $X/dtc3.txt; echo "FAIL: GPIO127 control failed in an unexpected way"; exit 1; }
	python3 -I $X/dtmut.py $B $X/mut3.dtb i2c3@11CB0000 clock-frequency 2 0x1a || { echo "FAIL: mutation 3"; exit 1; }
	python3 -I $X/dt29i.py $R/ctl-29-board.dtb $X/mut3.dtb > $X/dtc4.txt 2>&1 && { echo "FAIL: control: the dt check passes with i2c3 clock-frequency changed"; exit 1; }
	echo "  control: the same dt check on a copy of 29i's dtb with one byte of i2c3 clock-frequency changed fails ($(head -1 $X/dtc4.txt | cut -c1-100))"
	# --- built-in objects: same member list as 29's; every member byte-identical except chopin-dtb.o (= the new dtb) and the
	# release / marker / payload ones, each explained (objs29.py's explanations, with no new driver and no pwm-fan change)
	(cd $O && ar t vmlinux.a) > $X/members.txt
	cmp -s $R/ctl-29-vmlinux.a.list $X/members.txt || { echo "FAIL: vmlinux.a members differ from 29's: $(diff $R/ctl-29-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
	cmp -s $R/ctl-28-vmlinux.a.list $X/members.txt && { echo "FAIL: control: 28's member list equals 29i's"; exit 1; }
	echo "vmlinux.a: $(wc -l < $X/members.txt) members = 29's list exactly (control: 28's list differs)"
	awk '$0 == "\tcat > $X/objs29.py <<\047PYO\047" {f=1; next} f && $0 == "PYO" {exit} f' $0 > $X/objs29.py
	grep -q "^NEWO = {'drivers/iio/adc/mt6577_auxadc.o', 'drivers/hwmon/ntc_thermistor.o'}$" $X/objs29.py && grep -q '^export_o(EXO)$' $X/objs29.py \
		&& grep -q "^REQ = PAY | {DTO, FANO, EXO}$" $X/objs29.py && grep -q "^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)$" $X/objs29.py \
		&& grep -q "^    return a, b$" $X/objs29.py || { echo "FAIL: objs29.py source not found in this script"; exit 1; }
	sed -e "s/^NEWO = {'drivers\/iio\/adc\/mt6577_auxadc.o', 'drivers\/hwmon\/ntc_thermistor.o'}$/NEWO = set()/" \
	    -e 's/^REQ = PAY | {DTO, FANO, EXO}$/REQ = PAY | {DTO}/' \
	    -e "/^expl.append('%s (the code change of commit 1, see the tests above)' % FANO)$/d" \
	    -e 's/^export_o(EXO)$/pass  # 29i: .vmlinux.export.o must be byte-identical (not in REQ or STR)/' \
	    -e "s/(len(mem) - 2, len(mem) - len(diff), len(diff))/(len(mem), len(mem) - len(diff), len(diff))/" \
	    -e "s/members (without the 2 new ones)/members/" -e "s/to the 28 build/to the base build/g" $X/objs29.py > $X/objs29i.py
	grep -q '^NEWO = set()$' $X/objs29i.py && grep -q '^REQ = PAY | {DTO}$' $X/objs29i.py && ! grep -q 'FANO)$' $X/objs29i.py && grep -q '^pass  # 29i' $X/objs29i.py \
		|| { echo "FAIL: objs29i.py derivation"; exit 1; }
	python3 -I $X/objs29i.py $R/ctl-29-builtin $O $X/members.txt $R/ctl-29-board.dtb $B $R/ctl-29.config $O/.config $R/initramfs-29.cpio $R/initramfs-29i.cpio \
		$(cat rel-29.txt) $REL 29 29i > $X/objs29i.txt || { cat $X/objs29i.txt; exit 1; }
	grep -v '^DIFFERS ' $X/objs29i.txt
	grep '^DIFFERS ' $X/objs29i.txt | cut -d' ' -f2 > $X/differ.txt
	grep -qx '.vmlinux.export.o' $X/differ.txt && { echo "FAIL: .vmlinux.export.o differs"; exit 1; }
	mkdir -p $X/mut/kernel && cp -a $O/kernel/sys.o $X/mut/kernel/sys.o
	python3 -I - $X/mut/kernel/sys.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT
	mkdir -p $X/ob2 && for m in $(cat $X/members.txt) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob2/$(dirname $m); ln -s $O/$m $X/ob2/$m; done
	rm $X/ob2/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob2/kernel/sys.o
	python3 -I $X/objs29i.py $R/ctl-29-builtin $X/ob2 $X/members.txt $R/ctl-29-board.dtb $B $R/ctl-29.config $O/.config $R/initramfs-29.cpio $R/initramfs-29i.cpio \
		$(cat rel-29.txt) $REL 29 29i > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
	grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
		|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
	python3 -I $X/objs29i.py $R/ctl-29-builtin $O $X/members.txt $R/ctl-29-board.dtb $R/ctl-29-board.dtb $R/ctl-29.config $O/.config $R/initramfs-29.cpio $R/initramfs-29i.cpio \
		$(cat rel-29.txt) $REL 29 29i > $X/objdtb.txt 2>&1 && { echo "FAIL: control: the member test passes with 29's dtb given as 29i's"; exit 1; }
	grep -q '^FAIL: objects: chopin-dtb.o payload is not the dtb' $X/objdtb.txt && echo "  control: the same member test with 29's dtb named as 29i's fails ($(tail -1 $X/objdtb.txt))" \
		|| { cat $X/objdtb.txt; echo "FAIL: chopin-dtb control failed in an unexpected way"; exit 1; }
	mkdir -p $X/ob3 && cp -a $X/ob2/. $X/ob3/ && rm $X/ob3/kernel/sys.o && ln -s $O/kernel/sys.o $X/ob3/kernel/sys.o
	mkdir -p $X/mut2 && cp $O/.vmlinux.export.o $X/mut2/e.o && python3 -I - $X/mut2/e.o <<'PYMUT3'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'__ksymtab_strings'][0]
d[t[4] + 1] ^= 0x01
open(p, 'wb').write(d)
PYMUT3
	rm $X/ob3/.vmlinux.export.o && ln -s $X/mut2/e.o $X/ob3/.vmlinux.export.o
	python3 -I $X/objs29i.py $R/ctl-29-builtin $X/ob3 $X/members.txt $R/ctl-29-board.dtb $B $R/ctl-29.config $O/.config $R/initramfs-29.cpio $R/initramfs-29i.cpio \
		$(cat rel-29.txt) $REL 29 29i > $X/objexp.txt 2>&1 && { echo "FAIL: control: the member test passes with a flipped byte in .vmlinux.export.o"; exit 1; }
	grep -q 'differing members' $X/objexp.txt && echo "  control: the same member test with one __ksymtab_strings byte flipped in a copy of .vmlinux.export.o fails ($(tail -1 $X/objexp.txt | cut -c1-110))" \
		|| { cat $X/objexp.txt; echo "FAIL: export control failed in an unexpected way"; exit 1; }
	for f in drivers/i2c/busses/i2c-mt65xx.o drivers/i2c/i2c-core-base.o drivers/i2c/i2c-core-of.o drivers/i2c/i2c-core-smbus.o drivers/i2c/i2c-dev.o \
		drivers/clk/mediatek/clk-mt6893-imp_iic_wrap.o drivers/clk/mediatek/clk-mt6893-infra_ao.o drivers/pinctrl/mediatek/pinctrl-paris.o \
		drivers/pinctrl/mediatek/pinctrl-mtk-common-v2.o drivers/pinctrl/mediatek/pinctrl-mt6893.o drivers/platform/chrome/chromeos_of_hw_prober.o \
		drivers/hwmon/pwm-fan.o drivers/iio/adc/mt6577_auxadc.o drivers/hwmon/ntc_thermistor.o drivers/soc/mediatek/mtk-mcupm-lp.o \
		drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o drivers/cpufreq/mediatek-cpufreq-mcupm.o; do
		test -e $O/$f || { echo "FAIL: $f not built"; exit 1; }
		cmp -s $O/$f $R/ctl-29-builtin/$f || { echo "FAIL: $f differs from 29's"; exit 1; }
	done
	echo "unchanged and byte-identical to 29's: i2c-mt65xx.o, i2c-core-base.o, i2c-core-of.o, i2c-core-smbus.o, i2c-dev.o, clk-mt6893-imp_iic_wrap.o, clk-mt6893-infra_ao.o, pinctrl-paris.o, pinctrl-mtk-common-v2.o, pinctrl-mt6893.o, chromeos_of_hw_prober.o, pwm-fan.o, mt6577_auxadc.o, ntc_thermistor.o (29), mtk-mcupm-lp.o (28), mtk_drm_crtc.o, mtk_dsi.o (27), mediatek-cpufreq-mcupm.o"
	# --- FP/SIMD over every changed object with code (same count as 29's) and the i2c path objects, simdscan.py, positive controls
	NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
	test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: positive controls $NCT / $NS23"; exit 1; }
	: > $X/simdlist.txt
	for m in drivers/i2c/busses/i2c-mt65xx.o drivers/i2c/i2c-dev.o drivers/i2c/i2c-core-base.o drivers/i2c/i2c-core-smbus.o $(cat $X/differ.txt); do
		objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || { echo "  $m: no code"; continue; }
		echo $O/$m >> $X/simdlist.txt
		a=$(simd_count $O/$m); b=$(simd_count $R/ctl-29-builtin/$m)
		test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 29's $b"; exit 1; }
		echo "  $m: FP/SIMD instructions $a = 29's $b (encodings)"
	done
	b=$(simd_count $R/ctl-29-builtin/drivers/hwmon/pwm-fan.o); a=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o)
	test "$a" = "$b" && { echo "FAIL: control: the equality test passes for aes-neonbs-core.o vs 29's pwm-fan.o"; exit 1; }
	echo "  control: the same equality test on aes-neonbs-core.o ($a) vs 29's pwm-fan.o ($b) fails; positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
	python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
	NL=$(wc -l < $X/simdlist.txt)
	test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
	BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
	set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
	test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
	echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
	test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed / i2c object: $BAD"; exit 1; }
	# --- vmlinux symbols: = 29's (linker veneers may be renamed); control: 28's vmlinux fails
	cat > $X/sym29i.py <<'PYSY'
import re, subprocess, sys
def names(p):
    out = set()
    for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n'):
        f = l.split()
        if len(f) == 3:
            out.add(f[2])
    return out
a, b = names(sys.argv[1]), names(sys.argv[2])
ven = r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$'
gone = [x for x in a - b if not re.match(ven, x)]; new = [x for x in b - a if not re.match(ven, x)]
if gone or new:
    sys.exit('FAIL: vmlinux symbols: gone %r, new %r' % (sorted(gone)[:5], sorted(new)[:5]))
print('vmlinux symbol names = 29\'s (%d; linker veneers aside: %d gone, %d new)' % (len(b), len(a - b), len(b - a)))
PYSY
	python3 -I $X/sym29i.py $R/ctl-29-vmlinux $O/vmlinux || exit 1
	python3 -I $X/sym29i.py $R/ctl-28-vmlinux $O/vmlinux > $X/symc.txt 2>&1 && { echo "FAIL: control: the symbol test passes against 28's vmlinux"; exit 1; }
	echo "  control: the same symbol test against ctl-28-vmlinux fails ($(cut -c1-100 $X/symc.txt))"
	# --- modules: identical to 29's except .modinfo release and the build-id; control: one flipped byte must fail
	mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$(cat rel-29.txt).tar.gz -C $X/tp
	test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-29.txt)#REL#" | LC_ALL=C sort)" \
		|| { echo "FAIL: tarball file list differs from 29's"; exit 1; }
	awk '$0 == "\tcat > $X/mods29.py <<\047PYMOD\047" {f=1; next} f && $0 == "PYMOD" {exit} f' $0 | sed "s/28\\\\'s/base\\\\'s/g; s/from 28'/from base'/" > $X/mods29i.py
	grep -q "^new, old, rn, ro = sys.argv\[1:5\]$" $X/mods29i.py || { echo "FAIL: mods29.py source not found"; exit 1; }
	python3 -I $X/mods29i.py $X/t $X/tp $REL $(cat rel-29.txt) || exit 1
	cp -a $X/t $X/tm
	KM=$(find $X/tm -name panfrost.ko)
	python3 -I - $KM <<'PYMUT2'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT2
	python3 -I $X/mods29i.py $X/tm $X/tp $REL $(cat rel-29.txt) > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
	echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
	R29=$(cat rel-29.txt)
	for f in modules.dep modules.alias modules.symbols modules.softdep modules.builtin modules.order; do
		test -e $X/t/lib/modules/$REL/$f || continue
		cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R29/$f || { echo "FAIL: $f differs from 29's"; exit 1; }
	done
	cmp -s $R/ctl-29-modules.builtin.modinfo $BI || { echo "FAIL: builtin modinfo differs from 29's"; exit 1; }
	cmp -s $R/ctl-28-modules.builtin.modinfo $BI && { echo "FAIL: control: 28's builtin modinfo equals 29i's"; exit 1; }
	echo "modules.dep / alias / symbols / softdep / builtin / order and modules.builtin.modinfo = 29's (control: 28's builtin modinfo differs)"
	grep -q -i 'sgm\|bq2' $X/t/lib/modules/$REL/modules.alias && { echo "FAIL: a charger alias for sgm / bq2 in the tarball"; exit 1; }
	tr '\0' '\n' < $BI | grep -i -E 'sgm41|bq25' && { echo "FAIL: a built-in sgm / bq25 driver"; exit 1; }
	echo "no sgm* / bq2* alias in the tarball, no sgm41 / bq25 built-in driver: nothing can bind to 0x1a"
	echo "29i: image 29 + the i2c3 bus (DT only); every object except chopin-dtb.o and the release / payload ones, the modules and the rest of the DT = 29's"
fi
if [ $Z30 = 1 ]; then
	. $R/check30-block.sh
fi
if [ $Z31 = 1 ]; then
	. $R/check31-block.sh
fi
if [ $Z33 = 1 ]; then
	. $R/check33-block.sh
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
		&& ! diff $X/cpio2/init $X/cpio/init | grep '^[<>]' | grep -v 'VARIANT=23u[23]' \
		&& echo "embedded cpio = image 23u2's except /init's two VARIANT lines (23u2 -> 23u3)" || { echo "FAIL: cpio differs from 23u2's: $DC"; exit 1; }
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
fi
sha256sum boot-rp4pro-$V.img
ls -l boot-rp4pro-$V.img
echo "== $V checks PASS"
