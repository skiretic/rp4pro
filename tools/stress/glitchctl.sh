#!/bin/sh
# glitchctl.sh - knobs, synthetic loads and a local login loop for the cpu-glitch hunt
# (research/cpu-glitch.md section 5).  Runs ON THE HANDHELD as root (netroot or SD-boot Debian).
# Writes: cpufreq sysfs (governor, min, setspeed), the THP switch, files under /tmp/glitch.
# Nothing on the SD card, no PMIC.  The only firmware words are written by `vmargin` (image 23v, through
# the driver's debugfs file: OPP table voltages in the MCUPM CSRAM, never above the stock table's top
# voltage of each cluster).  `restore` puts the knobs back.
#
#   status                      governors, OPPs, THP, cpuidle, memory, swap, vmstat, IRQ CPUs, driver state
#                               (on image 23v the state has the vmargin and the effective table)
#   gov NAME                    all policies: schedutil | performance | userspace
#   fix LL L B                  userspace governor at fixed kHz, e.g. fix 1350000 1740000 1632000
#   floors | nofloors           stock "Normal" mode minimum (1350000 1335000 1370000) / table minimum
#   thp always|madvise|never    transparent hugepages (system wide)
#   restore                     vmargin 0 (23v), schedutil, table minimum and maximum, THP always
#   vmargin                     image 23v, research/cpu-glitch.md s6: show the margin, the effective table
#                               (MHz:uV per OPP), the EEM flags and the firmware's rail words
#   vmargin N|off|max [MASK] [force]   N extra 6.25 mV steps on every OPP of the domains in MASK, capped at
#                               that domain's OPP 0 voltage (off = 0 = stock table, max = 64 = every OPP at
#                               the top voltage).  MASK: all (default, 0xf) | little (LL+CCI = rail vproc2,
#                               0x9) | big (L+B = rail vproc1, 0x6) | ll | l | b | cci | a number (bit 0 LL,
#                               1 L, 2 B, 3 CCI).  force: rewrite the tables in MASK even when unchanged
#                               (with N = 0: the EEM update flag alone, stock table).
#                               AFTER a change make every cluster change OPP once (vkick, or `fix` to another
#                               frequency and back) and check the rails with railwatch.py before a test leg.
#   vkick                       userspace-governed policies: one OPP change and back (100 ms away)
#   sshd2 start|stop|log        second sshd on port 2222, LogLevel DEBUG3 -> /tmp/glitch/sshd.log,
#                               PerSourcePenalties off, extra key file /tmp/glitch/ak
#   selflogin N [SLEEP_MS]      N logins handheld -> 127.0.0.1:2222 (no USB, no network RX)
#   rxsink [PORT]               TCP sink (plain, no crypto); Mac: dd if=/dev/zero bs=1m count=4096 | nc 10.55.0.1 5001
#   pagecache SECONDS [DIR]     read files under DIR (default /mnt/sd/Roms) to /dev/null: page cache
#                               full of clean pages, steady reclaim, no writes
#   neon CPU SECONDS            NEON-heavy userspace load pinned to CPU (stand-in for sshd decrypt)
#   duty CPU BUSY_MS IDLE_MS SECONDS   on/off load pinned to CPU: makes schedutil hop that policy
#   hop POLICY LOW HIGH PERIOD_MS SECONDS   userspace governor on policyN toggling LOW/HIGH kHz every
#                               PERIOD_MS (previous governor restored at the end)
P=/sys/devices/system/cpu/cpufreq
T=/sys/kernel/mm/transparent_hugepage
G=/tmp/glitch
M=${GLITCHCTL_MCUPM:-/sys/kernel/debug/mtk-mcupm-cpufreq}
cmd=$1
[ $# -gt 0 ] && shift

govs() { for p in $P/policy*; do printf '%s ' "$(cat $p/scaling_governor)"; done; echo; }
setgov() { for p in $P/policy*; do echo "$1" > $p/scaling_governor || exit 1; done; }
# the firmware's own words, one csram read: rails (10 uV) and the current OPP index per domain
vmrails() {
	cs=$(cat $M/csram 2>/dev/null) || { echo "no $M/csram"; return 1; }
	w() { x=$(echo "$cs" | grep "^$1 = " | cut -d' ' -f3); echo $((x)); }
	echo "fw rails: vproc1 $(( $(w 0330) * 10 )) vsram1 $(( $(w 0338) * 10 )) uV (L idx $(w 0358), B idx $(w 035c)); vproc2 $(( $(w 032c) * 10 )) vsram2 $(( $(w 0334) * 10 )) uV (LL idx $(w 0354), CCI idx $(w 0360)); eem flags $(w 0300) $(w 0304) $(w 0308) $(w 030c)"
}
hot() {
	m=0; n=none
	for z in /sys/class/thermal/thermal_zone*; do
		t=$(cat $z/temp 2>/dev/null) || continue
		case "$t" in ''|*[!0-9]*) continue ;; esac
		[ "$t" -gt "$m" ] && [ "$t" -lt 150000 ] && { m=$t; n=$(cat $z/type 2>/dev/null); }
	done
	echo "$n $m mC"
}

case "$cmd" in
status)
	uname -r
	tr ' ' '\n' < /proc/cmdline | grep -E 'rp4pro=|mcupm'
	for p in $P/policy*; do
		echo "$(basename $p): gov $(cat $p/scaling_governor) cur $(cat $p/scaling_cur_freq) hw $(cat $p/cpuinfo_cur_freq 2>/dev/null) min $(cat $p/scaling_min_freq) max $(cat $p/scaling_max_freq) trans $(cat $p/stats/total_trans 2>/dev/null)"
	done
	echo "thp: $(cat $T/enabled); defrag: $(cat $T/defrag); khugepaged defrag $(cat $T/khugepaged/defrag) pages_collapsed $(cat $T/khugepaged/pages_collapsed)"
	printf 'cpuidle (name:disable): '
	for s in /sys/devices/system/cpu/cpu0/cpuidle/state* /sys/devices/system/cpu/cpu4/cpuidle/state*; do
		[ -d "$s" ] && printf '%s/%s:%s ' "$(echo $s | cut -d/ -f6)" "$(cat $s/name)" "$(cat $s/disable)"
	done
	echo
	echo "hottest: $(hot)"
	grep -E '^(MemTotal|MemFree|MemAvailable|Cached|Dirty|Writeback|AnonHugePages|SwapTotal|SwapFree):' /proc/meminfo | tr -s ' ' | tr '\n' ';'
	echo
	echo "swaps: $(sed 1d /proc/swaps | tr '\n' ';')"
	grep -E '^(pgmigrate_success|compact_stall|compact_daemon_wake|thp_fault_alloc|thp_collapse_alloc|thp_split_page|pgscan_direct|pgsteal_kswapd|pgmajfault) ' /proc/vmstat | tr '\n' ';'
	echo
	echo "IRQ counts per CPU (usb, sd, mcupm):"
	grep -E 'CPU0|mtu3|usb|msdc|mmc|mcupm' /proc/interrupts | cut -c1-140
	[ -r $M/state ] && cat $M/state
	[ -e $M/vmargin ] || echo "vmargin: not in this kernel (image 23v has it)"
	;;
gov)
	[ -n "$1" ] || { echo "gov NAME"; exit 2; }
	setgov "$1"; govs
	;;
fix)
	[ $# -eq 3 ] || { echo "fix LL_KHZ L_KHZ B_KHZ"; exit 2; }
	setgov userspace
	echo "$1" > $P/policy0/scaling_setspeed
	echo "$2" > $P/policy4/scaling_setspeed
	echo "$3" > $P/policy7/scaling_setspeed
	sleep 1
	for p in $P/policy*; do echo "$(basename $p): $(cat $p/scaling_governor) cur $(cat $p/scaling_cur_freq) hw $(cat $p/cpuinfo_cur_freq 2>/dev/null)"; done
	;;
floors)
	echo 1350000 > $P/policy0/scaling_min_freq
	echo 1335000 > $P/policy4/scaling_min_freq
	echo 1370000 > $P/policy7/scaling_min_freq
	for p in $P/policy*; do echo "$(basename $p): min $(cat $p/scaling_min_freq) max $(cat $p/scaling_max_freq)"; done
	;;
nofloors)
	for p in $P/policy*; do cat $p/cpuinfo_min_freq > $p/scaling_min_freq; echo "$(basename $p): min $(cat $p/scaling_min_freq)"; done
	;;
thp)
	case "$1" in always|madvise|never) echo "$1" > $T/enabled; cat $T/enabled ;; *) echo "thp always|madvise|never"; exit 2 ;; esac
	;;
vmargin)
	[ -e $M/vmargin ] || { echo "no $M/vmargin: not image 23v (or debugfs not mounted)"; exit 2; }
	if [ $# -eq 0 ]; then cat $M/vmargin; vmrails; exit 0; fi
	n=$1; m=$2; f=
	case "$n" in off) n=0 ;; max) n=64 ;; esac
	[ "$m" = force ] && { m=; f=" force"; }
	[ "$3" = force ] && f=" force"
	case "$m" in ''|all) m=0xf ;; little) m=0x9 ;; big) m=0x6 ;; ll|LL) m=0x1 ;; l|L) m=0x2 ;; b|B) m=0x4 ;; cci|CCI) m=0x8 ;; esac
	echo "before: $(head -n 1 $M/vmargin | cut -d';' -f1); $(vmrails)"
	echo "$n $m$f" > $M/vmargin || { echo "vmargin '$n $m$f' refused: $(dmesg | grep -i vmargin | tail -n 1)"; exit 1; }
	sleep 0.3
	cat $M/vmargin
	echo "after:  $(vmrails)"
	dmesg | grep 'vmargin' | tail -n 2
	echo "now change the OPP of every cluster once (vkick or fix), then: python3 railwatch.py 5 20 --all"
	;;
vkick)
	for p in $P/policy*; do
		b=$(basename $p)
		[ "$(cat $p/scaling_governor)" = userspace ] || { echo "$b: governor $(cat $p/scaling_governor), not kicked"; continue; }
		s=$(cat $p/scaling_setspeed); o=$(cat $p/cpuinfo_min_freq)
		if [ "$s" = "$o" ]; then case "$b" in policy0) o=600000 ;; policy4) o=700000 ;; policy7) o=921000 ;; esac; fi
		echo "$o" > $p/scaling_setspeed; sleep 0.1; echo "$s" > $p/scaling_setspeed
		echo "$b: $s -> $o -> $s kHz"
	done
	sleep 0.3
	vmrails
	;;
restore)
	if [ -e $M/vmargin ]; then echo "0 0xf" > $M/vmargin && echo "$(head -n 1 $M/vmargin | cut -d';' -f1)"; fi
	for p in $P/policy*; do
		cat $p/cpuinfo_max_freq > $p/scaling_max_freq
		cat $p/cpuinfo_min_freq > $p/scaling_min_freq
	done
	setgov schedutil
	echo always > $T/enabled
	govs; cat $T/enabled
	;;
sshd2)
	mkdir -p $G && chmod 700 $G
	case "$1" in
	start)
		[ -f $G/key ] || ssh-keygen -q -t ed25519 -N '' -f $G/key
		cp $G/key.pub $G/ak && chmod 600 $G/ak
		[ -f $G/sshd.pid ] && kill "$(cat $G/sshd.pid)" 2>/dev/null
		: > $G/sshd.log
		/usr/sbin/sshd -p 2222 -o LogLevel=DEBUG3 -o PidFile=$G/sshd.pid -o PerSourcePenalties=no \
			-o "AuthorizedKeysFile=$G/ak .ssh/authorized_keys" -o StrictModes=no -E $G/sshd.log
		sleep 1
		echo "sshd on port 2222, pid $(cat $G/sshd.pid 2>/dev/null), log $G/sshd.log"
		;;
	stop)
		[ -f $G/sshd.pid ] && kill "$(cat $G/sshd.pid)" && echo stopped
		;;
	log)
		# why a login failed: signature check, key lookup, or something else
		echo "logins: $(grep -c 'Accepted publickey' $G/sshd.log) accepted"
		grep -a -E 'unverified|incorrect signature|key not found|Failed publickey|error:|fatal:|bad |refus|penalt|Connection (closed|reset)|message authentication|Corrupted' $G/sshd.log | sed 's/^debug[0-9]: //' | sort | uniq -c | sort -rn | head -40
		;;
	*) echo "sshd2 start|stop|log"; exit 2 ;;
	esac
	;;
selflogin)
	n=${1:-200}; ms=${2:-0}
	[ -f $G/key ] || { echo "run: glitchctl.sh sshd2 start"; exit 2; }
	i=0; fail=0; : > $G/selflogin.err
	while [ $i -lt "$n" ]; do
		i=$((i + 1))
		if ! ssh -i $G/key -p 2222 -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=no \
			-o UserKnownHostsFile=/dev/null -o LogLevel=ERROR root@127.0.0.1 true 2> $G/one.err; then
			fail=$((fail + 1))
			echo "$(date +%T) login $i: $(tr '\n' ' ' < $G/one.err | cut -c1-200)" | tee -a $G/selflogin.err
		fi
		[ $((i % 50)) -eq 0 ] && echo "  $i logins, $fail failures"
		[ "$ms" -gt 0 ] && sleep "$(awk "BEGIN{print $ms/1000}")"
	done
	echo "RESULT selflogin: $fail failures of $n logins; governors $(govs)"
	;;
rxsink)
	exec python3 - "${1:-5001}" <<'EOF'
import socket, sys, time
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(('', int(sys.argv[1]))); s.listen(1)
print('rxsink: listening on port', sys.argv[1], flush=True)
while True:
    c, a = s.accept(); n = 0; t = time.time()
    while True:
        b = c.recv(1 << 20)
        if not b:
            break
        n += len(b)
    dt = max(time.time() - t, 1e-3)
    print('rxsink: %d MiB from %s in %.1f s (%.1f MiB/s)' % (n >> 20, a[0], dt, n / dt / 1048576), flush=True)
EOF
	;;
pagecache)
	secs=${1:-120}; dir=${2:-/mnt/sd/Roms}
	[ -d "$dir" ] || { echo "no $dir"; exit 2; }
	end=$(( $(date +%s) + secs )); n=0
	while [ "$(date +%s)" -lt $end ]; do
		find "$dir" -type f -size +8M 2>/dev/null > $G.files || true
		[ -s $G.files ] || { echo "no big files under $dir"; exit 2; }
		while IFS= read -r f; do
			[ "$(date +%s)" -lt $end ] || break
			cat "$f" > /dev/null; n=$((n + 1))
		done < $G.files
	done
	rm -f $G.files
	echo "pagecache: $n files read; $(grep -E '^(MemFree|Cached):' /proc/meminfo | tr -s ' ' | tr '\n' ' ')"
	;;
neon)
	[ $# -eq 2 ] || { echo "neon CPU SECONDS"; exit 2; }
	if command -v openssl > /dev/null; then
		taskset -c "$1" openssl speed -seconds "$2" -evp chacha20-poly1305 2>&1 | tail -n 2
	else
		taskset -c "$1" python3 - "$2" <<'EOF'
import hashlib, sys, time
b = bytes(1 << 20); end = time.time() + float(sys.argv[1]); n = 0
while time.time() < end:
    hashlib.sha256(b).digest(); n += 1
print('neon: %d MiB of sha256 (ARMv8 CE, NEON registers)' % n)
EOF
	fi
	;;
duty)
	[ $# -eq 4 ] || { echo "duty CPU BUSY_MS IDLE_MS SECONDS"; exit 2; }
	exec taskset -c "$1" python3 - "$2" "$3" "$4" <<'EOF'
import sys, time
busy, idle, secs = float(sys.argv[1]) / 1e3, float(sys.argv[2]) / 1e3, float(sys.argv[3])
end = time.time() + secs; n = 0
while time.time() < end:
    t = time.time() + busy
    while time.time() < t:
        n += 1
    time.sleep(idle)
print('duty: done')
EOF
	;;
hop)
	[ $# -eq 5 ] || { echo "hop POLICY LOW_KHZ HIGH_KHZ PERIOD_MS SECONDS"; exit 2; }
	exec python3 - "$@" <<'EOF'
import signal, sys, time
pol, lo, hi, per, secs = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]) / 1e3, float(sys.argv[5])
d = '/sys/devices/system/cpu/cpufreq/policy%s/' % pol
old = open(d + 'scaling_governor').read().strip()
def put(name, v):
    with open(d + name, 'w') as f:
        f.write(v)
def back(*a):
    put('scaling_governor', old); print('hop: policy%s back to %s' % (pol, old)); sys.exit(0)
signal.signal(signal.SIGINT, back); signal.signal(signal.SIGTERM, back)
put('scaling_governor', 'userspace')
t0 = int(open(d + 'stats/total_trans').read()); end = time.time() + secs; n = 0
while time.time() < end:
    put('scaling_setspeed', hi if n & 1 else lo); n += 1
    time.sleep(per)
print('hop: policy%s %s <-> %s kHz, %d writes, total_trans +%d' % (pol, lo, hi, n, int(open(d + 'stats/total_trans').read()) - t0))
back()
EOF
	;;
*)
	sed -n '2,36p' "$0"
	;;
esac
