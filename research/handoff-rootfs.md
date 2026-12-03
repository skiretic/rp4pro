# Handoff: rootfs (Debian userland) - state after v3, 2026-12-02

Full reference: research/rootfs.md. This file is the short version for the next agent.

## State
- v1 booted on the device (netroot over ECM, sway + RetroArch, NES runs). Rotation fixed to 90.
- v2 and v3 are built and checked in the VM only. Neither has run on the device yet.
- v3 outputs in /Volumes/rp4build/rootfs/:
  - rootfs.squashfs: 417 MiB, sha256 7d11def37090605f125fbe2114baea144c3de6b98489679d557a6fe58938dc33
  - rootfs-ext4.simg: sha256 4f38e44cef29c0d8df7a58c279670f2802770f0ff49cf1fe96e2563b703047ee
  - Each has a .sha256 file next to it.
- Committed in the local git repo only. No push.

## Build commands (Mac; the scripts re-exec themselves as root in OrbStack VM "debian")
    tools/build-cores.sh [core ...]   # libretro cores -> /Volumes/rp4build/rootfs/cores (+ MANIFEST)
    tools/build-rootfs.sh [--ext4]    # rootfs.squashfs (+ rootfs-ext4.simg)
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
- Skipped until the GPU works: flycast, mupen64plus_next, ppsspp.

## v3 changes (not yet on the device)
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
3. GPU phase: enable /opt/mesa-g77 (rootfs.md has the steps). Then try sway without
   WLR_RENDERER=pixman, and flycast / mupen64plus_next / ppsspp.
4. Permanent install: `--ext4` image on userdata once the kernel has UFS and a root= cmdline.
