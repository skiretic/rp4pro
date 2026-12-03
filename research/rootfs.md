# rootfs: Debian trixie arm64 userland for the RP4 Pro

Status (v3): positional pad labels, quit-to-console kiosk. v1 booted on the device 2026-12-02 (netroot over ECM ~37 MB/s, sway + RetroArch up,
NES runs; rotation fixed to 90). v2 (this doc): built and VM-checked, not yet on the device.

## Outputs
- /Volumes/rp4build/rootfs/rootfs.squashfs (+ .sha256): netroot RAM boot. xz, 1 MiB blocks.
- /Volumes/rp4build/rootfs/rootfs-ext4.simg (+ .sha256): only with `--ext4`. Android sparse
  ext4, label rp4root, 6 GiB fs, for `fastboot flash userdata`.
- Sizes (v3): tree 1.4 GiB, squashfs 417 MiB (xz), ext4 sparse 1.32 GiB.
  sha256 squashfs 7d11def37090605f125fbe2114baea144c3de6b98489679d557a6fe58938dc33,
  simg 4f38e44cef29c0d8df7a58c279670f2802770f0ff49cf1fe96e2563b703047ee (unpinned build, 2026-12-02)
- Build log: /Volumes/rp4build/rootfs/build.log. ROM cache: /Volumes/rp4build/rootfs/cache/.

## Build
    tools/build-cores.sh             # extra libretro cores -> /Volumes/rp4build/rootfs/cores
    tools/build-rootfs.sh            # squashfs only
    tools/build-rootfs.sh --ext4     # squashfs + ext4 sparse image
- On macOS it re-execs itself as root in OrbStack VM "debian". Tree: /var/tmp/rp4rootfs/root
  (VM disk; the shared volume does not keep root ownership or device nodes).
- VM needs: mmdebstrap squashfs-tools android-sdk-libsparse-utils (installed 2026-12-02).
- mmdebstrap minbase + explicit package list, no recommends; man/doc/locale dropped
  (copyright files kept). Config files: tools/rootfs-overlay/ (copied over the tree).
- Reproducible input: `SNAPSHOT=20261202T000000Z tools/build-rootfs.sh` pins
  snapshot.debian.org and derives SOURCE_DATE_EPOCH; mksquashfs runs with fixed times, the
  root password hash has a fixed salt, no ssh host keys are baked in. Without SNAPSHOT the
  package set is "trixie today" and the epoch is the build time.
- Knobs: COMP=zstd (faster unpack, bigger), EXT4_SIZE=6G, OUT=, WORK=, CORES_DIR=, MESA_TGZ=.
- build-rootfs.sh picks up $OUT/cores/*.so (missing -> WARN, Debian cores only) and
  /Volumes/rp4build/mesa-out/mesa-g77-25.0.7-rp4pro.tar.gz (sha256-checked; missing -> WARN).

## What is in it
- systemd (+ udev, networkd, logind, journald volatile), dbus, busybox, dropbear (+ sftp
  server), alsa-utils, evtest, kmscube, fbset, htop, i2c-tools, pciutils, usbutils, strace, mesa-utils-bin
  (eglinfo), iproute2, ping, e2fsprogs, nano, less.
- Graphics: Mesa (llvmpipe, kms_swrast), sway 1.10 + seatd + foot + grim.
- RetroArch 1.20.0 + retroarch-assets + core info (libretro-core-info has .info files for
  every core below). All cores live in /usr/lib/aarch64-linux-gnu/libretro.
  - Debian trixie packages: nestopia (NES), bsnes-mercury-performance (SNES), mgba (GBA),
    gambatte (GB/GBC), beetle-wswan, beetle-vb, desmume (DS).
  - Built by tools/build-cores.sh (native arm64 in the VM, gcc 14, upstream Makefile flags:
    -O2/-O3, pcsx_rearmed -Ofast; pinned commits in the script and in
    /usr/share/doc/rp4pro/cores-MANIFEST with sha256): fbneo (arcade, Neo Geo), mame2003_plus,
    genesis_plus_gx, picodrive (MD/32X/CD/SMS), snes9x, pcsx_rearmed (PS1, ari64 arm64 dynarec,
    NEON GPU), mednafen_pce_fast, mednafen_supergrafx, stella (2600), prosystem (7800),
    handy (Lynx), mednafen_ngp, fceumm.
  - GPU cores (v4, GLES; Debian's arm64 RetroArch is built against GLES, Panfrost G77 = GLES 3.1):
    mupen64plus_next (develop 8623e490, platform=unix FORCE_GLES3=1, aarch64 dynarec,
    GLideN64), flycast (v2.7, cmake LIBRETRO USE_GLES, no Vulkan), ppsspp (v1.20.4, cmake
    LIBRETRO USING_GLES2, no Vulkan; assets -> <system>/PPSSPP). Core options defaults:
    /root/.config/retroarch/config/{Mupen64Plus-Next,Flycast,PPSSPP}/*.opt (overlay).
    They need the GPU Mesa (llvmpipe would be too slow). Untested on the device.
  - PS2 (v5): ARMSX2 libretro core, GLES build (tools/build-armsx2.sh, research/ps2-armsx2.md),
    from $ARMSX2_TGZ; needs libcurl4t64 (in PKGS). rp4-retroarch runs rp4-armsx2-setup:
    <system>/pcsx2 = writable dir, resources -> /usr/share/armsx2/resources, bios/ = links to
    4/8 MiB dumps from /mnt/sd/Roms/PS2/{ps2_bios,bios}, /mnt/sd/Roms/bios[/pcsx2,/ps2,...].
- Free homebrew in /root/roms, playlist "RP4 Homebrew" on the RetroArch sidebar:
  ucity.gbc (uCity 1.3, GPLv3+, art CC BY-SA 4.0, github.com/AntonioND/ucity),
  thwaite.nes (Thwaite 0.04, GPLv3+, github.com/pinobatch/thwaite-nes),
  240pee.nes / gb240p.gb / 240pee_mb.gba (240p Test Suite mini 0.23, GPLv2+,
  github.com/pinobatch/240p-test-mini). sha256-pinned in build-rootfs.sh. LICENSES.txt next to them.
- Hostname rp4pro. Root password: rp4pro (ssh root@10.55.0.1, ttyGS0 getty, tty2-6 autovt).
  Private USB link only; do not bridge this link to a LAN.

## Boot flow (netroot)
1. Mac: tools/serve-rootfs.sh (python http.server on 10.55.0.2:8000, fallback 0.0.0.0).
2. Device initramfs (image 5, other agent): NCM up as usb0 10.55.0.1, `netroot` wgets
   rootfs.squashfs into tmpfs, overlay (squashfs lower, tmpfs upper), switch_root /sbin/init.
3. systemd: networkd re-applies 10.55.0.1/24 on usb0 (10-usb0.link pins the name, keeps the
   MAC; 20-usb0.network has KeepConfiguration=yes, gateway 10.55.0.2, DNS 1.1.1.1 in
   /etc/resolv.conf: only works if the Mac NATs the link). wait-online is masked.
4. dropbear on :22 (host keys made on first connection, -R), serial-getty@ttyGS0 at 115200.
5. rp4-kiosk.service on tty1 (Conflicts getty@tty1): sway -> RetroArch.
RAM: squashfs file in tmpfs plus whatever the upper layer gets; 8 GB is plenty.

## Power key (rp4-powerkey.service, /usr/local/sbin/rp4-powerkey, python3-evdev)
- Opens the input device with KEY_POWER (prefers a name with "pmic", i.e. mtk-pmic-keys) and
  grabs it (EVIOCGRAB), so RetroArch never sees it. logind: HandlePowerKey=ignore (also
  LongPress, Suspend, Lid) in /etc/systemd/logind.conf.d/rp4pro.conf.
- Short press (< 1 s): screen off: backlight brightness -> 0 (/sys/class/backlight/backlight,
  else the first backlight; old value kept), SIGSTOP retroarch and sway. Press again: SIGCONT,
  restore brightness (max_brightness if the saved value was 0/unknown). 1-3 s: nothing.
- Hold 3 s: restores the screen, then `systemctl poweroff` (fires while still held).
- No real suspend. MCU screen state (cmd 07 01/02) is not exposed by the driver: not sent.
- Logs: journalctl -u rp4-powerkey. VM-checked: unit verifies, evdev imports; not run on device.

## Audio (v5; card rp4pro, FINDINGS M21: speakers on the MT6359 HP buffer)
- udev etc/udev/rules.d/61-rp4-audio.rules: card id rp4pro added -> rp4-audio.service (oneshot)
  -> /usr/local/sbin/rp4-audio-defaults: Headset Volume 18,18 (index 0 = loudest +8 dB,
  18 = quietest), ADDA_DL_CH1 DL1_CH1=1, ADDA_DL_CH2 DL1_CH2=1, DAC In Mux=Normal Path,
  HP Mux=Audio Playback, Speakers Switch on; then alsactl restore /var/lib/alsa/asound.state
  if present. ExecStop stores it. alsa-utils' udev restore rule is shadowed (empty
  /etc/udev/rules.d/90-alsa-restore.rules), alsa-restore/alsa-state services masked.
- Volume keys: rp4-volkeys.service (/usr/local/sbin/rp4-volkeys, python3-evdev): any device
  with KEY_VOLUMEUP/DOWN, no grab. Vol+ = index -1, Vol- = +1, clamp 4..18 (4 = stock music max).
- RetroArch: audio_driver alsa, audio_device "plughw:rp4pro,0".

## Display path (rp4-kiosk, /etc/rp4pro/kiosk.conf)
- MODE=auto tries, in order (a mode that dies in < 20 s is marked bad until reboot):
  Quit RetroArch (exit 0) -> unit stops, OnSuccess= starts getty@tty1: login prompt on tty1.
  Back to RetroArch: `systemctl start rp4-kiosk` (Conflicts= stops that getty).
  RetroArch/sway dying after >= 20 s -> Restart=on-failure (2 s). Not Restart=always any more
  (v2 looped and made quitting impossible).
  1. sway: WLR_RENDERER=pixman on /dev/dri/card0 (simpledrm, dumb buffers), `output *
     transform $SWAY_TRANSFORM`. RetroArch runs as a Wayland client, video gl (threaded)
     on llvmpipe, menu ozone. The compositor rotates everything (menu and games). rp4-sway-session runs RetroArch,
     saves its exit code in /run/rp4-kiosk/retroarch.rc, then ends sway.
  2. kms: RetroArch alone, gl + "kms" context (GBM/EGL on card0 via kms_swrast),
     video_rotation=$KMS_ROTATION. Only the game image rotates; the menu (rgui) stays portrait.
  3. console: agetty on tty1.
- Logs: journalctl -u rp4-kiosk, /run/rp4-sway.log, /run/rp4-retroarch.log, dmesg (rp4-kiosk: lines).
- Screenshot over ssh: `XDG_RUNTIME_DIR=/run/rp4-kiosk WAYLAND_DISPLAY=wayland-1 grim /tmp/s.png`
  (check `ls /run/rp4-kiosk` for the socket name), then scp it.
- Stop: `systemctl stop rp4-kiosk`. Off for good (ext4 only): `touch /etc/rp4pro/no-kiosk`.

## Rotation
- SWAY_TRANSFORM=90, KMS_ROTATION=1: OBS correct on the device (run with v1; 270/3 was upside
  down, so the earlier Steam Deck analogy was wrong). Upside down -> 270 / 3. Portrait -> normal / 0.
- Change at runtime: edit /etc/rp4pro/kiosk.conf, `systemctl restart rp4-kiosk`; or live:
  `SWAYSOCK=$(ls /run/rp4-kiosk/sway-ipc.*) swaymsg output '*' transform 90`.
- Permanent: change tools/rootfs-overlay/etc/rp4pro/kiosk.conf and rebuild.
- kms fallback: KMS_ROTATION = RetroArch video_rotation (quarter turns); 1 is the device value.

## Video driver choice (VM measurement, headless sway pixman, 1334x750, Thwaite/Nestopia,
## vsync off, 1800 frames, uncapped)
- gl: 405 fps unthreaded (~2.5 ms/frame video cost); threaded 3773 "fps" (frames dropped:
  the video thread decouples, so the emulation thread no longer pays the video cost).
- sdl2: 720 fps unthreaded, 372 threaded. Cheaper per frame, but the menu is RGUI only.
- glcore: fails at video init (Wayland context). vulkan: no lavapipe installed.
- Chosen: video_driver gl, video_threaded true (Ozone menu kept, video off the core thread).
  If a heavy core still drops frames on the device, try `video_driver = "sdl2"` (+ menu rgui).

## Controls (RetroArch)
- Autoconfig: /etc/rp4pro/autoconfig/udev/Retroid_Pocket_Controller.cfg (udev driver, matched
  by name + 2022:3001). Indices from RetroArch 1.20 udev_joypad.c scan order:
  SOUTH 0, EAST 1, NORTH 2, WEST 3, TL 4, TR 5, SELECT 6, START 7, MODE 8, THUMBL 9,
  THUMBR 10, DPAD up/down/left/right 11-14, KEY_BACK 15 (unbound). Axes X 0, Y 1, Z 2 (L2),
  RX 3, RY 4, RZ 5 (R2); triggers bound "+2"/"+5" (rest 0 -> RetroArch treats as -32767).
- Positional, Nintendo layout (kernel driver v3 emits positional codes: physical A right =
  BTN_EAST, B bottom = BTN_SOUTH, X top = BTN_NORTH, Y left = BTN_WEST). RetroPad A = EAST (1),
  B = SOUTH (0), X = NORTH (2), Y = WEST (3); indices did not change from v2, only the labels.
  menu_swap_ok_cancel_buttons left at default: OK = A (right), back = B (bottom), as on SNES.
- Menu: Home (BTN_MODE = button 8, input_menu_toggle_btn in retroarch.cfg and the autoconfig)
  or Select+Start (input_menu_toggle_gamepad_combo = 4).
- If the evdev codes do not match the printed labels, fix the cfg (index table above).

## microSD
- udev rule 60-rp4sd.rules: mmcblk[0-9]p1 -> /dev/rp4sd. fstab: `/dev/rp4sd /mnt/sd exfat,vfat
  ro,nofail,noatime,x-systemd.device-timeout=10s`. Mounted READ-ONLY, never written, no fsck.
- RetroArch browser starts at /mnt/sd/Roms and shows only extensions the cores support
  (menu_navigation_browser_filter_supported_extensions_enable). Saves, states, screenshots, system, logs, playlists,
  config: /root/.local/share/retroarch, /root/.config/retroarch (RAM in netroot mode), cache /tmp.
  *_in_content_dir all false.
- BIOS: system_directory = /root/.local/share/retroarch/system (RAM). rp4-retroarch links every
  entry of /mnt/sd/Roms/bios (also Roms/BIOS, Roms/Bios, /mnt/sd/bios, /mnt/sd/BIOS) into it at
  each start; links are refreshed, real files placed there by hand win. So BIOS files go in
  /mnt/sd/Roms/bios on the card. Examples: pcsx_rearmed scph5501.bin (or HLE without),
  fbneo/mame2003_plus neogeo.zip (also found next to the game zip, e.g. in the NeoGeo folder),
  mednafen_pce_fast syscard3.pce (CD only), handy lynxboot.img, prosystem 7800 BIOS.bin (optional).

## GPU Mesa (bundled, DISABLED)
- /opt/mesa-g77 = /Volumes/rp4build/mesa-out/mesa-g77-25.0.7-rp4pro.tar.gz (Mesa 25.0.7 +
  panfrost Mali-G77, see research/gpu-bringup.md). Not in ld.so.conf; Debian llvmpipe stays default.
  Runtime deps and glmark2-es2-drm/-wayland are installed.
- Per shell: `. /opt/mesa-g77/env.sh; eglinfo -B` (needs panfrost.ko from the GPU kernel).
- System-wide: `echo /opt/mesa-g77/lib/aarch64-linux-gnu > /etc/ld.so.conf.d/00-mesa-g77.conf;
  ldconfig`, then restart rp4-kiosk (for sway also drop WLR_RENDERER=pixman in rp4-kiosk).
  Rollback: rm that file; ldconfig. On the netroot image this lasts until reboot.

## ext4 on userdata (later, permanent install)
- `tools/build-rootfs.sh --ext4` -> rootfs-ext4.simg (fs size EXT4_SIZE, label rp4root, fixed
  UUID 2f2a4b1e-7c2d-4e55-9a0f-0000000004f0). Same tree as the squashfs plus an fstab line
  `LABEL=rp4root / ext4 defaults,noatime 0 1`.
- Flash: `fastboot flash userdata rootfs-ext4.simg` (WIPES Android data; owner go-ahead first).
- Kernel side (not done): root=PARTLABEL=userdata (or LABEL=rp4root via initramfs) rw rootwait,
  UFS driver enabled. The flash only writes the first EXT4_SIZE; rp4-growfs.service
  (oneshot, local-fs.target) runs resize2fs online on the first ext4 boot, then touches
  /var/lib/rp4pro/grown. On the squashfs/overlay root it does nothing.
- UNK: whether LK/fastboot accepts a raw ext4 sparse image for userdata (it does for stock
  f2fs/ext4 userdata images; INF yes).

## Checked in the VM (2026-12-02, v2 adds)
- All 13 built cores present in the image, each with an .info file (no WARN in build.log);
  /opt/mesa-g77 present, no mesa-g77 ld.so.conf entry; rp4-powerkey.service verifies.

## Checked in the VM (2026-12-02, v1)
- `retroarch --version` 1.20.0; `--features`: KMS, EGL, OpenGL, GLES, Wayland, UDEV, SDL2 = yes.
- Headless sway (WLR_BACKENDS=headless, pixman, 750x1334 output, transform 270) + RetroArch:
  grim shows the Ozone menu upright at 1334x750; GL renderer llvmpipe (LLVM 19).
- uinput clone of the gamepad (same name, ids, keys, axes): "[Autoconf] Retroid Pocket 4 Pro
  configured in port 1"; D-pad down moves the menu cursor; EAST = OK; START advances Thwaite.
- Thwaite on Nestopia ran at ~57 FPS in the VM (llvmpipe, 1334x750).
- systemd-analyze verify: rp4-kiosk, rp4-growfs, serial-getty@ttyGS0, networkd, dropbear,
  seatd, generated mnt-sd.mount: no errors (only missing man pages). udevadm verify ok.
- `mount -t exfat,vfat -o ro` falls back to vfat (loop test).

## Not checked / risks
- No /dev/dri in the VM: the drm backend of sway on simpledrm and the kms fallback are untested.
  simpledrm has no vblank (fake events), so RetroArch paces itself (vrr_runloop_enable=true).
- Kernel needs (seen in out-rp4pro/obj/.config, image 5 config): SQUASHFS(+XZ/ZSTD/XATTR),
  OVERLAY_FS, TMPFS(+XATTR/POSIX_ACL), CGROUPS, FHANDLE, INOTIFY, SIGNALFD, TIMERFD, EPOLL,
  AUTOFS, SECCOMP, BPF_SYSCALL, DRM_SIMPLEDRM, EXFAT/VFAT, EXT4, USB_CONFIGFS_NCM/ACM: all y.
- usb0 name: assumes the gadget net function (NCM or ECM; run 6 used ECM) names its netdev "usb0". If not, edit the .link/.network.
- networkd taking over usb0 may blip the link once; KeepConfiguration=yes is meant to avoid it.
- The gadget (NCM + ACM) is built by the initramfs and must stay up across switch_root.
- Power key: logind HandlePowerKey=ignore (a stray press would kill the RAM session).
- Performance on device: llvmpipe on 8 cores is fine for 8/16-bit and GBA; DS (desmume) and
  bsnes-mercury may be slow. No audio driver (audio_driver null).
- Wi-Fi, storage, audio, touch: none.
