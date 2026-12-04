# Handoff: rootfs (Debian userland) - state after v5, 2026-12-02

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
- v5 (built in the VM, not run on the device): /Volumes/rp4build/rootfs/v5/rootfs.squashfs
  450 MiB (471445504 B), sha256 e3bfa2ab2609323c3328d2a66fc7ff8a43f5a70b0508a941a31e9d2af0fb5170
  (.sha256 next to it). Serve: tools/serve-rootfs.sh /Volumes/rp4build/rootfs/v5.
  Build log: /Volumes/rp4build/rootfs/build-v5.log. v3/v4 untouched.
- v6 (built in the VM, not run on the device): /Volumes/rp4build/rootfs/v6/rootfs.squashfs
  471445504 B, sha256 954238cf0c57b23cdf0fc1f1fa1a7d12ada1131f9c5dc2cadf8b21a760cac813 (.sha256 next to it).
  = v5 unsquashed + current tools/rootfs-overlay + /usr/local/bin/dma-gpu-diag.sh, resquashed (no new
  mmdebstrap, packages identical to v5): tools/rootfs-reoverlay.sh (BASE=v5 IMG_DIR=v6). Only
  rp4-audio-defaults (DL 8000) and rp4-volkeys (ladder) differed from v5; kiosk files and
  retroarch-wayland.cfg were already identical. Log /Volumes/rp4build/rootfs/build-v6.log.
  Serve: tools/serve-rootfs.sh /Volumes/rp4build/rootfs/v6. Wants kernel image 13 (DL gain hold).
- v7 (built in the VM 2026-12-03, not run on the device): /Volumes/rp4build/rootfs/v7/rootfs.squashfs
  471445504 B, sha256 39193c7376743352c2d6203d3f1e9b4f54221e3e151365ec713d59dd064b4655. = v6 + the wdt queue
  note items: `BASE=v6 IMG_DIR=v7 ENABLE=rp4-pstore-save.service tools/rootfs-reoverlay.sh`. Only the 4 new
  files differed: etc/systemd/system.conf.d/50-rp4-watchdog.conf, etc/systemd/pstore.conf,
  etc/systemd/system/rp4-pstore-save.service (enabled, multi-user), usr/local/sbin/rp4-pstore-save.
  systemd-pstore.service stays enabled (sysinit). Log /Volumes/rp4build/rootfs/build-v7.log.
  Serve: tools/serve-rootfs.sh /Volumes/rp4build/rootfs/v7. Pairs with kernel image 14 (WATCHDOG_SYSFS,
  ecc=16); harmless on 13.
- v8 (built in the VM 2026-12-03, not run on the device): /Volumes/rp4build/rootfs/v8/rootfs.squashfs
  474660864 B, sha256 c012d227fb828a90b128613412a18e9bac2faded123e78e0be5078f0fd519302 (.sha256 next to it).
  = v7 + packages + overlay: `BASE=v7 IMG_DIR=v8 PKGS_ADD="iw rfkill wireless-regdb wpasupplicant bluez"
  tools/rootfs-reoverlay.sh` (new PKGS_ADD knob: native arm64 chroot apt-get install, no recommends, policy-rc.d 101,
  same trim; the rest of v7 is unchanged; base timestamp kept). Installed: iw 6.9-1+b1, rfkill 2.41.5-0+deb13u1,
  wireless-regdb 2026.09.03-1~deb13u1 (/usr/lib/firmware/regulatory.db via alternatives), wpasupplicant 2:2.10-24,
  bluez 5.82-1.1 (+ deps). i2c-tools was already in. Packages float with trixie (no SNAPSHOT). Enabled by the
  debs: wpa_supplicant.service (dbus daemon, no interface) and bluetooth.service (ConditionPathIsDirectory
  /sys/class/bluetooth, so it only starts once hci exists); neither loads the vendor Wi-Fi/BT modules.
  Overlay change: rp4-powerkey (see powerkey note below). The same 5 packages are in build-rootfs.sh PKGS for the
  next full build. Log /Volumes/rp4build/rootfs/build-v8.log ("E: Unlocking the slave ... unlockpt" is dpkg's pty
  warning in the chroot, harmless). Serve: tools/serve-rootfs.sh /Volumes/rp4build/rootfs/v8. Pairs with image 16
  (Wi-Fi/BT modules + firmware come from the initramfs via netroot; /lib is the relative symlink usr/lib, so they
  land in /usr/lib/firmware). Works on 14 too (no Wi-Fi modules there).
- v9 (built in the VM 2026-12-03, not run on the device): /Volumes/rp4build/rootfs/v9/rootfs.squashfs
  474664960 B, sha256 9c1128749e783def5995eeafcb58cfe62e62b034b8a564becf396c981957c8a1 (.sha256 next to it).
  = v8 + overlay + 1 unit + 1 alternative: `BASE=v8 IMG_DIR=v9 ENABLE=rp4-wireless.service
  CHROOT_CMD="update-alternatives --set regulatory.db /lib/firmware/regulatory.db-upstream" tools/rootfs-reoverlay.sh`
  (new CHROOT_CMD knob; no package changes: iw, wireless-regdb, wpasupplicant, bluez, busybox udhcpc already in v8).
  Log /Volumes/rp4build/rootfs/build-v9.log. v8 untouched (c012d227...). Pairs with image 18 (or 17: same modules).
  What changed (test list: research/test-18-v9.md):
  - Wi-Fi/BT at boot: rp4-wireless.service (oneshot, never fatal) -> usr/local/sbin/rp4-wireless start: iw reg reload,
    modprobe conninfra, connfem, wmt_chrdev_wifi, wlan_drv_gen4m_6893 autopower=0, echo 1 > /dev/wmtWifi, wait wlan0,
    country check/fix via /proc/net/wlan/country, iw power_save off; btif_drv, bt_drv_6893, wait hci0, start
    bluetooth.service. Kill switch /etc/rp4pro/no-wireless (unit condition + script) or /mnt/sd/rp4pro/no-wireless.
    Settings etc/rp4pro/wireless.conf (COUNTRY=US WIFI=1 BT=1 POWERSAVE=off). Doc etc/rp4pro/README.wireless.
  - Country: usr/lib/firmware/wifi.cfg "Country US" (our text config; the driver reads it at Wi-Fi on, see
    wifi-bt.md s12). regulatory.db alternative -> upstream (wens-signed, verified against the kernel's built-in key;
    Debian's benh-signed db is rejected: "failed to load regulatory.db" path).
  - wpa_supplicant@wlan0 started by udev (etc/udev/rules.d/62-rp4-wireless.rules, also ID_NET_MANAGED_BY) with a
    drop-in -> usr/local/sbin/rp4-wpa-start (adds -I /mnt/sd/rp4pro/wifi.conf if readable; dropped after a failed
    start via /run/rp4-wpa-nosd). etc/wpa_supplicant/wpa_supplicant-wlan0.conf = ctrl_interface + update_config=1
    (0600, no networks).
  - networkd: etc/systemd/network/30-wlan0.network (Name=wlan0, DHCP=ipv4, RouteMetric=600, RequiredForOnline=no);
    20-usb0.network default route moved to [Route] Gateway=10.55.0.2 Metric=2048 (was Gateway= in [Network],
    metric 0). Fallback `rp4-wireless dhcp` (busybox udhcpc + usr/local/lib/rp4pro/udhcpc.script, metric 600).
  - Touch: etc/modules-load.d/rp4pro.conf hynitron_cstxxx; etc/udev/rules.d/63-rp4-touch.rules
    LIBINPUT_CALIBRATION_MATRIX "0 1 0 -1 0 1"; sway.config.in `input type:touch map_to_output DSI-1` +
    `calibration_matrix @TOUCH_MATRIX@` (rp4-kiosk touch_matrix() per SWAY_TRANSFORM); rp4-kiosk now starts sway
    with WLR_BACKENDS=drm,libinput (kiosk.conf SWAY_LIBINPUT=1; 0 = old drm-only) - before v9 sway had NO input
    devices. RetroArch input under sway: kiosk.conf RA_INPUT=udev (default, unchanged) | wayland (touch calibrated,
    keys via sway to the focused window), written to $XDG_RUNTIME_DIR/retroarch-input.cfg and appended by
    rp4-sway-session.
  build-rootfs.sh (next full build) enables rp4-wireless.service and sets the regulatory.db alternative too.
- v10 (built in the VM 2026-12-03, not run on the device): /Volumes/rp4build/rootfs/v10/rootfs.squashfs
  474669056 B, sha256 377c35b78820c00d11af855db2f00fefc74285d140f2970385bb265394ec7df3 (.sha256 next to it).
  = v9 + overlay only: `BASE=/Volumes/rp4build/rootfs/v9 IMG_DIR=/Volumes/rp4build/rootfs/v10 tools/rootfs-reoverlay.sh`
  (CHROOT_CMD only printed checks; no ENABLE, no packages). Log /Volumes/rp4build/rootfs/build-v10.log. v9 untouched.
  Pairs with image 19 (needs 19 for the wifi19 country read-back; works on 18 too). Changes vs v9:
  - Touch (verified on image 18): rp4-kiosk touch_matrix identity, 63-rp4-touch.rules without
    LIBINPUT_CALIBRATION_MATRIX (sway map_to_output already follows transform 90), kiosk.conf RA_INPUT=wayland,
    retroarch-wayland.cfg menu_pointer_enable/menu_mouse_enable = true.
  - rp4-wireless country(): uses the wifi19 /proc/net/wlan/country read-back (u2CountryCode + mode); wireless.conf,
    README.wireless, wifi.cfg comments (commit 3f3609b).
  - GPU devfreq cap (new): etc/rp4pro/gpu.conf GPU_MAX_FREQ=350000000 (0 = no cap; 553000000 / 675000000 to be
    tested next), etc/udev/rules.d/64-rp4-gpu.rules (devfreq 13000000.mali add -> SYSTEMD_WANTS) ->
    etc/systemd/system/rp4-gpu-cap.service (oneshot, RemainAfterExit; no [Install]) -> usr/local/sbin/rp4-gpu-cap
    (waits for max_freq, lowers min_freq first if needed, writes max_freq with retries, logs to journal + kmsg).
    Change at runtime: edit gpu.conf, `systemctl restart rp4-gpu-cap`. Reason: PSP faulted at the 350 -> 836 ramp on
    every run; capped at 350: 0 faults 11+ min (gpu-bringup.md s11 V3).
  - Checked: no vendor firmware in the squashfs (/lib/firmware/mediatek absent; it comes from the initramfs via
    netroot), no SSID/psk (only README placeholders), regulatory.db alternative still upstream, rp4-wireless and
    bluetooth enabled.
  Test list: research/test-19-v10.md.
- v11 (built in the VM 2026-12-03, not run on the device): /Volumes/rp4build/rootfs/v11/rootfs.squashfs
  481271808 B, sha256 405cd1c4265b60132df98ca09aa758a0f5c3a38220348eb94a76759cdb14389e. Log /Volumes/rp4build/rootfs/build-v11.log.
  = v10 + `PKGS_ADD=openssh-server ENABLE="rp4-jack.service rp4-charge.service ssh.service" CORES_ADD=prboom
  EXTRA_OVERLAY=/Volumes/rp4build/rootfs/extra-v11 tools/rootfs-reoverlay.sh` (CHROOT_CMD: drop ssh host keys, chmod
  /root/.ssh, disable dropbear, checks). Pairs with image 21/21n (needs 21 for the stick X fix, no-cap GPU, rp4pro-usb).
  - gpu.conf GPU_MAX_FREQ=0 (no cap; 350000000 = fallback for kernels without the 20g/21 fix); rp4-gpu-cap 0 = max highest
    OPP, min lowest OPP.
  - rp4-volkeys (mute rung, top HS 11), rp4-keys.py in /usr/local/bin, autoconfig l_x unchanged (+0/-0; X fixed in the driver).
  - rp4-audio-defaults: 'Speakers Switch' off when 'Headphones Jack' is on (re-asserted after alsactl restore);
    rp4-jack + service from tools/misc20/overlay (UCM profile NOT merged).
  - rp4-charge (+service, enabled; 65-rp4-charge.rules re-runs it when rp4pro-usb goes online): MT6360 AICR 0x13=0x72,
    ICHG 0x17=0x38 via i2c-dev -f on the bus of the N-0034 mediatek,mt6360 client, DEV_INFO vendor check, read-back logged.
  - openssh-server key-only (sshd_config.d/rp4pro.conf), root authorized_keys = rp4pro test PUBLIC key, host keys made at
    boot (ssh.service.d ExecStartPre ssh-keygen -A; new keys every netroot boot), dropbear disabled.
  - PrBoom core + prboom.wad (system_directory). PRIVATE, outside git: extra-v11 = owner's Doom IWAD
    /root/roms/doom/doom.wad (sha1 9b07b02a...) + playlists/Doom.lpl. This rootfs must never be published.
- Committed in the local git repo only. No push.
- v12 PENDING (overlay only, not built; v11 untouched): usr/local/bin/rp4-stress, battery-drain + thermal/stability
  soak tool (POSIX sh, no new packages: sha256sum, taskset, ping, busybox nc, glmark2-es2-wayland/-drm, kmscube).
  Presets drain/soak/cpu/gpu; pauses all load > 85 C, resumes < 70 C; stops at battery capacity / min voltage;
  CSV /tmp/rp4-stress-<date>.csv; events to /dev/kmsg. Writes only backlight brightness and (with --fan) the fan
  pwm1 + fan zones' policy, all restored on exit (guard process if killed). Never cpufreq/regulators/PMIC.
  `rp4-stress --help`. Until v12 it can be copied onto a running v11 by hand (scp to /usr/local/bin).
  Tested only against a fake sysfs in the VM (shellcheck clean); glmark2 under the kiosk sway is untested on the
  handheld: check the first "gpu renderer:" event says Panfrost/Mali, not llvmpipe.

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

## v5 changes (not yet on the device)
- PKGS: + alsa-utils, libcurl4t64 (i2c-tools, evtest were already in).
- ARMSX2 PS2 core: build-rootfs.sh unpacks $ARMSX2_TGZ (default
  /Volumes/rp4build/armsx2/armsx2-libretro-rp4pro-b97f4f1e499d.tar.gz, sha256-checked): core,
  .info, /usr/share/armsx2/resources; then installs tools/armsx2/rp4-armsx2-setup over the
  tarball copy; fails the build if ldd shows a missing lib (0 in v5).
- rp4-armsx2-setup also scans /mnt/sd/Roms/PS2/ps2_bios and /mnt/sd/Roms/PS2/bios (links only).
  rp4-retroarch runs it before exec.
- Audio: udev 61-rp4-audio.rules (card id rp4pro add) -> rp4-audio.service (oneshot) ->
  usr/local/sbin/rp4-audio-defaults: waits for the controls, sets Headset Volume 18,18,
  ADDA_DL_CH1 DL1_CH1=1, ADDA_DL_CH2 DL1_CH2=1, DAC In Mux=Normal Path, HP Mux=Audio Playback,
  Speakers Switch on, then `alsactl restore` from /var/lib/alsa/asound.state if present.
  ExecStop stores the state (only useful on a persistent rootfs). alsa-utils' own udev rule is
  shadowed by an empty etc/udev/rules.d/90-alsa-restore.rules; alsa-restore/alsa-state masked.
- Volume keys: usr/local/sbin/rp4-volkeys (rp4-volkeys.service, enabled): every input device
  with KEY_VOLUMEUP/DOWN (mtk-kpd), no grab; Vol+ = index -1, Vol- = +1, clamp 4..18, repeats
  step too. Logs to journal.
- retroarch.cfg: audio_driver alsa, audio_device "plughw:rp4pro,0", audio_enable true.
  Kiosk/quit/fps settings (retroarch-wayland.cfg) unchanged from v4.
- Untested: card id string (assumed "rp4pro" from /proc/asound/cards), the udev trigger, the
  'Speakers Switch' name, RetroArch ALSA latency/underruns, rp4-volkeys on mtk-kpd.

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
0. Netroot-boot v5 (includes everything below). Audio: `journalctl -u rp4-audio -u rp4-volkeys`,
   `amixer -c rp4pro cget name='Headset Volume'` = 18,18 at boot, Vol keys step it; sound in
   RetroArch. PS2: `ls -l /root/.local/share/retroarch/system/pcsx2/bios` shows the card BIOS links.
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

## Queue note (audio agent, 2026-12-02): alsa-utils in the rootfs - DONE in v5 (asound.state/UCM: v5 uses rp4-audio-defaults instead)
Add `alsa-utils` to PKGS in tools/build-rootfs.sh (pulls libatopology2t64; libasound is already
in v3). Run 11 needed it side-loaded (out-rp4pro/run11/*.deb). Also wanted on the device for audio
bring-up: `i2c-tools` (i2cget for the AW87390 amps, tools/audio-diag.sh). Later (not yet): an
asound.state / UCM for card "rp4pro" with the HP-buffer speaker path (research/audio.md section 6).

## Queue note (integrator, 2026-12-02; image 12): default speaker mixer state in the rootfs
Image 12 (audio fix 0004) powers the AW87390 amps from the MT6359 headphone path; LOL is no
longer used. The busybox initramfs has no amixer (busybox has none, alsa-utils is dynamic), so
image 12's /init does NOT set mixer state: the card comes up with driver defaults (HP path off =
silent). The rootfs must set the safe default once the card is up. Suggested v5 overlay (needs
alsa-utils in PKGS, see the audio queue note above):
- usr/local/sbin/rp4-mixer-default:
  ```
  #!/bin/sh
  # Safe speaker default for card rp4pro (HP buffer -> AW87390 amps). Headset Volume index
  # 18 = -10 dB = QUIETEST (0 = +8 dB loudest; amixer's dB labels are backwards).
  C="amixer -c rp4pro -q cset"
  for i in 1 2 3 4 5 6 7 8 9 10; do grep -q rp4pro /proc/asound/cards && break; sleep 1; done
  $C name='Headset Volume' 18,18
  $C name='ADDA_DL_CH1 DL1_CH1' 1
  $C name='ADDA_DL_CH2 DL1_CH2' 1
  $C name='DAC In Mux' 'Normal Path'
  $C name='HP Mux' 'Audio Playback'
  $C name='Speakers Switch' on
  ```
- etc/systemd/system/rp4-mixer-default.service: Type=oneshot, After=sound.target
  alsa-restore.service, ExecStart=/usr/local/sbin/rp4-mixer-default, WantedBy=multi-user.target
  (enable it in the chroot setup next to rp4-kiosk). Keep it after alsa-restore so a stale
  asound.state with LOL on cannot win; or mask alsa-restore/alsa-state until a UCM exists.
- Do not set 'Lineout Volume', 'LOL Mux' or 'ADDA_DL_CH3 DL1_CH1' (image 11 workaround only).
  Jack plug-in switches the "Speakers" pin off via DAPM; headphones then need 'Headphones Switch' on.

## Queue note (fix13 agent, 2026-12-02): v6 - quieter default + two-stage volume keys [DONE: v6 built]
Overlay changed (not built; v5 untouched):
- usr/local/sbin/rp4-audio-defaults: + `ADDA_DL_GAIN 8000` (AFE DL digital gain, linear 0..65535,
  driver default 63311; 8000 = about -18 dB), set before the asound.state restore; the final log line
  prints both Headset Volume and ADDA_DL_GAIN.
- usr/local/sbin/rp4-volkeys: one ladder of 27 rungs, quietest first: Headset 18 with ADDA_DL_GAIN
  1000,1414,2000,2828,4000,5657,8000,11314,16000,22627,32000,45255,63311 (~3 dB each), then DL 63311
  with Headset 17..4 (1 dB each). Vol+ = one rung louder, Vol- = quieter. A hand-set state maps to the
  nearest rung (largest DL step not above the value). Logs "rung a -> b: Headset Volume .., ADDA_DL_GAIN ..".
- Needs kernel image 13 (kernel/audio/0005-0006): on image 12 the kernel resets ADDA_DL_GAIN to 63311
  at every stream start, so the DL half of the ladder only lasts until the next stream there.
- Check on the device: `journalctl -u rp4-audio -u rp4-volkeys`; `amixer -c rp4pro cget
  name=ADDA_DL_GAIN` = 8000 at boot and after RetroArch starts audio.

## Queue note (wdt agent, 2026-12-03): hang recovery - systemd watchdog + keep pstore (for v6 or later) [DONE: v7 built]
Background: research/watchdog-pstore.md. Kernel side is image 14 (rp4pro-wdt); these overlay changes are
harmless on older images (systemd just finds /dev/watchdog0 already fed by the kernel).
- New `etc/systemd/system.conf.d/50-rp4-watchdog.conf`:
  `[Manager]` / `RuntimeWatchdogSec=30s` / `RebootWatchdogSec=2min`. The MT6893 watchdog maxes at 31 s,
  so keep RuntimeWatchdogSec <= 30s. systemd opens /dev/watchdog0 and the kernel stops feeding it: PID 1
  frozen for 30 s -> TOPRGU reset -> boot_a -> busybox ACM console. RebootWatchdogSec: a hung
  reboot/poweroff resets after 2 min; use `off` if a hung poweroff must stay down (STATUS poweroff item).
- v5 has systemd-pstore.service enabled with Unlink=yes (default): every Debian boot moves /sys/fs/pstore
  into /var/lib/systemd/pstore (RAM overlay) and ERASES the ramoops records. Add `etc/systemd/pstore.conf`:
  `[PStore]` / `Storage=external` / `Unlink=no`.
- New oneshot `rp4-pstore-save.service` (After=systemd-pstore.service local-fs.target, WantedBy=multi-user):
  if /sys/fs/pstore is not empty, `cp -a /sys/fs/pstore/. /root/pstore/$(date +%Y%m%d-%H%M%S)/` and
  `head -40 /sys/fs/pstore/dmesg-ramoops-0` (if present) to the journal. The rootfs is RAM-only, so this
  only helps within the session; the primary read point stays the busybox console right after the reboot.
  When a writable SD/userdata exists, copy there instead.
- Check in the VM build: `systemctl is-enabled systemd-pstore rp4-pstore-save`; on the device
  `systemctl show -p RuntimeWatchdogUSec` = 30s, `cat /sys/class/watchdog/watchdog0/state` = active
  (needs WATCHDOG_SYSFS, image 14).

## Queue note (poweroff agent / integrator, 2026-12-03): rp4-powerkey waits for the key release [DONE in v8]
usr/local/sbin/rp4-powerkey: holding power 3 s now only ARMS the power-off (log "long press: release the power key
to power off", the screen is turned back on if it was off, as the cue); `systemctl poweroff` runs on the key RELEASE
("poweroff (key released after N s)"). If no release event arrives within 15 s (RELEASE_WAIT) it powers off anyway.
Reason: a power key still held during shutdown can power the device straight back on (poweroff.md P13); the image-16
kernel driver also waits up to 8 s for the release. Short press (< 1 s) unchanged. Logic checked with a fake evdev
(press/hold/release and stuck-key paths); not run on the device. Check: `journalctl -u rp4-powerkey`.
