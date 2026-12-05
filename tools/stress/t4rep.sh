#!/bin/bash
# T4 repeat: THP never vs always, alternating, NO load, card stays read-only (after t12.sh showed thp=never as the only clean leg).
# Same leg() as t12.sh; run from the Mac (tools already on the handheld,
# sshd2 running). One leg = a setup + a load + 600 logins on port 2222 + glitchprobe 110 s on the handheld.
# Progress and the result table: research/captures/glitch1/T4r-progress.txt
cd /Volumes/external2/rp4pro; C=research/captures/glitch1; P=$C/T4r-progress.txt
K=~/.ssh/rp4pro_ed25519; H=root@10.55.0.1
R() { for t in 1 2 3 4 5 6 7 8; do ssh -i $K -o BatchMode=yes -o ConnectTimeout=8 $H "$@" && return 0; sleep 1; done; return 1; }
say() { echo "$(date +%T) $*" >> $P; }
stopload() {
	rm -f /tmp/t4r.run; [ -n "$LP" ] && kill $LP 2>/dev/null; LP=
	pkill -f 'cat > /dev/null' 2>/dev/null; pkill -f 'nc 10.55.0.1 5001' 2>/dev/null; pkill -f copyload.py 2>/dev/null
	R 'pkill -f "glitchctl.sh (rxsink|pagecache|neon)" 2>/dev/null; pkill -f "openssl speed" 2>/dev/null; pkill -f sdwrite-loop 2>/dev/null; pkill -x dd 2>/dev/null; true'
}
startload() {
	touch /tmp/t4r.run; LP=
	case $1 in
	none) ;;
	sshstream) ( while [ -f /tmp/t4r.run ]; do dd if=/dev/zero bs=1m count=4000 2>/dev/null | ssh -i $K -o BatchMode=yes $H 'cat > /dev/null' 2>/dev/null; done ) & LP=$! ;;
	rxsink) R 'nohup sh /tmp/glitchctl.sh rxsink 5001 > /tmp/rxsink.log 2>&1 &'; sleep 2
		( while [ -f /tmp/t4r.run ]; do dd if=/dev/zero bs=1m count=4000 2>/dev/null | nc 10.55.0.1 5001; done ) & LP=$! ;;
	pagecache) R 'nohup sh /tmp/glitchctl.sh pagecache 140 /mnt/sd/Roms > /tmp/pc.log 2>&1 &' ;;
	neon) R 'nohup sh /tmp/glitchctl.sh neon 5 140 > /tmp/neon.log 2>&1 &' ;;
	sdwrite) R 'cat > /tmp/sdwrite-loop.sh <<"X"
end=$(( $(date +%s) + 140 )); while [ $(date +%s) -lt $end ]; do dd if=/dev/zero of=/mnt/sd/glitchtmp/z.tmp bs=1M count=1500 conv=fsync status=none; done
X
nohup sh /tmp/sdwrite-loop.sh > /dev/null 2>&1 &' ;;
	copy) python3 tools/stress/copyload.py /Volumes/rp4build/rocknix-card/rocknix.img $H /mnt/sd/glitchtmp 135 > $C/T4r-copyload-$2.txt 2>&1 & LP=$! ;;
	esac
}
leg() {	# leg NAME LOAD SETUP...
	n=$1; load=$2; shift 2
	R "sh /tmp/glitchctl.sh restore > /dev/null 2>&1; $*" > $C/T4r-$n-setup.txt 2>&1
	startload $load $n; sleep 12
	R "nohup /tmp/glitchprobe -t 110 -m all -l /tmp/gp-$n.log > /tmp/gp-$n.txt 2>&1 &"
	sh tools/stress/loginloop.sh 600 2222 > $C/T4r-$n-logins.txt 2>&1
	sleep 3; R "cat /tmp/gp-$n.txt" > $C/T4r-$n-probe.txt 2>/dev/null
	stopload
	lf=$(grep RESULT $C/T4r-$n-logins.txt | sed 's/.*: //'); ev=$(grep -c '^EVENT' $C/T4r-$n-probe.txt)
	cpus=$(grep '^EVENT' $C/T4r-$n-probe.txt | grep -o ' cpu=[0-9]*' | sort | uniq -c | tr -s ' ' | tr '\n' ',')
	st=$(R 'echo "$(cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor | tr "\n" "/") thp=$(grep -o "\[[a-z]*\]" /sys/kernel/mm/transparent_hugepage/enabled) maxT=$(cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -1)"')
	say "$(printf '%-12s load=%-9s logins: %-28s probe events: %-3s %s | %s' "$n" "$load" "$lf" "$ev" "$cpus" "$st")"
	sleep 5
}
: > $P; say "T4 repeat start on $(R 'uname -r'), no load"
vm() { R 'grep -E "^(thp_fault_alloc|thp_collapse_alloc|pgmigrate_success|compact_stall) " /proc/vmstat | tr "\n" " "'; }
for i in 1 2 3; do
	say "vmstat $(vm)"
	leg never$i none 'sh /tmp/glitchctl.sh thp never'
	say "vmstat $(vm)"
	leg always$i none true
done
say "vmstat $(vm)"
R 'sh /tmp/glitchctl.sh restore > /dev/null 2>&1'
R 'for f in /tmp/gp-never*.log /tmp/gp-always*.log; do echo "== $f"; cat $f; done' > $C/T4r-all-probe-logs.txt 2>/dev/null
say "T4r DONE"
