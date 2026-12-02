cat /proc/uptime
grep -E '^ *1:' /proc/tty/driver/serial
sleep 5
cat /proc/uptime
grep -E '^ *1:' /proc/tty/driver/serial
for t in /proc/[0-9]*/task/*; do c=$(cat $t/comm 2>/dev/null); case "$c" in pool-2-thread-*) p=${t#/proc/}; p=${p%%/*}; echo "$p $(tr '\0' ' ' < /proc/$p/cmdline) :: $c";; esac; done | sort -u
