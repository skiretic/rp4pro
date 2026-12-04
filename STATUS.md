# STATUS (current state only) - 2026-12-03 late evening, session 2 second compaction

## Device now
- boot_a = **boot-rp4pro-21dt.img** (f63960d6, 21d kernel + tiny ramdisk; boots). Previously 21a: **boot-rp4pro-21a.img** (bdabd86b, 21n minus UFS; stick fix, misc20, GPU fix). Running v11. 20g still good.
  See LOG 2026-12-03 night: 21c loops (rails not the cause), cold boot clears display underflow but not the loop state.
- **boot_b = STOCK Android boot** (restored from dumps/fw167-adb/boot_b.img). Active slot a.
- expdb header was zeroed (backup /Volumes/rp4build/expdb-backup-20261203.bin, full 128 MB).
- Rootfs to pair: v10 for 19/20g (377c35b7, GPU cap 350) or v11 (405cd1c4: no GPU cap, Doom, sshd key-only,
  rp4-charge 1500 mA, rp4-jack, volkeys mute + top HS 11, rp4-keys.py). Mac http.server on 8000 may be stopped: check
  `lsof -iTCP:8000 -sTCP:LISTEN`, serve with `--bind 10.55.0.2` only.

## IMAGE 21 BOOT LOOP: SOLVED (FINDINGS M18). LK panics when kernel_size + ramdisk_size > 26 MiB; pack the tiny
## ramdisk (pack16.sh <tag> obj-<V> initramfs-tiny.cpio). Recovery recipe below still applies to any LK loop.
- 21 and 21n (CPU DVFS off) boot-loop ~2-5 s after LK hands off, before the USB console. Afterwards EVERY image loops
  (20g, 17, 20g on boot_b), through warm resets and long press. Booting the stock Android kernel even briefly (until
  adb appears) clears it; 20g then boots. So 21n leaves persistent HW state (likely a PMIC/MT6360 regulator or register
  that LK/preloader do not reinit). Not CPU DVFS. pstore empty. Not the expdb restore (clearing it changed nothing).
- Suspects (new vs 19): UFS ro DT (UFS host on, VEMC/VUFS always-on), misc20 DT (MT6359 VIBR regulator-haptic,
  MT6360 LED sinks 2/3, ACCDET mode, battery BATADC), gamepad invert, CHOPIN quieting.
- Bisect agent running: analysis of boot-time regulator/PMIC writes + images 21a (21n minus UFS) and 21b (21n minus
  misc20), maybe 21c (one specific change). Do NOT flash anything built on rp4pro-boot21 except bisect images.
- Recovery recipe (works, ~1 owner button hold): while it loops, `mtk w boot_a dumps/fw167-adb/boot_a.img` (mtkclient
  catches the preloader window); owner holds power 10-15 s; Android kernel starts; as soon as `adb devices` shows it,
  `adb reboot bootloader`; `fastboot flash boot_a <good img>; fastboot reboot`.
- NEW: the RGU fastboot flag (devmem 0x10007024 = 0x40002003 + sysrq b, or WDT_SWRST 0x10007014=0x1209) no longer
  enters fastboot since the stock Android boot (LK boots normally). Use mtkclient or `adb reboot bootloader` from
  Android. Not yet understood.

## Verified working (today, images 19/20g + v10 unless noted)
- Display, sway + RetroArch kiosk, audio, gamepad, keys, fan auto (PWM 77 step at ~50 C), charging, SD ro, USB ACM+ECM.
- Watchdog + panic reboot; pstore survives sysrq-b/c (18+).
- Touch accurate in RetroArch (19/v10). Wi-Fi 2.4 GHz and **5 GHz** (separate SSID entry "roflmayo 5ghz", ch 52 DFS,
  600 Mbit/s, ping ok; cause was the SSID mismatch, not the driver). BT up. GPU cap service works.
- **GPU clock fix (20g): PSP GTA VCS 20 min uncapped, 1414 devfreq transitions up to 836 MHz, 0 faults** (root cause:
  mfg_sel park via the clk-mux notifier powered mfgpll off under the running GPU; fix retunes mfgpll in place).
- PSP 15 min at 350 cap, 60 fps (19). MK64 runs but not 60 fps at the 350 cap.
- Volume: mute rung (ADDA_DL_GAIN 0, owner-verified silent) + top capped at Headset Volume 11 (owner choice; stock max
  rattles the speakers). In the overlay (v11).
- Power-off unplugged stays off; s2idle RTC + power-key wake (CHOPIN-WAKEUP stack dumps are diagnostics, harmless).

## Open (besides image 21)
- Gamepad left stick X reversed at the driver (left = +1323, right = -1184; Y OK). Fix is in 21 (invert_x/invert_rx);
  right stick unverified. Until a working image has it, the RetroArch autoconfig swap is the live workaround
  (lost at reboot). Same bug reverses PSP/N64 steering.
- Audio: PipeWire mixer so two RetroArch instances can play; headphone volume shares the speaker cap.
- Boot logo artifact: colored lines while the Retroid logo is up, never on Android. Likely LK logo framebuffer not
  reserved in our DT. Owner will report exact timing.
- Video out: micro-HDMI port (stock Retroid driver drivers/misc/retrostation/hdmi.c) and USB-C DP (works on stock,
  owner saw it on video). Test target: owner's PM1562 portable USB-C monitor (two ports, ran bus-powered from a
  Pixel 8a; power it from its second port first). Plan: research/usb-host-dp.md 4.4.
- Deep sleep: suspend.md s8, branch rp4pro-sleep21 (4 patches, check build only). First test: busybox, USB unplugged,
  mtk_wdt.sleep_guard=1, rtcwake 20 s, check SPM regs 0x10006634/640/638.
- CPU DVFS: relaxed check built (18c, 21); not yet shown to work.
- UFS ro (18u), misc20 (18m), USB host (19h): untested. PONSTS readout useless. Doom (v11) not yet run.

## In flight (background agents; nothing touches the device)
- Bisect image 21 (see above).
- lolbook ROCKNIX: native arm64 Lima VM on the M1 Pro (`ssh lolbook`, LIMA_HOME=~/rp4build/lima, VM "rocknix",
  log /build/build-MT6893.log, ~/rp4build/poll.sh), `make MT6893` at step ~67/230. Kernel part provisional (21-based);
  swap in the fixed kernel later (only the linux package rebuilds).
- S922X local build STOPPED (owner; it ran under amd64 emulation after a native "C compiler cannot create
  executables" failure in the orb VM); its agent is writing up network-boot / SD-layout findings in rocknix.md.

## Boot / netroot recipe
- ACM helpers refuse unless the USB product is "RP4 Pro mainline console" (never write into the preloader port).
- Busybox: `usbnet ecmlog` (shell + live kmsg port); Mac: wait for en9 10.55.0.2, then
  `cd /Volumes/rp4build/rootfs/vNN && python3 -m http.server 8000 --bind 10.55.0.2` and
  `python3 tools/acm/acmklog.py research/captures/runNN/klog.txt`; then `netroot`; `python3 tools/acm/acmlogin.py
  '<cmd>'` logs in (root/rp4pro). In Debian restart the kmsg pump:
  `setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' &`.
- `touch /tmp/hold` within 15 s skips the module stage; `rp4-modules` runs it.
- Wi-Fi: rootfs is tmpfs, re-add networks after each boot via wpa_cli (2.4 GHz "roflmayo" prio 1, 5 GHz
  "roflmayo 5ghz" prio 5; passphrase typed only into device RAM, never in files or git).
- Never use `iw reg set` / wpa `country=` on images without the wifi19 fix.
- Use `timeout 40` around acmshot. pspsoak.sh needs rp4-keys.py on the device (in the v11 overlay).
- SSH over Wi-Fi (v11): key ~/.ssh/rp4pro_ed25519 on the Mac, key-only root login.

## How to drive it (no hands)
- Fastboot: from Android `adb reboot bootloader`; the busybox devmem flag route currently fails (see above).
- mtkclient: /Volumes/rp4build/mtkvenv (persistent; mfusepy stubbed, poke filename fix):
  `mtk w <part> <img> --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` catches the preloader window;
  then owner holds power 10-15 s. BROM: both vol keys while plugging in. `mtk da peek` crashes (xflash status).

## Images (/Volumes/rp4build/out-rp4pro)
- **22 (8e7f44b2) / 22u (c0894547): option B, built, NOT flashed.** 21n feature set (+ LEDs led@0-3 software) / + USB host
  (19h). Minimal embedded cpio + tiny ramdisk (sum ~17.05 MiB). Modules+firmware: copy out-rp4pro/mods/rp4pro-mods-<rel>.tar.gz
  (+ .sha256) into the served rootfs dir; `usbnet ecmlog`, then `rp4-modules`, then `netroot`. handoff-integrator.md "Images 22 / 22u".
- 20g (6ff84a2f) known good, on boot_a. 19 (658a48ac) good. 18 (9b9f18c6) good. 17 (ed57c67f) good before today.
- 21 (6556066f) / 21n (4997306c): BOOT LOOP + persistent state. Do not flash.
- 19h (d5d2b176) USB host test, 18u (916a56db) UFS ro, 18m (8e12c0ef) misc20, 18c (dc8e3dd6) CPU DVFS: untested;
  18u/18m carry the 21 suspects: do not flash before the bisect result.
- Rootfs v11 (405cd1c4) final, v10 (377c35b7), v9.

## Later
- Kernel fork: owner open to a skiretic fork of MT6891-Mainline/linux for the rp4pro branches (public; owner go
  required; GPL code only, no blobs).
- ROCKNIX userspace + fan profiles (port in rocknix/mt6893, kernel/rocknix*), permanent rootfs (after UFS), panel
  50 Hz, ARMSX2, USB 3, charging re-check on replug, stress/drain test tool (owner idea).
- Owner priority: all functions at stock first, then push. OC parked. PS2 later.

## Handoffs
- research/handoff-integrator.md (images 17-21), handoff-rootfs.md (v9-v11), per-area research/*.md, LOG.md.
