# STATUS (current state only) - 2026-12-04, session 3 (evening)

## Device now
- boot_a = **boot-rp4pro-24.img** (46bcc167; 23u3 + display driver fix (the glitch fix) + CPU capacities from the stock
  DT; release 7.3.4-rp4pro-g2903472bacbf, init v6 = netroot, no SD boot), flashed 12-04 21:38. Running netroot
  Debian, Wi-Fi up (DHCP address: read it with `ip -4 addr show wlan0` on the console; config copied on the device from the card's persist.img), CPU floors set by hand
  (1350000/1335000/1370000, gone after a reboot). boot_b = STOCK Android. Active slot a. Fallbacks: 23f 32470d91
  (23u2 + glitch fix, verified), 23u2 cafe73bb (has the glitch).
- Slot card = the owner's ROM card (label RP4SD, exFAT, WIPED and restaged 12-04 with the owner's go): /rp4pro/ =
  rootfs-v11.squashfs + 23's modules tarball + persist.img (4 GiB, contiguous) + boot.conf + bootstate.bin; /Roms = the
  200-file sample (8.9 GB). Wi-Fi config saved in
  the card's persistent /etc/wpa_supplicant (SD-boot system; passphrase never in the repo).
- Spare card = a second 128 GB microSD in the owner's USB-C reader: **ROCKNIX-MT6893 image written and verified**
  (3aba6d06), debug console hook enabled (/post-flash.sh). Not booted yet. Both cards are the same size and model:
  tell them apart by transport (slot = mmcblk0, reader = sda) or label (RP4SD vs ROCKNIX/STORAGE).
- expdb: stale kedump header still armed (every reboot ends in LK "full pmic reset", pstore gets bit errors; Z10).
  Cleaning it is a device write: owner go. Dump of 12-04: /Volumes/rp4build/expdb-23z-sleep1.bin (+ .txt, not in git).
- Fallbacks (all in /Volumes/rp4build/out-rp4pro): 23s 1bd5e2ff (SD boot, the daily image), 23 cd5ae8ad, 22 8e7f44b2,
  21v 8fb27c23. DO NOT FLASH: 23u c35cad54, 22u, 19h (i2c5 never probes, U1/U2); 21, 21n, 21b-21g (size limit).
- Served dir /Volumes/rp4build/rootfs/v11: rootfs v11 + tarballs for 22, 23, 23u, 23u2, 23u3, 23z, 23z2. http.server
  on 10.55.0.2:8000 was running at 19:30 (check `lsof -iTCP:8000 -sTCP:LISTEN`).

## Tested on hardware 12-04 (session 3)
- **23 (cd5ae8ad): PASS** cpufreq (LL 2000, L/B 2600 MHz, bench 5.76 s), N64 demo, no LED nodes (P14).
- **23s (1bd5e2ff): PASS** SD boot, persistence, Wi-Fi, auto boot, VOL-/VOL+/hold rescue (SD1-SD4).
- **23u (c35cad54): FAIL** i2c5 defers forever (vbus-supply name collision, U1/U2). **23u2 (cafe73bb): i2c5 fixed**
  (U3); USB host works only after unmasking the TCPC power-status alert by hand (U4/U5: reader enumerated, 2.1 GB
  written + read back through the port); after a host session the gadget does not come back (U8).
- **UFS (internal storage) read-only stage 1: PASS** on 23u2 (UFS1/UFS2: 3 LUs, GPT, 12 of 12 hashes).
- **23z (d53189b6): FAIL** first SPM s2idle never woke; the vendor TF-A stops TOPRGU on SPM entry, mainline never
  did the MCUPM handshake (Z1-Z12, research/suspend.md s9).
- **Glitch (memory-content fault, P15-P23 + glitch1 captures): reproduces on demand.** Under the ssh -> SD copy load on
  23u2: 22 of 600 logins fail ("incorrect signature", all in the verify step); glitchprobe: 22 events in about 8 min
  (sig-fail, evp-fail, ctx-bad; all transient), 20 on cpu2 and 2 on cpu5, none on the other six CPUs (all hardware
  IRQs and NET_RX are on cpu0, which had none). T1/T2/T4 running (which load part, fixed OPPs, THP off).

## Tested on hardware 12-04 night (session 4)
- Glitch: root cause + fix verified (FINDINGS P30-P33, research/cpu-glitch.md s7). Control image 22 fails too; fpcheck
  shows v31 zeroed at 60 Hz; 23f: 0 events on two boots, 3600 logins 0 failures.
- Image 24: capacities live (174/876/1024); fpcheck 0 events; USB-C host: attach without manual mask, read 300 MiB,
  detach, gadget back to the Mac all PASS (U15, U16). FAIL: second host session in one boot, xHCI HC dies 13 s after
  the first unplug (U17) -> FIXED by image 25 (832198a4, U18-U20): 9 reader sessions in one boot, 0 controller errors.
- Image 25 = boot_a now (flashed 22:24). Also on that boot: clean 'systemctl reboot' out of the desktop -> panel fine
  (P34 data point); second read-only internal-storage pass PASS (12 hashes: 11 equal to UFS2, boot_a = image 25).
- Emulation drops: schedutil lets the big clusters idle at their lowest OPPs; stock-like floors fix most of it (P35, P36).
  Default from rootfs v12 on (7e716775, not booted yet; `netroot http://10.55.0.2:8000/rootfs-v12.squashfs`): rp4-perf
  mode normal (1350/1335/1370 MHz, GPU 492) + fan steps 65/73/80 C; `rp4-perf performance` for PS2 (GT4 mostly full
  speed, die 73-81 C, fan loud).
- Blank-panel storm (P34): follows a sysrq-b out of the running Debian desktop; reboots from the busybox stage are fine.

## Built, checked, NOT yet run on hardware
| Image | sha256 | What | Modules tarball (out-rp4pro/mods/) | Test |
|---|---|---|---|---|
| **23u3** | 82ec942d | 23u2 + TCPC ALERT_MASK 0x007f + mtu3 keeps the gadget pullup request | rp4pro-mods-7.3.4-rp4pro-g27f391f8a060.tar.gz | research/usb-host-dp.md s8.5 |
| **23z2** | c918de66 | 23z + two default-off test aids (cpuidle_psci.s2idle_trace, timer_mediatek.s2idle_wake_ms) | rp4pro-mods-7.3.4-rp4pro-g65266e09c5cc.tar.gz | research/suspend.md s9.5 (ladder R1a..S4; steps 0-S2 also run on 23z) |
| **23v** | 2be8a7e3 | 23u2 + run-time voltage-margin diagnostic (debugfs mtk-mcupm-cpufreq/vmargin; off = stock table) | rp4pro-mods-7.3.4-rp4pro-gef8c92ad3486.tar.gz | research/cpu-glitch.md s6, tools/stress/t6v.sh |
| ROCKNIX boot_a | ada5beaf | ROCKNIX-MT6893 on the plain 23 kernel (no USB host fixes), 19.01 MiB | in SYSTEM | research/rocknix.md s4.5 |
All four rows above still carry the glitch bug (need e2c3a5ba4). Kernel branches (local only, never push):
rp4pro-boot23, 23u, 23u2, 23u3, 23v, 23f, 24 (wt-boot23u on 24, or on 25 once the USB agent has built; obj-23u holds
the last one built there),
23z, 23z2 (wt-boot23z; obj-23z now holds 23z2). All images <= 25 MiB kernel+ramdisk.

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
- **Compute/crypto glitch (ssh 'incorrect signature', OpenSSL errors; FINDINGS P32/P33, cpu-glitch.md s7):** the
  display driver file mtk_drm_crtc.c was built with SIMD allowed and zeroed v31 of user tasks at 60 Hz. Fixed by
  e2c3a5ba4 (image 23f): fpcheck 0 events on two boots, 3600 logins 0 failures. Detector: tools/stress/fpcheck.c.
- Hardware verified: sticks, battery %, vibration, headphone jack, GPU, audio, 5 GHz Wi-Fi. No LED exists.

## Open
- Flashing needs one power-button hold after an mtkclient write; with the handheld sitting on the preloader, start
  `mtk w` first and have the owner hold power (resets into the preloader, write starts), then one more hold to boot.
- The handheld powers on by itself when USB power is attached after a poweroff.
- ssh to the handheld failed about 1 % (3-4 % under heavy I/O) on every image before 23f (the glitch, P32): on those, wrap ssh in retries (tools/sd-install/
  push-files.py, write-usb-image.py do); never run a long test inside one ssh session, use nohup on the handheld.
- SD install: persist.img needs one extent; on a used card it fragments (SD1): stage on a fresh format. The
  initramfs /mnt/sd mount stays pinned after netroot (SD3): umount it in busybox before netroot to format.
- Untested: deep sleep beyond the failed run, mic capture (research/audio-mic.md), boot logo, PipeWire, video out,
  UFS writes (stage 2), ROCKNIX boot.
- Emulation stutter (owner 12-04: audio drifts out of sync and the frame rate drops in emulation): suspects are the
  missing capacity-dmips-mhz on every CPU (P22; scheduler treats A55 and A78 as equal; owner: "definitely needs to
  be dealt with") and schedutil ramping where stock pins/floors (P1, P2). Test after the glitch: same game with all
  clusters pinned at top (no flash). Fix = device tree capacity values + governor tuning.
- An unexplained `git push` of this repo to origin (PUBLIC) happened at 19:15:53 on 12-04 (reflog "update by push",
  up to 87c54a7); not run by the main session and not found in any subagent transcript. Ask the owner.

## Next steps (owner: kernel first, then ROCKNIX; subagents = Opus 5.5 high, no more Fable agents)
The ordered plan for the remaining kernel work is PLAN.md (written 12-04 night); the list below is the short form.
1. Glitch SOLVED (P30-P33): fix e2c3a5ba4 (23f) = 0d9a1a139 on rp4pro-boot24. Images WITHOUT it: 22, 23, 23s, 23u2, 23u3,
   23z, 23z2, 23v, ROCKNIX boot_a ada5beaf. Build everything new on rp4pro-boot24 or later. Quick check on any image:
   /Volumes/rp4build/out-rp4pro/glitch/fpcheck -t 60 = 0 events.
1a. USB host second session (U17): image 25 (832198a4, rel ga1a8f38115a8, tarball in rootfs/v11) is ready: flash (owner
   go), run T0-T10 of research/usb-host-dp.md s9.5 with the USB-C reader over Wi-Fi ssh.
1b. CPU floors as the default with the screen on (P36): decide kernel default vs userspace policy (ROCKNIX has its own
   performance modes), then test a GPU floor the same way (owner 12-04: 'probably worth setting a floor on the gpu too', after
   compaction; devfreq min_freq, steps 350..836 MHz; tools/stress/gamesample.sh).
1c. Blank-panel storm (P34): test a clean `reboot` out of Debian vs sysrq-b; if clean is fine, add a display shutdown
   hook or stop using sysrq-b from the desktop.
1d. Rebuild the daily SD-boot image (23s successor) and the sleep image (23z2) on top of rp4pro-boot24.
3. Sleep ladder on 23z/23z2 (owner go for each flash, for the expdb header cleanup and for the MCUPM handshake write).
4. Internal storage: second read-only pass, then a write proof that loses nothing (PLAN.md 3). Owner 12-04 night: no
   wipe of the internal drive, ROCKNIX boots from SD; stage 2 (Linux on userdata) is shelved.
5. ROCKNIX: rebuild its kernel package + image on rp4pro-boot24 or later FIRST (the prepared boot_a ada5beaf has the glitch
   bug; about 45 min), then first boot: owner swaps the slot card for the spare, flash the new ROCKNIX boot_a (owner go).
The Debian test userland is only a kernel test vehicle: do not polish it (owner, 12-04).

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
- /Volumes/rp4build + /Volumes/external2 share one 954 GB drive: 117 GB free at 19:30 on 12-04. obj trees kept: 23,
  23s, 23u (= 23u3), 23z (= 23z2). Keep /Volumes/rp4build/rom-sample (the owner's ROM reload set). Deletable after
  the ROCKNIX first boot: /Volumes/rp4build/rocknix-card/rocknix.img (2.2 GB; the glitch copy load uses it now) and
  /Volumes/rp4build/rocknix-mt6893-out (the provisional 21-kernel build).

## Later
- Kernel fork (owner go), ROCKNIX userspace + fan profiles, ARMSX2/PS2, OC (parked), panel 50 Hz, USB 3, newer
  RetroArch (Debian ships 1.20.0), PipeWire.
- Owner priority: all functions at stock first, then push. Flash ready images rather than wait on compiles.
