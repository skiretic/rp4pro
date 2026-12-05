# How we test (methods used in this project)

This file describes the methods, not the results. Results are in FINDINGS.md (ledger), LOG.md (dated actions) and
research/captures/ (raw output). Recipes with exact commands for the current image are in STATUS.md.

## 1. Evidence rules

- Every finding carries a tag: OBS (seen on the device or in a file, with the source), DER (follows from OBS by
  reading code or logs), INF (inference, not checked), UNK (unknown), EXT (from outside sources). INF is never written
  as OBS. A build or script check is "OBS (build)", not a hardware result.
- "Built and checked" and "run on hardware" are separate states. STATUS.md keeps images that were never booted in
  their own table.
- Intermittent faults: no cause is named from a single clean or failing run. Alternate A and B at least three times
  each and look at the raw shape of the failure first (memory "repeat-before-concluding"; the huge-page false lead of
  12-04 is why). Keep a control: an older image that predates the suspected change (image 22 for the glitch).
- One untested hardware piece per image. Combined images come only after each piece passed alone.
- Every device run leaves a capture under research/captures/runNN/ (numbered files, klog.txt = kernel log over the
  USB console). Captures are filtered before they are written: no Wi-Fi network name, no MAC or LAN addresses.

## 2. Build checks (before anything is flashed)

Images are built in the OrbStack Debian VM by kernel/rp4pro-boot/build23.sh, packed by pack16.sh and checked by
check23x.sh (one case per image; runNN.sh chains the three and writes runNN.log / checkNN.log). The check refuses an
image unless:
- the kernel release equals the branch HEAD, the tree is clean, and the branch is exactly "base + N named commits"
  touching only the expected files (cherry-picks are compared by patch-id);
- kernel + ramdisk <= 25 MiB (the stock boot loader panics above about 26 MiB, FINDINGS M18);
- the embedded initramfs equals the previous image's except its VARIANT marker; the kernel config equals the base's
  except the command line; every module's vermagic matches the release;
- the fix under test is present in the built objects (disassembly or strings, not just the source), and absent from
  the control objects saved from the previous build (ctl-NN-* files);
- nothing else changed: device tree and the code of every untouched module are byte-identical to the base image;
- no floating point / SIMD instructions in mtk_drm_crtc.o (the glitch, P32) or in any object a new image changes.
  The count works on instruction encodings and must show its positive controls in the same run (image 23's pre-fix
  object: 131 instructions; a NEON crypto object). Lesson of P39: the first version of this check was a grep that
  matched nothing and so could never fail; a check without a failing control proves nothing. tools/stress/simdscan.py
  is an independent second scan (objdump operands).
A failing check is investigated (is the check or the build wrong?), never deleted to get a PASS. Every new check is
run once against something that must fail it.

## 3. Flash and bring-up

- A flash is a device write: stated first, done only with the owner's go at that moment.
- `mtk w boot_a <img>` (mtkclient, preloader mode) is started on the Mac, then the handheld is rebooted; the write
  starts when it passes through the preloader. The owner then holds power 10-15 s to boot. The flash log is kept as
  runNN/00-flashNN.log.
- Preferred since 12-05: `tools/flash-boot2.sh IMG SHA8 runNN/00-flashNN.log` (hash check, one mtkclient session: write,
  read boot_a back, compare, then the DA reboot packet). The reboot packet does not bring the handheld up (two tries,
  owner ruling: dropped); the owner powers it up. From stock Android use REBOOT=adb (see the script).
- Console helpers (tools/acm) write to the serial port only when the USB product string is "RP4 Pro mainline
  console", so a preloader or other device on the same port name is never written to.
- Bring-up: `usbnet ecmlog`, start tools/acm/acmklog.py (kernel log to klog.txt), `rp4-modules` (modules + firmware
  tarball for this exact kernel release), then `netroot` (Debian test system from the Mac). First checks on every
  boot: `uname -r` and the `rp4pro=firstbootNN` marker on the kernel command line equal the image just flashed.
- ssh host keys change with every netroot boot: the fingerprint is read over the USB console and compared with
  `ssh-keyscan` before the key is trusted.
- Wi-Fi credentials never leave the handheld: the saved config is copied on the device from the card's persistent
  store; nothing reads it out.

## 4. Detectors and stress tools (tools/stress)

- fpcheck.c: loads known values into v0-v31, spins in registers for about 1 ms, stores and compares, on every CPU.
  It caught the glitch at about 3600 events per minute; a good kernel shows 0. `fpcheck -t 60` is run on every new
  image (acceptance test, cpu-glitch.md s7).
- glitchprobe.c, loginloop.sh, sigloop.sh, copyload.py: user-level detectors and loads used to reproduce the glitch
  (crypto verify loops, 600 ssh logins against a second sshd, file copy load). t0/t12/t4rep/t5ctl/t7fix.sh run them
  in legs with a progress file, so a failure rate is "x of n legs", comparable between images.
- gamesample.sh: 20 s sample during a game: time per CPU clock step for each cluster, GPU clock samples, busiest
  emulator threads and the cores they ran on, hottest sensor. Used to show that slow emulation came from low clocks,
  not from load (P35, P36, the PS2 sample of run25).
- stormcount.sh: N warm reboots, counting boots that come up in the blank-panel underflow storm (P34).
- tools/acm/rp4-cpufreq-test: clock steps, benchmarks and loads with an 80 C guard that drops all clusters to minimum.
- idleheat.sh SECS: idle temperature A/B at the busybox stage, deep idle states 1-3 off then on, every thermal zone
- chgro.sh [SECS]: read-only charger snapshot (GPIO5/127, MT6360 regmap 0x11-0x1d/0x4a, power_supply, voltage watch).
- fan29.sh (FAN_VALUES="..."): fan test steps 3-5 (pwm1 holds idle + under fpcheck, en=3, emergency trip and release).
- fansoak.sh SECS: pwm1 / cooling state / hottest zone / board every 5 s while fpcheck runs 60 s on, 120 s off.
- dp32cap.sh SECS: read-only USB-C DP capture (typec roles, altmode, crossbar state/regs, GPIO112/113, tcpm log).
- Stock Android (rooted boot, read-only): eemcap.sh (EEM volts idle + load), dpcap.sh (DP stage 0), stockref.sh
  (backlight, charger, thermal, display). Raw stock logs hold serials/MACs: keep them in /Volumes/rp4build/captures.
  each 5 s (/tmp/idleheat.txt); same cable state and stage in both phases.
- zidle.sh, zmcupm.sh, ztest.sh: sleep ladder steps (research/suspend.md s9.5); every step has a pass line, a
  meaning for each failure, and stop rules.

## 5. Per-area device tests

- USB-C host and gadget (research/usb-host-dp.md s8.5, s9.5): helper functions snapshot the TCPM log, TCPC registers,
  roles, VBUS regulator, controller error counters and port registers after every step. Steps: boot state, first
  attach + read, detach + 20 s wait, second and third attach, quick replugs, unplug during a read, role switch by
  sysfs, Mac gadget back. Run over Wi-Fi ssh, because the USB cable is the thing under test. The whole kernel log of
  the test is captured over Wi-Fi.
- Internal storage, read-only (research/ufs-bringup.md s7.3): the write guard is locked on before the driver loads;
  pass = three LUs read-only, only guard-refused attribute writes in the log, and sha256 of ten partitions and both
  boot LUs equal to the flash dumps; boot_a must equal the image just flashed. Repeated on a second boot.
- Storage writes (planned, PLAN.md 3): same-bytes rewrite, then pattern + restore, inside a guard window, on a
  partition we hold a verified dump of.
- File copies to the SD card (tools/sd-install/push-files.py): 32 MiB chunks with retries, then sha256 of every file
  read back from the card after dropping the page cache; the card is read-write only for the copy.
- Emulation: the owner plays and reports; a gamesample.sh capture is taken at the same time so the report can be
  tied to clocks, thread placement and temperature. Settings are changed one at a time between reports.
- Thermal and fan: per-second samples of the hottest CPU/GPU die sensor, fan level and the clock maximums (a lowered
  maximum = the 82 C throttle acting), as in run25/31 and 32.
- Audio capture (tools/audio/mic-test.sh): sets the route, records 5 s, prints peak, RMS and DC per channel with a
  verdict (dead, near silence, clipping, signal), so a silent recording is visible without listening.
- Display, touch, controls, speakers: owner's eyes, ears and hands; screenshots with grim (Wayland) or
  tools/acm/acmshot.py where a picture helps.

## 6. Safety nets

- Unattended or risky runs need a way back: hardware watchdog, panic auto-reboot and pstore (crash log that survives
  a reboot); tests that can hang arm a guard that resets after 31 s where the firmware allows it.
- Recovery from a bad image: flash a known-good image with mtkclient in preloader mode; boot_b holds stock Android.
- The ROM card is never the target of a disk image; the internal drive is never wiped (owner rulings, 12-04).

## 7. Subagents

Build and research agents do not touch the device, do not push, and do not edit STATUS / LOG / FINDINGS / RESUME /
PLAN. They report what is verified versus assumed; the main session reads the diff and the check log before an image
is offered for flashing.
