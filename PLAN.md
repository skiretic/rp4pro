# Kernel completion plan (written 2026-12-04 night, for the next thread)

Goal: finish the kernel, then ROCKNIX with all hardware. Internal storage: shown to work (read + write) but not
wiped or used; ROCKNIX boots from the SD card (owner 12-04 night). This file is the order of work;
STATUS.md has the live state, FINDINGS.md the evidence, the research/ files the details. Tags as in FINDINGS.

## 0. Gate: image 25 (second USB host session, U17)

Built and checked 12-04 night, NOT yet run on hardware: boot-rp4pro-25.img 832198a4, release
7.3.4-rp4pro-ga1a8f38115a8, branch rp4pro-boot25 = rp4pro-boot24 + 25d6cb8d5 (the xHCI host is unregistered before
port0 leaves the host role and registered again for every host session, as the stock kernel does; run-time switch
/sys/module/mtu3/parameters/host_unregister, N = old behavior) + marker. Cause and fix: research/usb-host-dp.md s9
(U18, U19).
- Flash 25 (owner go), run T0-T10 of usb-host-dp.md s9.5 with the USB-C reader over Wi-Fi ssh.
- Pass = attach, read, detach, attach again, read again, then the Mac gadget (ACM + ECM) back, no "HC died", and
  fpcheck 0 events. Not proven until then: that a re-registered xHCI enumerates, and that the gadget returns.
- If 25 fails: image 24 stays the base and U17 becomes a carry-over in 5 (one host session per boot works on 24).

**Base rule:** every new image is built on the newest passing branch (rp4pro-boot25, else rp4pro-boot24). Nothing older:
all earlier images carry the display-driver SIMD bug (P32). Quick check on any image: `fpcheck -t 60` = 0 events.
One untested hardware piece per image (bisect before combining); kernel + ramdisk <= 25 MiB (M18).

## 0a. Testable on the running kernel, no new image

- PS2: Gran Turismo 4 Spec II with the floors set (5).
- Blank-screen count (1).
- Second read-only storage pass (3.1): busybox stage of the next boot, before netroot.
- The hardware re-check list at the end of 4.

## 1. Blank screen after a warm reboot (P34) - no new image

On the passing image, from the running Debian desktop: 5 x clean `reboot` (userspace shuts the display down), then
5 x sysrq-b, counted with tools/stress/stormcount.sh.
- Clean reboot fine, sysrq-b not: the kernel is fine; stop using sysrq-b from the desktop in our tools, done.
- Both blank: the display driver needs a shutdown hook (panel off + display path stopped in .shutdown), then repeat.
A cold start (cable out, power off, power key) always recovers.

## 2. Sleep (the big one; research/suspend.md s9.4-9.6)

State: the first SPM s2idle never woke (Z1-Z12). The vendor firmware stops the watchdog on SPM entry and mainline never
did the MCUPM handshake. The image 23z2 test aids exist but 23z2 lacks the SIMD fix.
1. Build the sleep image: 23z2's series (patches-run23/23z + 23z2) on the passing base. Check as 23z2 plus fpcheck.
2. Owner go for: the flash, the expdb kedump header cleanup (tools/expdb-kedump.py --clean, so reboots are warm and
   pstore survives), and later the MCUPM handshake write (step M).
3. Run the ladder in order, busybox stage, one step per row of suspend.md s9.5: 0 (read MCUPM state), R1a, R1b, R2
   (runtime CPU-off and cluster-off), S1, S2 (s2idle without SPM, watchdog guard on), M (handshake), R3, S3, S4 (SPM
   states; the only automatic way back there is the timer alarm or the RTC).
4. Stop rules and the data every run must bring back are in s9.5; if the handheld goes dead: hands off 60 s, note the
   time, then hold power.
5. Result wanted for ROCKNIX: s2idle that wakes on the power key with the display back. Real deep sleep (26M off) is
   the stretch goal; if S3/S4 stall, ship s2idle without SPM and record the power draw (s8.4).
Then userspace: power key = suspend (rp4-powerkey, suspend.md s6) goes into ROCKNIX, not the test Debian.

## 3. Internal storage: prove it works, wipe nothing (research/ufs-bringup.md s2, s7)

OWNER RULING 12-04 night: "we can just boot from sd card, i am not ready to wipe the internal drive, i just want to
know if it works." So: Android's data stays, ROCKNIX boots and lives on the SD card, and this step only shows that
the kernel can read AND write the internal drive. The old stage 2 (Linux on userdata, ufs-bringup.md s5) is shelved
until the owner asks for it.

State: read-only bring-up PASS once (UFS1, UFS2): link, three LUs, hashes equal to the dumps, write guard on.
1. Second read-only pass on a different boot of the passing image (same script, same hashes). No owner go needed.
2. Write proof without data loss (design first, then owner go at that moment; it is a device write):
   - target = a small window inside a partition we hold a verified full dump of and can restore with mtkclient
     (candidate boot_b; never userdata, never the boot LUs, never slot A's boot chain). The write guard window
     (ufshcd_core.wp_lun / wp_first_lba / wp_last_lba) is set to exactly that window, everything else stays refused.
   - step a: read N MiB, write the SAME bytes back, flush, drop caches, read again: sha256 equal (write path proven,
     content never changes).
   - step b: write a known pattern, flush, drop caches, read back equal; then write the original bytes back and
     compare the whole partition with the dump hash.
   - after it: fpcheck clean, no UFS errors in dmesg, and the next boot's read-only pass still equals the dumps.
3. Not done: formatting, mounting Android partitions read-write, power features (runtime PM, auto-hibern8,
   WriteBooster), UNMAP. Internal storage for ROCKNIX is a later owner decision.

## 4. Untested hardware

- **Microphone** (research/audio-mic.md s3-4): three DT lines (mic type DCC), capture front end + ADDA capture back
  end in the machine driver, MTKAIF calibration ported from mt8192. One image, test with arecord through the pinhole
  mic and a headset. Owner 12-04 night: test it on this kernel or the next if we can. It needs driver changes, so
  not on 24 as flashed; an Opus agent (medium effort, owner's call for this one) started writing the patch on local
  branch rp4pro-mic (worktree /Volumes/rp4build/wt-mic, base rp4pro-boot24; patches-run23/mic/, tools/audio/
  mic-test.sh, audio-mic.md last section). Next image = passing base + the mic series.
- **Video out over USB-C** (research/usb-host-dp.md s4.4): a large job (vendor DP TX driver unbuilt, SuperSpeed
  mux/redriver without a mainline driver, second display pipeline). OWNER DECISION: do it before ROCKNIX, after, or
  not at all. First step either way: confirm on stock Android that video out works on this unit (D15 is only INF).
- Re-check on the final kernel, one pass, no new work expected: Wi-Fi, Bluetooth, audio out + jack, touch, controls,
  fan, thermal, charger, SD card, USB gadget + host, GPU (PSP 20 min, 0 faults).

## 5. Carry-overs (small)

- U11: the TCPC alert mask is lost after a TCPC self-reset (latent).
- CPU/GPU floors are userspace, not kernel: ROCKNIX performance profiles mirroring stock (P1): Normal = CPU floors
  1350/1335/1370 MHz + GPU 492 MHz, Performance = CPU fixed 1725/2507/top + GPU 675, High = CPU fixed top + GPU max
  (836 on this unit); floors released with the screen off. Owner 12-04: floors made PSP and N64 "much better".
- PS2 (owner 12-04: may work now that the clocks are dealt with): the core is in the test image, the Gran Turismo 4
  Spec II ISO goes on the ROM card under Roms/PS2 (copy started 12-04 night; see LOG for the verify line). Try with the floors set; GPU floor 675 if it struggles.

## 6. ROCKNIX

1. Rebuild the kernel package + image on the final branch (the prepared boot_a ada5beaf has the SIMD bug; about 45 min
   on lolbook, research/rocknix.md s4.5-4.6).
2. Add: the performance profiles (5), power key = suspend (2). ROCKNIX runs from the SD card; the internal drive
   is not touched (owner 12-04, see 3).
3. First boot: owner swaps the slot card for the spare (ROCKNIX image), flash the ROCKNIX boot_a (owner go).

## Working rules for the next thread

- Subagents: Opus 5.5 at high effort, no Fable agents (owner 12-04 night). They do not run device commands, push,
  or edit STATUS/LOG/FINDINGS/RESUME.
- Every device write (flash, erase, mtkclient write, storage format) needs the owner's go at that moment.
- Kernel tree and worktrees: never push. Project and memory repos: the two listed pairs in CLAUDE.md only.
