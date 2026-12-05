# Log - actions taken on the device and files

Newest last. Record anything that changes device state.

## 2026-12-02
- Inspected stock image `~/Downloads/RP4Pro_2024-06-28` (read-only).
- Installed adb/fastboot, dtc, jadx, libusb via Homebrew; mtkclient in scratchpad venv.
- Read device props over adb (stock, locked, firmware V1.0.0.167).
- `adb reboot bootloader`; `fastboot flashing unlock` x2 -> cancelled (Volume Down pressed).
- `fastboot flashing unlock` x3 -> confirmed -> **bootloader unlocked** (`lks = 0`).
- `fastboot reboot` -> device wiped userdata, booted stock Android 13 (orange state).
  User data loss accepted by owner (device unused).
- Re-enabled USB debugging.
- Pulled 6 Retroid APKs -> `pulled/apk/`; `/vendor/bin/getgameserver` -> `pulled/vendor/`.
- No writes to any partition besides the unlock itself.
- Moved working files from session scratchpad to `/Volumes/external2/rp4pro`.
- Evaluated github.com/morluto/rea (cloned to scratchpad, read only; not installed).
- Confirmed Ghidra 12.2 (Homebrew) + JDK 21 present.
- Restructured NOTES.md: finding IDs + tags (OBS/DER/INF/UNK/EXT) + sources.
- Added CLAUDE.md (session rules: ledger as you go, ask before device writes, no remote).
- Wrote Claude memory entries (project pointer, ledger preference, line-up-front).
- Adopted Rage 128 bookkeeping layout: NOTES.md -> FINDINGS.md, new STATUS.md,
  CLAUDE.md rewritten (lane split, 6-line chat ceiling, ASCII only).
- Created PRIVATE repos skiretic/rp4pro and skiretic/rp4pro-memory.
- Memory moved to ~/.claude/projects/-Volumes-external2-rp4pro/memory (git, hooks/ copied
  from rage128-memory); pushed. CLAUDE.md: push targets + hook install line.
- Ran install-claude-hooks.sh for /Volumes/external2/rp4pro: 4 hooks + push permission,
  all checks passed (.claude/settings.local.json, gitignored). Active next session.
- mtkclient (read-only) dumps -> dumps/fw167/. BROM reports "Device is unprotected".
  DRAM setup needs --preloader (used 2024 image preloader_ufs.img; read only, not flashed).
  Sessions reset after ~130-180 MB read regardless of buttons held (timer/watchdog INF).
  Saved OK: misc, para, expdb, gpt, gpt_backup, nvram, nvdata, nvcfg, proinfo,
  protect1, protect2. Partial: seccfg (2031616 of 8 MB, discard). Failed: frp, lk_a.
- Removed stale mtkclient .state (it made a run attach to a dead session). Lesson:
  rm dumps/fw167/.state before every mtk run.
- mtkclient sessions 2026-12-02: saved init_boot_a (all zeros), vbmeta_a (AVB0),
  boot_a (64 MB, kernel "#1 SMP PREEMPT Mon Sep 1 14:31:59 HKT 2025" = running kernel,
  sha256 dbe6b63cf4c06382...). Failed/discarded: vbmeta_system_a, vbmeta_vendor_a,
  seccfg, frp, lk_a.
- Installed Magisk v31.1 (official GitHub, apk sha256 89cefac0a318afa3...). Patched boot_a ->
  dumps/fw167/magisk_patched-31100_7CY1b.img (kernel unchanged, ramdisk 15306441->15478427).
  fastboot flash boot_a <patched> (slot a), rebooted. Restore: fastboot flash boot_a dumps/fw167/boot_a.bin
- Rooted via Magisk (Superuser: Shell granted; use /debug_ramdisk/su, /vendor/bin/su is the
  vendor's and denies).
- adb root dump -> dumps/fw167-adb/: 61 entries (all sdc partitions except userdata, plus
  UFS boot LUs sda/sdb = real preloader), 7.4 GB, sha256 device==local for all (fail=0).
  NOTE: boot_a there is the Magisk-patched one; original = dumps/fw167/boot_a.bin.
  Cross-check vs mtkclient: nvram/proinfo/vbmeta_a/para identical; nvdata/nvcfg/protect1/2/
  misc/expdb differ (runtime-written; expected).
- Installed OrbStack (Homebrew cask, free personal tier). Linux machine `debian`
  (Debian 13 trixie, arm64, 11 cores, 7 GB, 47 GB disk). Installed kernel build deps:
  build-essential bc bison flex libssl-dev libelf-dev libncurses-dev cpio kmod git
  device-tree-compiler python3 lz4 zstd mkbootimg android-sdk-libsparse-utils ccache.
  Kernel builds go on the VM's own disk (case-sensitive), not external2.
- Added APFS volume `rp4build` (Case-sensitive APFS) to external2's container (disk7s2,
  shares free space). Mounted /Volumes/rp4build, visible in the OrbStack VM at the same
  path. Kernel trees/builds live there. Remove: diskutil apfs deleteVolume disk7s2.
- Device snapshot (read-only, agent) -> device-snapshot/: live merged DT, dmesg, buses, uinput holder. Controller = MCU on UART1 (/dev/rscom). Panel nt36672a, touch CST3xx, fan mid_custom.
- Controller RE (agent): protocol recovered -> research/controller-re.md (115200 8N1, A5D35A3D frames).
- Paused com.rp.mapping (SIGSTOP/SIGCONT), captured /dev/rscom 10 s -> research/captures/rscom-10s.bin; protocol confirmed. Test-built MT6891-Mainline chopin (Image.gz 17 MB + dtb) on rp4build: OK.
- Mainline gap analysis (agent) -> research/mainline-gap.md; dtbo_a decompiled -> stock-image/dtbo/. Panel identity conflict logged (H5).
- padtest capture 38 s (padtest-20261202-183504): all buttons, stick ranges, triggers inverted; tool trigger check fixed.
- Panel init extracted (agent, unicorn emulation) -> research/panel-nt36672a.md. Wrote gamepad serdev driver (kernel/retroid-pocket-gamepad.c; also on rp4pro branch of /Volumes/rp4build/mt6891-linux, local only, NOT pushed - origin is public); compiles clean W=1.
- Started first-boot image build (agent).
- Installed tio (Mac). Opened kernel tree in VSCodium. Started perf-modes RE agent. Device left in fastboot for first boot test.
- Perf-modes RE (agent, offline) -> research/perf-modes.md; decompiled SystemUI/pservice/rp3launcher in decompiled/ (gitignored). Logged SD slot (H10-H11), perf modes (P1-P3).
- First-boot image built (agent): /Volumes/rp4build/out-rp4pro/boot-rp4pro.img, kernel branch rp4pro-boot 353d8674d (local only). Header re-checked vs stock boot_a: only sizes/id differ. Docs research/first-boot.md, sources kernel/rp4pro-boot/.
- 19:04 fastboot boot boot-rp4pro.img (RAM only, owner go).
- Run 1 result: device rebooted to stock, nothing on screen (owner). bootreason lk_crash. Captured ramoops (old session only) + expdb -> research/captures/firstboot1/ (expdb .img not in git). Analysis delegated to first-boot agent.
- Read battery sysfs + gauge dmesg (read-only) -> FINDINGS B1-B4.
- Run 1 analysis (agent): LK cmd_boot panics "boot image decapsulate fail" (boot image is NULL) - fastboot boot unsupported by this LK; kernel never ran. Built boot-rp4pro-2.img (fb 0x7e3b0000, cmdline rp4pro=firstboot2). Checked: lk_a != lk_b, dtbo/vbmeta a != b -> prefer flashing boot_a over slot switch.
- 19:10 Run 2: fastboot flash boot_a boot-rp4pro-2.img (sha256 4563aa44...), fastboot reboot (owner go). Restore: fastboot flash boot_a dumps/fw167/magisk_patched-31100_7CY1b.img
- Run 2: mainline kernel BOOTED to busybox init; USB ACM console enumerated; screen shows only logo; ACM shell respawn bug blocks commands (M4-M5). Agent reports in: research/linux-paths.md + stock-kernel-4.19.191.config, battery search.
- Correction: run 2 screen shows fbcon kernel log + busybox prompt (owner photo, screen-run2.jpg); earlier "logo only" was a misread of a mid-message report.
- Image 3 built (agent): getty on ttyGS0, rp4-diag -> pmsg, LK overlay clear; sha256 66fb1935...
- 19:21 mtkclient w boot_a image3 via BROM: USB dropped at 0x800000/0x1129800 -> boot_a PARTIAL (image3 head + image2 tail). Retrying.
- 19:22 Retry OK: mtkclient wrote boot-rp4pro-3.img (0x1129800 bytes) to boot_a. Note: fastboot key combo unknown (Vol-Down+Pwr, Vol-Up+Pwr both just boot); BROM (both vol) works as fallback.
- evtest over ACM (mainline): 14 pad buttons + 6 axes OK; missing L3, R3, Vol+/-, Power.
- 19:28 poweroff -f via ACM shell (owner request).
- Fastboot combos tried again from poweroff (Vol-Down+Pwr etc.): boots Linux. Combo still unknown.
- 19:34 devmem 0x10007024 = 0x40002003 (WDT nonrst2 reboot-mode bootloader=3, from stock live.dts:7907) + reboot -f.
  -> device came up in fastboot (JY202403040104241). Fastboot path from Linux confirmed.
- 19:36 Run 4: fastboot flash boot_a boot-rp4pro-4.img (sha256 1c6f798c...), reboot.
- Run 4 checks: landscape OK; SD pinctrl EINVAL (M10). Image 5 requested from agent.
- Owner: "go all out". Started parallel agents: image 5 (SD fix + USB NCM net + simpledrm + netroot loader), Debian rootfs with RetroArch (squashfs over USB into RAM), framebuffer gamepad demo/mini-game, native DSI panel prep (worktree wt-display), GPU Panfrost prep (worktree wt-gpu). Only main session touches the device.
- Owner decision: internal userdata may be wiped for a permanent Debian rootfs, as long as Android is recoverable (restore: fastboot flash boot_a magisk/stock boot + fastboot erase/format userdata -> Android re-creates it). Plan: netroot RAM test first, then UFS bring-up, then fastboot flash userdata <ext4 sparse>.
- 19:46 Run 5: reboot-bootloader (image 4 helper) -> fastboot flash boot_a boot-rp4pro-5.img (1d442594...), reboot.
- rp4demo built (agent): static fb demo, menu + pad test + VOID DRIFTER mini-game; /Volumes/rp4build/demo/rp4demo sha256 172b83f1...
- 19:50 Run 5 FAILED: stalled early (lines over logo, no USB). Fastboot combo failed; BROM mtkclient wrote boot-rp4pro-4.img back to boot_a (OK).
- Run 5 log (pstore, read from image 4): image 5 booted; SD mounted ro (104G used); simpledrm deferred waiting for /panel (fw_devlink) -> no display; ACM+NCM gadget bound but Mac saw no device. Image 6 requested.
- rp4demo run on image 4 (pushed over ACM, sha verified): works on panel, rotation OK, gamepad incl. analog triggers OK (owner).
- 19:58 Run 6: reboot-bootloader -> fastboot flash boot_a boot-rp4pro-6.img (8704e5e0...), reboot.
- Run 6 OK: display (simpledrm) + SD + ACM (after replug) + ECM network (ping OK).
- 20:05 rootfs built (agent): /Volumes/rp4build/rootfs/rootfs.squashfs 375M sha256 b419f0d7..., rootfs-ext4.simg sha256 a65701b6...; tools/build-rootfs.sh, tools/serve-rootfs.sh, tools/rootfs-overlay/, research/rootfs.md. VM: installed mmdebstrap squashfs-tools android-sdk-libsparse-utils python3-evdev dosfstools. Not on device yet.
- netroot Debian boot OK (375 MB in ~10 s, ~37 MB/s). RetroArch on screen but upside down -> SWAY_TRANSFORM 90 / KMS_ROTATION 1 (live + overlay source).
- 2026-12-02 20:10 GPU agent: kernel branch rp4pro-gpu (worktree /Volumes/rp4build/wt-gpu, 4 commits on rp4pro-boot d14df5bcb; patches kernel/gpu/), stage-1/2 Images in /Volumes/rp4build/out-gpu/artifacts, Mesa 25.0.7+G77 tree /Volumes/rp4build/mesa-out; research/gpu-bringup.md; FINDINGS G2-G15. No device commands.
- Owner: NES game runs in RetroArch (nestopia, software render) on mainline netroot Debian.
- 20:14 Run 7: devmem reboot-to-fastboot from Debian -> flash boot_a boot-rp4pro-7.img (f44151a5...), reboot.
- 20:23 MT6360 (i2c0 0x34) charger: AICR 0x13 0x22->0x72 (500->1500 mA), ICHG 0x17 0x10->0x38 (500->1500 mA), owner go.
- Fanned out more (owner OK): agents for CPU DVFS+fan+thermal (wt-cpufreq), touchscreen CST3xx (wt-touch), audio (wt-audio), Wi-Fi/BT research (wt-wifi). Running: image 8a/8b/8c builder, Debian v2, UFS prep.
- 20:35 rootfs v2 built (agent): squashfs 417M sha256 667d3b8c..., rootfs-ext4.simg sha256 0594fcc0...; +13 libretro cores (tools/build-cores.sh, pinned), /opt/mesa-g77 (disabled), rp4-powerkey, gl threaded, browser /mnt/sd/Roms, BIOS links. Not on device yet.
- 20:40 rootfs v3 built (agent): squashfs sha256 7d11def3..., simg 4f38e44c...; positional pad labels, kiosk quit -> getty (Restart=on-failure). Handoff: research/handoff-rootfs.md. Not on device yet.
- 2026-12-02 20:40 UFS agent: kernel branch rp4pro-ufs (worktree /Volumes/rp4build/wt-ufs, 6f304db82 write guard + 30f88ea35 DT/defconfig on rp4pro-boot a513e7f2e), Image in /Volumes/rp4build/out-ufs; patches + initramfs ro step kernel/ufs/; research/ufs-bringup.md. No device commands.
- 2026-12-02 audio agent: kernel branch rp4pro-audio (worktree /Volumes/rp4build/wt-audio on rp4pro-boot a090e0c44): accdet id table, RP4 machine driver (mt6893-rp4pro.c), audio stage-1 board tree; build /Volumes/rp4build/out-audio; patches kernel/audio/; research/audio.md; tools/aw87390-acf.py. vendor_a extracted from dumps/fw167-adb/super.img to /Volumes/rp4build/audio-vendor/ (not in git). No device commands.
- fastfetch + btop (Debian debs pushed over ACM) running on device tty1.
- 2026-12-02 touch agent: kernel branch rp4pro-touch (worktree /Volumes/rp4build/wt-touch on rp4pro-boot 11f83dfe5): hynitron_cstxxx vdd-supply + invalid-frame ack, cst340 binding, i2c0 touch node + MT6360 LDO2 vtp + pins + defconfig; build /Volumes/rp4build/out-touch exit 0; patches kernel/touch/; research/touch.md (stock hyn_ts protocol RE'd from stock-image/Image = mainline cst3xx). No device commands.
- 21:05 Run 8c: flash boot_a boot-rp4pro-8c.img (85718e54..., GPU stage 2, vbuck1 600 mV / vsram 750 mV), reboot.
- GPU render test: glmark2 score 1853 on Mali-G77 (Panfrost, 350 MHz) offscreen.
- 2026-12-02 cpufreq/fan agent: kernel branch rp4pro-cpufreq (worktree /Volumes/rp4build/wt-cpufreq on rp4pro-boot 11f83dfe5): LVTS hot/critical trips, pwm-fan (GPIO18 + PWM_1 GPIO148) with active trips + gpio-fan fallback dtsi, new mediatek-cpufreq-mcupm driver (read-only unless mode=1); build /Volumes/rp4build/out-cpufreq exit 0; patches kernel/cpufreq/0001-0004; research/cpufreq-fan.md; FINDINGS P4/P5. No device commands.
- 21:17 Run 8a: flash boot_a boot-rp4pro-8a.img (ee565e26..., display stage B, no GPU), reboot.
- Run 8a: boots (8 tux, ACM OK), mediatek-drm binds components, panel adopted, but mtk_dsi_probe loops (mipi_dsi_detach WARN, regulator_put WARNs) and oopses in find_panel_ext; simpledrm gone -> no /dev/dri. Capture research/captures/run8a-dmesg.txt.
- 21:25 8a reboot path hangs (driver shutdown); used devmem flag + sysrq 'b' -> fastboot. Flashed 8c back.
- 2026-12-02 integrator 2: rp4pro-boot 26d903274 = 8c + cpufreq 0001-0003 + 0004 without cooling maps + touch 0001-0003 (+ firstboot9, touch =m); built /Volumes/rp4build/out-rp4pro/boot-rp4pro-9.img sha256 1f4a7f73829454039ce48d116c527fac399a3bfa6a36094400457e0e5e2aabc0 (header check pass); initramfs fan-status/fan-test; research/first-boot.md Run 9 plan; handoff-integrator.md updated. No device commands.
- 21:27 Run 9: flash boot_a boot-rp4pro-9.img (1f4a7f73..., fan/thermal/touch), reboot.
- Run 9 touch: modprobe hynitron_cstxxx -> "cst3xx_bootloader_enter unable to enter bootloader mode"; vtp raised 1.8->2.8 V at boot. Fix delegated.
- Prepare for compaction: STATUS rewritten (device on image 9, image 10 building, touch fix in flight, ready-untested list), ACM helper scripts copied to tools/acm/.
- Touch diag on 9 (after failed probe): 0x1a NACK, but vtp disabled (num_users 0) and GPIO20/21 unclaimed after probe failure -> NACK expected, not conclusive. Fix 0004 (491ab0124: fw-info read first, bootloader fallback) queued into image 10.
- 2026-12-02 integrator 2: rp4pro-boot bd4a4e5a9 = image 9 + display 8a fix (a553a990e 2ca837e51 123de2daf) + combined DRM+GPU tree 938553080 + touch fix 491ab0124; built /Volumes/rp4build/out-rp4pro/boot-rp4pro-10.img sha256 5864d26c9bc77999be75dcbe9cbea4a52fae219049f38d846699d947dd64ba03 (header check pass); Run 10 plan in research/first-boot.md. No device commands.
- Run 10 flashed (5864d26c). Display stage B WORKS: mediatek-drm card1 + panfrost card0 together. sway on card1 with gles2 renders on Mali-G77; RetroArch wayland GL on GPU, correct rotation (owner photo). Fixes needed in rootfs kiosk: card0->card1, pixman->gles2 + /opt/mesa-g77/env.sh; reset retroarch.cfg video_context_driver to "" (was kms). FINDINGS M20.
- Run 10 gameplay: Gran Turismo (PS1, PAL) in RetroArch under GPU sway: locked 50 fps in race (full speed), retroarch ~9-18% CPU, CPU 43 C / GPU 42 C, fan off. No audio (not in image). Kiosk relaunched via new script: "gles2 on /dev/dri/card1". RetroArch network cmd port 55355 works.
- Touch on 10: fix 0004 runs fw-info first; both reads -6 (ENXIO, NACK at 0x1a) -> chip silent: power/reset/pins, not probe order. Agents started: touch NACK root cause, GLES cores (mupen64plus_next/flycast/ppsspp) + rootfs v4, GPU DVFS. Image 11 (audio) building.
- Run 11 (a6c9c80d): boots, panfrost auto rc=0, sound card rp4pro up, amps 2-0058/2-005a bound (fw ok). Speaker test: PCM runs (hw_ptr advances), amps SYSCTRL 0x07, full DAPM path on (DL1->ADDA_DL_CH3->AIF2->DAC_3RD->LOL->LINEOUT L->Spk0/1), but owner hears nothing. Audio debug agent started. Rootfs v4 (GLES cores) built: /Volumes/rp4build/rootfs/v4 734d0b94.
- Rootfs v4 (734d0b94) netbooted on image 11: kiosk "gles2 on /dev/dri/card1" automatically. Mario Kart 64 (mupen64plus_next GLES3, GlideN64, dynarec) 60 fps per owner, retroarch 25% CPU, GPU 43 C, CPU 44 C, fan off, GPU still 350 MHz. acmlogin.py fixed (agetty eats input during terminal probe). GPU DVFS built (cap 836 MHz = stock limit for this MT6891 segment). ARMSX2 GLES core built.
- PSP: Tony Hawk 8 (ppsspp GLES) boots, ~60 fps per owner, GPU 350 MHz.
- PS2 ARMSX2 (GLES 3.1, 350 MHz GPU, no CPU DVFS): GT4 boots into a race, some graphical glitches (default settings), ~10 fps real (RetroArch fps counter shows 60 = frontend rate), retroarch 158% CPU, CPU 47 C, GPU 45 C, fan off. Steering input not working (analog mapping), throttle ok.
- AUDIO WORKS (image 11 + mixer-only HP path, audio-diag.sh hp): speakers are on MT6359 HPL/HPR (agent fix 0004 confirmed). Owner: sine audible; left channel -> left speaker, right -> right speaker. Headset Volume 18 (quietest). Image 11 DT still routes amps from LINEOUT L, so LOL must stay on to power amps until 0004 is in an image.
- v5 on image 11: rp4-audio/volkeys/kiosk active, RetroArch ALSA plughw:rp4pro,0 OK. Headset Volume 18 (quietest) still too loud for owner; ADDA_DL_GAIN 63311 -> 16000 (~-12 dB) = "good, much better". Default should be ADDA_DL_GAIN 16000 + Headset 18; volume keys should step ADDA_DL_GAIN (digital) below the PGA range.
- Run 12 (3d8d6ea9): GPU DVFS 11 OPPs 350-836; simple_ondemand stays at 350 under N64 demo (load < threshold). Pinned min 553 then 836: switches clean, no visible glitch (owner watching), 30 s at 836: GPU 44 C, CPU 45 C, fan off. One "Panfrost Dump: BO has no sgt" at 256 s (before pinning?) + recurring mediatek-drm "swiotlb buffer is full (2 MiB)". Audio via HP routing fix works w/o LOL (owner: sound good); ADDA_DL_GAIN resets to 63311 per stream -> set 8000; Headset 18. uinput present. Touch: 0x1a appears in i2cdetect but driver reads NACK (-6) -> timing after reset (stock ~2 s).
- Prepare for compaction (~23:00): STATUS rewritten (image 12 + v5 state, recipes, overnight plan, MUTED rule), FINDINGS M22-M27. Agents started: display swiotlb/GPU timeout, touch timing + audio gain hold, CPU DVFS stage C (13b, owner-present test only). Device muted (Speakers off, ADDA_DL_GAIN 0) - owner sleeping nearby.
- 2026-12-02 fix13 agent: kernel branch rp4pro-fix13 (worktree /Volumes/rp4build/wt-fix13 on rp4pro-boot 67ebb1be5): touch 094bd82eb (split register read as stock, kernel/touch/0006), audio b519e3d33 + 25858884f (ADDA_DL_GAIN kept across streams, DT default 8000; kernel/audio/0005-0006). Check build /Volumes/rp4build/out-fix13. Overlay: rp4-audio-defaults DL 8000, rp4-volkeys two-stage ladder (v6 pending, not built). Docs: touch.md 10, audio.md 7, handoff-integrator (image 13 note), handoff-rootfs. No device commands.
- Touch diagnostic on image 12 (touch.md 10, no register written): A plain r7 -> `0x1f ff ff ff ff ff ff`; B pointer write `d0 00` -> NACK (ENXIO); C r7 -> `0x3f ff ff ...`; D combined -> NACK. So the chip NACKs every write, not just the repeated START; reads return mostly 0xff (likely not real data). 0006 (split read) is kept (matches stock) but will not fix the probe: the probe dies at the D1 01 write. Next: chip state after reset (sleep/held in reset? INT pin? wrong address for the running firmware?). Open for the next session.
- 2026-12-02 (DMA/GPU-timeout agent, no device commands): M23 analysed. Branch rp4pro-dma (wt-dma) on
  67ebb1be5: 0641c0219 mediatek_v2 PRIME imports 1:1 + scanout-reach check (kernel/display/0008),
  60ea7f209 panfrost timeout diagnostics (kernel/gpu/0007). Build OK in out-dma (rel
  7.3.4-rp4pro-g60ea7f209a70). Docs: display-bringup.md s9, gpu-bringup.md s8, handoff-integrator
  queue note (image 13), tools/dma-gpu-diag.sh (read-only).
- ~23:33 HANG: image 12 + v5, after `systemctl stop rp4-kiosk` (sway + RetroArch gone) then `glmark2-es2-drm -b build:duration=3` (timeout 40) -> printed only "Terminated", then ACM console dead (no echo, no response to ^C), USB gadget still enumerated, ECM down. No dmesg captured. Suspect: glmark2 DRM path (kmsro mediatek on card1 + panfrost) or the GPU timeout path. Device left as is overnight (muted, backlight 0 set before). Owner: long-press power to reset; it boots image 12 -> busybox console.
- 2026-12-03 cpufreq stage C agent: driver rework on kernel branch rp4pro-cpufreq-c (worktree /Volumes/rp4build/wt-cpufreqc, on rp4pro-boot 67ebb1be5): 587979db8 (MT6359P vsram registers fixed, limits, alive ping, slowest-OPP request, CSRAM read-back, mbox1 IRQ, on-OPP check), 717132b20 (dtsi), 44369bc8c (rp4pro_mcupm_dvfs.config, mode=1). kernel/cpufreq/0005-0007, kernel/rp4pro-boot/build13b.sh. Built boot-rp4pro-13b.img (a7e2914c..., checks pass). Docs: cpufreq-fan.md 3-5, FINDINGS P6-P8 + M25 corrected, handoff-integrator queue note. No device commands, nothing pushed.
- 2026-12-02 touch14 agent: image 12 write-NACK analysed (touch.md 11): touch 0005 pinctrl cleared the I2C pad EH (DRV_ADV) of GPIO204/205; stock-pattern RSEL 3 + EH 7. Kernel branch rp4pro-touch14 (worktree /Volumes/rp4build/wt-touch14 on rp4pro-fix13 25858884f): 1fa807463 (kernel/touch/0007, DT only); check build /Volumes/rp4build/out-touch14 exit 0. tools/touch-pad.py (SoC pad read/set/restore, reversible). Queue note in handoff-integrator. No device commands.
- 2026-12-03 wdt agent (no device commands): branch rp4pro-wdt (worktree /Volumes/rp4build/wt-wdt) on 67ebb1be5:
  4956e7126 mtk_wdt programs an LK-started watchdog (clears IRQ/dual mode), 6954cb575 toprgu without bark IRQ
  (as stock), ca7a2abea lockup/hung-task panic + panic=10 + ramoops.ecc=16. Check build out-wdt exit 0
  (7.3.4-rp4pro-gca7a2abead56). Patches kernel/wdt/; research/watchdog-pstore.md; queue notes for image 14
  (handoff-integrator) and the rootfs (systemd RuntimeWatchdogSec, pstore Unlink=no: v5 systemd-pstore erases records).
- 2026-12-03 integrator (no device commands, nothing pushed): image 13 on new local branch rp4pro-boot13 (wt-boot13) = 67ebb1be5 + rp4pro-fix13 (ff) + rp4pro-dma (5c02719d0 13caa21dc) + marker 7befbf307 + touch14 6ec9c790d. build13.sh/pack13.sh -> /Volumes/rp4build/out-rp4pro/boot-rp4pro-13.img sha256 0f21afd3a42966bd36098c6b12e0a08623d35416a6b2b19b8dc6b1d102c68a94 (rel g6ec9c790dae3; config vs 12 = marker + cpio only; dtb adda-dl-gain 0x1f40, i2c0 bias-pull-up 0xcb + 1000 uA; header/dtb section checks pass). Superseded pre-touch14 build boot-rp4pro-13-pre14.img 0075d983c10d0b4b1122cae8275c8f735131328b4b6db2aaefed2159921529d7. patches-run13. Rootfs v6 = v5 + overlay (rp4-audio-defaults, rp4-volkeys) + dma-gpu-diag.sh via tools/rootfs-reoverlay.sh: /Volumes/rp4build/rootfs/v6/rootfs.squashfs 954238cf0c57b23cdf0fc1f1fa1a7d12ada1131f9c5dc2cadf8b21a760cac813. Image 13u (rp4pro-boot13u, UFS read-only as modules, not autoloaded): boot-rp4pro-13u.img 15ef48be5e3814f188f70c973902e63e9711d0113ce1db91d5a00ab3eac9b1cb (rel g46ceccf9bbc0), patches-run13u. Wi-Fi left out (vendor stack is bool/built-in only).
- 2026-12-03: after owner power-cycle, image 12 busybox up. pstore console-ramoops-0 (54 KB) saved to research/captures/hang-2333/ but it only covers a boot ending at 15.8 s (USB re-pulse), not the 23:33 hang (v5 systemd-pstore likely ate earlier records). Owner OK'd flashing/testing another image unattended.
- Image 13 flashed unattended (owner OK), boots firstboot13 g6ec9c790dae3. Touch: modprobe -> "cst3xx_firmware_info ic mismatch, chkcode 4294967047 (0xFFFFFF07)" -> -19 -> bootloader enter fails -6. So the D1 01 write now ACKs and a read happens (progress vs 12: write NACKed there), but data is junk. After the failed probe, raw i2ctransfer is erratic: r7 gives ff.. / NACK / 00.., pointer writes mostly NACK, one r8 = 7f ff... Suggests reset held after probe failure or still-marginal bus (try clock-frequency 100000, check reset GPIO state after probe fail, check SCL rate in clk_summary).
- NOTE: the 10:xx image-13 tests ran Debian v5, not v6 (a leftover v5 http server from 2026-12-02 still held 10.55.0.2:8000; the v6 server failed with EADDRINUSE). ADDA 8000 came from the image-13 DT default. Killed the old server.
- Image 13 + v5 remote tests (uinput keyboard tools/acm/rp4-keys.py + grim tools/acm/acmshot.py, second RetroArch via swaymsg exec, kiosk window parked in scratchpad):
  - Mario Kart 64 attract race 59.9 fps, 0 swiotlb, no GPU errors, GPU 350 MHz, 46 C.
  - GTA VCS (PPSSPP, 960x544 asked) intro 59.9, in-game 53 fps with block corruption lower-left. GPU at 836. ~493 s: panfrost sched timeouts + DATA_INVALID_FAULT / INSTR_INVALID_ENC / JOB_BUS_FAULT + unhandled page faults in AS0/AS1, continued after capping to 553 AND after killing PPSSPP (43 faults/10 s idle) -> GPU state wedged. Logs: research/captures/run13/panfrost-fault-*.txt. Clean reboot worked.
  - Rerun with max_freq 553 from boot: in-game after key presses, then grim + console hung (device unresponsive, ~11:xx). Image 13 has no watchdog -> owner power-cycle needed. So not (only) the 836 OPP: GPU faults under PPSSPP load at 553 too (unconfirmed: no log of the second hang yet; pstore on next boot).
  - swiotlb fix confirmed (0 "buffer is full"; one "PRIME import refused" info line as designed).
- Owner power-cycled after hang 2. pstore (ecc=0) shows 560-841 s an endless loop of panfrost 'AS_ACTIVE bit stuck' + 'gpu soft reset timed out, attempting hard reset' (553 cap did not help). Saved research/captures/run13/hang2-*. Sent to GPU agent. Next: flash image 14 + v7.
- Image 14 + v7: watchdog active (systemd RuntimeWatchdog 30s), hung_task/softlockup panic=1, rp4-pstore-save enabled, ADDA 8000. cpufreq mode=0 log: MT6359P, vproc1 650 mV/vsram1 750, vproc2 1000/1000 (vsram fix confirmed). Panic test (sysrq c) at 11:05: rebooted on its own, ACM back in ~10 s, dmesg-ramoops-0 'Kernel panic - not syncing: sysrq triggered crash'. Self-recovery OK.
- 2026-12-03 touch15 agent (no device commands, nothing pushed): image 13 touch result analysed (touch.md 12). Branch rp4pro-touch15 (wt-touch15) on rp4pro-boot14: ab33926c5 fw-info 3 tries + raw chkcode bytes + reset after failed handshake (kernel/touch/0008), 5859c4af7 i2c0 100 kHz (0009); check build out-touch15 exit 0. tools/touch-i2c.py (driverless stock-sequence bus test). Queue note in handoff-integrator.
- Touch diag (touch.md 12.1) on image 14, driver loaded but unbound (probe failed at boot): pads applied (rsel 3/3, eh 7/7, pu 1, di 1), i2c_sel 124.8 MHz (= stock source, SCL ~390 kHz), GPIO20 reset out high, GPIO21 int in high, vtp 2.8 V on. `info 3` (reset + stock sequence): D1 01 write NACK (E6) in all 3 rounds, pointer writes NACK, one d204 read 00 00 00 00. `plain 3`: 00 00 00 00. So after a clean reset the chip now NACKs even D1 01 (image 13 boot probe: write went through once). Bus rate/pads match stock -> next: image 15 with i2c0 100 kHz (touch/0009) + retry patch (0008).
- N64 soak 30 min (image 14 + v7, Mario Kart 64 attract loop, GPU governor at 350 MHz): 0 GPU faults, 0 swiotlb, max temp 48.7-51.8 C, fan kicked in briefly (pwm 77) around 52 C, still 60 fps at the end. Stable.
- 2026-12-03 GPU fault agent (no device commands, nothing pushed): run-13 PPSSPP faults decoded (gpu-bringup.md s9, G41-G58; top suspect legacy Mali LPAE page tables, stock kbase r32p1 is AArch64-only; GPU2017-1336 L2 erratum unhandled). Branch rp4pro-gpu15 (wt-gpu15) on rp4pro-boot14: 28f92ce4e AArch64 page tables, 0c716dbe1 wedge guard, 372468f57 fault owner/PTE check, 95463f31c L2 slow-clock WA (kernel/gpu/0008-0011). Built boot-rp4pro-15g.img 47760a54... (build15g.sh, pack14.sh 15g). Test plan s9 (T1-T6 runtime toggles on 14, T7-T9 on 15g).
- 2026-12-03 wifi15 agent (no device commands, nothing pushed): Wi-Fi/BT as loadable modules. Kernel branch rp4pro-wifi15
  (worktree /Volumes/rp4build/wt-wifi15, on rp4pro-boot14 8fcddddac): 820d4e361 (rp4pro-wifi a0db498fe cherry-pick, dts
  conflict resolved), f15e8dfe3 (MTK_COMBO/_WIFI/_BT tristate, per-dir modules, wlan autopower param + clean exit),
  445b90718 (modpost fixes). Check build /Volumes/rp4build/out-wifi15 (build.sh + build2.sh): BUILD-OK, depmod -e clean,
  7 modules, no aliases. kernel/wifi15/. tools/wifi-firmware.sh -> /Volumes/rp4build/wifi-fw (11 vendor/nvdata files,
  outside git); tools/rootfs-reoverlay.sh EXTRA_OVERLAY. Docs: research/wifi-bt.md s8-11, handoff-integrator queue note.
- 2026-12-03 integrator (no device commands, nothing pushed): image 16 on new local branch rp4pro-boot16 (wt-boot16) = rp4pro-boot14 8fcddddac + gpu15 (4) + touch15 (2) + poweroff (2) + wifi15 (3) + suspend (5; dts conflict with the wifi include resolved keeping both) + marker 05323335b (firstboot16). Config rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config. build16.sh/pack16.sh -> /Volumes/rp4build/out-rp4pro/boot-rp4pro-16.img sha256 85e2c7241534b9bbe63c0e4a8cbd2d34ea298d60f384af67f8fc63f24a6d597d (rel g05323335b91f). Initramfs adds the 7 Wi-Fi/BT modules (+ bluetooth, ecdh) and the 11 Wi-Fi/BT firmware/nvdata files (vendor blobs, not in git); /init unchanged (loads none of them). Checks pass (header/dtb section/FLG, cpio, depmod -e, vermagic, embedded tree, cmdline incl. mem_sleep_default=s2idle). patches-run16. Rootfs v8 = v7 + iw rfkill wireless-regdb wpasupplicant bluez (tools/rootfs-reoverlay.sh PKGS_ADD) + rp4-powerkey power-off on key release: /Volumes/rp4build/rootfs/v8/rootfs.squashfs sha256 c012d227fb828a90b128613412a18e9bac2faded123e78e0be5078f0fd519302.
- 15g (AArch64 pgtable etc.) flashed via fastboot. Afterwards USB alternated preloader port ("READY" handshake) / nothing every ~20-40 s and the Linux console never showed. My acm2 probes wrote into the PRELOADER port during that, which can stall/derail the preloader handshake, so "15g boot-loops" is NOT established. Wrote image 14 back to boot_a via mtkclient in preloader mode (DA ok, "Wrote ... boot-rp4pro-14.img"); then device stayed on "MT65xx Preloader", mtk reset handshake failed -> needs owner power-cycle. Fix: ACM helpers now refuse to touch the port unless the USB product is "RP4 Pro mainline console".
- Image 16 flashed (fastboot) 12:57: genuine boot loop, observed passively (no port writes): preloader -> ~18 s -> 'RP4 Pro mainline console' enumerates, ZERO bytes on ACM for ~25 s -> reset; period ~45-50 s. Timing fits a 31 s watchdog expiry. Image 14 rewritten via mtkclient preloader mode (Wrote OK); device then parked on 'MT65xx Preloader' again -> owner power-cycle. Agent bisecting 16 vs 14 offline.
- 2026-12-03 boot-loop agent (no device commands, nothing pushed): image 16 boot loop analysed offline (handoff-integrator queue note "image 16 boot loop"). /init does modprobe panfrost + sound BEFORE exec busybox init (getty), so "gadget up, ACM silent, reset ~25 s" = hard stall in the module stage. Only gpu15 37ce05892 (L2 slow clock: mfg_sel parked on 26 MHz + devfreq lock around probe-time reset/power-on, runtime suspend) changes that path; 15g (= 14 + gpu15) also failed -> top suspect. Suspend wdt change acts only at system sleep; idle states registered disabled; wifi carve-outs/kernel size/initramfs ruled out. /init v2 (getty first, modules 15 s later, /tmp/hold, kmsg+pmsg progress, heartbeat, pstore summary). Images: 16n (l2_slow_pwr=0) 1b1de048..., 16g (no panfrost) 3b8ade70..., 16d (defaults, diag) 7f71711a..., 16s (16 minus suspend branch, rp4pro-boot16s a738203dc) f29bb0d6.... Sources kernel/rp4pro-boot/initramfs/init.v2, bisect/, build16x.sh, build16s.sh, pack16x.sh, patches-run16s.
- 16d (init v2, shell first): booted fine with modules held. 'modprobe panfrost' (default l2_slow_pwr=1) -> instant total freeze, watchdog reboot ~1 min. Stale pstore from a 16 loop ends right after 'shader_present=0x660067 l2_present=0x1' at probe. 'modprobe panfrost l2_slow_pwr=0' -> loads fine (Initialized panfrost 1.6.0, renderD128). ROOT CAUSE of 15g/16 loops: gpu15 37ce05892 L2 slow-clock (26 MHz) around power transitions at probe. Next images must default l2_slow_pwr=0.
- 16d + v8 with panfrost l2_slow_pwr=0 (AArch64 pgtables active: "new contexts use AArch64 4K page tables"): kiosk/sway/RetroArch menu fine, 0 GPU faults. PPSSPP GTA VCS (2x) then exited silently twice during the intro (no segfault/OOM/panfrost lines; RetroArch log just stops), a third direct run -> device reset ~1 min later. Next boot pstore: dmesg record "Panic#1" but body corrupt (ECC unrecoverable; only systemd lines decoded); console-ramoops content is stale (same 7.55 s text as earlier boots -> console record not being refreshed). Captures: research/captures/run16d-*. Device left on 16d busybox with /tmp/hold.
- Prepare for compaction (session 2, ~14:30): STATUS rewritten. Device on 16d busybox, /tmp/hold set. Image 17 agent running.
- 2026-12-03 l2/pstore/ptw agent (no device commands, nothing pushed): image 17 built on new local branch rp4pro-boot17 (wt-boot17) = rp4pro-boot16 + 5c8305558 l2_slow_pwr default 0, f54c50af8 ramoops attach log, ed6593b80 cmdline pstore.compress=none + record_size 0x10000 + firstboot17, 47f34af16 panfrost.ptw_uncached; /init v3 (+rp4-pstore-check, usbnet ecmlog live klog port; tools/acm/acmklog.py, ACM tools now sorted()[0]). /Volumes/rp4build/out-rp4pro/boot-rp4pro-17.img sha256 ed57c67f57b90bf8ddd7bffd4dd1c89ea7d317dd94a7b109a83e6bd89bb435ca, checks pass (handoff-integrator queue note). obj-15g renamed obj-17 (disk 3.7 GiB free). Finding: 16d pstore is entirely stale - console text is from init v1 (16 loop), the "Panic#1" .enc.z (2156 B) was already listed before any PPSSPP run = image-14 sysrq-c record; no 16d boot reached pstore, so the PPSSPP reset cause is unknown (watchdog-pstore.md s7). PPSSPP silent exit hypotheses + A/B plan with legacy_pgtable / power control=on / ptw_uncached: gpu-bringup.md s10; pspsoak.sh now keeps RetroArch stderr + exit status and sets print-fatal-signals.
- 2026-12-03 pstore agent (no device commands, nothing pushed): pstore "never persists since the 16 loop" = LK, not the kernel. LK's kedump_mini runs on every boot and, while expdb holds a valid kedump header (magic 0xaee0dead, CRCs ok) whose saved wdt_status/exp_type differ from the current boot's, memcpy()s the saved SYS_PSTORE_RAW over 0x48090000 before the kernel starts (lk_a 0x48233e58 / 0x48237bcc). The 16 loop's watchdog exception saved the v1 loop console (54592) to expdb; no stock Android (aee_aedv ipanic_blk_erase) has run since to erase it, so every boot gets that snapshot back. Fix: read + clear expdb header via mtkclient (tools/expdb-kedump.py, new), and local branch rp4pro-boot17p (75c0306e0 dts carve-out rp4pro-ramoops@200000000, 804da40ab cmdline ramoops.mem_address=0x200000000, firstboot17p; patches-run17p; NOT built, 3 GiB free). rp4-pstore-check also prints LK's window headers. watchdog-pstore.md s8 (W27-W35, test plan C).
- 2026-12-03 image 17 flashed (fastboot) + v8. l2_slow_pwr=0 default: no loop. Findings:
  - pstore: marker lost on sysrq-b and sysrq-c; LK restores an old expdb snapshot (agent, watchdog-pstore.md s8). Clear expdb / 17p pending (owner present).
  - init v2/v3 bug: prog() clobbered the audio loop var m -> audio modules not loaded by rp4-modules (fixed in init.v3, 58dc572).
  - PPSSPP "silent exit" on 16d = artifact: PPSSPP renames RetroArch's main thread to "Main", so pgrep retroarch lost it; soak script focused the kiosk instead. Instances stacked (3-4 at once). pspsoak.sh fixed.
  - With 4 PSP instances (AArch64 pgtables): AS0 translation fault + AS_ACTIVE stuck + sched timeout at ~684 s uptime, display frozen, kernel fine. Clean single-instance soak still to run. GPU stayed at 350 MHz under PPSSPP (devfreq not ramping) - check.
  - TOUCH WORKS on 17 (100 kHz): cst3xx fw 0x01000003, input3; corners raw (734,56) top-left / (15,1319) bottom-right landscape = panel-native portrait coords.
  - WIFI WORKS: conninfra (A-die 6635) -> pre-cal ok -> /dev/wmtWifi 1 -> fw ret=0 -> wlan0. Scan 7 BSS; WPA2 connect to owner AP 2.4 GHz -39 dBm; udhcpc lease; ping gw 0.7 ms, internet 18 ms, 0 loss. networkd leaves wlan0 unmanaged. 5 GHz: only ch44 seen, regdomain stays 00 (iw reg set US ignored; vendor driver country code needed). Owner is in the US.
  - BT WORKS: btif_drv + bt_drv_6893 -> hci0 98:FC:84:C9:89:A0 UP, LE/BR scan finds devices.
- 2026-12-03 image 18 + rootfs v9 agent (no device commands, nothing pushed): image 18 on new local branch rp4pro-boot18
  (wt-boot18) = rp4pro-boot17p + 8730b00ab marker firstboot18; init v4 (= repo init.v3 with the prog() fix, VARIANT 18),
  repo rp4-pstore-check; build18.sh (fresh obj-18) + pack16.sh 18 -> /Volumes/rp4build/out-rp4pro/boot-rp4pro-18.img
  sha256 9b9f18c60cf115a66b417b51025b34e8a902b253c2d0576fcfc100186904220a (rel g8730b00ab852). Checks pass (header vs stock,
  dtb section identical, depmod -e clean, 28 vermagic, cpio = sources, cmdline ramoops 0x200000000, dtb carve-out).
  Rootfs v9 = v8 + overlay (reoverlay CHROOT_CMD knob): /Volumes/rp4build/rootfs/v9/rootfs.squashfs sha256
  9c1128749e783def5995eeafcb58cfe62e62b034b8a564becf396c981957c8a1. Findings: `iw reg set US` was dead because cfg80211
  (built in) failed regulatory.db from the initramfs at 1.5 s and never retries, AND Debian's db is benh-signed (kernel
  trusts only sforshee/wens; upstream db verified with wens); the gen4m driver uses its own local regdomain DB anyway and
  takes the country from wifi.cfg `Country` or /proc/net/wlan/country (wifi-bt.md s12). networkd "unmanaged" cause not
  determinable offline (WB8); v9 ships a minimal 30-wlan0.network + ID_NET_MANAGED_BY + `rp4-wireless dhcp` fallback.
  Sway ran with WLR_BACKENDS=drm only (no input devices): v9 adds libinput + touch calibration (touch.md s13).
  Test checklist research/test-18-v9.md. v8 and its :8000 server untouched.
- 2026-12-03 image 18 + v9 on device: firstboot18, init v4, ramoops at 0x200000000. PSTORE FIXED: marker survives sysrq-b and sysrq-c (plain-text panic record). Audio loads via rp4-modules (prog fix ok). rp4-wireless brings up Wi-Fi + BT at boot; networkd manages wlan0 (DHCP, default route metric 600, usb0 2048 still fine); wpa_supplicant@wlan0 joins owner AP 2.4 GHz, ping ok. sway sees the Hynitron touchscreen. NOT fixed: driver country stays 12336 ("00") after wifi.cfg + proc write + iw reg reload; 5 GHz only ch44 seen (agent on it). Clean single PSP run (17, AArch64): permission fault 0x1CB in AS2 at devfreq ramp 350->836 ~2 min in -> wedge (GPU agent on it).
- 2026-12-03 gpu18 agent (no device commands, nothing pushed): run-17 clean PSP capture analysed (gpu-bringup.md s11, G67-G75). 0x1CB = PERMISSION_FAULT level 3 on an instruction fetch (src 0) at a VA the CPU table maps; panfrost never maps read-only and Mesa puts every shader in PAN_BO_EXECUTE pools, so the GPU fetched through a bad pointer/translation (same class as run 13). transcfg 0x420001c6 = AArch64 4K, 48-bit VA, PTW write-back + read-allocate, non-shareable = identical to stock kbase r32p1. First fault came seconds after the 350 -> 836 MHz ramp (wedge dump clk 836); AS_ACTIVE stuck exactly 100 ms later = panfrost disabling the AS with the faulting job still running (kbase hard-stops first), then soft-reset timeout, hard reset at 836, storm in all contexts incl. sway. Top hypothesis: GPU2017-1336 (L2 power cycled every 50 ms autosuspend at 836). Branch rp4pro-gpu18 (wt-gpu18) on rp4pro-boot17: 8dfd925c4 fault audit (CPU vs DRAM descriptor view, BO noexec, map history), 8b75fda28 hard-stop before AS disable (fault_stop_first=1), c3f1a43c2 l2_pwr_max_mhz (WA3 via 350 MHz retune, default 0), 017a6886a mmu_kbase_flush/memattr_impl (default 0), b9db7ed6b dvfs_log (kernel/gpu/0012-0016). Image boot-rp4pro-17g.img a56bb682c12176e7cb8aa31332702e0e5b376c3bc5aecd8a2634091dd23765dd (rel gb9db7ed6b191, obj-17g). Test plan V0-V7 in s11.
- 2026-12-03 wifi19 agent (no device commands, nothing pushed): country "00" + missing 5 GHz AP analysed
  (wifi-bt.md s13, WC1-WC9). The RP4 fw has no single SKU (stock dmesg runs the legacy domain path), so the
  driver's country is u2CountryCode; /proc/net/wlan/country reads the unused single-SKU alpha2 -> always 12336.
  wifi.cfg (silent on success) and the proc write most likely did apply US; proof = `iw phy` ch 12/13 disabled.
  US and default tables have the same 5 GHz channels: the country is not what hides the 5 GHz AP. Stock dmesg
  shows that AP on ch 52 (DFS, passive scan only); now unseen -> AP moved / passive dwell / 5 GHz RX (live plan
  s13.1). All DBGLOG compiled out on images 16-18 (TARGET_BUILD_VARIANT=user -> kalPrint empty). Hazard: with
  regulatory.db loaded, `iw reg set` / wpa_supplicant country= would self-deadlock rtnl in mtk_reg_notify on the
  image-18 driver. Branch rp4pro-wifi19 (wt-wifi19, on rp4pro-boot18): 3ab4ca539 real read-back + ignore cfg80211
  hints + RP4-REG logs, 6cf1c29f4 DBGLOG backend (kernel/wifi19/0001-0002). Module-only build against obj-18
  config/symvers with image 18's exact release (kernel/wifi19/build19.sh): /Volumes/rp4build/out-wifi19/
  wlan_drv_gen4m_6893.ko sha256 43d8f91ac95af9924d47ddad5a3bddda6411e469323f56cb7fbc32594b46c814 (vermagic =
  image 18; drop-in, no reflash). Overlay: rp4-wireless country() + README.wireless/wireless.conf/wifi.cfg comments.
- 2026-12-03 GPU variants on image 18 (v9, AArch64 tables, GTA VCS 2x, live klog research/captures/run18/klog.txt): V1 power/control=on -> first fault ~125 s after start (devfreq at 836), storm (22k lines). V3 devfreq max_freq=350 MHz -> 0 faults over 11+ min in gameplay, ~54 fps. Points at the clock ramp / 836 MHz operation (hyp 2/3 in gpu-bringup s11), not L2 power cycling. Next: V4 (pin 836 + power on) / intermediate caps (553, 675) on image 17g/18g. 5 GHz: country US confirmed (ch12/13 disabled), owner AP seen on ch52 DFS -49 dBm, wpa_supplicant sees it but did not associate yet.
- 2026-12-03 owner present, image 18 + v9:
  - TOUCH in RetroArch WORKS + accurate: needed RA_INPUT=wayland, menu_pointer_enable/menu_mouse_enable, and NO calibration matrix (sway map_to_output already follows transform 90; the 0 1 0 -1 0 1 matrix double-rotated). Corner taps TL (709,33) TR (690,1296) BL (1,12). Overlay updated (rp4-kiosk touch_matrix identity, udev rule no matrix, kiosk.conf RA_INPUT=wayland, retroarch-wayland.cfg menu pointer).
  - POWER-OFF: USB attached -> back in 4 s (preloader) -> Linux 18 s (expected charger boot; PONSTS/POFFSTS read 0x0). USB UNPLUGGED + `poweroff -f` -> STAYS OFF (owner watched >1 min). PASS. Key-boot PONSTS reading pending.
  - Still to test with owner: sleep (suspend.md stage 1), 13b CPU DVFS. Then image 19 / v10 = 18 + touch fixes + GPU 17g patches rebased + devfreq cap + wifi19 driver fixes.
- 2026-12-03 owner present (cont.): power-key boot -> PONSTS/POFFSTS still 0x0 (readout useless, power-off itself fine). "rp4pro-init: hb N" heartbeat shows on the panel (tty0) while in busybox: move it off the console in init v5.
  - SLEEP (s2idle, WFI-depth, image 18 busybox): RTC wake 20 s PASS (all resume callbacks rc 0, "PM: suspend exit"); power-key wake PASS (slept 28 s, owner tap woke it). ~10 WARNING/call-trace lines around wakeup_source_activate per run: to analyse (captures /tmp/s2idle*.txt on device, not saved).
  - 13b CPU DVFS (mode=1): refused safely: "vsram1 750000 uV outside 850000..1120000 -> outside vendor limits, not starting MCUPM DVFS". CPUs untouched. Capture research/captures/run13b/mcupm.txt. Restored image 18.
- 2026-12-03 evening: owner allowed more agents. Started (all offline): image 19 + v10 build, gpu20 (GPU DVFS vs stock), cpufreq20 (vsram limit), wifi20 (5 GHz DFS assoc), ufs20 (UFS ro on 18), misc20 (fuel gauge, jack, vibration, LED), ROCKNIX research (research/rocknix.md). README.md added. Owner feedback saved: never emojis, American English. Compaction prep: STATUS rewritten, FINDINGS M1-M10.
- 2026-12-03 wifi20 agent (no device commands, nothing pushed, no driver change): 5 GHz BSS 02:61:e2:00:0f:42 (ch 52 DFS)
  seen but never joined, analysed (wifi-bt.md s14, WD1-WD7). Stock dmesg shows that BSS has its OWN SSID (different from
  the 2.4 GHz one, line 11658); `wpa_cli bssid 0 <5 GHz BSSID>` pins the 2.4 GHz network to a BSSID that never carries
  its SSID -> "skip - SSID mismatch", SCANNING forever, no CONNECT ever reaches cfg80211/gen4m (same for freq_list 5260).
  DFS is not a blocker: channels are RADAR-only (no NO_IR), nl80211_connect only refuses DISABLED, and the same driver
  joined it on ch 52 under stock (WPA2-PSK CCMP, AKM 2, PMF 0). Intermittent visibility = passive DFS + gen4m
  Full2Partial (partial scans for 60 s after a full scan) + 7 s scan cache while connected. Fix = second network block
  with the 5 GHz SSID/passphrase (priority 5); live sequence s14.1 (prints SAME/DIFFERENT, no SSIDs). README.wireless note.
- 2026-12-03 rocknix agent (research only; no device commands, nothing pushed or posted): read public
  ROCKNIX/distribution `next` @0f613da + release 20261202 notes. No MediaTek/Dimensity device, PR or fork
  exists. Findings + prep plan in research/rocknix.md: LibreELEC-style PROJECT=ROCKNIX DEVICE=<SoC>; Qualcomm
  handhelds boot via OpenABL + BLS from a FAT "ROCKNIX" partition (SYSTEM squashfs) + ext4 "STORAGE"; our path =
  boot image v2 on boot_a with the ROCKNIX KERNEL (initramfs built in) + our DTB and `boot=LABEL=ROCKNIX
  disk=LABEL=STORAGE`. Fan: ROCKNIX fancontrol rewrites the 6 active trips of the ONE zone bound to cdev
  "pwm-fan" (DT trips are RW in 7.3.4) -> rework our 4-zone x 3-trip binding. Gaps: Mesa 26.2.4 G77 patch,
  GPU top OPP, CPU DVFS, fuel gauge, jack, NM+iwd + `iw reg set` vs gen4m, SD rw, boot_a update.sh.
- 2026-12-03 image 19 + rootfs v10 agent (no device commands, nothing pushed): rp4pro-boot19 (wt-boot19) = boot18 + gpu18
  0012-0016 + wifi19 0001-0002 (clean cherry-picks) + marker firstboot19 (patches-run19). init v5 = v4 + heartbeat to
  /dev/pmsg0 only (was kmsg -> panel at loglevel=8); summary shows last hb from pmsg-ramoops-0. build19.sh (fresh obj-19) +
  pack16.sh 19 -> boot-rp4pro-19.img sha256 658a48ac40ef0bf9401e7086ef43b9c7a02194f34b8ab57bd07f44c53ec0c8bc (rel
  ge676afe66d59). Checks pass (header vs stock, dtb section identical, depmod -e clean, 28 vermagic, cpio = repo sources,
  cmdline/dtb as 18, panfrost new parms + wlan RP4-REG present). Rootfs v10 = v9 + overlay (touch fixes, rp4-wireless
  country, new GPU cap: gpu.conf GPU_MAX_FREQ=350000000 -> udev 64-rp4-gpu.rules -> rp4-gpu-cap.service): sha256
  377c35b78820c00d11af855db2f00fefc74285d140f2970385bb265394ec7df3. Checklist research/test-19-v10.md. s2idle trace
  lines on 18 analysed (suspend.md s7): the chopin CHOPIN-WAKEUP pr_info + dump_stack in wakeup_source_activate (fires for
  every wakeup source activated until device resume ends: RTC/power key/prim_panel_wakelock), not a WARN; harmless.
- 2026-12-03 cpufreq20 agent (no device commands, nothing pushed): 13b refusal analysed (cpufreq-fan.md s6). The 850 mV
  vsram floor is wrong for MCUPM: vendor MIN_VSRAM_VOLT is only used by AP-side stepping (set_cur_volt_wrapper), compiled
  out with CONFIG_HYBRID_CPU_DVFS (stock config MCUPM_SUPPORT=y); stock INIT_VOLT passes the rails as read. Preloader
  (expdb) leaves vproc1 650 / vsram_proc1 750 mV ("hw default") and raises only vproc2/vsram2 to 1.0 V = exactly the 13b
  readings; stock Android runs vsram_proc1 750 at vproc1 618.75 (regulators.txt). L+B = vproc1/vsram1, LL+CCI =
  vproc2/vsram2. Also: stock mt6893 never sends PLT_INIT (MCUPM_ACCESS_DRAM_SUPPORT 0) nor 0xDEAD at boot. Decision (a):
  vsram floor 750 mV (VBOOT), max 1120, DA == RG, vproc <= vsram <= vproc + 250 mV. Branch rp4pro-cpufreq20
  (wt-cpufreq20, on rp4pro-boot18): e9593511e check, aa8423a80 rp4pro_mcupm_dvfs.config (firstboot18c, mode=1);
  kernel/cpufreq/0008-0009. Image 18c (build18c.sh, obj-18c) boot-rp4pro-18c.img
  dc8e3dd660d38fae2df3db8789fbdc82bc3f617ba624f8bc2b56bbea5f8df81e (rel gaa8423a80ab0), checks pass. Test plan s6
  (owner present, fallback 18; alive-query failure -> mode=2 image).
- 2026-12-03 gpu20 DVFS agent (no device commands, nothing pushed): GPU DVFS path vs stock gpufreq (gpu-bringup.md s12,
  G76-G90). ROOT-CAUSE CANDIDATE H12a: the "park on 26 MHz" in panfrost_mt6893_set_rate never parked. The mainline
  topckgen mfg_sel notifier (bypass to clk26m on PRE, restore the recorded parent on POST) also fires for
  clk_set_parent, so the hardware mux goes straight back to mfgpll while the clock core unprepares mfgpll (PLL powered
  off: en 0, ISO, PWR_ON 0) and later powers it up under the GPU. Every devfreq retune since image 12 stopped the
  GPU clock with jobs in flight; same mechanism = the l2_slow_pwr=1 probe freeze of 15g/16. Stock never powers
  mfgpll down (parks on univpll 416 MHz, or FHCTL-slews within /4). Other mismatches: /2 postdiv at 755-836 (VCO
  1510-1672) vs vendor /4 (H12b); 26 MHz park + no FHCTL (H12c); voltage = signoff, 18.75 mV above stock pre-PTPOD,
  order/settle/vsram identical (H12d, low). Branch rp4pro-gpu20 (wt-gpu20) = rp4pro-boot18 + gpu18 0012-0016
  cherry-picks + fd99f7235 clk_switch (default 1 = clk_set_rate(mfgpll) through the notifier; 0 legacy) + clk_trace
  HW readout, l2_slow_pwr refuses; 43a68d5b5 clk_mt6893_topckgen.mfg_park_parent (0/2 univpll_d6/3); d60781e38
  clk_mt6893_apmixedsys.mfgpll_vendor_postdiv; fde8a39bb panfrost.vgpu_boost_uv/_min_mhz + PMIC read-back log;
  936c8018f DT rail ceilings 800 mV (OPPs unchanged) (kernel/gpu/0017-0021, build20g.sh). Image
  /Volumes/rp4build/out-rp4pro/boot-rp4pro-20g.img sha256 6ff84a2ffe7bc3052c4e20d96d72974ecb9a266c4cbe649c49eff4a8717a5dbb
  (rel 7.3.4-rp4pro-g936c8018fadd, marker firstboot18, init v4 = image 18's, obj-20g; pack via orb, mkbootimg is
  VM-only). Checks: build exit 0 (no new warnings), new params in modinfo/vmlinux, vermagic all g936c8018fadd,
  embedded cpio matches, dtb rails max 800000. Test plan W1-W9 in s12 (W1 defaults, W2 clk_switch=0 control with
  clk_trace proof, caps 553/675/755, postdiv/park/vgpu A/Bs, pinned 836).
- 2026-12-03 UFS agent (no device commands, nothing pushed): UFS read-only bring-up ported from 13u to image 18. Local
  branch rp4pro-ufs20 (wt-ufs20) = rp4pro-boot18 + 13u commits (26676b403 guard, 8cda09ba4 DT, 04868df33) + f728fd1c6
  SCSI_UFS_RP4PRO_RO_LOCK (guard/conservative_pm forced at load, no write window; WP bit set in MODE SENSE -> sd
  set_disk_ro, EROFS on write open, WCE off; SYNCHRONIZE CACHE refused; system suspend refused while bound) + 2baa8f4cd
  fragment (UFS =m, firstboot18u, blacklist of all 4 UFS modules). Write-path review of 13u: module params were
  overridable at insmod, SYNC was allowed, no block-layer ro without the userspace sweep, suspend ran untested UFS
  PM; query writes all pass one check (only fDeviceInit/fBackgroundOpsEn/wExceptionEventControl allowed); DME peer
  sets are link-volatile. Details ufs-bringup.md s7.1. UFS modules ship in /lib/ufs-ro (no modalias), loaded only by
  new /bin/rp4-ufs-ro (kernel/ufs/rp4-ufs-ro). build18u.sh + pack16.sh 18u -> /Volumes/rp4build/out-rp4pro/
  boot-rp4pro-18u.img sha256 916a56db01fd7d0f0b017e789d09eefb1c7a2b9ca05a137e8e70b4860c676b72 (rel g2baa8f4cdf7f).
  Checks pass (header vs stock, dtb section identical, depmod -e clean incl. UFS, 32 vermagic, initramfs = 18's
  byte-identical + UFS additions, embedded DTB). Test plan ufs-bringup.md s7.3, rootfs-on-userdata plan s7.4.
- 2026-12-03 misc20 agent (no device commands, nothing pushed): battery %, jack, vibrator, LEDs (research/misc-hw.md,
  MH1-MH16). Branch rp4pro-misc20 (wt-misc20, on rp4pro-boot18 8730b00ab): 173804f44 rp4pro-adc-battery (new driver,
  MT6359 BATADC + stock bat_gm30 OCV table in DT, MT6360 CHG_STAT/FOD_STAT read only -> "battery" + "rp4pro-usb";
  mainline MT6360 charger cell left off because its probe writes charger regs), fa9577cb9 ACCDET eint-detect-mode 4
  (stock; jack path itself already complete), 629e67dce regulator-haptic on MT6359 VIBR 1.2-3.3 V, 10bdde26a MT6360
  led-controller (ISINK2/3 software LEDs; ISINK1 disabled to keep the hw charge light; stock never built its RGB LED
  driver), 9db95970b marker firstboot18m; config fragment rp4pro_misc.config (all =m). Patches kernel/misc20/0001-0005,
  build kernel/misc20/build18m.sh (obj-misc20) + pack16.sh 18m -> /Volumes/rp4build/out-rp4pro/boot-rp4pro-18m.img
  sha256 8e12c0ef262e20fb5a1583ba4723c0bb0ca3321ad735e9405db6628cf9a764a0 (rel g9db95970b631), checks pass.
  Userspace staging tools/misc20/ (rp4-jack daemon + service, UCM rp4pro, rp4-rumble.py, rp4-led-probe.sh), NOT merged
  into tools/rootfs-overlay (v10 in progress). Device test plan B0-B4, J0-J4, V0-V3, L0-L3 in misc-hw.md s6.
  Docs: mainline-gap.md 1.4/1.14/1.15/s2 rows, audio.md s8.

2026-12-03 ROCKNIX MT6893 port (agent, no device access, nothing flashed or pushed)
  New: ROCKNIX clone /Volumes/rp4build/rocknix-mt6893 (tag 20261202, origin removed), branch mt6893 (5 commits);
  kernel worktree /Volumes/rp4build/wt-rocknix, local branch rp4pro-rocknix on rp4pro-boot19 (3 commits: fan one zone
  six trips, GPU OPP cap 350 MHz, cherry-pick invert_x); scratch /Volumes/rp4build/rocknix-mt6893-work.
  VM: apt installed libclc-19-dev libllvmspirvlib-19-dev libclang-19-dev (Mesa 26.x panfrost needs mesa-clc).
  Tests: dtc of the ROCKNIX board tree, config olddefconfig, rp4pro-bootimg.sh byte-identical to image 19,
  Mesa 26.2.4 + ROCKNIX patches + G77 full build OK. Repo: rocknix/mt6893/ (series + tools), kernel/rocknix/,
  kernel/gpu/mesa/0001-panfrost-add-the-Mali-G77-26.2.4.patch, research/rocknix.md section 4.
- 2026-12-03 sleep21 agent (no device commands, nothing pushed or flashed): deep-sleep research, suspend.md s8 (S18-S30,
  ranked plan, risks). Stock "mem" = s2idle + cpuidle state 0x1010100 -> TF-A SPM; vendor kernel does no per-suspend HW
  work; boot-time MCUPM mbox3 handshake + LPM SIP setup documented. Mainline blocker: hrtimer-only broadcast + no
  ->enter_s2idle. Branch rp4pro-sleep21 (wt-sleep21, on rp4pro-boot19 e676afe66): b22e24710 cpuidle-psci flat
  enter_s2idle (DT linux,s2idle-state), f99623451 dts states marked, 6cea479fd mtk_wdt.sleep_guard (default off),
  759a74acb dts systimer broadcast. Copies kernel/sleep21/0001-0004 + build.sh; check build PASSED (out-sleep21/obj,
  rel g759a74acbd2b). Vendor sources read via gh API, not stored in git.
- 2026-12-03 usb21 agent (no device commands, nothing pushed or flashed): USB host mode + DP alt mode research,
  research/usb-host-dp.md. Branch rp4pro-usb21 (wt-usb21, on rp4pro-boot19 e676afe66): 86bd24cfa mtu3 PHY host
  mode on the host role (mtu3.phy_host_mode), 9f8ccb7d0 tcpci_mt6360 vbus supply, 32df85c22 dts usbc.dtsi
  (MT6360 charger otg_vbus + TCPC + connector), d24bd3498 rp4pro_usb.config, dcf846116 no modalias (load by hand),
  8898673f7 marker firstboot19h. Copies kernel/usb21/0001-0006, kernel/rp4pro-boot/build19h.sh. Image 19h BUILT
  (out-rp4pro/obj-19h, rel g8898673f76e4, boot-rp4pro-19h.img sha256 d5d2b176...), not flashed. Test plan s6.
- 2026-12-03 20:00 image 21 (firstboot21, CPU DVFS mode=1 + misc20 + UFS ro + GPU fix) boot-looped ~5 s after LK hands
  off; then 21n, 20g, 17 (boot_a) and 20g on boot_b all looped the same way. expdb header cleared (backup
  /Volumes/rp4build/expdb-backup-20261203.bin) - no change. Stock boot_a/boot_b restored from dumps/fw167-adb via
  mtkclient -> Android booted (slot a). Then fastboot 20g on boot_a -> boots again. Conclusion: image 21 left persistent
  state (likely PMIC rail voltage from MCUPM CPU DVFS) that survives warm resets and long press; booting stock Android
  resets it. Recovery recipe: mtkclient write stock boot_a+boot_b (preloader window), boot Android once, adb reboot
  bootloader, fastboot flash. mtkclient now persistent at /Volumes/rp4build/mtkvenv (mfusepy stub; poke filename fix).
  boot_b still holds stock.
- 2026-12-03 rocknix agent (no device commands): cloned ROCKNIX 20261202 to
  /Volumes/rp4build/rocknix/distribution; native arm64 docker build fails at once (HOST_CFLAGS -march=x86-64);
  amd64 emulated `make S922X` ran 17:35-20:32, reached arm pass step 69/244, stopped at the owner's request
  (no outputs, 16 GB used under /Volumes/rp4build/rocknix). Smoke-test boot design (HTTP flash.img into RAM,
  ROCKNIX init unchanged, SD read-only) and SD layout written to research/rocknix.md s4.
- 2026-12-03 evening tests (owner present): image 19 + v10: touch pass, 2.4 + 5 GHz Wi-Fi pass (5 GHz needed its own
  SSID entry), BT up, GPU cap service ok, PSP 15 min at 350 MHz 60 fps 0 faults, MK64 runs below 60 fps at the cap,
  volume mute rung verified silent, top step capped at HS 11 (owner). Left stick X reversed at the driver (timeline
  capture). Image 20g: PSP 20 min uncapped, 1414 devfreq transitions up to 836 MHz, 0 faults (GPU clock fix works).
  ROM sample (9.3 GB, 208 files) backed up to /Volumes/rp4build/rom-sample. Doom: owner IWAD staged outside git.
- 2026-12-03 21n retest on clean state (after stock Android reset): loops too; then 20g looped again -> 21n leaves
  the persistent state, not CPU DVFS. Recovery via stock boot_a + brief Android boot + adb reboot bootloader + 20g:
  ok. Bisect agent started (21a no UFS, 21b no misc20). Local S922X ROCKNIX build stopped (owner); lolbook (M1 Pro)
  native arm64 MT6893 ROCKNIX build running. Repo made public by the owner; project CLAUDE.md updated.
- 2026-12-03 bis21 agent (no device commands, nothing flashed or pushed): 21n boot-loop bisect. Analysis: the only
  built-in PMIC write that 21n adds over 20g is the UFS DT regulator part (ldo_vemc_1 min/max -> apply_uV on the
  TMA-keyed VEMC ELR selector chosen from the unmasked TOP_TRAP; VEMC + VUFS always-on); misc20 is module-only, the
  rest is software. Local branches rp4pro-bis21a/b/c (wt-bis21a/b/c), build21x.sh + check21x.sh, mode=0:
  21a = no UFS bdabd86b876750df832b94623c009ed772f8bdae7eca764e5c3535da85d89e65, 21b = no misc20
  29c0691da583d0a962acfe58b3278f599a85a81e542b761bcf15972f319fcd24, 21c = 21n minus only the VEMC/VUFS regulator DT
  bc5139b890b45517920a7274916ead6ef5c438e0339d5e7649e1c89a4fd0f78c (out-rp4pro/boot-rp4pro-21{a,b,c}.img). All
  checks pass. Expected: 21a/21c boot, 21b loops. Details: handoff-integrator.md "Images 21a / 21b / 21c".

## 2026-12-03 night: image 21 bisect on hardware
- 21c (21n minus ldo_vemc_1 + VUFS always-on) LOOPS, twice: once from a warm post-Android 20g, once from a cold-booted
  clean state. VEMC/VUFS regulator theory is wrong; culprit is in the other UFS commits (host/M-PHY DT enable, ro lock,
  write guard, config). 21a (21n minus all 6 UFS commits) BOOTS, display OK, left stick fixed, right stick OK in menu.
- 21b not tested (expected loop, no new info).
- Display underflow storm (RDMA0 abnormal / OVL0 underflow ~140/s, blank lit panel) seen on 21a AND 20g after a warm
  boot following the stock-Android recovery; cleared by poweroff + unplug + power on. Not reproduced on the second
  Android recovery (21a then booted with 3 lines). Cause unknown; cold boot fixes it.
- Cold power cycle (unplugged, long press off, power on) does NOT clear the loop state; only stock Android does.
- mtkclient write can fail once with "unpack requires a buffer of 12 bytes" (DA handshake); retry works.
- Device: boot_a = 21a (bdabd86b) + rootfs v11. boot_b stock. Agent building 21d/21e (21f optional).
- 21d (21c + UFS host/M-PHY disabled) LOOPS from a clean state. Remaining 21a-vs-21d diff touches no hardware (UFS =m
  blacklisted, ro-lock code in modules, /lib/ufs-ro initramfs stage). New hypothesis: packed boot image size/layout
  (all loopers 27480064 bytes; bootable images <= 27334656). Agent building 21h (21d minus ufs-ro stage, smaller)
  and 21g (21a padded to looper size). Recovered via stock Android -> fastboot 21a; display OK.
- **21g (21a + incompressible padding, 27860992 bytes) LOOPS from a clean state. ROOT CAUSE CLASS = boot image size /
  layout, not any UFS/misc20 change.** Loopers all >= 27418624? (21b untested) / 27480064; bootable <= 27334656.
  Agent finding the exact limit, the overrun region and why the state persists (only stock Android clears it).
  Device back on 21a + v11 (display OK).
- **21dt (21d's looping kernel, byte-identical, repacked with a 512-byte tiny ramdisk; 22116352 bytes) BOOTS.**
  Confirms the LK limit is on kernel_size + ramdisk_size (<= 26 MiB) and the tiny-ramdisk fix works. Mechanism in
  FINDINGS M18 (LK hdr_loaded ASSERT). Next: option B (minimal embedded cpio, modules+firmware fetched by netroot)
  for the next combined image (21 features + USB host + deep sleep). Running 21dt + v11.
- 21t (image 21 kernel, mode=1, tiny ramdisk; ac7a7ca4) boots. MCUPM DVFS "running" but requests never take effect:
  all clusters stay at OPP 15 (lowest: 500/437/659 MHz) under load and with policy0 pinned to 2 GHz (same 23.3 s
  timing, total_trans 0). Firmware also reported OPP 15 on mode=0 images: CPUs have been at minimum all along.
  Logs research/captures/run21t/. Fable agent debugging, building 21v.
- misc20 on hardware (21t + v11): battery % OK (100 % Full 4.36 V, RetroArch meter shows it), vibration OK
  (regulator-haptic FF_RUMBLE felt), headphone jack detect OK (rp4-jack switches profile, sound in headphones, vol
  keys work). MT6360 green/blue indicator sinks (led@1/@2) light nothing visible; the visible LED (near the D-pad) is
  probably ISINK1 (stock rgbled led1 "cc_mode"); led@0/@3 enable requested for image 22.
- **22 (option B: minimal embedded cpio + tiny ramdisk, modules+firmware tarball fetched over netroot; 8e7f44b2,
  17.9 MB, sum 17.05 MiB) BOOTS** on hardware incl. the never-before-booted 21n UFS DT (ufshci okay, VEMC/VUFS
  always-on). rp4-modules fetched the tarball, GPU + audio + Wi-Fi up, v11 RetroArch OK. Tarball copied next to
  v11's squashfs (rootfs sha unchanged). mtkclient `reset` after a write timed out (DA mode); the RGU fastboot flag
  is still ignored: flashing still needs one power-button hold.
- LED hunt: none of the four MT6360 sinks (red/white/green/blue indicator, each lit 6 s at max) lights anything
  visible. The D-pad LED is likely not on the MT6360 (stock lists only lcd-backlight + vibrator LEDs). Parked; owner
  will look in Android.
- 2026-12-03 23:00 image22 agent (no device commands, nothing flashed or pushed): option B images. Branches rp4pro-boot22
  (wt-boot22: rp4pro-boot21 + rp4pro_22.config firstboot22 + 10ac23bdb all four MT6360 sinks as software LEDs) and
  rp4pro-boot22u (wt-boot22u: + rp4pro-usb21 picks + firstboot22u). New init.v6, netroot.v6, rp4-fetch-mods,
  rp4-ufs-ro.v6, build22.sh, check22.sh, run22.sh, patches-run22. boot-rp4pro-22.img 8e7f44b2d14f58fe77fca839d25cff296aeaa425a5bf045eefc9875b48a005d8
  (sum 17874197 B), boot-rp4pro-22u.img c089454752a949f0185416a1a5e49f5b9b0e3cab8ab8ab37c1fece784c3424c6 (sum 17872635 B);
  tarballs out-rp4pro/mods/rp4pro-mods-<rel>.tar.gz (vendor firmware inside, not in git). check22.sh PASS for both.
  Note: two broad `pkill make` calls in the VM (about 22:35 and 22:41) may have hit other agents' builds then.
- **21v (MCUPM fast_switch lookup fix a20b8aad7 + diagnostics; userspace default governor; 8fb27c23) BOOTS. CPU DVFS
  WORKS under userspace/target_index on all clusters:** LL 500->2000 MHz (sha256 300 MiB 23.35 s -> 5.76 s, vproc2
  962.5 / vsram2 1000 mV at 2.0 GHz), L 437->2600 MHz (8.96 -> 1.51 s, 1050/1050 mV), B 659->2600 MHz (5.92 -> 1.55 s,
  1050/1050 mV). Firmware followed every request (csram req == cur). Max temp 60 C during benches. No STOP, no NOT
  FOLLOWED, no rail above 1120 mV.
- schedutil: fast_switch 1 and calls rise (policy0 reached 1.35 GHz at idle), BUT the `cft load 8 30` run showed all
  policies asked/hw at minimum for the whole 30 s, and the governor read userspace afterwards: unclear whether the
  load ran, the helper reset the governor, or schedutil asked low. Needs analysis (logs research/captures/run21v/).
- No LED on the RP4 Pro (owner: Google + the "LED" was the mic pinhole). Revert led@0/@3 enable in the next image.
  Microphone exists: capture not tested yet.
- Device left on 21v + busybox, userspace governor at minimum, guard off, USB plugged. Nothing runs overnight.
- 2026-12-03 23:18 21v powered off for the night from the console (sync, sysrq o); the USB console and en9 dropped. Boot slot unchanged (boot_a = 21v).
- 2026-12-03 sd-install agent (no device commands, card not touched, nothing flashed or pushed): permanent
  microSD install designed (research/sd-install.md): system as files in /rp4pro/ on the existing exFAT (never
  mounted rw by the handheld), persist.img (ext4 STORAGE) + bootstate.bin used through their raw extent by the
  new static helper rp4-sdmap (FIBMAP per cluster + content check, loop with offset/sizelimit), squashfs A/B
  (ROOTFS/TRY) with boot counter, per-directory persistent overlays. New: initramfs/init.v7, rp4-sdboot,
  rp4-sdmap.c; build22s/check22s/run22s.sh; tools/sd-install/stage-card.sh. Image 22s (22 + init v7, marker
  firstboot22s, release = 22's so 22's tarball applies) built + check22s PASS: boot-rp4pro-22s.img
  3ff8ba412c84d95d8179c5675a34e2b14af0430767f233e1e757a1dafcde86af (sum 17.34 MiB). VM tests only (exFAT
  images, busybox chroot, hdiutil exFAT dmg). OrbStack VM: exfatprogs + strace installed.
- 2026-12-03 night image23 agent (no device commands, nothing flashed or pushed): run 21v schedutil analysis:
  schedutil WORKS (432.33 s: all clusters at the top OPP via fast_switch, firmware followed; the 82 C cpu-big trip then
  stepped L/B down); the "minimum for 30 s" load output was the helper's 80 C guard (cpu-big 82167 mC at 433.07 s)
  switching every policy to userspace and killing the load silently. No driver change. Helper fixed (guard logs zone
  + trip file, load reports trips/governors, per-CPU loads). FINDINGS P11-P13, cpufreq-fan.md s8. Images (branches
  rp4pro-boot23/23u, wt-boot23/23u, patches-run23, build23.sh/check23.sh/run23.sh, both PASS):
  boot-rp4pro-23.img cd5ae8adc79b0387c88d2e0aeac69341a984e6f777fb2d140751b429be05443a (sum 17876640 B) = 22 + fast-switch
  fix + diagnostics (trace 0) + mode=1 + schedutil default + MT6360 led-controller removed (no LED on the handheld);
  boot-rp4pro-23u.img c35cad5473d40c85b3ac91b0df7ab5e27d5bc61aee33c7ff9eb594c78ae8b92e (sum 17875758 B) = 23 + 22u USB-C
  host picks. Tarballs out-rp4pro/mods/rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz (23),
  -ge8d071250667.tar.gz (23u) (vendor firmware, not in git). research/audio-mic.md: mic capture plan (AMIC on MT6359
  AIN0, DCC; missing mic-type DT, capture FE + MTKAIF calibration in the card). Note: a helper mock test ran
  `killall sha256sum` once inside the VM (~23:20).
- 2026-12-04 ~00:30 21v auto-booted on the charger after sysrq o; set a setsid'd sysrq-o timer, owner unplugged USB.
- 2026-12-04 overnight wrap-up: SD install agent done (0ecca12: research/sd-install.md, init v7, rp4-sdboot,
  rp4-sdmap, stage-card.sh, image 22s 3ff8ba41, VM/disk-image tests only). Image 23 agent done (3d939fd): schedutil
  was fine on 21v, the cft 80 C guard killed the load; images 23 cd5ae8ad and 23u c35cad54 (checks pass, 17.05 MiB);
  mic plan research/audio-mic.md. ROCKNIX on lolbook at 375/662, still running. STATUS + RESUME.md written.
- 2026-12-04 00:42 ROCKNIX build failed at 427/662: mame-lr cc1plus OOM-killed (THREADCOUNT=4, CML=6). Builder agent restarted it; asked to lower parallelism.
- 2026-12-04 rocknix-lolbook agent (no device commands, nothing flashed, nothing pushed from the kernel or ROCKNIX trees):
  first full ROCKNIX `make MT6893`, OK. lolbook: Docker Desktop needs an admin password (privileged helper), so
  installed Homebrew lima 2.3.0 and VM `rocknix` (LIMA_HOME ~/rp4build/lima, Ubuntu 24.04 arm64, 7 CPU, 12 GiB, 85 GiB,
  docker.io, tmux, qemu-user-static, 10 GiB swapfile); native arm64 builder image from ROCKNIX's Dockerfile.
  Kernel: new local branch rp4pro-rocknix21 (wt-rocknix21) = rp4pro-boot21 + 06fa1bf09 (fan one zone; GPU cap and
  stick picks dropped), copy kernel/rocknix21/0001; scratch /Volumes/rp4build/rocknix21-work. ROCKNIX branch mt6893
  +5 commits (series rocknix/mt6893/0006-0010; 0001-0005 renumbered only). Outputs (main Mac internal disk, since
  /Volumes/rp4build is full): /Users/anthony/rp4build-staging/rocknix-mt6893-out (img.gz, boot_a.img, KERNEL,
  SYSTEM, logs); sha256 in research/rocknix.md 4.6. PROVISIONAL kernel: images 21/21n boot-loop, do not flash.
- 2026-12-04 ROCKNIX first full build OK on lolbook (bd8e723, provisional kernel, not for flashing). Main Mac rp4build/external2 container at ~200 MiB free.
- 2026-12-04 disk cleanup (owner OK): old S922X rocknix dir, 18 old obj-* trees, old out-* compile output deleted; 91 GB free. ROCKNIX outputs moved to /Volumes/rp4build/rocknix-mt6893-out (sha256 verified).
- 2026-12-04 integrator agent (no device commands, nothing flashed or pushed; kernel tree local only): images 23s and
  23z built and checked (both PASS, both <= 25 MiB kernel+ramdisk). 23s = 23 + init v7 SD boot (no kernel commit,
  marker via .config as 22s, obj-23s clone of obj-23, release = 23's g585117b2665c, uses 23's tarball):
  boot-rp4pro-23s.img 1bd5e2ff14da557ee320919385b94ad7e2d73f48abb75760220964791adedec7 (sum 18180736 B).
  23z = 23 + the four rp4pro-sleep21 commits (clean cherry-picks) + marker commit, new local branch rp4pro-boot23z
  b3e160fac (worktree /Volumes/rp4build/wt-boot23z, obj-23z clone of obj-23): boot-rp4pro-23z.img
  d53189b6ae57dd78a78c3ce59ff48fe550cbe69c6f66ea831d8ced85d476bca4 (sum 17874681 B), own tarball
  mods/rp4pro-mods-7.3.4-rp4pro-gb3e160facab8.tar.gz (vendor firmware, not in git). New scripts build23s.sh,
  run23s.sh, check23x.sh (23s|23z); build23.sh gains the 23z variant; series patches-run23/23z. Details and test
  steps: research/handoff-integrator.md "Images 23s / 23z". Disk 80 GB free after (wt-boot23z 1.8 GB + obj-23z).
- 2026-12-04 rocknix23 agent (no device commands, nothing flashed or pushed): ROCKNIX MT6893 rebuilt on the 23 kernel.
  New local branch rp4pro-rocknix23 (wt-rocknix23) = rp4pro-boot23 585117b26 + da010b95d (pick of 06fa1bf09, fan one
  zone); copy kernel/rocknix23/0001. Config from obj-23 + rocknix23.fragment (mkconf23.sh, OrbStack VM): identical to
  the committed linux.aarch64.conf (mode=1, UFS blacklist, schedutil default), so the ROCKNIX tree is unchanged.
  Tarball 9e0181b6 -> VM /build/in; run-build.sh now takes the kernel tarball/version from env. Two failed tries:
  box86 (AUTOREMOVE=yes deletes the arm build dir box86's aarch64 install copies from; use AUTOREMOVE=no) and linux
  not rebuilt (env change does not invalidate its stamp; `scripts/clean linux` first). Final run THREADCOUNT=2 CML=3,
  ~45 min, rebuilt linux + the always-cleaned OS/32-bit packages + image. Outputs
  /Volumes/rp4build/rocknix-mt6893-out-23/: img.gz 3a953b51..., boot_a ada5beaf... (kernel 19930098 + ramdisk 48 B
  = 19.01 MiB), KERNEL 9733ed2f..., SYSTEM 1fb8f3ea...; uname 7.3.4-rp4pro. VM stopped (disk 6.4 GB free inside,
  lolbook 19 GiB free). research/rocknix.md s4.6a.
- 2026-12-04 session 2 end: 23s (1bd5e2ff), 23z (d53189b6) and ROCKNIX-on-23 built and checked (agents a3a95f1, 1bf43ba). STATUS plan now 23 -> 23s -> 23u -> 23z. RESUME.md final.
- 2026-12-04 session 3 (owner present, go given): flashed boot-rp4pro-23.img cd5ae8ad to boot_a via mtkclient (preloader after sysrq b from 21v; one power hold to boot). Boots: uname 7.3.4-rp4pro-g585117b2665c, rp4pro=firstboot23, mode=1, three policies schedutil fast_switch 1, 28.8 C. Copied the 23/23u/23z module tarballs + .sha256 into rootfs/v11 (sha256 OK).
- 2026-12-04 run 23 on hardware (captures research/captures/run23/): cpufreq-fan.md s8 steps 1-8 PASS. status: mode 1, schedutil fast_switch 1 on all three policies, 28.8 C. LL load 4 thr: 2000000/2000000; L 1 thr: 2600000/2600000 (61 C); B 1 thr: 2600000/2600000 (59 C); each back to minimum L/B after; bench 0 = 5.76 s with no setspeed; 8 threads: helper guard tripped at 80.7 C within 1 s (as designed), schedutil restored with 'cft sched'. Idle LL hovers 1250-1350 MHz in busybox (sampler shell). rp4-modules sha256 ok (36 modules, 12 firmware), netroot v11 -> Debian, sway + RetroArch up, /sys/class/leds empty, battery 98 %. Optional 95 C kernel-trip run not done.
- 2026-12-04 SD card staged (owner go; ssh mode from netroot Debian on 23, card stayed in): stage-card.sh init --apply with rootfs v11 (405cd1c4) + 23's modules tarball, persist.img 4096 MiB ext4 STORAGE, bootstate.bin, boot.conf (ROOTFS=rootfs-v11.squashfs, DELAY=15, VERIFY=first), .nomedia; all under /mnt/sd/rp4pro only, copies verified, card back read-only, 10600 MiB free after. persist.img contiguity not checked by the script (handheld checks at boot). Mario Kart 64 attract demo on 23 before that: B at 2600 MHz in 18/27 samples, hottest 41.5 C, fan off, 0 GPU faults (run23/13-play.txt). Added the handheld's netroot ssh host key for 10.55.0.1 to the Mac's known_hosts (fingerprint matched over the console).
- 2026-12-04 flashed boot-rp4pro-23s.img 1bd5e2ff to boot_a (owner go; mtkclient caught the preloader after sysrq b with no button, one power hold to boot). Boots: firstboot23s, release g585117b2665c, banner 'sdboot: card is staged', 'SD boot in 15 s', /tmp/hold placed at 10.9 s -> 'hold: SD boot skipped'. rp4-sdboot status: boot.conf + bootstate (RP4BS1 at mmcblk0p1 offset 91924594688) OK; persist.img NOT contiguous: rp4-sdmap 'block 7617536 -> 188063744, expected 187158016' (512 B blocks: first 3719.5 MiB contiguous, then a 442 MiB jump). Captures research/captures/run23s/.
- 2026-12-04 SD card, persist.img fragmentation: owner freed ~39 GB on the Mac (card in a reader, volume 'Untitled') and deleted the old persist.img; a fresh 4 GiB persist.img written from the Mac (dd, sha256 matched on re-read after the owner knocked the reader loose during the first compare; diskutil verifyVolume OK) was WORSE on the handheld: rp4-sdmap 'block 998144 -> 192752128, expected 189833984' (only 487 MiB contiguous; macOS starts in a small hole; macOS exFAT has no F_LOG2PHYS, so contiguity cannot be checked on the Mac without root). Owner: 'just wipe the card if you need to'. WIPED: /dev/mmcblk0p1 (SD128, 249704448 sectors, partition table untouched) formatted on the handheld from netroot Debian with exfatprogs 1.2.9 mkfs.exfat -c 128K -L RP4SD (binary copied from the OrbStack trixie VM to /tmp), fsck.exfat clean, 121921 MiB free. Old geometry was the same 128 KiB clusters. Lost: all ROMs on the card (reload set: /Volumes/rp4build/rom-sample/rom-sample.tar, 208 files; full set on the owner's z440). First mkfs try failed 'Device or resource busy': the initramfs stage's /mnt/sd mount stays alive, hidden under the old rootfs, after netroot's switch_root (same superblock as Debian's mount), so umount in Debian does not release the device; workaround: reboot, touch /tmp/hold, umount /mnt/sd in busybox BEFORE usbnet/netroot. Plain sysrq-b reboot from 23s boots by itself (no power hold). Static rp4-sdmap rebuilt in the VM and put at /usr/local/bin in the netroot Debian for the script's contiguity check.
- 2026-12-04 ROM sample reloaded onto the wiped card: stage-card.sh --ssh init --apply on the fresh exFAT (persist.img contiguous: rp4-sdmap /dev/mmcblk0p1 491520000 4294967296), then tools/sd-install/push-files.py (new: 32 MiB chunks over ssh with retries, sha256 read-back after drop_caches): ALL 200 FILES VERIFIED, 8898.5 MiB, card read-only, 108454 MiB free. A first single 'tar | ssh' stream died at ~1.5 GB (sshd: 'message authentication code incorrect'); its remote cleanup (sync; remount ro) finished late and made the first push run fail with 'Read-only file system'. The push needed 17 ssh retries: 'Permission denied (publickey)' (client -v: 'Server accepts key' then rejected = signature check failed on the handheld) and 'Connection reset by peer'. NOT the link: handheld /proc/net/snmp Tcp InSegs 3.78 M, InCsumErrors 0, InErrs 0; Mac 0 bad checksums. Superseded build trees deleted: out-rp4pro/obj-20g 21a 21v 22 22s 22u (images kept), 111 GB free; rom-sample/x temp removed (tar kept).
- 2026-12-04 CPU glitch hunt on 23s (netroot Debian, schedutil): tools/stress/cpucheck.py (long bursts, 60 s, 8 pinned processes): 0 wrong. Tiny bursts (3 ms sleep): cpu4 process died with hashlib 'ValueError: no reason supplied' (an OpenSSL EVP call returned failure with an empty error queue). tools/stress/cpucheck2.py + abtest.sh (240 s legs, 2 ms sleep, 32 digests per burst): schedutil leg 1: cpu4 1 exception in 87636 bursts, other CPUs 0 (610 k bursts total); performance leg: 0 in 764 k bursts; schedutil leg 2 + ssh login A/B running. Captures research/captures/run23s/11..13.
- 2026-12-04 FIRST SD BOOT (23s 1bd5e2ff, card wiped + staged today): reboot, /tmp/hold, rp4-sdboot status clean (bootstate at mmcblk0p1 491388928, persist 491520000 4294967296), then rp4-sdboot by hand: sha256 ok rootfs-v11.squashfs (8.6 s for 458 MiB), modules from the card (sha256 ok, 36 modules, 12 firmware), e2fsck -p persist.img rc=0, 8 persist dirs, switch at 64 s -> Debian 13, sway kiosk + RetroArch up, sound card rp4pro, /storage = /dev/loop1 3952 MiB, env NAME=rootfs-v11.squashfs STATE_EXT=@/dev/mmcblk0p1:491388928:4096, rp4-sdboot-ok finished after 30 s, bootstate 'rootfs-v11.squashfs 0 1 1'. Host key SHA256:AkN4ld4zaMjdKUun/QkgKRVyet3T+8NGXjZXrtkshnk (for the persistence check). Glitch investigation handed to a Fable subagent (research/cpu-glitch.md); ssh login A/B after the copy: 0 failures in 1000 logins under both governors.
- 2026-12-04 SD boot persistence (23s): owner changed 'the theme' in RetroArch, then 'sync; systemctl reboot' with no hold -> second boot came up by itself after the countdown (uptime 125 s at check), /root/persist-test and the ssh host key (SHA256:AkN4ld4z...) survived, bootstate confirmed. BUT RetroArch looked wrong (owner: fallback font, icons black boxes, controller dead, touch works): its retroarch.cfg in the persistent /root upper had been rewritten at start as 111980 B of built-in defaults (audio_driver pulse, assets/cores/autoconfig under ~/.config/retroarch; 64 differing lines vs the good file; copy kept as /root/retroarch.cfg.boot2-bad on the card), i.e. RetroArch found an empty or unparseable config at the start of boot 2 (INF). Not reproduced: restoring the shipped 3033 B seed -> RetroArch saves a good 112092 B config at start (GameMode key); 8 kiosk stop/start cycles and one more 'sync; systemctl reboot' with the kiosk running (file inspected from busybox via rp4-sdmap loop + ro mount before Debian started) left it intact; systemctl stop kills RetroArch without an exit save (so settings changed in the menu are lost unless RetroArch quits by itself). Third SD boot (rp4-sdboot by hand after the inspection): good config, kiosk normal. Open: what the owner's menu action + reboot did to the file (RetroArch writes the config in place, not atomically).
- 2026-12-04 SD boot persistence check PASS (23s): owner changed the Ozone color theme (1 -> 3) and used RetroArch's own Restart; watcher (run23s/20-cfgwatch.txt) shows the config saved in place by the same pid, 112138 B, alsa/assets intact; 'sync; systemctl reboot' with no hold -> boots to the kiosk by itself (uptime 124 s at check), theme 3 and md5 8fb6e0f37c57 unchanged, no re-save at start, bootstate 'rootfs-v11.squashfs 0 1 1'. Owner confirms the theme held.
- 2026-12-04 23s rescue + repro: VOL- held at the banner -> 'VOL- held: SD boot skipped' (8.22 s), busybox shell. Config-loss repro attempts: (1) owner changed the theme without restarting RetroArch, 'sync; systemctl reboot': config on the card intact (md5 8fb6e0f37c57, theme 3 = last saved; the unsaved change is dropped, as RetroArch only saves on its own quit/restart); (2) shipped seed restored, RetroArch up 200 s, reboot: intact (112092 B, md5 665d26cc1a25). The one empty-config boot stays unexplained; passed to the glitch agent as a possible read/parse failure. Theme-3 config restored from busybox (loop mount of persist.img). /root/wifi-add.sh placed in the persistent home (reads the passphrase with echo off, save_config).
- 2026-12-04 CPU glitch investigation (Fable subagent, offline; no device commands, nothing pushed, no image): read the driver, run 21v/23/23s captures, vendor 4.19 cpufreq/EEM/thermal source, OpenSSL 3.5 / CPython 3.13 / OpenSSH 10.0 source; cause NOT determined. Results in research/cpu-glitch.md s5 (failure = EVP SHA-512 returning 0 on wrong context memory; no DVFS A/B exists; ranking; device plan T0-T6). New in tools/stress/: glitchprobe.c (static binary /Volumes/rp4build/out-rp4pro/glitch/glitchprobe, sha256 d7374045...6320), glitchctl.sh, sigloop.sh, loginloop.sh, railwatch.py, mcupm-vmargin-diag.patch (diagnostic, apply-checked and compile-checked only). Tools tested in the OrbStack VM only. FINDINGS P15-P23 added by the main session.
- 2026-12-04 Wi-Fi on the SD-booted 23s: owner gave the passphrase in chat and asked me to enter it (not written to any repo file); networks 'roflmayo 5ghz' (priority 5) and 'roflmayo' added with wpa_cli, connected at 5260 MHz, -49 dBm, 192.168.8.237, save_config OK into the persistent /etc/wpa_supplicant (file mode fixed 644 -> 600); ssh over Wi-Fi works (host key AkN4ld4z... matched).
- 2026-12-04 Wi-Fi persistence PASS on 23s: after 'systemctl reboot' (no hold) wpa_supplicant associated with 'roflmayo 5ghz' 16 s after systemd start from the saved config, ssh over Wi-Fi works, same host key. The DHCP address changed (192.168.8.237 -> .238): /etc/machine-id is not persistent on the SD system, so networkd's DHCP client id changes each boot (follow-up: persist machine-id). Follow-ups for rootfs v12 / init: kiosk should make RetroArch quit cleanly on stop (settings are lost otherwise), keep a config backup; netroot-switch should umount /mnt/sd before switch_root (SD3).
- 2026-12-04 23s VOL+ rescue PASS: 'VOL+ held: netroot instead of the card' (13.12 s), usbnet came up. 23s testing complete. Owner: the Debian userland is only a kernel test vehicle, ROCKNIX is the target; userland follow-ups dropped. STATUS.md rewritten for session 3.
- 2026-12-04 flashed boot-rp4pro-23u.img c35cad54 to boot_a (owner go; mtkclient caught the preloader after sysrq b, one power hold to boot). Boots: firstboot23u, release ge8d071250667, 'xHCI platform device register success', 'set role : device (phy_host_mode 1)', gadget console up (T0).
- 2026-12-04 run 23u: usbnet ecmlog + rp4-modules from http (sha256 ok, 38 modules) + netroot OK, but NO SD card, touch or battery on this image: i2c5 (MT6360 bus) never probes (FINDINGS U1). Root cause from source (U2): i2c-mt65xx's optional 'vbus' bus regulator resolves, through of_get_child_regulator(), to the vbus-supply we added in the descendant tcpc node. No ftrace / dynamic debug in the kernel (re-probe via drivers_probe gave no message). Host-mode test (card reader) not possible on c35cad54; fixed image 23u2 to be built.
- 2026-12-04 flashed boot-rp4pro-23z.img d53189b6 to boot_a (owner go; one power hold). Boots: firstboot23z, release gb3e160facab8. suspend.md s8.3 step 0: mem_sleep '[s2idle] deep', state0-4 with 1-4 disabled, broadcast mtk-clkevt, sleep_guard N, MCUPM mbox3 0/0/0/0/1 (TASK_STA 1), SPM baseline 0x634/0x640/0x638/0x17c = 0. Step 2 (busybox, cable IN, uptime 130 s, tools/stress/ztest.sh 20 4 0: console_suspend N, sleep_guard 1, state4 enabled on all CPUs, wakealarm +20, echo freeze): devices suspended cleanly (pstore console ends at 140.82 s after the noirq phase, last line mtk_paris_pinctrl_suspend returned 0), then NOTHING: no RTC wake at 20 s, no watchdog reset at 31 s, USB gone for 2+ min; the handheld then rebooted (owner; whether by itself or after a key press to be confirmed). Previous-boot pstore had heavy bit errors (ECC 2919 corrected, 373 unrecoverable blocks). After the reboot the SPM registers are at the baseline. Captures research/captures/run23z/.
- 2026-12-04 image 23u2 built + checked (Fable agent; NOT flashed, nothing pushed): rp4pro-boot23u2 = 23u + 1e6341cb7 (TCPC supply renamed vbus -> otg-vbus in usbc.dtsi + tcpci_mt6360.c, fixes U1/U2: i2c-mt65xx took the tcpc vbus-supply for its bus regulator) + 1555fa8b6 (firstboot23u2); wt-boot23u, obj-23u rebuilt in place; boot-rp4pro-23u2.img cafe73bb (17875731 B = 17.048 MiB, 8338669 B under 25 MiB), rel 7.3.4-rp4pro-g1555fa8b6e3a, tarball rp4pro-mods-7.3.4-rp4pro-g1555fa8b6e3a.tar.gz 56aa379c (also in rootfs/v11); check23x.sh 23u2 PASS; series patches-run23/23u2. Image hash and served tarball re-verified by the main session.
- 2026-12-04 expdb read after the failed 23z sleep (mtk r expdb, read-only; /Volumes/rp4build/expdb-23z-sleep1.bin + .txt, not in git); sleep analysis handed to a second Fable agent (suspend.md s9 to come).
- 2026-12-04 flashed boot-rp4pro-23u2.img cafe73bb to boot_a (owner go; from the preloader, two power holds). U1 fixed on hardware (FINDINGS U3). Netroot Debian, Wi-Fi from the card's saved conf (192.168.8.239), T1 + T2 PASS. T3 (owner unplugged the Mac, plugged a USB-C microSD reader; LED on): attach/detach loop every 480 ms (U4) because the TCPC ALERT_MASK lacked the power-status bit; setting it by hand (i2cset 0x12 = 0x7f) made host mode work: reader enumerated, 300 MiB read at 17.4 MB/s, stable (U5). Read-only on the owner's spare card (128 GB microSD, a Windows installer stick; owner: can be wiped). One more glitch-class event seen: Mac ssh 'ssh_dispatch_run_fatal: ... incorrect signature' over Wi-Fi on 23u2 with no copy running (host-key signature made on the handheld was wrong).
- 2026-12-04 ROCKNIX card prepared (owner go: 'the sd card can be wiped'): the owner's spare 128 GB microSD (was a Windows installer stick), sitting in the USB-C reader on the handheld's port in host mode (23u2 + the manual alert-mask fix), written from the handheld with tools/sd-install/write-usb-image.py (new: 32 MiB ssh chunks over Wi-Fi with retries, guard that /dev/sda is the USB disk; first/last 8 MiB zeroed first): ROCKNIX-MT6893.aarch64-20261204.img (2198863872 B, sha256 3aba6d06...) at 7.2 MiB/s, 0 retries, direct-I/O read-back sha256 identical; partitions sda1 vfat ROCKNIX 2G, sda2 ext4 STORAGE 32M. rp4pro/post-flash.sh.debug copied to /post-flash.sh on the FAT (ACM console in the ROCKNIX initramfs). The ROM card (RP4SD, in the slot) was not touched. Unpacked image kept at /Volumes/rp4build/rocknix-card/rocknix.img (2.2 GB, delete after the first boot).
- 2026-12-04 23u2: after the host session (reader unplugged, Mac plugged back): TCPM back to sink/device with a PD contract, but the gadget stays 'not attached' and the Mac does not enumerate the handheld (run23u2/10-back-to-mac.txt); passed to the 23u3 agent. Rebooting over Wi-Fi for the UFS read-only test.
- 2026-12-04 UFS stage 1 (read-only) on hardware, image 23u2, busybox stage: rp4-ufs-ro loads the four modules with the lock; 3 LUs, all ro; GPT 60 partitions; 12 of 12 reference hashes match (boot_a = flashed image; boot_b dtbo_a lk_a lk_b vbmeta_a tee_a scp_a sspm_a gz_a + both boot LUs = Android dumps); 0 'refused opcode'. FINDINGS UFS1/UFS2. First mainline access to the internal storage: PASS. Stage 2 (writes) not started.
- 2026-12-04 run 23z analysis + image 23z2 (Fable agent, offline; no device commands, nothing pushed, NOT flashed): final reset was an MT6359 power-key long-press power cycle about 47 s after the freeze (preloader POFFSTS 0x40, powerkey down 896 ms; owner to confirm any key press), handheld back after about 85 s; TF-A disables TOPRGU on SPM entry so the sleep guard cannot fire there; TF-A does not do the MCUPM handshake and mainline never did; whether the SPM slept is unknown. suspend.md s9 (Z1-Z12, test ladder). tools/stress: ztest.sh v2, zidle.sh, zmcupm.sh. rp4pro-boot23z2 = 23z + 53f34cd98 (cpuidle_psci.s2idle_trace) + 1c6d5af52 (timer_mediatek.s2idle_wake_ms) + 65266e09c (firstboot23z2), wt-boot23z, obj-23z rebuilt in place; boot-rp4pro-23z2.img c918de66 (17875555 B = 17.047 MiB, 8338845 B under 25 MiB), rel 7.3.4-rp4pro-g65266e09c5cc, tarball 69606b36 (also in rootfs/v11); check23z2.sh PASS; series patches-run23/23z2. Image hash and served tarball re-verified by the main session.
- 2026-12-04 image 23u3 built + checked (Fable agent; NOT flashed, nothing pushed): rp4pro-boot23u3 = 23u2 + ada800523 (tcpci_mt6360 ALERT_MASK 0x007f: power-status alert unmasked, fixes U4) + 5caea0de0 (mtu3_stop keeps the gadget pullup request: gadget back after a host session) + 27f391f8a (firstboot23u3); wt-boot23u, obj-23u rebuilt in place; boot-rp4pro-23u3.img 82ec942d (17874513 B = 17.046 MiB, 8339887 B under 25 MiB), rel 7.3.4-rp4pro-g27f391f8a060, tarball rp4pro-mods-7.3.4-rp4pro-g27f391f8a060.tar.gz 64ac72bf (also in rootfs/v11); check23x.sh 23u3 PASS; series patches-run23/23u3; test plan usb-host-dp.md s8.5. Image hash and served tarball re-verified by the main session.
- 2026-12-04 glitch test T0 started on 23u2 (netroot Debian, USB ECM): tools/stress/t0.sh = copyload.py (rocknix.img written to /mnt/sd/glitchtmp in a loop, removed at the end; card remounted rw for the run) + loginloop 600 on the DEBUG3 sshd + glitchprobe legs; captures research/captures/glitch1/. rp4-ufs-ro off before netroot returned cleanly (0 sd disks).
- 2026-12-04 owner on the 23z reboot (Z3): not sure, 'my finger may have slipped'. Treat the final reset as a power-key long press (as the PMIC log says); nothing points at another PWRKEY source.
- 2026-12-04 glitch T0 result (23u2): logins 22/600 failed under the copy load, all 'incorrect signature' in the DEBUG3 sshd; glitchprobe 22 events, 20 on cpu2 + 2 on cpu5 (FINDINGS P24/P25). T0 leg b restarted three times because its ssh session died (the glitch) and the wrapper retried; legs c skipped, t0.sh stopped by hand at 19:31, probe log fetched from the handheld. tools/stress/t12.sh started 19:32 (T1 load parts, T2 fixed OPPs / floors, T4 THP; probe runs under nohup on the handheld). Stale acmklog processes from earlier runs were still appending to old klog files (run23, run23s, run23u): killed, those files restored from git, one fresh logger -> captures/glitch1/klog.txt.
- 2026-12-04 19:35 bookkeeping pass (owner: 'prepare for compaction'): STATUS.md rewritten from checked state (image hashes, served tarballs, obj trees, disk 117 GB, device kernel release), RESUME.md rewritten, memory updated. Found: origin/main (PUBLIC) was already at 87c54a7 by a 'git push' logged in this clone's reflog at 19:15:53; the main session ran no push and no subagent transcript contains one. The Wi-Fi passphrase is in no repo file (grep); the SSID and the wlan MAC are in LOG/STATUS/captures (the MAC already was in older public captures).
- 2026-12-04 19:50 owner note: in emulation the audio seems to drift out of sync and the frame rate drops; owner had suspected governor tuning. Main session: likely the missing capacity-dmips-mhz (P22) and schedutil ramping vs the stock pins/floors (P1, P2), not the data-corruption glitch. Owner: look at it after the glitch; the core capacity values definitely need to be dealt with. Recorded in STATUS (Open, Next 1a). Also T12 so far: all seven T1 legs fail (1-5 of 600 logins, 2-11 probe events), events only on cpu1-3 (LL, vproc2 rail), including the no-load leg.
- 2026-12-04 20:01 glitch T1/T2/T4 done on 23u2 (tools/stress/t12.sh, 13 legs; FINDINGS P26-P28): fails with no load and with every load type; fails pinned at top (performance), mid and low; THP never = 0 login failures + 0 probe events (only clean leg), THP always after it fails again. Card back to ro, glitchtmp removed, governors restored. 20:03 started tools/stress/t4rep.sh (THP never/always x3 alternating, no load, card stays ro; progress captures/glitch1/T4r-progress.txt). 19:57 Fable 5.2 high agent started on image 23v = 23u2 + extended vmargin diagnostic (LL/L/B/CCI mask, run-time switch if the stock EEM update path is clear), owner OK for the voltage bump and the 22s control image; owner: do not repeat how to view job output, they ask (memory updated).
- 2026-12-04 20:14 T4 repeat done (FINDINGS P29): THP never fails like THP always (3 legs each), so THP is out and single clean legs do not count. 20:14 image 23v built + checked by the Fable agent (NOT flashed, nothing pushed): rp4pro-boot23v = 23u2 + c86fd6b09 (vmargin diagnostic: N steps of 6.25 mV per domain mask LL/L/B/CCI, capped at each domain's OPP 0 voltage, default 0 = stock words; run-time switch through debugfs mtk-mcupm-cpufreq/vmargin using stock cpuhvfs_update_volt()'s sequence: table voltage fields, then 1 to CSRAM +0x300 + 4*domain) + ef8c92ad3 (firstboot23v); boot-rp4pro-23v.img 2be8a7e3, release 7.3.4-rp4pro-gef8c92ad3486, tarball served; obj-23u now holds 23v; plan research/cpu-glitch.md s6, tools/stress/t6v.sh. What the firmware does with the +0x300 flag is unverified. 20:17 flashed control image 22 (8e7f44b2, mode=0, never on hardware before) to boot_a, owner go ('i am fine with the voltage bump and the control image', 'i am ready whenever you are'); the sysrq reboot passed through the preloader and mtk wrote without a power hold; log captures/run22c/00-flash22.log. Note: ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img no longer exists (Downloads changed 16:42); the flashes since then worked without it because the handheld enters preloader mode with DRAM up; a BROM-mode recovery would need the file again.
- 2026-12-04 20:23 image 22 first boot on hardware: kernel 7.3.4-rp4pro-g10ac23bdb85b up, console OK, panel adopted, backlight 255, but blank lit panel with the display underflow storm (OVL0 frame underflow / RDMA0 abnormal, cnt 4713 at 80 s; same as 21a/20g on 12-03 after a warm boot). Not specific to image 22. Powering off (sysrq-o timer) for a cold boot before the control test, since the IRQ storm would pollute it.
- 2026-12-04 20:44 control T5 on image 22 (mode=0): 6/6 no-load legs fail (FINDINGS P30): not our DVFS. 20:47 tools/stress/fpcheck.c (new: v0-v31 pattern, register-only spin, compare) on image 22: cpu2 v31 zeroed 3588 times in 60 s = 60 Hz (P31). 20:50 root cause (P32): mediatek_v2/Makefile builds mtk_drm_crtc.o without -mgeneral-regs-only (inherited), GCC clears structs through v31 in the vblank/atomic paths, user tasks lose v31. Fix on local branch rp4pro-boot23f = 23u2 + e2c3a5ba4 (MSYNC_MIN_FPS compare in integers, flag restored; object has no SIMD insn) + 2603f9029 (firstboot23f); build23.sh/check23x.sh case 23f, run23f.sh; build started 20:52 (obj-23u rebuilt in place, no longer 23v). research/cpu-glitch.md s7. Image 23v (vmargin) is moot for this fault and stays unflashed.
- 2026-12-04 21:00 flashed image 23f (32470d91, release 7.3.4-rp4pro-g2603f9029710, checks PASS, vmlinux SIMD scan: no mtk_crtc/mtk_drm function left, tarball served) to boot_a, owner go ('yes'); log captures/run23f/00-flash23f.log. Handheld on the preloader, waiting for the owner's power hold.
- 2026-12-04 21:18 image 23f on hardware (FINDINGS P33): fpcheck 60 s = 0 events on 8 CPUs; t7fix.sh 6/6 legs clean (3600 logins 0 failures, 0 probe events). The compute glitch is fixed by e2c3a5ba4. Open: this boot and the one before it (both 23f) came up with the blank lit panel + OVL0 underflow storm from 1.54 s (also image 22's first boot tonight; its second boot after sysrq-o + auto power-on was fine); owner asks whether the sysrq-o + USB auto power-on is a cold boot at all (PONSTS/POFFSTS read 0, unknown). Next: true cold start (cable out), then count storms over several boots of 23f vs 23u2.
- 2026-12-04 21:27 image 23f second boot (owner: cable out, power off, power key, cable in): panel fine, 3 underflow lines only, TOPSTATUS 0x2; netroot, sway up; fpcheck 120 s = 0 events on 8 CPUs (captures/run23f/02-fpcheck-120s-boot3.txt). Glitch closed (P32/P33). Blank-panel storm recorded as P34 (open).
- 2026-12-04 21:33 storm count (P34): 6 warm reboots of 23f with the cable in: boot 1 (sysrq-b out of netroot Debian with sway) STORM (owner: white screen), boots 2-6 (from busybox) ok. 21:35 image 24 built + checked (NOT flashed): rp4pro-boot24 = 23u3 + 0d9a1a139 (display fix, = 23f's e2c3a5ba4 by patch-id) + 80eb6d48e (capacity-dmips-mhz 227/876/1024 from the stock live.dts, in mt6893-retroid-rp4pro-cpufreq.dtsi; verified in the built dtb) + 2903472ba (firstboot24); boot-rp4pro-24.img 46bcc167, release 7.3.4-rp4pro-g2903472bacbf, tarball served; build23.sh/check23x.sh case 24 (check now also wants a SIMD-free mtk_drm_crtc.o), run24.sh, patches-run23/24. obj-23u holds 24.
- 2026-12-04 21:38 flashed image 24 (46bcc167) to boot_a, owner go ('yes'); log captures/run24/00-flash24.log.
- 2026-12-04 21:55 image 24 on hardware (first boot after the flash from the busybox stage: panel fine, consistent with P34): cpu_capacity 174 x4 / 876 x3 / 1024; fpcheck 30 s 0 events; USB-C s8.5 with Wi-Fi ssh (Wi-Fi config copied on the device from the card's persist.img, never read out): T0-T4 and T6 PASS (FINDINGS U15, U16), T5 FAIL: xHCI host controller dies 13 s after the first unplug, second host session finds no device (U17). Captures research/captures/run24/. Handing U17 to a Fable agent.
- 2026-12-04 22:05 image 24, emulation check with the owner playing a PSP game: with schedutil alone the big clusters idle at 437-700 MHz and cpu7 at 659 MHz, GPU mostly at 350 MHz (FINDINGS P35); stock-like CPU floors set live -> owner: 'much better' (P36). A PSP internal-resolution change in RetroArch left the game viewport offset (grim screenshot over Wi-Fi ssh: compositor fine, core viewport wrong); fixed by kill -9 of retroarch (owner go) so the option was not saved. Fable agent started 21:57 on U17 (xHCI dies after the first unplug; image 25 = 24 + fix), still running at 22:08. tools/stress/gamesample.sh (new) = residency + thread placement sampler.
- 2026-12-04 22:12 bookkeeping pass before compaction (owner: 'we need to prepare for compaction'; GPU floor test deferred to after it): STATUS (device = image 24, session 4 results, next steps), RESUME rewritten, FINDINGS P35/P36, memory updated. build23.sh/check23x.sh are left uncommitted in the working tree: they hold the 23f/24 cases plus the USB agent's in-progress case 25 (with run25.sh, patches-run23/25); commit them when the agent reports.
- 2026-12-04 22:05 after compaction. Owner: N64 also "much more stable" with the hand-set CPU floors (P36). Stock GPU floor (P1, research/perf-modes.md): Normal 492 MHz, Performance 675, High = max (836 on this unit), screen off 492; ours idles at 350. Owner ruling: after the running xHCI agent, no more Fable agents; subagents = Opus 5.5 high (RESUME, STATUS, memory updated). PS2 test ROM stored for later: /Volumes/rp4build/rom-sample/PS2/ (Gran Turismo 4 Spec II mod v1.10 ISO, 3683418112 bytes, sha256 6a3484b9...1704b2 equal to the owner's download; not on the z440, not on the handheld yet).
- 2026-12-04 22:08 GPU floor set live on image 24 over Wi-Fi ssh: /sys/class/devfreq/13000000.mali/min_freq 350000000 -> 492000000 (stock Normal), cur_freq 492 MHz at once; CPU floors 1350000/1335000/1370000 still in place. Lost on reboot. Owner to judge PSP/N64.
- 2026-12-04 22:17 PLAN.md written (order of the remaining kernel work for the next thread: gate = image 25, then blank-screen count, sleep ladder, storage writes, mic / video out, ROCKNIX). Gran Turismo ISO copy to the ROM card (Roms/PS2) started over Wi-Fi with tools/sd-install/push-files.py. Mic: Opus 5.5 agent (medium, owner's call for this one) started on branch rp4pro-mic in a new worktree /Volumes/rp4build/wt-mic, patch + compile check only. Image 25: the Fable agent rebuilt it with a reworked fix (6fa76670); its own check failed on the call order in the unplug path, agent still working.
- 2026-12-04 22:19 USB agent (Fable, the last one) reported; reviewed: image 25 832198a4 / rel ga1a8f38115a8 / check25.log "25 checks PASS", 0 FAIL; branch rp4pro-boot25 = 24 + 25d6cb8d5 + a1a8f3811, 5 files, mtu3 only (read the diff: unregister first in the device case, register last in the host case, module parameter host_unregister). Recorded U18 (cause), U19 (build). Agent files committed: build23.sh, check23x.sh, run25.sh, patches-run23/25, usb-host-dp.md s9, handoff-integrator.md "Image 25". Not flashed yet (owner go needed). Owner ruling: internal drive is not to be wiped, ROCKNIX boots from SD, storage only needs a works/does-not-work proof -> PLAN.md 3 rewritten, memory internal-storage-no-wipe.
- 2026-12-04 22:24 GT4 ISO on the ROM card verified (push-files.py: ALL 1 FILES VERIFIED, sha256 read back; card ro). Flashed image 25 (832198a4) to boot_a, owner go ('yes'); this time out of the Debian desktop with a clean 'systemctl reboot' instead of sysrq-b (data point for P34); log captures/run25/00-flash25.log.
- 2026-12-04 22:39 image 25 on hardware: owner 'kernel booted correctly' after the clean reboot (panel fine). Busybox stage: second read-only UFS pass PASS (rp4-ufs-ro lock OK, 3 LUs ro; 12 hashes: 11 equal to captures/ufs1, boot_a = 832198a4 = image 25; captures/run25/01, 02). netroot Debian, Wi-Fi from the card's saved config (copied on the device, never read out), ssh host key checked against the console. USB test T0-T9 PASS (FINDINGS U20): the U17 failure is fixed. fpcheck 60 s 0 events. Mic agent (Opus, medium) reported: branch rp4pro-mic (wt-mic, on 24) 4 commits, compile-checked only; next: image 26 = rp4pro-boot25 + mic series.
- 2026-12-04 22:41 image 25: CPU floors 1350000/1335000/1370000 and GPU floor 492 MHz set by hand again (lost at the reboot). Image 26 (25 + mic series) handed to an Opus 5.5 high agent (build + check only).
- 2026-12-04 22:48 owner playing on image 25 (PS2 try): asked for the GPU floor at 675 MHz (stock Performance); set live, CPU floors unchanged. Sample before: cpu7 at 2600 MHz in 7 of 10, GPU at the 492 floor in 10 of 10, hottest zone 68.9 C.
- 2026-12-04 22:49 GT4 Spec II on image 25 (ARMSX2 core), floors 1350/1335/1370 + GPU 675: owner 'it has bursts of full speed'. Sample captures/run25/30-gt4-sample-1.txt: GS thread 61 % of a core and always on cpu5 (cluster at its 1335 MHz floor 72 % of the time), EE 'CPU' thread 26 %, MTVU 19 %: sum about one core, no thread saturated = threads waiting on each other, so schedutil sees low per-thread load and keeps the clocks down. GPU at the 675 floor in 98 of 101 samples. Next: stock Performance-mode CPU minimums 1725000/2507000/2600000 set live.
- 2026-12-04 22:53 GT4 with stock Performance CPU minimums (1725000/2507000/2600000) + GPU floor 675: owner 'much better, mostly full speed now', but the fan runs full blast while the case is not warm and drops to nothing the moment the game is paused. Cause: the fan steps are tied to the CPU/GPU die sensors at 50/60/70 C (pwm 77/140/255, mt6893-retroid-rp4pro-fan-pwm.dtsi); the die jumps past 70 C within a second under load. Stock has no automatic curve: the fan is a user setting (QUIET 30 %, SPORT 50 %, cpufreq-fan.md s1). Live change: active trips 65/73/80 C on cpu-big0-3 and gpu0/1 (trip_point_*_temp is writable). TODO kernel: new trip defaults (and a slower response) in the fan dtsi; ROCKNIX: fan profiles.
- 2026-12-04 22:56 GT4 fan/heat on image 25: with Performance CPU minimums the die sensors (cpu-big/gpu max) read 73-81 C at fan steps 65/73/80 (captures/run25/31), owner 'a little better, hardly'. With the fan held lower (steps 68/76/84, middle cluster minimum 2200) the die reached 82-85 C and the 82 C passive trip cut scaling_max_freq to 1740-2507 / 1938-2529 MHz (captures/run25/32): the heat is real, the fan is not over-reacting by much. Restored 1725/2507/2600 + fan 65/73/80. Contributing cause to check: cpuidle shows only WFI in use (cpu4: WFI 826114, cpuoff_b 0, clusteroff_b 0, mcusysoff 0), so idle cores never power down and sit at the cluster's high voltage; stock powers cores and clusters off through MCUPM (sleep plan steps R1/R2/M).
