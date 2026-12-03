#!/bin/bash
# Build extra libretro cores (arm64, native in the OrbStack VM "debian") at pinned commits.
# Output: $OUT/<core>_libretro.so + $OUT/MANIFEST (name repo commit sha256).
# build-rootfs.sh copies $OUT/*.so into /usr/lib/aarch64-linux-gnu/libretro; the .info files
# come from Debian's libretro-core-info (all cores below have one).
# Usage: tools/build-cores.sh [core ...]   (default: all)
# Env: OUT=/Volumes/rp4build/rootfs/cores  SRC=/var/tmp/rp4cores  JOBS=<nproc>
set -euo pipefail

if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian sudo env OUT="${OUT:-}" SRC="${SRC:-}" JOBS="${JOBS:-}" \
		bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi

OUT=${OUT:-/Volumes/rp4build/rootfs/cores}
SRC=${SRC:-/var/tmp/rp4cores}
JOBS=${JOBS:-$(nproc)}

# name | repo | commit | build command (run in the checkout) | output path
CORES=(
"fbneo|https://github.com/libretro/FBNeo|19d8c553077f69e9fff1c2d40e370510605cd4cd|make -C src/burner/libretro -j$JOBS|src/burner/libretro/fbneo_libretro.so"
"genesis_plus_gx|https://github.com/libretro/Genesis-Plus-GX|51348f65738b0c75f4b8b4488fbc67645e3769af|make -f Makefile.libretro -j$JOBS|genesis_plus_gx_libretro.so"
"picodrive|https://github.com/libretro/picodrive|1890c2932234c9d30f4cd3851d02228baae8f09e|make -f Makefile.libretro -j$JOBS|picodrive_libretro.so"
"snes9x|https://github.com/libretro/snes9x|204ea1c0b851f960cbf223075eb1c25641cb483c|make -C libretro -j$JOBS|libretro/snes9x_libretro.so"
"pcsx_rearmed|https://github.com/libretro/pcsx_rearmed|921faa093e588c892d702b96419af2196f3d08dc|make -f Makefile.libretro -j$JOBS DYNAREC=ari64|pcsx_rearmed_libretro.so"
"mednafen_pce_fast|https://github.com/libretro/beetle-pce-fast-libretro|2e08e70fdb558ad865b738d48ffab5b03c4716e7|make -j$JOBS|mednafen_pce_fast_libretro.so"
"mednafen_supergrafx|https://github.com/libretro/beetle-supergrafx-libretro|9c11dcd213a79d57d2c86313971631af801f2cdc|make -j$JOBS|mednafen_supergrafx_libretro.so"
"stella|https://github.com/stella-emu/stella|c6517ab03901386db8712896cce929118d268ee0|make -C src/os/libretro -j$JOBS|src/os/libretro/stella_libretro.so"
"prosystem|https://github.com/libretro/prosystem-libretro|8a88014287c7a01cd568067e5a557d0a2b2a051f|make -j$JOBS|prosystem_libretro.so"
"handy|https://github.com/libretro/libretro-handy|bc55d462f0b2d6b073ea93dc552ebd73cec60fd1|make -j$JOBS|handy_libretro.so"
"mednafen_ngp|https://github.com/libretro/beetle-ngp-libretro|a50d5ac288a81f2104ddf43195a4efdd15c72227|make -j$JOBS|mednafen_ngp_libretro.so"
"fceumm|https://github.com/libretro/libretro-fceumm|fb919fb6fa881aaa6279b765d480220579e5c606|make -f Makefile.libretro -j$JOBS|fceumm_libretro.so"
"prboom|https://github.com/libretro/libretro-prboom|ab781e69a8bdb1e8b086df960b09a786f69850f1|make -j$JOBS|prboom_libretro.so"
"mame2003_plus|https://github.com/libretro/mame2003-plus-libretro|a4df20aee7e101304ee094c75a6fdf0c19782f65|make -j$JOBS|mame2003_plus_libretro.so"
# GPU cores: GLES (Debian's arm64 RetroArch is built against GLES; Panfrost G77 = GLES 3.1, no Vulkan).
"mupen64plus_next|https://github.com/libretro/mupen64plus-libretro-nx|8623e490a8773fcb6c10f424cebbdb0ac44e88ea|make -j$JOBS platform=unix FORCE_GLES3=1|mupen64plus_next_libretro.so"
"flycast|https://github.com/flyinghead/flycast|5aa091fde632fb332c8d8c34e280d62dc951954c|cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DLIBRETRO=ON -DUSE_GLES=ON -DUSE_VULKAN=OFF && cmake --build build -j$JOBS|build/flycast_libretro.so"
"ppsspp|https://github.com/hrydgard/ppsspp|fa50bb1976065c4f8b1b47af227d367fe9771555|cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DLIBRETRO=ON -DUSING_GLES2=ON -DUSING_EGL=OFF -DVULKAN=OFF -DUSE_DISCORD=OFF -DUSE_MINIUPNPC=OFF && cmake --build build -j$JOBS|build/lib/ppsspp_libretro.so"
)

need=()
for p in git make gcc g++ strip; do command -v $p >/dev/null || need+=($p); done
if [ ${#need[@]} -gt 0 ]; then
	DEBIAN_FRONTEND=noninteractive apt-get install -y -qq build-essential git >/dev/null
fi
# zlib for a few cores (they mostly bundle it).
dpkg -s zlib1g-dev >/dev/null 2>&1 || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq zlib1g-dev >/dev/null
# GPU cores: cmake + GLES/EGL headers and link stubs (libglvnd).
for p in cmake pkg-config libgles-dev libegl-dev libgl-dev; do
	dpkg -s $p >/dev/null 2>&1 || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq $p >/dev/null
done

mkdir -p "$OUT" "$SRC"
want=" $* "
fail=()
for e in "${CORES[@]}"; do
	IFS='|' read -r name repo commit cmd out <<<"$e"
	[ $# -eq 0 ] || [[ "$want" == *" $name "* ]] || continue
	d="$SRC/$name"
	echo "== $name @ ${commit:0:12}"
	if [ "$(git -C "$d" rev-parse HEAD 2>/dev/null || true)" != "$commit" ]; then
		rm -rf "$d"; mkdir -p "$d"
		git -C "$d" init -q
		git -C "$d" fetch -q --depth 1 "$repo" "$commit"
		git -C "$d" checkout -q FETCH_HEAD
		git -C "$d" submodule -q update --init --recursive --depth 1 || true
	fi
	if (cd "$d" && eval "$cmd") > "$SRC/$name.log" 2>&1 && [ -f "$d/$out" ]; then
		install -m 644 "$d/$out" "$OUT/${name}_libretro.so"
		strip --strip-unneeded "$OUT/${name}_libretro.so"
		echo "   ok $(du -h "$OUT/${name}_libretro.so" | cut -f1)"
		# PPSSPP reads its assets (fonts, ppge atlas, shaders) from <system>/PPSSPP.
		if [ "$name" = ppsspp ]; then
			rm -rf "$OUT/system/PPSSPP"; mkdir -p "$OUT/system"
			cp -r "$d/assets" "$OUT/system/PPSSPP"
		fi
	else
		echo "   FAILED (log $SRC/$name.log)"; tail -5 "$SRC/$name.log"; fail+=("$name")
	fi
done

{
	echo "# name repo commit sha256 (built $(date -u +%F) in $(. /etc/os-release; echo "$PRETTY_NAME") $(gcc -dumpfullversion))"
	for e in "${CORES[@]}"; do
		IFS='|' read -r name repo commit cmd out <<<"$e"
		f="$OUT/${name}_libretro.so"
		[ -f "$f" ] && echo "$name $repo $commit $(sha256sum "$f" | cut -d' ' -f1)"
	done
} > "$OUT/MANIFEST"
cat "$OUT/MANIFEST"
[ ${#fail[@]} -eq 0 ] || { echo "failed: ${fail[*]}"; exit 1; }
