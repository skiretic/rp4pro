#!/usr/bin/env python3
"""railwatch.py SECONDS [HZ] [--pmic]   (on the handheld, root, debugfs mounted)

Does the MCUPM firmware keep each CPU rail at or above the stock table voltage of the OPPs it runs?

Samples debugfs mtk-mcupm-cpufreq/csram (plain reads of the shared SRAM, no PMIC access, no write):
current OPP index of LL, L, B, CCI (+0x354), requested index (+0x37c) and the firmware's own rail
values (+0x32c: vproc2, vproc1, vsram2, vsram1, 10 uV).  The need of a rail is the highest table
voltage among its domains: vproc1 = L + B (cpu4-7), vproc2 = LL + CCI (cpu0-3).  With --pmic it also
reads the `state` file once per second (MT6315 / MT6359P read-back, as rp4-cpufreq-test does).

A sample is taken in one read of about 0.1 ms, the firmware changes OPPs on a 1 ms tick, so a few
samples land inside a transition (shown as "in transition": requested != current on that rail).
What matters is margin < 0 OUTSIDE transitions, and by how much.  Table = FY_26G26G (the driver's).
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
D = os.environ.get('RAILWATCH_DIR', '/sys/kernel/debug/mtk-mcupm-cpufreq/')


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
    names = ['LL', 'L', 'B', 'CCI']
    rails = {1: ('L', 'B'), 2: ('LL', 'CCI')}
    hist = {1: {}, 2: {}}          # margin (mV) -> count, steady samples only
    trans = {1: 0, 2: 0}
    worst = {1: None, 2: None}
    sram = {1: 10 ** 9, 2: 10 ** 9}  # lowest vsram - vproc seen (uV)
    low = []                       # examples below the table
    seen = {}                      # (domain, idx) -> lowest rail voltage seen while steady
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
        for r, doms in rails.items():
            need = max(TBL[d][cur[d]] for d in doms) * STEP
            moving = any(d in req and req[d] != cur[d] for d in doms)
            margin = (v[r] - need) // 1000
            sram[r] = min(sram[r], vs[r] - v[r])
            if moving:
                trans[r] += 1
            else:
                hist[r][margin] = hist[r].get(margin, 0) + 1
                for d in doms:
                    k = (d, cur[d])
                    seen[k] = min(seen.get(k, 10 ** 9), v[r])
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
    print('lowest rail voltage seen per OPP while steady (table in brackets), only entries below the table:')
    any_low = False
    for (d, i), val in sorted(seen.items()):
        if val < TBL[d][i] * STEP:
            any_low = True
            print('  %s idx %d: %d uV [%d]' % (d, i, val, TBL[d][i] * STEP))
    if not any_low:
        print('  none')
    if low:
        print('first samples below the table:')
        print('\n'.join(low))
    return 0


if __name__ == '__main__':
    sys.exit(main())
