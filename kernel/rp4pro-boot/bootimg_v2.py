#!/usr/bin/env python3
"""Parse an Android boot image header v2 (and optionally extract sections).

usage: bootimg_v2.py IMG [--extract DIR]
Prints every header field; with --extract writes kernel/ramdisk/second/
recovery_dtbo/dtb section payloads to DIR.
"""
import struct, sys, os, json

def parse(path):
    d = open(path, 'rb').read()
    if d[:8] != b'ANDROID!':
        raise SystemExit('not an Android boot image')
    f = {}
    (f['kernel_size'], f['kernel_addr'], f['ramdisk_size'], f['ramdisk_addr'],
     f['second_size'], f['second_addr'], f['tags_addr'], f['page_size'],
     f['header_version'], f['os_version_raw']) = struct.unpack_from('<10I', d, 8)
    f['name'] = d[48:64].rstrip(b'\0').decode('latin1')
    cmd = d[64:64 + 512]
    f['id'] = d[576:608].hex()
    extra = d[608:608 + 1024]
    f['cmdline'] = (cmd.rstrip(b'\0') + extra.rstrip(b'\0')).decode('latin1') \
        if extra.rstrip(b'\0') else cmd.rstrip(b'\0').decode('latin1')
    f['recovery_dtbo_size'], f['recovery_dtbo_offset'], f['header_size'] = \
        struct.unpack_from('<IQI', d, 1632)
    f['dtb_size'], f['dtb_addr'] = struct.unpack_from('<IQ', d, 1648)
    v = f['os_version_raw']
    a, b, c = (v >> 25) & 0x7f, (v >> 18) & 0x7f, (v >> 11) & 0x7f
    y, m = ((v & 0x7ff) >> 4) + 2000, v & 0xf
    f['os_version'] = '%d.%d.%d' % (a, b, c)
    f['os_patch_level'] = '%d-%02d' % (y, m)
    p = f['page_size']
    def pages(n): return (n + p - 1) // p
    off = p
    sec = {}
    for name in ('kernel', 'ramdisk', 'second', 'recovery_dtbo', 'dtb'):
        n = f[name + '_size']
        sec[name] = (off, n)
        off += pages(n) * p
    f['_sections'] = sec
    f['_file_size'] = len(d)
    f['_header_raw_tail_nonzero'] = any(d[1660:p])
    return f, d

def main():
    f, d = parse(sys.argv[1])
    show = {k: (hex(v) if isinstance(v, int) and k.endswith(('addr', 'raw')) else v)
            for k, v in f.items()}
    print(json.dumps(show, indent=1, default=str))
    if len(sys.argv) > 3 and sys.argv[2] == '--extract':
        out = sys.argv[3]
        os.makedirs(out, exist_ok=True)
        for name, (o, n) in f['_sections'].items():
            if n:
                open(os.path.join(out, name), 'wb').write(d[o:o + n])

if __name__ == '__main__':
    main()
