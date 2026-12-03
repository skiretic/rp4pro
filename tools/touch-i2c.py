#!/usr/bin/env python3
"""Touch controller (Hynitron cst3xx, i2c-0 addr 0x1a) bus test without the driver.

research/touch.md section 12.  Run as root on the device (Debian: python3, /dev/i2c-0,
/dev/mem), with hynitron_cstxxx NOT bound (`modprobe -r hynitron_cstxxx`; the I2C_SLAVE
ioctl refuses a bound address with EBUSY anyway).

What goes to the chip is only what the stock driver sends at boot:
  reset pulse on GPIO20 (low 20 ms, high, wait 60 ms), D1 01 (info mode),
  register pointers D1 FC / D2 04 / D2 08 / D0 00, reads, D1 09 (info mode end).
Every pointer write and every read is its own transfer with a STOP, as stock (no
repeated START).  Never A0 01 AA (bootloader), never D0 00 AB, nothing that programs.

  touch-i2c.py state                 GPIO20/21, vtp, i2c clocks, driver binding (read only)
  touch-i2c.py reset                 one stock reset pulse on GPIO20
  touch-i2c.py info [N] [DELAY_MS]   N x (reset, stock info sequence); DELAY_MS after D1 01
                                     (stock 10)
  touch-i2c.py plain [N]             reset once, then N plain 4-byte reads (no write at all)

Expected from a healthy chip (stock dmesg): chkcode bytes 0f 00 ca ca (0xcaca000f),
D204 -> chip type 0x94 / project 0x4c57, D208 -> 03 00 00 01 (fw 0x01000003) + checksum
60 c5 45 50.  A read of "a few 0 bits then ff ff" is not chip data (touch.md 11 U6).
"""
import fcntl
import glob
import mmap
import os
import sys
import time

BUS = "/dev/i2c-0"
ADDR = 0x1A
I2C_SLAVE = 0x0703
GPIO = 0x10005000
RST = 20            # GPIO20, low = reset
INT = 21            # GPIO21 = EINT21


class Gpio:
    def __init__(self):
        self.fd = os.open("/dev/mem", os.O_RDWR | os.O_SYNC)
        self.m = mmap.mmap(self.fd, 0x1000, mmap.MAP_SHARED,
                           mmap.PROT_READ | mmap.PROT_WRITE, offset=GPIO)
        self.v = memoryview(self.m).cast("I")

    def rd(self, off):
        return self.v[off // 4]

    def pin(self, p):
        mode = (self.rd(0x300 + (p // 8) * 0x10) >> ((p % 8) * 4)) & 0xF
        d = lambda base: (self.rd(base + (p // 32) * 0x10) >> (p % 32)) & 1
        return mode, d(0x000), d(0x100), d(0x200)   # mode, dir, dout, din

    def out(self, p, val):
        # DOUT SET (+4) / CLR (+8): no read-modify-write race with the kernel
        self.v[(0x100 + (p // 32) * 0x10 + (4 if val else 8)) // 4] = 1 << (p % 32)
        if self.pin(p)[2] != val:
            sys.exit("GPIO%d DOUT did not follow (set/clr register?) - stopped" % p)


def show_pin(g, p, name):
    mode, dr, do, di = g.pin(p)
    print("GPIO%d %-6s mode %d dir %s dout %d din %d" % (p, name, mode, "out" if dr else "in", do, di))


def bound():
    return os.path.exists("/sys/bus/i2c/devices/0-001a/driver")


def state():
    g = Gpio()
    show_pin(g, RST, "reset")
    show_pin(g, INT, "int")
    print("expect: reset mode 0 out dout 1 (chip running); int mode 0 in din 1 when idle")
    for r in glob.glob("/sys/class/regulator/regulator.*"):
        try:
            if open(r + "/name").read().strip() == "vtp":
                rd = lambda f: open(r + "/" + f).read().strip() if os.path.exists(r + "/" + f) else "?"
                print("vtp", r, "state", rd("state"), "uV", rd("microvolts"), "users", rd("num_users"))
        except OSError:
            pass
    print("0-001a driver bound:", bound())
    cs = "/sys/kernel/debug/clk/clk_summary"
    if not os.path.exists(cs):
        os.system("mount -t debugfs none /sys/kernel/debug 2>/dev/null")
    try:
        for line in open(cs):
            if any(k in line for k in ("i2c_sel", "infra_ao_i2c0", "iic_wrap_c", "univpll_d5_d4", "mainpll_d4_d8")):
                print("clk:", line.rstrip())
    except OSError as e:
        print("clk_summary:", e)
    print("expect: i2c_sel 124800000 (stock i2c0 source 124.8 MHz / clock-div 5 = 24.96 MHz)")


def reset(g):
    mode, dr, _, _ = g.pin(RST)
    if mode != 0 or dr != 1:
        sys.exit("GPIO20 not a GPIO output (mode %d dir %d) - stopped" % (mode, dr))
    g.out(RST, 0)
    time.sleep(0.020)
    g.out(RST, 1)
    time.sleep(0.060)


class Chip:
    def __init__(self):
        if bound():
            sys.exit("hynitron_cstxxx is bound to 0-001a: modprobe -r hynitron_cstxxx first")
        self.fd = os.open(BUS, os.O_RDWR)
        fcntl.ioctl(self.fd, I2C_SLAVE, ADDR)

    def w(self, *b):
        try:
            os.write(self.fd, bytes(b))
            return "ok"
        except OSError as e:
            return "E%d" % e.errno

    def r(self, n):
        try:
            return os.read(self.fd, n).hex(" ")
        except OSError as e:
            return "E%d" % e.errno

    def reg(self, lo, hi, n):
        e = self.w(lo, hi)
        if e != "ok":
            return "ptr %s" % e
        return self.r(n)


def info(n, delay_ms):
    g, c = Gpio(), Chip()
    seen = {}
    for i in range(n):
        reset(g)
        t = []
        t.append("d101 " + c.w(0xD1, 0x01))
        time.sleep(delay_ms / 1000.0)
        chk = c.reg(0xD1, 0xFC, 4)
        t.append("d1fc [" + chk + "]")
        time.sleep(0.010)
        t.append("d204 [" + c.reg(0xD2, 0x04, 4) + "]")
        t.append("d208 [" + c.reg(0xD2, 0x08, 8) + "]")
        t.append("d109 " + c.w(0xD1, 0x09))
        print("%2d: %s" % (i, "  ".join(t)))
        seen[chk] = seen.get(chk, 0) + 1
    print("d1fc results:", ", ".join("%s x%d" % kv for kv in sorted(seen.items(), key=lambda kv: -kv[1])))
    print("healthy: 0f 00 ca ca every time; varying lead-in zeros then ff = no chip data")


def plain(n):
    g, c = Gpio(), Chip()
    reset(g)
    seen = {}
    for i in range(n):
        v = c.r(4)
        seen[v] = seen.get(v, 0) + 1
        time.sleep(0.005)
    print("plain r4 x%d:" % n, ", ".join("%s x%d" % kv for kv in sorted(seen.items(), key=lambda kv: -kv[1])))


def main(a):
    if not a or a[0] == "state":
        state()
    elif a[0] == "reset":
        Chip()          # binding check only
        reset(Gpio())
        print("reset done")
    elif a[0] == "info":
        info(int(a[1]) if len(a) > 1 else 5, float(a[2]) if len(a) > 2 else 10.0)
    elif a[0] == "plain":
        plain(int(a[1]) if len(a) > 1 else 20)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
