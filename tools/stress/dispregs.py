#!/usr/bin/env python3
"""dispregs.py: read-only dump of the primary display path registers (blank-panel storm, P34/P40)."""
import mmap, os, struct, sys
BLOCKS = [('dispsys_config', 0x14116000, 0x200), ('disp_mutex', 0x14117000, 0x100),
          ('ovl0', 0x14000000, 0x300), ('ovl0_2l', 0x14001000, 0x300), ('rdma0', 0x14003000, 0x100),
          ('color0', 0x14007000, 0x40), ('ccorr0', 0x14008000, 0x40), ('aal0', 0x14009000, 0x40),
          ('gamma0', 0x1400a000, 0x40), ('dither0', 0x1400b000, 0x40), ('rsz0', 0x1400c000, 0x40),
          ('postmask0', 0x1400d000, 0x40), ('dsi0', 0x1400e000, 0x200)]
fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
print('uptime', open('/proc/uptime').read().split()[0], 'kernel', os.uname().release)
for name, base, size in BLOCKS:
    m = mmap.mmap(fd, 0x1000, mmap.MAP_SHARED, mmap.PROT_READ, offset=base)
    print('-- %s @ 0x%08x' % (name, base))
    for off in range(0, size, 16):
        w = [struct.unpack_from('<I', m, off + i)[0] for i in (0, 4, 8, 12)]
        if any(w):
            print('%03x: %08x %08x %08x %08x' % (off, *w))
    m.close()
