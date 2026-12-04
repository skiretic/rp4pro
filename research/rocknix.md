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

## 4. MT6893 device port (2026-12-03, built and build-tested only; nothing flashed, nothing pushed)

### 4.1 Where it lives
- ROCKNIX clone: /Volumes/rp4build/rocknix-mt6893 (tag 20261202 = 1f45841, shallow, origin REMOVED so it
  cannot be pushed), branch `mt6893`, 5 commits 4e07a02..80d2dd2. Patch series (git am on the tag, checked):
  rocknix/mt6893/0001-0005. Scratch (tarballs, test objects, Mesa build): /Volumes/rp4build/rocknix-mt6893-work.
- Kernel: worktree /Volumes/rp4build/wt-rocknix, local branch `rp4pro-rocknix` on rp4pro-boot19 (e676afe66),
  LOCAL ONLY (origin is the public MT6891-Mainline repo). Commits dfc1bc7ee (ROCKNIX board tree, fan),
  db64d9aa6 (GPU OPPs capped at 350 MHz), ef5a758b5 (cherry-pick of boot21 3148fe0d5: stick invert_x).
  Copies: kernel/rocknix/0001-0003.
- Mesa: kernel/gpu/mesa/0001-panfrost-add-the-Mali-G77-26.2.4.patch (= ROCKNIX 0005's payload).
- Helper scripts and the kernel config fragment: rocknix/mt6893/tools/ (copies of rocknix-mt6893-work).

### 4.2 What the device directory holds (P/devices/MT6893 + three edits outside it)
| File | Content |
|---|---|
| options | TARGET_CPU cortex-a78.cortex-a55, arm-efi (FAT layout only), GRAPHIC_DRIVERS=panfrost, PREFER_GLES=yes, VULKAN_SUPPORT=no, swaywm-env, ADDITIONAL_PACKAGES=inputplumber, BATTERYPLUS_SUPPORT=yes (voltage battery % until a gauge driver), DEBUG_TTY ttyGS0, zram zstd |
| linux/linux.aarch64.conf | image 19 .config (/Volumes/rp4build/out-rp4pro/obj-19/.config; the brief's /Volumes/rp4build/obj-19 does not exist) + ROCKNIX delta (rocknix-mt6893-work/rocknix.fragment), olddefconfig on rp4pro-rocknix, every fragment line verified present. Delta: CONFIG_MT6893_EMBEDDED_DTB_RP4PRO_ROCKNIX, INITRAMFS_SOURCE "" (build fills it), forced CMDLINE = image 19's minus rdinit/rp4pro markers + `boot=LABEL=ROCKNIX disk=LABEL=STORAGE rootwait` (no `quiet` during bring-up; ramoops kept), USB_G_MULTI off (ROCKNIX binds configfs gadgets), UHID=y + HID_PLAYSTATION=y (+LEDS_CLASS_MULTICOLOR=y; was unset: InputPlumber's ds5 needs it), INPUT_JOYDEV, xpad/sony/nintendo/steam HID, ZRAM+zstd, PSI, MGLRU, DEVFREQ_GOV_PERFORMANCE/POWERSAVE (were unset; ROCKNIX switches them), AF_ALG skcipher/aead + KEY_DH + MD4/DES/PKCS8 (iwd), NTFS3, ISO9660, nftables NAT (m) |
| P/packages/linux/package.mk | `MT6893)` case: PKG_URL=file://$MT6893_KERNEL_TARBALL (default rocknix-mt6893-work/linux-mt6893.tar.gz), PKG_VERSION=$MT6893_KERNEL_VERSION, patch dirs = device only (ROCKNIX mainline/0005 btrtl and 7.3/9998 initramfs do not apply to our tree; none are needed), no perf |
| Makefile, P/config.xml | `make MT6893` (arm + aarch64 like SM8250); dtb mediatek/mt6893-retroid-rp4pro-rocknix |
| bootloader/mkimage | dtbs/ on the FAT, rp4pro/post-flash.sh.debug; with MT6893_STOCK_DTB set: target/<img>-boot_a.img (+.sha256) and FAT rp4pro/{stock-dtb,boot-rocknix.img} |
| bootloader/update.sh | see 4.4 |
| filesystem/usr/share/bootloader/rp4pro-bootimg.sh | boot image v2 builder in POSIX sh (dd/gzip/printf/wc/cat; sha1sum optional) |
| filesystem/usr/share/bootloader/rp4pro-post-flash.sh | optional initramfs ACM console (4.3) |
| filesystem/usr/share/inputplumber/{devices/50-retroid-pocket-4-pro.yaml, capability_maps/rp4pro_mcu.yaml} | composite device matched on DT model "Retroid Pocket 4 Pro", source evdev name "Retroid Pocket Controller" 2022:3001; positional face buttons straight through (our driver already reports BTN_SOUTH = bottom B), ABS_Z/ABS_RZ triggers, KEY_BACK -> F1 hotkey, BTN_MODE -> Guide; targets ds5 + keyboard; no axis inversion (driver invert_x, image 21 / ef5a758b5) |
| filesystem/usr/lib/udev/rules.d/99-retroid-pocket-4-pro.rules | joystick tag + 0666 for the pad |
| patches/mesa/0001-panfrost-add-the-Mali-G77.patch | VALHALL_MODEL(PAN_PROD_ID(9, 0, 0), 0, "G77", "G77", ...) with the G57 tile buffer/rates, in src/panfrost/model/pan_model.c; applies after ROCKNIX's 17 common Mesa patches |
| P/packages/hardware/quirks/platforms/MT6893/ | 001 touchscreen; 002 ALSA_PRIMARY_CARD=rp4pro; 005 thermal (cpu*/gpu* zones, gpu0 = GPU sensor); 010 governors (policy0/4/7 for later, GPU /sys/class/devfreq/13000000.mali); 020-fan_control (pwm1, no tach, DEVICE_FAN_ENABLE_MODE=3 = fan power off at duty 0); 030-suspend_mode freeze; 040 affinity 0-3/4-7; 051-rp4pro-audio (routing from rp4-audio-defaults, hardware at Headset Volume 11 + ADDA_DL_GAIN 63311 = owner max, PipeWire scales below, speakers follow the jack); bin/fancontrol, 020-set_audio_latency, 065, 070, 090, sleep.d/post/002-freq copied from SM8250 |
| P/packages/wayland/compositor/sway/autostart/111-sway-init | "Retroid Pocket 4 Pro" added to the Mangmi/Odin `input type:touch map_to_output <DSI>` line |

### 4.3 Kernel side (rp4pro-rocknix)
- Fan (dfc1bc7ee, mt6893-retroid-rp4pro-fan-rocknix.dtsi): fan trips/maps removed from cpu-big1..3 and
  gpu0/gpu1; cpu-big0 gets six active trips 45/55/62/68/73/78 C (moderate profile; fancontrol rewrites
  them per profile), hysteresis 5 C, mapped to states 1 2 3 4 6 8 of cooling-levels
  <0 77 102 128 153 179 204 230 255> -> 30 % (stock QUIET), 40, 50 (SPORT), 60, 80 (stock max), 100 %.
  Passive/alert/hot/critical trips unchanged. Zone choice cpu-big0 is a placeholder [UNK: no per-zone
  temperature log under game load; move the block to gpu0 if GPU-bound games run gpu0 hotter].
  New board tree mt6893-retroid-rp4pro-rocknix.dts = drm-gpu-audio + this dtsi; Kconfig choice
  MT6893_EMBEDDED_DTB_RP4PRO_ROCKNIX embeds it (rp4pro-rocknix-board.dts).
- GPU (db64d9aa6): OPPs above 350 MHz status = "disabled" in the ROCKNIX tree only (ROCKNIX's GPU
  performance mode pins the top OPP; OPP core parses available children only, drivers/opp/of.c:974).
- Build test (dtc only, rocknix-mt6893-work/dtc-test.sh = cpp + dtc -@ as the kernel rule): OK, the same
  8 dtc warnings as the drm-gpu-audio board tree. Decompiled check (zonecheck.py): exactly one zone
  (cpu-big0-thermal) maps the fan, states [1, 2, 3, 4, 6, 8]; the other five zones keep only their
  passive/hot/critical trips; opp-table-gpu has 10 disabled entries. Not built as a kernel; not booted.

### 4.4 boot_a (LK) and the update.sh approach
- LK only boots boot_a (Android boot image v2, stock dtb section; our kernel swaps in its embedded tree).
  rp4pro-bootimg.sh rebuilds that image from KERNEL + the stock dtb section with the rp4pro mkbootimg
  parameters (pack16.sh). Test: fed image 19's parts it reproduces boot-rp4pro-19.img byte for byte
  (dash, and busybox ash restricted to the applets ROCKNIX's init busybox has). Without a ramdisk it adds
  an empty newc cpio (ROCKNIX's initramfs is inside Image). id = mkbootimg SHA-1 if sha1sum exists, else
  zero: ROCKNIX's init busybox has no sha1sum, so images built by update.sh carry id 0 [UNK whether LK
  checks it; images built on the Mac/VM carry the real id].
- update.sh (run by the ROCKNIX initramfs after it replaced /flash/KERNEL and SYSTEM, then the init reboots):
  copies dtbs, rebuilds /flash/rp4pro/boot-rocknix.img (previous kept as .prev), logs to
  /flash/rp4pro/update.log. It writes boot_a only if /flash/rp4pro/write-boot_a exists and
  /dev/disk/by-partlabel/boot_a is present: size check, backup of the overwritten span, sha256 read-back,
  restore on mismatch. Default: not written, because the rp4pro-rocknix tree has the UFS host disabled
  (ufshci@11270000 status disabled; the 18u/21 read-only UFS + write guard is not in this branch) and UFS
  writes are unproven. Consequence: after an
  in-place ROCKNIX update the device reboots into the OLD kernel with the NEW SYSTEM until boot_a is
  flashed (modules carry the same release string, so a mismatch can load [INF]); treat updates as
  "rebuild + reflash boot_a" until UFS rw works.

### 4.5 First boot over USB (owner present; each write needs the owner's go)
1. Build (VM, native aarch64; not run yet):
   `git -C /Volumes/rp4build/wt-rocknix archive --format=tar --prefix=linux/ HEAD | gzip -n > /Volumes/rp4build/rocknix-mt6893-work/linux-mt6893.tar.gz`
   then in /Volumes/rp4build/rocknix-mt6893:
   `MT6893_KERNEL_VERSION=rp4pro-rocknix-$(git -C /Volumes/rp4build/wt-rocknix rev-parse --short HEAD) MT6893_STOCK_DTB=/Volumes/rp4build/out-rp4pro/stock-boot/dtb OS_BUILD=community make MT6893`
   (OS_BUILD=community turns ssh, samba, wifi and verbose logs on in system.cfg). Watch disk: the S922X
   build is the size reference. Output: target/ROCKNIX-MT6893.aarch64-*.img.gz and *-boot_a.img.
2. SD card: write the .img to the microSD on the Mac. The SD's current contents (ROM sample) are backed up
   at /Volumes/rp4build/rom-sample/rom-sample.tar (9.3 GB, 208 entries); ROCKNIX wants them under
   /storage/roms/<system> with its lowercase names (3ds, dreamcast, gc, genesis, ...), copied after first boot.
3. Optional console: on the SD's ROCKNIX FAT, copy rp4pro/post-flash.sh.debug to /post-flash.sh. The
   initramfs then binds the "RP4 Pro mainline console" ACM gadget (ttyGS0 shell, ttyGS1 kernel log for
   acmklog.py) until ROCKNIX's usbgadget takes the UDC.
4. Device: from our busybox (image 18/19) `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024
   32 0x40002003; echo b > /proc/sysrq-trigger`, then `fastboot flash boot_a <...-boot_a.img>; fastboot
   reboot`. Keep boot-rp4pro-19.img (or 18) as the way back.
5. What to expect: panel log (no `quiet`), ROCKNIX init: mount FAT by label, SYSTEM squashfs, STORAGE
   ext4 (resized on first boot), then sway + EmulationStation. Network: USB "network" mode (usbgadget
   cdc, ES menu) or Wi-Fi if the vendor modules/firmware are present (they are not packaged yet).
6. Getting back: from a ROCKNIX shell (ssh or ACM) `systemctl reboot bootloader` (syscon-reboot-mode,
   bootloader = 3) or `busybox devmem 0x10007024 32 0x40002003; reboot -f` -> LK fastboot -> flash
   image 19. If the kernel dies before userspace: pstore keeps the log (read it after booting image 19),
   recovery as STATUS.md (mtkclient / BROM). ROCKNIX's init recovery mode (Vol- held at boot, or
   `recovery` on the cmdline) exports the SD (mmcblk*) as USB mass storage, so the FAT can be fixed from
   the Mac without removing the card [INF: needs the volume keys as evdev at initramfs time].

### 4.6 Build on lolbook (2026-12-04; first full `make MT6893`: OK; NOTHING flashed)
- Host: lolbook (M1 Pro, 8 cores, 16 GB). Docker Desktop could not start without an admin password (privileged
  helper prompt), so: Homebrew `lima` 2.3.0, VM `rocknix` (LIMA_HOME=~/rp4build/lima; Ubuntu 24.04 arm64, vz,
  7 CPUs, 12 GiB + 10 GiB swapfile, 85 GiB disk), docker.io inside it; builder = ROCKNIX's Dockerfile built
  natively as `rocknix-build:arm64` (no amd64/emulation used). Build tree on the VM disk (/build/rocknix-mt6893,
  clone of branch mt6893, no remote); inputs in /build/in; script /build/run-build.sh (= `make docker-MT6893`
  with OS_BUILD=community, MT6893_KERNEL_TARBALL/VERSION, MT6893_STOCK_DTB, AUTOREMOVE=yes, THREADCOUNT=4,
  CONCURRENCY_MAKE_LEVEL=6). Logs: ~/rp4build/out on lolbook.
- Kernel: new local branch rp4pro-rocknix21 (worktree /Volumes/rp4build/wt-rocknix21) = rp4pro-boot21 c83f90cee
  + 06fa1bf09 (clean pick of dfc1bc7ee, fan one zone); the 350 MHz cap (db64d9aa6) and the stick pick are dropped.
  Copy: kernel/rocknix21/0001. Tarball `git archive --prefix=linux/ HEAD | gzip -n` (sha256 25d0d06f...). Config
  regenerated from obj-21/.config + rocknix/mt6893/tools/rocknix21.fragment (mkconf21.sh): + misc20 modules, UFS as
  modules with the ro lock, cmdline + `mediatek_cpufreq_mcupm.mode=1` and the UFS module blacklist (as image 21).
  **PROVISIONAL: images 21/21n boot-loop on the device (bisect pending; suspects UFS ro DT with VEMC/VUFS
  always-on, misc20 DT). Do NOT flash anything built on this kernel**; rebuild once the culprit commits are dropped.
- Fixes found by the build (branch mt6893, series rocknix/mt6893/0006-0010): 0006 kernel 21 + config; 0007
  config/optimize had `-march=x86-64` in HOST_CFLAGS (native arm64 builder failed every host configure; the same
  error as the earlier S922X native try); 0008 TARGET_CPU cortex-a78.cortex-a55 is unknown to config/arch.* and
  GCC (empty TARGET_NAME) -> cortex-a76.cortex-a55 as SM8250; 0009 per-DEVICE configs were missing (retroarch
  stopped the build): MT6893 -> InputPlumber symlinks / SM8250 copies, device lists (modules, dsperate,
  gamepadtester, sdltouchtest), virtual/emulators MT6893 case = RK3399 GL set (no Vulkan emulators); 0010
  retroarch video_driver gl, dolphin-sa OGL.
- Build notes: arm pass 230 + aarch64 pass 662 packages. Disk peaked near the VM limit: AUTOREMOVE=yes and
  `fstrim` in the VM keep it around 45-70 GB. mame-lr OOM-killed cc1plus (3.5 GB) at THREADCOUNT 7 -> built alone
  (`scripts/install mame-lr`, CML=3), then the rest. A stopped container leaves 0-byte objects (gzdoom-sa): delete
  the package build dir before resuming.
- Output (staged on the main Mac at /Users/anthony/rp4build-staging/rocknix-mt6893-out, because /Volumes/rp4build
  was full; also on lolbook ~/rp4build/out):
  ROCKNIX-MT6893.aarch64-20261204.img.gz sha256 cfd64ba024f108ab3aef176212efd95a4a022c414b25edfc3a937188cd9c329a;
  ROCKNIX-MT6893.aarch64-20261204-boot_a.img (20146176 B) d829290fd3240c590d31bf882d4a1417d1272c3fde75670eda5683eaa29b5902;
  KERNEL (50567680 B) f106466d3cec09247540496c9e44771ffad472b2c69f53274415aa93bd534e49;
  SYSTEM (1332514816 B) 8ba1da3e773898aad021a8a2c0c2ded36466f46ecc1ccea72d7e0e0caf428c8b.
  KERNEL: "Linux version 7.3.4-rp4pro" (no git suffix: tarball build), gcc 16.2.0 (ROCKNIX toolchain), forced
  cmdline as above. boot_a = Android boot image v2 (ANDROID! magic) with the stock dtb section. Not booted.

### 4.6a Rebuild on the 23 kernel (2026-12-04; OK; NOTHING flashed, nothing pushed)
- Kernel: new local branch rp4pro-rocknix23 (worktree /Volumes/rp4build/wt-rocknix23) = rp4pro-boot23 585117b26
  (MCUPM fast-switch fix, mode=1, schedutil default, MT6360 led-controller removed) + da010b95d (clean pick of
  06fa1bf09, fan one zone). Copy: kernel/rocknix23/0001 (same diff as kernel/rocknix21/0001). Scratch
  /Volumes/rp4build/rocknix23-work. Tarball linux-mt6893-rocknix23.tar.gz (`git archive --prefix=linux/ HEAD | gzip -n`)
  sha256 9e0181b62c62bf6049f0381987065ab019fb23df82399d0a136f81934dd5f494; MT6893_KERNEL_VERSION
  rp4pro-rocknix23-da010b95d044.
- Config: obj-23/.config + rocknix/mt6893/tools/rocknix23.fragment (= rocknix21's, comments only), mkconf23.sh
  (run in the OrbStack debian VM: macOS cp lacks -T). Every fragment line verified; the result is byte-identical
  to the committed linux.aarch64.conf (image 23's config differs from 21's only in what the fragment overrides), so
  the ROCKNIX tree (branch mt6893) is unchanged. Cmdline keeps mediatek_cpufreq_mcupm.mode=1 and the UFS module
  blacklist, no cpufreq.default_governor (schedutil is the Kconfig default). The built .config differs from the
  committed one only in toolchain values and build-filled INITRAMFS_SOURCE / EXTRA_FIRMWARE (regulatory.db).
- VM: /build/run-build.sh now takes MT6893_KERNEL_TARBALL / MT6893_KERNEL_VERSION from the env (defaults = the 23
  tarball/version; old script kept as run-build.sh.rocknix21). The swapfile is not in fstab: `sudo swapon /swapfile`
  after each VM start. Run: `AUTOREMOVE=no THREADCOUNT=2 CML=3 /build/run-build.sh` in tmux.
- Two gotchas (both cost one try):
  1. build_distro cleans box86, pcsx_rearmed-lr, lib32, arm (CLEAN_EMU_32BIT) and the OS-base packages on every run;
     box86's aarch64 install copies box86.box86rc from the arm pass's build dir, which AUTOREMOVE=yes deletes ->
     `cp: cannot stat .../build.ROCKNIX-MT6893.arm/build/box86-*/system/box86.box86rc`. Use AUTOREMOVE=no for reruns.
  2. Changing MT6893_KERNEL_VERSION / TARBALL does NOT invalidate the linux stamp (env values are not hashed): linux was
     skipped and the image step failed at `ls .../kernel-overlays/base/lib/modules/*`. Fix: clean it first,
     `CMD="env PROJECT=ROCKNIX DEVICE=MT6893 ARCH=aarch64 scripts/clean linux" /build/run-build.sh`.
- Rebuilt in the final run: arm pass box86 + pcsx_rearmed-lr (forced clean), aarch64 linux, modules, system-utils,
  autostart, quirks, kernel-firmware, rocknix, box86, pcsx_rearmed-lr, lib32, emulators, then the image. About 45 min
  wall at THREADCOUNT=2 CML=3. No OOM. VM disk after: 75 of 82 GB used (6.4 GB free, AUTOREMOVE=no keeps the linux
  build dir); lolbook host 19 GiB free.
- Outputs: /Volumes/rp4build/rocknix-mt6893-out-23/ (SHA256SUMS, logs *.log.gz), also VM target/:
  ROCKNIX-MT6893.aarch64-20261204.img.gz sha256 3a953b518187929c284e8f0add1dd0eee5533500c1ea552e6ad4850f424db913;
  ROCKNIX-MT6893.aarch64-20261204-boot_a.img (20146176 B) ada5beafdc23a424971d5ff827b62e09be5f75013c6664077968c73f55c5f06f;
  KERNEL (50567680 B) 9733ed2ffa9122b37c9f71ed71a962322a317b862e053b3e7c14b42e32b62146;
  SYSTEM (1332514816 B) 1fb8f3ead8a5571df0c3288cc1a5cbd0e156af231a6af9ea77b3d71defde22de;
  ROCKNIX .tar (not copied) 7199337cf2dc3c90d82fe26b5a65d45a5ae71be23f72073db3f91ac0d481883c.
- boot_a: kernel 19930098 + ramdisk 48 = 19930146 B (19.01 MiB) <= 25 MiB (M18 limit ~26 MiB); dtb 210272, id
  6de7fe2b..., header v2. Kernel: "Linux version 7.3.4-rp4pro" (kernel.release 7.3.4-rp4pro, no git suffix: tarball
  build), aarch64-rocknix-linux-gnu-gcc 16.2.0. Build tree checked: mediatek-cpufreq-mcupm.c = wt-rocknix23's,
  misc dtsi without the led-controller. Not booted.

### 4.7 Build tests done
- Kernel DT: dtc only (4.3). Kernel config: merge + olddefconfig in the VM, every fragment value
  present. The kernel itself, the in-tree vendor Wi-Fi/BT modules and the ROCKNIX image were NOT built.
- rp4pro-bootimg.sh: byte-identical rebuild of boot-rp4pro-19.img (4.4); empty-ramdisk path parses
  (bootimg_v2.py) and its cpio lists. update.sh / mkimage / post-flash: `sh -n` only.
- ROCKNIX series: `git am` of rocknix/mt6893/0001-0005 on a clean 20261202 checkout = branch mt6893.
- Mesa: see 4.8.

### 4.8 Mesa 26.2.4 build test
- Source: gitlab tarball mesa-26.2.4 (sha256 89d4c3bf... = ROCKNIX PKG_SHA256), ROCKNIX's 17 common patches,
  then 0001 G77 (all applied clean). VM: added libclc-19-dev, libllvmspirvlib-19-dev, libclang-19-dev
  (panfrost needs mesa-clc + precomp in 26.x). meson: gallium-drivers=panfrost, no vulkan, wayland, egl,
  gbm, gles2, llvm shared, mesa-clc + precomp enabled (script rocknix-mt6893-work/mesa-build.sh).
- Result: OK: configure + full build, 1462/1462 targets, exit 0 (log rocknix-mt6893-work/mesa-build.log):
  libgallium-26.2.4.so, libEGL_mesa, dri_gbm, panfrost tools. strings: "Mali-G77" next to "Mali-G57".
  Lookup test (g77test.c compiled against the patched pan_model.c): GPU_ID 0x90800010 (our kernel's G77
  r0p1) -> "Mali-G77", prod 0x90000, tile buffer 16384/8192, fma 32; 0x9091.... still -> "Mali-G57".
  Native Debian toolchain (gcc 14, LLVM 19), not the ROCKNIX cross toolchain; no GPU in the VM, so
  rendering is untested.

### 4.9 Remaining gaps (in order of what blocks a first ROCKNIX boot)
1. Built end to end on lolbook (4.6), never booted; the kernel (rp4pro-rocknix21 on boot21) is provisional
   until the image 21 boot-loop culprit is dropped, then rebuild before any flash.
2. Vendor Wi-Fi/BT: modules build in-tree, but firmware/nvdata (tools/wifi-firmware.sh output) is not
   packaged; needs a private package or runtime extraction; NetworkManager + iwd with gen4m untested; the
   wifi19 cfg80211-hint guard is in this branch (boot19 base) so `iw reg set` should not deadlock [INF].
3. boot_a updates: UFS not in this kernel; update.sh only prepares the image (4.4). LK's view of a zero id: UNK.
4. GPU: capped at 350 MHz (N64 below 60 fps there); lift OPPs as gpu20 proves them.
5. CPU DVFS: none, so ROCKNIX performance profiles do nothing; policy paths are pre-set.
6. Battery: batteryplus (voltage) needs a power_supply voltage; image 21's BATADC capacity driver
   (c0714fa47) is not in this branch; check the `battery` name ROCKNIX expects.
7. Audio: no UCM2 profile for card rp4pro in the port (misc20 staged one in tools/misc20/); quirk 051 sets the routing; headphone switching depends on the
   ACCDET jack kcontrol (in image 18+ kernels) and is untested with PipeWire.
8. Fan zone choice (cpu-big0) needs a game-load temperature log of all zones.
9. Volume/power keys: ROCKNIX's input_sense needs KEY_VOLUMEUP/DOWN/KEY_POWER on evdev (mtk-kpd,
   PMIC keys): present in our kernel, untested with ROCKNIX.
10. Rumble/LEDs (image 21 work), USB host, suspend pad re-init, first-boot STORAGE resize on our msdc1.

## 4. S922X reference build attempt and smoke-test boot design (2026-12-03, no device commands)
Tree: /Volumes/rp4build/rocknix/distribution = tag 20261202 (1f458414f03e, shallow). /Volumes/rp4build is
case-sensitive APFS, so the build ran in place (no sparse image). Logs: /Volumes/rp4build/rocknix/build-S922X.log,
build-S922X.native-arm64-fail.log; wrapper run-build.sh (docker run with a clean env, HOME=/Volumes/rp4build/rocknix/home).

### 4.1 Build status (OBS)
- Native arm64 (own image from the tree's Dockerfile, rocknix-build:arm64-local) fails at the first host package:
  config/optimize hard-codes `HOST_CFLAGS="-march=x86-64 ..."`, so make:host configure dies ("C compiler cannot
  create executables"). Not patched (would no longer be the unmodified build). The scripts/checkdeps comment about
  "native aarch64 on debian host" is stale for 20261202.
- amd64 (official ghcr.io/rocknix/rocknix-build:latest under OrbStack emulation, THREADCOUNT=4, make -j8): ran
  17:35-20:32, reached step 69 of 244 of the FIRST pass (`ARCH=arm`, the 32-bit lib/emulator pass that runs before
  the aarch64 pass), still building host toolchain packages. Stopped at the owner's request (rc=143). No KERNEL,
  SYSTEM or .img was produced. Disk: 16 GB (15 GB build.ROCKNIX-S922X.arm, 0.9 GB sources). INF: a full `make
  S922X` under emulation would take days of CPU and well over 60 GB; options: an x86_64 Linux box, the one-line
  HOST_CFLAGS fix for a native arm64 build, or simply download the official 20261202 S922X release image and take
  KERNEL/SYSTEM from it (enough for the smoke test, which only needs SYSTEM + the initramfs sources).
- So KERNEL/SYSTEM/initramfs paths below are from the source, not from an output tree: KERNEL = arch Image with
  `CONFIG_INITRAMFS_SOURCE="<initramfs.conf lists> ${BUILD}/initramfs"` (projects/ROCKNIX/packages/linux/package.mk:163;
  lists from kernel_initramfs_confs: packages/virtual/initramfs/config/initramfs.conf + project/device
  initramfs.<arch>.conf), i.e. the initramfs is the directory build.ROCKNIX-S922X.aarch64/initramfs, compressed LZO
  into the Image. Its /init = projects/ROCKNIX/packages/sysutils/busybox/scripts/init (+ functions, device.init,
  optional platform_init), busybox built from config/busybox-init.conf. Images land in target/ and release/.

### 4.2 S922X boot args and SD layout (OBS, source)
- extlinux.conf (projects/ROCKNIX/bootloader/mkimage): `APPEND boot=LABEL=ROCKNIX disk=LABEL=STORAGE quiet
  console=ttyAML0,115200n8 console=tty0 systemd.debug_shell=ttyAML0`, FDT per board, optional FDTOVERLAYS.
  Kernel CONFIG_CMDLINE="" on S922X.
- scripts/mkimage + distributions/ROCKNIX/options: msdos table (S922X PARTITION_TABLE=msdos; GPT on others),
  first 16 MiB (sectors 0-32767) free for U-Boot; p1 starts at sector 32768, FAT32, 2048 MiB, label ROCKNIX, boot
  flag; p2 right after, ext4, 32 MiB, label STORAGE, contains `.please_resize_me` (init then runs fs-resize.target
  and grows p2 to the end of the card). p1 files: KERNEL, KERNEL.md5, SYSTEM, SYSTEM.md5, extlinux/extlinux.conf,
  dtbs/ (or *.dtb), overlays/.
- For our device later (card can be wiped, owner 2026-12-03): on the Mac, after `diskutil list` identifies the card
  BY SIZE AND NAME (never guess): write the official S922X .img (dd, or balenaEtcher) - this gives exactly the layout
  above; the S922X U-Boot in the first 16 MiB is harmless (LK never reads the card). Or by hand: msdos, p1 FAT32
  start 16 MiB size 2 GiB label ROCKNIX, p2 ext4 label STORAGE (any size; or 32 MiB + an empty `.please_resize_me`
  file in its root to let ROCKNIX grow it). p1 needs only SYSTEM (+ SYSTEM.md5); KERNEL/dtbs/extlinux are unused
  on our device because the kernel comes from boot_a. Then boot_a cmdline: `boot=LABEL=ROCKNIX disk=LABEL=STORAGE
  quiet` + our fixed args. ROMs then go to STORAGE:/roms/<system> (or a second partition, see 4.5).

### 4.3 Network boot support in ROCKNIX init (OBS, scripts/init)
- boot= and disk= accept `LABEL=`, `UUID=`, `/dev/...` or any absolute path (mount_common; a regular file is
  loop-mounted by busybox), `FOLDER=`, `NFS=server:/export[,opts]`, `NBD=server:port`, `ISCSI=...`. No HTTP.
  boot=NFS sets UPDATE_DISABLED + FLASH_NETBOOT; disk=NFS sets STORAGE_NETBOOT. No disk= -> /storage is tmpfs
  (same as `live`). `toram` copies /flash/SYSTEM to /dev/SYSTEM (RAM) before loop-mounting it.
  `ip=` is just noted (kernel IP autoconfig does the work).
- Hooks sourced from /flash: post-flash.sh (after /flash mount), post-sysroot.sh (after SYSTEM mount, before
  storage), mount-storage.sh (REPLACES the storage mount). `platform_init` in the initramfs root runs before the
  cmdline is parsed. These let a smoke test change behaviour without touching SYSTEM.
- Blockers for a pure-kernel NFS boot on our device: (1) the initramfs busybox has no NFS mount helper
  (FEATURE_MOUNT_NFS off), no wget, ip, ifconfig or udhcp*: the kernel NFS client gets the text options, so the
  export needs an explicit `addr=` option; (2) `ip=` needs the USB netdev at boot, but our gadget is configfs, built
  by our initramfs (no legacy g_ether/g_cdc); (3) macOS nfsd and rpcbind listen on all interfaces (no bind-address
  setting), which breaks the "bind 10.55.0.2 only" rule even with /etc/exports limited to 10.55.0.1;
  (4) ROCKNIX autostart 081-usbgadget runs `usbgadget --start`, which unbinds EVERY configfs gadget
  (usb_init_clean_state) and with no saved mode does usb_stop + `set_role host`: that drops ACM+ECM, so an NFS-backed
  SYSTEM would hang. NFS is therefore NOT recommended. For reference only (if a legacy USB_CDC_COMPOSITE=y gadget
  were built in): `ip=10.55.0.1::10.55.0.2:255.255.255.0::usb0:off boot=NFS=10.55.0.2:/Volumes/rp4build/rocknix/netboot/flash,addr=10.55.0.2,vers=3,proto=tcp toram`
  with no disk= (tmpfs storage); /etc/exports: `/Volumes/rp4build/rocknix/netboot/flash -ro -maproot=nobody 10.55.0.1`.

### 4.4 Recommended smoke-test path: HTTP into RAM, ROCKNIX init unchanged (design, INF until run)
1. Mac: build flash.img = FAT32 image labelled ROCKNIX holding SYSTEM (+ SYSTEM.md5, post-sysroot.sh,
   mount-storage.sh, noop.sh). Serve it: `python3 -m http.server 8000 --bind 10.55.0.2` from that dir ONLY
   (tools/serve-rootfs.sh falls back to 0.0.0.0 when 10.55.0.2 is missing: do not use that fallback for ROCKNIX).
2. boot_a kernel = our 7.3.4 Image with CONFIG_INITRAMFS_SOURCE = ROCKNIX initramfs dir (from any ROCKNIX aarch64
   build, or unpacked from the official S922X KERNEL) + an overlay list adding: /platform_init and our static busybox
   at /rp4/busybox (the one in out-rp4pro/initramfs-src). CMDLINE_FORCE string = our fixed args (minus rdinit/
   rp4pro.netroot) + `boot=/dev/flash.img nofsck quiet` (no disk= -> tmpfs /storage).
3. platform_init (runs before the boot steps): mount configfs; create our ACM+ECM gadget exactly as our init does;
   `/rp4/busybox ip addr add 10.55.0.1/24 dev usb0; ip link set usb0 up`; start /rp4/busybox udhcpd for the Mac
   (as usbnet does); `blockdev --setro` the SD (see 4.5); then `/rp4/busybox wget -O /dev/flash.img
   http://10.55.0.2:8000/flash.img` (devtmpfs is RAM). ROCKNIX init then loop-mounts /dev/flash.img on /flash and
   SYSTEM from it, exactly as from a card. RAM: flash.img (~SYSTEM size, INF 1.5-2.5 GB) + tmpfs storage.
4. /flash/post-sysroot.sh: `mount --bind /flash/noop.sh /sysroot/usr/bin/usbgadget` so ROCKNIX does not tear down
   our gadget (4.3 item 4). /flash/mount-storage.sh: `mount -t tmpfs -o mode=755 none /storage`, pre-seed
   /storage/.config/system/configs/system.cfg from /sysroot/usr/config/system/configs/system.cfg with the SD
   settings of 4.5 (userconfig-setup rsyncs defaults with --ignore-existing, so a pre-seeded file is kept).
5. Expected warning, not fatal: prepare_sysroot finds no /usr/lib/kernel-overlays/base/lib/modules/$(uname -r)
   (S922X modules) and waits 60 s ("NEVER TOUCH boot=") before continuing. Our modules can be supplied via
   /storage/.cache/kernel-overlays/*.conf pointing at a dir with lib/modules/<our uname -r> (kernel-overlays-setup).
6. Hazard: holding Vol- at boot runs recovery_mode, which exports every /dev/mmcblk? over USB mass storage
   read-write to the Mac. The setro below makes f_mass_storage open it read-only; still, do not hold Vol- then.

### 4.5 Games from the exFAT card (OBS automount script; design)
- rocknix-automount (/usr/bin/automount): system.automount=1 (default) scans mmcblk*, sd* partitions with
  ext4/btrfs/fat/ntfs > 8 GB (skips devices with a boot0, i.e. eMMC), or uses system.gamesdevice if set; mounts it
  RW at /storage/games-external; if `touch` fails it runs `fsck -Mly` on it and remounts; exFAT -> no overlay ->
  bind /storage/games-external/roms onto /storage/roms. Then systemd-tmpfiles creates the system dirs there.
  The card's /Roms matches `roms` (exFAT is case-insensitive); subdirs must use ROCKNIX system names (nes, snes...).
- Default behaviour WRITES to the card (rw mount, possible fsck repair, dir creation). For a read-only test:
  in mount-storage.sh set `system.automount=0` and mount the card ourselves:
  `blockdev --setro /dev/mmcblk1 /dev/mmcblk1p1; mount -t exfat -o ro /dev/mmcblk1p1 /storage/games-internal`
  -> automount does `start_ms internal`, binding /storage/games-internal/roms to /storage/roms. Submounts move with
  /storage into /sysroot. Wait for /dev/mmcblk1p1 in platform_init (msdc1 probe) before setro; the whole-disk ro
  flag covers its partitions (get_disk_ro). Stronger: a smoke-test kernel tweak making mtk-sd get_ro return 1 for
  msdc1 (mmc core then marks the card read-only at every enumeration). UFS: the scan also looks at sd* (UFS LUs);
  our ufshcd write-protect params keep those EROFS, and gamesdevice/automount=0 avoids the scan.
- Saves/ES gamelists that ROCKNIX writes under /storage/roms will fail on a ro card (UNK which ones); RetroArch's
  default savefile/savestate dirs are under ~/.config (tmpfs), fine for a smoke test.
