#!/bin/sh
# flash-boot2.sh IMAGE SHA8 LOGFILE [REBOOT_CMD]
# Like flash-boot.sh, but the handheld boots by itself afterwards (no power hold):
#   1. mtkclient (one DA session) writes IMAGE to boot_a, 2. reads boot_a back, 3. compares the read-back prefix with
#   IMAGE (sha256), 4. only if equal sends the DA a REBOOT (xflash SHUTDOWN with is_dev_reboot=1, bootup=0 = normal
#   boot, dlbit=0) instead of mtkclient's plain power-off. On a mismatch it sends the plain power-off (run 31
#   behaviour) and prints VERIFY FAIL. Design and evidence: research/handsfree-flash.md.
# REBOOT_CMD (run 4 s after mtkclient starts, sends the handheld through the preloader):
#   acm = sysrq-b over the rp4pro console (default), adb = adb reboot, none = owner reboots it.
# Environment:
#   RB2_MODE    normal (default) = DA reboot command; swrst = TOPRGU WDT_SWRST (0x10007014 <- 0x1209) through the DA
#               extension's register write (fallback if "normal" does not reboot); off = plain DA power-off (old).
#   RB2_TIMEOUT timeout_ms field of the reboot command (default 0 = at once; MTK's SP Flash Tool uses 3000).
#   RB2_RBDIR   where the 64 MiB read-back goes (default /Volumes/rp4build/flash-rb, not in git).
# flash-boot2.sh --selftest IMAGE READBACK : offline check of the compare logic only (no device, no mtk command).
# Every flash still needs the owner's go at that moment (CLAUDE.md / TESTING s3). Writes boot_a only.
set -e
VENV=/Volumes/rp4build/mtkvenv
PY=$VENV/bin/python3

# The python part: patches mtkclient's DAXFlash.shutdown (called by `reset`) in this process only, then runs
# mtkclient's own main() with `multi`. Nothing in the venv is changed.
rb2py() {
	"$PY" -I - "$@" <<'PYEOF'
import sys, os, hashlib
from struct import pack

def sha(path, n=None):
    h = hashlib.sha256(); left = n
    with open(path, 'rb') as f:
        while left is None or left > 0:
            b = f.read((1 << 20) if left is None else min(1 << 20, left))
            if not b:
                break
            h.update(b)
            if left is not None:
                left -= len(b)
    return h.hexdigest()

def verify(img, rb):
    n = os.path.getsize(img)
    if not os.path.exists(rb) or os.path.getsize(rb) < n:
        print('RB2: VERIFY FAIL: read-back missing or shorter than the image', flush=True)
        return False
    a, b = sha(img), sha(rb, n)
    print(f'RB2: image sha256 {a[:16]}, boot_a read-back first {n} B sha256 {b[:16]}', flush=True)
    return a == b

if sys.argv[1] == '--selftest':
    ok = verify(sys.argv[2], sys.argv[3])
    print('RB2: selftest', 'MATCH' if ok else 'MISMATCH')
    sys.exit(0 if ok else 1)

img, rb, mode, tmo = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
from mtkclient.Library.DA.xflash import xflash_lib
X = xflash_lib.DAXFlash
orig_shutdown = X.shutdown

def rb2_shutdown(self, async_mode=0, dl_bit=0, bootmode=0):
    ok = verify(img, rb)
    if not ok or mode == 'off':
        print('RB2: ' + ('VERIFY FAIL -> plain DA power-off, owner power hold needed' if not ok
                         else 'mode off -> plain DA power-off'), flush=True)
        return orig_shutdown(self, 0, 0, 0)
    print('RB2: VERIFY OK', flush=True)
    if mode == 'swrst':
        print('RB2: TOPRGU WDT_SWRST: 0x10007014 <- 0x00001209 (DA extension register write)', flush=True)
        try:
            self.mtk.daloader.xft.custom_writeregister(0x10007014, 0x1209)
        except Exception as e:
            print('RB2: no reply after SWRST (expected if the SoC reset):', e, flush=True)
        self.mtk.port.close()
        return True
    # mode normal: xflash SHUTDOWN (0x010007) with MTK's reboot_option fields:
    # is_dev_reboot=1, timeout_ms, async=0, bootup=0 (auto boot up), dlbit=0, not_reset_rtc=0, not_disconnect_usb=0
    # (+ one trailing 0 word, as mtkclient's own power-off packet that this DA accepted in run 31).
    print(f'RB2: DA SHUTDOWN is_dev_reboot=1 timeout_ms={tmo} bootup=0 dlbit=0 (reboot to normal boot)', flush=True)
    try:
        if self.xsend(self.cmd.SHUTDOWN):
            st = self.status()
            if st == 0:
                self.xsend(pack('<IIIIIIII', 1, tmo, 0, 0, 0, 0, 0, 0))
                try:
                    st2 = self.status()
                    print('RB2: reboot parameters status', hex(st2) if isinstance(st2, int) else st2, flush=True)
                except Exception as e:
                    print('RB2: no status after the reboot parameters (expected if the SoC reset at once):', e,
                          flush=True)
            else:
                print('RB2: DA refused SHUTDOWN, status', hex(st) if isinstance(st, int) else st, flush=True)
    except Exception as e:
        print('RB2: error while sending the reboot:', e, flush=True)
    self.mtk.port.close()
    return True

X.shutdown = rb2_shutdown
from mtkclient.mtk import main
sys.argv = ['mtk', 'multi', f'w boot_a {img};r boot_a {rb};reset']
try:
    rc = main()
except SystemExit as e:
    rc = e.code
sys.exit(rc or 0)
PYEOF
}

if [ "$1" = "--selftest" ]; then
	rb2py --selftest "$2" "$3"; exit $?
fi

IMG=$1; SHA8=$2; LOG=$3; RB=${4:-acm}
MODE=${RB2_MODE:-normal}; TMO=${RB2_TIMEOUT:-0}; RBDIR=${RB2_RBDIR:-/Volumes/rp4build/flash-rb}
case $MODE in normal|swrst|off) ;; *) echo "RB2_MODE must be normal, swrst or off"; exit 1 ;; esac
[ -f "$IMG" ] || { echo "no image $IMG"; exit 1; }
case "$IMG" in *" "*|*";"*) echo "image path must not contain spaces or ';' (mtk multi splits on them)"; exit 1 ;; esac
h=$(shasum -a 256 "$IMG" | cut -c1-8)
[ "$h" = "$SHA8" ] || { echo "sha256 $h != $SHA8: refusing"; exit 1; }
mkdir -p "$RBDIR"
RBF=$RBDIR/boot_a-readback.bin
rm -f "$RBF"
rb2py "$IMG" "$RBF" "$MODE" "$TMO" > "$LOG" 2>&1 &
MP=$!
sleep 4
case $RB in
	acm) cd /Volumes/external2/rp4pro && timeout 8 python3 tools/acm/acm2.py 'sync; echo b > /proc/sysrq-trigger' 2 >/dev/null 2>&1 || true ;;
	adb) adb reboot || true ;;
	none) ;;
esac
wait $MP || true
grep -E "Wrote|Dumped|RB2:|rror" "$LOG" | tail -8
# Wait (passively, ioreg only, nothing is written to any port) for the mainline console to enumerate.
if grep -q "RB2: VERIFY OK" "$LOG" && [ "$MODE" != off ]; then
	i=0
	while [ $i -lt 90 ]; do
		if ioreg -p IOUSB -l -w0 | grep -q 'RP4 Pro mainline console'; then
			echo "RB2: mainline console enumerated ${i} s after mtkclient finished: booted without a power hold"
			exit 0
		fi
		sleep 1; i=$((i + 1))
	done
	echo "RB2: no mainline console after 90 s (still in DA / preloader / powered off?): owner power hold as before"
	exit 2
fi
