#!/bin/bash
# Build the rp4pro Debian trixie arm64 userland.
#   -> $OUT/rootfs.squashfs (+ .sha256)          netroot RAM boot (default)
#   -> $OUT/rootfs-ext4.simg (+ .sha256)         with --ext4: fastboot flash userdata
# Runs inside the OrbStack VM "debian"; on macOS it re-execs itself there.
# Docs: research/rootfs.md
#
# Env knobs:
#   OUT=/Volumes/rp4build/rootfs  WORK=/var/tmp/rp4rootfs
#   IMG_DIR=$OUT                  where the squashfs/ext4 go (e.g. $OUT/v4 to keep an older build)
#   SNAPSHOT=20261202T000000Z     use snapshot.debian.org (reproducible input)
#   SOURCE_DATE_EPOCH=<int>       fixed timestamps (default: from SNAPSHOT, else now)
#   COMP=xz|zstd                  squashfs compressor (default xz)
#   EXT4_SIZE=6G                  ext4 image size
set -euo pipefail

if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian sudo env OUT="${OUT:-}" IMG_DIR="${IMG_DIR:-}" WORK="${WORK:-}" SNAPSHOT="${SNAPSHOT:-}" \
		SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-}" COMP="${COMP:-}" EXT4_SIZE="${EXT4_SIZE:-}" \
		bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi
[ "$(id -u)" = 0 ] || exec sudo -E bash "$0" "$@"

WANT_EXT4=0
for a in "$@"; do
	case "$a" in
		--ext4) WANT_EXT4=1 ;;
		-h|--help) sed -n 2,14p "$0"; exit 0 ;;
		*) echo "unknown arg $a"; exit 2 ;;
	esac
done

HERE=$(cd "$(dirname "$0")" && pwd)
OVERLAY="$HERE/rootfs-overlay"
OUT=${OUT:-/Volumes/rp4build/rootfs}
WORK=${WORK:-/var/tmp/rp4rootfs}
IMG_DIR=${IMG_DIR:-$OUT}
COMP=${COMP:-xz}
EXT4_SIZE=${EXT4_SIZE:-6G}
SUITE=trixie
ROOT="$WORK/root"
CACHE="$OUT/cache"
CORES_DIR=${CORES_DIR:-$OUT/cores}          # from tools/build-cores.sh
MESA_TGZ=${MESA_TGZ:-/Volumes/rp4build/mesa-out/mesa-g77-25.0.7-rp4pro.tar.gz}
ARMSX2_TGZ=${ARMSX2_TGZ:-/Volumes/rp4build/armsx2/armsx2-libretro-rp4pro-b97f4f1e499d.tar.gz}
ARCHLIB=aarch64-linux-gnu

if [ -n "${SNAPSHOT:-}" ]; then
	MIRROR="http://snapshot.debian.org/archive/debian/$SNAPSHOT"
	SECMIRROR="http://snapshot.debian.org/archive/debian-security/$SNAPSHOT"
	SRCOPT="[check-valid-until=no]"
	: "${SOURCE_DATE_EPOCH:=$(date -u -d "$(echo "$SNAPSHOT" | sed -E 's/(....)(..)(..)T(..)(..)(..)Z/\1-\2-\3 \4:\5:\6/')" +%s)}"
else
	MIRROR=http://deb.debian.org/debian
	SECMIRROR=http://deb.debian.org/debian-security
	SRCOPT=""
fi
: "${SOURCE_DATE_EPOCH:=$(date +%s)}"
export SOURCE_DATE_EPOCH

for t in mmdebstrap mksquashfs; do
	command -v $t >/dev/null || { echo "missing $t: apt install mmdebstrap squashfs-tools"; exit 1; }
done
if [ $WANT_EXT4 = 1 ]; then
	command -v img2simg >/dev/null || { echo "missing img2simg: apt install android-sdk-libsparse-utils"; exit 1; }
fi

# Root password "rp4pro" (private USB link only). Fixed salt -> reproducible.
ROOT_HASH=$(openssl passwd -6 -salt rp4prosalt rp4pro)

PKGS=(
	# base / init
	systemd systemd-sysv udev dbus kmod procps iproute2 iputils-ping netbase
	util-linux e2fsprogs busybox less nano
	# audio (alsamixer/amixer/alsactl/aplay)
	alsa-utils
	# remote access
	dropbear openssh-sftp-server openssh-server
	# debug tools
	evtest kmscube fbset htop i2c-tools pciutils usbutils strace mesa-utils-bin
	# graphics: Mesa software (llvmpipe, kms_swrast), sway (pixman renderer)
	libgl1-mesa-dri libegl-mesa0 libegl1 libgles2 libgbm1 sway swaybg seatd foot grim
	fonts-dejavu-core
	# RetroArch + libretro cores available in trixie
	retroarch retroarch-assets libretro-core-info
	libretro-nestopia libretro-bsnes-mercury-performance libretro-mgba
	libretro-gambatte libretro-beetle-wswan libretro-beetle-vb libretro-desmume
	# Wi-Fi / BT userland (kernel image 16+: modules loaded by hand, research/wifi-bt.md s10)
	iw rfkill wireless-regdb wpasupplicant bluez
	# power key daemon
	python3-minimal python3-evdev
	# runtime deps of built cores (flycast: OpenMP; armsx2: libcurl)
	libgomp1 libcurl4t64
	# runtime deps of the bundled GPU Mesa (/opt/mesa-g77, disabled) + GPU test tools
	libglvnd0 libgl1 libglx0 libdrm2 libexpat1 libwayland-server0 libxcb-dri3-0 libxcb-glx0
	libxcb-present0 libxcb-randr0 libxcb-shm0 libxcb-sync1 libxcb-xfixes0 libxshmfence1
	libxext6 libxxf86vm1 glmark2-es2-drm glmark2-es2-wayland
)

# Free homebrew ROMs (URL, sha256). Licenses: see /root/roms/LICENSES.txt.
ROMS=(
	"https://github.com/AntonioND/ucity/releases/download/v1.3/ucity.gbc 9422ee2ca7b7ea1d46b58b2a429fff3f354dfd3e732dee1e7ae6220f148ce6e0"
	"https://github.com/pinobatch/thwaite-nes/releases/download/v0.04/thwaite.nes a2df24d9c9f72e56c2fdc4c703becc47a5700ad0158da8208247635ebeb3779c"
	"https://github.com/pinobatch/240p-test-mini/releases/download/v0.23/240pee.nes 04f01d7372f66ea2befe325b9bd655a9fcc395a31fa46d9466286bb8f9d2e62e"
	"https://github.com/pinobatch/240p-test-mini/releases/download/v0.23/gb240p.gb 733eb6e7ec0719752ddd5fcda4e715c2f2e20f4ac4bc971c4bd1d49272f9bb04"
	"https://github.com/pinobatch/240p-test-mini/releases/download/v0.23/240pee_mb.gba 47844f7140738a06f8f3bc09780da3ab095539a250b870f614feed561d9d6f34"
)

echo "== rp4pro rootfs: suite $SUITE, mirror $MIRROR, SOURCE_DATE_EPOCH $SOURCE_DATE_EPOCH"
mkdir -p "$OUT" "$IMG_DIR" "$CACHE/roms" "$WORK"
rm -rf "$ROOT"

mmdebstrap --mode=root --variant=minbase --architectures=arm64 --format=directory \
	--include="$(IFS=,; echo "${PKGS[*]}")" \
	--aptopt='APT::Install-Recommends "false"' \
	--dpkgopt='path-exclude=/usr/share/man/*' \
	--dpkgopt='path-exclude=/usr/share/info/*' \
	--dpkgopt='path-exclude=/usr/share/doc/*' \
	--dpkgopt='path-include=/usr/share/doc/*/copyright' \
	--dpkgopt='path-exclude=/usr/share/locale/*' \
	--dpkgopt='path-include=/usr/share/locale/locale.alias' \
	"$SUITE" "$ROOT" \
	"deb $SRCOPT $MIRROR $SUITE main" \
	"deb $SRCOPT $MIRROR $SUITE-updates main" \
	"deb $SRCOPT $SECMIRROR $SUITE-security main"

echo "== overlay + setup"
tar -C "$OVERLAY" --exclude=.DS_Store --exclude='._*' --owner=0 --group=0 --no-xattrs -cf - . \
	| tar -C "$ROOT" --no-overwrite-dir -xpf -
chmod 700 "$ROOT/root"

# ROMs (cached on the shared volume, verified).
mkdir -p "$ROOT/root/roms"
for e in "${ROMS[@]}"; do
	url=${e% *}; sum=${e#* }; f=$CACHE/roms/$(basename "$url")
	[ -s "$f" ] || curl -fsSL -o "$f" "$url"
	echo "$sum  $f" | sha256sum -c --quiet
	install -m 644 "$f" "$ROOT/root/roms/"
done
cat > "$ROOT/root/roms/LICENSES.txt" <<'EOF'
Free homebrew bundled with the rp4pro rootfs (no commercial ROMs).
ucity.gbc     uCity 1.3, Antonio Nino Diaz. Code GPLv3+ (some files BSD-2),
              graphics/music CC BY-SA 4.0. Source: https://github.com/AntonioND/ucity
thwaite.nes   Thwaite 0.04, Damian Yerrick. GPLv3+.
              Source: https://github.com/pinobatch/thwaite-nes
240pee.nes, gb240p.gb, 240pee_mb.gba
              240p Test Suite mini 0.23, Damian Yerrick et al. GPLv2+ (repo
              license; some files zlib). Source: https://github.com/pinobatch/240p-test-mini
EOF

# Playlist "RP4 Homebrew" on the RetroArch main menu.
LR=/usr/lib/$ARCHLIB/libretro
mkdir -p "$ROOT/root/.config/retroarch/playlists"
pl_item() { # path label core corename
	printf '    {"path": "%s", "label": "%s", "core_path": "%s", "core_name": "%s", "crc32": "DETECT", "db_name": "RP4 Homebrew.lpl"}' \
		"$1" "$2" "$LR/$3" "$4"
}
{
	echo '{'
	echo '  "version": "1.5", "default_core_path": "", "default_core_name": "",'
	echo '  "label_display_mode": 0, "right_thumbnail_mode": 0, "left_thumbnail_mode": 0, "sort_mode": 0,'
	echo '  "items": ['
	pl_item /root/roms/ucity.gbc "uCity (GBC, city builder)" gambatte_libretro.so "Gambatte"; echo ,
	pl_item /root/roms/thwaite.nes "Thwaite (NES, missile defense)" nestopia_libretro.so "Nestopia"; echo ,
	pl_item /root/roms/240pee.nes "240p Test Suite (NES)" nestopia_libretro.so "Nestopia"; echo ,
	pl_item /root/roms/gb240p.gb "240p Test Suite (GB)" gambatte_libretro.so "Gambatte"; echo ,
	pl_item /root/roms/240pee_mb.gba "240p Test Suite (GBA)" mgba_libretro.so "mGBA"; echo
	echo '  ]'
	echo '}'
} > "$ROOT/root/.config/retroarch/playlists/RP4 Homebrew.lpl"
# Extra cores built by tools/build-cores.sh (pinned commits, see $CORES_DIR/MANIFEST).
if ls "$CORES_DIR"/*_libretro.so >/dev/null 2>&1; then
	install -m 644 "$CORES_DIR"/*_libretro.so "$ROOT$LR/"
	install -D -m 644 "$CORES_DIR/MANIFEST" "$ROOT/usr/share/doc/rp4pro/cores-MANIFEST"
	# Core data (PPSSPP assets) -> RetroArch system_directory.
	if [ -d "$CORES_DIR/system" ]; then
		mkdir -p "$ROOT/root/.local/share/retroarch/system"
		cp -r "$CORES_DIR/system/." "$ROOT/root/.local/share/retroarch/system/"
	fi
	# Core data next to the core (PrBoom: prboom.wad, GPL, from the core repo) -> system_directory.
	for w in "$CORES_DIR"/*.wad; do
		[ -e "$w" ] && install -D -m 644 "$w" "$ROOT/root/.local/share/retroarch/system/$(basename "$w")"
	done
	for so in "$CORES_DIR"/*_libretro.so; do
		i=$(basename "$so" .so).info
		[ -e "$ROOT/usr/share/libretro/info/$i" ] || echo "WARN: no $i for $(basename "$so")"
	done
else
	echo "WARN: no extra cores in $CORES_DIR (run tools/build-cores.sh)"
fi

# GPU Mesa (panfrost G77) in /opt/mesa-g77, DISABLED: not in ld.so.conf.
# Enable: see /etc/rp4pro/README and research/rootfs.md.
if [ -f "$MESA_TGZ" ]; then
	[ -f "$MESA_TGZ.sha256" ] && (cd "$(dirname "$MESA_TGZ")" && sha256sum -c --quiet "$(basename "$MESA_TGZ").sha256")
	tar -C "$ROOT" --no-same-owner -xzf "$MESA_TGZ" opt/mesa-g77
	rm -f "$ROOT"/etc/ld.so.conf.d/*mesa-g77*
else
	echo "WARN: $MESA_TGZ missing, /opt/mesa-g77 not bundled"
fi

# PS2: ARMSX2 libretro core (GLES build, tools/build-armsx2.sh, research/ps2-armsx2.md):
# core + .info + /usr/share/armsx2/resources. rp4-armsx2-setup from tools/armsx2 (newer than
# the tarball copy), run by rp4-retroarch.
if [ -f "$ARMSX2_TGZ" ]; then
	[ -f "$ARMSX2_TGZ.sha256" ] && (cd "$(dirname "$ARMSX2_TGZ")" && sha256sum -c --quiet "$(basename "$ARMSX2_TGZ").sha256")
	tar -C "$ROOT" --no-same-owner --no-overwrite-dir -xzf "$ARMSX2_TGZ"
	install -m 755 "$HERE/armsx2/rp4-armsx2-setup" "$ROOT/usr/local/bin/"
	chroot "$ROOT" ldd $LR/armsx2_libretro.so | grep "not found" && { echo "armsx2: missing libs"; exit 1; }
else
	echo "WARN: $ARMSX2_TGZ missing, no PS2 core"
fi

for c in gambatte nestopia mgba; do
	[ -e "$ROOT$LR/${c}_libretro.so" ] || { echo "core $c missing at $LR"; exit 1; }
done

cat > "$ROOT/etc/rp4pro/README" <<'EOF'
rp4pro Debian userland (see research/rootfs.md in the rp4pro repo).
Login: root / rp4pro (ssh root@10.55.0.1, or the ttyGS0 serial getty).
tty1: rp4-kiosk.service (sway + RetroArch). Settings: /etc/rp4pro/kiosk.conf.
Stop kiosk: systemctl stop rp4-kiosk; disable for good: touch /etc/rp4pro/no-kiosk.
Menu: Home button, or Select+Start. microSD: /mnt/sd (read-only).
Screenshot of the sway session: XDG_RUNTIME_DIR=/run/rp4-kiosk grim /tmp/s.png
Power key: short press = screen off/on (RetroArch paused), hold 3 s = poweroff.
BIOS: put files in /mnt/sd/Roms/bios (linked into RetroArch's system dir at start).
PS2 BIOS: /mnt/sd/Roms/PS2/ps2_bios, Roms/PS2/bios or Roms/bios (rp4-armsx2-setup links them).
Audio: card rp4pro, defaults by rp4-audio.service; Vol+/Vol- step 'Headset Volume'
  (0 = loudest, 18 = quietest; keys clamp 4..18). alsamixer -c rp4pro.
GPU Mesa (panfrost, disabled): per shell `. /opt/mesa-g77/env.sh`; system-wide
  echo /opt/mesa-g77/lib/aarch64-linux-gnu > /etc/ld.so.conf.d/00-mesa-g77.conf; ldconfig
EOF
ln -sf ../rp4pro/README "$ROOT/etc/motd" 2>/dev/null || true

chroot "$ROOT" /bin/sh -e <<EOF
usermod -p '$ROOT_HASH' root
rm -f /etc/dropbear/dropbear_*_host_key /etc/dropbear/dropbear_*_host_key.pub
# openssh-server (v11+): key-only, host keys made on the device (ssh.service.d/rp4pro.conf)
rm -f /etc/ssh/ssh_host_*
chmod 700 /root/.ssh; chmod 600 /root/.ssh/authorized_keys
mkdir -p /mnt/sd /var/lib/rp4pro
ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
echo 'LANG=C.UTF-8' > /etc/default/locale
: > /etc/machine-id
systemctl enable systemd-networkd.service ssh.service seatd.service \
	rp4-kiosk.service rp4-growfs.service rp4-powerkey.service rp4-volkeys.service \
	rp4-wireless.service rp4-jack.service rp4-charge.service rp4-perf.service serial-getty@ttyGS0.service
# cfg80211 only trusts the upstream (sforshee/wens) regulatory.db signature, not Debian's.
update-alternatives --set regulatory.db /lib/firmware/regulatory.db-upstream
systemctl disable systemd-networkd-wait-online.service 2>/dev/null || true
systemctl mask systemd-networkd-wait-online.service systemd-firstboot.service \
	apt-daily.timer apt-daily-upgrade.timer e2scrub_all.timer e2scrub_reap.service \
	fstrim.timer alsa-restore.service alsa-state.service 2>/dev/null || true
# dropbear (password login on every interface) replaced by key-only openssh-server in v11
systemctl disable dropbear.service 2>/dev/null || true
systemctl set-default multi-user.target
EOF
# ttyGS0 getty at 115200 only.
mkdir -p "$ROOT/etc/systemd/system/serial-getty@ttyGS0.service.d"
cat > "$ROOT/etc/systemd/system/serial-getty@ttyGS0.service.d/baud.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=-/sbin/agetty -o '-- \\u' --noreset --noclear --keep-baud 115200 - ${TERM}
EOF

# Trim: apt lists/caches, logs, python bytecode.
rm -rf "$ROOT"/var/lib/apt/lists/* "$ROOT"/var/cache/apt/*.bin "$ROOT"/var/cache/apt/archives/*.deb \
	"$ROOT"/var/log/*.log "$ROOT"/var/log/apt/* "$ROOT"/tmp/* "$ROOT"/var/cache/debconf/*-old
find "$ROOT" -name __pycache__ -type d -prune -exec rm -rf {} +
find "$ROOT" -newermt "@$SOURCE_DATE_EPOCH" -print0 | xargs -0r touch --no-dereference --date="@$SOURCE_DATE_EPOCH"

echo "== squashfs ($COMP)"
SQ="$IMG_DIR/rootfs.squashfs"
rm -f "$SQ"
case "$COMP" in
	xz) COPTS=(-comp xz -b 1M) ;;
	zstd) COPTS=(-comp zstd -Xcompression-level 19 -b 1M) ;;
	*) echo "COMP must be xz or zstd"; exit 2 ;;
esac
env -u SOURCE_DATE_EPOCH mksquashfs "$ROOT" "$SQ" "${COPTS[@]}" -noappend -no-progress -reproducible \
	-mkfs-time "$SOURCE_DATE_EPOCH" -all-time "$SOURCE_DATE_EPOCH"
(cd "$IMG_DIR" && sha256sum rootfs.squashfs > rootfs.squashfs.sha256)
du -sh --apparent-size "$ROOT" "$SQ"
cat "$IMG_DIR/rootfs.squashfs.sha256"

if [ $WANT_EXT4 = 1 ]; then
	echo "== ext4 ($EXT4_SIZE, label rp4root) -> sparse"
	RAW="$WORK/rootfs-ext4.img"
	rm -f "$RAW"
	echo 'LABEL=rp4root  /  ext4  defaults,noatime  0  1' >> "$ROOT/etc/fstab"
	truncate -s "$EXT4_SIZE" "$RAW"
	E2FSPROGS_FAKE_TIME=$SOURCE_DATE_EPOCH mkfs.ext4 -q -F -L rp4root \
		-U 2f2a4b1e-7c2d-4e55-9a0f-0000000004f0 -E root_owner=0:0,hash_seed=2f2a4b1e-7c2d-4e55-9a0f-0000000004f1 \
		-d "$ROOT" "$RAW"
	sed -i '/^LABEL=rp4root /d' "$ROOT/etc/fstab"
	img2simg "$RAW" "$IMG_DIR/rootfs-ext4.simg"
	rm -f "$RAW"
	(cd "$IMG_DIR" && sha256sum rootfs-ext4.simg > rootfs-ext4.simg.sha256)
	ls -la "$IMG_DIR/rootfs-ext4.simg"; cat "$IMG_DIR/rootfs-ext4.simg.sha256"
fi
echo "== done"
