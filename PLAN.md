# Kernel completion plan (written 2026-12-04 night, for the next thread)

Goal: finish the kernel, then ROCKNIX with all hardware. Internal storage: shown to work (read + write) but not
wiped or used; ROCKNIX boots from the SD card (owner 12-04 night). This file is the order of work;
STATUS.md has the live state, FINDINGS.md the evidence, the research/ files the details. Tags as in FINDINGS.

## 0. Gate: image 25 (second USB host session, U17) - PASSED 12-04 night

boot_a = boot-rp4pro-25.img 832198a4, release 7.3.4-rp4pro-ga1a8f38115a8, branch rp4pro-boot25 = rp4pro-boot24 +
25d6cb8d5 (the xHCI host is unregistered before port0 leaves the host role and registered again per host session).
On hardware: 9 reader sessions in one boot, unplug under I/O, software role switch, quick replugs, Mac gadget back,
0 controller errors, fpcheck 0 events (U20). rp4pro-boot25 is the base for everything below.

**Base rule:** every new image is built on rp4pro-boot27 or later (25 before the display fix). Nothing older:
all earlier images carry the display-driver SIMD bug (P32). Quick check on any image: `fpcheck -t 60` = 0 events.
One untested hardware piece per image (bisect before combining); kernel + ramdisk <= 25 MiB (M18).

## 0b. Image 26 (microphone) - flashed 12-04 23:16, microphone PASSED (A21)

boot_a = boot-rp4pro-26.img d0d3da8d. Calibration done, mic on AIN0, speech 24 dB over the background at PGA 24 dB.
Closed 12-05 (owner): fpcheck 60 s done (run26/14); headset mic not testable (owner has no headset with a mic;
the jack mic stays untested); headphone playback and USB host plug/unplug already covered on earlier images (26 adds
only audio capture). Userspace (ROCKNIX): PGA 4 plus about 12 dB software gain for capture.
26 showed the blank-panel storm on all 3 of its boots (P40): section 1 is now the first job.

## 0a. Testable on the running kernel, no new image

- PS2: Gran Turismo 4 Spec II with the floors set (5).
- Blank-screen count (1).
- Second read-only storage pass (3.1): busybox stage of the next boot, before netroot.
- The hardware re-check list at the end of 4.

## 1. Blank / white screen at boot (P34, P40) - DONE 12-05: image 27 fixes it (P43, 12 of 12 boots clean)

Result: the kernel's first enable reprogrammed the path LK left streaming and wedged OVL0_2L in reset (P42,
research/display-adopt.md); image 27 stops DSI0 and resets OVL0_2L / OVL0 / RDMA0 through MMSYS before the enable.
rp4pro-boot27 is the new base for everything below. Still to see on 27: Debian desktop + fpcheck. The history below
is kept for reference.

What is known: the storm (OVL0 frame underflow, RDMA0 abnormal, panel white or black) starts 1.2 s into boot, right
after the kernel adopts the panel the boot loader left on, and never recovers (kiosk restart and backlight off/on do
not help). Good boots show the same adopt line and exactly 2 underflow lines. On 12-04 night image 26 stormed on 3
of 3 boots, including two power-key starts after a power-off with the cable out, so "clean reboot" and "cold start"
are not reliable cures (they looked like cures on 23f/24/25 with one sample each).
Update 23:55: a clean `systemctl reboot` out of the storming Debian then came up normal on 26 (P41), so 26 is not
the cause (1 good boot, 3 storms) and no A/B flash is needed.
1. Evidence in hand: tools/stress/dispregs.py dumps of the primary path on a storm boot and on a good boot, both in
   Debian (captures/run26/11 and 12; 49 registers differ). In the storm the stage counters of AAL / CCORR / GAMMA /
   DITHER sit at 0x00010001 and the DSI counters at 0: nothing flows, although OVL and RDMA are enabled.
2. Next: take the same dump at the busybox stage (before any userspace touches DRM) on a storm boot and a good boot;
   to get a storm, reboot out of the Debian desktop until one appears, and note for every boot: cable in or out,
   how it was started, underflow count at 30 s, TOPSTATUS (0x6 on the four good boots seen, 0x2 on the one storm
   boot with a log: correlation only), and whether LK showed its logo.
3. Read the adopt path in the panel and CRTC code ("panel left on by the bootloader, adopted"): what it assumes
   about DSI mode, mutex and the stage sizes, and which of the differing registers it never writes.
4. Fix in the kernel: when the path is found not streaming at adoption (or underflow persists after N frames), do
   a full disable / enable of the CRTC with a hardware reset of the path, instead of trusting the boot loader's state.
   Test: 10 reboots out of the desktop with 0 storms.
The system stays usable over the console and ssh behind a white screen; a clean reboot is the only cure seen so far,
and it does not work every time.

## 2. Sleep (the big one; research/suspend.md s9.4-9.6)

UPDATE 12-05 11:15: image 28 (a) PASSED its first tests (Z22): handshake + deep states as defaults, suspend/resume
from the desktop by power key in state 3 and 4. Left: drain result (b, 1 h test running), state-4 default decision,
c (stretch).
UPDATE 12-05 morning: steps 1-3 DONE on 27z, the whole ladder passed (FINDINGS Z13-Z21): after the MCUPM handshake,
s2idle in state 4 wakes by timer, RTC and power key with the display back. Remaining, in order:
a. Image 28 = 27z + handshake in the kernel + deep idle states 1-3 on by default (agent building; handoff-integrator
   "Image 28"). On hardware: boot log + mbox3, idle cpuidle counters, idle heat vs 27z (tools/stress/idleheat.sh),
   fpcheck, then s2idle + power-key wake from the Debian desktop (display, Wi-Fi, USB after resume).
b. Battery drain in s2idle (charger module loaded, cable out, a long sleep, capacity before/after).
c. Stretch: 26M off (SPM 0x638 stays 0), the suspend-only SMCs (S22); only if b shows the drain is too high.

State: the first SPM s2idle never woke (Z1-Z12). The vendor firmware stops the watchdog on SPM entry and mainline never
did the MCUPM handshake.
1. DONE 12-05: sleep image 27z (dbae445b, rp4pro-boot27z = 27 + the 6 sleep commits of 23z/23z2, check27z PASS,
   tarball fe558e45 served). On first boot: fpcheck -t 60 and 0 underflow lines, then the ladder.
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

## 2b. Heat, fan, voltage, charging (12-05, owner)

- Fan: image 29 (stock-like: 30 % from boot, userspace owns pwm1 below a 90 C emergency trip, board NTC zone).
  ROCKNIX: fan modes off/quiet/sport/custom/smart + performance-mode coupling like stock (research/fan-thermal.md).
- Voltage: SVS/EEM per chip inside the MCUPM cpufreq driver (research/svs-eem.md): 28e compute+log, then apply at boot,
  then run-time updates (v2). Kernel goes to testers' units: no per-unit values, failures fall back to nominal.
- Charging: image 30 = stock-equivalent MT6360 charging, never above stock values (research/charging.md).
- Floors stay userspace (owner 12-05).

## 3. Internal storage: prove it works, wipe nothing (research/ufs-bringup.md s2, s7)

OWNER RULING 12-04 night: "we can just boot from sd card, i am not ready to wipe the internal drive, i just want to
know if it works." So: Android's data stays, ROCKNIX boots and lives on the SD card, and this step only shows that
the kernel can read AND write the internal drive. The old stage 2 (Linux on userdata, ufs-bringup.md s5) is shelved
until the owner asks for it.

State: read-only bring-up PASS once (UFS1, UFS2): link, three LUs, hashes equal to the dumps, write guard on.
1. Second read-only pass on a different boot of the passing image (same script, same hashes). No owner go needed.
2. Write proof without data loss: image 28w (agent building) = one compiled-in write window on init_boot_a (all
   zeros, unused, D10) instead of boot_b; owner go at that moment. Original design:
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
- **Video out over USB-C**: OWNER 12-05: do it. Works on stock (D15 EXT). Staged plan research/dp-altmode.md: S0 stock
  capture (needs rooted stock), S1a DR swap with the PM1562 on 28 (no build), S1 altmode + typec_displayport, S2
  GPIO112/113, S3 DP TX + 2nd pipeline, S4 HPD = first picture. Test monitor PM1562 powered from its second port.
- Re-check on the final kernel, one pass, no new work expected: Wi-Fi, Bluetooth, audio out + jack, touch, controls,
  fan, thermal, charger, SD card, USB gadget + host, GPU (PSP 20 min, 0 faults).

## 5. Carry-overs (small)

- U11: the TCPC alert mask is lost after a TCPC self-reset (latent).
- Fan curve (owner 12-04 night: full blast while the case is cool, off the moment a game is paused): the active
  trips sit on the die sensors at 50/60/70 C and the die jumps past 70 C within a second of load. Live test values
  65/73/80 C; make the kernel default sane (higher trips, hysteresis, or follow a slower sensor such as the board /
  battery thermistor) and leave the choice of quiet / sport to ROCKNIX fan profiles as stock does.
- Heat under PS2 load is real, not a fan-curve artifact: die 73-81 C at Performance clocks, 82-85 C and clock
  throttling when the fan is held back (captures/run25/31, 32). Two things to do: (a) idle cores never power down
  on this kernel (cpuidle: only WFI used), so runtime CPU-off / cluster-off from the sleep ladder (2, steps R1, R2, M)
  is also a heat fix: do those steps early; (b) find stock's real throttle and fan limits (vendor thermal config in
  the dumps) before moving our 82 C passive trip.
- PS2 needs the stock Performance CPU minimums (1725/2507/2600 MHz): with the Normal floors the emulator threads
  wait on each other and schedutil keeps the clocks down (captures/run25/30-gt4-sample-1.txt).
- Clock minimums and fan steps are userspace: test system = tools/rootfs-overlay rp4-perf + /etc/rp4pro/perf.conf
  (rootfs v12 on; default mode normal, owner 12-04 night: "a more sane minimum as the default", "keep the fan
  steps"). Modes mirror stock (P1): normal = CPU minimums 1350/1335/1370 MHz + GPU 492; performance = 1725/2507/top
  + GPU 675 (PS2); high = 2000/top/top + GPU max. Fan steps 65/73/80 C in every mode. ROCKNIX: the same three
  profiles in its own performance-mode hooks, minimums released with the screen off; kernel: move the fan trip
  defaults in mt6893-retroid-rp4pro-fan-pwm.dtsi from 50/60/70 to 65/73/80 with the next image that touches the DT.
- PS2 (owner 12-04: may work now that the clocks are dealt with): the core is in the test image, the Gran Turismo 4
  Spec II ISO goes on the ROM card under Roms/PS2 (copy started 12-04 night; see LOG for the verify line). Try with the floors set; GPU floor 675 if it struggles.

## 6. ROCKNIX

1. Rebuild the kernel package + image on the final branch (the prepared boot_a ada5beaf has the SIMD bug; about 45 min
   on lolbook, research/rocknix.md s4.5-4.6).
2. Add: the performance profiles (5), power key = suspend (2). ROCKNIX runs from the SD card; the internal drive
   is not touched (owner 12-04, see 3).
3. First boot: owner swaps the slot card for the spare (ROCKNIX image), flash the ROCKNIX boot_a (owner go).

## Working rules for the next thread

- Subagents: Opus 5.5 at medium effort, no Fable agents (owner 12-04 23:49). They do not run device commands, push,
  or edit STATUS/LOG/FINDINGS/RESUME.
- Every device write (flash, erase, mtkclient write, storage format) needs the owner's go at that moment.
- Kernel tree and worktrees: never push. Project and memory repos: the two listed pairs in CLAUDE.md only.

- **README.md refresh** (OWNER 12-05): once 28w/30/31/32dp are tested and folded into one new base image with everything that works, update README.md to match (hardware status, how to build/flash/boot, what works / what does not).

- **SVS run-time temperature bands = REQUIRED before the kernel is done** (OWNER 12-05): stock adjusts the applied EEM table by temperature in three bands (<= 18 C: +8 steps; 18-85 C: +0; >= 85 C: +3; P46 shows +0 at ~45 C and +3 at ~100 C on this unit). Image 31 applies a fixed +3 (+8 if cold at boot). Implement stock's run-time band switching (the vendor's table update path, CSRAM +0x300 flag sequence never exercised yet: research/svs-eem.md) so we match stock in all bands, incl. a warm boot that later goes below 18 C.
