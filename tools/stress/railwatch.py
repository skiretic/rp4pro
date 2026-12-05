#!/usr/bin/env python3
"""railwatch.py SECONDS [HZ] [--pmic] [--all]   (on the handheld, root, debugfs mounted)

Does the MCUPM firmware keep each CPU rail at or above the table voltage of the OPPs it runs?

Samples debugfs mtk-mcupm-cpufreq/csram (plain reads of the shared SRAM, no PMIC access, no write):
current OPP index of LL, L, B, CCI (+0x354), requested index (+0x37c) and the firmware's own rail
values (+0x32c: vproc2, vproc1, vsram2, vsram1, 10 uV).  The need of a rail is the highest table
voltage among its domains: vproc1 = L + B (cpu4-7), vproc2 = LL + CCI (cpu0-3).  With --pmic it also
reads the `state` file once per second (MT6315 / MT6359P read-back, as rp4-cpufreq-test does).

A sample is taken in one read of about 0.1 ms, the firmware changes OPPs on a 1 ms tick, so a few
samples land inside a transition (shown as "in transition": requested != current on that rail).
What matters is margin < 0 OUTSIDE transitions, and by how much.

The table is the one the firmware was handed: the voltage field of the OPP table words in CSRAM
(+0x10 + 0x90 * domain + 4 * index, bits 27:16, 6.25 mV steps), read in the same sample.  With the
vmargin diagnostic of image 23v active (research/cpu-glitch.md section 6) that is the EFFECTIVE table,
not the stock one, and the summary says by how much it differs from stock FY_26G26G.  A CSRAM table
whose frequencies are not FY_26G26G's (driver not started, mode=0) is ignored: stock table.
So with a margin active, "below the table" while steady means the firmware has not taken the new
table (yet): change the OPP of that domain once and look again.
--all lists the lowest and highest rail voltage seen at every OPP, not only the ones below the table.
ASCII only.
"""
import os, re, sys, time

STEP = 6250  # uV
TBL = {  # vproc steps per OPP index 0..15 (drivers/cpufreq/mediatek-cpufreq-mcupm.c fy_26g26g)
    'LL': [160, 152, 149, 145, 141, 138, 134, 130, 123, 120, 117, 114, 110, 107, 104, 104],
    'L': [168, 165, 160, 155, 147, 143, 139, 135, 133, 130, 126, 120, 116, 111, 104, 104],
    'B': [168, 165, 161, 157, 151, 148, 144, 140, 137, 133, 128, 124, 120, 116, 111, 104],
    'CCI': [160, 160, 160, 155, 152, 150, 145, 139, 134, 130, 126, 121, 118, 115, 110, 104],
}
MHZ = {  # for recognising the table in CSRAM
    'LL': [2000, 1800, 1725, 1625, 1525, 1450, 1350, 1250, 1075, 1000, 925, 850, 750, 675, 600, 500],
    'L': [2600, 2507, 2354, 2200, 1985, 1855, 1740, 1624, 1537, 1451, 1335, 1162, 1046, 902, 700, 437],
    'B': [2600, 2529, 2410, 2292, 2127, 2032, 1938, 1820, 1745, 1632, 1482, 1370, 1258, 1108, 921, 659],
    'CCI': [1700, 1540, 1400, 1322, 1288, 1255, 1182, 1092, 1021, 949, 895, 824, 770, 716, 627, 520],
}
NAMES = ['LL', 'L', 'B', 'CCI']
D = os.environ.get('RAILWATCH_DIR', '/sys/kernel/debug/mtk-mcupm-cpufreq/')


def table(w):
    """(table in steps per domain, True if it is the table in CSRAM) from one csram sample"""
    t = {}
    for di, d in enumerate(NAMES):
        row = []
        for i in range(16):
            x = w.get(0x10 + 0x90 * di + 4 * i)
            if x is None or (x & 0xf000ffff) != MHZ[d][i]:
                return TBL, False
            row.append((x >> 16) & 0xfff)
        t[d] = row
    return t, True


def csram():
    w = {}
    with open(D + 'csram') as f:
        for line in f:
            m = re.match(r'([0-9a-f]{4}) = 0x([0-9a-f]{8})', line)
            if m:
                w[int(m.group(1), 16)] = int(m.group(2), 16)
    return w


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    secs = float(args[0]) if args else 30.0
    hz = float(args[1]) if len(args) > 1 else 20.0
    pmic = '--pmic' in sys.argv
    show_all = '--all' in sys.argv
    names = NAMES
    rails = {1: ('L', 'B'), 2: ('LL', 'CCI')}
    hist = {1: {}, 2: {}}          # margin (mV) -> count, steady samples only
    trans = {1: 0, 2: 0}
    worst = {1: None, 2: None}
    sram = {1: 10 ** 9, 2: 10 ** 9}  # lowest vsram - vproc seen (uV)
    low = []                       # examples below the table
    seen = {}                      # (domain, idx) -> [lowest, highest rail voltage seen while steady, table uV]
    tbls = []                      # distinct tables seen (normally one)
    from_csram = 0
    n = 0
    end = time.time() + secs
    nextp = time.time()
    while time.time() < end:
        w = csram()
        cur = {names[i]: w.get(0x354 + 4 * i, 99) & 0xff for i in range(4)}
        req = {names[i]: w.get(0x37c + 4 * i, 99) & 0xff for i in range(3)}
        v = {2: w.get(0x32c, 0) * 10, 1: w.get(0x330, 0) * 10}
        vs = {2: w.get(0x334, 0) * 10, 1: w.get(0x338, 0) * 10}
        if any(c > 15 for c in cur.values()):
            print('bad index in csram:', cur)
            return 1
        n += 1
        tbl, ours = table(w)
        from_csram += ours
        if tbl not in tbls:
            tbls.append(tbl)
        for r, doms in rails.items():
            need = max(tbl[d][cur[d]] for d in doms) * STEP
            moving = any(d in req and req[d] != cur[d] for d in doms)
            margin = (v[r] - need) // 1000
            sram[r] = min(sram[r], vs[r] - v[r])
            if moving:
                trans[r] += 1
            else:
                hist[r][margin] = hist[r].get(margin, 0) + 1
                for d in doms:
                    k = (d, cur[d])
                    e = seen.setdefault(k, [10 ** 9, 0, 0])
                    e[0] = min(e[0], v[r])
                    e[1] = max(e[1], v[r])
                    e[2] = max(e[2], tbl[d][cur[d]] * STEP)
            if worst[r] is None or margin < worst[r][0]:
                worst[r] = (margin, dict(cur), v[r], vs[r], moving)
            if margin < 0 and len(low) < 12:
                low.append('  vproc%d %d uV, need %d (%s), vsram %d, %s' % (
                    r, v[r], need, ' '.join('%s idx %d' % (d, cur[d]) for d in doms), vs[r],
                    'in transition' if moving else 'steady'))
        if pmic and time.time() >= nextp:
            nextp += 1.0
            with open(D + 'state') as f:
                for line in f:
                    if line.startswith('pmic') or line.startswith('RAIL'):
                        print(' ', line.strip())
        time.sleep(max(0.0, 1.0 / hz))
    print('%d samples in %.0f s' % (n, secs))
    if not n:
        return 1
    if from_csram != n:
        print('table: stock FY_26G26G for %d samples (the table in CSRAM is not the driver\'s)' % (n - from_csram))
    if len(tbls) > 1:
        print('table: CHANGED during the run (%d versions): margins below mix them, repeat the run' % len(tbls))
    last = tbls[-1]
    if last == TBL:
        print('table: CSRAM = stock FY_26G26G (no vmargin)' if from_csram else 'table: stock FY_26G26G')
    else:
        print('table: CSRAM differs from stock FY_26G26G (vmargin active); margins below are against the EFFECTIVE table:')
        for d in names:
            diff = [last[d][i] - TBL[d][i] for i in range(16)]
            print('  %-3s %s steps above stock (OPP 0..15), now uV: %s' % (
                d, ' '.join('%+d' % x for x in diff), ' '.join(str(x * STEP) for x in last[d])))
    try:
        with open(D + 'vmargin') as f:
            print('driver: ' + f.readline().strip())
    except OSError:
        pass
    for r in (1, 2):
        doms = '+'.join(rails[r])
        print('vproc%d (%s): %d steady samples, %d in transition; lowest vsram - vproc %d mV' % (
            r, doms, sum(hist[r].values()), trans[r], sram[r] // 1000))
        print('  margin to the table in mV (steady): ' + ' '.join(
            '%+d:%d' % (m, c) for m, c in sorted(hist[r].items())))
        if worst[r]:
            m, cur, v, vs, moving = worst[r]
            print('  worst %+d mV: vproc %d vsram %d uV at %s%s' % (
                m, v, vs, ' '.join('%s %d' % (d, cur[d]) for d in rails[r]), ' (in transition)' if moving else ''))
    print('lowest rail voltage seen per OPP while steady (table in brackets), %s:' % (
        'all OPPs seen, lowest..highest' if show_all else 'only entries below the table'))
    any_low = False
    for (d, i), (lo, hi, tv) in sorted(seen.items(), key=lambda x: (names.index(x[0][0]), x[0][1])):
        if lo < tv:
            any_low = True
        if show_all:
            print('  %s idx %d (%d MHz): %d..%d uV [%d]%s' % (d, i, MHZ[d][i], lo, hi, tv, ' BELOW' if lo < tv else ''))
        elif lo < tv:
            print('  %s idx %d: %d uV [%d]' % (d, i, lo, tv))
    if not any_low and not show_all:
        print('  none')
    if low:
        print('first samples below the table:')
        print('\n'.join(low))
    return 0


if __name__ == '__main__':
    sys.exit(main())
