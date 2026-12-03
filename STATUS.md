# STATUS (current state only; overwrite, don't append)

Updated: 2026-12-02 (evening)

## Device
- RP4 Pro, stock Android 13 fw V1.0.0.167, bootloader UNLOCKED, ROOTED (Magisk v31.1 on boot_a).
  Root shell: `adb shell "/debug_ramdisk/su -c '...'"` (/vendor/bin/su is the vendor's; denies).
- Right now: sitting in FASTBOOT, waiting for the first mainline boot test.
- Constraint: owner can't solder/open the case. Debug = on-screen fb console, ramoops, USB gadget.

## Backups / recovery
- dumps/fw167-adb: 61 partitions except userdata, sha256-verified (boot_a there = PATCHED).
- dumps/fw167: mtkclient copies; boot_a.bin = ORIGINAL stock boot.
- Restore: fastboot flash <part> <img>. BROM: mtkclient (scratchpad venv) with
  --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img; rm dumps/fw167/.state first;
  sessions die after ~20-180 MB, so small partitions per session. Reads proven, writes not.

## Hardware knowledge (details in FINDINGS.md)
- Gamepad: MCU on UART1 115200 8N1, frames A5 D3 5A 3D; protocol confirmed live (C10-C16).
  Triggers inverted. MCU power likely GPIO22.
- Panel: 750x1334 portrait in landscape device, 3 DSI lanes, init table recovered (H5-H9).
  LK framebuffer 0x7e3b0000 pitch 3072 BGRA.
- Touch CST3xx i2c0 0x1a; fan mid_custom GPIO18 + PWM GPIO148; DP alt mode hw present (D15).

## Build setup
- OrbStack VM `debian` (Debian 13 arm64). Case-sensitive APFS volume /Volumes/rp4build.
- Kernel: /Volumes/rp4build/mt6891-linux (origin PUBLIC MT6891-Mainline: NEVER push).
  Branches: rp4pro (gamepad driver e1a2d9096), rp4pro-boot (first-boot work, agent).
  Copies of our kernel files: kernel/ in this repo.
- Mac tools: adb/fastboot, jadx, Ghidra 12.2, dtc, tio, VSCodium (`codium`).

## In flight
1. Agent: first-boot image -> /Volumes/rp4build/out-rp4pro/boot-rp4pro.img + research/first-boot.md.
   Then main session reviews and runs `fastboot boot` (RAM only; reboot = stock).
2. Agent: perf modes RE -> research/perf-modes.md.

## Next
- First boot: no rotation first (sideways console proves fb works), then fbcon=rotate:1|3.
- Rotation: DRM panel rotation in DT later; touch transform to match.
- Battery health on stock: /sys/class/power_supply/battery (charge_full vs _design, cycle_count).
- Panel DRM driver, touch, MT6360 charging, Wi-Fi, fan, perf modes under mainline.
- VM later: mmdebstrap (Debian rootfs), erofs-utils.
- LATER (owner): enable USB 3 (mtu3 is U3 IP; DT caps high-speed; needs U3 PHY/tphy u3port + Type-C orientation via fusb304/ptn36241g redriver).
- FUTURE (owner): ROCKNIX userspace on our kernel: emulate their boot layout (/flash/SYSTEM squashfs + /storage, their init) via our initramfs; try their arm64 RK3588 SYSTEM after GPU works; long-term a proper device port in their build.
