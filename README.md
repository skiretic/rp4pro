# rp4pro: mainline Linux on the Retroid Pocket 4 Pro

Bring-up of a mainline Linux kernel (7.3.x, based on the MT6891-Mainline tree) and a Debian
userspace with a RetroArch kiosk on the Retroid Pocket 4 Pro (MediaTek MT6893/Dimensity 1100,
Mali-G77 MC9, 8 GB RAM, 750x1334 DSI panel). The long-term goal is a ROCKNIX-like handheld
image with every function working at stock level.

This is the project's working repo: research notes, patches, build scripts and tools,
published as-is while bring-up continues. Kernel sources, built images, root filesystems,
vendor firmware and flash dumps are kept out of git.

## Status (image 21v/22 + rootfs v11, December 2026)

Working:
- Boot from boot_a via the stock LK (boot image v2), USB serial console and USB networking
- Display (mediatek-drm, DSI panel), GPU (panfrost on Mali-G77, full DVFS up to 836 MHz after the
  mfgpll clock fix), sway + RetroArch kiosk (PSP, N64, Doom and more)
- CPU DVFS through the MCUPM firmware: all three clusters scale (2.0 / 2.6 / 2.6 GHz), 4-6x faster
  than the boot loader clocks; the schedutil governor drives them under load (image 23 makes it the default)
- Audio (MT6359 codec, stereo speakers, headphone jack with detection and its own volume profile)
- Gamepad (both sticks correct), buttons, analog triggers, power and volume keys, vibration
- Touchscreen (Hynitron cst3xx)
- Wi-Fi 2.4 and 5 GHz (vendor MT6893 connsys driver as modules), Bluetooth up
- Battery percentage, charging (1500 mA), fan control and thermal zones, microSD (read-only)
- Hardware watchdog, panic auto-reboot, crash logs (pstore) that survive reboots
- Power-off, and s2idle with RTC or power-key wake

Partly working / open:
- Automatic CPU scaling (schedutil): log analysis says it works; image 23 confirms on hardware
- USB host (built, untested), permanent install on the microSD card (built as image 22s, untested), deep sleep,
  microphone, DisplayPort alt mode and micro-HDMI, internal UFS (read-only stack only)

Boot images must keep kernel_size + ramdisk_size under 26 MiB, or the stock LK panics before the
kernel starts (FINDINGS M18). Our images pack a tiny ramdisk and fetch modules and firmware at boot.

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
2. The initramfs starts a busybox shell on the USB serial console. Modules and firmware come from a
   per-kernel tarball (microSD or the Mac), then the GPU, audio, touch and other drivers load.
3. `netroot` fetches the Debian rootfs (squashfs) over USB networking from the Mac and switches
   root into it. The kiosk (sway + RetroArch) starts on the panel.

The flashing, netroot and recovery recipes (fastboot from the running console, mtkclient in
preloader mode, back to Android) are in STATUS.md and research/handoff-integrator.md.

## Rules for this repo

- Never push the kernel tree: its origin is a public repo that is not ours. Our patches live
  here under kernel/.
- Never commit vendor firmware, device dumps, built images, or Wi-Fi credentials.
- Stage files by name. This repo is public: no secrets, credentials or vendor firmware.
