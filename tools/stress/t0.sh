#!/bin/bash
# T0 of research/cpu-glitch.md s5.6, run from the Mac. Progress in $C/T0-progress.txt
cd /Volumes/external2/rp4pro; C=research/captures/glitch1; P=$C/T0-progress.txt
R() { for t in 1 2 3 4 5 6 7 8; do ssh -i ~/.ssh/rp4pro_ed25519 -o BatchMode=yes -o ConnectTimeout=8 root@10.55.0.1 "$@" && return 0; echo "  (ssh retry $t)" >> $P; sleep 1; done; return 1; }
say() { echo "$(date +%T) $*" >> $P; }
: > $P; say "T0 start: image $(R 'uname -r'), governors $(R 'cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor | tr "\n" " "')"
R 'mount -o remount,rw /mnt/sd && mkdir -p /mnt/sd/glitchtmp && findmnt -no OPTIONS /mnt/sd | cut -c1-2' >> $P
python3 tools/stress/copyload.py /Volumes/rp4build/rocknix-card/rocknix.img root@10.55.0.1 /mnt/sd/glitchtmp 1080 > $C/T0-copyload.txt 2>&1 &
CL=$!; sleep 20; say "copy load running (18 min)"
say "leg a: 600 logins on port 2222"; sh tools/stress/loginloop.sh 600 2222 > $C/T0a-logins.txt 2>&1; tail -4 $C/T0a-logins.txt >> $P
R 'sh /tmp/glitchctl.sh sshd2 log' > $C/T0a-sshd2-log.txt 2>&1; say "sshd2 log saved ($(wc -l < $C/T0a-sshd2-log.txt) lines)"
say "leg b: glitchprobe 240 s all modes"; R '/tmp/glitchprobe -t 240 -m all -l /tmp/gp-T0.log' > $C/T0b-probe.txt 2>&1; tail -3 $C/T0b-probe.txt | cut -c1-200 >> $P
say "leg c1: sigloop 3000 on cpus 4-7"; R 'sh /tmp/sigloop.sh 3000 4-7' > $C/T0c1-sigloop.txt 2>&1; tail -2 $C/T0c1-sigloop.txt | cut -c1-200 >> $P
say "leg c2: glitchprobe -x 180 s cpus 4-7"; R '/tmp/glitchprobe -t 180 -x -c 4-7' > $C/T0c2-probe-x.txt 2>&1; tail -2 $C/T0c2-probe-x.txt | cut -c1-200 >> $P
say "leg c3: selflogin 300"; R 'sh /tmp/glitchctl.sh selflogin 300' > $C/T0c3-selflogin.txt 2>&1; tail -2 $C/T0c3-selflogin.txt | cut -c1-200 >> $P
say "waiting for the copy load to end"; wait $CL; tail -2 $C/T0-copyload.txt >> $P; say "copy retries: $(grep -c retry $C/T0-copyload.txt)"
R 'cat /tmp/gp-T0.log' > $C/T0b-gp-T0.log 2>/dev/null; R 'cat /tmp/glitch-status.txt' > $C/glitch-status.txt 2>/dev/null
R 'rm -rf /mnt/sd/glitchtmp; sync; mount -o remount,ro /mnt/sd; findmnt -no OPTIONS /mnt/sd | cut -c1-2; df -m /mnt/sd | tail -1; cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1' >> $P 2>&1
say "T0 DONE"
