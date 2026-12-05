#!/usr/bin/env python3
"""copyload.py FILE root@HOST REMOTE_DIR SECONDS: the "known bad condition" for the cpu-glitch hunt:
write FILE to REMOTE_DIR on the handheld's SD card over ssh in 32 MiB chunks, again and again, for SECONDS.
No read-back (the write phase is what correlated with the failures). Prints each ssh retry and a line per pass.
The caller remounts the card rw before and removes the files / remounts ro after."""
import importlib.util, os, sys, time
spec = importlib.util.spec_from_file_location('pf', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sd-install', 'push-files.py'))
pf = importlib.util.module_from_spec(spec); spec.loader.exec_module(pf)
src, host, rdir, secs = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
end = time.time() + secs; n = 0; size = os.path.getsize(src) >> 20
while time.time() < end:
    n += 1; t0 = time.time()
    pf.push(host, rdir, src, 'load-%d.bin' % (n % 2))
    print('%s copyload pass %d: %d MiB in %.0f s' % (time.strftime('%T'), n, size, time.time() - t0), flush=True)
print('copyload done: %d passes' % n, flush=True)
