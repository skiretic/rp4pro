#!/usr/bin/env python3
"""mockdd.py: busybox-dd stand-in for the ufs-wproof.sh mock run (tools/ufs/mock/run-mock.sh), in the VM only.
Handles the forms the script uses: if= of= bs= count= skip= seek= iflag=direct oflag=direct[,seek_bytes]
conv=notrunc[,fsync].  /dev/sdc<N> partitions map onto the /dev/sdc backing file at their sysfs start; a write that
reaches /dev/sdc (directly or through a partition) outside LBA 206080..208127 is refused like the 28w guard: stderr
"dd: error writing '<of>': I/O error", one "write guard: refused opcode 0x2a to LUN 2" line in the mock dmesg, exit 1.
MOCK_BROKEN=1: the guard lets everything through.  MOCK_FLIP=1: the first write that contains the pattern text gets
one byte flipped on its way to the disk (a corrupting write path).  MOCK_ERRLINE=1: the first write that
reaches LUN 2 inside the window adds a UFS abort line to the mock dmesg."""
import os, sys
M = os.environ['MOCK']
FIRST, LAST = 206080, 208127


def num(s):
    mul = {'k': 1024, 'K': 1024, 'M': 1048576}
    return int(s[:-1]) * mul[s[-1]] if s[-1] in mul else int(s)


def resolve(path):
    """(backing file, byte offset, byte size or None, is the LUN-2 disk) for /dev/... paths"""
    n = os.path.basename(path)
    if path.startswith('/dev/sd') and n[3:].isdigit():
        disk = n[:3]
        start = int(open('/sys/class/block/%s/start' % n).read()) * 512
        size = int(open('/sys/class/block/%s/size' % n).read()) * 512
        return '/dev/' + disk, start, size, disk == 'sdc'
    return path, 0, None, path == '/dev/sdc'


a = dict(x.split('=', 1) for x in sys.argv[1:])
bs = num(a.get('bs', '512'))
count = int(a['count']) if 'count' in a else None
skip = int(a.get('skip', '0'))
seek = int(a.get('seek', '0'))
ofl = a.get('oflag', '').split(',')
src = a.get('if')
dst = a.get('of')
if src:
    sf, soff, ssize, _ = resolve(src)
    fi = open(sf, 'rb')
    fi.seek(soff + skip * bs)
    left = None if ssize is None else ssize - skip * bs
else:
    fi = sys.stdin.buffer
if dst:
    df, doff, _, lun2 = resolve(dst)
    if df.startswith('/dev/'):
        fo = open(df, 'r+b')
    else:
        fo = open(df, 'r+b' if 'notrunc' in a.get('conv', '') and os.path.exists(df) else 'wb')
    pos = doff + (seek if 'seek_bytes' in ofl else seek * bs)
else:
    fo = None
nin = nout = 0
while count is None or nin < count:
    if src and sf == '/dev/zero':
        d = b'\0' * bs
    else:
        d = fi.read(bs if left is None else max(0, min(bs, left)))
        if left is not None:
            left -= len(d)
    if not d:
        break
    nin += 1
    if fo is None:
        sys.stdout.buffer.write(d)
        nout += 1
        continue
    if 'direct' in ofl and (pos % 4096 or len(d) % 4096):
        sys.stderr.write("dd: error writing '%s': Invalid argument\n" % dst); sys.exit(1)
    if lun2 and os.environ.get('MOCK_BROKEN') != '1':
        lo, hi = pos // 4096, (pos + len(d) - 1) // 4096
        if lo < FIRST or hi > LAST:
            open(M + '/dmesg.log', 'a').write('ufshcd-mtk 11270000.ufshci: write guard: refused opcode 0x2a to LUN 2\n'
                                              'I/O error, dev sdc, sector %d op 0x1:(WRITE)\n' % (lo * 8))
            sys.stderr.write('%d+0 records in\n%d+0 records out\n' % (nin, nout))
            sys.stderr.write("dd: error writing '%s': I/O error\n" % dst); sys.exit(1)
    if lun2 and os.environ.get('MOCK_ERRLINE') == '1' and not os.path.exists(M + '/errline'):
        open(M + '/dmesg.log', 'a').write('ufshcd-mtk 11270000.ufshci: ufshcd_abort: Device abort task at tag 3\n')
        open(M + '/errline', 'w').close()
    if os.environ.get('MOCK_FLIP') == '1' and b'ufs write proof' in d and not os.path.exists(M + '/flipped'):
        d = bytearray(d); d[100] ^= 1; d = bytes(d); open(M + '/flipped', 'w').close()
    fo.seek(pos); fo.write(d); pos += len(d); nout += 1
if fo:
    fo.flush(); os.fsync(fo.fileno())
sys.stderr.write('%d+0 records in\n%d+0 records out\n' % (nin, nout))
