#!/bin/sh
# sigloop.sh N [CPULIST]   (on the handheld; needs openssh-client; writes only /tmp/glitch/sig)
# Fresh-process signature checks with the real OpenSSH code: every iteration execs
# `ssh-keygen -Y verify` (sshkey_verify -> ed25519 -> EVP SHA-512 one-shot, the check the sshd
# monitor does at a public key login), N times per worker.  CPULIST like 4-7 or 0,4,7 starts one
# pinned worker per CPU; without it one unpinned worker.  A healthy system prints 0 failures.
# Needs no network, so it separates "login machinery" from "USB / network receive".
N=${1:-2000}; CPUS=${2:-}
D=/tmp/glitch/sig
mkdir -p $D && cd $D || exit 2
[ -f key ] || ssh-keygen -q -t ed25519 -N '' -f key
head -c 200 /dev/urandom | base64 > msg
rm -f msg.sig
ssh-keygen -q -Y sign -f key -n file msg 2> /dev/null || { echo "sign failed"; exit 2; }
echo "glitch $(cat key.pub)" > allowed
ok=0
for i in 1 2 3; do
	ssh-keygen -q -Y verify -f allowed -I glitch -n file -s msg.sig < msg > /dev/null 2>&1 && ok=$((ok + 1))
done
[ $ok -eq 3 ] || { echo "setup: only $ok of 3 reference verifications passed (glitch during setup?)"; exit 2; }
cat > worker.sh <<'EOF'
f=0; i=0
while [ $i -lt "$2" ]; do
	i=$((i + 1))
	ssh-keygen -q -Y verify -f allowed -I glitch -n file -s msg.sig < msg > /dev/null 2> err.$1 || {
		f=$((f + 1)); echo "$(date +%T) worker $1 iteration $i: $(tr '\n' ' ' < err.$1 | cut -c1-160)"; }
done
echo "worker $1: $f failures of $2 verifications"
EOF
t0=$(date +%s)
if [ -z "$CPUS" ]; then
	sh worker.sh any "$N"
else
	for c in $(echo "$CPUS" | tr ',' ' '); do
		case "$c" in
		*-*) a=${c%-*}; b=${c#*-} ;;
		*) a=$c; b=$c ;;
		esac
		while [ "$a" -le "$b" ]; do
			taskset -c "$a" sh worker.sh "cpu$a" "$N" &
			a=$((a + 1))
		done
	done
	wait
fi
echo "sigloop: $(( $(date +%s) - t0 )) s; governors $(cat /sys/devices/system/cpu/cpufreq/policy*/scaling_governor 2>/dev/null | tr '\n' ' ')"
