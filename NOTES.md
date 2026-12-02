# Retroid Pocket 4 Pro — custom Android / RE project

## Goal
Run a newer Android (14/15 via GSI) on the RP4 Pro, keeping working controls.
Longer-term option: Linux on top of MT6891-Mainline (see "Leads").

## Device facts (verified on the device, 2026-12-02)
- Serial (adb): JY202403040104241
- Board: `tb8797p1_64_k419` (MediaTek MT8797 / MT6893 family, Dimensity 1100)
- Firmware: `RP4Pro_V1.0.0.167_20250901_143753_user`, Android 13 (TP1A.220624.014),
  security patch 2023-09-05, build type `user`, release keys
- Kernel: 4.19.191, built 2025-09-01 (non-GKI MediaTek vendor kernel)
- A/B slots, current slot `a`; has `init_boot_a/b` (Android 13 layout)
- first_api_level 33 → Treble-compliant, GSI-capable
- Almost all drivers built in; only 13 vendor modules (wifi/bt/gps/fm/fpsgo/met)
- **Bootloader: UNLOCKED** (2026-12-02). `fastboot oem lks` = 0, verifiedbootstate orange.
  Unlock confirm = Volume Up within ~3 s (Volume Down cancels and still returns OKAY).

## Input devices
| name | bus:vid:pid | sysfs |
|---|---|---|
| mtk-kpd (keys) | 0019:2454:6500 | platform/10010000.kp |
| mtk-tpd (touch) | 0000:0000:0000 | virtual |
| ACCDET (headset) | 0019 | virtual |
| Xbox Wireless Controller | 0003:2022:3002 | **virtual** (uinput) |
| Retroid Pocket Virtual Mouse | 0003:2022:3001 | **virtual** (uinput) |

The gamepad is created from userspace via `/dev/uinput`
(`chown system net_bt_admin`, set in `/vendor/etc/init/hw/init.mt8797.rc`).

## Retroid software (all run as uid `system` → platform-signed)
| package | path | native libs |
|---|---|---|
| com.retroidpocket.rp3settings | /system/app/RP3Settings | libnative.so |
| com.rp.mapping | /system/app/RsMapping | **librsinput.so** ← contains controller strings |
| com.retroidpocket.gameassistant | /system/app/GameAssistant | — |
| com.rp.factorytest | /system/app/FactoryTest | libmmkv.so |
| com.retroidpocket.rp3launcher | /system/app/rp3launcher | libucrop.so |
| com.retroidpocket.setupwizard | /system/priv-app/SetupWizard | — |

All live in **/system** → a GSI replaces them. Controls on a GSI need these
ported (re-signed / privileges) or replaced.

Ruled out: `/vendor/bin/getgameserver` — links libpcap, NET_RAW caps; network
packet capture (MTK game-latency feature), not the controller.

## Stock firmware image (NOT a match for the device)
- Location: `~/Downloads/RP4Pro_2024-06-28` (from the Drive link in
  github.com/TheGammaSqueeze/GammaOSNext/issues/32, "officially from Retroid")
- Kernel 4.19.191 built 2024-06-28, `userdebug`, boot header os_version 12.0.0,
  **no init_boot.img** → older layout than the device's 167 firmware.
- Don't flash its preloader/lk onto the device (downgrade; anti-rollback unknown).
- Extracted bits in `stock-image/` (kernel Image, ramdisk, dt0.dts).

## Leads / research
- No RP4 Pro kernel source exists (official or community).
- GammaOS Next supports RP4 Pro (custom Android 13 + Magisk; Windows .bat flasher).
- MT6891-Mainline (github.com/MT6891-Mainline): Linux 7.3 on MT6893-family
  Redmi; display (vendor DRM ported), Panfrost G77 (out-of-tree patch). Not RP4.
- faux123/panvk-faux123-driver-rp4pro: PanVK on stock kbase for this device.

## Tools (macOS)
- brew: android-platform-tools (adb/fastboot), dtc, jadx, libusb
- mtkclient: installed in the session scratchpad venv (reinstallable); needs a
  local patch for missing libfuse. Not used on the device yet.

## Next steps
1. Decompile RsMapping (librsinput.so + dex) → find how buttons reach uinput
   (which device node / protocol the controller MCU uses).
2. mtkclient read-only backup of firmware partitions (no 167 restore image exists).
3. Flash an Android 15 GSI; port or replace the controller service.
