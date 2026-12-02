#!/usr/bin/env python3
"""Guided RP4 Pro controller capture.

Pauses com.rp.mapping, streams /dev/rscom (UART1, 115200 8N1) over adb as root,
decodes MCU frames (A5 D3 5A 3D | seq | cmd | len u16LE | payload | xor), shows a
live checklist, and saves the raw stream + a JSON summary. Resumes the app on exit.

Usage: python3 padtest.py [outdir]     Ctrl-C to stop early.
"""
import json, os, struct, subprocess, sys, time

ADB = "/opt/homebrew/bin/adb"
SU = "/debug_ramdisk/su"
HDR = b"\xa5\xd3\x5a\x3d"
BTN = ["B", "A", "Y", "X", "Right", "Left", "Down", "Up",
       "Back", "Home", "R3", "L3", "Start", "Select", "R1", "L1"]  # bit15 .. bit0
AXES = ["L2", "R2", "LX", "LY", "RX", "RY"]
STICK_GOAL = 1100   # |value| counted as "full deflection"
TRIG_GOAL = 700     # triggers rest ~1800 and DROP when pressed; <= this = fully pressed

DEV_SCRIPT = """P=$(pidof com.rp.mapping)
echo $P > /data/local/tmp/padtest.pid
kill -STOP $P
stty -F /dev/rscom 115200 raw -echo
exec cat /dev/rscom
"""


def adb_root(cmd):
    return subprocess.run([ADB, "shell", f"{SU} -c '{cmd}'"],
                          capture_output=True, text=True)


def resume():
    adb_root("kill -CONT $(cat /data/local/tmp/padtest.pid) 2>/dev/null; "
             "rm -f /data/local/tmp/padtest.pid /data/local/tmp/padtest.sh")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "research", "captures")
    os.makedirs(out, exist_ok=True)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    raw_path = os.path.join(out, f"padtest-{stamp}.bin")
    sum_path = os.path.join(out, f"padtest-{stamp}.json")

    tmp = "/tmp/padtest.sh"
    with open(tmp, "w") as f:
        f.write(DEV_SCRIPT)
    subprocess.run([ADB, "push", tmp, "/data/local/tmp/padtest.sh"],
                   capture_output=True, check=True)
    proc = subprocess.Popen([ADB, "exec-out", f"{SU} -c 'sh /data/local/tmp/padtest.sh'"],
                            stdout=subprocess.PIPE)

    seen = {b: 0 for b in BTN}
    lo = [10**9] * 6
    hi = [-10**9] * 6
    rest = None
    frames = bad = other = 0
    first_t = last_t = None
    gaps = []
    buf = b""
    raw = open(raw_path, "wb")
    last_draw = 0.0

    def draw(cur_btn, cur_ax):
        sys.stdout.write("\x1b[H\x1b[2J")
        print("RP4 Pro controller capture  (Ctrl-C to stop)\n")
        print("Buttons: press each one")
        row = []
        for b in BTN:
            mark = "[x]" if seen[b] else "[ ]"
            live = "*" if b in cur_btn else " "
            row.append(f"{mark}{live}{b:<7}")
        for i in range(0, 16, 4):
            print("  " + "".join(row[i:i + 4]))
        print("\nSticks: rotate each fully;  Triggers: press fully (value drops)")
        for i, n in enumerate(AXES):
            goal = TRIG_GOAL if n in ("L2", "R2") else STICK_GOAL
            if n in ("L2", "R2"):
                done = lo[i] <= goal
            else:
                done = lo[i] <= -goal and hi[i] >= goal
            print(f"  [{'x' if done else ' '}] {n}: now {cur_ax[i]:6d}   "
                  f"min {lo[i] if frames else 0:6d}   max {hi[i] if frames else 0:6d}")
        print(f"\nframes {frames}  bad checksum {bad}  other cmds {other}")
        if all(seen.values()) and all(
                (lo[i] <= TRIG_GOAL) if AXES[i] in ("L2", "R2")
                else (lo[i] <= -STICK_GOAL and hi[i] >= STICK_GOAL) for i in range(6)):
            print("\nALL DONE. Let go of everything for 2 s, then Ctrl-C to save.")
        sys.stdout.flush()

    cur_btn, cur_ax = set(), [0] * 6
    try:
        while True:
            chunk = proc.stdout.read1(4096) if hasattr(proc.stdout, "read1") else proc.stdout.read(64)
            if not chunk:
                break
            raw.write(chunk)
            buf += chunk
            while True:
                j = buf.find(HDR)
                if j < 0 or len(buf) < j + 9:
                    break
                seq, cmd = buf[j + 4], buf[j + 5]
                ln = struct.unpack_from("<H", buf, j + 6)[0]
                end = j + 8 + ln
                if ln > 299:
                    buf = buf[j + 4:]
                    continue
                if len(buf) <= end:
                    break
                x = 0
                for c in buf[j + 4:end]:
                    x ^= c
                pl = buf[j + 8:end]
                ok = x == buf[end]
                buf = buf[end + 1:]
                if not ok:
                    bad += 1
                    continue
                if cmd != 2 or ln < 14:
                    other += 1
                    continue
                now = time.monotonic()
                if last_t is not None:
                    gaps.append(now - last_t)
                first_t = first_t or now
                last_t = now
                frames += 1
                bits = struct.unpack_from(">H", pl, 0)[0]
                ax = list(struct.unpack_from("<6h", pl, 2))
                if rest is None:
                    rest = ax[:]
                cur_btn = {BTN[k] for k in range(16) if bits >> (15 - k) & 1}
                for b in cur_btn:
                    seen[b] += 1
                for i in range(6):
                    lo[i] = min(lo[i], ax[i])
                    hi[i] = max(hi[i], ax[i])
                cur_ax = ax
            if time.monotonic() - last_draw > 0.1:
                draw(cur_btn, cur_ax)
                last_draw = time.monotonic()
    except KeyboardInterrupt:
        pass
    finally:
        proc.terminate()
        raw.close()
        resume()

    gaps.sort()
    summary = {
        "frames": frames, "bad_checksum": bad, "other_frames": other,
        "duration_s": round((last_t - first_t), 3) if frames > 1 else 0,
        "frame_gap_ms_median": round(gaps[len(gaps) // 2] * 1000, 2) if gaps else None,
        "button_frames": seen,
        "buttons_missing": [b for b in BTN if not seen[b]],
        "axes": {AXES[i]: {"min": lo[i], "max": hi[i],
                           "first_sample": rest[i] if rest else None} for i in range(6)},
        "final_sample_after_release": dict(zip(AXES, cur_ax)),
        "raw_file": os.path.basename(raw_path),
    }
    with open(sum_path, "w") as f:
        json.dump(summary, f, indent=1)
    print(f"\nSaved {raw_path}\n      {sum_path}\ncom.rp.mapping resumed.")


if __name__ == "__main__":
    main()
