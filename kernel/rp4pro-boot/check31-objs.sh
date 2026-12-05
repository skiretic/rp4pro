# check31-objs.sh: objects of 31 vs the 30s build (ctl-30s-*), the two cpufreq objects vs 28a's (ctl-28a-cpufreq/), FP/SIMD,
# symbols, new code, modules vs image 30's tarball, the 30s baseline vs image 30 (obj-chg, read only), host unit tests (sourced
# by check31-block.sh).  Built from check28a-objs.sh / check30-block.sh (neither edited).
CLA='rp4pro=firstboot30 mediatek_cpufreq_mcupm.mode=1 '; CLB='rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 '
(cd $O && ar t vmlinux.a) > $X/members.txt
test "$(grep -v -x -F $NEO $X/members.txt)" = "$(cat $R/ctl-30s-vmlinux.a.list)" && test "$(grep -c -x -F $NEO $X/members.txt)" = 1 \
	|| { echo "FAIL: vmlinux.a members are not 30s's + $NEO: $(diff $R/ctl-30s-vmlinux.a.list $X/members.txt | grep '^[<>]' | head -5)"; exit 1; }
cmp -s $R/ctl-30s-vmlinux.a.list $X/members.txt && { echo "FAIL: control: 30s's list equals 31's"; exit 1; }
echo "vmlinux.a: $(wc -l < $X/members.txt) members = 30s's $(wc -l < $R/ctl-30s-vmlinux.a.list) + $NEO"
# objs31.py = check28a-objs.sh's objs28a.py with: the new EEM object not in the base (skipped in the byte compare), only the
# driver object required to differ
awk '$0 == "cat > $X/objs28a.py <<\047PYO\047" {f=1; next} f && $0 == "PYO" {exit} f' $R/check28a-objs.sh > $X/objs28a.py
grep -q "^for m in mem + \['init/version-timestamp.o', '.vmlinux.export.o'\]:$" $X/objs28a.py && grep -q '^REQ = PAY | {MCO, NEWO}$' $X/objs28a.py \
	&& grep -q "^ *% (len(mem), len(mem) + 2 - len(diff), len(diff)))$" $X/objs28a.py || { echo "FAIL: objs28a.py source not found in check28a-objs.sh"; exit 1; }
sed -e "s/^for m in mem + \['init\/version-timestamp.o', '.vmlinux.export.o'\]:$/for m in [x for x in mem if x != NEWO] + ['init\/version-timestamp.o', '.vmlinux.export.o']:/" \
    -e 's/^REQ = PAY | {MCO, NEWO}$/REQ = PAY | {MCO}/' \
    -e "s/^\( *\)% (len(mem), len(mem) + 2 - len(diff), len(diff)))$/\1% (len(mem) - 1, len(mem) + 1 - len(diff), len(diff)))/" \
    -e "s/byte-identical to the 28e build/byte-identical to the 30s build/" -e "s/(the two payload ones and %s required)/(the payload ones and %s required)/" \
    -e "s/^expl.append('%s (the apply step of commit 1: opp_tbl, mcupm_eem_apply, debugfs eem_table; see the function test)' % MCO)$/expl.append('%s (the 28e hook + the 28a apply step + the 31 bound: see the function test against 28a)' % MCO)/" \
    -e "s/^expl.append('%s (mcupm_eem_effective \/ eem_apply_refusal and the report line of commit 1; symbol whitelist above)' % NEWO)$/expl.append('%s (NEW: the EEM object, not in 30; see the function test against 28a and the symbol whitelist)' % NEWO)/" \
    $X/objs28a.py > $X/objs31.py
grep -q "^REQ = PAY | {MCO}$" $X/objs31.py && grep -q "(len(mem) - 1, len(mem) + 1 - len(diff)" $X/objs31.py && grep -q "if x != NEWO\]" $X/objs31.py && grep -q "NEW: the EEM object" $X/objs31.py && grep -q "the 31 bound" $X/objs31.py \
	|| { echo "FAIL: objs31.py derivation"; exit 1; }
python3 -I $X/objs31.py $R/ctl-30s-builtin $O $X/members.txt $R/ctl-30s.config $O/.config $R/initramfs-30.cpio $R/initramfs-31.cpio \
	$(cat rel-30s.txt) $REL "$CLA" "$CLB" > $X/objs31.txt || { cat $X/objs31.txt; exit 1; }
grep -v '^DIFFERS ' $X/objs31.txt
grep '^DIFFERS ' $X/objs31.txt | cut -d' ' -f2 > $X/differ.txt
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
python3 -I $X/objs31.py $R/ctl-30s-builtin $X/ob2 $X/members.txt $R/ctl-30s.config $O/.config $R/initramfs-30.cpio $R/initramfs-31.cpio \
	$(cat rel-30s.txt) $REL "$CLA" "$CLB" > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs31.py $R/ctl-30s-builtin $O $X/members.txt $R/ctl-30s.config $O/.config $R/initramfs-30.cpio $R/initramfs-31.cpio \
	$(cat rel-30s.txt) $REL "$CLA" "rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 " > $X/objcl.txt 2>&1 && { echo "FAIL: control: the member test passes with eem=1 named as the new cmdline"; exit 1; }
echo "  control: the same member test told the new cmdline carries eem=1 fails ($(tail -1 $X/objcl.txt | head -c 160))"
for f in drivers/soc/mediatek/mtk-mcupm-lp.o drivers/cpuidle/cpuidle-psci.o drivers/cpuidle/dt_idle_states.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o \
	drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o arch/arm64/kernel/chopin-dtb.o drivers/soc/mediatek/mtk-svs.o \
	drivers/thermal/mediatek/lvts_thermal.o drivers/thermal/thermal_core.o drivers/power/supply/rp4pro-sgm41513.o drivers/hwmon/pwm-fan.o drivers/iio/adc/mt6577_auxadc.o \
	drivers/hwmon/ntc_thermistor.o drivers/i2c/busses/i2c-mt65xx.o .vmlinux.export.o; do
	test -e $R/ctl-30s-builtin/$f || { echo "FAIL: $f not a 30s member"; exit 1; }
	cmp $O/$f $R/ctl-30s-builtin/$f || { echo "FAIL: $f differs from 30s's"; exit 1; }
done
echo "unchanged and byte-identical to 30s's: mtk-mcupm-lp.o, cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o (display), chopin-dtb.o (board dtb), mtk-svs.o, lvts_thermal.o, thermal_core.o, rp4pro-sgm41513.o (SGM kept off), pwm-fan.o, mt6577_auxadc.o, ntc_thermistor.o (fan / board NTC), i2c-mt65xx.o, .vmlinux.export.o"
# --- the two cpufreq objects vs image 28a's (per function, normalized as check28e-block.sh fdis.py)
sed -n "/^cat > \$X\/fdis.py <<'PYF'$/,/^PYF$/p" $R/check28e-block.sh | sed '1d;$d' | sed '/^a, b = funcs(sys.argv\[1\]/,$d' > $X/fd31.py
grep -q '^def funcs(p, alt=None):$' $X/fd31.py || { echo "FAIL: fdis.py source not found in check28e-block.sh"; exit 1; }
cat $R/check31-fd.py >> $X/fd31.py
python3 -I $X/fd31.py drv $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm.o $O/$MCO || exit 1
python3 -I $X/fd31.py eem $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm-eem.o $O/$NEO || exit 1
objdump -dr --no-show-raw-insn $O/$MCO > $X/fd0.txt
awk '/<mcupm_ipi>:$/{f=1} {if (f && !d && /\tstr\t/) {sub(/\tstr\t/, "\tstrb\t"); d=1}; print}' $X/fd0.txt > $X/fmut1.txt
cmp -s $X/fd0.txt $X/fmut1.txt && { echo "FAIL: function control 1: the edit changed nothing"; exit 1; }
python3 -I $X/fd31.py drv $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm.o $O/$MCO $X/fmut1.txt > $X/fdc1.txt 2>&1 && { echo "FAIL: control: the driver function test passes with one store changed in mcupm_ipi"; exit 1; }
echo "  control: the same driver function test with one store changed in mcupm_ipi fails ($(tail -1 $X/fdc1.txt | head -c 160))"
python3 -I $X/fd31.py drv $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm.o $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm.o > $X/fdc2.txt 2>&1 && { echo "FAIL: control: the driver function test passes on 28a's object itself"; exit 1; }
echo "  control: the same driver function test with 28a's object as the new one fails ($(tail -1 $X/fdc2.txt | head -c 160))"
objdump -dr --no-show-raw-insn $O/$NEO > $X/fe0.txt
awk '/<mcupm_eem_run>:$/{f=1} {if (f && !d && /\tadd\tw1, w4, #0x20$/) {sub(/#0x20$/, "#0x10"); d=1}; print}' $X/fe0.txt > $X/femut.txt
cmp -s $X/fe0.txt $X/femut.txt && { echo "FAIL: function control 3: the edit changed nothing"; exit 1; }
python3 -I $X/fd31.py eem $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm-eem.o $O/$NEO $X/femut.txt > $X/fdc3.txt 2>&1 && { echo "FAIL: control: the EEM function test passes with the clamp's bound back at 16 steps"; exit 1; }
echo "  control: the same EEM function test with 'add w1, w4, #0x20' -> #0x10 in mcupm_eem_run (the inlined clamp) fails ($(tail -1 $X/fdc3.txt | head -c 160))"
# no store into the EEM flag words: no str* with an immediate offset 0x300..0x30c in the driver object
if objdump -d --no-show-raw-insn $O/$MCO | grep -E -q $'\tstr[bh]?\t[wx][0-9]+, \\[x[0-9]+, #0x30[048c]\\]'; then echo "FAIL: a store at +0x300..0x30c in the driver object"; exit 1; fi
printf '\tstr\tw1, [x0, #0x300]\n' | grep -E -q $'\tstr[bh]?\t[wx][0-9]+, \\[x[0-9]+, #0x30[048c]\\]' || { echo "FAIL: store pattern control"; exit 1; }
echo "driver.o: no store instruction with offset #0x300/#0x304/#0x308/#0x30c (the EEM flags are only read, for debugfs); control: the pattern matches 'str w1, [x0, #0x300]'"
# --- the EEM object still has no way to the CSRAM, the driver tables or the firmware: undefined-symbol whitelist (28a's list)
awk '$0 == "cat > $X/wl28a.py <<\047PYW\047" {f=1; next} f && $0 == "PYW" {exit} f' $R/check28a-objs.sh | sed "s/all on 28e's whitelist/all on 28e's \/ 28a's whitelist/" > $X/wl31.py
grep -q '^ALLOW = set' $X/wl31.py || { echo "FAIL: wl28a.py source not found"; exit 1; }
python3 -I $X/wl31.py $O/$NEO || exit 1
python3 -I $X/wl31.py $O/$MCO > $X/wlc.txt 2>&1 && { echo "FAIL: control: the whitelist passes on the driver object"; exit 1; }
echo "  control: the same whitelist on the driver object fails ($(head -c 140 $X/wlc.txt))"
# --- FP/SIMD: -mgeneral-regs-only on both cpufreq objects; 0 FP/SIMD instructions; every changed object = 30s's count; simdscan;
# positive controls in the same run
for m in $NEO $MCO; do
	grep -q -- '-mgeneral-regs-only' $O/$(dirname $m)/.$(basename $m).cmd || { echo "FAIL: $m built without -mgeneral-regs-only"; exit 1; }
done
grep -q -- '-mgeneral-regs-only' $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/.mtk_drm_crtc.o.cmd && { echo "FAIL: control: image 23's pre-fix mtk_drm_crtc.o cmd has the flag"; exit 1; }
echo "-mgeneral-regs-only in the compile commands of $NEO and $MCO (control: image 23's pre-fix mtk_drm_crtc.o command lacks it)"
NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: positive controls $NCT / $NS23"; exit 1; }
for m in $NEO $MCO; do
	n=$(simd_count $O/$m); test "$n" = 0 || { echo "FAIL: $m FP/SIMD $n"; exit 1; }
	echo "$m: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$m | grep -c -E '^ +[0-9a-f]+:') instructions)"
done
: > $X/simdlist.txt; echo $O/$NEO >> $X/simdlist.txt
for m in $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || { echo "  $m: no code"; continue; }
	echo $O/$m >> $X/simdlist.txt
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-30s-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 30s's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 30s's $b (encodings)"
done
b=$(simd_count $R/ctl-30s-builtin/drivers/hwmon/pwm-fan.o)
test "$NCT" = "$b" && { echo "FAIL: control: the equality test passes for aes-neonbs-core.o vs pwm-fan.o"; exit 1; }
echo "  control: the same equality test on aes-neonbs-core.o ($NCT) vs 30s's pwm-fan.o ($b) fails; positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed / new object: $BAD"; exit 1; }
# --- vmlinux symbols: 30s's + names defined by the EEM object and the driver object (and linker veneers); gone only driver statics
cat > $X/sym31.py <<'PYSY'
import re, subprocess, sys
def names(p):
    out = set()
    if p == '-':
        return out
    for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n'):
        f = l.split()
        if len(f) == 3:
            out.add(f[2])
    return out
a, b = names(sys.argv[1]), names(sys.argv[2])
newobj = names(sys.argv[3]) | names(sys.argv[4])
olddrv = names(sys.argv[5])
ven = r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$'
gone = sorted(x for x in a - b if x not in olddrv and not re.match(ven, x) and not x.startswith('__UNIQUE_ID_'))
new = sorted(x for x in b - a if x not in newobj and not re.match(ven, x) and not x.startswith('__UNIQUE_ID_'))
if gone or new or not {'mcupm_eem_effective', 'mcupm_eem_run', 'mcupm_eem_show'} <= b - a:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (gone[:8], new[:8]))
print('vmlinux symbol names: 30s\'s kept except %d driver-object names; %d new, each defined in the EEM object or the driver object (or a linker veneer)' % (len(a - b), len(b - a)))
PYSY
python3 -I $X/sym31.py $R/ctl-30s-vmlinux $O/vmlinux $O/$NEO $O/$MCO $R/ctl-30s-builtin/$MCO || exit 1
python3 -I $X/sym31.py $R/ctl-30s-vmlinux $O/vmlinux - - $R/ctl-30s-builtin/$MCO > $X/symc.txt 2>&1 && { echo "FAIL: control: the symbol test passes without the new objects' names"; exit 1; }
echo "  control: the same symbol test without the two objects' names fails ($(cut -c1-100 $X/symc.txt))"
# --- the new code is in this build, and not in the 30s build; the 28a rule strings are gone (and present in 28a's objects)
cat > $X/new31.py <<'PYN'
import re, subprocess, sys
# new31.py <eem.o|-> <driver.o> <builtin.modinfo> <vmlinux> <Image> [<objdump -dr text of driver.o to use instead>]
eo, do, mi, vm, im = sys.argv[1:6]
alt = sys.argv[6] if len(sys.argv) > 6 else None
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def strs(p):
    return run('strings', '-a', p).split('\n') if p != '-' else []
se, sd, sv, si = strs(eo), strs(do), strs(vm), strs(im)
mod = open(mi, 'rb').read().split(b'\0')
LE = ['an effective voltage more than 200 mV under nominal', 'eem: INFO %s', 'byte at/past LIMITVALS VMIN/VMAX (not a bound, no effect on apply)',
      'result passes every check (eem=2): offered to the driver', 'raw+guard %u uV is more than %u uV under nominal %u uV']
LD = ['APPLIED: calibrated table (4 domains, largest drop %d uV) handed to MCUPM at INIT_PTBL', 'REFUSED (%s): nominal FY_26G26G table',
      'eem_table', 'eem update flags +0x300 (never written by this driver): %u %u %u %u', 'the driver\'s check of the calibrated table failed']
items = [('eem object: 31 / apply strings', all(any(s in x for x in se) for s in LE)),
         ('driver object: apply / debugfs strings', all(any(s in x for x in sd) for s in LD)),
         ('vmlinux: both sets', all(any(s in x for x in sv) for s in LE + LD)),
         ('Image: both sets', all(any(s in x for x in si) for s in LE + LD)),
         ('vmlinux / Image: no 28a rule strings ("more than 100 mV under nominal", "at a LIMITVALS bound")',
          bool(sv) and not any('more than 100 mV under nominal' in x or 'at a LIMITVALS bound' in x for x in sv + si) and any('mcupm_eem' in x or 'eem: ' in x for x in sv)),
         ('builtin modinfo: eem parameter "2 compute and apply ..." (int)', any(x.startswith(b'mediatek_cpufreq_mcupm.parm=eem:') and b'2 compute and apply at DVFS start' in x for x in mod)
          and b'mediatek_cpufreq_mcupm.parmtype=eem:int' in mod)]
dis = open(alt).read() if alt else run('objdump', '-dr', do)
funcs, cur = {}, None
for l in dis.split('\n'):
    m = re.match(r'^[0-9a-f]+ <([^>]+)>:$', l)
    if m:
        cur = m.group(1); funcs[cur] = []; continue
    if cur and l.strip():
        funcs[cur].append(l)
calls = lambda f, t: any(re.search(r'R_AARCH64_CALL26\s+%s$' % re.escape(t), l) or re.search(r'\tbl\s+[0-9a-f]+ <%s>' % re.escape(t), l) for l in funcs.get(f, []))
items.append(('driver.o: probe calls mcupm_eem_run and (directly or through mcupm_eem_apply) mcupm_eem_effective',
              calls('mcupm_cpufreq_probe', 'mcupm_eem_run') and (calls('mcupm_cpufreq_probe', 'mcupm_eem_effective') or (calls('mcupm_cpufreq_probe', 'mcupm_eem_apply') and calls('mcupm_eem_apply', 'mcupm_eem_effective')))))
nm = run('nm', vm)
items.append(('vmlinux: mcupm_eem_run, mcupm_eem_effective, mcupm_eem_show defined (T)', all(re.search(r' T %s\n' % n, nm) for n in ('mcupm_eem_run', 'mcupm_eem_effective', 'mcupm_eem_show'))))
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYN
python3 -I $X/new31.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n31.txt
python3 -I $X/new31.py - $R/ctl-30s-builtin/$MCO $R/ctl-30s-modules.builtin.modinfo $R/ctl-30s-vmlinux $R/ctl-30s-Image > $X/n30s.txt
objdump -dr $O/$MCO | sed 's/mcupm_eem_effective/mcupm_eem_nop/g' > $X/nocall.txt
cmp -s <(objdump -dr $O/$MCO) $X/nocall.txt && { echo "FAIL: call control: the edit changed nothing"; exit 1; }
python3 -I $X/new31.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image $X/nocall.txt > $X/nnocall.txt
python3 -I $X/new31.py $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm-eem.o $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm.o $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n28a.txt
echo "new code in this build (31):"; cat $X/n31.txt
echo "the same test on the 30s build's files (ctl-30s-*; negative control, must find none):"; cat $X/n30s.txt
grep -qx 'PRESENT 8 OF 8' $X/n31.txt || { echo "FAIL: new code missing from the 31 build"; exit 1; }
grep -qx 'PRESENT 0 OF 8' $X/n30s.txt || { echo "FAIL: control: the 30s build has items of the new code"; exit 1; }
grep -q '^  ABSENT  driver.o: probe' $X/nnocall.txt && grep -qx 'PRESENT 7 OF 8' $X/nnocall.txt \
	&& echo "  control: the call test on a disassembly with the call to mcupm_eem_effective renamed (relocation and bl) fails" || { cat $X/nnocall.txt; echo "FAIL: call control did not fail"; exit 1; }
grep -q '^  ABSENT  eem object: 31 / apply strings' $X/n28a.txt && echo "  control: the string test on 28a's EEM object fails (it still has the 100 mV / LIMITVALS-bound texts, not the 31 ones)" || { cat $X/n28a.txt; echo "FAIL: 28a string control"; exit 1; }
strings -a $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm-eem.o | grep -q 'at a LIMITVALS bound' && strings -a $R/ctl-28a-cpufreq/mediatek-cpufreq-mcupm-eem.o | grep -q 'more than 100 mV under nominal' \
	|| { echo "FAIL: control: 28a's EEM object lacks the 28a rule strings (the absence test cannot see them)"; exit 1; }
echo "  control: 28a's EEM object does carry 'at a LIMITVALS bound' and 'more than 100 mV under nominal' (the absence test can see them)"
# --- modules: identical to image 30's tarball except .modinfo release and the build-id; builtin lists = 30's (+ the eem lines)
mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$R30.tar.gz -C $X/tp
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$R30#REL#" | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list differs from 30's"; exit 1; }
awk '$0 == "\tcat > $X/mods29.py <<\047PYMOD\047" {f=1; next} f && $0 == "PYMOD" {exit} f' $0 | sed "s/28\\\\'s/base\\\\'s/g; s/from 28'/from base'/" > $X/mods31.py
grep -q "^new, old, rn, ro = sys.argv\[1:5\]$" $X/mods31.py || { echo "FAIL: mods29.py source not found"; exit 1; }
python3 -I $X/mods31.py $X/t $X/tp $REL $R30 | sed "s/image base's module/image 30's module (mods\/rp4pro-mods-$R30.tar.gz, e7fef9c1)/; s/as base's tarball/as image 30's tarball/" || exit 1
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
python3 -I $X/mods31.py $X/tm $X/tp $REL $R30 > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
for f in modules.dep modules.alias modules.symbols modules.softdep modules.order modules.builtin; do
	test -e $X/t/lib/modules/$REL/$f || continue
	cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R30/$f || { echo "FAIL: $f differs from 30's"; exit 1; }
done
D=$(diff <(tr '\0' '\n' < $R/ctl-30s-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' | tr '\n' '|')
test "$D" = "> mediatek_cpufreq_mcupm.parm=eem:SVS/EEM: 0 nominal, not run (default), 1 compute and log, 2 compute and apply at DVFS start if every check passes|> mediatek_cpufreq_mcupm.parmtype=eem:int|" \
	|| { echo "FAIL: builtin modinfo vs 30s: $D"; exit 1; }
echo "modules.dep / alias / symbols / softdep / order / builtin = 30's; modules.builtin.modinfo = 30s's + the eem parameter (description, int)"
# --- the 30s baseline against image 30 itself (obj-chg, read only): built-in objects equal once the debug info (tree / obj paths)
# is stripped, except the vDSO wrapper and the build timestamp; 31's modules equal image 30's tarball's (above)
awk '$0 == "cat > $X/base28.py <<\047PYB\047" {f=1; next} f && $0 == "PYB" {exit} f' $R/check28e-objs.sh | sed "s/28s vs 28/30s vs 30/; s/the 28s build/the 30s build/; s/image 28/image 30/g; s/ctl-28-builtin/obj-chg/" > $X/base30.py
grep -q "^if sorted(lst) != \['arch/arm64/kernel/vdso-wrap.o', 'init/version-timestamp.o'\]:$" $X/base30.py || { echo "FAIL: base28.py source not found in check28e-objs.sh"; exit 1; }
python3 -I $X/base30.py $R/ctl-30s-builtin $OC $R/ctl-30s-vmlinux.a.list || exit 1
mkdir -p $X/ob4 && for m in $(cat $R/ctl-30s-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob4/$(dirname $m); ln -s $R/ctl-30s-builtin/$m $X/ob4/$m; done
rm $X/ob4/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob4/kernel/sys.o
python3 -I $X/base30.py $X/ob4 $OC $R/ctl-30s-vmlinux.a.list > $X/basec.txt 2>&1 && { echo "FAIL: control: the baseline test passes with a changed kernel/sys.o"; exit 1; }
echo "  control: the same baseline test with a changed kernel/sys.o fails ($(tail -1 $X/basec.txt | head -c 120))"
# --- host unit tests from this tree's source: apply-ut31 (28e's captured raw values must be ACCEPTED; FALLBACK, INIT02 failure,
# rising, above nominal, below floor, > 200 mV under refused) and eem-ut31 (the 28e computation with the 200 mV bound); each with
# controls that must fail
UT=$P/kernel/rp4pro-boot/eem-ut; RAW=$P/research/captures/run28e/raw-boot1.txt
cmp -s $RAW $P/research/captures/run28e/raw-boot2.txt && cmp -s $RAW $P/research/captures/run28e/raw-boot3-cold.txt || { echo "FAIL: the three 28e raw captures differ"; exit 1; }
sh $UT/apply-ut31.sh $K/$FE $K/$FD $RAW > $X/aut.txt 2>&1 || { cat $X/aut.txt; echo "FAIL: apply-ut31"; exit 1; }
tail -1 $X/aut.txt | grep -qx 'APPLY-UT31 PASS' || { cat $X/aut.txt; echo "FAIL: apply-ut31 result line"; exit 1; }
echo "host test apply-ut31.sh (28e boot-1 raw codes = boot 2 = cold boot 3): $(grep -c -- '-> pass' $X/aut.txt) cases pass, 0 FAIL, $(tail -1 $X/aut.txt):"
sed 's/^/  /' $X/aut.txt | grep -v -- '-> pass$'
mutut() {	# mutut <name> <sed expr> <file: E|D>
	local src=$K/$FE drv=$K/$FD
	if [ $3 = E ]; then sed "$2" $K/$FE > $X/m-$1.c; src=$X/m-$1.c; cmp -s $src $K/$FE && { echo "FAIL: mutant $1 changed nothing"; exit 1; }
	else sed "$2" $K/$FD > $X/m-$1.c; drv=$X/m-$1.c; cmp -s $drv $K/$FD && { echo "FAIL: mutant $1 changed nothing"; exit 1; }; fi
	sh $UT/apply-ut31.sh $src $drv $RAW > $X/m-$1.txt 2>&1 && { echo "FAIL: control: apply-ut31 passes with mutant $1"; exit 1; }
	echo "  control: apply-ut31 fails with mutant $1 ($(grep -c -- '-> FAIL$' $X/m-$1.txt) FAIL cases, first: $(awk '/-> FAIL$/{print (/^    -> FAIL$/ ? p : $0); exit} {p=$0}' $X/m-$1.txt | sed 's/  */ /g' | cut -c1-90))"
}
mutut eem100mV 's/^#define MAX_DROP_STEPS\t\t32/#define MAX_DROP_STEPS\t\t16/' E
mutut drv100mV 's/^#define EEM_MAX_DROP_STEPS\t32/#define EEM_MAX_DROP_STEPS\t16/' D
mutut drvNoBound 's/v\[k\] + EEM_MAX_DROP_STEPS < nom ||/0 ||/' D
mutut noWarnBlock 's/if (E.nnotes)/if (0 \&\& E.nnotes)/' E
mutut noFloor 's/if (dm->eff\[i\] < FLOOR_STEPS)$/if (0)/' E
mutut rising 's/if (i \&\& dm->eff\[i\] > dm->eff\[i - 1\])$/if (0)/' E
sh $UT/apply-ut.sh $K/$FE $K/$FD > $X/aut28a.txt 2>&1 && { echo "FAIL: control: 28a's apply-ut (100 mV rule) passes on 31's source"; exit 1; }
echo "  control: 28a's apply-ut.sh (which expects the 100 mV rule) fails on 31's source ($(grep -c -- 'FAIL$' $X/aut28a.txt) FAIL lines)"
sh $UT/eem-ut31.sh $K/$FE $K/$FD > $X/eut.txt 2>&1 && tail -1 $X/eut.txt | grep -qx 'UT PASS' \
	&& echo "host test eem-ut31.sh (28e computation: segments, interpolation, clamp with the 200 mV bound) on 31's source: UT PASS" || { cat $X/eut.txt; echo "FAIL: eem-ut31"; exit 1; }
sh $UT/eem-ut31.sh $X/a28-mediatek-cpufreq-mcupm-eem.c $K/$FD > $X/eutc.txt 2>&1 && { echo "FAIL: control: eem-ut31 passes on 28a's EEM source"; exit 1; }
echo "  control: eem-ut31.sh on 28a's EEM source (100 mV rule) fails ($(grep '^T2b' $X/eutc.txt))"
