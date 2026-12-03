#!/usr/bin/env python3
"""i2c0 (touch bus) pad state on MT6893: GPIO204 = SCL0, GPIO205 = SDA0.

research/touch.md section 11.  SoC pad registers only (IOCFG_LT 0x11f20000 and
GPIO 0x10005000); never touches the touch controller.  Run as root on the
device (Debian: python3; needs /dev/mem).

  touch-pad.py read              decode mode/DI/PU/PD/RSEL/EH/DRV/SMT/IES of 204/205
  touch-pad.py eh 7              set EH (DRV_ADV, "1000 uA" I2C mode) of 204+205
  touch-pad.py rsel 3            set RSEL of 204+205 (stock i2c5/i2c6 pads use 3)
  touch-pad.py restore           write back the words saved by the first eh/rsel
                                 (/tmp/touch-pad.save)

Field layout: drivers/pinctrl/mediatek/pinctrl-mt6893.c (base 6 = "lt").
"""
import json
import mmap
import os
import struct
import sys

LT = 0x11F20000
GPIO = 0x10005000
SAVE = "/tmp/touch-pad.save"

# name: (base, offset, bit of pin 204, width, bit of pin 205)
FIELDS = {
    "mode": (GPIO, 0x490, 16, 4, 20),
    "di":   (GPIO, 0x260, 12, 1, 13),
    "drv":  (LT, 0x00, 18, 3, 21),
    "eh":   (LT, 0x20, 0, 3, 3),
    "ies":  (LT, 0x40, 15, 1, 16),
    "pd":   (LT, 0x60, 15, 1, 16),
    "pu":   (LT, 0x80, 15, 1, 16),
    "rsel": (LT, 0xD0, 0, 2, 2),
    "smt":  (LT, 0xE0, 7, 1, 8),
}


class Mem:
    def __init__(self):
        self.fd = os.open("/dev/mem", os.O_RDWR | os.O_SYNC)
        self.maps = {}

    def _view(self, base):
        if base not in self.maps:
            m = mmap.mmap(self.fd, 0x1000, mmap.MAP_SHARED,
                          mmap.PROT_READ | mmap.PROT_WRITE, offset=base)
            self.maps[base] = (m, memoryview(m).cast("I"))
        return self.maps[base][1]

    def rd(self, base, off):
        return self._view(base)[off // 4]

    def wr(self, base, off, val):
        self._view(base)[off // 4] = val & 0xFFFFFFFF


def field(word, bit, width):
    return (word >> bit) & ((1 << width) - 1)


def show(mem):
    for name, (base, off, b204, w, b205) in FIELDS.items():
        word = mem.rd(base, off)
        print("%-4s @0x%08x = 0x%08x  204=%d 205=%d"
              % (name, base + off, word, field(word, b204, w), field(word, b205, w)))
    print("expect: mode 1/1, di 1/1 (bus idle high), pu 1, pd 0;"
          " stock-style i2c pads: rsel 3, eh 7")


def setf(mem, name, val):
    base, off, b204, w, b205 = FIELDS[name]
    old = mem.rd(base, off)
    saved = {}
    if os.path.exists(SAVE):
        with open(SAVE) as f:
            saved = json.load(f)
    key = "%x" % (base + off)
    if key not in saved:
        saved[key] = old
        with open(SAVE, "w") as f:
            json.dump(saved, f)
    mask = (((1 << w) - 1) << b204) | (((1 << w) - 1) << b205)
    new = (old & ~mask) | (val << b204) | (val << b205)
    mem.wr(base, off, new)
    print("%s @0x%08x: 0x%08x -> 0x%08x (readback 0x%08x); original saved in %s"
          % (name, base + off, old, new, mem.rd(base, off), SAVE))


def restore(mem):
    with open(SAVE) as f:
        saved = json.load(f)
    for key, val in saved.items():
        addr = int(key, 16)
        base = addr & ~0xFFF
        mem.wr(base, addr - base, val)
        print("restored 0x%08x = 0x%08x" % (addr, mem.rd(base, addr - base)))
    os.remove(SAVE)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    mem = Mem()
    cmd = sys.argv[1]
    if cmd == "read":
        show(mem)
    elif cmd in ("eh", "rsel") and len(sys.argv) == 3:
        val = int(sys.argv[2], 0)
        limit = 7 if cmd == "eh" else 3
        if not 0 <= val <= limit:
            sys.exit("%s must be 0..%d" % (cmd, limit))
        setf(mem, cmd, val)
    elif cmd == "restore":
        restore(mem)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
