# ROCKNIX for the RP4 Pro: how ROCKNIX is built, what it expects, prep plan

Written 2026-12-03. Research only: no device commands, nothing pushed, nothing posted.
Source: public github.com/ROCKNIX/distribution, default branch `next`, shallow clone at 0f613da
(2026-12-03), release 20261202 notes, rocknix.org docs (thin; the tree is the real reference).
Clone (scratch, may be wiped): $SCRATCHPAD/rocknix/dist. Paths below are relative to that tree;
`P/` = `projects/ROCKNIX/`.
Tags: OBS = read in the source. INF = inference (with the check). UNK = open.

## TL;DR
- No MediaTek or Dimensity device anywhere in ROCKNIX: not in the tree, not in PRs (gh search
  "mediatek", "dimensity", "MT6893", "MT8") and no public fork found (OBS). We would be the first.
- ROCKNIX = LibreELEC build system (via JELOS): `PROJECT=ROCKNIX DEVICE=<SoC> ARCH=aarch64
  ./scripts/build_distro`. One DEVICE per SoC family (SM8250, SM8550, RK3588, S922X, H700, ...);
  individual handhelds are told apart at run time by the DT `model` string (quirks). (OBS)
- Kernels are near-mainline: kernel.org 7.2 / 7.3.4 / 7.3.5 tarballs + per-device patch dirs and a
  full per-device `linux.aarch64.conf`. Our tree (MT6891-Mainline based, 7.3.4) is the same era. (OBS)
- Qualcomm handhelds do not use the stock bootloader's Android boot image: ROCKNIX ships OpenABL
  (open ABL replacement flashed to abl_a/abl_b) which boots KERNEL + dtbs + BLS entries from a FAT
  partition. Our LK has no such replacement, so our path is: Android boot image v2 on boot_a carrying
  the ROCKNIX KERNEL (initramfs built in) + our DTB, cmdline `boot=LABEL=ROCKNIX disk=LABEL=STORAGE`.
  The ROCKNIX init then mounts SYSTEM squashfs from the SD card. No change to ROCKNIX's init needed.
- Our fan is already shaped right for ROCKNIX's fancontrol (pwm-fan hwmon `pwm1`, cdev type
  `pwm-fan`, active trips, DT trips are RW in 7.3), but the binding should move to ONE zone with SIX
  active trips (see 2.6).
- Biggest gaps: Mesa 26.2.4 needs our G77 patch forward-ported; GPU 836 MHz faults collide with
  ROCKNIX "performance" GPU mode (cap must be in the DT OPP table, not userspace); NetworkManager+iwd
  plus `iw reg set` vs the vendor gen4m driver (rtnl deadlock hazard, wifi-bt.md s13); fuel gauge
  (no battery power_supply); headphone jack switching; microSD read-write (never tested);
  ROCKNIX update flow cannot update boot_a by itself (needs a device update.sh).

## 1. How ROCKNIX is structured

### 1.1 Build system (OBS)
- Top: `Makefile` targets per SoC (`make SM8250` = `PROJECT=ROCKNIX DEVICE=SM8250 ARCH=arm ...` then
  `ARCH=aarch64` - every aarch64 image also carries a 32-bit arm userspace for 32-bit cores).
  `make docker-shell` uses `Dockerfile` (Ubuntu jammy). `scripts/checkdeps` only special-cases
  aarch64 hosts for Rockchip/Amlogic signing tools, so a native aarch64 Debian VM (our OrbStack VM)
  should work for a ROCKNIX-project device (INF; the official path is x86_64 Docker).
- Layers (LibreELEC): `config/` (functions, options) -> `distributions/ROCKNIX/options`
  (DISTRO_BOOTLABEL="ROCKNIX", DISTRO_DISKLABEL="STORAGE", SYSTEM_SIZE=2048 MiB,
  SYSTEM_PART_START=32768, STORAGE_SIZE=32 MiB grown on first boot) -> `P/options` ->
  `P/devices/<DEVICE>/options`.
- Packages: `packages/**/package.mk` (generic, LibreELEC) and `P/packages/**` (ROCKNIX overrides).
  Patches are picked up automatically from `P/devices/<DEVICE>/patches/<pkgname>/*.patch` for any
  package (scripts/unpack:145-159), so a device can patch Mesa, kernel, etc. without touching the
  package. AGENTS.md (upstream contribution rules) forbids editing top-level `packages/*/package.mk`
  and per-device mkimage hacks; quirks must go in quirk files, gated by `DEVICE_*` vars exported in
  `quirks/profile.d/999-export`.
- Device directory, e.g. `P/devices/SM8250/`: `options`, `linux/linux.aarch64.conf`,
  `linux/dts/qcom/*.dts*` (rsync'd into the kernel tree in post_patch), `patches/linux/*.patch`,
  `bootloader/update.sh` (+ optional `bootloader/mkimage`), `filesystem/` (files copied into the
  image: udev rules, inputplumber yaml, wireplumber conf), `config/kernel-firmware.dat`,
  optional `packages/`.

### 1.2 Defining a SoC family (OBS: devices/*/options)
| DEVICE | kernel (P/packages/linux/package.mk) | BOOTLOADER | GPU | WM |
|---|---|---|---|---|
| SM8250 (RP5, RP Mini, Flip2, Thor Lite, Mangmi) | 7.2 kernel.org | arm-efi + openabl | freedreno | swaywm-env |
| SM8550 (Odin 2, RP6, Thor, Ayaneo Pocket) | 7.3.5 | arm-efi + openabl | freedreno | swaywm-env |
| SM4450 / SM6115 / SM6450 / SM8650 / SM8750 / SDM845 | 7.1.2-7.3.5 | arm-efi + openabl | freedreno | swaywm-env |
| RK3588 | armbian linux-rockchip 6.1 tarball | u-boot | mali + panfrost | weston + sway |
| S922X | 7.3.4 | u-boot | panfrost (+libmali) | swaywm-env |
| H700 | 7.2 | u-boot | panfrost | swaywm-env |
- Per-device `options` set TARGET_CPU, HW_CPU, KERNEL_TARGET=Image, EXTRA_CMDLINE, BOOTLOADER,
  GRAPHIC_DRIVERS, PREFER_GLES, VULKAN_SUPPORT, DISPLAYSERVER=wl, WINDOWMANAGER, ADDITIONAL_PACKAGES,
  DEBUG_TTY, ROCKNIX_JOYPAD, ZRAM. The kernel source per DEVICE is a `case` in
  `P/packages/linux/package.mk` (any tarball URL is allowed: RK3588 uses a GitHub vendor tree).
- MediaTek: nothing. Closest precedents for us: S922X/H700 (panfrost + mainline 7.x) for GPU, and
  SM8250/SM8550 Retroid devices (MCU serial gamepad, InputPlumber, Android-bootloader phone SoC).

### 1.3 Kernel packaging (OBS)
- Patch dirs applied: `${LINUX} mainline ${DEVICE} default` (+ version dirs, e.g. 7.3). Global
  `P/packages/linux/patches/mainline` has only 3 small patches (pwm_set_period, adc-keys redirect,
  btrtl); device patches carry the real work (SM8250: 50 patches incl. panels, retroid gamepad,
  charger, fan boot speed).
- Config: full `linux.aarch64.conf` per device (not fragments); `CONFIG_INITRAMFS_SOURCE` is filled
  at build time with the ROCKNIX busybox initramfs (P/packages/sysutils/busybox/scripts/init), so
  KERNEL = Image with initramfs built in. `CONFIG_CMDLINE=""` on Qualcomm (cmdline comes from BLS).
- cfg80211 built in => the build embeds regulatory.db(+.p7s) via CONFIG_EXTRA_FIRMWARE (they hit
  the same "regdb load fails at boot" bug we found, wifi-bt.md s12). Some devices also embed GPU/DSP
  firmware with CONFIG_EXTRA_FIRMWARE.
- DTBs: with BOOTLOADER=arm-efi every built dtb goes to /usr/share/bootloader/dtbs -> FAT `dtbs/`.
- Modules and firmware live in a kernel-overlay dir (`get_kernel_overlay_dir`), out-of-tree drivers
  are `P/packages/linux-drivers/*` packages (RTW88, mali-bifrost, rocknix-joypad, ...).
  Proprietary blobs come from the separate ROCKNIX/extra-firmware repo, per DEVICE subdir.

### 1.4 Bootloader handling on Android-bootloader devices (OBS)
- Qualcomm: `openabl` package (OpenHandheldCollective/OpenABL v1.2) provides
  `abl_signed-<DEVICE>.elf`; user flashes it once from Android (openabl/flash_abl.sh: dd to
  /dev/block/by-name/abl_a and abl_b), then picks "Change boot mode" in the fastboot menu. OpenABL
  reads the FAT partition labeled ROCKNIX (SD first, then internal) and boots per
  `loader/entries/rocknix.conf` (BLS: `linux /KERNEL`, `options boot=LABEL=ROCKNIX
  disk=LABEL=STORAGE <EXTRA_CMDLINE>`), with a dtb from `dtbs/`. `updateabl` refreshes abl_a/b on
  updates. `qcom-abl` package is an empty leftover; no device boots an Android boot.img any more.
- Internal install (`installtointernal`, SM6115/SM8250/SM8550/SM8650/SM8750, SM4450): shrinks the
  Android `userdata` partition on UFS (/dev/sda), appends a FAT "ROCKNIX" and ext4 "STORAGE"
  partition; Android stays bootable (dual boot via OpenABL menu).
- Rockchip/Amlogic/Allwinner: U-Boot written at fixed offsets of the SD image + extlinux.conf.

### 1.5 Image layout and update flow (OBS)
- `scripts/mkimage`: GPT (or msdos) with p1 FAT label `ROCKNIX` (2 GiB: `KERNEL`, `KERNEL.md5`,
  `SYSTEM` = squashfs zstd, `SYSTEM.md5`, `dtbs/`, `loader/`, `openabl/` or `extlinux/`) and p2 ext4
  label `STORAGE` (32 MiB, resized to fill on first boot). The bootloader part of mkimage sources
  `P/devices/<DEVICE>/bootloader/mkimage` first if it exists.
- initramfs init: mounts `boot=` on /flash (ro), loop-mounts /flash/SYSTEM as /sysroot (optional
  toram), mounts `disk=` on /storage (rw), hooks `/flash/post-flash.sh`, `/flash/post-sysroot.sh`,
  `/flash/mount-storage.sh`. Updates: a `.tar` dropped in /storage/.update (or online via
  `rocknix-update`) -> init checks arch/device in the new SYSTEM's os-release (or `canupdate.sh`),
  replaces KERNEL/SYSTEM on /flash, then runs the new SYSTEM's
  `/usr/share/bootloader/update.sh` (SM8250: copies dtbs, BLS entry, openabl, runs updateabl).

## 2. Userspace: what ROCKNIX expects

### 2.1 Frontend, compositor, display (OBS)
- EmulationStation = ROCKNIX/emulationstation-next (package pinned by commit); on sway devices it
  runs as `essway.service` after `sway.service`. Desktop mode = sway desktop config.
- `P/packages/wayland/compositor/sway/autostart/111-sway-init`: picks the DRM card that has a
  DSI/eDP/DP/HDMI connector (`WLR_DRM_DEVICES=/dev/dri/cardN`; fine for us: mediatek-drm is card1,
  panfrost card0), `WLR_BACKENDS=drm,libinput`; rotation = `fbcon/rotate` sysfs mapped to
  `output DSI-1 transform 90/180/270`. So rotation comes from the cmdline `fbcon=rotate:1` (we
  already use it). Touch-to-output mapping is hard-coded per QUIRK_DEVICE name in that script
  (`input type:touch map_to_output <DSI>` for Mangmi Air X / Odin M): we need the same line for
  "Retroid Pocket 4 Pro" (our touch.md finding: map_to_output alone, no matrix).
- Mesa: `P/packages/graphics/mesa` = Mesa 26.2.4, panfrost gallium + PanVK when GRAPHIC_DRIVERS has
  panfrost; Mesa takes device patches from `devices/<DEVICE>/patches/mesa/`. kmsro pairing with
  `mediatek` DRM is upstream Mesa.

### 2.2 Input (OBS)
- Retroid/AYN MCU pads: kernel serdev drivers. SM8250 = `retroid.c` ("retroid,retroid-pocket-gamepad",
  name from DT `gamepad-name`, e.g. "Retroid Pocket Gamepad", 0x2020:0x3001, phys
  `retroid-pocket-gamepad/input0`, triggers on ABS_HAT2X/Y, calibration via module params and the
  `gamepadcalibration` package). SM4450/SM6115/SM8550/SM8750 = newer shared `rsinput.c`
  ("gamepad,rsinput", phys `rsinput-gamepad/input0`, DT props gamepad-name/vid/pid, enable/boot/reset
  gpios, vdd-supply, digital-triggers, axis-range; FF and resume-reinit patches). Same frame format as
  ours (`A5 D3 5A 3D`, 115200 8N1; controller-re.md), init frames differ slightly, and the button
  bit order differs from our u16 BE bitmap (INF: different MCU firmware; check on device).
- InputPlumber (`ADDITIONAL_PACKAGES=inputplumber`) grabs the pad by phys path
  (`filesystem/usr/share/inputplumber/devices/*.yaml` + `capability_maps/*.yaml`, optional match on
  DT model) and exposes a virtual DualSense (`ds5`) + keyboard. es_input.cfg's first entry is
  "InputPlumber GameController"; needs CONFIG_UHID=y, HID_PLAYSTATION=y, INPUT_UINPUT=y (SM8250 config).
- Hotkeys/volume/power: `input_sense` (system-utils) watches evtest output for KEY_VOLUMEUP/DOWN,
  KEY_POWER, SW_LID, hotkey combos (default BTN_TL / BTN_SELECT / BTN_START modifiers).
  `gamecontrollerdb` package for SDL.

### 2.3 Quirks (OBS)
- `P/packages/hardware/quirks/{platforms/<HW_DEVICE>,devices/<QUIRK_DEVICE>}/NNN-*` run at boot;
  they write `/storage/.config/profile.d/*` env files. QUIRK_DEVICE = `/sys/firmware/devicetree/base/model`
  ("/" -> "-"); our DT model "Retroid Pocket 4 Pro" becomes the device folder name.
  `bin/` overrides (fancontrol, ledcontrol, battery_led_status) are found by
  `/usr/bin/fancontrol` -> device then platform. `sleep.d/{pre,post}/*` run around suspend.
- SM8250 platform set: 001-device_config (DEVICE_HAS_TOUCHSCREEN, DEVICE_GPU_OVERCLOCK),
  002-audio_path, 005-thermal_path, 010-governors (CPU_FREQ policies, GPU_FREQ devfreq path),
  020-fan_control, 020-set_audio_latency, 040-affinity (SLOW_CORES/FAST_CORES taskset), 065 touch,
  070 modifiers, 090-ui_service, 075-scanout-offload (DEVICE_PLANE_ROTATION/PRE_ROTATION), LEDs.

### 2.4 Audio (OBS)
- PipeWire + WirePlumber (pipewire-pulse), `050-audio`: loads module-switch-on-connect, optional
  `amixer cset "<DEVICE_PLAYBACK_PATH>" <DEVICE_PLAYBACK_PATH_SPK>`, sets "Master" 100 % then pipewire
  volume. Real routing per card = ALSA UCM2 (`P/packages/audio/alsa-ucm-conf/patches/<DEVICE>/` or
  `sources/ucm2/`), plus per-device WirePlumber conf in `filesystem/usr/share/wireplumber`.
  Headphone switching = kernel jack kcontrol + UCM/WirePlumber; `headphone_sense` only for devices
  with DEVICE_FAKE_JACKSENSE.

### 2.5 Performance, governors (OBS)
- `099-freqfunctions`: CPU governors via `/sys/devices/system/cpu/cpufreq/policyN/scaling_governor`
  (default ondemand if offered, else performance), GPU via `${GPU_FREQ}/governor`
  (performance / simple_ondemand / powersave), optional DMC devfreq. Paths come from 010-governors.
  Per-game "GPU performance" = devfreq `performance` governor = top OPP.

### 2.6 Fan control (OBS) and mapping to ours
- `fancontrol.service` (system-utils) is started by `098-deviceutils` when DEVICE_HAS_FAN=true.
  `/usr/bin/fancontrol` execs the quirk `bin/fancontrol` (SM8250/SM8550/SM8650/SM8750/SM4450 have
  one). SM8250 version:
  - `020-fan_control`: FANDIR = dir of the first `/sys/class/hwmon/hwmon*/pwm1`; DEVICE_PWM_FAN =
    `$FANDIR/pwm1`; DEVICE_FAN_INPUT = `fan1_input` if present else pwm1.
  - Writes `pwm1_enable` = DEVICE_FAN_ENABLE_MODE (default 2 = automatic/thermal).
  - Finds THE thermal zone whose `cdev*/type` is `pwm-fan`, then writes profile trip temps into that
    zone's `active` trips in order: aggressive 40/48/55/61/66/71 C, moderate 45/55/62/68/73/78 C,
    quiet 52/62/69/75/80/85 C (6 values). Kernel step_wise then drives the fan. Profile "custom" =
    zone mode disabled + userspace curve from /storage/.config/fancontrol.conf. Without a fan zone it
    falls back to a userspace loop on DEVICE_TEMP_SENSOR (average of cpu*/gpu* zones) with 9 levels.
  - SM8250 DT (sm8250-pwm-fan-cooling.dtsi): one zone (cluster1-thermal), 6 active trips mapped to
    cooling states 1,2,3,4,6,8 of a 9-level `cooling-levels <0 51 77 102 128 153 179 204 255>`.
  - `005-thermal_path`: DEVICE_TEMP_SENSOR = every zone with type `cpu*` or `gpu*`;
    DEVICE_GPU_TEMP_SENSOR = zone type `gpu-top*`.
- Ours (cpufreq-fan.md s1, mt6893-retroid-rp4pro-fan-pwm.dtsi): pwm-fan hwmon pwm1 (no tach),
  cdev `pwm-fan`, 4 levels `<0 77 140 255>`, 3 active trips (50/60/70 C) on EACH of cpu-big0..3.
  Kernel 7.3.4 thermal_of sets THERMAL_TRIP_FLAG_RW_TEMP on every DT trip (OBS wt-boot18
  thermal_of.c:89), so trip writes work without CONFIG_THERMAL_WRITABLE_TRIPS.
- Mismatch: fancontrol rewrites only the first zone it finds; the other three cpu-big zones keep
  50/60/70 and step_wise takes the max over zones, so quiet/moderate profiles would have no effect.
  Fix (DT only, no ROCKNIX patch): bind the fan to ONE zone (hottest big-core sensor, or a
  dedicated aggregate) with 6 active trips and a 9-level cooling-levels table like SM8250; keep stock
  QUIET 77 as an early step. Zone types `cpu-big*`/`cpu-little*` already match `cpu*`; name the GPU
  zone type `gpu*` (ideally `gpu-top`) if we have a GPU LVTS zone. Note pwm1_enable mode 2 on pwm-fan
  keeps fan-vdd on at level 0 (cpufreq-fan.md caveat); ROCKNIX forces mode 2.

### 2.7 Battery, brightness, sleep, network (OBS)
- Battery: scripts read `/sys/class/power_supply/battery/{capacity,status}` (battery LED scripts,
  ES); chargers matched as `*-charger/online`. A power_supply named `battery` is the safe choice.
- Brightness: `brightness` script uses every `/sys/class/backlight/*/brightness` (+max_brightness).
- Sleep: `suspendmode` writes systemd sleep.conf; default `mem` unless a `030-suspend_mode` quirk
  says otherwise; `sleep.sh` unloads modules from `modules.bad` and runs quirk sleep.d hooks.
- Network: NetworkManager with the iwd backend (`wifictl` uses nmcli/iwctl, and runs
  `iw reg set <country>`), BlueZ (`rocknix-bluetooth`, bluetoothctl). Optional `DEVICE_WIFI` gpio.

## 3. Prep plan for the RP4 Pro

### 3.1 Minimal file set for a new DEVICE (private fork only, nothing upstream yet)
New DEVICE `MT6893` (HW_DEVICE; QUIRK_DEVICE "Retroid Pocket 4 Pro" from our DT model).
1. `P/devices/MT6893/options`: TARGET_CPU="cortex-a78.cortex-a55" (+crypto+crc etc.),
   HW_CPU="MediaTek Dimensity 1100", PARTITION_TABLE="gpt", KERNEL_TARGET="Image",
   BOOTLOADER="arm-efi" (reuses the FAT layout; leave openabl out), GRAPHIC_DRIVERS="panfrost",
   PREFER_GLES="yes", VULKAN_SUPPORT="no" (no PanVK v9), DISPLAYSERVER="wl",
   WINDOWMANAGER="swaywm-env", ADDITIONAL_PACKAGES="inputplumber", DEBUG_TTY="/dev/ttyGS0",
   ROCKNIX_JOYPAD="no", EXTRA_CMDLINE (below).
2. `P/packages/linux/package.mk`: a `MT6893)` case (7.3.4 tarball + our patch series, or a tarball
   of our private kernel tree) - the one unavoidable edit outside the device dir.
3. `P/devices/MT6893/linux/linux.aarch64.conf` (our rp4pro_defconfig expanded, plus ROCKNIX needs:
   INITRAMFS_SOURCE placeholder, CMDLINE handling, UHID, HID_PLAYSTATION, INPUT_UINPUT, ZRAM, CFG80211=y,
   module/overlay basics), `linux/dts/mediatek/*.dts*` (our DT), `patches/linux/*.patch`.
4. `P/devices/MT6893/patches/mesa/0001-panfrost-add-Mali-G77.patch` (forward-port of
   MT6891-Mainline/mesa 522df1ccf1 to 26.2.4).
5. `P/devices/MT6893/bootloader/mkimage` (put KERNEL, SYSTEM, dtb and a ready `boot.img` on the FAT)
   and `bootloader/update.sh` (rebuild/copy boot.img and dd it to boot_a, like updateabl does for abl).
6. `P/devices/MT6893/filesystem/`: inputplumber device yaml + capability map for our pad, udev rules
   (pad, touch), wireplumber conf; `P/packages/audio/alsa-ucm-conf/patches/MT6893/` UCM2 for card
   "rp4pro" (speaker/jack paths from rp4-audio-defaults).
7. Quirks: `platforms/MT6893/` 001-device_config, 002-audio_path, 005-thermal_path,
   010-governors, 020-fan_control (copy SM8250's), 030-suspend_mode (freeze), 040-affinity
   (0-3 / 4-7), bin/fancontrol (copy SM8250's); `devices/Retroid Pocket 4 Pro/` for anything
   board-specific. sway-init: one touch map_to_output line for our QUIRK_DEVICE.
8. Out-of-tree vendor Wi-Fi/BT modules as a `P/packages/linux-drivers/mt6893-connsys` package; their
   firmware from a private extra-firmware equivalent (or runtime extraction from the vendor
   partition, like tools/wifi-firmware.sh) - never in a public repo.
9. Makefile target `MT6893:` (arm + aarch64 build_distro lines).

### 3.2 What our kernel must expose (to run ROCKNIX scripts unpatched)
| Area | Expected | Ours today |
|---|---|---|
| DT model | unique string = quirk folder | "Retroid Pocket 4 Pro" (OK) |
| Gamepad | evdev with a stable unique phys/name for InputPlumber; BTN_SOUTH/EAST/NORTH/WEST, TL/TR, SELECT/START/MODE, THUMBL/R, DPAD, ABS_X/Y/RX/RY, triggers | "Retroid Pocket Controller" 0x2022:0x3001, phys "serial0/input0" (generic: change to e.g. "rp4pro-gamepad/input0" or move to rsinput) |
| Keys | KEY_VOLUMEUP/DOWN, KEY_POWER on evdev | gpio/PMIC keys present (rp4-volkeys/powerkey daemons today) |
| Touch | libinput touchscreen, mapped to DSI-1 | cst3xx, works with map_to_output |
| Display | DRM card with DSI connector; fbcon=rotate:1 | mediatek-drm DSI-1 card1, rotate:1 already |
| GPU | panfrost devfreq at a GPU_FREQ path; every OPP must be safe because "performance" pins the top | DVFS 350-836 but 836 faults: cap via DT OPPs (max 350 or the highest proven) |
| CPU | cpufreq policy0/policy4/policy7 with ondemand/schedutil/performance | no CPU DVFS yet (MCUPM refused): perf modes are no-ops |
| Fan | hwmon pwm1 (+pwm1_enable), cdev type pwm-fan bound to one zone with 6 active trips | pwm1 OK; 4 zones x 3 trips (rework) |
| Thermal | zone types cpu* (+ gpu*) | cpu-big0..3, cpu-little0..3 (OK) |
| Battery | power_supply "battery" (capacity, status), charger "*-charger" | no fuel gauge driver: GAP |
| Backlight | /sys/class/backlight/* | yes (backlight dtsi) |
| Audio | ALSA card + UCM2, jack kcontrol for HP switching | card "rp4pro", amixer script; jack: GAP |
| Wi-Fi/BT | wlan0 usable by iwd/NM, hci0 for BlueZ | vendor gen4m + wpa_supplicant works; iwd untested |
| Sleep | systemd suspend with chosen state | s2idle works (mem_sleep_default=s2idle in cmdline) |
| Storage | rw ext4 STORAGE + FAT ROCKNIX on SD (later UFS) | SD only ever mounted ro: test rw |

### 3.3 Boot path options
A. (recommended first) boot_a = Android boot image v2 (bootimg_v2.py) with the ROCKNIX KERNEL (Image
   with ROCKNIX initramfs) + our DTB; CONFIG_CMDLINE_FORCE string = our current fixed args (clk/pd
   ignore_unused, ramoops, panic=10, fbcon=rotate:1, mem_sleep_default=s2idle, console=ttyGS0/tty0)
   + `boot=LABEL=ROCKNIX disk=LABEL=STORAGE quiet rootwait`. SD card = stock ROCKNIX image layout
   (FAT ROCKNIX with SYSTEM + STORAGE). Needs msdc1 working at initramfs time (built in, not a module).
   Check: boot_a partition size vs KERNEL size (initramfs + built-in firmware can reach 30-60 MB).
B. Later: internal UFS with installtointernal's scheme (shrink userdata, add ROCKNIX + STORAGE
   partitions on /dev/sda); same boot_a image, `boot=` label is found on UFS when no SD.
C. Optional dual boot: keep Android on the other slot (boot_b) and switch slots from fastboot;
   UNK whether LK slot switching leaves vendor/system usable (A/B pairs) - test only with recovery
   ready (mtkclient recipe in STATUS.md).
D. Not worth it now: a U-Boot/EFI payload chain-loaded by LK (no mainline U-Boot for MT6893).
Updates: ROCKNIX replaces /flash/KERNEL, which LK never reads, so the device update.sh must dd a
fresh boot.img to boot_a (with a sanity check and a copy of the previous image on /flash).

### 3.4 Mali / panfrost / Mesa
- Kernel: our panfrost with the G77 model (B10), AArch64 page tables, devfreq. ROCKNIX's own Mesa is
  26.2.4; upstream Mesa still has no G77 entry (linux-paths.md B2, checked 2026-12-02) => carry the
  G77 patch (PAN_PROD_ID(9,0,0) form). GL ES 3.1 / GL 3.1 only; no Vulkan => cores and standalone
  emulators that need Vulkan (duckstation-sa Vulkan, armsx2-sa Vulkan) must fall back to GL.
  ROCKNIX also sets PAN_I_WANT_A_BROKEN_VULKAN_DRIVER / PAN_MESA_DEBUG via quirks for some boards.

### 3.5 Gap list (ROCKNIX expects, we lack)
1. Mesa G77 patch on 26.2.4 (build + glmark2 check).
2. GPU stable at the top OPP (or OPP table capped) - ROCKNIX GPU "performance" mode pins max.
3. CPU DVFS (performance profiles, ondemand default) - blocked by vsram check (13b).
4. Fuel gauge / `battery` power_supply (MT6359 gauge or ADC estimate; mainline-gap.md 1.4).
5. Headphone jack detection (ACCDET) + UCM2 profile for "rp4pro".
6. Fan DT rework to one zone / six trips / nine levels.
7. Gamepad: unique phys + InputPlumber yaml/capability map (or adopt rsinput.c with our DT).
8. Wi-Fi under NetworkManager+iwd: iwd compatibility of gen4m untested; ROCKNIX `wifictl` runs
   `iw reg set`, which can deadlock rtnl in mtk_reg_notify on the image-18 driver (wifi-bt.md s13) -
   needs the wifi19 driver fix (ignore cfg80211 hints) before ROCKNIX networking.
9. Vendor Wi-Fi/BT modules + firmware packaged (out-of-tree, private).
10. microSD rw at initramfs time; later UFS (13u untested).
11. Update path for boot_a (device update.sh).
12. Vibration/rumble (ROCKNIX 020-rumble, rsinput FF), LEDs (optional quirks).
13. Suspend default `freeze` quirk; pad re-init after resume (rsinput has a resume patch; ours: check).

### 3.6 First steps, in order
1. In the OrbStack VM (or x86_64 Docker if aarch64 host fails): clone ROCKNIX `next` at a release
   tag (20261202) and `make S922X` (panfrost + mainline 7.3.4: the closest existing device) to learn
   the build, timings and disk needs (expect tens of GB). Keep everything local; nothing is pushed.
2. Inspect the S922X output: KERNEL size, SYSTEM contents, initramfs init, kernel-overlays layout.
3. Smoke test before writing device files: the S922X KERNEL cannot run on our SoC, so build our
   7.3.4 tree with ROCKNIX's initramfs as INITRAMFS_SOURCE and the ROCKNIX cmdline, wrap it in a
   boot image v2, and boot it (owner present) against an SD card holding the S922X image (FAT
   ROCKNIX + STORAGE). The SYSTEM device check runs only on updates, so a foreign aarch64 panfrost
   SYSTEM should get through init, sway and ES (INF). Our vendor modules will be missing from it.
4. Add the MT6893 device skeleton (3.1 items 1-3, 5, 9) and build an image; then Mesa G77 patch.
5. Quirks (fan, thermal, governors, audio path, suspend), InputPlumber config, sway touch line.
6. Wi-Fi/BT package and the gap items in order of user impact: battery, jack, Wi-Fi under NM.
