#!/bin/bash
# stormcount.sh N: warm-reboot the handheld N times (sysrq-b, USB cable in) and record for each boot whether the
# display came up healthy or in the OVL0 underflow storm (FINDINGS P34). Busybox stage only, console only.
# Progress: research/captures/storm1/warm-progress.txt
cd /Volumes/external2/rp4pro; P=${P:-research/captures/storm1/warm-progress.txt}; N=${1:-6}
up() { ioreg -p IOUSB -l -w0 | grep -q '"USB Product Name" = "RP4 Pro mainline console"'; }
for i in $(seq 1 $N); do
	for t in $(seq 1 40); do up && break; sleep 3; done
	up || { echo "$(date +%T) boot $i: console never came up" >> $P; exit 1; }
	sleep 14
	o=$(python3 tools/acm/acm2.py 'echo U=$(cut -d" " -f1 /proc/uptime) N=$(dmesg | grep -c -i underflow) $(dmesg | grep -o "TOPSTATUS=0x[0-9a-f]*") R=$(uname -r)' 5 2>&1 | grep -o 'U=[0-9.]* N=[0-9]* TOPSTATUS=0x[0-9a-f]* R=[^ ]*' | tail -1)
	n=$(echo "$o" | sed 's/.* N=\([0-9]*\) .*/\1/')
	if [ "${n:-0}" -gt 50 ]; then v=STORM; else v=ok; fi
	echo "$(date +%T) boot $i: $v $o" >> $P
	python3 tools/acm/acm2.py 'sync; echo b > /proc/sysrq-trigger' 2 > /dev/null 2>&1
	for t in $(seq 1 20); do up || break; sleep 1; done
done
echo "$(date +%T) DONE" >> $P
