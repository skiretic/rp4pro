# STATUS (current state only) - 2026-12-03 ~14:30, session 2 compaction

## Device now
- boot_a = **boot-rp4pro-16d.img** (sha256 7f71711a..., rp4pro-boot16 kernel g05323335b91f, init v2: busybox shell FIRST,
  modules 15 s later unless `touch /tmp/hold`; `rp4-modules` runs the module stage by hand; previous boot's pstore copied
  to /tmp/pstore-prev + /tmp/pstore-summary.txt). Currently sitting on the busybox console with /tmp/hold set.
- WARNING 16d: if not held within 15 s of boot, it runs `modprobe panfrost` with l2_slow_pwr=1 -> total freeze -> watchdog
  reboot -> loop. On every 16d boot: catch the shell and `touch /tmp/hold`, then `modprobe panfrost l2_slow_pwr=0`,
  then `rp4-modules`. Better: flash image 17 (being built) or 14.
- Kernel branches are LOCAL ONLY. Kernel tree origin (MT6891-Mainline) is PUBLIC: NEVER push it.

## What works (verified on device)
- Display (mediatek-drm card1, DSI 750x1334), GPU panfrost card0 DVFS 350-836, sway gles2 + RetroArch GL/wayland.
- Games: PS1 GT 50 fps (PAL), Mario Kart 64 59.9 fps (30-min soak on image 14: 0 faults, 49-52 C, fan briefly pwm 77),
  PSP intros 60 fps; PS2 ARMSX2 GT4 boots ~10 fps.
- Audio: speakers via MT6359 HP buffer, stereo; ADDA_DL_GAIN holds 8000 across streams (image 13+ DT default).
- swiotlb "buffer is full" FIXED (image 13+; one informational "PRIME import refused" line by design).
- Watchdog + panic=10 + hung/softlockup panic (image 14+): sysrq-c panic -> self-reboot ~10 s, panic saved in pstore.
  Real hangs also self-recovered today (16d freeze, PSP-run reset; its cause unknown, see pstore below).
- cpufreq mode=0 logging (14+): MT6359P, vproc1 650 mV / vsram1 750, vproc2 1000/1000 (vsram bug fixed).
- Remote control: tools/acm/rp4-keys.py (uinput keyboard: enter=Start, x=A...), tools/acm/acmshot.py (grim screenshot over
  ACM), launch extra RetroArch via `swaymsg exec`, park kiosk window: `swaymsg "[pid=K] move scratchpad"` then
  `"[pid=K] scratchpad show"` toggles hidden. Soak scripts tools/acm/n64soak.sh, pspsoak.sh (run via systemd-run).
- Gamepad, keys, fan + thermal, charger, SD ro, USB ACM + ECM, uinput.

## Broken / open
- GPU under heavy load (top issue):
  - Legacy page tables (image 13/14): PPSSPP GTA VCS 2x reaches gameplay ~53 fps, then ~8 min in: sched timeouts,
    DATA_INVALID/INSTR_INVALID_ENC/JOB_BUS_FAULT, translation faults; GPU wedges (AS_ACTIVE stuck, resets fail) ->
    hang. 553 MHz cap does not help. Analysis gpu-bringup.md s9.
  - gpu15 L2 slow-clock (37ce05892, l2_slow_pwr=1 default) FREEZES at panfrost probe = cause of the 15g/16 boot loops.
  - AArch64 page tables (gpu15, l2_slow_pwr=0): menu fine, 0 faults, but PPSSPP exits silently in the intro (x2), third
    run -> device reset. The pstore "Panic#1" is NOT from that run: it is the stale image-14 sysrq-c record (already listed
    before any PPSSPP run); reset cause unknown. Hypotheses + A/B plan: gpu-bringup.md s10.
  - pstore: since the 16 loop NO boot's writes (console, pmsg, dmesg) show up in the next boot; old content stays and
    decays (watchdog-pstore.md s7, W19-W24). CAUSE FOUND (s8): LK restores the 16-loop kedump snapshot from expdb over
    0x48090000 on every boot until the expdb header is erased. Fix: mtkclient read + clean expdb (tools/expdb-kedump.py,
    test plan C) and/or image 17p (rp4pro-boot17p, ramoops moved to 0x200000000; not built: disk 3 GiB).
- Touch: pads + 400 kHz clock match stock, chip still NACKs/returns junk; 16 has 100 kHz + retry (untested because of loop).
- Power-off: kernel already powers off (PSCI); comes back because USB present -> LK charger boot, or key held.
  16 has MT6359 PWRHOLD driver + boot reason log; v8 powerkey waits for release. Owner decision pending: "charger-only"
  dark mode on USB power-on (recommended yes).
- Wi-Fi/BT: vendor stack as modules + firmware in 16 initramfs, nothing loaded; test plan wifi-bt.md s10 (scan only).
- Suspend: plan research/suspend.md (TF-A has SYSTEM_SUSPEND; stage 1 s2idle), in 16, untested.
- CPU DVFS: 13b (mode=1) waits for the owner.
- UFS read-only: image 13u (based on 13, no watchdog) untested.

## In flight
- Image 17 BUILT, not flashed (see Images). Next: flash, run watchdog-pstore.md s7 test plan B (pstore persistence,
  busybox only), then gpu-bringup.md s10 T10.1-T10.5 (PSP silent exit A/B) with `usbnet ecmlog` + acmklog.py.

## Boot / netroot recipe
- ACM helpers refuse to touch the port unless USB product is "RP4 Pro mainline console" (the preloader's port prints
  READY; writing into it stalls boot - that is what confused the first 15g run).
- Busybox: `usbnet ecm`; Mac: wait for en9 10.55.0.2, then
  `cd /Volumes/rp4build/rootfs/v8 && python3 -m http.server 8000 --bind 10.55.0.2` (NEVER 0.0.0.0; check no stale server
  holds :8000 with `lsof -iTCP:8000 -sTCP:LISTEN` - a stale v5 server once served the wrong rootfs); then `netroot`.
- Debian login root/rp4pro (acmlogin.py). Kiosk, rp4-audio (DL 8000), watchdog (v7+), pstore save to /root/pstore.

## How to drive it (no hands)
- Fastboot from busybox: `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024 32 0x40002003; echo b >
  /proc/sysrq-trigger`. From Debian: python mmap /dev/mem 0x10007000 +0x24 = 0x40002003, then sysrq b.
  Then `fastboot flash boot_a <img>; fastboot reboot`.
- No console (bad image): mtkclient in PRELOADER mode works without buttons during the ~2 s preloader window each boot:
  `cd dumps/fw167 && rm -f .state && <mtkvenv>/bin/mtk w boot_a <img> --preloader
  ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (mtkvenv:
  /private/tmp/claude-501/-Users-anthony-projects-code-newproject/df1a7158-880d-47ce-9e5f-1fb06eaa37ea/scratchpad/mtkvenv;
  scratchpad may be wiped - reinstall mtkclient if so). After it the device parks in "MT65xx Preloader"; `mtk reset` fails
  -> owner power-cycle (unplug USB, hold power, replug).
- Recovery: BROM (both vol keys + plug) same command. Back to Android: dumps/fw167/magisk_patched-31100_7CY1b.img.

## Images (all /Volumes/rp4build/out-rp4pro/, local branches under /Volumes/rp4build/wt-*)
- 14 (1601184b) = last fully good image: 13 + watchdog/pstore + cpufreq logging. Fallback.
- 13 (0f21afd3), 13u UFS ro (15ef48be), 13b CPU DVFS mode=1 (a7e2914c, owner present).
- 15g (47760a54): 14 + gpu15 -> loops (l2_slow_pwr). Don't use.
- 16 (85e2c724): loops (l2_slow_pwr). 16d/16n/16g/16s bisect images with init v2. 16n = panfrost l2_slow_pwr=0 by default.
- 17 (ed57c67f, rp4pro-boot17 g47f34af16111): 16 + l2_slow_pwr default 0 + panfrost.ptw_uncached + plain-text 64 KiB
  pstore records + ramoops attach log + init v3 (shell first, rp4-pstore-check, `usbnet ecmlog` live kernel log on a 2nd
  ACM port read by tools/acm/acmklog.py). Queue note handoff-integrator.md "Image 17". Fallback 16d/14.
- Rootfs: v8 (c012d227) current = v7 + Wi-Fi/BT tools + powerkey release; v7 watchdog/pstore; v5/v6 older.

## Later
- Permanent rootfs (after UFS), panel 50 Hz, ARMSX2 steering/speed, ROCKNIX userspace + fan control on pwmfan, USB 3.
- Owner priority: all functions at stock first, then push. OC PARKED (GPU top 836 for MT6891; CPU High already 3.0 GHz).
  PS2 later (Vulkan via PanVK v9 or Mali blob + libhybris). ROCKNIX discord following.

## Handoffs
- research/handoff-integrator.md (recipe, variants, queue), handoff-rootfs.md; per-area research/*.md.
- Agents hand off at ~180k tokens.
