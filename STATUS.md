# STATUS (current state only) - 2026-12-05 ~16:45, session 6

Read with: PLAN.md (order of the remaining kernel work), TESTING.md (how we test), RESUME.md (prompt for a new thread).

## Device now
- boot_a = **boot-rp4pro-33.img** (323ad70e; NEW BASE = 31 SVS + U11 + DP alt-mode USB-C side + source PDO dual-role
  flags; release 7.3.4-rp4pro-gc553a8a9010f), busybox stage, cable on the Mac. boot_b = STOCK Android (unrooted). Rooted
  stock boot = dumps/fw167/magisk_patched-31100_7CY1b.img (de495aa9; flash to boot_a for stock captures, su =
  /debug_ramdisk/su).
- Tested images today, newest first: 33 (SVS applied, SGM off, PR_Swap with the PM1562 -> sink + host: D18), 32dp (USB-C side PASS both orientations, D17), 31 (050c26a1, SVS applied, soak
  PASS, cooler: P46), 30 (e8f60180, SGM41513 kept off at boot, fan test PASS), 28w (bb5e0c38, UFS write proof ALL PASS:
  UFS4), 28e (721b2d38, EEM log; raw = stock's), 29i, 29, 28 (43ebbbd4).
- Building: **34dp** = DP TX + SW HPD (first external picture); agent in wt-34dp, told to deliver it on rp4pro-boot33.
- CHARGING: the SGM41513 second charger is switched off at every boot by images 30+ (CHG_CONFIG 0, watchdog off, VREG
  4.208 V); fallback images before 30 leave it as the last OS set it (stock re-enables it at 4.40 V). Stock itself sits
  at 4.375 V at Full on the Mac cable. Dual-charging design: research/dual-charging-design.md.
- Flashing: tools/flash-boot2.sh IMG SHA8 LOG (write + read-back verify). The DA reboot packet (timeout 0 and 3000) left
  the handheld OFF both times; OWNER 12-05: hands-free reboot dropped, the owner powers it up after each flash.
- expdb kedump header CLEANED (12-05, Z13); backup /Volumes/rp4build/expdb-27z-before.bin (8ad253f4).
- Raw stock logs with serials/MACs live OUT of git in /Volumes/rp4build/captures/ (stock-dp, stock-dp-flip, stockref).
- Slot card = the owner's ROM card (label RP4SD, exFAT): /rp4pro/ = rootfs-v11.squashfs + image 23's modules tarball
  + persist.img (4 GiB) + boot.conf + bootstate.bin; /Roms = the 200-file sample plus Roms/PS2/ Gran Turismo 4 Spec II.
  Wi-Fi config saved in the card's persistent /etc/wpa_supplicant (passphrase never in the repo).
- Spare card = a second 128 GB microSD in the owner's USB-C reader: ROCKNIX-MT6893 image (3aba6d06) on the OLD kernel:
  rebuild before its first boot. Tell the cards apart by transport (slot = mmcblk0, reader = usb) or label.
- Internal drive (UFS): Android's data, untouched. OWNER RULING 12-04: do not wipe it; ROCKNIX boots from SD.
- Mac side: http.server on 10.55.0.2:8000 serves /Volumes/rp4build/rootfs/v11 (modules tarballs for every image).
- DO NOT FLASH: 23u c35cad54, 22u, 19h; 21, 21n, 21b-21g. Every image before 23f has the glitch bug (P32).

## Tested on hardware 12-05 afternoon (session 6)
- **Drain** (image 28, state 4, 1 h, cable out): 4.2332 -> 4.2278 V, roughly 0.5-1 %/h (voltage only).
- **SGM41513** (29i, B6): held stock's settings and fast-charged unmanaged toward 4.40 V; hand write CHG_CONFIG 0;
  image 30 does it at every boot (seen: stock had re-enabled it, 30 switched it off).
- **Fan** (29i/30): pwm1 77 at boot; 0/77/128/182 hold idle + load; en=3 silent; emergency trip 255 then back to 77;
  soaks on 30 (10 min) and 31 (30 min): pwm1 never changed by itself. Board NTC tracks slowly (100k pull-up right).
- **SVS** (28e/31, P46): INIT02 raw = stock's applied EEM codes, all 64, 3 boots incl. cold. Image 31 applies them +3
  steps: big cores 1050 -> 931 mV at top OPP; fpcheck 0 in 80+ runs; load avg 73.7 vs 77.2 C, peak 79.3 vs 83.7 C.
- **UFS write proof** (28w, UFS4): ALL PASS.
- **DP** (D16/D17): stock 1080p60 both orientations, SW HPD, crossbar at i2c6 0x50 (GPIO112 enable); 32dp reproduces
  the USB-C side exactly (pin C, Configure, hpd 1, crossbar bytes) but got no PR_Swap; 33 fixes that (D18).
- **Stock reference** (stockref.sh): backlight 0-255 -> disp_pwm 10-bit, linear (x4).

## Tested on hardware 12-05 (session 6)
- **Sleep ladder PASSED on 27z** (Z13-Z21): runtime cpuoff/clusteroff work without the handshake; after the MCUPM
  handshake (TASK_STA 3) runtime mcusysoff and s2idle state 3/4 (SPM suspend) wake by system timer, RTC and power key.
  Not reached: 26M off (SPM 0x638 = 0).
- **Image 28 PASS** (Z22): handshake + deep states as kernel defaults; fpcheck 0; suspend/resume from the Debian
  desktop by power key in state 3 and 4 with display, Wi-Fi, audio, touch, controls back. Wake press also reaches
  userspace (ROCKNIX handler must ignore it).
- **Heat under all-core load** (P44): 82 C trip within 10 s with or without the handshake / deep idle; fix path =
  SVS/EEM per-chip voltage. Idle heat with deep states: CPU zones 0.6-0.8 C lower at full idle (one run).
- **Fan** (P45, research/fan-thermal.md): stock is mode-driven from userspace + board NTC "smart"; ours flapped on die
  trips. Image 29 = stock-like kernel side.

## Tested on hardware 12-04 night (session 4)
- **Glitch: root cause + fix verified** (P30-P33, research/cpu-glitch.md s7): display driver file built with SIMD
  allowed zeroed v31 of user tasks at 60 Hz. 23f / 24 / 25: fpcheck 0 events; 3600 logins 0 failures on 23f.
- **Image 24 (46bcc167): PASS** capacities (cpu_capacity 174 / 876 / 1024), USB-C host attach, read, detach, gadget
  back (U15, U16). FAIL: second host session, xHCI dies after the first unplug (U17).
- **Image 25 (832198a4): PASS** all of 24 plus U17 fixed (U18-U20): 9 reader sessions in one boot, unplug during a
  read, software role switch, quick replugs, Mac gadget back, 0 controller errors. T10 (A/B switch) not run.
- **Internal storage, second read-only pass: PASS** on 25 (12 hashes: 11 equal to the first pass, boot_a = image 25).
- **Blank-panel storm (P34):** follows a sysrq-b out of the running Debian desktop; a clean `systemctl reboot` out of
  the desktop came up fine once (the 25 flash). Count not finished (PLAN.md 1).
- **Emulation speed:** the drops came from clocks idling too low under schedutil (P35, P36). Stock Normal minimums
  (1350/1335/1370 MHz + GPU 492) fix PSP and N64 (owner: "much better", "much more stable"). PS2 (GT4 Spec II,
  ARMSX2 core) needs stock Performance minimums (1725/2507/2600 + GPU 675): "mostly full speed".
- **Heat and fan:** at Performance clocks the die reads 73-81 C; with the fan held back it reaches 82-85 C and the
  82 C passive trip cuts the clocks (captures/run25/31, 32). The kernel's fan steps (50/60/70 C) are too eager; 65/73/80
  is the owner's current choice. Idle cores never power down on this kernel (cpuidle: only WFI used): a likely heat
  source, tied to the sleep work.
- **rp4-perf** (tools/rootfs-overlay): modes normal / performance / high / off + fan steps, default normal; all modes
  tested live. Rootfs v12 (7e716775) carries it with the boot service: booted on 26, applied by itself (PASS).
- **Image 26 (d0d3da8d): microphone PASS** (A21): calibration done (phase 1/0/0), mic on AIN0, speech 24 dB over the
  background at PGA 24 dB; raw level is low, use PGA 4 plus about 12 dB software gain. Headset mic and headphone
  playback on 26 not tested. Display storm on all 3 boots (P40).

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

## Built, checked, NOT yet run on hardware
| Image | sha256 | What | Test |
|---|---|---|---|
| **29** | 13c44f7d | 28 + fan: pwm-fan duty = max(user pwm1, cooling floor), 30 % from boot, die trips removed, one 90 C emergency trip (hyst 20) per CPU/GPU zone; + board NTC zone "board-thermal" (AUXADC ch0, 100k pull-up assumed); release g71791cde83d8, tarball daddd73c | handoff-integrator.md "Image 29"; reset rp4-perf's trip change (it writes active trips by position) |
| 28w | bb5e0c38 | 28 + ONE compiled-in UFS write window: LUN 2 LBA 206080..208127 = init_boot_a (all zeros); release g8785a3130ba6, tarball bc653e18; script tools/ufs/ufs-wproof.sh (check = read-only, run = writes) | handoff "Image 28w"; owner go given 11:2x for flash + run (announce each); recovery `mtk w init_boot_a dumps/fw167/init_boot_a.bin` |
| 28e | (agent building) | 28 + SVS INIT02 compute-and-log in the MCUPM cpufreq driver (no voltage change) | handoff "Image 28e" |
| 29i | (agent building) | 29 + i2c3 enabled only (no driver at 0x1a) to READ the SGM41513 second charger | handoff "Image 29i" |
| 30 | ON HOLD | charging: a second charger SGM41513 (i2c3 0x1a, /CE GPIO127) does most of stock's charging (CV 4.40 V, switched off near full by stock); unmanaged under mainline, state UNK | research/charging.md; first 29i read |
| 26z, 23z2, 23v | - | superseded, do not flash | - |
| ROCKNIX boot_a | ada5beaf | ROCKNIX-MT6893 on the plain 23 kernel: has the glitch bug: rebuild first | research/rocknix.md s4.5 |
Patch not in any image yet: U11 (rp4pro-u11 9fe59ce76, tcpci_mt6360 re-applies ALERT_MASK after a TCPC reset; not compiled).
Kernel branches (local only, never push): up to 27 in wt-boot23u (obj-23u: 28w agent); 27z, 28, 29 in wt-boot23z
(obj-23z holds 29; controls ctl-27z-*, ctl-28-*); 28e in wt-svs (obj-svs); rp4pro-u11 in wt-u11; rp4pro-mic in wt-mic.
All images <= 25 MiB kernel+ramdisk.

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
- Untested: 26M-off deep sleep, headset mic, boot logo, PipeWire, video out over USB-C, internal storage writes,
  ROCKNIX boot. Charging runs at MT6360 hardware defaults (500/500 mA, M15) until image 30. No fuel gauge (only % + V).
- Fan: flaps on 28 and earlier (die trips 50/60/70); image 29 replaces them (P45). PS2 runs hot (P44).
- The SD-boot system on the card is still rootfs v11 + image 23's modules (image 23s): rebuild on the current kernel.
- An unexplained `git push` of this repo to origin (PUBLIC) happened at 19:15:53 on 12-04 (reflog "update by push",
  up to 87c54a7); not run by the main session and not found in any subagent transcript. Ask the owner.

## Next steps (owner: kernel first, then ROCKNIX; subagents = Opus 5.5 medium, no Fable agents; wall time is scarce: keep device + agents busy)
PLAN.md is the ordered plan; short form:
1. Drain test result (1 h state 4); read-only charger checks (pinctrl GPIO127/GPIO5, MT6360 regs, V for 10 min after
   'Full' with the cable in); flash + test 29 (fan, board sensor); then 28w flash + write-proof run (owner go given).
2. 29i (read the SGM41513), then charging per research/charging.md; 28e SVS log (raw results stable over boots incl.
   cold), then SVS apply image. Fold U11 into the next USB-touching image.
3. Video out (owner: do it): research/dp-altmode.md staged plan; next S1a = DR swap with the PM1562 on 28 (no build),
   S0 needs rooted stock (owner to say if boot_b is rooted). 4 images to a first picture.
4. Sleep leftovers: state 4 as default or around suspend (decision), 26M off = stretch.
5. Final re-check pass; ROCKNIX rebuild (floors + fan modes in userspace, power key = suspend ignoring the wake
   press), first boot from the spare card.
Floors stay userspace-only (owner 12-05). The Debian test userland is only a kernel test vehicle.

## Boot / netroot recipe
- ACM helpers refuse unless the USB product is "RP4 Pro mainline console". `tools/acm/acm2.py '<cmd>' <secs>`.
- Busybox: `usbnet ecmlog` (the console re-enumerates; wait until TWO /dev/cu.usbmodem* ports exist before starting
  acmklog.py, or it takes the only console port and swallows all output), Mac: en9 gets 10.55.0.2, http.server as above
  (never bind 0.0.0.0), `python3 tools/acm/acmklog.py research/captures/runNN/klog.txt`; then `rp4-modules`, then
  `netroot` (rootfs v11) or `netroot http://10.55.0.2:8000/rootfs-v12.squashfs` (v12). `tools/acm/acmlogin.py '<cmd>'`
  (root/rp4pro). Optional before netroot: `rp4-ufs-ro` + the 12 hashes (TESTING.md 5).
- Flash: `mtk w boot_a <img> --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (venv
  /Volumes/rp4build/mtkvenv; the preloader file is gone from ~/Downloads, which is fine in preloader mode but a BROM
  recovery would need it) in the background from the scratch dir, then reboot the handheld (`systemctl reboot` from
  Debian, sysrq-b from busybox); the write starts as it passes the preloader; owner holds power 10-15 s to boot.
- Power off for real: set a setsid'd sysrq-o timer, then unplug USB.
- Wi-Fi on netroot Debian (nothing is typed or read out): `mount -o loop,ro,noload /mnt/sd/rp4pro/persist.img /mnt/p`,
  `install -m 600 /mnt/p/rp4debian/overlay/etc/wpa_supplicant/upper/wpa_supplicant-wlan0.conf /etc/wpa_supplicant/`,
  `umount /mnt/p; systemctl restart wpa_supplicant@wlan0`. Then compare `ssh-keygen -lf
  /etc/ssh/ssh_host_ed25519_key.pub` (console) with `ssh-keyscan` before trusting the host key. Key ~/.ssh/rp4pro_ed25519.
- USB-C tests: `modprobe mt6360_charger; modprobe tcpci_mt6360` (nothing autoloads), helpers in usb-host-dp.md s9.5.
- Clocks and fan: `rp4-perf status|normal|performance|high|off` (in rootfs v12; on v11 copy
  tools/rootfs-overlay/usr/local/sbin/rp4-perf and etc/rp4pro/perf.conf over ssh).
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
- /Volumes/rp4build + /Volumes/external2 share one 954 GB drive: 153 GB free at 11:15 on 12-05. obj trees: 23, 23s, 23u (28w agent), 23z (= 29), svs (28e agent), obj-mic (3.2 GB, deletable once 26 has passed). Keep /Volumes/rp4build/rom-sample (the owner's ROM reload set). Deletable after
  the ROCKNIX first boot: /Volumes/rp4build/rocknix-card/rocknix.img (2.2 GB; the glitch copy load uses it now) and
  /Volumes/rp4build/rocknix-mt6893-out (the provisional 21-kernel build).

## Later
- Kernel fork (owner go), ROCKNIX userspace + fan profiles, ARMSX2/PS2, OC (parked), panel 50 Hz, USB 3, newer
  RetroArch (Debian ships 1.20.0), PipeWire.
- Owner priority: all functions at stock first, then push. Flash ready images rather than wait on compiles.
