#!/bin/sh
# Runs as PID 1 (exec'd by /init or by busybox init's ::restart: action).
# Moves the pseudo filesystems into /newroot and switch_roots to /sbin/init;
# if anything is missing, falls back to busybox init so the shells come back.
log() { echo "netroot-switch: $*" > /dev/kmsg 2>/dev/null; echo "netroot-switch: $*" > /dev/tty1 2>/dev/null; }
if [ -f /tmp/netroot-ready ] && [ -d /newroot/dev ]; then
	for m in dev proc sys run; do
		grep -q " /$m " /proc/mounts && mount -o move /$m /newroot/$m
	done
	log "exec switch_root /newroot /sbin/init"
	exec switch_root /newroot /sbin/init
	log "switch_root failed"
fi
log "rootfs not ready, back to busybox init"
exec /bin/busybox init
