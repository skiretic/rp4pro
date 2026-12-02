# STATUS (current state only; overwrite, don't append)

Updated: 2026-12-02

- Device: stock Android 13 (fw V1.0.0.167), bootloader UNLOCKED, ROOTED (Magisk v31.1).
  Root shell: `adb shell /debug_ramdisk/su -c ...`.
- Backup complete except userdata (dumps/fw167-adb verified; dumps/fw167 has ORIGINAL boot_a.bin).
- Constraint: no soldering / no opening the case. Debug via fb console, ramoops, USB gadget.
- Known hardware: gamepad = MCU on UART1 115200 (protocol confirmed live); panel init + 3-lane
  timings recovered; touch CST3xx i2c0 0x1a; fan mid_custom GPIO18/PWM GPIO148.
- Kernel: /Volumes/rp4build/mt6891-linux (PUBLIC origin - never push). Branch rp4pro: gamepad
  driver (compiles clean). Build VM: OrbStack `debian`.

## Now
1. Agent building first-boot image (rp4pro DTS, simple-framebuffer, initramfs) ->
   /Volumes/rp4build/out-rp4pro/boot-rp4pro.img, notes research/first-boot.md.
2. Review, then `fastboot boot` it (RAM only, no flash). Reboot = back to stock.

## Next
- Rotation: panel is portrait 750x1334 in a landscape device. Console: fbcon=rotate:1|3.
  DRM panel: rotation = <90|270> in DT. Touch needs matching transform. Which direction: UNK.
- Read battery health on stock: /sys/class/power_supply/battery/* (charge_full vs
  charge_full_design, cycle_count). Mainline: no MT6359 gauge driver yet.
3. Panel DRM driver from research/panel-nt36672a.md; touch; MT6360 charging; Wi-Fi.
