#!/bin/bash
# Re-apply tools/rootfs-overlay (+ tools/dma-gpu-diag.sh) on top of an existing rootfs.squashfs
# without a new mmdebstrap run (packages stay exactly as in the base image).
#   BASE=/Volumes/rp4build/rootfs/v5 IMG_DIR=/Volumes/rp4build/rootfs/v6 tools/rootfs-reoverlay.sh
# Runs inside the OrbStack VM "debian" as root; on macOS it re-execs itself there.
# Only for overlay-only changes: new units still need enabling (ENABLE="unit ...").
# EXTRA_OVERLAY=<dir> (optional) is applied after tools/rootfs-overlay, e.g. the Wi-Fi/BT
# firmware tree from tools/wifi-firmware.sh (vendor blobs: kept outside this repo).
# PKGS_ADD="pkg ..." (optional): apt-get install these into the unpacked base before the overlay
# (native arm64 chroot in the VM, no recommends as in build-rootfs.sh; the rest of the base stays
# as it was). Keep build-rootfs.sh PKGS in step so a full rebuild has them too.
# CHROOT_CMD="..." (optional): sh -c in the tree after the overlay + ENABLE (no mounts; for
# update-alternatives and similar). Keep build-rootfs.sh in step.
# CORES_ADD="name ..." (optional): install $CORES_DIR/<name>_libretro.so (tools/build-cores.sh
# output, default /Volumes/rp4build/rootfs/cores) into the libretro dir and refresh the cores
# MANIFEST copy; core data files $CORES_DIR/<name>.wad (PrBoom's prboom.wad) and
# $CORES_DIR/system/* go to the RetroArch system_directory, as build-rootfs.sh does.
set -euo pipefail
if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian sudo env BASE="${BASE:-}" IMG_DIR="${IMG_DIR:-}" CORES_ADD="${CORES_ADD:-}" CORES_DIR="${CORES_DIR:-}" ENABLE="${ENABLE:-}" CHROOT_CMD="${CHROOT_CMD:-}" PKGS_ADD="${PKGS_ADD:-}" EXTRA_OVERLAY="${EXTRA_OVERLAY:-}" \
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
if [ -n "${PKGS_ADD:-}" ]; then
	echo "== apt-get install $PKGS_ADD"
	for m in proc sys dev dev/pts; do mkdir -p "$ROOT/$m"; done
	mount -t proc proc "$ROOT/proc"; mount -t sysfs sys "$ROOT/sys"
	mount --bind /dev "$ROOT/dev"; mount --bind /dev/pts "$ROOT/dev/pts"
	cp -a "$ROOT/etc/resolv.conf" "$WORK/resolv.conf.base" 2>/dev/null || true
	rm -f "$ROOT/etc/resolv.conf"; cp /etc/resolv.conf "$ROOT/etc/resolv.conf"
	printf '#!/bin/sh\nexit 101\n' > "$ROOT/usr/sbin/policy-rc.d"; chmod 755 "$ROOT/usr/sbin/policy-rc.d"
	rc=0
	chroot "$ROOT" env DEBIAN_FRONTEND=noninteractive LC_ALL=C sh -c "apt-get update -q && \
		apt-get install -y -q --no-install-recommends $PKGS_ADD" || rc=$?
	chroot "$ROOT" dpkg-query -W $PKGS_ADD || rc=1
	chroot "$ROOT" apt-get clean
	rm -f "$ROOT/usr/sbin/policy-rc.d" "$ROOT/etc/resolv.conf"
	if [ -e "$WORK/resolv.conf.base" ] || [ -L "$WORK/resolv.conf.base" ]; then cp -a "$WORK/resolv.conf.base" "$ROOT/etc/resolv.conf"; fi
	umount "$ROOT/dev/pts" "$ROOT/dev" "$ROOT/sys" "$ROOT/proc"
	[ "$rc" = 0 ] || { echo "package install failed ($rc)"; exit 1; }
	# same trim as build-rootfs.sh
	rm -rf "$ROOT"/var/lib/apt/lists/* "$ROOT"/var/cache/apt/*.bin "$ROOT"/var/cache/apt/archives/*.deb \
		"$ROOT"/var/log/*.log "$ROOT"/var/log/apt/* "$ROOT"/tmp/* "$ROOT"/var/cache/debconf/*-old
	find "$ROOT" -name __pycache__ -type d -prune -exec rm -rf {} +
fi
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
if [ -n "${CORES_ADD:-}" ]; then
	CD=${CORES_DIR:-/Volumes/rp4build/rootfs/cores}
	LR=/usr/lib/aarch64-linux-gnu/libretro
	SYS=/root/.local/share/retroarch/system
	echo "== cores from $CD: $CORES_ADD"
	for c in $CORES_ADD; do
		test -s "$CD/${c}_libretro.so" || { echo "no $CD/${c}_libretro.so"; exit 1; }
		install -m 644 -o 0 -g 0 "$CD/${c}_libretro.so" "$ROOT$LR/"
		grep "^$c " "$CD/MANIFEST" || echo "WARN: $c not in $CD/MANIFEST"
		[ -e "$ROOT/usr/share/libretro/info/${c}_libretro.info" ] || echo "WARN: no ${c}_libretro.info"
		if [ -s "$CD/$c.wad" ]; then
			install -D -m 644 -o 0 -g 0 "$CD/$c.wad" "$ROOT$SYS/$c.wad"
			echo "core data: $SYS/$c.wad"
		fi
	done
	install -D -m 644 -o 0 -g 0 "$CD/MANIFEST" "$ROOT/usr/share/doc/rp4pro/cores-MANIFEST"
	if [ -d "$CD/system" ]; then mkdir -p "$ROOT$SYS"; cp -r "$CD/system/." "$ROOT$SYS/"; fi
fi
for u in $ENABLE; do chroot "$ROOT" systemctl enable "$u"; done
if [ -n "${CHROOT_CMD:-}" ]; then
	echo "== chroot: $CHROOT_CMD"
	chroot "$ROOT" /bin/sh -ec "$CHROOT_CMD"
fi
chmod 700 "$ROOT/root"
find "$ROOT" -newermt "@$SOURCE_DATE_EPOCH" -print0 | xargs -0r touch --no-dereference --date="@$SOURCE_DATE_EPOCH"
SQ="$IMG_DIR/rootfs.squashfs"
rm -f "$SQ"
mksquashfs "$ROOT" "$SQ" -comp xz -b 1M -noappend -no-progress -reproducible \
	-mkfs-time "$SOURCE_DATE_EPOCH" -all-time "$SOURCE_DATE_EPOCH" > /dev/null
(cd "$IMG_DIR" && sha256sum rootfs.squashfs > rootfs.squashfs.sha256)
ls -l "$SQ"; cat "$IMG_DIR/rootfs.squashfs.sha256"
rm -rf "$WORK"
