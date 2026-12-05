#!/usr/bin/env python3
"""wpstores.py <obj.o|.ko> [sym ...]: every store the code makes to the UFS write-guard parameters, decoded from
the disassembly (image 28w build check, check23w.sh).

Default symbols: wp_guard conservative_pm wp_lun wp_first_lba wp_last_lba.  Prints one line per store:
    <function> <symbol> <value|?> <bytes>
value = the stored constant when the source register holds a known constant (mov/movz/movn/movk/orr-from-zr/add
chains, wzr/xzr = 0), else '?'.  Addresses are resolved from the relocations (adrp + add/ldr/str LO12, section +
addend) and base registers with immediate offsets.  Registers x0-x18 are forgotten after every call.  Anything the
decoder does not model makes the destination register unknown, so a value is only printed when it is certain for
that straight-line path.  A store to a guard symbol through an unknown base is printed as '<unknown address>' lines
in the summary (count of stores whose address could not be resolved)."""
import re, subprocess, sys

OBJDUMP = 'objdump'


def symbols(path):
    secs = {}
    for l in subprocess.run(['readelf', '-SW', path], capture_output=True, text=True, check=True).stdout.splitlines():
        m = re.match(r'\s*\[\s*(\d+)\]\s+(\S+)', l)
        if m:
            secs[m.group(1)] = m.group(2)
    syms = {}
    for l in subprocess.run(['readelf', '-sW', path], capture_output=True, text=True, check=True).stdout.splitlines():
        p = l.split()
        if len(p) >= 8 and p[0].endswith(':') and p[6].isdigit():
            syms.setdefault(p[7], []).append((secs.get(p[6]), int(p[1], 16), int(p[2], 0) if p[2].isdigit() else int(p[2], 16)))
    return syms


def regname(r):
    r = r.strip()
    if r in ('wzr', 'xzr'):
        return 'zr'
    m = re.match(r'^[wx](\d+)$', r)
    return 'x' + m.group(1) if m else None


def imm(s):
    s = s.strip().lstrip('#')
    return int(s, 0)


def main():
    path = sys.argv[1]
    want = sys.argv[2:] or ['wp_guard', 'conservative_pm', 'wp_lun', 'wp_first_lba', 'wp_last_lba']
    syms = symbols(path)
    targets = {}
    for s in want:
        loc = [x for x in syms.get(s, []) if x[0]]
        if len(loc) != 1:
            sys.exit('FAIL: symbol %s: %s' % (s, loc))
        sec, val, size = loc[0]
        targets[(sec, val)] = (s, size)
    out = subprocess.run([OBJDUMP, '-dr', path], capture_output=True, text=True, check=True).stdout
    # instructions with their relocation (the line after)
    insns = []
    func = None
    for l in out.splitlines():
        m = re.match(r'^[0-9a-f]+ <(.+)>:$', l)
        if m:
            func = m.group(1)
            insns.append(('FUNC', func))
            continue
        m = re.match(r'^\s+([0-9a-f]+):\s+R_AARCH64_(\S+)\s+(\S+)$', l)
        if m and insns and insns[-1][0] == 'I':
            insns[-1][4].append((m.group(2), m.group(3)))
            continue
        m = re.match(r'^\s*([0-9a-f]+):\t([0-9a-f]{8}) \t(\S+)\s*(.*)$', l)
        if m and func:
            ops = re.split(r'\s*//', m.group(4))[0].strip()
            ops = re.sub(r'\s*<[^>]*>$', '', ops)
            insns.append(('I', func, m.group(3), ops, []))

    def reltarget(rel):
        t = rel[1]
        m = re.match(r'^(.+?)(?:\+0x([0-9a-f]+))?$', t)
        name, add = m.group(1), int(m.group(2) or '0', 16)
        if name.startswith('.'):
            return (name, add)
        loc = [x for x in syms.get(name, []) if x[0]]
        if len(loc) == 1:
            return (loc[0][0], loc[0][1] + add)
        return None

    regs = {}
    stores = []
    unresolved = 0
    for ins in insns:
        if ins[0] == 'FUNC':
            regs = {}
            continue
        _, func, mn, ops, rels = ins
        args = [a.strip() for a in re.split(r',(?![^\[]*\])', ops)] if ops else []
        if mn in ('bl', 'blr', 'blraa', 'blraaz', 'blrab', 'blrabz'):
            for i in range(19):
                regs.pop('x%d' % i, None)
            regs.pop('x30', None)
            continue
        if mn in ('str', 'strb', 'strh', 'stur', 'sturb', 'sturh', 'stp'):
            nb = {'str': None, 'stur': None, 'strb': 1, 'sturb': 1, 'strh': 2, 'sturh': 2, 'stp': None}[mn]
            srcs = args[:2] if mn == 'stp' else args[:1]
            memop = args[2] if mn == 'stp' else args[1]
            m = re.match(r'^\[(\w+)(?:,\s*#(-?(?:0x)?[0-9a-f]+))?\]!?$', memop)
            addr = None
            if m:
                off = int(m.group(2), 0) if m.group(2) else 0
                lo = [r for r in rels if r[0].startswith('LDST')]
                if lo:
                    addr = reltarget(lo[0])
                else:
                    b = regs.get(regname(m.group(1)) or m.group(1))
                    if b and b[0] == 'addr':
                        addr = (b[1], b[2] + off)
            for k, src in enumerate(srcs):
                w = nb or (4 if src.startswith('w') else 8)
                a = (addr[0], addr[1] + k * w) if addr else None
                if a is None:
                    unresolved += 1
                    continue
                for (sec, val), (name, size) in targets.items():
                    if a[0] == sec and val <= a[1] < val + max(size, 1):
                        r = regname(src)
                        v = 0 if r == 'zr' else (regs.get(r, ('?',))[1] if regs.get(r, ('?',))[0] == 'const' else '?')
                        if v != '?':
                            v &= (1 << (8 * w)) - 1
                        stores.append((func, name, v, w, a[1] - val))
            if m and memop.endswith('!'):
                regs.pop(regname(m.group(1)), None)
            continue
        if not args:
            continue
        d = regname(args[0])
        if d is None or d == 'zr':
            continue
        wide = args[0].startswith('x')
        mask = (1 << 64) - 1 if wide else (1 << 32) - 1
        newv = None
        try:
            if mn in ('mov', 'movz') and len(args) == 2 and args[1].startswith('#'):
                newv = ('const', imm(args[1]) & mask)
            elif mn == 'mov' and len(args) == 2 and regname(args[1]):
                s = regname(args[1])
                newv = ('const', 0) if s == 'zr' else regs.get(s)
                if newv and newv[0] == 'const':
                    newv = ('const', newv[1] & mask)
            elif mn == 'movn' and len(args) >= 2:
                sh = imm(args[2].split('#')[1]) if len(args) > 2 else 0
                newv = ('const', ~(imm(args[1]) << sh) & mask)
            elif mn == 'movk' and len(args) >= 2:
                sh = imm(args[2].split('#')[1]) if len(args) > 2 else 0
                o = regs.get(d)
                if o and o[0] == 'const':
                    newv = ('const', ((o[1] & ~(0xffff << sh)) | (imm(args[1]) << sh)) & mask)
            elif mn == 'adrp':
                lo = [r for r in rels if r[0].startswith('ADR_PREL_PG_HI21')]
                t = reltarget(lo[0]) if lo else None
                newv = ('page', t[0], t[1]) if t else None
            elif mn == 'add' and len(args) == 3 and args[2].startswith('#'):
                lo = [r for r in rels if r[0].startswith('ADD_ABS_LO12')]
                if lo:
                    t = reltarget(lo[0])
                    newv = ('addr', t[0], t[1]) if t else None
                else:
                    s = regs.get(regname(args[1]))
                    if s and s[0] == 'const':
                        newv = ('const', (s[1] + imm(args[2])) & mask)
                    elif s and s[0] == 'addr':
                        newv = ('addr', s[1], s[2] + imm(args[2]))
            elif mn == 'orr' and len(args) == 3 and regname(args[1]) == 'zr' and args[2].startswith('#'):
                newv = ('const', imm(args[2]) & mask)
        except (ValueError, IndexError):
            newv = None
        if newv is None:
            regs.pop(d, None)
        else:
            regs[d] = newv
        if mn == 'ldp' and len(args) > 1 and regname(args[1]):
            regs.pop(regname(args[1]), None)
    for f, n, v, w, o in stores:
        print(f, n, v if v == '?' else hex(v), w, ('+%d' % o) if o else '')
    print('stores to the guard parameters: %d; stores with an unresolved address in the object: %d' % (len(stores), unresolved))


main()
