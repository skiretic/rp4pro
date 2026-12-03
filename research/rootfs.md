# rootfs: Debian trixie arm64 userland for the RP4 Pro

Status: built and checked in the VM only. Not yet booted on the device.

## Outputs
- /Volumes/rp4build/rootfs/rootfs.squashfs (+ .sha256): netroot RAM boot. xz, 1 MiB blocks.
- /Volumes/rp4build/rootfs/rootfs-ext4.simg (+ .sha256): only with `--ext4`. Android sparse
  ext4, label rp4root, 6 GiB fs, for `fastboot flash userdata`.
- Sizes (this build): tree 1.2 GiB, squashfs 375 MiB (xz), ext4 sparse 1.13 GiB.
  sha256 squashfs b419f0d7e60bb785ae7649123afe994af29f96bb4c2fb98fffe6f8330036878f,
  simg a65701b6476183024ab26ee8328bdbb861073958d016787d276826e51e4a6da6 (unpinned build, 2026-12-02)
- Build log: /Volumes/rp4build/rootfs/build.log. ROM cache: /Volumes/rp4build/rootfs/cache/.

## Build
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
- Knobs: COMP=zstd (faster unpack, bigger), EXT4_SIZE=6G, OUT=, WORK=.

## What is in it
- systemd (+ udev, networkd, logind, journald volatile), dbus, busybox, dropbear (+ sftp
  server), evtest, kmscube, fbset, htop, i2c-tools, pciutils, usbutils, strace, mesa-utils-bin
  (eglinfo), iproute2, ping, e2fsprogs, nano, less.
- Graphics: Mesa (llvmpipe, kms_swrast), sway 1.10 + seatd + foot + grim.
- RetroArch 1.20.0 + retroarch-assets + core info. Cores in trixie: nestopia (NES),
  bsnes-mercury-performance (SNES), mgba (GBA), gambatte (GB/GBC), beetle-wswan,
  beetle-vb, desmume (DS). Not in trixie: snes9x, genesisplusgx, beetle-pce-fast, picodrive.
  (Upstream buildbot cores could be dropped in /usr/lib/aarch64-linux-gnu/libretro later.)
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

## Display path (rp4-kiosk, /etc/rp4pro/kiosk.conf)
- MODE=auto tries, in order (a mode that dies in < 20 s is marked bad until reboot):
  1. sway: WLR_RENDERER=pixman on /dev/dri/card0 (simpledrm, dumb buffers), `output *
     transform $SWAY_TRANSFORM`. RetroArch runs as a Wayland client, video gl on llvmpipe,
     menu ozone. The compositor rotates everything (menu and games). Exit RetroArch -> sway
     exits -> systemd restarts the kiosk.
  2. kms: RetroArch alone, gl + "kms" context (GBM/EGL on card0 via kms_swrast),
     video_rotation=$KMS_ROTATION. Only the game image rotates; the menu (rgui) stays portrait.
  3. console: agetty on tty1.
- Logs: journalctl -u rp4-kiosk, /run/rp4-sway.log, /run/rp4-retroarch.log, dmesg (rp4-kiosk: lines).
- Screenshot over ssh: `XDG_RUNTIME_DIR=/run/rp4-kiosk WAYLAND_DISPLAY=wayland-1 grim /tmp/s.png`
  (check `ls /run/rp4-kiosk` for the socket name), then scp it.
- Stop: `systemctl stop rp4-kiosk`. Off for good (ext4 only): `touch /etc/rp4pro/no-kiosk`.

## Rotation
- Default SWAY_TRANSFORM=270 = content turned 90 deg clockwise, same as fbcon=rotate:1
  (DER: Steam Deck "right side up" panel uses rotate:1 / sway transform 270; wlroots maps
  "Right Side Up" to 270). Upside down -> 90. Portrait -> normal.
- Change at runtime: edit /etc/rp4pro/kiosk.conf, `systemctl restart rp4-kiosk`; or live:
  `SWAYSOCK=$(ls /run/rp4-kiosk/sway-ipc.*) swaymsg output '*' transform 90`.
- Permanent: change tools/rootfs-overlay/etc/rp4pro/kiosk.conf and rebuild.
- kms fallback: KMS_ROTATION (RetroArch video_rotation, ccw quarter turns): 3 = 90 cw, 1 = 90 ccw.

## Controls (RetroArch)
- Autoconfig: /etc/rp4pro/autoconfig/udev/Retroid_Pocket_Controller.cfg (udev driver, matched
  by name + 2022:3001). Indices from RetroArch 1.20 udev_joypad.c scan order:
  SOUTH 0, EAST 1, NORTH 2, WEST 3, TL 4, TR 5, SELECT 6, START 7, MODE 8, THUMBL 9,
  THUMBR 10, DPAD up/down/left/right 11-14, KEY_BACK 15 (unbound). Axes X 0, Y 1, Z 2 (L2),
  RX 3, RY 4, RZ 5 (R2); triggers bound "+2"/"+5" (rest 0 -> RetroArch treats as -32767).
- RetroPad by position: B = south, A = east, Y = west, X = north. Menu OK = east, back = south
  (RetroArch default). Swap: Settings > Input > Menu Controls, or menu_swap_ok_cancel_buttons.
- Menu: Home (BTN_MODE) or Select+Start (input_menu_toggle_gamepad_combo = 4).
- If the evdev codes do not match the printed labels, fix the cfg (index table above).

## microSD
- udev rule 60-rp4sd.rules: mmcblk[0-9]p1 -> /dev/rp4sd. fstab: `/dev/rp4sd /mnt/sd exfat,vfat
  ro,nofail,noatime,x-systemd.device-timeout=10s`. Mounted READ-ONLY, never written, no fsck.
- RetroArch browser starts at /mnt/sd. Saves, states, screenshots, system, logs, playlists,
  config: /root/.local/share/retroarch, /root/.config/retroarch (RAM in netroot mode), cache /tmp.
  *_in_content_dir all false.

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

## Checked in the VM (2026-12-02)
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
