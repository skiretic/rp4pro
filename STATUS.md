# STATUS (current state only) - 2026-12-03 ~00:15, end of session 1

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

## HUNG since ~23:33 (2026-12-02)
- Device froze during `glmark2-es2-drm` after stopping the kiosk (LOG 23:33). Console dead, USB still enumerated,
  no auto-reboot (image 12: LK leaves WDT running but the kernel feeds it; panic=0). Never got the overnight
  tests or the shutdown. Owner: hold power until it turns off (~10 s+), then boot as usual.
- First thing after it boots: read /sys/fs/pstore (busybox console: `mount -t pstore pstore /sys/fs/pstore`)
  BEFORE booting Debian (v5's systemd-pstore deletes records) and before flashing image 14 (ecc change).
- Do not run glmark2-es2-drm again until understood; use glmark2-es2-wayland inside sway.

## Built, not run (all local, kernel branches never pushed)
- Image 13 `/Volumes/rp4build/out-rp4pro/boot-rp4pro-13.img` sha256 0f21afd3... (rp4pro-boot13, wt-boot13):
  12 + touch split read (0006) + touch i2c0 pad drive fix (0007, likely touch root cause) + ADDA_DL_GAIN hold
  (DT default 8000) + mediatek-drm import fix (swiotlb) + panfrost timeout diagnostics. Flash with fastboot.
  Ignore boot-rp4pro-13-pre14.img.
- Rootfs v6 `/Volumes/rp4build/rootfs/v6` (v5 + volume ladder, DL 8000, dma-gpu-diag.sh).
- Image 13u (13 + UFS read-only as blacklisted modules): load from busybox:
  `modprobe phy-mtk-ufs && modprobe ufs-mediatek && sh /bin/ufs-ro.sh`; check wp_guard=Y (ufs-bringup.md s4).
  Wi-Fi: now buildable as modules on rp4pro-wifi15 (handoff-integrator wifi15 queue note).
- Image 13b (CPU DVFS mode=1, base image 12) sha256 a7e2914c...: owner present only, plan cpufreq-fan.md s4.
- Image 14 `/Volumes/rp4build/out-rp4pro/boot-rp4pro-14.img` sha256 1601184b... (rp4pro-boot14, wt-boot14,
  rel 7.3.4-rp4pro-g8fcddddac2ba) = 13 + rp4pro-wdt (watchdog hard reset, lockup/hung-task panic, panic=10,
  ramoops ecc=16) + cpufreq 0005/0006 (mode=0, logging only). Test plan watchdog-pstore.md s5; read the old
  image's /sys/fs/pstore BEFORE flashing (ecc change). Fallback 13.
- Rootfs v7 `/Volumes/rp4build/rootfs/v7` sha256 39193c73... = v6 + RuntimeWatchdogSec=30s/RebootWatchdogSec=2min,
  pstore Unlink=no, rp4-pstore-save.service (copies /sys/fs/pstore to /root/pstore/<time>/).
- Image 16 `/Volumes/rp4build/out-rp4pro/boot-rp4pro-16.img` sha256 85e2c724... (rp4pro-boot16, wt-boot16,
  rel 7.3.4-rp4pro-g05323335b91f) = 14 + gpu15 (AArch64 page tables, wedge guard, L2 slow clock) + touch15 (retry,
  i2c0 100 kHz) + poweroff (MT6359 PWRHOLD) + wifi15 (Wi-Fi/BT modules + firmware in the initramfs, nothing loaded)
  + suspend (idle states default-off, wdt stop/restart across sleep, s2idle default). Pair with rootfs v8. Fallback 14.
- Image 16 BOOT-LOOPS (ACM silent, reset ~25 s). Bisect images (handoff-integrator "image 16 boot loop"), /init v2 (getty
  first, modules 15 s later, `touch /tmp/hold`, pstore summary in /tmp/pstore-summary.txt): 16n (panfrost l2_slow_pwr=0,
  top suspect gpu15 37ce05892) 1b1de048..., 16g (no panfrost) 3b8ade70..., 16d (as 16, diag) 7f71711a..., 16s (16 minus
  suspend branch) f29bb0d6...; all /Volumes/rp4build/out-rp4pro/boot-rp4pro-16?.img. Fallback 14.
- Rootfs v8 `/Volumes/rp4build/rootfs/v8` sha256 c012d227... = v7 + iw rfkill wireless-regdb wpasupplicant bluez,
  rp4-powerkey powers off on key RELEASE after the 3 s hold.

## Next session order
1. Recover the device, save pstore. 2. Flash 13, netroot v6, check touch (touch.md s10/11), audio gain, swiotlb gone.
3. Flash 14 + netroot v7 (built) so unattended runs self-recover. 4. Overnight-style tests (GPU soak in sway, games, UFS 13u,
   poweroff behaviour). 5. 13b CPU DVFS with the owner. 6. Power-off-stays-off investigation (MT6359 poweroff).

## Ready, not yet tested
- UFS read-only (kernel/ufs, research/ufs-bringup.md).
- Wi-Fi/BT as modules, not autoloaded: branch rp4pro-wifi15 (on 14), kernel/wifi15, tools/wifi-firmware.sh, test plan wifi-bt.md s10.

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
