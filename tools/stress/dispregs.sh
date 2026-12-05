#!/bin/sh
# dispregs.sh: busybox-stage twin of dispregs.py (read-only devmem dump of the primary display path, P34/P40/P41).
# Same blocks and output format as dispregs.py (plus four extra blocks at the end, research/display-adopt.md s7), so the two can be diffed. Usage: sh dispregs.sh
echo "uptime $(cut -d' ' -f1 /proc/uptime) kernel $(uname -r)"
for b in dispsys_config:0x14116000:0x200 disp_mutex:0x14117000:0x100 ovl0:0x14000000:0x300 \
	ovl0_2l:0x14001000:0x300 rdma0:0x14003000:0x100 color0:0x14007000:0x40 ccorr0:0x14008000:0x40 \
	aal0:0x14009000:0x40 gamma0:0x1400a000:0x40 dither0:0x1400b000:0x40 rsz0:0x1400c000:0x40 \
	postmask0:0x1400d000:0x40 dsi0:0x1400e000:0x200 \
	dispsys_rst:0x14116e70:0x40 rdma0_hi:0x14003100:0x40 ovl0_lyr:0x14000f40:0xc0 ovl0_2l_lyr:0x14001f40:0xc0; do
	n=${b%%:*}; r=${b#*:}; base=${r%%:*}; size=${r#*:}
	printf -- '-- %s @ 0x%08x\n' $n $base
	off=0
	while [ $off -lt $((size)) ]; do
		set --
		for i in 0 4 8 12; do set -- "$@" $(busybox devmem $(printf 0x%x $((base + off + i))) 32); done
		if [ "$1$2$3$4" != 0x000000000x000000000x000000000x00000000 ]; then
			printf '%03x: %08x %08x %08x %08x\n' $off $1 $2 $3 $4
		fi
		off=$((off + 16))
	done
done
echo "underflow lines: $(dmesg | grep -c 'frame underflow')"
dmesg | grep -o 'TOPSTATUS=0x[0-9a-f]*' | tail -1
