#!/bin/sh
# reboot-bootloader / reboot-recovery (mode from the program name).
# 1) set the RGU nonrst mode nibble directly (tested in run 3:
#    devmem 0x10007024 32 0x40002003; reboot -f -> LK fastboot),
# 2) then restart via reboot(2) RESTART2 <mode> (kernel syscon-reboot-mode
#    writes the same nibble); 3) plain reboot -f if that returns.
case "${0##*/}" in
	reboot-bootloader) M=bootloader; N=3 ;;
	reboot-recovery)   M=recovery;   N=2 ;;
	*) echo "usage: reboot-bootloader | reboot-recovery"; exit 2 ;;
esac
V=$(devmem 0x10007024 32)
devmem 0x10007024 32 $(printf '0x%08x' $(( (V & ~0xf) | N )))
echo "RGU 0x10007024: $V -> $(devmem 0x10007024 32), rebooting to $M"
sync
/bin/reboot-mode $M
reboot -f
