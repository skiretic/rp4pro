# STATUS (current state only) - 2026-12-03 evening, session 2 compaction

## Device now
- boot_a = **boot-rp4pro-18.img** (sha256 9b9f18c6..., rp4pro-boot18 g8730b00ab852, init v4, ramoops moved to
  0x200000000 = pstore FIXED). Sitting in the busybox stage (owner powered it on by key after the power-off test).
- Rootfs v9 (/Volumes/rp4build/rootfs/v9, sha256 9c112874...): Wi-Fi/BT auto (rp4-wireless), networkd wlan0,
  wpa_supplicant@wlan0, sway with libinput. Tmpfs overlay: Wi-Fi network must be re-added after each netroot
  (wpa_passphrase >> /etc/wpa_supplicant/wpa_supplicant-wlan0.conf, or SD /mnt/sd/rp4pro/wifi.conf).
- No http server running. USB cable currently unplugged (owner charging their phone); device on battery. Kernel branches LOCAL ONLY (origin is PUBLIC).

## Verified working (image 18 + v9 unless noted)
- Display, GPU panfrost (AArch64 page tables), sway + RetroArch kiosk, audio (incl. rp4-modules fix), gamepad, keys,
  fan/thermal, charging, SD ro, USB ACM + ECM.
- Watchdog + panic reboot; pstore: marker survives sysrq-b and sysrq-c (plain-text panic record).
- Touch: accurate in RetroArch with RA_INPUT=wayland + menu_pointer_enable + NO calibration matrix (sway
  map_to_output already follows transform 90). Overlay updated, goes into v10.
- Wi-Fi 2.4 GHz: connect, DHCP, internet. Country US effective (ch12/13 disabled). BT: hci0 up, scan.
- Power-off: USB unplugged -> stays off (PASS). USB attached -> charger boot back to Linux (stock behavior).
- Sleep: s2idle (WFI depth) RTC wake and power-key wake PASS; the ~10 trace lines per resume are the chopin
  CHOPIN-WAKEUP dump_stack diagnostic, not a WARN: harmless (suspend.md s7; confirm with grep CHOPIN next run).
- Remote control: rp4-keys.py, acmshot.py, pspsoak.sh (fixed: PPSSPP renames RetroArch to "Main"; kiosk parked
  on workspace 9), acmklog.py live kernel log over `usbnet ecmlog`.

## Open
- Video out: owner says the RP4 Pro has a micro-HDMI port (no cable yet); USB-C DP output works on stock Android (owner saw it on video). Stock runs a Retroid driver
  drivers/misc/retrostation/hdmi.c (dmesg.txt ~5140-5290, hdmi_hpd gpios in live.dts ~5623) plus a Playback_HDMI
  audio link; earlier usb-host-dp.md guessed the hdmi_hpd nodes were a sibling design. Re-check when DP work starts.
- Deep sleep: research done (suspend.md s8). Stock "mem" is s2idle + SPM via the cpuidle s2idle state; mainline never
  reached SPM (system timer unbound, no s2idle state hook). Branch rp4pro-sleep21 (4 patches, check build only, not
  packed). First test: busybox, USB unplugged, mtk_wdt.sleep_guard=1, rtcwake 20 s, verify SPM regs 0x10006634/640/638.
- Boot logo artifact (owner, 2026-12-03): colored lines on part of the panel while the Retroid logo is up, before the
  kernel starts; never seen on Android. Likely LK logo framebuffer memory not reserved in our DT, so Linux writes
  there and DRAM residue shows at the next power-on. Fix: copy stock DT framebuffer/logo reserved-memory node.
  Owner will report exact timing on next reboot.
- Gamepad: left stick X is reversed at the driver (timeline capture: left = +1323, right = -1184, up = -1276 OK).
  Live workaround on the device only (RetroArch autoconfig l_x +0/-0 swapped; owner confirmed MK64 steering good).
  Proper fix: driver invert_x (default on) in the next image; do NOT also swap the autoconfig. Right stick unchecked.
- Audio top step: stock max (rung 26) makes the speakers vibrate; owner settled on rung 20 (Headset Volume 11).
  Cap the ladder at rung 20 in rp4-volkeys. N64 (MK64) does not hold 60 fps at the 350 MHz GPU cap.
- Audio (owner ask 2026-12-03): volume curve so the lowest step is muted and the top step is loud but below speaker
  distortion (set a dB cap on the amp/codec path); add a mixer (PipeWire, as ROCKNIX) so a second RetroArch can play
  sound (test PSP instance got "Failed to initialize audio driver" while the kiosk RetroArch was running).
- GPU: PSP faults at devfreq ramp 350->836 MHz (~2 min in game) -> wedge. V1 power/control=on: no help.
  V3 max_freq=350: 0 faults 11+ min. Workaround cap goes into v10. Root cause: agent (gpu20, clock/voltage vs stock).
- 5 GHz: owner AP on ch52 (DFS) seen -49 dBm, wpa_supplicant sees it but never associates. Agent (wifi20).
- CPU DVFS: 13b refused: vsram1 750 mV outside 850..1120 check. Agent (cpufreq20).
- PONSTS/POFFSTS read 0x0 on every boot type (readout useless; power-off itself fine).
- Heartbeat "rp4pro-init: hb N" scrolls on the panel in busybox stage (fixed in init v5 / image 19).
- UFS (18u built, untested), fuel gauge, headphone jack switching, vibration, LED, USB host,
  DP alt mode, deep sleep, permanent rootfs, ROCKNIX.

## In flight (background agents, all offline, nothing pushed)
- usb21: host mode image 19h built (untested); DP alt mode = larger job, plan in research/usb-host-dp.md 4.4.
- gpu20: GPU DVFS path vs stock gpufreq (voltages, vsram_gpu, PLL switch, FHCTL), caps 553/675/755 plan.
- cpufreq20: vsram1 limit vs stock, safe start for MCUPM DVFS.
- wifi20: 5 GHz DFS association failure, live command list.
- ufs20: image 18u BUILT (916a56db..., = 18 + UFS ro modules, guard LOCKED), not flashed. Test: ufs-bringup.md s7.3 (owner go to flash).
- misc20: fuel gauge, headphone jack, vibration, LED (image 18m).
- ROCKNIX: research/rocknix.md, port prep plan.

## Boot / netroot recipe
- ACM helpers refuse unless the USB product is "RP4 Pro mainline console" (never write into the preloader port).
- Busybox: `usbnet ecmlog` (shell + live kmsg port); Mac: wait for en9 10.55.0.2, then
  `cd /Volumes/rp4build/rootfs/v9 && python3 -m http.server 8000 --bind 10.55.0.2` (NEVER 0.0.0.0; check
  `lsof -iTCP:8000 -sTCP:LISTEN` first) and `python3 tools/acm/acmklog.py research/captures/runNN/klog.txt`; then
  `netroot`. In Debian restart the kmsg pump: `setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' &`.
- Debian login root/rp4pro (acmlogin.py). Image 18 needs no hold (l2_slow_pwr default 0); `touch /tmp/hold`
  within 15 s skips the module stage, `rp4-modules` runs it.
- Never use `iw reg set` / wpa `country=` (driver rtnl deadlock until wifi19 fix).
- Don't leave grim/acmshot hanging on the console; use `timeout 40` around acmshot when the GPU may be wedged.

## How to drive it (no hands)
- Fastboot from busybox: `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024 32 0x40002003; echo b >
  /proc/sysrq-trigger`; then `fastboot flash boot_a <img>; fastboot reboot`.
- No console: mtkclient preloader mode during the ~2 s window (recipe in handoff-integrator.md; mtkvenv in the old
  scratchpad may be gone - reinstall). Afterwards owner power-cycles. Recovery: BROM (both vol keys + plug).

## Images (/Volumes/rp4build/out-rp4pro/; build caches kept only for 14, 17, 17g, 18, 19)
- 19h (d5d2b176, rp4pro-usb21 g8898673f76e4) BUILT, not flashed = 19 + USB-C host mode (TCPM/MT6360 TCPC + OTG boost,
  modules loaded by hand, mtu3 PHY host mode). Tests: research/usb-host-dp.md s6 (needs Wi-Fi SSH for T3). DP alt mode: plan only.
- 19 (658a48ac, rp4pro-boot19 ge676afe66d59) BUILT, not flashed = 18 + panfrost 0012-0016 (17g defaults) + wifi19
  driver fixes (country read-back, cfg80211 hint guard, DBGLOG) + init v5 (hb -> pmsg only, off the panel). Pair with
  rootfs v10 (377c35b7, /Volumes/rp4build/rootfs/v10) = v9 + touch fixes + rp4-wireless country() + GPU devfreq cap
  (/etc/rp4pro/gpu.conf GPU_MAX_FREQ=350000000; 553/675 next; 0 = no cap). Tests: research/test-19-v10.md.
- 18 (9b9f18c6) current, best. 17 (ed57c67f), 17g (a56bb682, GPU audit/params, on 17), 14 (1601184b) old fallback.
- 13b CPU DVFS mode=1 (refused safely), 13u UFS ro (on 13, superseded by 18u), 15g/16 loop (don't use).
- Rootfs v10 built (pairs with 19); v9 current on device; v8 previous.

## Later
- Kernel fork: owner open to a proper skiretic fork of MT6891-Mainline/linux for the rp4pro branches when ready
  (public; owner go required; check branches carry GPL code only, no firmware/blobs).
- ROCKNIX userspace + fan control, permanent rootfs (after UFS), panel 50 Hz, ARMSX2 steering/speed, USB 3.
- Owner priority: all functions at stock first, then push. OC parked. PS2 later.

## Handoffs
- research/handoff-integrator.md (image queue notes 17, 17g, 18, 19), handoff-rootfs.md (v10), per-area research/*.md.
