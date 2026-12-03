#!/usr/bin/env python3
"""Convert the RP4 Pro vendor aw87xxx_acf.bin into aw87390_acf.bin for the
mainline aw87390 driver (sound/soc/codecs/aw87390.c + aw88395_lib.c).

The vendor file (vendor/firmware/aw87xxx_acf.bin, fw 167, project "A2076") is
already in the ACF container format the mainline library parses (id 0xa15f908,
hdr_version 1, "default type" entries keyed by dev_index = awinic,audio-channel).
One incompatibility: it carries a profile 11 ("Off" in the vendor aw87xxx
driver) per amplifier, and mainline rejects dev_profile >= AW88395_PROFILE_MAX
(11) with -EINVAL, failing the whole load.  Mainline powers the amp off by
writing SYSCTRL = 0 itself, so the "Off" entries are dropped here.

Everything else is copied byte for byte (section data and their CRC8 unchanged);
the entry table and data offsets are rebuilt so the file passes
aw88395_dev_load_acf_check() (hdr_offset + ddt_size + sum(data_size) == size).

Usage: aw87390-acf.py <vendor aw87xxx_acf.bin> <out aw87390_acf.bin>
Install the output as /lib/firmware/aw87390_acf.bin on the target rootfs.
"""
import struct
import sys

ACF_FILE_ID = 0x0A15F908
HDR_FMT = '<I24s16s4s5I3I'        # struct aw_cfg_hdr (80 bytes)
DDE_FMT = '<I16s4H4I5I'           # struct aw_cfg_dde (64 bytes, hdr_version 1)
PROFILE_MAX = 11                  # AW88395_PROFILE_MAX
SEC_NAMES = {4: 'HDR_REG', 10: 'MONITOR'}
PROFILES = ['Music', 'Voice', 'Voip', 'Ringtone', 'RingtoneHs', 'Lowpower',
            'Bypass', 'Mmi', 'Fm', 'Notification', 'Receiver']


def crc8_lsb(data, poly=0x8C):
    table = []
    for i in range(256):
        t = i
        for _ in range(8):
            t = (t >> 1) ^ (poly if t & 1 else 0)
        table.append(t)
    crc = 0
    for b in data:
        crc = table[(crc ^ b) & 0xff]
    return crc


def main():
    src, dst = sys.argv[1], sys.argv[2]
    d = open(src, 'rb').read()
    hsz = struct.calcsize(HDR_FMT)
    esz = struct.calcsize(DDE_FMT)
    hdr = list(struct.unpack_from(HDR_FMT, d, 0))
    fid, proj, cust, ver, author, ddt_size, ddt_num, hdr_off, hdr_ver = hdr[:9]
    if fid != ACF_FILE_ID or hdr_ver != 1:
        sys.exit('not an ACF v1 file (id %#x hdr_version %#x)' % (fid, hdr_ver))
    print('in : %s project=%s custom=%s author=%d entries=%d' % (
        src, proj.rstrip(b'\0').decode(), cust.rstrip(b'\0').decode(), author, ddt_num))

    keep = []
    for i in range(ddt_num):
        e = list(struct.unpack_from(DDE_FMT, d, hdr_off + i * esz))
        typ, name, idx, bus, addr, prof, dtype, size, off, crc = e[:10]
        blob = d[off:off + size]
        ok = crc8_lsb(blob) == crc
        tag = 'keep'
        if prof >= PROFILE_MAX:
            tag = 'DROP (profile >= %d)' % PROFILE_MAX
        print('  [%d] type=%d %s ch=%d prof=%d(%s) sec=%s size=%d crc=%s %s' % (
            i, typ, name.rstrip(b'\0').decode(), idx, prof,
            PROFILES[prof] if prof < PROFILE_MAX else 'vendor-off',
            SEC_NAMES.get(dtype, dtype), size, 'ok' if ok else 'BAD', tag))
        if not ok:
            sys.exit('CRC mismatch in entry %d' % i)
        if prof < PROFILE_MAX:
            keep.append((e, blob))

    out_hdr_off = hsz
    out_ddt_size = len(keep) * esz
    data_off = out_hdr_off + out_ddt_size
    table = b''
    data = b''
    for e, blob in keep:
        e = list(e)
        e[8] = data_off + len(data)          # data_offset
        table += struct.pack(DDE_FMT, *e)
        data += blob
    hdr[5] = out_ddt_size                    # ddt_size
    hdr[6] = len(keep)                       # ddt_num
    hdr[7] = out_hdr_off                     # hdr_offset
    out = struct.pack(HDR_FMT, *hdr) + table + data

    # the checks aw_dev_check_cfg_by_hdr() makes
    assert out_hdr_off + out_ddt_size + sum(len(b) for _, b in keep) == len(out)
    for i, (e, blob) in enumerate(keep):
        off = out_hdr_off + i * esz
        f = struct.unpack_from(DDE_FMT, out, off)
        assert out[f[8]:f[8] + f[7]] == blob and crc8_lsb(blob) == f[9]
    open(dst, 'wb').write(out)
    print('out: %s entries=%d size=%d' % (dst, len(keep), len(out)))


if __name__ == '__main__':
    main()
