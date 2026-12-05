#!/usr/bin/env python3
"""simdscan.py <obj>...: count instructions whose operands name an FP/SIMD register (v/q/d/s/h/b + number).
Branch and address-forming instructions are skipped (their operands are hex addresses such as d48)."""
import re, subprocess, sys
SKIP = re.compile(r'^(b|bl|cbz|cbnz|tbz|tbnz|adr|adrp|b\.\w+)$')
REG = re.compile(r'(?<![\w.#])([vqdshb]\d{1,2})(?![\w])')
for f in sys.argv[1:]:
    out = subprocess.run(['aarch64-linux-gnu-objdump', '-d', '--no-show-raw-insn', f], capture_output=True, text=True).stdout
    n = 0; first = None
    for line in out.splitlines():
        p = line.split('\t')
        if len(p) < 3 or SKIP.match(p[1].strip()):
            continue
        ops = re.split(r'//|<', p[2])[0]
        if REG.search(ops):
            n += 1
            first = first or (p[1].strip() + ' ' + ops.strip())
    print(n, f, '| first:', first)
