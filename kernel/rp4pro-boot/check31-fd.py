# check31-fd.py: appended by check31-objs.sh to the elf() / resolve() / funcs() helpers of check28e-block.sh's fdis.py.
# fd31.py drv|eem <28a object> <31 object> [<objdump -dr text of the 31 object to use instead>]
# Per-function compare of image 31's cpufreq objects with image 28a's (normalized as fdis.py: addresses, alignment nops, branch
# targets inside the function, relocation targets resolved to strings / symbol+offset; each function cut at its symbol size, so
# an unlabelled fragment after a function (e.g. the dmb/ldar tail in .text.unlikely) is not counted to it).
#   drv: no function added or removed; only mcupm_eem_apply (eem_tbl_check inlined) may change, and only by its bound constant:
#        exactly one instruction, an add/cmp immediate #0x10 (16 steps = 100 mV) -> #0x20 (32 steps = 200 mV).
#   eem: no function removed; the only new one is eem_info (possibly .constprop); changed functions only from the list below, each
#        with the evidence named: same call multiset except eem_note -> eem_info for the LIMITVALS line, string references = 28a's
#        with only the listed text substitutions, same multiset of store mnemonics to non-stack bases, immediates of the bound
#        (#0x10 -> #0x20; 100000 -> 200000 uV in the FALLBACK text argument) as the only other constant changes in eem_apply_refusal.
import re, subprocess, sys
from collections import Counter
mode, A, B = sys.argv[1:4]
alt = sys.argv[4] if len(sys.argv) > 4 else None
def fail(m):
    sys.exit('FAIL: functions (%s): %s' % (mode, m))
def sized(p, alt=None):
    secs, syms = elf(p)
    t = open(alt).read() if alt else subprocess.run(['objdump', '-dr', '--no-show-raw-insn', p], capture_output=True, text=True, check=True).stdout
    size = {}
    for sec, v, sz, n in syms:
        size[n] = sz
    out, cur, start = {}, None, 0
    for l in t.split('\n'):
        m = re.match(r'^([0-9a-f]+) <([^>]+)>:$', l)
        if m:
            cur, start = m.group(2), int(m.group(1), 16); out[cur] = []; continue
        if cur is None or not l.strip() or l.startswith('Disassembly'):
            continue
        r = re.match(r'^\s*([0-9a-f]+): (R_\w+)\s+(\S+)$', l)
        if r:
            if cur in size and int(r.group(1), 16) >= start + size[cur]:
                continue
            out[cur].append(('R', r.group(2) + ' ' + resolve(secs, syms, r.group(3))))
            continue
        i = re.match(r'^\s*([0-9a-f]+):\s*(.*)$', l)
        if i:
            a = int(i.group(1), 16)
            if cur in size and size[cur] and a >= start + size[cur]:
                continue
            out[cur].append((a, i.group(2).strip()))
    norm = {}
    for f, ins in out.items():
        real = [(a, x) for a, x in ins if a != 'R' and x != 'nop']
        idx = {a: k for k, (a, x) in enumerate(real)}
        base = min((a for a, x in ins if a != 'R'), default=0)
        def tgt(m):
            off = base + int(m.group(1), 16)
            ks = [k for a, k in idx.items() if a >= off]
            return '<@%d>' % (min(ks) if ks else -1)
        lines = []
        for a, x in ins:
            if a == 'R':
                lines.append(x); continue
            if x == 'nop':
                continue
            x = re.sub(r'\b[0-9a-f]+ <%s\+0x([0-9a-f]+)>' % re.escape(f), tgt, x)
            x = re.sub(r'\b[0-9a-f]+ <%s>' % re.escape(f), '<@0>', x)
            x = re.sub(r'\b[0-9a-f]+ <([^>]+)>', r'<\1>', x)
            x = re.sub(r'\s*//.*$', '', x)
            lines.append(x)
        norm[f] = lines
    return norm
a, b = sized(A), sized(B, alt)
gone = sorted(set(a) - set(b)); new = sorted(set(b) - set(a))
chg = sorted(f for f in a if f in b and a[f] != b[f])
same = sorted(f for f in a if f in b and a[f] == b[f])
rel = lambda ins: [x for x in ins if x.startswith('R_')]
ins_ = lambda ins: [x for x in ins if not x.startswith('R_')]
def calls(ins):
    c = Counter(re.sub(r'(\.(constprop|isra|part)\.\d+)?(\+0)?$', '', x.split()[-1]) for x in rel(ins) if 'CALL26' in x or 'JUMP26' in x)
    c.update(re.sub(r'\.(constprop|isra|part)\.\d+', '', m.group(1)) for x in ins_(ins) for m in [re.match(r'bl\s+<([^>@]+)>', x)] if m)
    return c
def strs(ins):
    return Counter(t for x in rel(ins) for t in [x.split(' ', 1)[1]] if t.startswith("strb'") or t.startswith('strb"'))
def stores(ins):
    return Counter(m.group(1) for x in ins_(ins) for m in [re.match(r'(str[bh]?|stur[bh]?|stp)\s+[wx]\w+, (?:[wx]\w+, )?\[(?!sp)', x)] if m)
if mode == 'drv':
    if gone or new or chg != ['mcupm_eem_apply']:
        fail('gone %r, new %r, changed %r (only mcupm_eem_apply may change)' % (gone, new, chg))
    A_, B_ = a['mcupm_eem_apply'], b['mcupm_eem_apply']
    d = [(x, y) for x, y in zip(A_, B_) if x != y]
    if len(A_) != len(B_) or len(d) != 1 or not re.match(r'(add|cmp)\s', d[0][0]) or d[0][1] != d[0][0].replace('#0x10', '#0x20') or '#0x10' not in d[0][0]:
        fail('mcupm_eem_apply differs from 28a beyond the bound immediate: %r' % d[:4])
    print('driver.o vs 28a: %d functions identical (normalized; incl. mcupm_ipi, mcupm_dvfs_ipi, mcupm_write_tables paths, csram_intact, the probe); '
          'only mcupm_eem_apply (eem_tbl_check inlined) differs, by one instruction: "%s" -> "%s" (EEM_MAX_DROP_STEPS 16 -> 32)' % (len(same), d[0][0], d[0][1]))
    sys.exit(0)
# eem
OLDS = {"strb'%s seg%d VDESIGN30 0x%08x at a LIMITVALS bound'": "strb'%s seg%d VDESIGN30 0x%08x byte at/past LIMITVALS VMIN/VMAX (not a bound, no effect on apply)'",
        "strb'an effective voltage more than 100 mV under nominal'": "strb'an effective voltage more than 200 mV under nominal'"}
ALLOWED = {'eem_apply_refusal', 'eem_report', 'mcupm_eem_run', 'mcupm_eem_show', 'mcupm_eem_effective', 'eem_init02_det', 'eem_hw', 'eem_clamp'}
newi = [f for f in new if re.sub(r'\.(constprop|isra|part)\.\d+$', '', f) != 'eem_info']
if gone or newi or len(new) != 1:
    fail('gone %r, new %r (only eem_info may be added)' % (gone, new))
bad, expl = [], []
for f in chg:
    if f not in ALLOWED:
        bad.append('%s (not on the list)' % f); continue
    A_, B_ = a[f], b[f]
    ca, cb = calls(A_), calls(B_)
    k = ca['eem_note'] - cb['eem_note']
    # eem_report gains the INFO loop: one more eem_out call
    want = ca - Counter({'eem_note': k}) + Counter({'eem_info': k}) + (Counter({'eem_out': 1}) if f == 'eem_report' else Counter())
    if cb != want or k < 0:
        bad.append('%s (calls %r -> %r)' % (f, dict(ca - cb), dict(cb - ca))); continue
    sa = Counter({OLDS.get(s, s): n for s, n in strs(A_).items()})
    sbb = strs(B_)
    extra = sbb - sa
    # eem_report gains the INFO loop: it reuses the "%s" format already referenced; no new text
    if sa != sbb and not (f == 'eem_report' and not (sa - sbb) and set(extra) <= set(sa)):
        bad.append('%s (strings %r -> %r)' % (f, dict(sa - sbb), dict(extra))); continue
    if stores(A_) != stores(B_):
        bad.append('%s (stores %r -> %r)' % (f, dict(stores(A_)), dict(stores(B_)))); continue
    if f == 'eem_apply_refusal':
        d = [(x, y) for x, y in zip(ins_(A_), ins_(B_)) if x != y]
        if len(ins_(A_)) != len(ins_(B_)) or len(d) != 1 or d[0][1] != d[0][0].replace('#0x10', '#0x20'):
            bad.append('%s (instructions %r)' % (f, d[:3])); continue
    expl.append('%s (%s)' % (f, ('eem_note -> eem_info x%d; ' % k if k else '') + 'same strings after the 100 -> 200 mV / LIMITVALS-INFO texts, same stores'))
if bad:
    fail('changed without the evidence: %r' % bad)
# the bound itself: the clamp's 100000 uV text argument and #0x10 compare are gone from mcupm_eem_run (eem_clamp inlined), the 200 mV ones there
r = b.get('mcupm_eem_run', []) + b.get('eem_clamp', [])
ra = a.get('mcupm_eem_run', []) + a.get('eem_clamp', [])
if not any(re.match(r'movk?\s+w\d+, #0xd40\b', x) for x in r) or any(re.match(r'mov\s+w\d+, #0x86a0\b', x) for x in r):
    fail('the FALLBACK text argument 200000 uV (0x30d40) not found in the clamp / 100000 uV (0x186a0) still there')
# the two compares of the clamp (cand + MAX_DROP < nom, with cand = raw + 64 + guard folded in: #0x50 = 64 + 16; and
# eff + MAX_DROP < nom): 28a's #0x10 / #0x50 forms gone, 31's #0x20 / #0x60 forms present, nowhere else changed in kind
lost, got = Counter(ins_(ra)) - Counter(ins_(r)), Counter(ins_(r)) - Counter(ins_(ra))
bnd = lambda c, imms: sorted(x for x in c.elements() if re.match(r'add\s+w\d+, w\d+, #0x(%s)$' % imms, x))
if bnd(lost, '10|50') != ['add\tw1, w2, #0x50', 'add\tw1, w4, #0x10'] or bnd(got, '20|60') != ['add\tw1, w2, #0x60', 'add\tw1, w4, #0x20'] \
        or bnd(lost, '20|60') or bnd(got, '10|50'):
    fail('clamp bound instructions: lost %r, got %r' % (bnd(lost, '10|20|50|60'), bnd(got, '10|20|50|60')))
print('EEM object vs 28a: %d functions identical (normalized, cut at symbol size); new: %s; changed with the evidence: %s'
      % (len(same), ' '.join(new), '; '.join(expl)))
print('  bound in the inlined clamp (mcupm_eem_run): add w1, w4, #0x10 -> #0x20 and add w1, w2, #0x50 -> #0x60 (64 + 16 -> 64 + 32 steps), FALLBACK text argument 100000 -> 200000 uV; eem_apply_refusal: one immediate #0x10 -> #0x20')
