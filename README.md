# rp4pro: mainline Linux on the Retroid Pocket 4 Pro

Bring-up of a mainline Linux kernel (7.3.x, based on the MT6891-Mainline tree) and a Debian
userspace with a RetroArch kiosk on the Retroid Pocket 4 Pro (MediaTek MT6893/Dimensity 1100,
Mali-G77 MC9, 8 GB RAM, 750x1334 DSI panel). The long-term goal is a ROCKNIX-like handheld
image with every function working at stock level.

This is the project's working repo: research notes, patches, build scripts and tools,
published as-is while bring-up continues. Kernel sources, built images, root filesystems,
vendor firmware and flash dumps are kept out of git.

## Status (image 18 + rootfs v9, December 2026)

Working:
- Boot from boot_a via the stock LK (boot image v2), USB serial console and USB networking
- Display (mediatek-drm, DSI panel), GPU (panfrost on Mali-G77, DVFS 350-836 MHz),
  sway + RetroArch kiosk
- Audio (MT6359 codec, stereo speakers)
- Gamepad, buttons, analog triggers, power and volume keys
- Touchscreen (Hynitron cst3xx), accurate in the RetroArch menus
- Wi-Fi (vendor MT6893 connsys driver as modules): scan, WPA2 connect, DHCP, internet;
  brought up at boot by rp4-wireless
- Bluetooth: hci0 up, scanning
- Fan control and thermal zones, charging, microSD (read-only)
- Hardware watchdog, panic auto-reboot, crash logs (pstore) that survive reboots
- Power-off (stays off without USB; with USB attached the bootloader starts charger boot, as stock)
- Sleep: s2idle with RTC or power-key wake

Partly working / open:
- GPU under heavy load: PSP (PPSSPP) faults when devfreq ramps to high clocks;
  capped at 350 MHz as a workaround while the root cause is chased (research/gpu-bringup.md)
- 5 GHz Wi-Fi: country set to US, the AP is visible on DFS channels, association not yet working
- CPU DVFS (MCUPM): blocked by a vsram limit check, CPUs run at boot loader clocks
- Internal UFS storage (read-only image built, untested), permanent install, deep sleep,
  USB host, DisplayPort alt mode, vibration, LED, fuel gauge

Current details always live in STATUS.md.

## Repo layout

| Path | Contents |
|---|---|
| STATUS.md | Current state only: device, what works, what is open, recipes |
| LOG.md | Append-only, dated log of every action and test result |
| FINDINGS.md | Findings ledger with IDs, evidence tags and sources |
| research/ | Per-area notes: bring-up analysis, test plans, handoffs (gpu-bringup, wifi-bt, touch, suspend, poweroff, watchdog-pstore, audio, display, ...) |
| research/captures/ | Logs and screenshots from device test runs |
| kernel/ | Our kernel patches and build/pack scripts, per area; kernel/rp4pro-boot/ holds the integrated image builds, device tree sources, initramfs init and defconfig |
| tools/ | Mac-side tools: USB console helpers (tools/acm), rootfs build and overlay, firmware extraction, RetroArch core builds, diagnostics |
| tools/rootfs-overlay/ | Files layered onto the Debian rootfs (kiosk, wireless, touch, audio, watchdog services) |

## How it boots

1. The stock preloader and LK load our boot image from boot_a (kernel, device tree, initramfs).
2. The initramfs starts a busybox shell on the USB serial console, then loads modules
   (GPU, audio, touch, ...) after 15 seconds unless held.
3. `netroot` fetches the Debian rootfs (squashfs) over USB networking from the Mac and switches
   root into it. The kiosk (sway + RetroArch) starts on the panel.

The flashing, netroot and recovery recipes (fastboot from the running console, mtkclient in
preloader mode, back to Android) are in STATUS.md and research/handoff-integrator.md.

## Rules for this repo

- Never push the kernel tree: its origin is a public repo that is not ours. Our patches live
  here under kernel/.
- Never commit vendor firmware, device dumps, built images, or Wi-Fi credentials.
- Stage files by name. This repo is public: no secrets, credentials or vendor firmware.
