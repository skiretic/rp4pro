#!/usr/bin/env python3
"""funccmp.py <a.o> <b.o> [old|new ...]: compare two builds of one object function by function (image 28w build check).
For every function symbol in the code sections, the instruction words and the relocations (type + target + addend)
are compared.  A relocation into a merged string section (.rodata.str*) is compared by the string it points at,
not by its offset (adding one string moves the offsets of the others); in a linked module, whose .rodata holds the
strings too, a .rodata target that is not a string is compared by the 32 bytes at it.  Prints 'same N', then one line per function
that differs or exists in only one object.  Each old|new pair is applied to the strings of <b.o> first (release
and marker strings of the base build)."""
import os, re, subprocess, sys, tempfile


def strsecs(path):
    secs = {}
    names = []
    for l in subprocess.run(['readelf', '-SW', path], capture_output=True, text=True, check=True).stdout.splitlines():
        m = re.match(r'\s*\[\s*\d+\]\s+(\.rodata(?:\.str\S*)?)\s', l)
        if m:
            names.append(m.group(1))
    for n in names:
        fd, t = tempfile.mkstemp(); os.close(fd)
        subprocess.run(['objcopy', '-O', 'binary', '--only-section=' + n, path, t], check=True)
        secs[n] = open(t, 'rb').read(); os.unlink(t)
    return secs


def norm(target, ss, subs=()):
    m = re.match(r'^(\.rodata(?:\.str[^+]*)?)(?:\+0x([0-9a-f]+))?$', target)
    if not m or m.group(1) not in ss:
        return target
    d = ss[m.group(1)]; o = int(m.group(2) or '0', 16)
    e = d.find(b'\0', o)
    t = d[o:e if e >= 0 else len(d)]
    # .rodata.str*: always a string; .rodata (a linked module merges the strings into it): only where the target is
    # the start of a printable NUL-terminated string, else the offset is kept
    if m.group(1) != '.rodata' or (e > o and (o == 0 or d[o - 1] == 0) and all(32 <= c < 127 or c in (9, 10) for c in t)):
        for o_, n_ in subs:
            t = t.replace(o_, n_)
        return 'str:' + repr(t)
    # other .rodata data (tables after the strings move with them): compared by the 32 bytes it points at
    return 'data:' + d[o:o + 32].hex()


def funcs(path, subs=()):
    ss = strsecs(path)
    out = subprocess.run(['objdump', '-dr', path], capture_output=True, text=True, check=True).stdout
    f = {}; cur = None; sec = None
    for l in out.splitlines():
        m = re.match(r'^Disassembly of section (\S+):$', l)
        if m:
            sec = m.group(1); continue
        m = re.match(r'^[0-9a-f]+ <(.+)>:$', l)
        if m:
            cur = sec + ':' + m.group(1); f[cur] = []; continue
        m = re.match(r'^\s+[0-9a-f]+:\s+R_AARCH64_(\S+)\s+(\S+)$', l)
        if m and cur:
            f[cur].append('R ' + m.group(1) + ' ' + norm(m.group(2), ss, subs)); continue
        m = re.match(r'^\s*[0-9a-f]+:\t([0-9a-f ]+?) \t', l)
        if m and cur:
            f[cur].append(m.group(1))
    return f


subs = [tuple(x.encode() for x in a.split('|', 1)) for a in sys.argv[3:]]
a, b = funcs(sys.argv[1]), funcs(sys.argv[2], subs)
same = 0
for k in sorted(set(a) | set(b)):
    if k not in a:
        print('only in', sys.argv[2], k)
    elif k not in b:
        print('only in', sys.argv[1], k)
    elif a[k] != b[k]:
        print('differs', k, '(%d vs %d lines)' % (len(a[k]), len(b[k])))
    else:
        same += 1
print('same', same)
