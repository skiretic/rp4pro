# rp4pro: mainline Linux on the Retroid Pocket 4 Pro

Bring-up of a mainline Linux kernel (7.3.x, based on the MT6891-Mainline tree) and a Debian
userspace with a RetroArch kiosk on the Retroid Pocket 4 Pro (MediaTek MT6893/Dimensity 1100,
Mali-G77 MC9, 8 GB RAM, 750x1334 DSI panel). The Debian system is only the test vehicle for the
kernel; the goal is ROCKNIX on this kernel, booting from the microSD card, with every function
working at stock level.

This is the project's working repo: research notes, patches, build scripts and tools,
published as-is while bring-up continues. Kernel sources, built images, root filesystems,
vendor firmware and flash dumps are kept out of git.

## Status (image 33 + rootfs v11/v12, 5 December 2026)

Working on hardware:
- Boot from boot_a via the stock LK (boot image v2), USB serial console and USB networking
- Display (mediatek-drm, DSI panel; clean handover from the boot loader's picture), GPU (panfrost on Mali-G77, full
  DVFS up to 836 MHz), sway + RetroArch kiosk
- CPU DVFS through the MCUPM firmware, all three clusters (2.0 / 2.6 / 2.6 GHz) under schedutil, with the CPU
  capacities from the stock device tree
- Per-chip CPU voltages (SVS/EEM): at every boot the chip's own calibration block measures this chip and the kernel
  hands the result to the DVFS firmware. The values equal what stock Android applies (checked on 64 of 64 steps), plus
  an 18.75 mV margin; up to 169 mV below the generic table. Cooler under full load (peak 79 instead of 84 C, under the
  82 C throttle point), 0 errors in the corruption detector over 80+ runs
- Sleep: the MCUPM handshake runs in the kernel, CPU-off idle states are on, suspend-to-idle with the deepest SPM
  state wakes on the power key with display, Wi-Fi, audio, touch and controls back (about 0.5-1 % battery per hour)
- Fan like stock: a quiet steady speed from boot, userspace owns the speed, a 90 C emergency trip takes over; board
  temperature sensor (NTC) as a thermal zone
- Emulation: PSP and N64 run well with stock-like minimum clocks; PS2 (ARMSX2 core, Gran Turismo 4) mostly full speed
- Audio out (MT6359 codec, stereo speakers, headphone jack with detection) and the microphone
- Gamepad (both sticks), buttons, analog triggers, power and volume keys, vibration, touchscreen (Hynitron cst3xx)
- Wi-Fi 2.4 and 5 GHz (vendor MT6893 connsys driver as modules), Bluetooth up
- Battery percentage and charging through the MT6360; the second charger (SGM41513, which on stock charges to 4.40 V)
  is held off at every boot by a small driver, so the battery never charges above the main charger's limit
- USB-C: gadget (console + network), host (USB storage, any number of sessions), and the DisplayPort alt-mode side:
  the handheld enters DP mode with a USB-C monitor (pin assignment C, both plug orientations, the video switch chip
  programmed with stock's settings, hotplug state), swaps power roles like stock and charges from the monitor
- microSD; boot from the microSD card with a persistent store (to be rebuilt on the current kernel)
- Internal UFS storage: reads match the flash dumps; writes proven without data loss through a write guard that
  allows only one unused partition (every write outside it was refused). The internal drive is not wiped
- Hardware watchdog, panic auto-reboot, crash logs (pstore) that survive reboots, power-off

Open:
- A picture on the external monitor (DisplayPort transmitter + software hotplug: image 34dp is being built)
- SVS margin by temperature while running, as stock does (three bands); required before the kernel is done
- Faster charging: both chargers together (design in research/dual-charging-design.md) and more than 5 V from PD
  chargers and monitors
- Sleep: deepest state as default decision; deeper sleep with the 26 MHz clock off (only if drain needs it)
- Final re-check of all hardware on the final kernel, then ROCKNIX on this kernel from the microSD card
- Clock minimums and fan modes are userspace (ROCKNIX), not kernel defaults, as on stock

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
