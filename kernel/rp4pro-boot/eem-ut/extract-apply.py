# extract-apply.py eem.c mcupm.c: the 28a apply logic for the host test (apply-ut.c), taken from the kernel source
# itself: the EEM object's constants/types + eem_interp, eem_segments, eem_clamp, eem_apply_refusal,
# mcupm_eem_effective; the driver's limits, fy_26g26g and eem_tbl_check.
import re, sys
e = open(sys.argv[1]).read(); m = open(sys.argv[2]).read()
def func(src, name):
    mm = re.search(r'\n((?:static )?[^\n;]*\b' + name + r'\([^{;]*\)\n\{)', src)
    start = mm.start(1); i = src.index('{', start); depth = 0
    for j in range(i, len(src)):
        if src[j] == '{': depth += 1
        elif src[j] == '}':
            depth -= 1
            if depth == 0: return src[start:j + 1] + '\n'
def define(src, name):
    return re.search(r'^#define\s+' + name + r'\b.*$', src, re.M).group(0) + '\n'
out = e[e.index('#define EEM_NR_DVFS'):e.index('static void __printf(3, 4) eem_note')]
for f in ['eem_interp', 'eem_segments', 'eem_clamp', 'eem_apply_refusal', 'mcupm_eem_effective']:
    out += func(e, f)
for d in ['NR_FREQ', 'NR_DVFS', 'MIN_VPROC_VOLT', 'MAX_VPROC_VOLT', 'EEM_MAX_DROP_STEPS', 'EEM_FLOOR_VOLT']:
    out += define(m, d)
a = m.index('static const u16 fy_26g26g'); b = m.index('};', a) + 2
out += m[a:b] + '\n'
out += func(m, 'eem_tbl_check')
print(out)
