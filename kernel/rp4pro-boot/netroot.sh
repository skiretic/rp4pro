#!/bin/sh
# netroot [url]            fetch a squashfs rootfs over USB-NCM and switch to it
# netroot --prepare [url]  only fetch + mount (used by /init's auto mode)
# Layout: squashfs image in its own tmpfs, loop-mounted read-only as the lower
# layer, tmpfs upper, overlayfs at /newroot.  The switch itself must run as
# PID 1: from a shell, netroot asks busybox init (SIGQUIT -> ::restart:) to
# exec /bin/netroot-switch, which moves /dev /proc /sys /run and switch_roots.
PREP=""
[ "$1" = "--prepare" ] && { PREP=1; shift; }
URL=${1:-http://10.55.0.2:8000/rootfs.squashfs}
N=/netroot
log() { echo "netroot: $*"; echo "netroot: $*" > /dev/kmsg 2>/dev/null; echo "netroot: $*" > /dev/tty1 2>/dev/null; }
fail() { log "FAILED: $*"; undo; exit 1; }
undo() {
	umount /newroot 2>/dev/null; umount $N/lower 2>/dev/null
	umount $N/rw 2>/dev/null; umount $N/img 2>/dev/null; rm -f /tmp/netroot-ready
}
undo
ip addr show 2>/dev/null | grep -q 'inet 10.55.0.1/' || \
	fail "USB network is down: run usbnet, reconnect the ACM shell, then netroot"
mkdir -p $N/img $N/lower $N/rw /newroot
mount -t tmpfs -o size=7g,mode=0700 netroot-img $N/img || fail "tmpfs for image"
log "wget $URL"
wget -O $N/img/rootfs.squashfs "$URL" || fail "download (is the host serving it on 10.55.0.2:8000?)"
log "got $(wc -c < $N/img/rootfs.squashfs) bytes"
mount -t squashfs -o loop,ro $N/img/rootfs.squashfs $N/lower || fail "squashfs loop mount"
mount -t tmpfs -o mode=0755 netroot-rw $N/rw || fail "tmpfs upper"
mkdir -p $N/rw/upper $N/rw/work
mount -t overlay overlay -o lowerdir=$N/lower,upperdir=$N/rw/upper,workdir=$N/rw/work /newroot \
	|| fail "overlay mount"
[ -x /newroot/sbin/init ] || [ -L /newroot/sbin/init ] || fail "no /sbin/init in the image"
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run
# modules of this kernel, if the initramfs carries any (none while
# everything needed is built in); lands in the tmpfs upper layer.
if [ -d /lib/modules/$(uname -r) ]; then
	mkdir -p /newroot/lib/modules
	cp -a /lib/modules/$(uname -r) /newroot/lib/modules/ && log "copied /lib/modules/$(uname -r)"
fi
touch /tmp/netroot-ready
log "rootfs ready on /newroot"
[ -n "$PREP" ] && exit 0
log "switching root (busybox init restart -> netroot-switch)"
sync
kill -QUIT 1
