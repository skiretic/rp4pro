# check28a-objs.sh: driver / EEM objects, built-in objects, vmlinux symbols, modules of 28a vs the 28e build (ctl-28e-*),
# FP/SIMD, host unit tests (sourced by check28a-block.sh).  Built from check28e-objs.sh (not edited) with the base 28s -> 28e.
CLA='rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 '; CLB='rp4pro=firstboot28a mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 '
(cd $O && ar t vmlinux.a) > $X/members.txt
cmp $R/ctl-28e-vmlinux.a.list $X/members.txt && echo "vmlinux.a: $(wc -l < $X/members.txt) members = 28e's (no object added or removed)" || { echo "FAIL: vmlinux.a members differ from 28e's"; exit 1; }
cat > $X/objs28a.py <<'PYO'
import gzip, re, struct, subprocess, sys
# objs28a.py <ctl builtin dir> <obj dir> <member list> <ctl config> <config> <ctl cpio> <cpio> <rel a> <rel b> <cmdline a> <cmdline b>
CA, OB, LIST, CFA, CFB, IA, IB, RA, RB, CLA, CLB = sys.argv[1:12]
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
        out[n] = dict(type=s[1], flags=s[2], data=d[s[4]:s[4] + s[5]] if s[1] != 8 else b'', size=s[5], info=s[7])
    return out
def syms(e):
    st, ss = e['.symtab']['data'], e['.strtab']['data']
    return [(ss[nm:ss.index(b'\0', nm)].decode(), info, oth, shn, val, size) for nm, info, oth, shn, val, size in
            (struct.unpack_from('<IBBHQQ', st, i) for i in range(0, len(st), 24))]
mem = open(LIST).read().split()
NEWO, MCO = 'drivers/cpufreq/mediatek-cpufreq-mcupm-eem.o', 'drivers/cpufreq/mediatek-cpufreq-mcupm.o'
diff = []
for m in mem + ['init/version-timestamp.o', '.vmlinux.export.o']:
    if open(CA + '/' + m, 'rb').read() != open(OB + '/' + m, 'rb').read():
        diff.append(m)
PAY = {'usr/initramfs_data.o', 'kernel/configs.o'}
STR = {'init/version.o', 'init/version-timestamp.o', 'kernel/sys.o', 'kernel/module/main.o', 'drivers/base/firmware_loader/main.o',
       'drivers/of/fdt.o', 'arch/arm64/kernel/pi/idreg-override.pi.o'}
REQ = PAY | {MCO, NEWO}
if not set(diff) <= REQ | STR or not REQ <= set(diff):
    fail('differing members %r, allowed %r (the two payload ones and %s required)' % (sorted(diff), sorted(REQ | STR), MCO))
print('objects: %d members + version-timestamp.o + .vmlinux.export.o: %d byte-identical to the 28e build\'s (same tree and obj dir, debug info included), %d differ'
      % (len(mem), len(mem) + 2 - len(diff), len(diff)))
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
payload('usr/initramfs_data.o', ['.init.ramfs', '.init.ramfs.info'], chk_cpio, '__irf_end')
def chk_cfg(e, i):
    r = e['.rodata']['data']
    st, ed = r.index(b'IKCFG_ST'), r.index(b'IKCFG_ED')
    if gzip.decompress(r[st + 8:ed]) != open((CFA, CFB)[i], 'rb').read():
        fail('configs.o payload is not the .config')
def configs_o(m):
    # kernel/configs.o: .rodata = "IKCFG_ST" + gzip(.config) + "IKCFG_ED" + the proc_ops struct (8-aligned).  A longer config
    # makes the payload longer, so the struct, the relocations into it and the symbols after the payload move by the same
    # aligned shift; everything else must be equal.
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
# objects with the release, UTS_VERSION or the command line: every difference must be one of these substitutions, with every
# offset after a longer / shorter string (symbols, relocation offsets and addends into that section) moved by the length change
ra, rb = RA.encode(), RB.encode()
uts = rb'#\d+ SMP PREEMPT [A-Z][a-z]{2} [A-Z][a-z]{2} [ 0-9]\d \d\d:\d\d:\d\d [A-Z]+ \d{4}'
ua, = set(re.findall(uts, open(CA + '/init/version-timestamp.o', 'rb').read()))
ub, = set(re.findall(uts, open(OB + '/init/version-timestamp.o', 'rb').read()))
cla, clb = CLA.encode(), CLB.encode()
SUBS = [(ra, rb), (ua, ub), (cla, clb)]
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
def occ(x):
    return [(i.start() + len(o), len(nn) - len(o)) for o, nn in SUBS if len(nn) != len(o) for i in re.finditer(re.escape(o), x)]
def strtab(x):
    out, i = [], 0
    for t in x.split(b'\0'):
        if t:
            out.append((i, t))
        i += len(t) + 1
    return out
class Strmap:
    # offsets in a SHF_STRINGS section: old (string start + k) -> new start + k, after the substitutions; the compiler pads
    # strings to the section alignment (.rodata.str1.8), so a longer string moves the ones after it by an aligned amount
    def __init__(self, x, y):
        self.sa, sb = strtab(x), strtab(y)
        if [sub(t) for _, t in self.sa] != [t for _, t in sb]:
            raise ValueError
        self.starts = [(o, n) for (o, _), (n, _) in zip(self.sa, sb)]
    def __call__(self, v):
        best = None
        for o, n in self.starts:
            if o <= v:
                best = (o, n)
        return v if best is None else best[1] + (v - best[0])
def mv(oc, v):
    if isinstance(oc, Strmap):
        return oc(v)
    return v + sum(dl for p, dl in oc if p <= v)
for m in sorted(set(diff) & STR):
    a, b = pair(m)
    names = list(a)
    used = []
    shifts = {n: occ(a[n]['data']) for n in names}
    for n in names:
        if a[n]['flags'] & 0x20 and a[n]['data'] != b[n]['data']:
            try:
                shifts[n] = Strmap(a[n]['data'], b[n]['data'])
            except ValueError:
                fail('%s: string section %s differs beyond the release / UTS / cmdline strings' % (m, n))
    sa, sb = syms(a), syms(b)
    if len(sa) != len(sb):
        fail('%s: symbol count differs' % m)
    for n in names:
        x, y = a[n]['data'], b[n]['data']
        if x == y or n == '.symtab':
            continue
        if n.startswith('.rela'):
            tgt = names[a[n]['info']]
            if len(x) != len(y):
                fail('%s: %s entry count differs' % (m, n))
            moved = 0
            for i in range(0, len(x), 24):
                oa, ia, aa = struct.unpack_from('<QQq', x, i)
                ob, ib, ab = struct.unpack_from('<QQq', y, i)
                s = sa[ia >> 32]
                ssec = names[s[3]] if 0 < s[3] < len(names) and s[1] & 0xf == 3 else None
                ea = mv(shifts[ssec], aa) if ssec else aa
                if ia != ib or ob != mv(shifts[tgt], oa) or ab != ea:
                    fail('%s: %s entry %d (%#x %#x %#x) -> (%#x %#x %#x), expected offset %#x addend %#x' % (m, n, i // 24, oa, ia, aa, ob, ib, ab, mv(shifts[tgt], oa), ea))
                moved += (ob != oa) or (ab != aa)
            used.append('%s: %d relocations moved with the strings' % (n, moved))
            continue
        hit = ['%s %s x%d' % (n, {ra: 'release', ua: 'UTS_VERSION', cla: 'cmdline'}[o], x.count(o)) for o, nn in SUBS if o in x]
        if isinstance(shifts[n], Strmap):
            used += hit + ['%s (string section: the same strings in the same order after the substitutions, %d bytes -> %d)' % (n, len(x), len(y))]
            continue
        if sub(x) == y:
            used += hit; continue
        if len(x) == len(y) and subfix(x) == y:
            used += hit + ['%s (fixed-size fields: the substituted strings keep their slots, NUL padding absorbs the length change)' % n]
            continue
        fail('%s: section %s differs beyond the release / UTS / cmdline strings' % (m, n))
    for x, y in zip(sa, sb):
        if x == y:
            continue
        oc = shifts[names[x[3]]] if 0 < x[3] < len(names) else []
        nv = mv(oc, x[4]) if x[1] & 0xf != 3 else x[4]
        ns = (mv(oc, x[4] + x[5]) - nv) if isinstance(oc, Strmap) else x[5] + sum(dl for p, dl in oc if x[4] < p <= x[4] + x[5])
        if x[:4] != y[:4] or (nv, ns) != y[4:6]:
            fail('%s: symbol %r -> %r' % (m, x, y))
        used.append('symbol %s %s' % (x[0], ('size %d -> %d' % (x[5], y[5])) if x[4] == y[4] else ('at %d -> %d, size %d -> %d' % (x[4], y[4], x[5], y[5]))))
    if not used:
        fail('%s: differs but nothing found' % m)
    expl.append('%s (%s)' % (m, '; '.join(used)))
expl.append('%s (the apply step of commit 1: opp_tbl, mcupm_eem_apply, debugfs eem_table; see the function test)' % MCO)
expl.append('%s (mcupm_eem_effective / eem_apply_refusal and the report line of commit 1; symbol whitelist above)' % NEWO)
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s; UTS_VERSION "%s" -> "%s"; cmdline "%s" -> "%s"' % (RA, RB, ua.decode(), ub.decode(), CLA, CLB))
for m in diff:
    print('DIFFERS %s' % m)
PYO

python3 -I $X/objs28a.py $R/ctl-28e-builtin $O $X/members.txt $R/ctl-28e.config $O/.config $R/initramfs-28e.cpio $R/initramfs-28a.cpio \
	$(cat rel-28e.txt) $REL "$CLA" "$CLB" > $X/objs28e.txt || { cat $X/objs28e.txt; exit 1; }
grep -v '^DIFFERS ' $X/objs28e.txt
grep '^DIFFERS ' $X/objs28e.txt | cut -d' ' -f2 > $X/differ.txt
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
python3 -I $X/objs28a.py $R/ctl-28e-builtin $X/ob2 $X/members.txt $R/ctl-28e.config $O/.config $R/initramfs-28e.cpio $R/initramfs-28a.cpio \
	$(cat rel-28e.txt) $REL "$CLA" "$CLB" > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs28a.py $R/ctl-28e-builtin $O $X/members.txt $R/ctl-28e.config $O/.config $R/initramfs-28e.cpio $R/initramfs-28a.cpio \
	$(cat rel-28e.txt) $REL "$CLA" "rp4pro=firstboot28a mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 " > $X/objcl.txt 2>&1 && { echo "FAIL: control: the member test passes with eem=1 named as the new cmdline"; exit 1; }
echo "  control: the same member test told the new cmdline carries eem=1 (28e's value) fails ($(tail -1 $X/objcl.txt | head -c 160))"
for f in drivers/soc/mediatek/mtk-mcupm-lp.o drivers/cpuidle/cpuidle-psci.o drivers/cpuidle/dt_idle_states.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o \
	drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o arch/arm64/kernel/chopin-dtb.o drivers/soc/mediatek/mtk-svs.o \
	drivers/thermal/mediatek/lvts_thermal.o; do
	test -e $R/ctl-28e-builtin/$f || { echo "FAIL: $f not a 28e member"; exit 1; }
	cmp $O/$f $R/ctl-28e-builtin/$f || { echo "FAIL: $f differs from 28e's"; exit 1; }
done
echo "unchanged and byte-identical to 28e's: mtk-mcupm-lp.o (28), cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o (27), chopin-dtb.o (board dtb), mtk-svs.o, lvts_thermal.o"
# --- FP/SIMD over every changed object with code: same count as 28e's (encodings) and simdscan.py, positive controls
: > $X/simdlist.txt
for m in $NEO $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' && echo $O/$m >> $X/simdlist.txt
done
for m in $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || continue
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-28e-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 28e's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 28e's $b (encodings)"
done
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed object: $BAD"; exit 1; }
# --- vmlinux symbols: 28e's plus names defined by the EEM object and the driver object (and linker veneers)
python3 -I - $R/ctl-28e-vmlinux $O/vmlinux $O/$NEO $O/$MCO $R/ctl-28e-builtin/$MCO $R/ctl-28e-builtin/$NEO <<'PYSY'
import re, subprocess, sys
def names(p):
    out = set()
    for l in subprocess.run(['nm', p], capture_output=True, text=True, check=True).stdout.split('\n'):
        f = l.split()
        if len(f) == 3:
            out.add(f[2])
    return out
a, b = names(sys.argv[1]), names(sys.argv[2])
newobj = names(sys.argv[3]) | names(sys.argv[4])
olddrv = names(sys.argv[5]) | names(sys.argv[6])
gone, new = sorted(a - b), sorted(b - a)
badg = [x for x in gone if x not in olddrv and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
odd = [x for x in new if x not in newobj and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
if badg or odd or 'mcupm_eem_effective' not in new:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (badg[:10], odd[:10]))
print('vmlinux symbol names: 28e\'s kept except %d (%s); %d new, each defined in the EEM object or the driver object (or a linker veneer)'
      % (len(gone), ' '.join(gone) or '-', len(new)))
PYSY
# --- the new code is in this build and not in the 28e build
cat > $X/new28a.py <<'PYN'
import re, subprocess, sys
# new28a.py <eem.o> <driver.o> <builtin.modinfo> <vmlinux> <Image> [<objdump -dr text of driver.o to use instead>]
eo, do, mi, vm, im = sys.argv[1:6]
alt = sys.argv[6] if len(sys.argv) > 6 else None
def run(*a):
    return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def strs(p):
    return run('strings', '-a', p).split('\n')
se, sd, sv, si = strs(eo), strs(do), strs(vm), strs(im)
mod = open(mi, 'rb').read().split(b'\0')
LE = ['result passes every check (eem=2): offered to the driver', 'result NOT applied (eem=2): %s; MCUPM gets the nominal FY_26G26G table',
      'the effective table equals the nominal one', 'an effective voltage under raw + guard']
LD = ['APPLIED: calibrated table (4 domains, largest drop %d uV) handed to MCUPM at INIT_PTBL', 'REFUSED (%s): nominal FY_26G26G table',
      'eem_table', 'eem update flags +0x300 (never written by this driver): %u %u %u %u', 'the driver\'s check of the calibrated table failed']
items = [('eem object: apply / refusal strings', all(any(s in x for x in se) for s in LE)),
         ('driver object: apply / debugfs strings', all(any(s in x for x in sd) for s in LD)),
         ('vmlinux: both sets', all(any(s in x for x in sv) for s in LE + LD)),
         ('Image: both sets', all(any(s in x for x in si) for s in LE + LD)),
         ('builtin modinfo: eem description "2 compute and apply ..."', any(x.startswith(b'mediatek_cpufreq_mcupm.parm=eem:') and b'2 compute and apply at DVFS start' in x for x in mod))]
dis = open(alt).read() if alt else run('objdump', '-dr', do)
funcs, cur = {}, None
for l in dis.split('\n'):
    m = re.match(r'^[0-9a-f]+ <([^>]+)>:$', l)
    if m:
        cur = m.group(1); funcs[cur] = []; continue
    if cur and l.strip():
        funcs[cur].append(l)
# a call through a relocation (other object) or a direct bl inside this object's .text
calls = lambda f, t: any(re.search(r'R_AARCH64_CALL26\s+%s$' % re.escape(t), l) or re.search(r'\tbl\s+[0-9a-f]+ <%s>' % re.escape(t), l) for l in funcs.get(f, []))
items.append(('driver.o: probe (or the apply function it calls) calls mcupm_eem_effective', calls('mcupm_cpufreq_probe', 'mcupm_eem_effective') or (calls('mcupm_cpufreq_probe', 'mcupm_eem_apply') and calls('mcupm_eem_apply', 'mcupm_eem_effective'))))
dsy = run('nm', do)
items.append(('driver.o: defines opp_tbl (data) and eem_tbl (bss) and mcupm_eem_apply', bool(re.search(r' d opp_tbl\n', dsy)) and bool(re.search(r' b eem_tbl\n', dsy)) and bool(re.search(r' t mcupm_eem_apply\n', dsy))))
nm = run('nm', vm)
items.append(('vmlinux: mcupm_eem_effective defined (T)', bool(re.search(r' T mcupm_eem_effective\n', nm))))
for n, ok in items:
    print('  %s %s' % ('present' if ok else 'ABSENT ', n))
print('PRESENT %d OF %d' % (sum(ok for n, ok in items), len(items)))
PYN
python3 -I $X/new28a.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image > $X/n28a.txt
python3 -I $X/new28a.py $R/ctl-28e-builtin/$NEO $R/ctl-28e-builtin/$MCO $R/ctl-28e-modules.builtin.modinfo $R/ctl-28e-vmlinux $R/ctl-28e-Image > $X/n28e.txt
objdump -dr $O/$MCO | sed 's/mcupm_eem_effective/mcupm_eem_nop/g' > $X/nocall.txt
cmp -s <(objdump -dr $O/$MCO) $X/nocall.txt && { echo "FAIL: call control: the edit changed nothing"; exit 1; }
python3 -I $X/new28a.py $O/$NEO $O/$MCO $BI $O/vmlinux $O/arch/arm64/boot/Image $X/nocall.txt > $X/nnocall.txt
echo "new code in this build (28a):"; cat $X/n28a.txt
echo "the same test on the 28e build's files (ctl-28e-*; negative control, must find none):"; cat $X/n28e.txt
grep -qx 'PRESENT 8 OF 8' $X/n28a.txt || { echo "FAIL: new code missing from the 28a build"; exit 1; }
grep -qx 'PRESENT 0 OF 8' $X/n28e.txt || { echo "FAIL: control: the 28e build has items of the new code"; exit 1; }
grep -q '^  ABSENT  driver.o: probe' $X/nnocall.txt && grep -qx 'PRESENT 7 OF 8' $X/nnocall.txt \
	&& echo "  control: the call test on a disassembly with the call to mcupm_eem_effective renamed (relocation and bl) fails" || { cat $X/nnocall.txt; echo "FAIL: call control did not fail"; exit 1; }
# --- the EEM object still has no way to the CSRAM, the driver tables or the firmware: undefined-symbol whitelist (28e's list)
cat > $X/wl28a.py <<'PYW'
import subprocess, sys
ALLOW = set('''__stack_chk_fail _dev_info _dev_warn _dev_err clk_disable clk_enable clk_prepare clk_unprepare clk_put of_clk_get_by_name
ioremap_prot __ioremap_prot arm64_use_ng_mappings iounmap of_find_node_opts_by_path of_find_node_by_path of_property_read_bool of_find_property of_get_property of_node_put
of_find_compatible_node of_device_is_available of_address_to_resource of_find_device_by_node put_device thermal_zone_get_zone_by_name
thermal_zone_get_temp ktime_get usleep_range_state __udelay __const_udelay vsnprintf snprintf seq_printf seq_puts seq_write strcpy memset memcpy
__memset __memcpy ___ratelimit _printk __warn_printk __arch_copy_from_user __pi_memset __pi_memcpy jiffies'''.split())
und = sorted(set(l.split()[-1] for l in subprocess.run(['nm', '-u', sys.argv[1]], capture_output=True, text=True, check=True).stdout.split('\n') if l.strip()))
bad = [u for u in und if u not in ALLOW]
if bad or any(f in und for f in ('fy_26g26g', 'cci_26g26g', 'mcf', 'opp_tbl', 'eem_tbl')):
    sys.exit('FAIL: whitelist: the object references %r' % bad)
print('EEM object: %d undefined symbols, all on 28e\'s whitelist (log, clock, ioremap, OF, thermal, time, sleep, string, seq_file): no CSRAM, driver table, regulator or mailbox' % len(und))
PYW
python3 -I $X/wl28a.py $O/$NEO || exit 1
python3 -I $X/wl28a.py $O/$MCO > $X/wlc.txt 2>&1 && { echo "FAIL: control: the whitelist passes on the driver object"; exit 1; }
echo "  control: the same whitelist on the driver object fails ($(head -c 140 $X/wlc.txt))"
# --- driver.o per function vs 28e (normalized as in check28e-block.sh fdis.py): unchanged unless (a) new, (b) the apply hook
# (probe, debugfs), or (c) a dvfs_row user whose only difference is the table base: 28e references fy_26g26g, 28a opp_tbl instead,
# with the same calls; no other relocation target lost in the probe
sed -n "/^cat > \$X\/fdis.py <<'PYF'$/,/^PYF$/p" $R/check28e-block.sh | sed '1d;$d' | sed '/^a, b = funcs(sys.argv\[1\]/,$d' > $X/fdis28a.py
cat >> $X/fdis28a.py <<'PYF2'
from collections import Counter
# 28a adds .data / .bss variables (opp_tbl, eem_apply_state, eem_tbl): the compiler addresses statics through a section anchor,
# so every function touching .data gets new immediate offsets, and dvfs_row() now loads the table pointer, which changes
# register allocation in its callers.  A changed function is accepted only with this evidence, each against 28e's version:
# the same calls (CALL26 / JUMP26 and direct bl targets), the same string relocations, the same multiset of store mnemonics
# to non-stack bases.  (Relocations into .rodata / .data are section-anchored, e.g. ".rodata" + #0x200 = dvfs_name, so they
# cannot name the table; that dvfs_row() is the only table-base change is shown on the source above.)  New functions: eem-named, or table_sane (inlined into
# probe in 28e, now called from probe and mcupm_eem_apply).
a, b = funcs(sys.argv[1]), funcs(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(f for f in a if f in b and a[f] != b[f])
HOOK = {'mcupm_cpufreq_probe', 'mcupm_debugfs', 'mcupm_eem_dbg_show'}
rel = lambda ins: [x for x in ins if x.startswith('R_')]
ins_ = lambda ins: [x for x in ins if not x.startswith('R_')]
def calls(ins):
    c = Counter(x.split()[-1] for x in rel(ins) if 'CALL26' in x or 'JUMP26' in x)
    c.update(m.group(1) for x in ins_(ins) for m in [re.match(r'bl\s+<([^>@]+)>', x)] if m)
    return c
strs = lambda ins: Counter(t for x in rel(ins) for t in [x.split(' ', 1)[1]] if t.startswith("strb'") or t.startswith('strb"'))
def stores(ins):
    return Counter(m.group(1) for x in ins_(ins) for m in [re.match(r'(str[bh]?|stur[bh]?|stp)\s+[wx]\w+, (?:[wx]\w+, )?\[(?!sp)', x)] if m)
fyref = lambda ins: sum(1 for x in rel(ins) if re.search(r' fy_26g26g(\+\d+)?$', x))
expl, bad = [], []
for f in chg:
    if f in HOOK:
        continue
    A, B = a[f], b[f]
    why = []
    if calls(A) != calls(B):
        why.append('calls %r -> %r' % (sorted((calls(A) - calls(B)).elements()), sorted((calls(B) - calls(A)).elements())))
    if strs(A) != strs(B):
        why.append('strings differ')
    if stores(A) != stores(B):
        why.append('stores %r -> %r' % (dict(stores(A)), dict(stores(B))))
    if why:
        bad.append('%s (%s)' % (f, '; '.join(why)))
    else:
        expl.append(f)
newbad = [f for f in new if 'eem' not in f and f != 'table_sane']
if gone or bad or newbad:
    sys.exit('FAIL: functions: gone %r, changed without the evidence %r, unexpected new %r' % (gone, bad, newbad))
pa, pb = a['mcupm_cpufreq_probe'], b['mcupm_cpufreq_probe']
lostc = calls(pa) - calls(pb)
losts = strs(pa) - strs(pb)
# a function inlined into 28e's probe and out of line in 28a (table_sane: now also called by mcupm_eem_apply) takes its calls
# and strings with it: a lost item is accepted only if a NEW function that 28a's probe calls directly has it
outl = [g for g in new if calls(pb)[g]]
okc = set().union(*[set(calls(b[g])) for g in outl]) if outl else set()
oks = set().union(*[set(strs(b[g])) for g in outl]) if outl else set()
badc = [x for x in lostc.elements() if x not in okc]; bads = [x for x in losts.elements() if x not in oks]
if badc or bads:
    sys.exit('FAIL: probe: calls lost %r, strings lost %r (not explained by the out-of-line %r)' % (badc, bads, outl))
same = [f for f in a if f in b and a[f] == b[f]]
print('driver.o vs 28e: %d functions unchanged (%s)' % (len(same), ' '.join(sorted(same))))
print('  %d changed with the same calls, strings and stores (data layout / table base / register allocation only): %s' % (len(expl), ', '.join(expl)))
print('  hook changed: %s; new: %s' % (' '.join(sorted(set(chg) & HOOK)), ' '.join(new)))
print('  probe: every call and string of 28e\'s probe kept, except %d calls (%s) and %d strings that moved into %s, now out of line and called by the probe; added calls: %s'
      % (sum(lostc.values()), ' '.join(sorted(set(lostc))), sum(losts.values()), ' '.join(outl) or '-', ' '.join(sorted((calls(pb) - calls(pa)).elements()))))
PYF2
python3 -I $X/fdis28a.py $R/ctl-28e-builtin/$MCO $O/$MCO || exit 1
objdump -dr --no-show-raw-insn $O/$MCO > $X/fd0.txt
awk '/<mcupm_ipi>:$/{f=1} {if (f && !d && /\tstr\t/) {sub(/\tstr\t/, "\tstrb\t"); d=1}; print}' $X/fd0.txt > $X/fmut1.txt
awk '/<mcupm_cpufreq_probe>:$/{f=1} {if (f && !d && /R_AARCH64_CALL26\t_dev_info/) {sub(/_dev_info$/, "bogus_target"); d=1}; print}' $X/fd0.txt > $X/fmut2.txt
cmp -s $X/fd0.txt $X/fmut1.txt && { echo "FAIL: function control 1: the edit changed nothing"; exit 1; }
python3 -I $X/fdis28a.py $R/ctl-28e-builtin/$MCO $O/$MCO $X/fmut1.txt > $X/fdc1.txt 2>&1 && { echo "FAIL: control: the function test passes with one store changed in mcupm_ipi"; exit 1; }
echo "  control: the same function test with one store changed in mcupm_ipi fails ($(tail -1 $X/fdc1.txt | head -c 160))"
if cmp -s $X/fd0.txt $X/fmut2.txt; then
	awk '/<mcupm_cpufreq_probe>:$/{f=1} {if (f && !d && /R_AARCH64_ADR_PREL_PG_HI21/ && !/fy_26g26g/) {sub(/R_AARCH64_ADR_PREL_PG_HI21\t.*/, "R_AARCH64_ADR_PREL_PG_HI21\tbogus_target"); d=1}; print}' $X/fd0.txt > $X/fmut2.txt
fi
cmp -s $X/fd0.txt $X/fmut2.txt && { echo "FAIL: function control 2: the edit changed nothing"; exit 1; }
python3 -I $X/fdis28a.py $R/ctl-28e-builtin/$MCO $O/$MCO $X/fmut2.txt > $X/fdc2.txt 2>&1 && { echo "FAIL: control: the probe relocation test passes with one relocation retargeted"; exit 1; }
echo "  control: the same test with one probe relocation retargeted fails ($(tail -1 $X/fdc2.txt | head -c 200))"
# no store into the EEM flag words: no str* with an immediate offset 0x300..0x30c in the driver object
if objdump -d --no-show-raw-insn $O/$MCO | grep -E -q $'\tstr[bh]?\t[wx][0-9]+, \\[x[0-9]+, #0x30[048c]\\]'; then echo "FAIL: a store at +0x300..0x30c in the driver object"; exit 1; fi
echo "driver.o: no store instruction with offset #0x300/#0x304/#0x308/#0x30c (the EEM flags are only read, for debugfs)"
printf '\tstr\tw1, [x0, #0x300]\n' | grep -E -q $'\tstr[bh]?\t[wx][0-9]+, \\[x[0-9]+, #0x30[048c]\\]' && echo "  control: the pattern matches a 'str w1, [x0, #0x300]' line" || { echo "FAIL: store pattern control"; exit 1; }
# --- FP/SIMD: -mgeneral-regs-only on both cpufreq objects; 0 FP/SIMD instructions; positive controls in the same run
for m in $NEO $MCO; do
	grep -q -- '-mgeneral-regs-only' $O/$(dirname $m)/.$(basename $m).cmd || { echo "FAIL: $m built without -mgeneral-regs-only"; exit 1; }
done
grep -q -- '-mgeneral-regs-only' $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/.mtk_drm_crtc.o.cmd && { echo "FAIL: control: image 23's pre-fix mtk_drm_crtc.o cmd has the flag"; exit 1; }
echo "-mgeneral-regs-only in the compile commands of $NEO and $MCO (control: image 23's pre-fix mtk_drm_crtc.o command lacks it)"
NCT=$(simd_count $O/arch/arm64/crypto/aes-neonbs-core.o); NS23=$(simd_count $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o)
for m in $NEO $MCO; do
	n=$(simd_count $O/$m)
	test "$n" = 0 && test "$NCT" -gt 0 && test "$NS23" -gt 0 || { echo "FAIL: $m FP/SIMD $n (controls $NCT / $NS23)"; exit 1; }
	echo "$m: 0 FP/SIMD/SVE instructions (encodings, $(objdump -d $O/$m | grep -c -E '^ +[0-9a-f]+:') instructions)"
done
echo "  positive controls in the same run: aes-neonbs-core.o $NCT, image 23's pre-fix mtk_drm_crtc.o $NS23"
# --- modules: identical to image 28e's tarball except .modinfo release and the build-id; control: one flipped byte must fail
sed -n "/^cat > \$X\/mods28e.py <<'PYMOD'$/,/^PYMOD$/p" $R/check28e-objs.sh | sed '1d;$d' | sed "s/28s/28e/g" > $X/mods28a.py
mkdir $X/tp && tar xzf $R/mods/rp4pro-mods-$R28E.tar.gz -C $X/tp
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$R28E#REL#" | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list differs from 28e's"; exit 1; }
python3 -I $X/mods28a.py $X/t $X/tp $REL $R28E | sed "s/the 28e build's module/image 28e's module (0c398d3e)/" || exit 1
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
python3 -I $X/mods28a.py $X/tm $X/tp $REL $R28E > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
for f in modules.dep modules.alias modules.symbols modules.softdep modules.builtin modules.order; do
	test -e $X/t/lib/modules/$REL/$f || continue
	cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R28E/$f || { echo "FAIL: $f differs from 28e's"; exit 1; }
done
echo "modules.dep / alias / symbols / builtin / order = 28e's"
D=$(diff <(tr '\0' '\n' < $R/ctl-28e-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' | tr '\n' '|')
test "$D" = "< mediatek_cpufreq_mcupm.parm=eem:SVS/EEM: 0 nominal, not run (default), 1 compute and log, 2 apply (not in this image: as 1)|> mediatek_cpufreq_mcupm.parm=eem:SVS/EEM: 0 nominal, not run (default), 1 compute and log, 2 compute and apply at DVFS start if every check passes|" \
	|| { echo "FAIL: builtin modinfo vs 28e: $D"; exit 1; }
echo "modules.builtin.modinfo = 28e's except the eem parameter description (2 = compute and apply)"
# --- host unit tests: the 28a apply / fallback logic and the 28e computation, from this tree's source; each with a control
UT=$P/kernel/rp4pro-boot/eem-ut
sh $UT/apply-ut.sh $K/$CPD/mediatek-cpufreq-mcupm-eem.c $K/$CPD/mediatek-cpufreq-mcupm.c > $X/aut.txt 2>&1 || { cat $X/aut.txt; echo "FAIL: apply-ut"; exit 1; }
grep -c -- '-> pass\|-> pass$' $X/aut.txt > /dev/null; echo "host test apply-ut.sh: $(grep -c 'pass$' $X/aut.txt) cases pass, $(tail -1 $X/aut.txt)"
grep -E '^U[0-9]+' $X/aut.txt | sed 's/^/  /'
sed 's/if (E.nnotes)/if (0 \&\& E.nnotes)/' $K/$CPD/mediatek-cpufreq-mcupm-eem.c > $X/eemut1.c
sh $UT/apply-ut.sh $X/eemut1.c $K/$CPD/mediatek-cpufreq-mcupm.c > $X/autc1.txt 2>&1 && { echo "FAIL: control: apply-ut passes with the WARN/FALLBACK refusal removed"; exit 1; }
sed 's/v\[k\] + EEM_MAX_DROP_STEPS < nom ||/0 ||/' $K/$CPD/mediatek-cpufreq-mcupm.c > $X/drvut1.c
sh $UT/apply-ut.sh $K/$CPD/mediatek-cpufreq-mcupm-eem.c $X/drvut1.c > $X/autc2.txt 2>&1 && { echo "FAIL: control: apply-ut passes with the driver's 100 mV rule removed"; exit 1; }
echo "  controls: apply-ut fails with the EEM object's FALLBACK/WARN refusal removed ($(grep -c FAIL $X/autc1.txt) FAIL lines) and with the driver's 100 mV rule removed ($(grep -c FAIL $X/autc2.txt) FAIL lines)"
sh $UT/eem-ut.sh $K/$CPD/mediatek-cpufreq-mcupm-eem.c $K/$CPD/mediatek-cpufreq-mcupm.c > $X/eut.txt 2>&1 && tail -1 $X/eut.txt | grep -qx 'UT PASS' \
	&& echo "host test eem-ut.sh (28e computation: segments, interpolation, clamp) on 28a's source: UT PASS" || { cat $X/eut.txt; echo "FAIL: eem-ut"; exit 1; }
