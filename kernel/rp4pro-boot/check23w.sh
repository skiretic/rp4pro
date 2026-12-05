#!/bin/bash
# check23w.sh 28w: build check of image 28w (UFS write proof), run in the VM after build23w.sh 28w + pack16.sh 28w obj-23u
# initramfs-tiny.cpio (run28w.sh does all three).  Copy of check23z2.sh as committed with image 28 (rp4pro repo 46fd6f3;
# check23z2.sh itself is being extended by another agent and is not edited): its common checks unchanged (header vs stock,
# dtb section identical, FLG 0, tiny ramdisk, kernel + ramdisk <= 25 MiB, minimal cpio, scripts = repo, cmdline marker,
# 21v cpufreq driver, tarball sha256 / layout / vermagic / depmod -e (+ UFS), firmware sums, embedded DT incl. the sleep
# items (SLEEP=1) and USB-C (USB=1)), its variant blocks (23z2 ... 28) dropped, plus the 28w block (W28=1, near the end):
#   28r (rp4pro-boot28 rebuilt in obj-23u, the same-tree base) = image 28 (release, .config, dtb, builtin modinfo, member
#   list; Image differs only in UTS_VERSION and build-ids); release = HEAD; branch = rp4pro-boot28 + the 2 named commits
#   (Kconfig + ufshcd.c, rp4pro_28w.config); Kconfig = one new bool depending on the RO lock; ufshcd.c = one hunk inside
#   ufshcd_core_init with the window constants once; the window = init_boot_a in the GPT dump (CRC) and the mtkclient log,
#   the dumps all zeros; fragment, build order, exported series; .config = 28's except marker / cpio path + the option;
#   cmdline / cpio = 28's except marker / VARIANT; dtb, builtin modinfo = 28's; vmlinux.a = 28r's except image 28's
#   explained 9 (code identical function by function); the window decoded from the stores in ufshcd.o and the shipped
#   ufshcd-core.ko (absent from 28's / 28r's); every function of ufshcd-core except the module init = 28's; every other
#   module = 28r's and image 28's except .modinfo release and build-id; no FP/SIMD (encodings + simdscan.py, positive
#   controls); the device test script's constants = the kernel's, ufs-sgw rebuilds identical and passes its selftest.
#   Every new test is run once on something that must fail it.
# What follows (up to the 28w block) is check23z2.sh's text, header notes kept.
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
Z2=0; Z26=0; Z27=0; Z28=0; W28=0; BV=26
case "$V" in
28w) USB=1; SD=0; SLEEP=1; FIX=0; W28=1; INIT=v6; K=/Volumes/rp4build/wt-boot23u; TV=28w; OV=23u ;;
*) echo "variant must be 28w"; exit 1 ;;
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
cmp $K/drivers/cpufreq/mediatek-cpufreq-mcupm.c /Volumes/rp4build/wt-boot21v/drivers/cpufreq/mediatek-cpufreq-mcupm.c \
	&& echo "MCUPM driver source = 21v's (fast-switch fix + diagnostics; Image carries the diagnostics strings)" || { echo "FAIL: driver differs from 21v"; exit 1; }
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
if [ $W28 = 1 ]; then
	# --- 28w = image 28 + ONE compiled-in UFS write window (CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW: LUN 2, LBA 206080..208127
	# = init_boot_a) + marker firstboot28w, built by build23w.sh 28w in wt-boot23u / obj-23u.  Same-tree base = 28r (branch
	# rp4pro-boot28 rebuilt in obj-23u by build23w.sh 28r; controls ctl-28r-* by save-ctl-28r.sh).  Image 28 itself = ctl-28-*
	# (its own build in obj-23z, saved by save-ctl-28.sh), Image-28.gz, initramfs-28.cpio, its tarball.  Every new test is run
	# once on something that must fail it (28r, 28, 27z or a deliberately changed copy); the check stops if that control passes.
	B28=rp4pro-boot28; R28=$(cat rel-28.txt); TW=$P/tools/ufs
	FCMP="python3 -I $TW/funccmp.py"; WPS="python3 -I $TW/wpstores.py"
	WL=2; WF=206080; WLA=208127
	# --- controls intact
	sha256sum -c --quiet ctl-28r.sha256 && sha256sum -c --quiet ctl-28.sha256 && (cd ctl-28r-builtin && sha256sum -c --quiet ../ctl-28r-builtin.sha256) \
		&& (cd ctl-28r-ko && sha256sum -c --quiet ../ctl-28r-ko.sha256) && echo "controls intact: ctl-28r-* (28r build), ctl-28-* + Image-28.gz + initramfs-28.cpio + boot-rp4pro-28.img (image 28)" \
		|| { echo "FAIL: a control file changed"; exit 1; }
	# --- 28r (the same-tree base) = image 28
	test "$(cat rel-28r.txt)" = "$R28" || { echo "FAIL: 28r release != 28's"; exit 1; }
	for p in config:ctl-28r.config:ctl-28.config board-dtb:ctl-28r-board.dtb:ctl-28-board.dtb builtin-modinfo:ctl-28r-modules.builtin.modinfo:ctl-28-modules.builtin.modinfo vmlinux.a-list:ctl-28r-vmlinux.a.list:ctl-28-vmlinux.a.list; do
		IFS=: read n a b <<< "$p"; cmp -s $a $b || { echo "FAIL: 28r $n differs from image 28's"; exit 1; }
	done
	cat > $X/imgcmp.py <<'PYIMG'
import re, sys
a = open(sys.argv[1], 'rb').read(); b = open(sys.argv[2], 'rb').read()
if len(a) != len(b):
    sys.exit('FAIL: Image sizes %d != %d' % (len(a), len(b)))
ok = []
for m in re.finditer(rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ \d]\d \d\d:\d\d:\d\d [A-Z]{3,4} \d{4}', a):
    ok.append((m.start(), m.end()))
for m in re.finditer(rb'\x04\x00\x00\x00\x14\x00\x00\x00\x03\x00\x00\x00GNU\x00', a):
    ok.append((m.end(), m.end() + 20))
d = [i for i in range(len(a)) if a[i] != b[i]]
bad = [i for i in d if not any(s <= i < e for s, e in ok)]
if bad or not d:
    sys.exit('FAIL: %d differing bytes, %d outside the UTS_VERSION strings and GNU build-id notes (first 0x%x)' % (len(d), len(bad), bad[0] if bad else 0))
print('%d differing bytes, all inside the %d UTS_VERSION strings ("#N SMP PREEMPT <date>") and GNU build-id notes' % (len(d), len(ok)))
PYIMG
	gzip -dc Image-28.gz > $X/Image-28
	IC=$(python3 -I $X/imgcmp.py ctl-28r-Image $X/Image-28) || { echo "$IC"; echo "FAIL: 28r Image vs image 28's"; exit 1; }
	gzip -dc Image-27z.gz > $X/Image-27z
	ICC=$(python3 -I $X/imgcmp.py ctl-28r-Image $X/Image-27z 2>&1) && { echo "FAIL: control: the Image test passes on Image-27z"; exit 1; }
	echo "28r = image 28: release, .config, board dtb, builtin modinfo, vmlinux.a member list identical; Image: $IC (control: vs Image-27z fails: $ICC)"
	# --- release, branch = 28 + exactly the two named commits
	for r in 27 27z 28; do test "$REL" != "$(cat rel-$r.txt)" || { echo "FAIL: 28w release equals image $r's"; exit 1; }; done
	test "$(git -C $K branch --show-current)" = rp4pro-boot28w || { echo "FAIL: $K is not on rp4pro-boot28w"; exit 1; }
	test -z "$(git -C $K status --porcelain --untracked-files=no)" || { echo "FAIL: $K dirty"; exit 1; }
	H=$(git -C $K rev-parse --short=12 HEAD)
	case "$REL" in *-g$H) echo "28w release = HEAD of rp4pro-boot28w ($H), differs from 27's, 27z's and 28's" ;; *) echo "FAIL: release $REL is not HEAD $H"; exit 1 ;; esac
	F1="drivers/ufs/core/Kconfig drivers/ufs/core/ufshcd.c"
	brchk() {
		local b=$1 n
		n=$(git -C $K rev-list --count $b..HEAD)
		test "$n" = 2 || { echo "HEAD is $b + $n commits, not + 2"; return 1; }
		test "$(git -C $K merge-base $b HEAD)" = "$(git -C $K rev-parse $b)" || { echo "$b is not an ancestor of HEAD"; return 1; }
		test "$(git -C $K diff --name-only HEAD~2 HEAD~1 | LC_ALL=C sort | tr '\n' ' ')" = "$F1 " || { echo "commit 1 touches $(git -C $K diff --name-only HEAD~2 HEAD~1 | tr '\n' ' ')"; return 1; }
		test "$(git -C $K diff --name-only HEAD~1 HEAD)" = arch/arm64/configs/rp4pro_28w.config || { echo "commit 2 is not the marker fragment alone"; return 1; }
		test "$(git -C $K log -1 --format=%s HEAD~1)" = "scsi: ufs: core: rp4pro: one compiled-in write window for the write proof (init_boot_a)" \
			&& test "$(git -C $K log -1 --format=%s HEAD)" = "arm64: configs: rp4pro: marker firstboot28w (28 + one UFS write window: init_boot_a, LUN 2 LBA 206080..208127)" \
			|| { echo "commit subjects differ"; return 1; }
		echo "HEAD = $b ($(git -C $K rev-parse --short=9 $b)) + $(git -C $K rev-parse --short=9 HEAD~1) ($F1) + $(git -C $K rev-parse --short=9 HEAD) (rp4pro_28w.config)"
	}
	BR=$(brchk $B28) || { echo "FAIL: branch: $BR"; exit 1; }
	echo "branch: $BR; $(git -C $K diff --stat $B28 HEAD | tail -1 | sed 's/^ *//')"
	BR=$(brchk rp4pro-boot27z) && { echo "FAIL: control: the branch check passes with base rp4pro-boot27z"; exit 1; }
	echo "  control: the same branch check with base rp4pro-boot27z fails ($BR)"
	# Kconfig: one new bool symbol depending on the RO lock, nothing removed
	KD=$(git -C $K diff $B28 HEAD -- drivers/ufs/core/Kconfig)
	echo "$KD" | grep -q '^-[^-]' && { echo "FAIL: Kconfig loses a line"; exit 1; }
	test "$(echo "$KD" | grep -c '^+config ')" = 1 && echo "$KD" | grep -q '^+config SCSI_UFS_RP4PRO_WRITE_WINDOW$' && echo "$KD" | grep -q '^+	bool "' \
		&& echo "$KD" | grep -q '^+	depends on SCSI_UFS_RP4PRO_RO_LOCK$' && ! echo "$KD" | grep -q '^+	default' \
		|| { echo "FAIL: Kconfig change is not one new bool SCSI_UFS_RP4PRO_WRITE_WINDOW depending on the RO lock, no default"; exit 1; }
	echo "Kconfig: one new bool SCSI_UFS_RP4PRO_WRITE_WINDOW, depends on SCSI_UFS_RP4PRO_RO_LOCK, no default (n), no line removed"
	# ufshcd.c: one hunk, inside ufshcd_core_init(); the 4 removed lines come back in the else branch; the window constants once
	srcchk() {	# srcchk <diff text>: the -U0 diff of ufshcd.c (28 -> 28w) has the 28w shape
		local d=$1 m a b
		test "$(echo "$d" | grep -c '^@@')" = 1 || { echo "$(echo "$d" | grep -c '^@@') hunks, want 1"; return 1; }
		test "$(echo "$d" | grep '^-[^-]' | sed 's/^-//')" = "$(printf '\t\twp_lun = -1;\n\t\twp_first_lba = 0;\n\t\twp_last_lba = 0;\n\t\tpr_info("ufshcd_core: rp4pro ro lock: write guard locked on, no write window\\n");')" \
			|| { echo "removed lines are not the 4 no-window lines"; return 1; }
		for a in '			wp_lun = -1;' '			wp_first_lba = 0;' '			wp_last_lba = 0;' '			pr_info("ufshcd_core: rp4pro ro lock: write guard locked on, no write window\n");' \
			'			wp_lun = 2;' '			wp_first_lba = 206080;' '			wp_last_lba = 208127;' '		if (IS_ENABLED(CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW)) {'; do
			test "$(echo "$d" | grep -c -x -F "+$a")" = 1 || { echo "added line missing or repeated: $a"; return 1; }
		done
		test "$(echo "$d" | grep '^+' | grep -c -E 'wp_(lun|first_lba|last_lba|guard) *=|conservative_pm *=')" = 6 || { echo "other assignments to the guard parameters were added"; return 1; }
		m=$(echo "$d" | sed -n 's/^@@ -[0-9,]* +\([0-9]*\).*/\1/p')
		a=$(git -C $K show HEAD:drivers/ufs/core/ufshcd.c | grep -n '^static int __init ufshcd_core_init(void)$' | cut -d: -f1)
		b=$(git -C $K show HEAD:drivers/ufs/core/ufshcd.c | grep -n '^module_init(ufshcd_core_init);$' | cut -d: -f1)
		test -n "$a" && test -n "$b" && test "$m" -gt "$a" && test "$m" -lt "$b" || { echo "hunk at line $m is outside ufshcd_core_init ($a..$b)"; return 1; }
		echo "one hunk at line $m inside ufshcd_core_init() (lines $a..$b): the 4 no-window lines moved into the else branch, window constants LUN 2, 206080, 208127 once each, no other assignment to a guard parameter"
	}
	UD=$(git -C $K diff -U0 $B28 HEAD -- drivers/ufs/core/ufshcd.c)
	SC=$(srcchk "$UD") || { echo "FAIL: ufshcd.c: $SC"; exit 1; }
	echo "ufshcd.c: $SC"
	SC1=$(srcchk "$(echo "$UD" | sed 's/^+\t\t\twp_first_lba = 206080;$/+\t\t\twp_first_lba = 206079;/')") && { echo "FAIL: control: the ufshcd.c check passes with wp_first_lba 206079"; exit 1; }
	SC2=$(srcchk "$(printf '%s\n+\t\twp_lun = 0;' "$UD")") && { echo "FAIL: control: the ufshcd.c check passes with an extra wp_lun assignment"; exit 1; }
	echo "  controls: the same ufshcd.c check fails on the diff with wp_first_lba = 206079 ($SC1) and with one more 'wp_lun = 0;' added ($SC2)"
	# the window = init_boot_a in the GPT dump (CRC-checked) and in the mtkclient dump log; the dump is all zeros
	cat > $X/gpt.py <<'PYGPT'
import struct, sys, zlib
d = open(sys.argv[1], 'rb').read(); name = sys.argv[2]
i = d.find(b'EFI PART'); h = d[i:i + 92]
sig, rev, hsz, hcrc, _, cur, bak, first, last, guid, pela, npe, pesz, pecrc = struct.unpack('<8sIIIIQQQQ16sQIII', h)
hh = bytearray(h[:hsz]); hh[16:20] = b'\0' * 4
ents = d[pela * 4096:pela * 4096 + npe * pesz]
if i != 4096 or zlib.crc32(bytes(hh)) != hcrc or zlib.crc32(ents) != pecrc:
    sys.exit('FAIL: GPT header / entry CRC')
hits = []
for k in range(npe):
    e = ents[k * pesz:(k + 1) * pesz]
    if e[:16] != b'\0' * 16 and e[56:128].decode('utf-16le').rstrip('\0') == name:
        hits.append((k + 1,) + struct.unpack('<QQ', e[32:48]))
if len(hits) != 1:
    sys.exit('FAIL: %d entries named %s' % (len(hits), name))
print('%d %d %d' % hits[0])
PYGPT
	G=$(python3 -I $X/gpt.py $P/dumps/fw167/gpt.bin init_boot_a) && test "$G" = "32 $WF $WLA" || { echo "FAIL: GPT dump: init_boot_a = '$G', want entry 32, $WF..$WLA"; exit 1; }
	G2=$(python3 -I $X/gpt.py $P/dumps/fw167/gpt_backup.bin init_boot_a) && test "$G2" = "$G" || { echo "FAIL: gpt_backup.bin: '$G2'"; exit 1; }
	cp $P/dumps/fw167/gpt.bin $X/gpt-mut.bin; printf '\x01' | dd of=$X/gpt-mut.bin bs=1 seek=$((8192 + 31 * 128 + 33)) conv=notrunc status=none
	GM=$(python3 -I $X/gpt.py $X/gpt-mut.bin init_boot_a 2>&1) && { echo "FAIL: control: the GPT check passes on a copy with init_boot_a's first LBA changed"; exit 1; }
	grep -q 'Dumped sector 206080 with sector count 2048 as init_boot_a.bin' $P/dumps/fw167/mtkclient-r-boot-attempt2.log || { echo "FAIL: mtkclient log line"; exit 1; }
	Z8=$(head -c 8388608 /dev/zero | sha256sum | cut -c1-64)
	test "$(sha256sum < $P/dumps/fw167/init_boot_a.bin | cut -c1-64)" = "$Z8" && test "$(sha256sum < $P/dumps/fw167-adb/init_boot_a.img | cut -c1-64)" = "$Z8" \
		&& grep -q "^$Z8  init_boot_a$" $P/dumps/fw167-adb/sha256-device.txt || { echo "FAIL: init_boot_a dumps are not the 8 MiB zero image"; exit 1; }
	echo "window source 1: GPT dump fw167/gpt.bin (header + entry CRC valid, = gpt_backup.bin) entry $(echo $G | cut -d' ' -f1) init_boot_a LBA $WF..$WLA; control: a copy with one byte of that entry changed fails ($GM)"
	echo "window source 2: mtkclient dump log 'Dumped sector 206080 with sector count 2048 as init_boot_a.bin'; mtkclient + adb dumps and sha256-device.txt: init_boot_a = 8 MiB of zeros ($Z8)"
	# fragment, build order, exported series
	test "$(git -C $K show $B28:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_CMDLINE=' | sed 's/rp4pro=firstboot28 /rp4pro=firstboot28w /'; echo CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y)" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_28w.config | grep '^CONFIG_')" \
		|| { echo "FAIL: rp4pro_28w.config"; exit 1; }
	test "$(git -C $K show $B28:arch/arm64/configs/rp4pro_28.config | grep '^CONFIG_CMDLINE=' | sed 's/rp4pro=firstboot28 /rp4pro=firstboot28w /'; echo CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y)" = "$(git -C $K show rp4pro-boot27z:arch/arm64/configs/rp4pro_27z.config | grep '^CONFIG_')" \
		&& { echo "FAIL: control: the fragment test passes on rp4pro_27z.config"; exit 1; }
	echo "rp4pro_28w.config: CONFIG_CMDLINE = rp4pro_28.config's with the marker firstboot28w, + CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y, nothing else (control: rp4pro_27z.config fails)"
	grep -q '^28w) .*rp4pro_28.config rp4pro_ufs_mod.config rp4pro_28w.config" ;;$' $R/build23w.sh || { echo "FAIL: build23w.sh 28w does not apply rp4pro_28w.config after rp4pro_ufs_mod.config"; exit 1; }
	PD=$P/kernel/rp4pro-boot/patches-run23/28w
	test "$(ls $PD/*.patch | wc -l)" = 2 || { echo "FAIL: $PD does not hold 2 patches"; exit 1; }
	i=0
	for c in $(git -C $K rev-list --reverse $B28..HEAD); do
		i=$((i + 1)); f=$(ls $PD/000$i-*.patch)
		test "$(git -C $K show $c | git patch-id --stable | cut -d' ' -f1)" = "$(git patch-id --stable < $f | cut -d' ' -f1)" || { echo "FAIL: $f is not commit $c"; exit 1; }
	done
	echo "exported series $PD = the 2 commits (patch-id)"
	# --- .config, cmdline, cpio
	cfgchk() {	# cfgchk <base .config> <base cpio name>: $O/.config = base except marker, cpio path, + the window option
		python3 -I - "$1" $O/.config "$2" <<'PYCFG'
import sys
def rd(p):
    d = {}
    for l in open(p):
        l = l.rstrip('\n')
        if l.startswith('CONFIG_'):
            d[l.split('=', 1)[0]] = l
        elif l.startswith('# CONFIG_') and l.endswith(' is not set'):
            d[l[2:].split(' ', 1)[0]] = l
    return d
a, b = rd(sys.argv[1]), rd(sys.argv[2])
ch = sorted(k for k in set(a) | set(b) if a.get(k) != b.get(k))
want = ['CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE', 'CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW']
if ch != want:
    sys.exit('changed: %s' % ch)
if a['CONFIG_CMDLINE'].replace('rp4pro=firstboot28 ', 'rp4pro=firstboot28w ') != b['CONFIG_CMDLINE'] or b['CONFIG_CMDLINE'].count('firstboot28w ') != 1:
    sys.exit('CMDLINE differs beyond the marker')
if a['CONFIG_INITRAMFS_SOURCE'].replace('/%s"' % sys.argv[3], '/initramfs-28w.cpio"') != b['CONFIG_INITRAMFS_SOURCE']:
    sys.exit('INITRAMFS_SOURCE')
if 'CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW' in a or b.get('CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW') != 'CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y':
    sys.exit('window option')
print('= base except CONFIG_CMDLINE (marker firstboot28w), CONFIG_INITRAMFS_SOURCE (initramfs-28w.cpio) and the added CONFIG_SCSI_UFS_RP4PRO_WRITE_WINDOW=y')
PYCFG
	}
	CC=$(cfgchk ctl-28r.config initramfs-28.cpio) || { echo "FAIL: .config vs 28r: $CC"; exit 1; }
	echo ".config $CC (28r = image 28's .config)"
	CC=$(cfgchk ctl-27z.config initramfs-27z.cpio 2>&1) && { echo "FAIL: control: the .config test passes on 27z's"; exit 1; }
	echo "  control: the same .config test on ctl-27z.config fails ($CC)"
	grep -q '^CONFIG_SCSI_UFS_RP4PRO_RO_LOCK=y' $O/.config && grep -q '^CONFIG_SCSI_UFSHCD=m' $O/.config || { echo "FAIL: RO lock / UFS =m"; exit 1; }
	CL28=$(strings $X/Image-28 | grep 'rp4pro=firstboot28 ' | head -1)
	CLW=$(strings $O/arch/arm64/boot/Image | grep 'rp4pro=firstboot28w ' | head -1)
	test -n "$CL28" && test "$(echo "$CL28" | sed 's/rp4pro=firstboot28 /rp4pro=firstboot28w /')" = "$CLW" || { echo "FAIL: Image cmdline differs from 28's beyond the marker"; exit 1; }
	echo "$CLW" | grep -q 'ufshcd_core\.' && { echo "FAIL: cmdline sets a ufshcd_core parameter"; exit 1; }
	CLM="$CLW ufshcd_core.wp_lun=2"
	test "$(echo "$CL28" | sed 's/rp4pro=firstboot28 /rp4pro=firstboot28w /')" = "$CLM" && { echo "FAIL: control: a cmdline with an added ufshcd_core parameter passes"; exit 1; }
	echo "$CLM" | grep -q 'ufshcd_core\.' || { echo "FAIL: control: the ufshcd_core parameter test misses one"; exit 1; }
	echo "Image cmdline = image 28's with the marker firstboot28w, no ufshcd_core parameter (it would be ignored by the lock anyway); control: the same cmdline + 'ufshcd_core.wp_lun=2' fails both tests"
	cpiochk() {	# cpiochk <base cpio> <base variant>: initramfs-28w.cpio = base except /init VARIANT
		rm -rf $X/ca $X/cb; mkdir $X/ca $X/cb
		(cd $X/ca && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-28w.cpio) && (cd $X/cb && cpio -id --quiet --nonmatching 'dev/*' < $1) || return 1
		test "$(cd $X/ca && find . | LC_ALL=C sort)" = "$(cd $X/cb && find . | LC_ALL=C sort)" || { echo "file lists differ"; return 1; }
		diff -r -q -x init $X/ca $X/cb > /dev/null || { echo "files other than /init differ"; return 1; }
		local d
		d=$(diff $X/cb/init $X/ca/init | grep '^[<>]')
		test "$(echo "$d" | grep -c '^<')" = 2 && test "$(echo "$d" | grep -c '^>')" = 2 \
			&& test "$(echo "$d" | grep '^>' | sed 's/^> //; s/VARIANT=28w/VARIANT=B/')" = "$(echo "$d" | grep '^<' | sed "s/^< //; s/VARIANT=$2/VARIANT=B/")" \
			&& echo "$d" | grep '^>' | grep -q 'VARIANT=28w' || { echo "/init differs beyond VARIANT=$2 -> 28w"; return 1; }
		echo "same file list and contents, /init differs only in its 2 VARIANT lines ($2 -> 28w)"
	}
	CP=$(cpiochk $R/initramfs-28.cpio 28) || { echo "FAIL: cpio vs 28: $CP"; exit 1; }
	echo "embedded cpio vs image 28's: $CP"
	CP=$(cpiochk $R/initramfs-27z.cpio 28) && { echo "FAIL: control: the cpio test passes on 27z's cpio"; exit 1; }
	echo "  control: the same cpio test on initramfs-27z.cpio fails ($CP)"
	# --- dtb, builtin modinfo, built-in objects
	B=$O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb
	cmp -s $B ctl-28r-board.dtb && cmp -s $B ctl-28-board.dtb || { echo "FAIL: board dtb differs from 28's"; exit 1; }
	cmp -s $B ctl-27-board.dtb && { echo "FAIL: control: board dtb = 27's"; exit 1; }
	git -C $K diff --quiet $B28 HEAD -- arch/arm64/boot/dts || { echo "FAIL: DT sources changed"; exit 1; }
	echo "board dtb byte-identical to image 28's (and 28r's), DT sources untouched (control: 27's board dtb differs)"
	cmp -s $BI ctl-28r-modules.builtin.modinfo && cmp -s $BI ctl-28-modules.builtin.modinfo || { echo "FAIL: builtin modinfo differs from 28's"; exit 1; }
	cmp -s $BI ctl-27-modules.builtin.modinfo && { echo "FAIL: control: builtin modinfo = 27's"; exit 1; }
	echo "modules.builtin.modinfo = image 28's (control: 27's differs)"
	(cd $O && ar t vmlinux.a) > $X/vlist
	cmp -s $X/vlist ctl-28r-vmlinux.a.list || { echo "FAIL: vmlinux.a member list differs from 28r's"; exit 1; }
	EXPL="init/version.o usr/initramfs_data.o arch/arm64/kernel/pi/idreg-override.pi.o kernel/sys.o kernel/module/main.o kernel/configs.o drivers/base/firmware_loader/main.o drivers/of/fdt.o init/version-timestamp.o"
	DIFF=""; NS=0
	for m in $(cat $X/vlist) init/version-timestamp.o .vmlinux.export.o; do
		if cmp -s $O/$m ctl-28r-builtin/$m; then NS=$((NS + 1)); else DIFF="$DIFF $m"; fi
	done
	test "$(echo $DIFF | tr ' ' '\n' | LC_ALL=C sort | tr '\n' ' ')" = "$(echo $EXPL | tr ' ' '\n' | LC_ALL=C sort | tr '\n' ' ')" \
		|| { echo "FAIL: differing built-in objects: $DIFF (expected: $EXPL)"; exit 1; }
	SUBS="g$(echo $R28 | sed 's/.*-g//')|g$H"
	for m in $EXPL; do
		FC=$($FCMP $O/$m ctl-28r-builtin/$m "$SUBS" "rp4pro=firstboot28 |rp4pro=firstboot28w ")
		echo "$FC" | grep -q -v '^same ' && { echo "FAIL: $m: code differs: $FC"; exit 1; }
		for s in $(readelf -SW $O/$m | awk '$0 ~ /\] / && $0 ~ / AX/ {for (i = 1; i <= NF; i++) if ($i ~ /^\./) {print $i; break}}'); do
			objcopy -O binary --only-section=$s $O/$m $X/s1; objcopy -O binary --only-section=$s ctl-28r-builtin/$m $X/s2
			cmp -s $X/s1 $X/s2 || { echo "FAIL: $m: executable section $s bytes differ"; exit 1; }
		done
	done
	cfgpay() { python3 -I -c "import sys,gzip; d=open(sys.argv[1],'rb').read(); a=d.index(b'IKCFG_ST')+8; b=d.index(b'IKCFG_ED'); sys.stdout.buffer.write(gzip.decompress(d[a:b]))" $1; }
	cfgpay $O/kernel/configs.o | cmp -s - $O/.config && cfgpay ctl-28r-builtin/kernel/configs.o | cmp -s - ctl-28r.config || { echo "FAIL: configs.o payloads"; exit 1; }
	objcopy -O binary --only-section=.init.ramfs $O/usr/initramfs_data.o $X/r1; objcopy -O binary --only-section=.init.ramfs ctl-28r-builtin/usr/initramfs_data.o $X/r2
	gzip -dc < $X/r1 | cmp -s - $R/initramfs-28w.cpio && gzip -dc < $X/r2 | cmp -s - $R/initramfs-28.cpio || { echo "FAIL: initramfs_data.o payloads"; exit 1; }
	for m in init/version.o init/version-timestamp.o; do
		strings -a $O/$m | grep -q "$REL" || strings -a $O/$m | grep -q 'SMP PREEMPT' || { echo "FAIL: $m has no release / UTS_VERSION string"; exit 1; }
	done
	cp ctl-28r-builtin/kernel/sys.o $X/sys-mut.o; chmod u+w $X/sys-mut.o
	python3 -I - $X/sys-mut.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'.text'][0]
d[t[4] + 0x40] ^= 0x01
open(p, 'wb').write(d)
PYMUT
	FM=$($FCMP $X/sys-mut.o ctl-28r-builtin/kernel/sys.o | grep -v '^same ') || true
	test -n "$FM" || { echo "FAIL: control: funccmp finds no difference with one .text byte flipped in a copy of sys.o"; exit 1; }
	echo "vmlinux.a: same $(wc -l < $X/vlist) members as 28r; $NS byte-identical to 28r's WITH debug info (same tree and obj dir); the 9 that differ are image 28's explained set: code identical function by function (string targets compared with release / marker substituted) and every executable section byte-identical; configs.o payload = .config (28r's = 28r's .config); initramfs_data.o payload = initramfs-28w.cpio (28r's = initramfs-28.cpio); version*.o = UTS release / version strings (control: one flipped .text byte in a copy of sys.o is found: $(echo $FM | cut -c1-80))"
	# --- the window in the built objects: decoded stores to the guard parameters
	wpexp="init_module wp_guard 0x1 1 |init_module conservative_pm 0x1 1 |init_module wp_lun 0x2 4 |init_module wp_first_lba 0x32500 8 |init_module wp_last_lba 0x32cff 8 |stores to the guard parameters: 5;"
	wpchk() {	# wpchk <obj>: the only decoded stores to the guard parameters are the 28w lock's
		local o
		o=$($WPS $1 | sed 's/ stores with an unresolved.*//' | LC_ALL=C sort | tr '\n' '|')
		test "$o" = "$(echo "$wpexp" | tr '|' '\n' | LC_ALL=C sort | tr '\n' '|')" || { echo "$o"; return 1; }
		echo "$o"
	}
	mkdir $X/t28 && tar xzf $R/mods/rp4pro-mods-$R28.tar.gz -C $X/t28
	mkdir $X/t28r && tar xzf $R/mods-28r/rp4pro-mods-$R28.tar.gz -C $X/t28r
	for o in $O/drivers/ufs/core/ufshcd.o $X/t/lib/ufs-ro/ufshcd-core.ko; do
		W=$(wpchk $o) || { echo "FAIL: $o: guard-parameter stores: $W"; exit 1; }
	done
	echo "window compiled in: the only stores to the guard parameters in ufshcd.o and in the shipped lib/ufs-ro/ufshcd-core.ko (decoded from the disassembly: constants through mov/movk/add, addresses through the relocations) are in the module init: wp_guard = 1, conservative_pm = 1, wp_lun = 2 (32-bit), wp_first_lba = 0x32500 = 206080, wp_last_lba = 0x32cff = 208127 (64-bit)"
	for o in ctl-28r-ufshcd.o $X/t28/lib/ufs-ro/ufshcd-core.ko $X/t28r/lib/ufs-ro/ufshcd-core.ko; do
		W=$(wpchk $o) && { echo "FAIL: control: $o passes the window test"; exit 1; }
		echo "$W" | grep -q 'wp_lun 0xffffffff 4' && echo "$W" | grep -q 'wp_first_lba 0x0 8' && echo "$W" | grep -q 'wp_last_lba 0x0 8' || { echo "FAIL: control $o does not show the no-window stores: $W"; exit 1; }
	done
	echo "  controls: 28r's ufshcd.o, image 28's and 28r's shipped ufshcd-core.ko fail the window test and show the no-window stores (wp_lun = -1, window 0..0)"
	WS='rp4pro ro lock: write guard locked on, ONE write window: LUN %d LBA %llu..%llu (init_boot_a), all else refused'
	NWS='rp4pro ro lock: write guard locked on, no write window'
	strings -a $X/t/lib/ufs-ro/ufshcd-core.ko | grep -q -F "$WS" && ! strings -a $X/t/lib/ufs-ro/ufshcd-core.ko | grep -q -F "$NWS" || { echo "FAIL: 28w ufshcd-core.ko strings"; exit 1; }
	for o in $X/t28/lib/ufs-ro/ufshcd-core.ko $X/t28r/lib/ufs-ro/ufshcd-core.ko; do
		strings -a $o | grep -q -F "$WS" && { echo "FAIL: control: $o has the window string"; exit 1; }
		strings -a $o | grep -q -F "$NWS" || { echo "FAIL: control: $o lacks the no-window string"; exit 1; }
	done
	echo "strings: 28w ufshcd-core.ko logs the window line and has no 'no write window' line; image 28's and 28r's have only the 'no write window' line"
	test "$(/sbin/modinfo -F parm $X/t/lib/ufs-ro/ufshcd-core.ko)" = "$(/sbin/modinfo -F parm $X/t28/lib/ufs-ro/ufshcd-core.ko)" || { echo "FAIL: ufshcd-core parameters differ from 28's"; exit 1; }
	echo "ufshcd-core.ko parameters (names, types, descriptions) = image 28's"
	for p in "$O/drivers/ufs/core/ufshcd.o ctl-28r-ufshcd.o" "$X/t/lib/ufs-ro/ufshcd-core.ko $X/t28r/lib/ufs-ro/ufshcd-core.ko" "$X/t/lib/ufs-ro/ufshcd-core.ko $X/t28/lib/ufs-ro/ufshcd-core.ko"; do
		FC=$($FCMP $p)
		test "$(echo "$FC" | grep -v '^same ')" = "differs .init.text:init_module (69 vs 66 lines)" || { echo "FAIL: $p: functions differ beyond the module init: $FC"; exit 1; }
		NSF=$(echo "$FC" | sed -n 's/^same //p')
	done
	cp ctl-28r-ufshcd.o $X/u-mut.o; chmod u+w $X/u-mut.o
	python3 -I - $X/u-mut.o <<'PYMUT3'
import re, struct, subprocess, sys
p = sys.argv[1]
out = subprocess.run(['readelf', '-sW', p], capture_output=True, text=True).stdout
sym = [l.split() for l in out.splitlines() if l.strip().endswith(' ufshcd_queuecommand')][0]
val, ndx = int(sym[1], 16), int(sym[6])
d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = struct.unpack_from('<IIQQQQIIQQ', d, shoff + ndx * es)
d[sh[4] + val + 0x20] ^= 0x01
open(p, 'wb').write(d)
PYMUT3
	FM=$($FCMP $O/drivers/ufs/core/ufshcd.o $X/u-mut.o | grep -v '^same ')
	echo "$FM" | grep -q 'differs .text:ufshcd_queuecommand' || { echo "FAIL: control: a flipped byte in ufshcd_queuecommand (copy of 28r's ufshcd.o) is not found: $FM"; exit 1; }
	echo "ufshcd.o and the shipped ufshcd-core.ko: every function except the module init (ufshcd_core_init) identical to 28r's and to image 28's ($NSF functions of the module, incl. ufshcd_queuecommand and the inlined guard checks); control: one flipped byte in ufshcd_queuecommand of a copy of 28r's ufshcd.o is reported"
	# --- modules: identical to 28r's (same tree) and image 28's except .modinfo release, the build-id and ufshcd-core.ko
	cat > $X/mods28w.py <<'PYMOD'
import os, struct, sys
def elf(p):
    d = open(p, 'rb').read()
    shoff, = struct.unpack_from('<Q', d, 0x28)
    es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]
    so = sh[sx][4]
    return {d[so + s[0]:d.index(b'\0', so + s[0])].decode(): (d[s[4]:s[4] + s[5]] if s[1] != 8 else ('nobits', s[5])) for s in sh}
new, old, rn, ro, tag = sys.argv[1:6]
n = 0
for root, _, fs in os.walk(new):
    for f in sorted(fs):
        if not f.endswith('.ko') or f == 'ufshcd-core.ko':
            continue
        p = os.path.join(root, f)
        q = old + p[len(new):].replace('/lib/modules/%s/' % rn, '/lib/modules/%s/' % ro)
        a, b = elf(p), elf(q)
        if list(a) != list(b):
            sys.exit('FAIL: %s: section list differs from %s' % (f, tag))
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from %s\'s module' % (f, bad, tag))
        n += 1
print('%d modules (all but ufshcd-core.ko): every section identical to %s\'s except .modinfo (release) and the build-id note' % (n, tag))
PYMOD
	for b in "t28r 28r" "t28 image-28"; do
		set -- $b
		test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/$1 && find . -type f | sed "s#$R28#REL#" | LC_ALL=C sort)" \
			|| { echo "FAIL: tarball file list differs from $2's"; exit 1; }
		MC=$(python3 -I $X/mods28w.py $X/t $X/$1 $REL $R28 $2) || { echo "$MC"; exit 1; }
		echo "$MC; same file list"
		for f in modules.dep modules.alias modules.symbols modules.softdep modules.builtin modules.order; do
			test -e $X/t/lib/modules/$REL/$f || continue
			cmp -s $X/t/lib/modules/$REL/$f $X/$1/lib/modules/$R28/$f || { echo "FAIL: $f differs from $2's"; exit 1; }
		done
		cmp -s $X/t/lib/ufs-ro/order $X/$1/lib/ufs-ro/order || { echo "FAIL: lib/ufs-ro/order differs from $2's"; exit 1; }
	done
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
	MM=$(python3 -I $X/mods28w.py $X/tm $X/t28r $REL $R28 28r 2>&1) && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
	echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($MM)"
	echo "modules.dep / alias / symbols / builtin / order and lib/ufs-ro/order = 28r's and image 28's"
	# --- FP/SIMD: none in the changed objects; positive controls in the same run
	NC1=$(simd_count $O/drivers/ufs/core/ufshcd.o); NC0=$(simd_count ctl-28r-ufshcd.o); NCK=$(simd_count $X/t/lib/ufs-ro/ufshcd-core.ko)
	test "$NC1" = 0 && test "$NC0" = 0 && test "$NCK" = 0 || { echo "FAIL: FP/SIMD instructions: ufshcd.o $NC1 (28r $NC0), ufshcd-core.ko $NCK"; exit 1; }
	CHG=""
	for m in $EXPL; do
		readelf -SW $O/$m | grep -q ' AX ' || continue
		a=$(simd_count $O/$m 2>/dev/null || echo none); b=$(simd_count ctl-28r-builtin/$m 2>/dev/null || echo none)
		test "$a" = "$b" || { echo "FAIL: $m FP/SIMD count $a != 28r's $b"; exit 1; }
		test "$a" = 0 || test "$a" = none || { echo "FAIL: $m has $a FP/SIMD instructions"; exit 1; }
		[ "$a" = none ] || CHG="$CHG $O/$m"
	done
	PC1=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); PC2=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
	test "$PC1" -gt 0 && test "$PC2" = 131 || { echo "FAIL: positive controls: aes-neonbs-core.o $PC1, image 23's mtk_drm_crtc.o $PC2 (want > 0 and 131)"; exit 1; }
	python3 -I $P/tools/stress/simdscan.py $O/drivers/ufs/core/ufshcd.o $X/t/lib/ufs-ro/ufshcd-core.ko $CHG $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
	NL=$(( $(wc -l < $X/simdscan.txt) - 2 ))
	test "$(head -n $NL $X/simdscan.txt | awk '$1 != 0' | wc -l)" = 0 || { cat $X/simdscan.txt; echo "FAIL: simdscan.py finds FP/SIMD operands"; exit 1; }
	set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
	test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan.py positive controls $1 $2"; exit 1; }
	echo "FP/SIMD: 0 in ufshcd.o (28w and 28r), 0 in the shipped ufshcd-core.ko, every changed built-in object with code = 28r's count (0); simdscan.py 0 in each of $NL objects; positive controls in this run: aes-neonbs-core.o $PC1 / simdscan $1, image 23's pre-fix mtk_drm_crtc.o $PC2 / simdscan $2"
	# --- the device-side test tools
	WP=$TW/ufs-wproof.sh
	/Volumes/rp4build/out-rp4pro/initramfs-src/busybox sh -n $WP || { echo "FAIL: ufs-wproof.sh syntax (busybox sh)"; exit 1; }
	for s in "^LUN=$WL\$" "^FIRST=$WF\$" "^LAST=$WLA\$" "^NBLK=2048\$" "^LBL=init_boot_a\$" "^ZERO_SHA=$Z8 " "^MAIN_SIZE512=249921536\$" \
		"^ZBLK_SHA=$(head -c 4096 /dev/zero | sha256sum | cut -c1-64) " "^REF_DTBO_A=$(grep '  dtbo_a$' $P/dumps/fw167-adb/sha256-device.txt | cut -c1-64)\$" \
		"^REF_VENDOR_BOOT_A=$(grep '  vendor_boot_a$' $P/dumps/fw167-adb/sha256-device.txt | cut -c1-64)\$" \
		"^REF_SDA=$(grep '  sda$' $P/dumps/fw167-adb/sha256-device.txt | cut -c1-64)\$" "^REF_SDB=$(grep '  sdb$' $P/dumps/fw167-adb/sha256-device.txt | cut -c1-64)\$"; do
		grep -q -E "$s" $WP || { echo "FAIL: ufs-wproof.sh constant /$s/ missing"; exit 1; }
	done
	echo "ufs-wproof.sh: busybox sh -n clean; window constants = the kernel's (LUN 2, 206080..208127, 2048 blocks), zero-image sha256 = the dumps', reference sums = sha256-device.txt"
	gcc -static -O2 -Wall -Wextra -Werror -o $X/ufs-sgw $TW/ufs-sgw.c && cmp -s $X/ufs-sgw $R/ufsw/ufs-sgw || { echo "FAIL: ufs-sgw does not rebuild to out-rp4pro/ufsw/ufs-sgw"; exit 1; }
	readelf -h $R/ufsw/ufs-sgw | grep -q 'AArch64' && ! readelf -l $R/ufsw/ufs-sgw | grep -q INTERP || { echo "FAIL: ufs-sgw is not a static aarch64 binary"; exit 1; }
	gcc -O2 -Wall -Wextra -Werror -DUFS_SGW_SELFTEST -o $X/sgw-st $TW/ufs-sgw.c && $X/sgw-st > $X/sgw-st.txt || { cat $X/sgw-st.txt; echo "FAIL: ufs-sgw verdict selftest"; exit 1; }
	echo "ufs-sgw: rebuilds byte-identical (sha256 $(sha256sum < $R/ufsw/ufs-sgw | cut -c1-16)), static aarch64; verdict selftest $(tail -n 1 $X/sgw-st.txt) (7 canned results incl. GOOD = write went through -> exit 1)"
	echo "28w: image 28 + one compiled-in UFS write window (init_boot_a, LUN 2, LBA 206080..208127); DT, cpio (but VARIANT), every module but ufshcd-core.ko, every built-in object but the release / marker / payload ones = image 28's; in ufshcd-core only the module init differs"
fi
sha256sum boot-rp4pro-$V.img
ls -l boot-rp4pro-$V.img
echo "== $V checks PASS"
