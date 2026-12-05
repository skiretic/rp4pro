#!/bin/bash
# cold.sh K: after a cold start, record underflow count + takeover lines, then arm the next sysrq-o in 20 s.
cd /Volumes/external2/rp4pro; K=$1; F=research/captures/run27/cold$K.txt
for t in $(seq 1 60); do ioreg -p IOUSB -l -w0 | grep -q 'RP4 Pro mainline console' && break; sleep 2; done; sleep 8
python3 tools/acm/acm2.py 'cat /proc/uptime; echo N=$(dmesg | grep -c "frame underflow") $(dmesg | grep -o "TOPSTATUS=0x[0-9a-f]*"); dmesg | grep "LK takeover"' 6 | tr -d '\r' > $F
echo "$(date +%T) cold $K: $(grep -o 'N=[0-9]* TOPSTATUS=0x[0-9a-f]*' $F | tail -1)" | tee -a research/captures/run27/cold-progress.txt
[ "$2" = last ] || python3 tools/acm/acm2.py 'sync; setsid sh -c "sleep 20; echo o > /proc/sysrq-trigger" </dev/null >/dev/null 2>&1 & echo armed' 3 | grep -c '^armed'
date +%T
