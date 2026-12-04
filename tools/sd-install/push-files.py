#!/usr/bin/env python3
"""push-files.py SRC_DIR root@HOST REMOTE_DIR

Copy a directory tree to the handheld over ssh in 32 MiB chunks, each chunk
retried on failure, then compare sha256 of every file after dropping the page
cache on the handheld (a real read-back from the card).

Why: the USB ECM link corrupted a packet once in ~3 GB (2026-12-04; sshd
"message authentication code incorrect"), which kills a single long
`tar | ssh` stream. ssh detects the corruption; this script just makes the
copy resumable. Files whose size and sha256 already match are skipped, so it
can be re-run.

The caller mounts the target read-write first and read-only again afterwards.
"""
import base64, hashlib, os, subprocess, sys, time

CHUNK = 32 << 20
KEY = os.environ.get('RP4_SSH_KEY', os.path.expanduser('~/.ssh/rp4pro_ed25519'))
SSH = ['ssh', '-i', KEY, '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10',
       '-o', 'ServerAliveInterval=5', '-o', 'ServerAliveCountMax=6']


def b64(s):
    return base64.b64encode(s.encode()).decode()


def rsh(host, script, data=None, tries=8):
    """Run a remote shell script; retry on any ssh / remote failure."""
    for n in range(tries):
        r = subprocess.run(SSH + [host, script], input=data, capture_output=True)
        if r.returncode == 0:
            return r.stdout
        sys.stderr.write('  retry %d: rc %d %s\n' % (n + 1, r.returncode, r.stderr.decode(errors='replace').strip()[-120:]))
        time.sleep(2)
    sys.exit('giving up: ' + script[:80])


def sha_local(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        while True:
            b = f.read(1 << 20)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def remote_state(host, rdir):
    """{relpath: (size, sha256)} of every file under rdir on the handheld."""
    out = rsh(host, 'sync; echo 3 > /proc/sys/vm/drop_caches; cd "$(printf %%s %s | base64 -d)" 2>/dev/null || exit 0; '
              'find . -type f -print0 | while IFS= read -r -d "" f; do '
              'printf "%%s %%s %%s\\n" "$(stat -c %%s "$f")" "$(sha256sum < "$f" | cut -d" " -f1)" "$(printf %%s "$f" | base64 -w0)"; done' % b64(rdir))
    st = {}
    for line in out.decode().splitlines():
        size, sha, name = line.split(' ')
        st[os.path.normpath(base64.b64decode(name).decode())] = (int(size), sha)
    return st


def push(host, rdir, src, rel):
    p = b64(os.path.join(rdir, rel))
    size = os.path.getsize(src)
    rsh(host, 'p="$(printf %%s %s | base64 -d)"; mkdir -p "$(dirname "$p")" && : > "$p"' % p)
    with open(src, 'rb') as f:
        off = 0
        while off < size:
            data = f.read(CHUNK)
            rsh(host, 'p="$(printf %%s %s | base64 -d)"; dd of="$p" bs=1M seek=%d conv=notrunc iflag=fullblock status=none'
                % (p, off >> 20), data)
            off += len(data)
            if off < size and off % (8 * CHUNK) == 0:
                print('    %s: %d of %d MiB' % (rel, off >> 20, size >> 20), flush=True)


def main():
    src, host, rdir = sys.argv[1].rstrip('/'), sys.argv[2], sys.argv[3]
    files = []
    for d, _, names in os.walk(src):
        for n in sorted(names):
            if n.startswith('._') or n == '.DS_Store':
                continue
            full = os.path.join(d, n)
            files.append((os.path.relpath(full, src), full))
    files.sort()
    total = sum(os.path.getsize(f) for _, f in files)
    print('%d files, %.1f MiB; hashing locally' % (len(files), total / 1048576), flush=True)
    want = {rel: (os.path.getsize(full), sha_local(full)) for rel, full in files}
    for rnd in range(1, 4):
        have = remote_state(host, rdir)
        todo = [(rel, full) for rel, full in files if have.get(rel) != want[rel]]
        print('round %d: %d of %d files to send' % (rnd, len(todo), len(files)), flush=True)
        if not todo:
            print('ALL %d FILES VERIFIED (size + sha256 read back from the card)' % len(files))
            return 0
        done = 0
        for i, (rel, full) in enumerate(todo, 1):
            push(host, rdir, full, rel)
            done += want[rel][0]
            if want[rel][0] > (64 << 20) or i % 25 == 0 or i == len(todo):
                print('  [%d/%d] %s (%.0f MiB sent this round)' % (i, len(todo), rel, done / 1048576), flush=True)
    print('FAILED: files still differ after 3 rounds')
    return 1


if __name__ == '__main__':
    sys.exit(main())
