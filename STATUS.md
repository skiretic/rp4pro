# STATUS (current state only) - 2026-12-03 23:20, before session 2 third compaction

## Device now
- boot_a = **boot-rp4pro-21v.img** (8fb27c23; image 21 kernel + MCUPM fast_switch fix + diagnostics, mode=1,
  cpufreq.default_governor=userspace, trace=240, tiny ramdisk). Busybox stage (v11 not loaded), CPUs at minimum
  (userspace), cft guard off. USB cable plugged in. Nothing runs overnight.
- boot_b = STOCK Android boot. Active slot a. expdb header zeroed (backup /Volumes/rp4build/expdb-backup-20261203.bin).
- Known-good fallbacks: 22 (8e7f44b2, option B), 21dt (f63960d6), 21a (bdabd86b), 20g (6ff84a2f).
- Rootfs v11 (405cd1c4). An http.server on 8000 serves /Volumes/rp4build/rootfs/v11 bound to 10.55.0.2 (background
  task; may be gone: check `lsof -iTCP:8000 -sTCP:LISTEN`). The v11 dir also holds the 22 and 22u modules tarballs
  (+ .sha256); the squashfs is unchanged.

## Solved today
- **Image 21 boot loop = LK size limit (FINDINGS M18).** LK asserts hdr_loaded when kernel_size + ramdisk_size >
  26 MiB (0x1A00000). Rule: keep <= 25 MiB. Fix: tiny 512-byte packed ramdisk (`pack16.sh <tag> obj-<V>
  initramfs-tiny.cpio`, run in the OrbStack VM where mkbootimg lives). After an LK panic, LK keeps an abnormal-boot
  flag and fails every image until a stock Android kernel boots once (survives a full unplugged power cycle).
  Recovery: `mtk w boot_a dumps/fw167-adb/boot_a.img` during the loop, owner holds power, Android up,
  `adb reboot bootloader`, `fastboot flash boot_a <img>; fastboot reboot`.
- **Option B packing (image 22, verified on hardware):** minimal embedded cpio, tiny ramdisk, modules + firmware
  tarball `rp4pro-mods-<uname -r>.tar.gz` fetched by rp4-modules / netroot (SD /rp4pro/ first, then http).
  17.05 MiB sum. The 21n UFS DT (ufshci okay, VEMC/VUFS always-on) boots fine in 22.
- **CPU DVFS works (21v, userspace governor):** bug was find_index_dl on an ascending table (fix a20b8aad7,
  kernel/cpufreq/0010). LL 500->2000 MHz 4.05x, L 437->2600 5.9x, B 659->2600 3.8x; firmware follows every
  request; max 60 C; rails <= 1050 mV. Before this, mode=0 images ran the CPUs at whatever LK left (~0.9 GHz L/B).
- Hardware verified (21a/21t/22 + v11): both sticks correct (left X fix; right RX +1297 pushed right), battery %
  (RetroArch meter), vibration (FF_RUMBLE), headphone jack (detect + rp4-jack profile + volume keys), GPU, audio.
- **The RP4 Pro has no LED** (the dot near the D-pad is the mic). Revert 22's MT6360 led@0/@3 enable.

## Open
- schedutil on 21v: fast_switch path active, but `cft load 8 30` showed minimum clocks; helper bug or driver issue.
- Flashing needs one power-button hold: the RGU fastboot flag is still ignored since the first stock boot; `mtk reset`
  after a DA write timed out. An mtkclient write can fail once with "unpack requires a buffer of 12 bytes": retry.
- A warm boot after a stock-Android recovery once gave a display underflow storm (blank lit panel); a cold boot
  (poweroff, unplug, power on) cleared it. Not reproduced since.
- Untested: USB host (22u), deep sleep (rp4pro-sleep21), microphone capture, boot logo artifact fix, PipeWire,
  video out (USB-C DP, micro-HDMI), rp4-stress (in the overlay, pending v12).

## In flight (background agents; none touch the device)
- Image 23 agent: schedutil verdict, then 23 = 22 + DVFS fix (+ schedutil fix), LEDs reverted, mode=1; 23u = 23 +
  USB host; mic plan research/audio-mic.md.
- SD card install design agent: files on the existing exFAT (/rp4pro/: rootfs squashfs, mods tarball, ext4
  persist.img), research/sd-install.md, init.v7 / rp4-sdboot / rp4-sdmap.c / build22s.sh (its untracked files).
  Card: mmcblk0p1 exFAT 119 GB, 15 GB free, Roms + Android tree; keep its data untouched.
- lolbook ROCKNIX MT6893 build (native arm64 Lima VM, ~128/662 earlier). Swap in the fixed kernel later.

## Morning plan (owner present)
1. Flash 23, test schedutil in a game. 2. 23u with a USB device via OTG/hub (Wi-Fi + SSH, the port is shared).
3. First SD boot per research/sd-install.md. 4. Deep sleep image.

## Boot / netroot recipe
- ACM helpers refuse unless the USB product is "RP4 Pro mainline console".
- Busybox: `usbnet ecmlog`; Mac: wait for en9 10.55.0.2, serve the rootfs dir with `python3 -m http.server 8000
  --bind 10.55.0.2` (never 0.0.0.0), `python3 tools/acm/acmklog.py research/captures/runNN/klog.txt`; then
  `rp4-modules` (option B images fetch the tarball) and `netroot`; `tools/acm/acmlogin.py '<cmd>'` (root/rp4pro).
- Flash: start `mtk w boot_a <img> --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (venv
  /Volumes/rp4build/mtkvenv) in the background, then from the console `sync; echo b > /proc/sysrq-trigger`;
  after "Wrote ..." the owner holds power 10-15 s.
- Wi-Fi: re-add networks each boot via wpa_cli (passphrase typed only into device RAM). SSH key ~/.ssh/rp4pro_ed25519.
- CPU test helper: `python3 tools/acm/acmpush.py tools/acm/rp4-cpufreq-test /tmp/cft`, then `sh /tmp/cft
  status|guard|bench N|set P KHZ|down|sched|load N S|save` (research/cpufreq-fan.md s7).

## Images (/Volumes/rp4build/out-rp4pro)
- 21v 8fb27c23 (DVFS works), 22 8e7f44b2 (good), 22u c0894547 (USB host, untested), 21dt f63960d6, 21t ac7a7ca4,
  21a bdabd86b, 21h 552d3d9d, 20g 6ff84a2f. Over the size limit, never flash: 21, 21n, 21b, 21c, 21d, 21e, 21g.
- Per-image details: research/handoff-integrator.md.

## Later
- Kernel fork (owner go), ROCKNIX userspace + fan profiles, ARMSX2/PS2, OC (parked), panel 50 Hz, USB 3, newer
  RetroArch (Debian ships 1.20.0), PipeWire.
- Owner priority: all functions at stock first, then push. Wall time is the scarcest resource: flash ready images
  rather than wait on compiles.
