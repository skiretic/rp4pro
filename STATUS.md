# STATUS (current state only) - 2026-12-02 ~23:00, owner going to sleep

## Device now
- boot_a = **boot-rp4pro-12.img** (sha256 3d8d6ea9...), rp4pro-boot 67ebb1be5 (local only; kernel tree origin
  is PUBLIC, NEVER push). Debian **rootfs v5** netbooted into RAM (lost on reboot -> busybox console).
- Works:
  - native display mediatek-drm (card1), DSI 750x1334, fbcon landscape;
  - GPU panfrost (card0) Mali-G77 MC9 with DVFS 350-836 MHz, 11 OPPs, simple_ondemand; switching 553/836 clean;
  - sway gles2 rotated + RetroArch GL/wayland; PS1 GT 50 fps PAL locked, Mario Kart 64 60, THPS8 PSP ~60;
  - PS2 ARMSX2 GT4 boots, ~10 fps (no CPU DVFS, defaults);
  - audio: speakers via MT6359 HP buffer, stereo correct;
  - gamepad, Vol/Power keys, fan PWM + thermal trips, charger 1500 mA, SD ro, USB ACM + ECM;
  - /dev/uinput (virtual input for unattended tests).
- Broken/open:
  - touch: chip appears in i2cdetect at 0x1a but register reads NACK; reset timing suspected.
  - CPU DVFS absent: CPUs at LK operating point; MCUPM CSRAM is garbage -> driver must init it.
  - "swiotlb buffer is full (2 MiB)" from mediatek-drm every ~4 s.
  - one panfrost "gpu sched timeout js=1" (recovered).
  - ADDA_DL_GAIN resets to 63311 on stream start; owner wants 8000 (~-18 dB); Headset Volume 18 alone too loud.
  - GPU DVFS stays at 350 under light load (expected).
  - power key = screen off + SIGSTOP only (no real suspend).
  - ECM net sometimes dies mid-session: fallback is acmpush.py (~7 KB/s).

## Boot / netroot recipe
- Busybox console on ACM (tools/acm/acm2.py "<cmd>" <secs>). Then in order:
  1. `usbnet ecm`;
  2. on the Mac, once en9 has 10.55.0.2: `cd /Volumes/rp4build/rootfs/v5 && python3 -m http.server 8000 --bind 10.55.0.2`
     (never bind 0.0.0.0: the root password is known);
  3. `netroot`;
  4. Debian login root/rp4pro (tools/acm/acmlogin.py "<cmd>" <secs>).
- Kiosk autodetects the display card, gles2 if panfrost is up.
- RetroArch network commands are on UDP 55355 (GET_STATUS, QUIT...).
- Screenshot: `XDG_RUNTIME_DIR=/run/rp4-kiosk WAYLAND_DISPLAY=wayland-1 grim -s 0.5 /tmp/shot.png`, then base64 over ACM.
- Audio by hand on image 11 only: tools/audio-diag.sh hp. v5 does it automatically: rp4-audio.service.
  Set `amixer -c rp4pro cset name=ADDA_DL_GAIN 8000` after RetroArch starts.
- Home+Start quits RetroArch; Home toggles the menu.

## How to drive it (no hands)
- Fastboot from Linux:
  `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024 32 0x40002003; echo b > /proc/sysrq-trigger`.
  In Debian there is no busybox: use the python mmap of /dev/mem at 0x10007000 +0x24 (see LOG).
  Then `fastboot flash boot_a <img>; fastboot reboot`.
- Helpers in tools/acm/: acm2.py, acmlogin.py (waits out agetty's terminal probe), acmpush.py <src> <dst>.
- Recovery:
  - BROM: owner holds both vol keys while plugging in, then mtkclient `w boot_a <img>` with
    --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img (rm dumps/fw167/.state first).
  - Long press of power clears the fastboot flag.
  - Back to Android: flash dumps/fw167/magisk_patched-31100_7CY1b.img.

## In flight (agents, started ~23:00)
- Display swiotlb + GPU sched timeout fix -> kernel/display, kernel/gpu (image 13).
- Touch reset/wake timing + ADDA_DL_GAIN hold (kernel) + rootfs volkeys/gain defaults (v6 pending).
- CPU DVFS stage C: driver does full MCUPM init + safety -> image 13b. Test ONLY with the owner present
  (hang risk).
- Next integrator: image 13 = 12 + display/gpu/touch/audio fixes. Then rootfs v6.

## Overnight plan (owner approved 2026-12-02)
- MUTED: owner sleeps near the device. Keep Speakers Switch off and ADDA_DL_GAIN 0 for every run, and re-apply
  after any reboot/kiosk restart (rp4-audio turns the speakers on). Backlight 0 is fine: grim still captures.
- Unattended on image 12/13:
  - GPU soak: glmark2 per OPP, 30 min at 836, temps/fan/errors.
  - Game runs via CLI + uinput + grim: N64 upscaled, PSP 2x; fps and screenshots.
  - UFS read-only test (write guards).
  - Wi-Fi scan only (no connect).
- Flash image 13 unattended OK. Image 13b (CPU DVFS) waits for the owner.

## Ready, not yet tested
- UFS read-only (kernel/ufs, research/ufs-bringup.md).
- Wi-Fi/BT (kernel/wifi, research/wifi-bt.md).

## Later
- Permanent rootfs on userdata or an SD partition (after UFS).
- Real suspend.
- Panel refresh for PAL 50 Hz.
- ARMSX2 steering mapping + speed settings.
- ROCKNIX userspace on our kernel. Their fan control must work on our pwmfan hwmon.
- USB 3.
- Owner priority: all functions at stock first, then push. OC PARKED: GPU table top is 836 for this MT6891
  segment; CPU High mode is already 3.0 GHz. PS2 GOAL later (Vulkan via PanVK v9 or Mali blob + libhybris).
- ROCKNIX discord is following progress.

## Handoffs
- research/handoff-integrator.md (build recipe, variants, queue), research/handoff-rootfs.md.
- Agents hand off at ~180k tokens.
