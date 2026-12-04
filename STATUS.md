# STATUS (current state only) - 2026-12-04, session 3 in progress

## Device now
- boot_a = **boot-rp4pro-23s.img** (1bd5e2ff; 23 + SD boot init v7). Tested 12-04: boots from the card by itself after
  the 15 s banner; VOL- = busybox rescue, VOL+ = netroot, `touch /tmp/hold` = busybox. Plain reboots need no power hold.
- boot_b = STOCK Android boot. Active slot a. expdb header zeroed (backup /Volumes/rp4build/expdb-backup-20261203.bin).
- SD card (the owner's only one; WIPED 12-04 with the owner's go, label RP4SD, exFAT 128 KiB clusters): /rp4pro/ =
  rootfs-v11.squashfs + 23's modules tarball + persist.img (4 GiB, contiguous) + boot.conf + bootstate.bin; /Roms =
  the 200-file sample (8.9 GB, sha256 verified). Full ROM set: owner's z440; sample tar /Volumes/rp4build/rom-sample.
  Wi-Fi ("roflmayo 5ghz" + "roflmayo") saved in the card's persistent /etc/wpa_supplicant; SD system ssh host key
  SHA256:AkN4ld4z...; DHCP address changes per boot (192.168.8.237/.238 seen). persist /root holds /root/wifi-add.sh.
- Known-good fallbacks: 23 (cd5ae8ad), 22 (8e7f44b2), 21v (8fb27c23), 21dt, 21a, 20g. Images kept; obj trees of 20g..22u
  deleted.
- Rootfs v11 (405cd1c4) + all modules tarballs (22, 23, 23u, 23z) in /Volumes/rp4build/rootfs/v11; http.server on
  10.55.0.2:8000 may be gone: check `lsof -iTCP:8000 -sTCP:LISTEN`.

## Tested on hardware 12-04 (session 3)
- **23 (cd5ae8ad): PASS** cpufreq-fan.md s8 (LL 2000, L/B 2600 MHz follow, back down, bench 5.76 s, guard trip), N64
  attract demo, no LED nodes (FINDINGS P14, captures/run23/).
- **23s (1bd5e2ff): PASS** first SD boot, persistence (RetroArch config after its own restart, Wi-Fi, ssh host key,
  marker file), auto boot, both rescue keys (captures/run23s/). Notes: RetroArch only saves settings on its own
  quit/restart; one unexplained boot with an empty RetroArch config (not reproduced in 4 tries).
- **OPEN: intermittent memory-content glitch** on 23/23s (FINDINGS P15-P23, research/cpu-glitch.md): ssh ed25519
  verify failures (about 3 % of logins) and hashlib errors, all while a heavy ssh -> SD copy was writing; 0 in 1000
  logins after. Cause UNK (DVFS rail event / THP mm / I/O path / platform margin). Next: glitchprobe T0-T5 from
  cpu-glitch.md s5.6 (tools/stress/, binary /Volumes/rp4build/out-rp4pro/glitch/glitchprobe); control image = 22s
  (mode=0, needs a flash). ssh over USB ECM needs retries until this is solved (tools/sd-install/push-files.py does).

## Ready to flash (all checks PASS, all <= 25 MiB kernel+ramdisk, not run on hardware yet)
| Image | sha256 | What | Modules tarball (/Volumes/rp4build/out-rp4pro/mods/) |
|---|---|---|---|
| **23u** | c35cad54 | 23 + USB host (22u's five USB-C commits); init v6, so netroot, not SD boot | rp4pro-mods-7.3.4-rp4pro-ge8d071250667.tar.gz |
| 23z | d53189b6 | 23 + 4 sleep21 commits (s2idle cpuidle, wdt sleep_guard, broadcast timer); init v6 | rp4pro-mods-7.3.4-rp4pro-gb3e160facab8.tar.gz |
Kernel branches (local only, never push): rp4pro-boot23 (wt-boot23), rp4pro-boot23u (wt-boot23u), rp4pro-boot23z
(wt-boot23z). 23z note: busybox has no rtcwake; use `echo +20 > /sys/class/rtc/rtc0/wakealarm; echo freeze >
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
- Untested: USB host (23u), deep sleep (23z), mic capture (plan in research/audio-mic.md: DT mic-type,
  UL1 capture FE, ADDA_BE capture, MTKAIF calibration), boot logo fix, PipeWire, video out, rp4-stress (v12).
- SD install: persist.img needs one extent; on a used card it fragments (FINDINGS SD1): stage on a fresh format, or
  shrink. The initramfs /mnt/sd mount stays pinned after netroot (SD3): umount it in busybox before netroot to format.

## Next steps (owner present)
1. **23u** with a USB device (research/usb-host-dp.md s6): netroot, Wi-Fi from the card's saved conf, then Mac cable
   out and device in, watch over Wi-Fi ssh.
2. **23z** deep sleep (research/suspend.md s8.3), cable unplugged for the sleep.
3. Glitch probe runs (cpu-glitch.md s5.6) in idle gaps; 22s as the control.
4. ROCKNIX boot discussion. The Debian rootfs is only a kernel test vehicle: do not polish it (owner, 12-04).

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
- /Volumes/rp4build + /Volumes/external2 share one 954 GB drive. 12-04 session 3: deleted out-rp4pro/obj-20g 21a 21v
  22 22s 22u: about 120 GB free. Kept obj-: 23 23s 23u 23z. All boot images kept. Keep /Volumes/rp4build/rom-sample
  (the owner's ROM reload set). Delete superseded obj-* as we go.

## Later
- Kernel fork (owner go), ROCKNIX userspace + fan profiles, ARMSX2/PS2, OC (parked), panel 50 Hz, USB 3, newer
  RetroArch (Debian ships 1.20.0), PipeWire.
- Owner priority: all functions at stock first, then push. Flash ready images rather than wait on compiles.
