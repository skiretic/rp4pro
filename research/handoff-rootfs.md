# Handoff: rootfs (Debian userland) - state after v4, 2026-12-02

Full reference: research/rootfs.md. This file is the short version for the next agent.

## State
- v1 booted on the device (netroot over ECM, sway + RetroArch, NES runs). Rotation fixed to 90.
- v2 and v3 are built and checked in the VM only. Neither has run on the device yet.
- v3 outputs in /Volumes/rp4build/rootfs/:
  - rootfs.squashfs: 417 MiB, sha256 7d11def37090605f125fbe2114baea144c3de6b98489679d557a6fe58938dc33
  - rootfs-ext4.simg: sha256 4f38e44cef29c0d8df7a58c279670f2802770f0ff49cf1fe96e2563b703047ee
  - Each has a .sha256 file next to it.
- v4 (built in the VM, not run on the device): /Volumes/rp4build/rootfs/v4/rootfs.squashfs
  437 MiB (457535488 B), sha256 734d0b942eb27bf86a232abd2b9a879e76762155a6f9daa5eeaf778db7782d99
  (.sha256 next to it). v3 at /Volumes/rp4build/rootfs/rootfs.squashfs is unchanged.
  Serve v4: tools/serve-rootfs.sh /Volumes/rp4build/rootfs/v4 (same name, netroot unchanged).
  Build log: /Volumes/rp4build/rootfs/build-v4.log. No ext4 image for v4.
- Committed in the local git repo only. No push.

## Build commands (Mac; the scripts re-exec themselves as root in OrbStack VM "debian")
    tools/build-cores.sh [core ...]   # libretro cores -> /Volumes/rp4build/rootfs/cores (+ MANIFEST)
    tools/build-rootfs.sh [--ext4]    # rootfs.squashfs (+ rootfs-ext4.simg)
    IMG_DIR=/Volumes/rp4build/rootfs/v4 tools/build-rootfs.sh   # images into another dir
    tools/serve-rootfs.sh             # http.server 10.55.0.2:8000, fallback 0.0.0.0
- Build log: /Volumes/rp4build/rootfs/build.log.
- Work tree: /var/tmp/rp4rootfs/root (VM disk). It is wiped on every build.
- Core sources and per-core logs: /var/tmp/rp4cores.
- VM packages already installed: mmdebstrap, squashfs-tools, android-sdk-libsparse-utils,
  python3-evdev, dosfstools, build-essential, git, zlib1g-dev.
- A full rebuild takes one mmdebstrap run. The ext4 step adds mkfs and img2simg.

## Scripts and inputs
- tools/build-rootfs.sh
  - Package list: PKGS array.
  - ROMs: ROMS array (URL + sha256, cached in /Volumes/rp4build/rootfs/cache/roms).
  - Writes the playlist, copies $OUT/cores/*.so, unpacks the Mesa tarball into /opt/mesa-g77
    (disabled), and runs the chroot setup: root hash, enabled and masked units.
  - Then trims the tree and builds the squashfs (xz, fixed times) and the optional ext4 image.
- tools/build-cores.sh
  - CORES array, one line per core: name|repo|commit|build cmd|output.
  - To bump a core, change its commit there.
- tools/rootfs-overlay/: copied over the tree. Root ownership comes from tar.
  - etc/rp4pro/
    - kiosk.conf: MODE, SWAY_TRANSFORM=90, KMS_ROTATION=1.
    - sway.config.in
    - retroarch-kms.cfg
    - autoconfig/udev/Retroid_Pocket_Controller.cfg
  - etc/systemd/
    - network/: 10-usb0.link, 20-usb0.network (10.55.0.1/24).
    - system/: rp4-kiosk, rp4-powerkey, rp4-growfs units.
    - journald and logind drop-ins.
  - etc/udev/rules.d/60-rp4sd.rules + etc/fstab: microSD read-only at /mnt/sd.
  - etc/default/dropbear: -R, host keys made at runtime.
  - root/.config/retroarch/retroarch.cfg
  - usr/local/bin/
    - rp4-kiosk: mode chain sway -> kms -> console.
    - rp4-sway-session: RetroArch + exit code, run inside sway.
    - rp4-retroarch: wrapper, links BIOS files from the card.
  - usr/local/sbin/
    - rp4-powerkey: screen-off toggle, hold 3 s = poweroff.
    - rp4-growfs
- External input: /Volumes/rp4build/mesa-out/mesa-g77-25.0.7-rp4pro.tar.gz (GPU agent).

## Cores pipeline
- Debian packages: nestopia, bsnes-mercury-performance, mgba, gambatte, beetle-wswan/vb, desmume.
- build-cores.sh: 13 cores at pinned commits, with upstream Makefile flags, stripped.
  build-rootfs.sh installs them into /usr/lib/aarch64-linux-gnu/libretro. The .info files
  come from Debian's libretro-core-info, and the build warns if one is missing.
- GPU cores (v4), GLES builds (Debian's arm64 RetroArch is built against GLES; G77 = GLES 3.1):
  - mupen64plus_next develop 8623e490, `make platform=unix FORCE_GLES3=1`, aarch64 dynarec. 3.7M.
  - flycast v2.7 (5aa091fd), cmake -DLIBRETRO=ON -DUSE_GLES=ON -DUSE_VULKAN=OFF. 34M. Needs libgomp1
    (added to PKGS).
  - ppsspp v1.20.4 (fa50bb19), cmake -DLIBRETRO=ON -DUSING_GLES2=ON -DVULKAN=OFF. 19M.
    Its assets (22M) go to $OUT/cores/system/PPSSPP -> /root/.local/share/retroarch/system/PPSSPP.
  - build-cores.sh installs cmake, pkg-config, libgles-dev, libegl-dev, libgl-dev in the VM.
  - Core option defaults (overlay, root/.config/retroarch/config/<Core>/<Core>.opt;
    retroarch.cfg sets global_core_options = false):
    - Mupen64Plus-Next: rdp gliden64, rsp hle, cpucore dynamic_recompiler, 4:3 640x480.
    - Flycast: 640x480, alpha sorting per-triangle, anisotropic off, threaded rendering on.
    - PPSSPP: backend opengl, JIT, 960x544, software rendering off.
  - All three resolve their libs in the chroot (ldd). Not run anywhere (VM has no GPU).

## v4 changes (not yet on the device)
- GPU cores above, libgomp1, PPSSPP assets, per-core .opt files, global_core_options = false.
- Overlay as of commit 313168f: rp4-kiosk display-card autodetect + sway gles2 when
  /opt/mesa-g77 and renderD128 exist; etc/rp4pro/retroarch-wayland.cfg (wayland GL context,
  fps on, network commands on).
- build-rootfs.sh: IMG_DIR knob.

## v3 changes
- Autoconfig is positional for the fixed kernel driver: A = BTN_EAST (1), B = SOUTH (0),
  X = NORTH (2), Y = WEST (3). The indices are the same as v2; only labels and comments
  changed. menu_swap_ok_cancel_buttons is at its default, so OK = A (right button).
- rp4-kiosk.service now uses Restart=on-failure and OnSuccess=getty@tty1.service.
  - Quit RetroArch (exit 0): tty1 shows a login prompt.
  - `systemctl start rp4-kiosk`: back to RetroArch.
  - RetroArch or sway dies after running 20 s or more: restart.
  - A mode that fails within 20 s: the next mode is tried.

## Known issues / untested
- Never run in the VM (it has no /dev/dri):
  - the quit-to-console path
  - sway's DRM backend on simpledrm (it does run on the device as of v1)
  - the kms fallback
- Not run on the device:
  - rp4-powerkey
  - the 13 built cores
  - BIOS symlinks
  - threaded gl
- Only the VM benchmark exists: gl unthreaded 405 fps, sdl2 720 fps, glcore fails.
  Device performance of PS1 and arcade on llvmpipe is unknown.
- The pad's MCU screen-state command is not exposed by the driver, so rp4-powerkey does not send it.
- usb0 name: assumes the gadget net function creates its netdev as "usb0" (ECM on image 6).
- The ext4/userdata path is not tried yet. It needs a kernel with UFS and a root= cmdline, and
  `fastboot flash userdata` wipes Android: get the owner's go-ahead first.
- The build is not pinned unless SNAPSHOT= is set: Debian packages float with trixie.

## Next steps
1. Netroot-boot v3. Check:
   - pad labels vs actions (A = right = OK)
   - quit to console, then `systemctl start rp4-kiosk`
   - power key short and long press (journalctl -u rp4-powerkey)
   - BIOS links from /mnt/sd/Roms/bios
   - a few built cores: fbneo NeoGeo, pcsx_rearmed, genesis_plus_gx, snes9x
2. If cores drop frames: try video_driver sdl2 with the rgui menu, or per-core frameskip.
3. GPU cores on v4: load an N64 / DC / PSP game and check the core gets a GLES3 context
   (/run/rp4-retroarch.log: "Requesting OpenGLES3 context"), fps, and the .opt defaults.
   RetroArch must see the Mesa env (sway session sources /opt/mesa-g77/env.sh when gles2).
4. Permanent install: `--ext4` image on userdata once the kernel has UFS and a root= cmdline.

## Queue note (audio agent, 2026-12-02): alsa-utils in the rootfs
Add `alsa-utils` to PKGS in tools/build-rootfs.sh (pulls libatopology2t64; libasound is already
in v3). Run 11 needed it side-loaded (out-rp4pro/run11/*.deb). Also wanted on the device for audio
bring-up: `i2c-tools` (i2cget for the AW87390 amps, tools/audio-diag.sh). Later (not yet): an
asound.state / UCM for card "rp4pro" with the HP-buffer speaker path (research/audio.md section 6).
