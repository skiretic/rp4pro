# STATUS (current state only) - 2026-12-04, end of session 2

## Device now
- boot_a = **boot-rp4pro-21v.img** (8fb27c23; DVFS fix, mode=1, userspace governor). POWERED OFF for the night:
  it auto-booted on the charger after sysrq o, so a setsid'd 80/90 s sysrq-o timer was set and the owner unplugged
  USB. If it is on in the morning, it is sitting in busybox.
- boot_b = STOCK Android boot. Active slot a. expdb header zeroed (backup /Volumes/rp4build/expdb-backup-20261203.bin).
- Known-good fallbacks: 22 (8e7f44b2, option B), 21v (8fb27c23), 21dt (f63960d6), 21a (bdabd86b), 20g (6ff84a2f).
- Rootfs v11 (405cd1c4) in /Volumes/rp4build/rootfs/v11 (+ the 22 / 22u modules tarballs; copy 23's in before
  testing 23). The http.server on 8000 (bound to 10.55.0.2) may be gone: check `lsof -iTCP:8000 -sTCP:LISTEN`.

## Ready to flash (all checks PASS, all <= 25 MiB kernel+ramdisk, none run on hardware yet)
| Image | sha256 | What | Modules tarball (/Volumes/rp4build/out-rp4pro/mods/) |
|---|---|---|---|
| **23** | cd5ae8ad | 22 + DVFS fix, mode=1, schedutil default, MT6360 LED node removed | rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz |
| 23u | c35cad54 | 23 + USB host (22u's five USB-C commits) | rp4pro-mods-7.3.4-rp4pro-ge8d071250667.tar.gz |
| **23s** | 1bd5e2ff | 23 + init v7 SD boot (use this, not 22s, for the SD test) | 23's tarball (same release g585117b2665c) |
| 23z | d53189b6 | 23 + 4 sleep21 commits (s2idle cpuidle, wdt sleep_guard, broadcast timer) | rp4pro-mods-7.3.4-rp4pro-gb3e160facab8.tar.gz |
| 22s | 3ff8ba41 | 22 + init v7 SD boot (no DVFS fix; superseded by 23s) | 22's tarball (release g10ac23bdb85b) |
Kernel branches (local only, never push): rp4pro-boot23 (wt-boot23), rp4pro-boot23u (wt-boot23u), rp4pro-boot23z
(wt-boot23z). 23s has no branch (marker set in .config, like 22s). Test steps: research/handoff-integrator.md
"Images 23s / 23z". 23z note: busybox has no rtcwake; use `echo +20 > /sys/class/rtc/rtc0/wakealarm; echo freeze >
/sys/power/state`. If timers misbehave on 23z, drop 0faa334b0 (broadcast timer).

## Solved
- **Image 21 boot loop = LK size limit (FINDINGS M18):** kernel_size + ramdisk_size > 26 MiB -> LK assert. Keep <= 25
  MiB; tiny ramdisk via pack16.sh in the OrbStack VM. After an LK panic, only a stock Android boot clears LK's
  abnormal-boot flag. Recovery: `mtk w boot_a dumps/fw167-adb/boot_a.img` during the loop, owner holds power,
  Android up, `adb reboot bootloader`, `fastboot flash boot_a <img>; fastboot reboot`.
- **Option B packing (22):** minimal embedded cpio + modules/firmware tarball (SD /rp4pro/ first, then http).
- **CPU DVFS works (21v):** fix a20b8aad7 (find_index_l). LL 2000, L/B 2600 MHz, firmware follows, rails <= 1050 mV.
- **schedutil works too (agent, from 21v dmesg):** it drove all clusters to top; the "minimum for 30 s" was the
  cft helper's own 80 C guard (8 threads pass 82 C in ~1 s; kernel trips 82/90/96 C, critical 110 C). Helper fixed
  (logs guard trips, pinning, per-second samples). FINDINGS P9 confirmed, P11-P13; cpufreq-fan.md s8.
- Hardware verified: sticks, battery %, vibration, headphone jack, GPU, audio, 5 GHz Wi-Fi. No LED exists.

## Open
- Flashing needs one power-button hold (RGU fastboot flag ignored). mtkclient "unpack requires a buffer of 12 bytes":
  retry once.
- The handheld powers on by itself when USB power is attached after a poweroff.
- Display underflow storm once after a stock-Android recovery warm boot; a cold boot cleared it.
- Untested: USB host (23u), SD boot (22s), deep sleep, mic capture (plan in research/audio-mic.md: DT mic-type,
  UL1 capture FE, ADDA_BE capture, MTKAIF calibration), boot logo fix, PipeWire, video out, rp4-stress (v12).
- SD install unknown: whether the card has 4 GiB of contiguous free space for persist.img (else smaller
  `--persist-size`).

## Next session plan (owner present)
1. **23:** flash, then the test steps in research/cpufreq-fan.md s8 (status, idle, per-cluster load, bench 0,
   guard trip, save to research/captures/run23/), then netroot + a game, `ls /sys/class/leds` shows no indicators.
2. **23s first SD boot:** research/sd-install.md s12 "first device test" (with 23's tarball) (stage-card.sh dry run, then --apply; `touch
   /tmp/hold` on the first boot; persistence and rescue checks).
3. **23u** with a USB device (research/usb-host-dp.md s6); Wi-Fi + SSH since the port is shared.
4. **23z** deep sleep (research/suspend.md s8.3). External display when the owner has cables out.

## Boot / netroot recipe
- ACM helpers refuse unless the USB product is "RP4 Pro mainline console". `tools/acm/acm2.py '<cmd>' <secs>`.
- Busybox: `usbnet ecmlog`; Mac: wait for en9 10.55.0.2, `python3 -m http.server 8000 --bind 10.55.0.2` in the
  rootfs dir (never 0.0.0.0), `python3 tools/acm/acmklog.py research/captures/runNN/klog.txt`; then `rp4-modules`
  and `netroot`; `tools/acm/acmlogin.py '<cmd>'` (root/rp4pro).
- Flash: `mtk w boot_a <img> --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (venv
  /Volumes/rp4build/mtkvenv) in the background, then `sync; echo b > /proc/sysrq-trigger`; owner holds power 10-15 s.
- Power off for real: set a setsid'd sysrq-o timer, then unplug USB.
- Wi-Fi: wpa_cli each boot (passphrase typed only into device RAM). SSH key ~/.ssh/rp4pro_ed25519.
- CPU helper: `python3 tools/acm/acmpush.py tools/acm/rp4-cpufreq-test /tmp/cft`; `sh /tmp/cft
  status|guard|unguard|bench N|set P KHZ|down|load N S [CPUS]|save`.

## Other images (/Volumes/rp4build/out-rp4pro)
- 21v 8fb27c23, 22 8e7f44b2, 22u c0894547, 21dt f63960d6, 21t ac7a7ca4, 21a bdabd86b, 21h 552d3d9d, 20g 6ff84a2f.
  Over the size limit, never flash: 21, 21n, 21b, 21c, 21d, 21e, 21g. Details: research/handoff-integrator.md.

## ROCKNIX
- First full `make MT6893` on lolbook DONE (12-04 morning, bd8e723; research/rocknix.md s4.6). PROVISIONAL kernel
  (rp4pro-rocknix21 = boot21 + fan single-zone; tarball build, no CPU fix of 23): do not flash. Outputs in
  /Volumes/rp4build/rocknix-mt6893-out/ (img.gz cfd64ba0, boot_a d829290f, KERNEL, SYSTEM) and lolbook
  ~/rp4build/out. Lima VM "rocknix" stopped, build state kept.
- Rebuilt on the 23 kernel (12-04, research/rocknix.md s4.6a): rp4pro-rocknix23 da010b95d = boot23 + fan single-zone.
  Outputs /Volumes/rp4build/rocknix-mt6893-out-23/ (img.gz 3a953b51, boot_a ada5beaf, KERNEL 9733ed2f, SYSTEM
  1fb8f3ea). boot_a kernel+ramdisk 19.01 MiB (< 25 MiB). Not booted; flashing needs the owner's go. VM stopped.
  NEVER write the ROCKNIX img.gz to the owner's SD card (it holds 105 GB of ROMs + Android tree); a ROCKNIX install
  must use the files-on-exFAT scheme (research/sd-install.md, ROCKNIX alignment) or a separate card.
  Rebuild notes: run with AUTOREMOVE=no (box86), `scripts/clean linux` after a kernel tarball change, `sudo swapon
  /swapfile` after each VM start.
- Follow-ups: voltage battery daemon still on, SM8250-copied emulator configs untested, no git hash in uname.

## Disk
- /Volumes/rp4build + /Volumes/external2 share one 954 GB drive (external2 holds ~670 GB of other projects).
  12-04: deleted the old S922X rocknix test dir, 18 old obj-* trees (14..19h, misc20, ufs20, 21, 21b-21h, 21n) and
  the compile output of out-dma/touch/gpu/sleep21/audio (logs, out-gpu/artifacts, board.dts kept): 91 GB free.
  Kept obj-: 20g 21a 21v 22 22s 22u 23 23u. All boot images kept (1.1 GB total). Delete superseded obj-* as we go.

## Later
- Kernel fork (owner go), ROCKNIX userspace + fan profiles, ARMSX2/PS2, OC (parked), panel 50 Hz, USB 3, newer
  RetroArch (Debian ships 1.20.0), PipeWire.
- Owner priority: all functions at stock first, then push. Flash ready images rather than wait on compiles.
