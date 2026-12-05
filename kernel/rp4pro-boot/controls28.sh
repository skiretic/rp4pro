#!/bin/bash
# controls28.sh (in the VM, after run28.sh): the new 28 tests of check23z2.sh that carry no failing control inside the
# check, each run once on an input that must FAIL it.  Prints "CONTROL OK" per test when it fails as it should.
R=/Volumes/rp4build/out-rp4pro; K=/Volumes/rp4build/wt-boot23z; O=$R/obj-23z
cd $R; X=$(mktemp -d); trap 'rm -rf $X' EXIT
n=0; bad=0
ctl() { n=$((n + 1)); if eval "$2" > $X/out 2>&1; then echo "CONTROL BROKEN: $1 passed: $(head -c 300 $X/out)"; bad=$((bad + 1)); else echo "CONTROL OK: $1 fails"; fi; }
# 1. Kconfig: one new bool symbol, vs a base that already has it (HEAD~1 = after the driver commit): no added config line
ctl "Kconfig check with base HEAD~1" 'test "$(git -C $K diff HEAD~1 HEAD -- drivers/soc/mediatek/Kconfig | grep "^+[^+]" | grep -c "^+config ")" = 1'
# 2. Makefile check with base HEAD~1
ctl "Makefile check with base HEAD~1" 'test "$(git -C $K diff HEAD~1 HEAD -- drivers/soc/mediatek/Makefile | grep "^+[^+]")" = "+obj-\$(CONFIG_MTK_MCUPM_LP) += mtk-mcupm-lp.o"'
# 3. fragment check against 27's fragment
ctl "fragment check against rp4pro_27.config" 'test "$(git -C $K show rp4pro-boot27:arch/arm64/configs/rp4pro_27.config | grep "^CONFIG_" | sed "s/rp4pro=firstboot27z /rp4pro=firstboot28 /"; echo CONFIG_MTK_MCUPM_LP=y)" = "$(git -C $K show HEAD:arch/arm64/configs/rp4pro_28.config | grep "^CONFIG_")"'
# 4. exported series: patch 0001 against commit 2
ctl "patch-id check with the patches swapped" 'test "$(git -C $K show HEAD | git patch-id --stable | cut -d" " -f1)" = "$(git patch-id --stable < $(ls /Volumes/external2/rp4pro/kernel/rp4pro-boot/patches-run23/28/0001-*.patch) | cut -d" " -f1)"'
# 5. cmdline vs image 27's kernel
CL=$(strings $O/arch/arm64/boot/Image | grep "rp4pro=firstboot28 " | head -1)
ctl "cmdline check against Image-27.gz" 'test "$(echo "$CL" | sed "s/rp4pro=firstboot28 /rp4pro=firstboot27z /")" = "$(gzip -dc $R/Image-27.gz | strings | grep "rp4pro=firstboot27 " | head -1)"'
# 6. cpio vs image 27's cpio
mkdir $X/a $X/b; (cd $X/a && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-27.cpio); (cd $X/b && cpio -id --quiet --nonmatching 'dev/*' < $R/initramfs-28.cpio)
ctl "cpio check against initramfs-27.cpio" 'test "$(diff -rq $X/a $X/b | tr "\n" ";")" = "Files $X/a/init and $X/b/init differ;" && ! diff $X/a/init $X/b/init | grep "^[<>]" | grep -v -E "VARIANT=(27z|28)"'
# 7. builtin modinfo against 27's (no sleep parameters)
ctl "builtin modinfo check against ctl-27-modules.builtin.modinfo" 'diff <(tr "\0" "\n" < $R/ctl-27-modules.builtin.modinfo) <(tr "\0" "\n" < $O/modules.builtin.modinfo) | grep "^[<>]" > $X/bi.txt; ! grep -q "^<" $X/bi.txt && test "$(grep "^>" $X/bi.txt | sed "s/^> //" | cut -d: -f1 | LC_ALL=C sort | tr "\n" " ")" = "mtk_mcupm_lp.parm=deep_idle mtk_mcupm_lp.parm=handshake mtk_mcupm_lp.parmtype=deep_idle mtk_mcupm_lp.parmtype=handshake "'
# 8. vmlinux symbol-name test against 27's vmlinux (lacks the sleep symbols)
sed -n "/^\tpython3 -I - \$R\/ctl-27z-vmlinux \$O\/vmlinux <<'PYSY'$/,/^PYSY$/p" $R/check23z2.sh | sed '1d;$d' > $X/sy.py
test -s $X/sy.py || { echo "could not extract PYSY"; exit 1; }
python3 -I $X/sy.py $R/ctl-27z-vmlinux $O/vmlinux > /dev/null || { echo "PYSY does not pass on 28 itself"; exit 1; }
ctl "vmlinux symbol test against ctl-27-vmlinux" 'python3 -I $X/sy.py $R/ctl-27-vmlinux $O/vmlinux'
# 9. vmlinux .data / .bss test on the 27z kernel
sed -n "/^\tpython3 -I - \$O\/vmlinux <<'PYD'$/,/^PYD$/p" $R/check23z2.sh | sed '1d;$d' > $X/d.py
test -s $X/d.py && python3 -I $X/d.py $O/vmlinux > /dev/null || { echo "PYD extraction / self-test failed"; exit 1; }
ctl "vmlinux handshake/deep_idle/mbox3 test on ctl-27z-vmlinux" 'python3 -I $X/d.py $R/ctl-27z-vmlinux'
# 10. per-object FP/SIMD equality: an object with SIMD (aes-neonbs-core.o) against one without (sys.o) must differ
c() { objdump -d $1 | python3 -I -c "
import re, sys
n = 0
for l in sys.stdin:
    m = re.match(r'\s*[0-9a-f]+:\t([0-9a-f]{8}) \t(\S+)', l)
    if not m or m.group(2).startswith('.'): continue
    w = int(m.group(1), 16); op0 = (w >> 25) & 0xf
    if op0 & 0x7 == 0x7 or op0 == 0x2 or (op0 & 0x5 == 0x4 and w >> 26 & 1): n += 1
print(n)"; }
ctl "FP/SIMD equality aes-neonbs-core.o vs ctl-27z sys.o" 'test "$(c $O/arch/arm64/crypto/aes-neonbs-core.o)" = "$(c $R/ctl-27z-builtin/kernel/sys.o)"'
# 11. store-order parser: a disassembly where the AP_READY write comes first (moved before ARMPLL) must fail; done in the check by the
#     offset swap; here a second variant: drop the TASK_STA compare (cmp w1, #0x1 -> cmp w1, #0x2)
sed -n "/^\tcat > \$X\/mcupm28.py <<'PYN'$/,/^PYN$/p" $R/check23z2.sh | sed '1d;$d' > $X/n.py
objdump -dr $O/drivers/soc/mediatek/mtk-mcupm-lp.o | sed 's/cmp	w1, #0x1$/cmp	w1, #0x2/' > $X/nocmp.txt
ctl "store-order test with the TASK_STA == 1 compare changed to 2" 'python3 -I $X/n.py $O/drivers/soc/mediatek/mtk-mcupm-lp.o $O/modules.builtin.modinfo $O/vmlinux $O/arch/arm64/boot/Image $X/nocmp.txt | grep -qx "PRESENT 9 OF 9"'
echo "controls28: $n controls, $((n - bad)) failed as they should, $bad broken"
test $bad = 0
