#!/bin/bash
# controls29.sh (in the VM, after run29.sh): the new 29 tests of check23z2.sh that carry no failing control inside the
# check, each run once on an input that must FAIL it.  Prints "CONTROL OK" per test when it fails as it should.
R=/Volumes/rp4build/out-rp4pro; K=/Volumes/rp4build/wt-boot23z; O=$R/obj-23z; DD=arch/arm64/boot/dts/mediatek
cd $R; X=$(mktemp -d); trap 'rm -rf $X' EXIT
n=0; bad=0
ctl() { n=$((n + 1)); if eval "$2" > $X/out 2>&1; then echo "CONTROL BROKEN: $1 passed: $(head -c 300 $X/out)"; bad=$((bad + 1)); else echo "CONTROL OK: $1 fails"; fi; }
REL=$(cat rel-29.txt); R28=$(cat rel-28.txt); R27Z=$(cat rel-27z.txt)
# 1. rp4pro.dts comment-only test, given the fan dtsi diff (real DT lines) instead
RD=$(git -C $K diff -U0 rp4pro-boot28 HEAD -- $DD/mt6893-retroid-rp4pro-fan-pwm.dtsi | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ')
ctl "rp4pro.dts comment-only test on the fan-pwm.dtsi diff" 'test -n "$RD" && ! echo "$RD" | grep -v -E "^[-+] \* "'
# 2. + 3. gpu.dtsi removed / added line filters, given the board-zone commit's thermal.dtsi diff (reversed / forward)
git -C $K diff -U0 HEAD~1 HEAD~2 -- $DD/mt6893-retroid-rp4pro-thermal.dtsi | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ' > $X/rev.txt
git -C $K diff -U0 HEAD~2 HEAD~1 -- $DD/mt6893-retroid-rp4pro-thermal.dtsi | grep -E '^[-+]' | grep -v -E '^(\+\+\+|---) ' > $X/fwd.txt
ctl "gpu.dtsi removed-line filter on the reversed thermal.dtsi diff" '! (grep -v -E "^[-+] \* " $X/rev.txt | grep -E "^-" | grep -v -E "fan|temperature = <(50|60|70)000>|hysteresis = <5000>|type = \"active\"|cooling-device = <&fan [123] [123]>|^-	*};?$|^-$")'
ctl "gpu.dtsi added-line filter on the thermal.dtsi diff" '! (grep -v -E "^[-+] \* " $X/fwd.txt | grep -E "^\+" | grep -v -E "fan_emergency|map-fan-emergency \{$|temperature = <90000>|hysteresis = <20000>|^\+	+type = \"active\";$")'
# 4. fragment check against 27z's fragment
ctl "fragment check against rp4pro_27z.config" 'test "$(git -C $K show rp4pro-boot27z:arch/arm64/configs/rp4pro_27z.config | grep "^CONFIG_" | sed "s/rp4pro=firstboot27z /rp4pro=firstboot29 /"; printf "CONFIG_MEDIATEK_MT6577_AUXADC=y\nCONFIG_SENSORS_NTC_THERMISTOR=y\n")" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_29.config | grep "^CONFIG_")"'
# 5. exported series: patch 0001 against commit 2
ctl "patch-id check with the patches swapped" 'test "$(git -C $K show HEAD~1 | git patch-id --stable | cut -d" " -f1)" = "$(git patch-id --stable < $(ls /Volumes/external2/rp4pro/kernel/rp4pro-boot/patches-run23/29/0001-*.patch) | cut -d" " -f1)"'
# 6. cmdline vs image 27z's kernel
CL=$(strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot29 " | head -1)
ctl "cmdline check against Image-27z.gz" 'test "$(echo "$CL" | sed "s/rp4pro=firstboot29 /rp4pro=firstboot28 /")" = "$(gzip -dc $R/Image-27z.gz | strings | grep "rp4pro=firstboot27z " | head -1)"'
# 7. cpio vs image 27z's cpio
mkdir $X/a $X/b; (cd $X/a && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-27z.cpio); (cd $X/b && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-29.cpio)
ctl "cpio check against initramfs-27z.cpio" 'test "$(diff -rq $X/a $X/b | tr "\n" ";")" = "Files $X/a/init and $X/b/init differ;" && ! diff $X/a/init $X/b/init | grep "^[<>]" | grep -v -E "VARIANT=(28|29)"'
# 8. vmlinux.a member list against 27z's (lacks mtk-mcupm-lp.o)
(cd $O && ar t vmlinux.a) > $X/members.txt
ctl "member list check against ctl-27z-vmlinux.a.list" 'test "$(diff $R/ctl-27z-vmlinux.a.list $X/members.txt | grep "^[<>]" | LC_ALL=C sort | tr "\n" " ")" = "> drivers/hwmon/ntc_thermistor.o > drivers/iio/adc/mt6577_auxadc.o "'
# 9. .vmlinux.export.o explanation: one byte flipped in a ksymtab section of a copy must fail objs29.py
sed -n "/^\tcat > \$X\/objs29.py <<'PYO'$/,/^PYO$/p" $R/check23z2.sh | sed '1d;$d' > $X/o.py
test -s $X/o.py || { echo "could not extract objs29.py"; exit 1; }
ARGS="$R/ctl-28-board.dtb $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb $R/ctl-28.config $O/.config $R/initramfs-28.cpio $R/initramfs-29.cpio $R28 $REL 28 29"
python3 -I $X/o.py $R/ctl-28-builtin $O $X/members.txt $ARGS > /dev/null || { echo "objs29.py does not pass on 29 itself"; exit 1; }
mkdir -p $X/ob2 && for m in $(cat $X/members.txt) init/version-timestamp.o; do mkdir -p $X/ob2/$(dirname $m); ln -s $O/$m $X/ob2/$m; done
cp $O/.vmlinux.export.o $X/ob2/.vmlinux.export.o
python3 -I - $X/ob2/.vmlinux.export.o <<'PYMUT'
import struct, sys
p = sys.argv[1]; d = bytearray(open(p, 'rb').read())
shoff, = struct.unpack_from('<Q', d, 0x28); es, num, sx = struct.unpack_from('<HHH', d, 0x3a)
sh = [struct.unpack_from('<IIQQQQIIQQ', d, shoff + i * es) for i in range(num)]; so = sh[sx][4]
t = [s for s in sh if d[so + s[0]:d.index(b'\0', so + s[0])] == b'__ksymtab_strings'][0]
d[t[4] + 0x10] ^= 0x01
open(p, 'wb').write(d)
PYMUT
ctl "objs29.py with one byte flipped in .vmlinux.export.o __ksymtab_strings" 'python3 -I $X/o.py $R/ctl-28-builtin $X/ob2 $X/members.txt $ARGS'
grep -q '^FAIL: objects: .vmlinux.export.o: section __ksymtab_strings differs' $X/out || { echo "  (control 9 failed for another reason: $(tail -1 $X/out))"; bad=$((bad + 1)); }
# 10. vmlinux symbol-name test against 27z's vmlinux (has no mtk_mcupm_lp symbols)
sed -n "/^\tpython3 -I - \$R\/ctl-28-vmlinux \$O\/vmlinux \$R\/ctl-28-builtin\/\$NOF \$O\/\$NOF \$O\/\$NOA \$O\/\$NON <<'PYSY'$/,/^PYSY$/p" $R/check23z2.sh | sed '1d;$d' > $X/sy.py
test -s $X/sy.py || { echo "could not extract PYSY"; exit 1; }
F=drivers/hwmon/pwm-fan.o; A=drivers/iio/adc/mt6577_auxadc.o; N=drivers/hwmon/ntc_thermistor.o
python3 -I $X/sy.py $R/ctl-28-vmlinux $O/vmlinux $R/ctl-28-builtin/$F $O/$F $O/$A $O/$N > /dev/null || { echo "PYSY does not pass on 29 itself"; exit 1; }
ctl "vmlinux symbol test against ctl-27z-vmlinux" 'python3 -I $X/sy.py $R/ctl-27z-vmlinux $O/vmlinux $R/ctl-27z-builtin/$F $O/$F $O/$A $O/$N'
# 11. + 12. modules.builtin / modules.order tests against a copy of 28's with one line removed
mkdir $X/t $X/tp; tar xzf $R/mods/rp4pro-mods-$REL.tar.gz -C $X/t; tar xzf $R/mods/rp4pro-mods-$R28.tar.gz -C $X/tp
sed -i 1d $X/tp/lib/modules/$R28/modules.builtin; sed -i 1d $X/tp/lib/modules/$R28/modules.order
ctl "modules.builtin test against 28's with its first line removed" 'test "$(diff $X/tp/lib/modules/$R28/modules.builtin $X/t/lib/modules/$REL/modules.builtin | grep "^[<>]" | LC_ALL=C sort | tr "\n" " ")" = "> kernel/drivers/hwmon/ntc_thermistor.ko > kernel/drivers/iio/adc/mt6577_auxadc.ko "'
ctl "modules.order test against 28's with its first line removed" 'D=$(diff $X/tp/lib/modules/$R28/modules.order $X/t/lib/modules/$REL/modules.order | grep "^[<>]" | tr "\n" " "); test "$D" = "< kernel/drivers/iio/adc/mt6577_auxadc.ko " || test "$D" = "< drivers/iio/adc/mt6577_auxadc.o "'
# 13. builtin modinfo against 27z's (no mtk_mcupm_lp parameters)
ctl "builtin modinfo check against ctl-27z-modules.builtin.modinfo" 'diff <(tr "\0" "\n" < $R/ctl-27z-modules.builtin.modinfo) <(tr "\0" "\n" < $O/modules.builtin.modinfo) | grep "^[<>]" > $X/bi.txt; ! grep -q "^<" $X/bi.txt && ! (grep "^>" $X/bi.txt | grep -v -E "^> (mt6577_auxadc|ntc_thermistor)\.")'
# 14. per-object FP/SIMD equality: an object with SIMD (aes-neonbs-core.o) against one without (28's pwm-fan.o) must differ
c() { objdump -d $1 | python3 -I -c "
import re, sys
n = 0
for l in sys.stdin:
    m = re.match(r'\s*[0-9a-f]+:\t([0-9a-f]{8}) \t(\S+)', l)
    if not m or m.group(2).startswith('.'): continue
    w = int(m.group(1), 16); op0 = (w >> 25) & 0xf
    if op0 & 0x7 == 0x7 or op0 == 0x2 or (op0 & 0x5 == 0x4 and w >> 26 & 1): n += 1
print(n)"; }
ctl "FP/SIMD equality aes-neonbs-core.o vs ctl-28 pwm-fan.o" 'test "$(c $O/arch/arm64/crypto/aes-neonbs-core.o)" = "$(c $R/ctl-28-builtin/drivers/hwmon/pwm-fan.o)"'
# 15. the pwm1 max test: a disassembly with pwm_fan_write's csel replaced by mov must fail
sed -n "/^\tcat > \$X\/fan29.py <<'PYN'$/,/^PYN$/p" $R/check23z2.sh | sed '1d;$d' > $X/f.py
objdump -dr $O/drivers/hwmon/pwm-fan.o | awk '/<pwm_fan_write>:$/{f=1} /^$/{f=0} {if (f) sub(/\tcsel\t/, "\tmov\t"); print}' > $X/nocsel.txt
ctl "new-code test with pwm_fan_write's csel replaced by mov" 'python3 -I $X/f.py $O/drivers/hwmon/pwm-fan.o $O/modules.builtin.modinfo $O/vmlinux $O/arch/arm64/boot/Image $X/nocsel.txt | grep -qx "PRESENT 7 OF 7"'
echo "controls29: $n controls, $((n - bad)) failed as they should, $bad broken"
test $bad = 0
