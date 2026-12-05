#!/usr/bin/env python3
"""write-usb-image.py IMAGE root@HOST: write IMAGE to the USB disk /dev/sda on the handheld in 32 MiB ssh chunks
with retries, then read it back (direct I/O) and compare sha256. Refuses unless sda is a USB disk."""
import hashlib, subprocess, sys, time, os
img, host = sys.argv[1], sys.argv[2]
CH = 32 << 20
SSH = ['ssh', '-i', os.path.expanduser('~/.ssh/rp4pro_ed25519'), '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10',
       '-o', 'ServerAliveInterval=5', '-o', 'ServerAliveCountMax=6', host]
GUARD = '[ -b /dev/sda ] && readlink -f /sys/block/sda | grep -q "/usb1/" && ! grep -q "^/dev/sda" /proc/mounts || { echo "sda is not the USB disk"; exit 9; }; '
def rsh(cmd, data=None, tries=10):
    for n in range(tries):
        r = subprocess.run(SSH + [GUARD + cmd], input=data, capture_output=True)
        if r.returncode == 0:
            return r.stdout.decode().strip()
        if r.returncode == 9:
            sys.exit('STOP: ' + r.stdout.decode().strip())
        print('  retry %d: rc %d %s' % (n + 1, r.returncode, r.stderr.decode(errors='replace').strip()[-100:]), flush=True)
        time.sleep(2)
    sys.exit('giving up')
size = os.path.getsize(img); assert size % (1 << 20) == 0
print('image %d bytes (%d MiB); hashing' % (size, size >> 20), flush=True)
h = hashlib.sha256()
with open(img, 'rb') as f:
    for b in iter(lambda: f.read(1 << 20), b''):
        h.update(b)
want = h.hexdigest(); print('want sha256 ' + want, flush=True)
secs = int(rsh('cat /sys/block/sda/size'))
print('target /dev/sda: %d sectors; clearing the first and last 8 MiB' % secs, flush=True)
rsh('dd if=/dev/zero of=/dev/sda bs=1M count=8 conv=fsync status=none && dd if=/dev/zero of=/dev/sda bs=1M seek=%d count=8 conv=fsync status=none' % (secs // 2048 - 8))
t0 = time.time()
with open(img, 'rb') as f:
    off = 0
    while off < size:
        data = f.read(CH)
        rsh('dd of=/dev/sda bs=1M seek=%d conv=notrunc,fsync iflag=fullblock status=none' % (off >> 20), data)
        off += len(data)
        if off % (4 * CH) == 0 or off == size:
            print('  written %d of %d MiB (%.1f MiB/s)' % (off >> 20, size >> 20, (off >> 20) / (time.time() - t0)), flush=True)
for attempt in (1, 2, 3):
    print('read-back %d ...' % attempt, flush=True)
    got = rsh('sync; echo 3 > /proc/sys/vm/drop_caches; dd if=/dev/sda bs=1M count=%d iflag=direct status=none | sha256sum | cut -d" " -f1' % (size >> 20))
    print('got  sha256 ' + got, flush=True)
    if got == want:
        print(rsh('blockdev --rereadpt /dev/sda 2>&1; sleep 2; lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL /dev/sda'))
        print('IMAGE VERIFIED ON THE CARD'); sys.exit(0)
print('MISMATCH after 3 read-backs'); sys.exit(1)
