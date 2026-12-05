# check28e-objs.sh: built-in objects, vmlinux symbols, modules of 28e vs the 28s baseline (sourced by check28e-block.sh).
cat > $X/objs28e.py <<'PYO'
import gzip, re, struct, subprocess, sys
# objs28e.py <ctl builtin dir> <obj dir> <member list> <ctl config> <config> <ctl cpio> <cpio> <rel a> <rel b> <cmdline a> <cmdline b>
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
for m in [x for x in mem if x != NEWO] + ['init/version-timestamp.o', '.vmlinux.export.o']:
    if open(CA + '/' + m, 'rb').read() != open(OB + '/' + m, 'rb').read():
        diff.append(m)
PAY = {'usr/initramfs_data.o', 'kernel/configs.o'}
STR = {'init/version.o', 'init/version-timestamp.o', 'kernel/sys.o', 'kernel/module/main.o', 'drivers/base/firmware_loader/main.o',
       'drivers/of/fdt.o', 'arch/arm64/kernel/pi/idreg-override.pi.o'}
REQ = PAY | {MCO}
if not set(diff) <= REQ | STR or not REQ <= set(diff):
    fail('differing members %r, allowed %r (the two payload ones and %s required)' % (sorted(diff), sorted(REQ | STR), MCO))
print('objects: %d members (without the new one) + version-timestamp.o + .vmlinux.export.o: %d byte-identical to the 28s build\'s (same tree and obj dir, debug info included), %d differ'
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
expl.append('%s (the hook of commit 1: the eem parameter, the debugfs file and the call in probe; see the function test above)' % MCO)
print('objects that differ, each explained:\n  ' + '\n  '.join(expl))
print('objects: release %s -> %s; UTS_VERSION "%s" -> "%s"; cmdline "%s" -> "%s"' % (RA, RB, ua.decode(), ub.decode(), CLA, CLB))
for m in diff:
    print('DIFFERS %s' % m)
PYO
CLA='rp4pro=firstboot28 mediatek_cpufreq_mcupm.mode=1 '; CLB='rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=1 '
python3 -I $X/objs28e.py $R/ctl-28s-builtin $O $X/members.txt $R/ctl-28s.config $O/.config $R/initramfs-28.cpio $R/initramfs-28e.cpio \
	$(cat rel-28s.txt) $REL "$CLA" "$CLB" > $X/objs28e.txt || { cat $X/objs28e.txt; exit 1; }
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
python3 -I $X/objs28e.py $R/ctl-28s-builtin $X/ob2 $X/members.txt $R/ctl-28s.config $O/.config $R/initramfs-28.cpio $R/initramfs-28e.cpio \
	$(cat rel-28s.txt) $REL "$CLA" "$CLB" > $X/objmut.txt 2>&1 && { echo "FAIL: control: the member test passes with a changed .text byte in kernel/sys.o"; exit 1; }
grep -q '^FAIL: objects: kernel/sys.o: section .text differs' $X/objmut.txt && echo "  control: the same member test with one .text byte flipped in a copy of kernel/sys.o fails ($(tail -1 $X/objmut.txt))" \
	|| { cat $X/objmut.txt; echo "FAIL: member-test control failed in an unexpected way"; exit 1; }
python3 -I $X/objs28e.py $R/ctl-28s-builtin $O $X/members.txt $R/ctl-28s.config $O/.config $R/initramfs-28.cpio $R/initramfs-28e.cpio \
	$(cat rel-28s.txt) $REL "$CLA" "rp4pro=firstboot28e mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2 " > $X/objcl.txt 2>&1 && { echo "FAIL: control: the member test passes with eem=2 named as the new cmdline"; exit 1; }
echo "  control: the same member test told the new cmdline carries eem=2 fails ($(tail -1 $X/objcl.txt | head -c 160))"
for f in drivers/soc/mediatek/mtk-mcupm-lp.o drivers/cpuidle/cpuidle-psci.o drivers/cpuidle/dt_idle_states.o drivers/clocksource/timer-mediatek.o drivers/watchdog/mtk_wdt.o \
	drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o arch/arm64/kernel/chopin-dtb.o drivers/soc/mediatek/mtk-svs.o \
	drivers/thermal/mediatek/lvts_thermal.o; do
	test -e $R/ctl-28s-builtin/$f || { echo "FAIL: $f not a 28s member"; exit 1; }
	cmp $O/$f $R/ctl-28s-builtin/$f || { echo "FAIL: $f differs from 28s's"; exit 1; }
done
echo "unchanged and byte-identical to 28s's: mtk-mcupm-lp.o (28), cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o (sleep), mtk_drm_crtc.o, mtk_dsi.o (27), chopin-dtb.o (board dtb), mtk-svs.o, lvts_thermal.o"
# --- FP/SIMD over every changed object with code: same count as 28s's (encodings) and simdscan.py, positive controls
: > $X/simdlist.txt
for m in $NEO $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' && echo $O/$m >> $X/simdlist.txt
done
for m in $(cat $X/differ.txt); do
	objdump -d $O/$m | grep -q -E '^ +[0-9a-f]+:' || continue
	a=$(simd_count $O/$m); b=$(simd_count $R/ctl-28s-builtin/$m)
	test "$a" = "$b" || { echo "FAIL: $m FP/SIMD $a, 28s's $b"; exit 1; }
	echo "  $m: FP/SIMD instructions $a = 28s's $b (encodings)"
done
python3 -I $P/tools/stress/simdscan.py $(cat $X/simdlist.txt) $O/arch/arm64/crypto/aes-neonbs-core.o $R/obj-23/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o > $X/simdscan.txt
NL=$(wc -l < $X/simdlist.txt)
test "$(wc -l < $X/simdscan.txt)" = $((NL + 2)) || { cat $X/simdscan.txt; echo "FAIL: simdscan output"; exit 1; }
BAD=$(head -n $NL $X/simdscan.txt | awk '$1 != 0')
set -- $(tail -n 2 $X/simdscan.txt | awk '{print $1}')
test "$1" -gt 0 && test "$2" -gt 0 || { echo "FAIL: simdscan positive controls $1 / $2"; exit 1; }
echo "simdscan.py: $(head -n $NL $X/simdscan.txt | awk '{n=split($2,a,"/"); printf "%s %s, ", a[n], $1}')positive controls aes-neonbs-core.o $1, image 23's pre-fix mtk_drm_crtc.o $2"
test -z "$BAD" || { echo "FAIL: simdscan finds FP/SIMD register operands in a changed object: $BAD"; exit 1; }
# --- vmlinux symbols: 28s's plus names defined by the EEM object and the driver object (and linker veneers)
python3 -I - $R/ctl-28s-vmlinux $O/vmlinux $O/$NEO $O/$MCO $R/ctl-28s-builtin/$MCO <<'PYSY'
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
olddrv = names(sys.argv[5])
gone, new = sorted(a - b), sorted(b - a)
badg = [x for x in gone if x not in olddrv and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
odd = [x for x in new if x not in newobj and not re.match(r'e843419@[0-9a-f]+_[0-9a-f]+_[0-9a-f]+$', x)]
if badg or odd or 'mcupm_eem_run' not in new:
    sys.exit('FAIL: vmlinux symbols: gone %r, unexpected new %r' % (badg[:10], odd[:10]))
print('vmlinux symbol names: 28s\'s kept except %d (%s); %d new, each defined in the EEM object or the driver object (or a linker veneer)'
      % (len(gone), ' '.join(gone) or '-', len(new)))
PYSY
# --- modules: identical to 28s's except .modinfo release and the build-id; control: one flipped byte must fail
mkdir $X/tp && tar xzf $R/mods-28s/rp4pro-mods-$(cat rel-28s.txt).tar.gz -C $X/tp
test "$(cd $X/t && find . -type f | sed "s#$REL#REL#" | LC_ALL=C sort)" = "$(cd $X/tp && find . -type f | sed "s#$(cat $R/rel-28s.txt)#REL#" | LC_ALL=C sort)" \
	|| { echo "FAIL: tarball file list differs from 28s's"; exit 1; }
cat > $X/mods28e.py <<'PYMOD'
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
            sys.exit('FAIL: %s: section list differs from 28s' % f)
        bad = [s for s in a if a[s] != b[s] and s != '.note.gnu.build-id' and not (s == '.modinfo' and a[s] == b[s].replace(ro.encode(), rn.encode()))]
        if bad:
            sys.exit('FAIL: %s: sections %r differ from the 28s module' % (f, bad))
        n += 1
print('modules: %d (lib/modules + lib/ufs-ro), every section identical to the 28s build\'s module except .modinfo (release) and the build-id note; same file list as 28s\'s tarball' % n)
PYMOD
python3 -I $X/mods28e.py $X/t $X/tp $REL $(cat rel-28s.txt) || exit 1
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
python3 -I $X/mods28e.py $X/tm $X/tp $REL $(cat rel-28s.txt) > $X/modmut.txt 2>&1 && { echo "FAIL: control: the module test passes with a flipped byte in panfrost.ko"; exit 1; }
echo "  control: the same module test with one .text byte flipped in a copy of panfrost.ko fails ($(cat $X/modmut.txt))"
R28=$(cat rel-28s.txt)
for f in modules.dep modules.alias modules.symbols modules.softdep modules.builtin modules.order; do
	test -e $X/t/lib/modules/$REL/$f || continue
	cmp -s $X/t/lib/modules/$REL/$f $X/tp/lib/modules/$R28/$f || { echo "FAIL: $f differs from 28s's"; exit 1; }
done
echo "modules.dep / alias / symbols / builtin / order = 28s's"
diff <(tr '\0' '\n' < $R/ctl-28s-modules.builtin.modinfo) <(tr '\0' '\n' < $BI) | grep '^[<>]' > $X/bi.txt || true
grep -q '^<' $X/bi.txt && { echo "FAIL: builtin modinfo lost lines vs 28s"; exit 1; }
test "$(grep '^>' $X/bi.txt | LC_ALL=C sort | tr '\n' '|')" = "> mediatek_cpufreq_mcupm.parm=eem:SVS/EEM: 0 nominal, not run (default), 1 compute and log, 2 apply (not in this image: as 1)|> mediatek_cpufreq_mcupm.parmtype=eem:int|" \
	|| { echo "FAIL: builtin modinfo gained other lines: $(cat $X/bi.txt)"; exit 1; }
echo "modules.builtin.modinfo = 28s's + 2 lines (mediatek_cpufreq_mcupm.parm=eem, parmtype=eem:int)"
# --- the 28s baseline against image 28 itself (built in wt-boot23z / obj-23z): built-in objects equal once the debug info (tree
# and obj paths) is stripped, except the vDSO wrapper and the build timestamp; 28e's modules equal image 28's tarball's modules
cat > $X/base28.py <<'PYB'
import os, subprocess, sys, tempfile
A, B, L = sys.argv[1:4]
mem = open(L).read().split() + ['init/version-timestamp.o', '.vmlinux.export.o']
raw, lst = 0, []
td = tempfile.mkdtemp()
def strip(p, o):
    subprocess.run(['objcopy', '--strip-debug', p, o], check=True, capture_output=True)
    return open(o, 'rb').read()
for m in mem:
    a, b = open(A + '/' + m, 'rb').read(), open(B + '/' + m, 'rb').read()
    if a == b:
        continue
    raw += 1
    if strip(A + '/' + m, td + '/a.o') != strip(B + '/' + m, td + '/b.o'):
        lst.append(m)
if sorted(lst) != ['arch/arm64/kernel/vdso-wrap.o', 'init/version-timestamp.o']:
    sys.exit('FAIL: base: 28s vs 28 differ after strip-debug: %r' % lst)
def ro(p):
    subprocess.run(['objcopy', '-O', 'binary', '-j', '.rodata', p, td + '/r'], check=True, capture_output=True)
    d = bytearray(open(td + '/r', 'rb').read())
    i = d.index(b'\x03\x00\x00\x00GNU\x00')     # NT_GNU_BUILD_ID note: type 3, name "GNU", 20-byte descriptor
    d[i + 8:i + 28] = b'\0' * 20
    return bytes(d)
V = 'arch/arm64/kernel/vdso-wrap.o'
if ro(A + '/' + V) != ro(B + '/' + V):
    sys.exit('FAIL: base: vdso-wrap.o differs beyond the vDSO build-id')
print('baseline: the 28s build\'s %d built-in objects = image 28\'s (ctl-28-builtin) after objcopy --strip-debug (%d differ only in debug info: tree / obj paths), except init/version-timestamp.o (build time) and vdso-wrap.o (its embedded vdso.so differs only in the 20-byte GNU build-id)' % (len(mem), raw))
PYB
python3 -I $X/base28.py $R/ctl-28s-builtin $R/ctl-28-builtin $R/ctl-28s-vmlinux.a.list || exit 1
mkdir -p $X/ob3 && for m in $(cat $R/ctl-28s-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do mkdir -p $X/ob3/$(dirname $m); ln -s $R/ctl-28s-builtin/$m $X/ob3/$m; done
rm $X/ob3/kernel/sys.o && ln -s $X/mut/kernel/sys.o $X/ob3/kernel/sys.o
python3 -I $X/base28.py $X/ob3 $R/ctl-28-builtin $R/ctl-28s-vmlinux.a.list > $X/basec.txt 2>&1 && { echo "FAIL: control: the baseline test passes with 28e's flipped sys.o copy in place of 28s's"; exit 1; }
echo "  control: the same baseline test with a changed kernel/sys.o fails ($(tail -1 $X/basec.txt | head -c 160))"
mkdir $X/t28 && tar xzf $R/mods/rp4pro-mods-$R28.tar.gz -C $X/t28
python3 -I $X/mods28e.py $X/t $X/t28 $REL $R28 | sed "s/the 28s build's module/image 28's module (mods\/rp4pro-mods-$R28.tar.gz, 94b1aba2)/; s/28s's tarball/image 28's tarball/" || exit 1
