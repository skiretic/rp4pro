#!/bin/sh
# Serve rootfs.squashfs to the device's `netroot` (wget http://10.55.0.2:8000/rootfs.squashfs).
# Binds 10.55.0.2 (the Mac's end of the USB NCM link); if that address is not up yet,
# falls back to 0.0.0.0 (all interfaces, incl. LAN: the image has a known root password).
# Usage: tools/serve-rootfs.sh [dir]   (default /Volumes/rp4build/rootfs)
DIR=${1:-/Volumes/rp4build/rootfs}
PORT=8000
cd "$DIR" || exit 1
[ -f rootfs.squashfs ] || { echo "no rootfs.squashfs in $DIR"; exit 1; }
[ -f rootfs.squashfs.sha256 ] && cat rootfs.squashfs.sha256
ls -la rootfs.squashfs
if ifconfig 2>/dev/null | grep -q 'inet 10\.55\.0\.2 '; then
	echo "serving $DIR on 10.55.0.2:$PORT"
	exec python3 -m http.server "$PORT" --bind 10.55.0.2
fi
echo "10.55.0.2 not configured (set it on the device's NCM interface, e.g."
echo "  sudo ifconfig <enX> inet 10.55.0.2 netmask 255.255.255.0); falling back to 0.0.0.0:$PORT"
exec python3 -m http.server "$PORT" --bind 0.0.0.0
