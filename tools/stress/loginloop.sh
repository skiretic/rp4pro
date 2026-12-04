#!/bin/sh
# loginloop.sh N [PORT] [HOST]   (on the MAC; the handheld is reached over the USB ECM link)
# N public key logins that run `true`; counts and classifies the failures.
# PORT 2222 = the DEBUG3 sshd started by `glitchctl.sh sshd2 start` on the handheld; after the
# run `glitchctl.sh sshd2 log` there says why the server refused (signature check or key lookup).
# Key: $RP4_SSH_KEY or ~/.ssh/rp4pro_ed25519 (as tools/sd-install/push-files.py).
N=${1:-250}; PORT=${2:-22}; HOST=${3:-root@10.55.0.1}
KEY=${RP4_SSH_KEY:-$HOME/.ssh/rp4pro_ed25519}
E=$(mktemp -t loginloop.XXXXXX) || exit 2
i=0; fail=0; : > "$E.all"
while [ $i -lt "$N" ]; do
	i=$((i + 1))
	if ! ssh -i "$KEY" -p "$PORT" -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new \
		"$HOST" true 2> "$E"; then
		fail=$((fail + 1))
		m=$(tr '\n' ' ' < "$E" | tail -c 140)
		echo "$(date +%T) login $i: $m"
		echo "$m" >> "$E.all"
	fi
	[ $((i % 50)) -eq 0 ] && echo "  $i logins, $fail failures"
done
echo "RESULT port $PORT: $fail failures of $N logins"
[ -s "$E.all" ] && sed 's/port [0-9]*//' "$E.all" | sort | uniq -c | sort -rn
rm -f "$E" "$E.all"
