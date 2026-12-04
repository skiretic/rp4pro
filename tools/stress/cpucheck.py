#!/usr/bin/env python3
# cpucheck.py SECONDS [SLEEP_MS]: bursty known-answer compute test, one process per CPU.
# Each burst: sha256 + sha512 + blake2b + crc32 over 256 KiB and one 2048-bit modexp; compared with a
# reference computed 3 times at start. Sleeps between bursts so schedutil keeps changing the OPP.
import hashlib, os, sys, time, zlib
secs = float(sys.argv[1]); sleep_ms = float(sys.argv[2]) if len(sys.argv) > 2 else 15.0
def work(buf, a, e, m):
    return (hashlib.sha256(buf).digest(), hashlib.sha512(buf).digest(), hashlib.blake2b(buf).digest(),
            zlib.crc32(buf), pow(a, e, m))
def child(cpu):
    os.sched_setaffinity(0, {cpu})
    buf = bytes((i * 131 + cpu) & 255 for i in range(256 * 1024))
    m = (1 << 2048) - 1942289; a = int.from_bytes(buf[:256], 'big') % m; e = int.from_bytes(buf[256:512], 'big')
    refs = [work(buf, a, e, m) for _ in range(3)]
    if not (refs[0] == refs[1] == refs[2]):
        print('cpu%d: REFERENCE UNSTABLE' % cpu, flush=True)
    ref = refs[0]; n = bad = 0; which = [0] * 5; end = time.time() + secs
    while time.time() < end:
        r = work(buf, a, e, m); n += 1
        if r != ref:
            bad += 1
            for i in range(5):
                which[i] += r[i] != ref[i]
        time.sleep(sleep_ms / 1000)
    print('cpu%d: %d bursts, %d bad (sha256 %d sha512 %d blake2b %d crc32 %d modexp %d)' % ((cpu, n, bad) + tuple(which)), flush=True)
pids = []
for cpu in sorted(os.sched_getaffinity(0)):
    p = os.fork()
    if p == 0:
        child(cpu); os._exit(0)
    pids.append(p)
for p in pids:
    os.waitpid(p, 0)
