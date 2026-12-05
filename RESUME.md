# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after checks + scan for
secrets/firmware/binaries), memory -> skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.
Subagents: Fable 5.2 at high effort. Long jobs: give me a `tail -f` path. The Debian test userland is only a
kernel test vehicle; the goal is ROCKNIX with full hardware support. Kernel work comes first.

State (2026-12-04 evening): boot_a = 23u2 (cafe73bb). Tested today: 23 PASS, 23s PASS (SD boot), UFS read-only
stage 1 PASS, 23u FAIL -> 23u2 fixes i2c5, USB host works with a manual alert-mask write, 23z deep sleep FAIL
(never woke). Built and checked, not yet on hardware: 23u3 (82ec942d: alert mask + gadget pullup fixes; test
research/usb-host-dp.md s8.5), 23z2 (c918de66: sleep test aids; ladder research/suspend.md s9.5). My ROM card
(label RP4SD) was wiped and restaged with the SD system + a 200-file ROM sample; my spare 128 GB microSD (in the
USB-C reader) holds the verified ROCKNIX image, not booted yet (ROCKNIX boot_a ada5beaf, on the plain 23 kernel).

Open kernel problem: an intermittent memory-content fault under heavy I/O (ssh logins fail about 3.7 %, "incorrect
signature"; glitchprobe events cluster on one CPU per boot). Reproduces on demand; results in
research/captures/glitch1/ (T0 done; T12-progress.txt = load parts / fixed OPPs / THP legs), analysis in
research/cpu-glitch.md s5, FINDINGS P15-P25.

Plan: 1) read the T1/T2/T4 table, hand it to an agent with a specific target, flash a fix or the 22s control;
2) flash 23u3 and run the USB host test (I have the USB-C card reader); 3) sleep ladder on 23z/23z2; 4) UFS
stage 2 (writes); 5) ROCKNIX first boot (swap the slot card for the spare, flash its boot_a), later rebuild
ROCKNIX on the fixed kernel. Every flash, every expdb or MCUPM write and every card wipe needs my go. Start by
telling me the handheld's state and the first command you want to run.
