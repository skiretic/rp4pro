# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then PLAN.md (the order of the remaining kernel work; section 2, sleep, is next), TESTING.md
(how we test), the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after the remote check and a scan
for secrets / firmware / binaries; do not push when the scan shows a hit you have not looked at), memory ->
skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.
Subagents: Opus 5.5 at medium effort, no Fable agents. Long jobs: write a progress log, but only tell me the path
when I ask. The Debian test userland is only a kernel test vehicle; the goal is ROCKNIX on this kernel, booting from
the SD card, with all hardware working. Kernel work comes first. The internal drive is not to be wiped.

State (2026-12-05 01:20, end of session 5): the blank / white screen at boot is FIXED. Cause: when the kernel took
the panel over from the boot loader it reprogrammed the running display path and sometimes left its first stage
stuck in reset (FINDINGS P42, research/display-adopt.md). Image 27 (f305494f, on boot_a) stops the panel link and
resets the display stages before its first enable: 12 of 12 boots clean (warm and cold, cable out), 0 underflow
lines on each, desktop up, fpcheck 0 events (P43). rp4pro-boot27 is the base for all new work. Image 26's leftovers
are closed (no headset with a mic; playback and USB host were covered earlier). The handheld is powered off and
unplugged.

Ready, not flashed: sleep test image 27z (dbae445b) = 27 + the sleep test aids, built and checked.

Next job (PLAN.md 2): sleep. Flash 27z (my go), check fpcheck and the screen, then the expdb cleanup (my go) so
reboots stay warm and the crash log survives, then the ladder from research/suspend.md s9.5: step 0 (read MCUPM
state), the runtime CPU-off / cluster-off steps R1a, R1b, R2 first (they are also the heat fix), then s2idle without
SPM (S1, S2), the MCUPM handshake write M (my go), R3, S3, S4. After sleep, in order: a write proof for the internal
drive that loses no data; fan steps as kernel defaults; then rebuild ROCKNIX on the final kernel and boot it from my
spare card. Video out over USB-C is my decision to make later. Every flash, every expdb or MCUPM write and every
storage write needs my go at that moment.

Cards: my ROM card (RP4SD) is in the slot (SD system from an older image, ROM sample, GT4 ISO); my spare microSD in
the USB-C reader holds a ROCKNIX image built on the old kernel (rebuild before booting it) and is the USB host test
device.

Start by telling me the handheld's state and the first command you want to run.
