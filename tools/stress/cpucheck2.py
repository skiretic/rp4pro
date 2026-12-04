#!/usr/bin/env python3
# cpucheck2.py SECONDS [SLEEP_MS]: many tiny OpenSSL digest calls per wake-up, one pinned process per CPU.
# Counts wrong results and exceptions (e.g. hashlib "ValueError: no reason supplied" = OpenSSL call failed).
import hashlib, os, sys, time, zlib
secs = float(sys.argv[1]); sleep_ms = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
def work(buf, a, e, m):
    out = []
    for i in range(16):
        out.append(hashlib.sha256(buf[i:i + 512]).digest()); out.append(hashlib.sha512(buf[i:i + 512]).digest())
    out.append(zlib.crc32(buf)); out.append(pow(a, e, m))
    return out
def child(cpu):
    os.sched_setaffinity(0, {cpu})
    buf = bytes((i * 131 + cpu) & 255 for i in range(4096))
    m = (1 << 255) - 19; a = int.from_bytes(buf[:32], 'big') % m; e = int.from_bytes(buf[32:64], 'big')
    ref = work(buf, a, e, m)
    assert ref == work(buf, a, e, m) == work(buf, a, e, m)
    n = bad = exc = 0; msgs = {}; end = time.time() + secs
    while time.time() < end:
        n += 1
        try:
            if work(buf, a, e, m) != ref:
                bad += 1
        except Exception as x:
            exc += 1; k = '%s: %s' % (type(x).__name__, x); msgs[k] = msgs.get(k, 0) + 1
        time.sleep(sleep_ms / 1000)
    print('cpu%d: %d bursts, %d wrong, %d exceptions %s' % (cpu, n, bad, exc, msgs or ''), flush=True)
pids = []
for cpu in sorted(os.sched_getaffinity(0)):
    p = os.fork()
    if p == 0:
        try:
            child(cpu)
        finally:
            os._exit(0)
    pids.append(p)
for p in pids:
    os.waitpid(p, 0)
