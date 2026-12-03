#!/usr/bin/env python3
"""Convert binary PPM (P6) files to PNG with the Python stdlib only. Usage: ppm2png.py in.ppm out.png"""
import sys, zlib, struct
def conv(src, dst):
    d = open(src, 'rb').read()
    parts, pos = [], 0
    while len(parts) < 4:
        while d[pos:pos+1].isspace(): pos += 1
        e = pos
        while not d[e:e+1].isspace(): e += 1
        parts.append(d[pos:e]); pos = e
    pos += 1
    w, h = int(parts[1]), int(parts[2])
    px = d[pos:pos + w*h*3]
    raw = b''.join(b'\0' + px[y*w*3:(y+1)*w*3] for y in range(h))
    chunk = lambda t, b: struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b) & 0xffffffff)
    open(dst, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                          + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
if __name__ == '__main__':
    conv(sys.argv[1], sys.argv[2])
