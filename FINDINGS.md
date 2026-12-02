# Retroid Pocket 4 Pro - custom Android / RE project

Findings ledger. Current state: STATUS.md. Actions: LOG.md.

## Conventions
Every finding carries an ID, a tag, and a source.
- **[OBS]** observed directly: command output, file contents. Source = the command or path.
- **[DER]** derived mechanically from observations (decoding, arithmetic).
- **[INF]** inference: plausible, not proven. Say what would confirm it.
- **[UNK]** open question.
- **[EXT]** claim from an outside source (web, README). Source = URL + date read.

When a finding changes, edit it in place and note the change in LOG.md.
Don't delete a superseded finding; mark it ~~struck~~ with the reason.

## Goal
Newer Android (14/15) via GSI with working controls. Long-term option: Linux
on MT6891-Mainline.

## Device

| ID | Tag | Finding | Source |
|---|---|---|---|
| D1 | OBS | Serial JY202403040104241; board `tb8797p1_64_k419` | `adb devices -l` |
| D2 | OBS | Firmware `RP4Pro_V1.0.0.167_20250901_143753_user`, Android 13 TP1A.220624.014, patch 2023-09-05, `user`/release-keys | `getprop ro.build.*` |
| D3 | OBS | Kernel 4.19.191, built 2025-09-01 | `uname -a` |
| D4 | OBS | A/B, slot `a`; partitions include `init_boot_a/b`, `vbmeta*`, `super` | `ls /dev/block/by-name` |
| D5 | OBS | first_api_level 33 | `getprop` |
| D6 | INF | Treble-compliant -> GSI-capable. Confirm: `getprop ro.treble.enabled`, VNDK version | follows from D5 |
| D7 | OBS | 13 vendor modules only (wifi/bt/gps/fm/fpsgo/met); rest built in | `ls /vendor/lib/modules` |
| D8 | OBS | **Bootloader unlocked** 2026-12-02: `oem lks = 0`, verifiedbootstate `orange`, flash.locked 0 | fastboot + getprop |
| D9 | OBS | Unlock confirm = Volume Up within ~3 s; Volume Down cancels but fastboot still prints OKAY | 3 attempts, see LOG |
| D10 | OBS | `init_boot_a` is all zeros (8 MB) -> unused; ramdisk lives in `boot_a` (Magisk must patch boot) | mtkclient dump, `tr -d '\000' \| wc -c` = 0 |
| D11 | OBS | BROM: "Device is unprotected" (no SLA/DAA); UFS SK hynix HN8T05DEHKX073, LU0 0x1dcb000000 | mtkclient log |
| D12 | OBS | mtkclient sessions reset after a short time (~20-180 MB read), buttons held or not | 4 sessions, logs in dumps/fw167 |
| D14 | OBS | Dumped `boot_a` = running firmware: kernel 4.19.191 built Mon Sep 1 14:31:59 HKT 2025 (matches `uname`), header v2 | dumps/fw167/boot_a.bin |
| D15 | INF | USB-C DisplayPort alt mode supported: dt has dp_tx@14800000 (not disabled), typec_mux_switch, fusb304, ptn36241g all okay. Confirm: plug into USB-C monitor on stock | stock-image/dt0.dts:5254,7822 (2024 image) |
| D13 | INF | Reset is a timer from power-on (watchdog/PMIC), not USB. Confirm: time it | D12 |

## Input / controls

| ID | Tag | Finding | Source |
|---|---|---|---|
| C1 | OBS | Input devices: mtk-kpd `0019:2454:6500` (platform/10010000.kp), mtk-tpd (virtual), ACCDET (virtual), **Xbox Wireless Controller `0003:2022:3002` (virtual)**, **Retroid Pocket Virtual Mouse `0003:2022:3001` (virtual)** | `/sys/class/input/input*` |
| C2 | OBS | `/dev/uinput` is `crw-rw-rw- system net_bt_admin`, set in vendor init | `ls -l`, `/vendor/etc/init/hw/init.mt8797.rc:544` |
| C3 | INF | Gamepad + mouse are created by userspace through uinput. Confirm: find the process holding `/dev/uinput` (needs root) or the code path in RsMapping | C1, C2 |
| C4 | OBS | `librsinput.so` (in RsMapping.apk) contains one of: "Xbox Wireless Controller", "/dev/uinput", "/dev/ttyS", "hidraw", "Virtual Mouse". Which ones not yet checked | `grep -rla` over unzipped APKs |
| C5 | UNK | Where button data comes from: serial (`/dev/ttyS0` is root-only), i2c, hidraw, a vendor node? | - |
| C6 | ~~INF~~ | ~~`getgameserver` is the controller daemon~~ - **ruled out**: links libpcap, has NET_ADMIN/NET_RAW -> network capture service | `llvm-readelf -d`, `/vendor/etc/init/getgameserver.rc` |
| C7 | OBS | `/dev/ttyGS0-3` exist (USB gadget serial, `system radio`) | `ls -l /dev` |

## Retroid software

| ID | Tag | Finding | Source |
|---|---|---|---|
| S1 | OBS | Packages: rp3settings (`/system/app/RP3Settings`, libnative.so), **com.rp.mapping (`/system/app/RsMapping`, librsinput.so)**, gameassistant, factorytest (libmmkv.so), rp3launcher (libucrop.so), setupwizard (`/system/priv-app`) | `pm list packages -f`, `unzip -l` |
| S2 | OBS | All Retroid apps run as uid `system` | `ps -A` |
| S3 | INF | Therefore platform-signed (`sharedUserId=android.uid.system`). Confirm: manifest + `apksigner verify --print-certs` | S2 |
| S4 | DER | All are in /system -> a GSI removes them; controls need porting or replacing | S1 + how GSIs work |

## Stock firmware image (does NOT match the device)

| ID | Tag | Finding | Source |
|---|---|---|---|
| F1 | OBS | `~/Downloads/RP4Pro_2024-06-28`: full MTK factory image + scatter | `ls` |
| F2 | EXT | From the Drive link in github.com/TheGammaSqueeze/GammaOSNext/issues/32, "officially from Retroid" (read 2026-12-02) | issue #32 |
| F3 | OBS | Kernel 4.19.191 built 2024-06-28, `userdebug`, boot header v2 os_version 12.0.0, no `init_boot.img` | boot.img header, kernel strings |
| F4 | DER | Older layout than the device's 167 firmware (D2, D4) -> not a restore image for it | F3 vs D2/D4 |
| F5 | UNK | Whether MTK anti-rollback blocks flashing its preloader/lk. Until known: don't. | - |
| F6 | OBS | Bootloader `lk` supports `flashing unlock/lock/get_unlock_ability`, `oem lks`, `oem usb2jtag`, mrdump | `strings lk.img` |

## External research

| ID | Tag | Finding | Source |
|---|---|---|---|
| E1 | EXT | No RP4 Pro kernel source published, official or community | agent search, 2026-12-02 |
| E2 | EXT | GammaOS Next supports RP4 Pro (Android 13 + Magisk, Windows .bat flasher) | GammaOSNext wiki, 2026-12-02 |
| E3 | EXT | MT6891-Mainline: Linux 7.3 on MT6893-family Redmi; display via ported vendor DRM; Panfrost G77 out of tree | github.com/MT6891-Mainline, 2026-12-02 |
| E4 | EXT | Panfrost G77 not in mainline kernel or Mesa | torvalds master, Mesa main, 2026-12-02 |

## Open questions
- C5 - controller data source.
- S3 - signing / privileges of the Retroid apps.
- D6 - Treble/VNDK details for GSI choice.
- F5 - anti-rollback.

## Tools
- Homebrew: android-platform-tools (adb/fastboot), dtc, jadx 1.5.7, libusb,
  Ghidra 12.2 (`/opt/homebrew/Cellar/ghidra/12.2/libexec/support/analyzeHeadless`), JDK 21.
- mtkclient: session scratchpad venv; needed a local patch (libfuse import). Unused so far.
- REA (github.com/morluto/rea): evaluated, not installed.

