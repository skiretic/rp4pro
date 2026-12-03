#!/usr/bin/env python3
"""List enabled DT nodes whose compatible strings occur in a kernel image.

usage: fdt_bindable.py DTB VMLINUX_STRINGS_FILE
Output: one line per node: <path>\t<label-or-->\t<matched compatible>\t<power-domains?>
A string hit means a built-in driver *may* bind (false positives possible).
"""
import struct, sys

def nodes(dtb):
    d = open(dtb, 'rb').read()
    magic, tot, off_struct, off_str = struct.unpack_from('>4I', d, 0)
    assert magic == 0xd00dfeed
    p = off_struct
    stack = []
    cur = None
    out = []
    while True:
        tok, = struct.unpack_from('>I', d, p); p += 4
        if tok == 1:  # BEGIN_NODE
            e = d.index(b'\0', p)
            name = d[p:e].decode()
            p = (e + 4) & ~3
            path = '/'.join(n for n, _ in stack) + '/' + name if stack else '/'
            if path.startswith('//'):
                path = path[1:]
            cur = {'path': path, 'props': {}}
            stack.append((name, cur))
            out.append(cur)
        elif tok == 2:  # END_NODE
            stack.pop()
        elif tok == 3:  # PROP
            ln, nameoff = struct.unpack_from('>II', d, p); p += 8
            val = d[p:p + ln]; p = (p + ln + 3) & ~3
            pname = d[off_str + nameoff:d.index(b'\0', off_str + nameoff)].decode()
            stack[-1][1]['props'][pname] = val
        elif tok == 4:
            continue
        elif tok == 9:
            break
    return out

def avail(n, bypath):
    # a node is enabled only if it and all ancestors are
    parts = n['path'].split('/')
    for i in range(1, len(parts) + 1):
        pp = '/'.join(parts[:i]) or '/'
        a = bypath.get(pp)
        if a is None:
            continue
        st = a['props'].get('status')
        if st is not None and st.rstrip(b'\0') not in (b'okay', b'ok'):
            return False
    return True

def main():
    ns = nodes(sys.argv[1])
    bypath = {n['path']: n for n in ns}
    strs = set(open(sys.argv[2], 'rb').read().decode('latin1').split('\n'))
    for n in ns:
        c = n['props'].get('compatible')
        if not c or not avail(n, bypath):
            continue
        comps = [x.decode('latin1') for x in c.split(b'\0') if x]
        hit = [x for x in comps if x in strs]
        if hit:
            pd = 'PD' if 'power-domains' in n['props'] else '-'
            print('%s\t%s\t%s' % (n['path'], ','.join(hit), pd))

if __name__ == '__main__':
    main()
