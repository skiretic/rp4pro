#!/usr/bin/env python3
"""Inspect (and optionally clean) an MTK expdb partition dump: LK kedump header.

LK (lk_a, app/mt_boot/aee) saves ram_console + the pstore range to expdb on an
exception boot (header magic 0xaee0dead at offset 0, 0x40-byte entries from
0x30: +8 offset, +0xc size, +0x20 name).  On every later normal boot LK reads
it back and, if the CRCs match and the saved wdt_status/fiq_step/exp_type
differ from the current boot's, copies SYS_PSTORE_RAW over 0x48090000 (and the
ram_console over SRAM) before the kernel starts.  Stock aee_aedv erases the
header after processing; mainline never does.  research/watchdog-pstore.md s8.

  expdb-kedump.py expdb.bin                 show header, CRCs, saved status,
                                            ramoops zone headers in SYS_PSTORE_RAW
  expdb-kedump.py expdb.bin --clean OUT     write a copy with the first 4 KiB
                                            (kedump header) zeroed; nothing else
                                            changes.  Flash OUT back to expdb.
Offline only; reads the given file.
"""
import struct
import sys
import zlib

MAGIC = 0xAEE0DEAD
EXP_TAG = 0xAEEDEAD0


def entries(d):
    n = struct.unpack_from("<I", d, 4)[0]
    for i in range(min(n, 63)):
        e = 0x30 + i * 0x40
        off, size = struct.unpack_from("<II", d, e + 8)
        name = d[e + 0x20:e + 0x40].split(b"\0")[0].decode("latin1")
        yield name, off, size


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    d = open(sys.argv[1], "rb").read()
    magic, count = struct.unpack_from("<II", d, 0)
    print(f"header magic 0x{magic:08x} ({'VALID: LK will restore' if magic == MAGIC and count > 16 else 'not valid: LK does nothing'}), entries {count}")
    ent = {}
    if magic == MAGIC:
        for name, off, size in entries(d):
            ent[name] = (off, size)
            print(f"  {name:24s} @0x{off:x} size 0x{size:x}")
    if "KEDUMP_CRC" in ent:
        c_rc, c_ps = struct.unpack_from("<II", d, ent["KEDUMP_CRC"][0])
        for name, want in (("SYS_RAMCONSOLE_RAW", c_rc), ("SYS_PSTORE_RAW", c_ps)):
            if name in ent:
                o, s = ent[name]
                got = zlib.crc32(d[o:o + s])
                print(f"  crc {name}: stored 0x{want:08x} computed 0x{got:08x} {'ok' if got == want else 'MISMATCH (LK skips it)'}")
    if "SYS_RAMCONSOLE_RAW" in ent:
        o, _ = ent["SYS_RAMCONSOLE_RAW"]
        rc = d[o:o + 0x800]
        w = lambda x: struct.unpack_from("<I", rc, x)[0]
        ol = w(0x2C)
        exp = w(ol + 4)
        exp = exp ^ EXP_TAG if (exp ^ EXP_TAG) <= 0xF else exp
        print(f"  saved ram_console: wdt_status 0x{w(0x40):x} fiq_step 0x{w(ol):x} exp_type 0x{exp:x}"
              " (LK restores if any non-zero one differs from the current boot's)")
    if "SYS_PSTORE_RAW" in ent:
        o, s = ent["SYS_PSTORE_RAW"]
        # rp4pro layout up to image 17: dump area 0x8f000, console 0x40000, pmsg 0x10000
        for label, zo in (("dmesg0", 0), ("console", 0x8F000), ("pmsg", 0xCF000)):
            if zo + 12 <= s:
                sig, st, sz = struct.unpack_from("<III", d, o + zo)
                print(f"  pstore {label:8s} sig 0x{sig:08x} start {st} size {sz}")
    if len(sys.argv) >= 4 and sys.argv[2] == "--clean":
        out = bytearray(d)
        out[0:0x1000] = bytes(0x1000)
        open(sys.argv[3], "wb").write(out)
        print(f"wrote {sys.argv[3]}: first 4 KiB zeroed, {len(out)} bytes")


if __name__ == "__main__":
    main()
