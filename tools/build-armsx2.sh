#!/bin/bash
# Build the ARMSX2 (PCSX2 fork) libretro core for the RP4 Pro: GLES build (Panfrost G77 = GLES 3.1,
# no Vulkan). Native arm64 in the OrbStack VM "debian" (trixie). Follows upstream CI
# (.github/workflows/linux_build_libretro.yml): static PIC deps, clang + lld, ninja pcsx2-libretro,
# plus -DUSE_GLES=ON so the core asks RetroArch for GLES 3.2 -> 3.1 -> 3.0 instead of GL core 3.3+.
# Output: $OUT/armsx2_libretro.so, $OUT/system/pcsx2/resources, $OUT/MANIFEST, and
#         $OUT/armsx2-libretro-rp4pro-<commit12>.tar.gz (paths relative to / on the device).
# Usage: tools/build-armsx2.sh      Env: OUT=/Volumes/rp4build/armsx2  SRC=/var/tmp/armsx2  JOBS=<nproc>
set -euo pipefail

if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian sudo env OUT="${OUT:-}" SRC="${SRC:-}" JOBS="${JOBS:-}" \
		bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi

OUT=${OUT:-/Volumes/rp4build/armsx2}
SRC=${SRC:-/var/tmp/armsx2}
JOBS=${JOBS:-$(nproc)}
REPO=https://github.com/ARMSX2/ARMSX2
COMMIT=b97f4f1e499da20c6a4e979a9340c26929ea7685   # master 2026-12-01 = nightly-20261202

PKGS=(build-essential clang lld llvm cmake ninja-build nasm patchelf pkg-config zstd curl git perl
	zlib1g-dev libasound2-dev libaio-dev libcurl4-openssl-dev libdbus-1-dev libdrm-dev libegl-dev
	libgles-dev libfontconfig-dev libevdev-dev libgbm-dev libgudev-1.0-dev libinput-dev libopengl-dev libpcap-dev
	libpipewire-0.3-dev libpulse-dev libssl-dev libudev-dev libwayland-dev libx11-dev)
miss=()
for p in "${PKGS[@]}"; do dpkg -s "$p" >/dev/null 2>&1 || miss+=("$p"); done
[ ${#miss[@]} -eq 0 ] || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${miss[@]}" >/dev/null

mkdir -p "$SRC" "$OUT"
d=$SRC/src
if [ "$(git -C "$d" rev-parse HEAD 2>/dev/null || true)" != "$COMMIT" ]; then
	rm -rf "$d"; mkdir -p "$d"
	git -C "$d" init -q
	git -C "$d" fetch -q --depth 1 "$REPO" "$COMMIT"
	git -C "$d" checkout -q FETCH_HEAD
	git -C "$d" submodule -q update --init --recursive --depth 1 || true
fi

# Static PIC deps (SDL3, freetype/harfbuzz, png, webp, lz4, zstd, plutovg/svg, rapidyaml, shaderc,
# jpeg-turbo, pcap) into $SRC/deps; rebuilt only when missing.
if [ ! -f "$SRC/deps/.done" ]; then
	(cd "$SRC" && CC=clang CXX=clang++ ARMSX2_DEPS_STATIC=1 \
		bash "$d/.github/workflows/scripts/linux/build-dependencies-runner.sh" "$SRC/deps") \
		> "$SRC/deps.log" 2>&1 || { tail -30 "$SRC/deps.log"; exit 1; }
	touch "$SRC/deps/.done"
fi

cmake -S "$d" -B "$SRC/build" -G Ninja \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON \
	-DCMAKE_PREFIX_PATH="$SRC/deps" \
	-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
	-DCMAKE_EXE_LINKER_FLAGS_INIT=-fuse-ld=lld \
	-DCMAKE_MODULE_LINKER_FLAGS_INIT=-fuse-ld=lld \
	-DCMAKE_SHARED_LINKER_FLAGS_INIT=-fuse-ld=lld \
	-DENABLE_QT_UI=OFF -DENABLE_SDL_FRONTEND=OFF -DENABLE_LIBRETRO=ON \
	-DENABLE_GSRUNNER=OFF -DENABLE_TESTS=OFF -DENABLE_RECOMPILER_TEST_HOOKS=OFF \
	-DENABLE_SETCAP=OFF -DUSE_BACKTRACE=OFF -DX11_API=OFF -DWAYLAND_API=OFF \
	-DDISABLE_ADVANCE_SIMD=TRUE -DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON \
	-DUSE_OPENGL=ON -DUSE_GLES=ON -DUSE_VULKAN=OFF \
	> "$SRC/cmake.log" 2>&1 || { tail -30 "$SRC/cmake.log"; exit 1; }
ninja -C "$SRC/build" -j"$JOBS" pcsx2-libretro > "$SRC/build.log" 2>&1 || { tail -40 "$SRC/build.log"; exit 1; }

so=$(find "$SRC/build" -name armsx2_libretro.so | head -1)
install -m 644 "$so" "$OUT/armsx2_libretro.so"
strip --strip-unneeded "$OUT/armsx2_libretro.so"
install -m 644 "$d/armsx2_libretro.info" "$OUT/armsx2_libretro.info"
rm -rf "$OUT/system/pcsx2/resources"; mkdir -p "$OUT/system/pcsx2"
cp -r "$d/bin/resources" "$OUT/system/pcsx2/resources"

# Device layout (tar -C / -xzf): core + info into Debian's libretro dirs, resources read-only in
# /usr/share/armsx2, and rp4-armsx2-setup, which builds <system>/pcsx2 (resources link, BIOS links
# from the card) in the RAM system dir; rp4-retroarch has to call it before RetroArch starts.
here=$(cd "$(dirname "$0")" && pwd)
stage=$SRC/stage; rm -rf "$stage"
mkdir -p "$stage/usr/lib/aarch64-linux-gnu/libretro" "$stage/usr/share/libretro/info" \
	"$stage/usr/share/armsx2" "$stage/usr/local/bin"
cp "$OUT/armsx2_libretro.so" "$stage/usr/lib/aarch64-linux-gnu/libretro/"
cp "$OUT/armsx2_libretro.info" "$stage/usr/share/libretro/info/"
cp -r "$OUT/system/pcsx2/resources" "$stage/usr/share/armsx2/resources"
install -m 755 "$here/armsx2/rp4-armsx2-setup" "$stage/usr/local/bin/"
install -m 644 "$d/COPYING.GPLv3" "$stage/usr/share/armsx2/COPYING.GPLv3"
echo "$REPO $COMMIT" > "$stage/usr/share/armsx2/SOURCE"
tgz=$OUT/armsx2-libretro-rp4pro-${COMMIT:0:12}.tar.gz
tar -C "$stage" --owner=0 --group=0 --numeric-owner -czf "$tgz" .
(cd "$OUT" && sha256sum "$(basename "$tgz")" > "$(basename "$tgz").sha256")

# Runtime: libcurl.so.4 is NEEDED (PCSX2 links it unconditionally) and the v3 rootfs lacks it.
# Fetch libcurl4t64 + the deps v3 does not have (computed against v3's dpkg status) as debs.
rm -rf "$OUT/debs"; mkdir -p "$OUT/debs"
(cd "$OUT/debs" && apt-get download -q libcurl4t64 libldap2 libnghttp2-14 libnghttp3-9 libpsl5t64 \
	librtmp1 libsasl2-2 libsasl2-modules-db libssh2-1t64 >/dev/null && sha256sum *.deb > SHA256SUMS)

{
	echo "# armsx2 $REPO $COMMIT (built $(date -u +%F) in $(. /etc/os-release; echo "$PRETTY_NAME") $(clang --version | head -1))"
	echo "# cmake: USE_OPENGL=ON USE_GLES=ON USE_VULKAN=OFF ENABLE_LIBRETRO=ON Release IPO"
	(cd "$OUT" && sha256sum armsx2_libretro.so "$(basename "$tgz")")
	echo "# NEEDED:"; readelf -d "$OUT/armsx2_libretro.so" | awk '/NEEDED/{print "#   " $NF}'
} > "$OUT/MANIFEST"
cat "$OUT/MANIFEST"
