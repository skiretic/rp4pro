# PS2 on Linux: ARMSX2 libretro core (GLES) - 2026-12-02

Goal: PS2 under sway + RetroArch on Mesa 25.0.7 Panfrost (Mali-G77 MC9, Valhall v9, no Vulkan).
Result: hardware renderer possible via ARMSX2's GLES path. Core built (GLES, no Vulkan),
untested on the device. Build: tools/build-armsx2.sh -> /Volumes/rp4build/armsx2/.

## 1. ARMSX2 facts

| ID | Tag | Finding | Source |
|---|---|---|---|
| A1 | EXT | Real repo = github.com/ARMSX2/ARMSX2 (fork of PCSX2/pcsx2, GPLv3). kitakatashima/ARMSX2 is the old Android (React Native/gradle) app repo, last push 2026-07-10 | gh repo view |
| A2 | EXT | Linux arm64 since 2026-07-06 (GamingOnLinux). Release 3.0.1 (2026-12-02) ships a Linux arm64 AppImage; nightlies also ship `Linux-arm64-libretro-core.tar.zst` and `Linux-arm64-SDL-handheld.tar.zst` (SDL3/kmsdrm frontend) | gh api releases |
| A3 | EXT | Renderers: Vulkan (default), OpenGL (desktop core 3.3+, or GLES 3.1/3.2 when built with USE_GLES / on Android), Software. libretro option `armsx2_renderer` = Vulkan/OpenGL/Software depending on build | docs.libretro.com/library/armsx2, pcsx2-libretro/Main.cpp:969-1105 |
| A4 | EXT | Upstream CI libretro core is built WITHOUT USE_GLES: it asks for GL core 4.6..3.3 or Vulkan 1.1 (`armsx2_libretro.info`: required_hw_api "Vulkan >= 1.1"). The prebuilt core is useless with Debian's GLES RetroArch | .github/workflows/linux_build_libretro.yml, Main.cpp:1974-1996 |
| A5 | EXT | USE_GLES=ON: core asks for GLES_VERSION 3.2, 3.1, then OPENGLES3 (3.0); GSDeviceOGL has a GLES 3.1 path (ANGLE-tested: shader_io_blocks enabled on 3.1) and Mali-specific paths (ARM framebuffer fetch, ARM depth fetch, swap interval quirk) | Main.cpp:1974-1985, GSDeviceOGL.cpp:2420-2480 |
| A6 | EXT | GS renderer does not use geometry shaders. Sprite/point/line expansion uses vertex-shader SSBOs (vs_expand) when GL_MAX_VERTEX_SHADER_STORAGE_BLOCKS > 0, else CPU expansion | GSDeviceOGL.cpp:1444-1449, 1555 |
| A7 | EXT | libretro GL: core captures RetroArch's EGL context and makes its own shared EGL context for the GS thread (needs EGL frontend: sway/Wayland or KMS, both EGL here) | GLLibretro.cpp:58-126 |
| A8 | EXT | BIOS: any valid PS2 dump in `<system>/pcsx2/bios` (option `armsx2_bios`, default = first valid). Resources (shaders, GameIndex.yaml, fonts) must be at `<system>/pcsx2/resources`. inis, memcards, cache also go under `<system>/pcsx2` (must be writable) | docs.libretro.com, Main.cpp:202-222, 1133-1157 |
| A9 | EXT | License GPLv3 (COPYING.GPLv3); BIOS is not distributable, owner supplies it | repo |

## 2. What Panfrost on G77 (v9) exposes in Mesa 25.0.7

| ID | Tag | Finding | Source |
|---|---|---|---|
| P1 | EXT | Default: desktop GL 3.1 (GLSL 1.40), GLES 3.1. features.txt: panfrost listed for GL 3.0/3.1 and GLES 3.1 "all DONE", absent from GL 3.2/3.3 and GLES 3.2 lines | mesa-src/docs/features.txt:39,72,84,243,272 |
| P2 | EXT | GLES 3.2 blocked by missing OES_geometry_shader + tessellation (version.c compute_version_es2). ESSL feature level is 320 on v6+ (`essl_feature_level = arch >= 6 ? 320 : 310`), so `#version 320 es` shaders compile | pan_screen.c:648-650, main/version.c:531-555 |
| P3 | EXT | `PAN_MESA_DEBUG=gl3` = "experimental GL 3.x, up to 3.3": GLSL 330, desktop GL core 3.3 (Mesa's ver_3_2 check does not require geometry shaders). Not needed here: Debian RetroArch cannot make desktop GL contexts anyway (R1) | pan_screen.c:68,570,648; version.c:300-320 |
| P4 | EXT | Vertex-stage SSBOs = 0 on panfrost ("side effects in the geometry pipeline cause trouble with IDVS"): ARMSX2 vs_expand off -> sprite/line/point expansion on the CPU (A6). Correct output, more CPU load | pan_screen.c:140-145, 221-222 |
| P5 | EXT | Panfrost has EXT_shader_framebuffer_fetch(+non_coherent), ARB/EXT_blend_func_extended, KHR_blend_equation_advanced, ASTC, OES_texture_buffer, compute, SSBO/images in FS/CS. ARM_shader_framebuffer_fetch (Mali blob extension) is not listed | features.txt |
| P6 | EXT | Vulkan: none (PanVK has no v9). Vulkan renderer not an option | gpu-bringup.md |
| P7 | EXT | Our mesa-g77 build has desktop GL too (glx=dri, glvnd, libGLX_mesa) | mesa-out/README.txt |

## 3. RetroArch side (Debian trixie 1.20.0+dfsg-2, arm64)

| ID | Tag | Finding | Source |
|---|---|---|---|
| R1 | EXT | arm64 configure = `--enable-opengles` only (no --enable-opengles3/3_1/3_2): HAVE_OPENGLES3 undefined. Desktop GL/GL core requests are refused ("compiled against OpenGLES"); RETRO_HW_CONTEXT_OPENGLES_VERSION is "unknown" -> refused; RETRO_HW_CONTEXT_OPENGLES3 accepted | sources.debian.org retroarch debian/rules; runloop.c v1.20.0:780-880 |
| R2 | INF | So the GLES core gets OPENGLES3: RA asks EGL for an ES 3.0 context (gl2.c:4028-4031, wayland_ctx.c:323-333). Mesa returns its max ES version for ES contexts -> GL_VERSION "OpenGL ES 3.1 Mesa 25.0.7", GLAD sees ES 3.1, ARMSX2 takes its 3.1 path | gl2.c v1.20.0, Mesa behaviour |
| R3 | EXT | `video_driver` must be `gl` (glcore is desktop-only and not useful here) | runloop.c:745-750 |

## 4. Verdict

- Hardware renderer: YES, OpenGL renderer over GLES 3.1 (core built with USE_GLES=ON), in Debian's
  RetroArch with video_driver gl on sway. No MESA_GL_VERSION_OVERRIDE needed. Untested on hardware:
  ARMSX2's GLES 3.1 path is exercised on ANGLE/Android, not on Panfrost; expect driver bugs.
- Not used: Vulkan (no driver), desktop GL (RetroArch is GLES-only; panfrost GL 3.3 only experimental).
- Fallback: `armsx2_renderer = Software` in the same core (CPU GS, 2-4 threads on A78 cores).
- Performance expectation: unknown; GPU at 350 MHz (no DVFS yet) and CPU sprite expansion (P4)
  both cost. GT4-class 60 fps as on Android (Mali blob Vulkan) is not expected; start with 1x native.
- Possible later upgrades: MESA_GLES_VERSION_OVERRIDE=3.2 only matters if RetroArch is rebuilt with
  --enable-opengles3_2 (ARMSX2 would then use its 3.2 path; geometry/tess still missing, unused).

## 5. Build

    tools/build-armsx2.sh        # Mac; re-execs as root in OrbStack VM "debian" (trixie arm64)

- Source ARMSX2/ARMSX2 @ b97f4f1e499d (master 2026-12-01 = nightly-20261202), pinned in the script.
- Follows upstream CI (linux_build_libretro.yml): static PIC deps via
  .github/workflows/scripts/linux/build-dependencies-runner.sh (SDL3, freetype+harfbuzz, png, webp,
  lz4, zstd, plutovg/svg, rapidyaml, shaderc, jpeg-turbo, pcap) into /var/tmp/armsx2/deps,
  clang + lld (trixie clang 19 instead of CI's 17), Release + IPO, no Qt/SDL/X11/Wayland WSI,
  DISABLE_ADVANCE_SIMD. Ours adds USE_OPENGL=ON USE_GLES=ON USE_VULKAN=OFF.
- Logs: /Volumes/rp4build/armsx2-build.log, VM /var/tmp/armsx2/{deps,cmake,build}.log.
- Outputs in /Volumes/rp4build/armsx2/: armsx2_libretro.so (stripped), armsx2_libretro.info,
  system/pcsx2/resources, MANIFEST (commit, sha256, NEEDED libs), and the device tarball
  armsx2-libretro-rp4pro-b97f4f1e499d.tar.gz (+ .sha256), paths relative to /:
  - usr/lib/aarch64-linux-gnu/libretro/armsx2_libretro.so
  - usr/share/libretro/info/armsx2_libretro.info
  - usr/share/armsx2/resources/ (+ COPYING.GPLv3, SOURCE)
  - usr/local/bin/rp4-armsx2-setup (from tools/armsx2/)

Build result (2026-12-03, clang 19.1.7, VM): OK, 794 ninja steps.
- armsx2_libretro.so 30 MB stripped, sha256 048e3c2ecc21069daba22722169c922872dd9762b3d80406ca89967fcf924761;
  tarball 16 MB (sha256 in its .sha256; tar timestamps make it change per build). retro_api_version()=1
  via ctypes in the VM. One "Asked the frontend for a" GLES request table compiled in.
- NEEDED: libudev1, libdbus-1-3, zlib, libcurl.so.4, libstdc++/libgcc/libc. GL/EGL symbols come
  from RetroArch's process (no libEGL/libGLESv2 NEEDED).
- libcurl4t64 is NOT in the v3 rootfs. /Volumes/rp4build/armsx2/debs/ holds it + the 8 deps v3 lacks
  (libldap2 libnghttp2-14 libnghttp3-9 libpsl5t64 librtmp1 libsasl2-2 libsasl2-modules-db
  libssh2-1t64; computed with apt-cache depends against v3's dpkg status), SHA256SUMS inside.
  For rootfs v4+: add libcurl4t64 to build-rootfs.sh PKGS (not done here, other agent's file).

## 6. Run on the device

1. Push and unpack (main session): `dpkg -i /path/debs/*.deb` (only if the rootfs lacks
   libcurl4t64), then `tar -C / -xzf armsx2-libretro-rp4pro-b97f4f1e499d.tar.gz`
   (or add both to the rootfs later; the rootfs build is not touched by this work).
   Check: `ldd /usr/lib/aarch64-linux-gnu/libretro/armsx2_libretro.so | grep "not found"` = empty.
2. GPU env: `. /opt/mesa-g77/env.sh` before sway/RetroArch (Panfrost instead of llvmpipe).
   No MESA_GL_VERSION_OVERRIDE / PAN_MESA_DEBUG needed. Sway must use the GLES renderer
   (not WLR_RENDERER=pixman) so RetroArch gets a GPU EGL context.
3. BIOS + resources: run `rp4-armsx2-setup` after rp4-retroarch's BIOS linking and before RetroArch.
   It turns /root/.local/share/retroarch/system/pcsx2 into a real writable dir with
   resources -> /usr/share/armsx2/resources and bios/ = links to 4/8 MiB images (+ .rom1/.rom2/.erom)
   from the card: /mnt/sd/Roms/bios/{pcsx2/bios,pcsx2,ps2,PS2,.} and the other bios dirs
   rp4-retroarch already scans. Expected on the owner's card: the PS2 dump (e.g. scph39001.bin,
   scph70012.bin) in /mnt/sd/Roms/bios (or Roms/bios/pcsx2/bios). Nothing on the card is written.
   Permanent: add `[ -x /usr/local/bin/rp4-armsx2-setup ] && rp4-armsx2-setup` to rp4-retroarch
   before the exec (owner of the rootfs overlay does this).
4. RetroArch: video_driver gl (current default). Core options: `armsx2_renderer = OpenGL`
   (restart), internal resolution native first. Test:
   `retroarch --verbose -L /usr/lib/aarch64-linux-gnu/libretro/armsx2_libretro.so <game.iso|chd>`
   Log lines to check: "Requesting OpenGLES3 context", "Asked the frontend for a GLES 3.0 context",
   "GL: Captured the frontend's EGL context (OpenGL ES)", GL_VERSION "OpenGL ES 3.1 Mesa 25.0.7",
   GL_RENDERER "Mali-G77 (Panfrost)", "Vertex Expansion ... CPU" (P4).
5. If GL fails: `armsx2_renderer = Software` + `armsx2_sw_threads = 3`.
6. Not in RAM-netroot long term: memcards/inis live in the RAM system dir and are lost at reboot
   until the rootfs is persistent.

## 7. Open questions / next

- First device run: does the GL path render on Panfrost v9 (shader compile errors, fbfetch path,
  CPU expansion cost)? Collect /run/rp4-retroarch.log + dmesg (panfrost job faults).
- Perf: needs GPU DVFS (886 MHz) and CPU DVFS first; then compare GL vs Software.
- Standalone alternative: nightly "SDL-handheld" frontend (SDL3, kmsdrm) - same GL renderer, would
  need a GLES build of pcsx2-sdl; not built.
- Vulkan path (blob-level perf as on Android) needs PanVK v9 or the Mali blob via libhybris.
