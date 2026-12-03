#!/bin/bash
# Re-apply tools/rootfs-overlay (+ tools/dma-gpu-diag.sh) on top of an existing rootfs.squashfs
# without a new mmdebstrap run (packages stay exactly as in the base image).
#   BASE=/Volumes/rp4build/rootfs/v5 IMG_DIR=/Volumes/rp4build/rootfs/v6 tools/rootfs-reoverlay.sh
# Runs inside the OrbStack VM "debian" as root; on macOS it re-execs itself there.
# Only for overlay-only changes: new units still need enabling (ENABLE="unit ...").
# EXTRA_OVERLAY=<dir> (optional) is applied after tools/rootfs-overlay, e.g. the Wi-Fi/BT
# firmware tree from tools/wifi-firmware.sh (vendor blobs: kept outside this repo).
set -euo pipefail
if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian sudo env BASE="${BASE:-}" IMG_DIR="${IMG_DIR:-}" ENABLE="${ENABLE:-}" EXTRA_OVERLAY="${EXTRA_OVERLAY:-}" \
		bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi
[ "$(id -u)" = 0 ] || exec sudo -E bash "$0" "$@"
HERE=$(cd "$(dirname "$0")" && pwd)
OVERLAY="$HERE/rootfs-overlay"
: "${BASE:?BASE dir with rootfs.squashfs}" "${IMG_DIR:?IMG_DIR output dir}"
WORK=/var/tmp/rp4reoverlay
ROOT=$WORK/root
rm -rf "$WORK"; mkdir -p "$WORK" "$IMG_DIR"
unsquashfs -no-progress -d "$ROOT" "$BASE/rootfs.squashfs" > /dev/null
# Image timestamp of the base (all files carry it: -all-time).
SOURCE_DATE_EPOCH=$(stat -c %Y "$ROOT/etc/os-release")
echo "== overlay files that differ from the base"
(cd "$OVERLAY" && find . -type f ! -name .DS_Store ! -name '._*' | sort) | while read -r f; do
	cmp -s "$OVERLAY/$f" "$ROOT/$f" || echo "changed: ${f#.}"
done
tar -C "$OVERLAY" --exclude=.DS_Store --exclude='._*' --owner=0 --group=0 --no-xattrs -cf - . \
	| tar -C "$ROOT" --no-overwrite-dir -xpf -
install -m 0755 -o 0 -g 0 "$HERE/dma-gpu-diag.sh" "$ROOT/usr/local/bin/dma-gpu-diag.sh"
if [ -n "${EXTRA_OVERLAY:-}" ]; then
	echo "== extra overlay $EXTRA_OVERLAY"
	(cd "$EXTRA_OVERLAY" && find . -type f ! -name SHA256SUMS | sort)
	tar -C "$EXTRA_OVERLAY" --exclude=SHA256SUMS --owner=0 --group=0 --no-xattrs -cf - . \
		| tar -C "$ROOT" --no-overwrite-dir -xpf -
fi
for u in $ENABLE; do chroot "$ROOT" systemctl enable "$u"; done
chmod 700 "$ROOT/root"
find "$ROOT" -newermt "@$SOURCE_DATE_EPOCH" -print0 | xargs -0r touch --no-dereference --date="@$SOURCE_DATE_EPOCH"
SQ="$IMG_DIR/rootfs.squashfs"
rm -f "$SQ"
mksquashfs "$ROOT" "$SQ" -comp xz -b 1M -noappend -no-progress -reproducible \
	-mkfs-time "$SOURCE_DATE_EPOCH" -all-time "$SOURCE_DATE_EPOCH" > /dev/null
(cd "$IMG_DIR" && sha256sum rootfs.squashfs > rootfs.squashfs.sha256)
ls -l "$SQ"; cat "$IMG_DIR/rootfs.squashfs.sha256"
rm -rf "$WORK"
