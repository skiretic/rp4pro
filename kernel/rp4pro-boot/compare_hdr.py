#!/usr/bin/env python3
import sys, hashlib
sys.path.insert(0, sys.argv[3])
from bootimg_v2 import parse
a, da = parse(sys.argv[1]); b, db = parse(sys.argv[2])
skip = {'_sections', '_file_size'}
for k in a:
    if k in skip: continue
    st = 'same' if a[k] == b[k] else 'DIFF'
    fmt = lambda v: hex(v) if isinstance(v, int) else repr(v)
    print('%-22s %-5s stock=%s new=%s' % (k, st, fmt(a[k]), fmt(b[k])))
oa, na = a['_sections']['dtb']; ob, nb = b['_sections']['dtb']
print('dtb section bytes      %s (sha256 %s)' % ('IDENTICAL' if da[oa:oa+na] == db[ob:ob+nb] else 'DIFFERENT',
      hashlib.sha256(db[ob:ob+nb]).hexdigest()[:16]))
print('new kernel gzip FLG    0x%02x (FNAME bit %s)' % (db[b['_sections']['kernel'][0]+3], 'set' if db[b['_sections']['kernel'][0]+3] & 8 else 'clear'))
print('new file size          %d' % len(db))
