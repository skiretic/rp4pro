#!/bin/bash
# stormdesk.sh N: blank-panel storm hunt (P34/P40/P41), desktop variant of stormcount.sh. Each cycle, from the
# busybox stage: dump the display path with dispregs.sh (devmem, read-only) -> classify ok / STORM; bring up
# netroot Debian v12 (kiosk + GPU running), wait, dump again in Debian, then sysrq-b. Read-only on the device.
# Progress: research/captures/storm2/progress.txt, dumps: storm2/NN-bootK-{busybox,debian}.txt
cd /Volumes/external2/rp4pro; D=research/captures/storm2; P=$D/progress.txt; N=${1:-6}; K0=${2:-2}
up() { ioreg -p IOUSB -l -w0 | grep -q '"USB Product Name" = "RP4 Pro mainline console"'; }
acm() { python3 tools/acm/acm2.py "$1" "${2:-5}" 2>&1; }
waitup() { for t in $(seq 1 60); do up && return 0; sleep 2; done; return 1; }
for k in $(seq $K0 $((K0 + N - 1))); do
	waitup || { echo "$(date +%T) boot $k: console never came up" >> $P; exit 1; }
	sleep 14
	python3 tools/acm/acmpush.py tools/stress/dispregs.sh /tmp/dr.sh > /dev/null 2>&1
	acm 'sh /tmp/dr.sh' 40 > $D/$(printf %02d $k)-boot$k-busybox.txt
	n=$(grep -o 'underflow lines: [0-9]*' $D/$(printf %02d $k)-boot$k-busybox.txt | grep -o '[0-9]*$')
	ts=$(grep -o 'TOPSTATUS=0x[0-9a-f]*' $D/$(printf %02d $k)-boot$k-busybox.txt | tail -1)
	if [ "${n:-0}" -gt 50 ]; then v=STORM; else v=ok; fi
	echo "$(date +%T) boot $k: $v underflow=$n $ts (busybox, ~30 s)" >> $P
	acm 'usbnet ecm' 8 > /dev/null; sleep 6; waitup
	acm 'rp4-modules' 60 | tail -3 >> $D/bringup.log
	acm 'netroot http://10.55.0.2:8000/rootfs-v12.squashfs' 30 | tail -3 >> $D/bringup.log
	sleep 60; waitup
	python3 tools/acm/acmlogin.py 'true' 5 > /dev/null 2>&1   # log in first: acmpush needs a shell, not a login prompt
	python3 tools/acm/acmpush.py tools/stress/dispregs.sh /tmp/dr.sh > /dev/null 2>&1
	python3 tools/acm/acmlogin.py 'sh /tmp/dr.sh; pgrep -c retroarch; pgrep -c sway' 40 > $D/$(printf %02d $k)-boot$k-debian.txt 2>&1
	echo "$(date +%T) boot $k: debian $(grep -o 'underflow lines: [0-9]*' $D/$(printf %02d $k)-boot$k-debian.txt)" >> $P
	python3 tools/acm/acmlogin.py 'sync; echo b > /proc/sysrq-trigger' 2 > /dev/null 2>&1
	for t in $(seq 1 20); do up || break; sleep 1; done
done
echo "$(date +%T) DONE" >> $P
