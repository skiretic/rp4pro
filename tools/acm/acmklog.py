#!/usr/bin/env python3
# acmklog.py [outfile] [seconds]: read the live kernel log from the SECOND ACM port
# (image 17 initramfs: `usbnet ecmlog`; in Debian restart the pump with
#  setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' </dev/null >/dev/null 2>&1 &).
# The shell is the lowest-sorted cu.usbmodem* (acm2.py etc. use sorted()[0]); the log port is
# the highest-sorted one.  Never writes to the port.  Appends to outfile (default klog-<time>.txt),
# echoes to stdout, runs until Ctrl-C or the given seconds; survives the port vanishing (device
# reset) by waiting for it to come back, so one run spans a crash and the next boot.
import os, sys, time, glob, select, subprocess, termios
out = sys.argv[1] if len(sys.argv) > 1 else time.strftime('klog-%Y%m%d-%H%M%S.txt')
end = time.time() + float(sys.argv[2]) if len(sys.argv) > 2 else None
def port():
    if b'RP4 Pro mainline console' not in subprocess.run(['ioreg', '-p', 'IOUSB', '-l', '-w0'], capture_output=True).stdout:
        return None
    p = sorted(glob.glob('/dev/cu.usbmodem*'))
    return p[-1] if len(p) >= 2 else None
f = open(out, 'ab', buffering=0)
while end is None or time.time() < end:
    p = port()
    if not p:
        time.sleep(1); continue
    try:
        fd = os.open(p, os.O_RDONLY | os.O_NOCTTY | os.O_NONBLOCK)
        a = termios.tcgetattr(fd); a[0] = 0; a[1] = 0; a[3] = 0; a[2] |= termios.CLOCAL | termios.CREAD
        termios.tcsetattr(fd, termios.TCSANOW, a)
        sys.stderr.write('acmklog: reading %s -> %s\n' % (p, out))
        while end is None or time.time() < end:
            r, _, _ = select.select([fd], [], [], 1)
            if r:
                d = os.read(fd, 65536)
                if not d:
                    break
                f.write(d); sys.stdout.write(d.decode('utf-8', 'replace')); sys.stdout.flush()
        os.close(fd)
    except OSError as e:
        sys.stderr.write('acmklog: %s, waiting for the port\n' % e)
        time.sleep(1)
