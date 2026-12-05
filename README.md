# rp4pro: mainline Linux on the Retroid Pocket 4 Pro

Bring-up of a mainline Linux kernel (7.3.x, based on the MT6891-Mainline tree) and a Debian
userspace with a RetroArch kiosk on the Retroid Pocket 4 Pro (MediaTek MT6893/Dimensity 1100,
Mali-G77 MC9, 8 GB RAM, 750x1334 DSI panel). The Debian system is only the test vehicle for the
kernel; the goal is ROCKNIX on this kernel, booting from the microSD card, with every function
working at stock level.

This is the project's working repo: research notes, patches, build scripts and tools,
published as-is while bring-up continues. Kernel sources, built images, root filesystems,
vendor firmware and flash dumps are kept out of git.

## Status (image 25 + rootfs v11/v12, 4 December 2026)

Working on hardware:
- Boot from boot_a via the stock LK (boot image v2), USB serial console and USB networking
- Display (mediatek-drm, DSI panel), GPU (panfrost on Mali-G77, full DVFS up to 836 MHz), sway + RetroArch kiosk
- CPU DVFS through the MCUPM firmware, all three clusters (2.0 / 2.6 / 2.6 GHz) under schedutil, with the CPU
  capacities from the stock device tree
- Emulation: PSP and N64 run well with stock-like minimum clocks; PS2 (ARMSX2 core, Gran Turismo 4) runs mostly at
  full speed in the Performance mode, hot and with a loud fan
- Audio out (MT6359 codec, stereo speakers, headphone jack with detection and its own volume profile)
- Gamepad (both sticks), buttons, analog triggers, power and volume keys, vibration, touchscreen (Hynitron cst3xx)
- Wi-Fi 2.4 and 5 GHz (vendor MT6893 connsys driver as modules), Bluetooth up
- Battery percentage, charging, fan and thermal zones, microSD
- USB-C dual role: gadget (console + network) and host (USB storage), any number of host sessions per boot
- Boot from the microSD card with a persistent store (image 23s; to be rebuilt on the current kernel)
- Internal UFS storage, read-only, behind a write guard (hashes equal the flash dumps on two boots)
- Hardware watchdog, panic auto-reboot, crash logs (pstore) that survive reboots, power-off

Fixed in this round: a memory-corruption glitch that hit every earlier image (ssh "incorrect signature", OpenSSL
errors, zeroed 16-byte chunks). One display driver file was built with SIMD allowed, and its interrupt code zeroed
register v31 of whatever user program was running, 60 times a second (FINDINGS P32, research/cpu-glitch.md).

Open:
- Microphone (image 26, untested), suspend (plain s2idle with RTC or power-key wake worked on earlier images;
  the first deeper SPM attempt never woke; plan in research/suspend.md),
  idle cores do not power down yet (heat), internal storage writes (a no-data-loss proof is planned; the internal
  drive will not be wiped), blank panel after some warm reboots, DisplayPort alt mode, ROCKNIX first boot
- Clock minimums and fan steps are set by a userspace script (rp4-perf: normal / performance / high), not by kernel
  defaults

Boot images must keep kernel_size + ramdisk_size under 26 MiB, or the stock LK panics before the
kernel starts (FINDINGS M18). Our images pack a tiny ramdisk and fetch modules and firmware at boot.

Current details always live in STATUS.md; the order of the remaining work is in PLAN.md.

## Repo layout

| Path | Contents |
|---|---|
| STATUS.md | Current state only: device, what works, what is open, recipes |
| PLAN.md | Ordered plan for the remaining kernel work and the ROCKNIX step |
| TESTING.md | How we test: evidence rules, build checks, flash and bring-up, detectors, per-area device tests |
| RESUME.md | Prompt to paste into a new working session |
| LOG.md | Append-only, dated log of every action and test result |
| FINDINGS.md | Findings ledger with IDs, evidence tags and sources |
| research/ | Per-area notes: bring-up analysis, test plans, handoffs (gpu-bringup, wifi-bt, touch, suspend, poweroff, watchdog-pstore, audio, display, ...) |
| research/captures/ | Logs and screenshots from device test runs |
| kernel/ | Our kernel patches and build/pack scripts, per area; kernel/rp4pro-boot/ holds the integrated image builds, device tree sources, initramfs init and defconfig |
| tools/ | Mac-side tools: USB console helpers (tools/acm), stress and detector tools (tools/stress), SD card staging (tools/sd-install), audio tests, rootfs build and overlay, firmware extraction, RetroArch core builds |
| tools/rootfs-overlay/ | Files layered onto the Debian rootfs (kiosk, wireless, touch, audio, watchdog, clock and fan defaults) |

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
