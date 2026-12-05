# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then PLAN.md (the order of the remaining kernel work; section 1 is the first job), TESTING.md
(how we test), the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after the remote check and a scan
for secrets / firmware / binaries; do not push when the scan shows a hit you have not looked at), memory ->
skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.
Subagents: Opus 5.5 at high effort, no Fable agents. Long jobs: write a progress log, but only tell me the path when
I ask. The Debian test userland is only a kernel test vehicle; the goal is ROCKNIX on this kernel, booting from the
SD card, with all hardware working. Kernel work comes first. The internal drive is not to be wiped.

State (2026-12-04 night, end of session 4): image 25 (832198a4) = image 24 + the USB host fix is proven on
hardware: the memory-corruption glitch is gone (fpcheck 0 events), USB-C host works for any number of sessions per
boot, the internal drive passed its second read-only check. Emulation speed was a clock problem: Android-like
minimum clocks fix PSP and N64; PS2 (Gran Turismo 4, ISO on the ROM card) needs the Performance mode and then runs
hot with a loud fan. A script `rp4-perf` (normal / performance / high, fan steps 65/73/80 C, default normal) sets
this; test system image v12 applies it at boot (works). Idle cores never power down on this
kernel, which is a likely heat source and belongs to the sleep work.

Image 26 (d0d3da8d) = image 25 + microphone capture is on boot_a since 23:16. The microphone works: the mic is on
the expected input, my counting came through 24 dB above the background at full preamp gain (FINDINGS A21); the raw
level is low and needs software gain on top. The old blank-screen problem (P34/P40/P41) hit hard: 26 came up with a
white or black screen on its first three boots, and a power-off with the cable out did not cure it; a clean reboot
then came up normal, so it is not image 26 itself. Display register dumps of a bad boot and a good boot are saved
(research/captures/run26/10-13): on a bad boot no picture data flows through the display path.

First job (PLAN.md 1): fix the blank screen in the kernel, starting from those two dumps: find what the kernel
wrongly trusts when it takes the panel over from the boot loader, and make it reset the display path instead.
After that, in order: what is still owed on 26 (PLAN.md 0b); sleep, with the steps that let idle cores power down
first; a write proof for the internal drive that loses no data; fan steps as kernel defaults; then rebuild ROCKNIX
on the final kernel and boot it from my spare card. Video out over USB-C is my decision to make later. Every flash,
every expdb or MCUPM write and every storage write needs my go at that moment.

Cards: my ROM card (RP4SD) is in the slot (SD system from an older image, ROM sample, GT4 ISO); my spare microSD in
the USB-C reader holds a ROCKNIX image built on the old kernel (rebuild before booting it) and is the USB host test
device.

Start by telling me the handheld's state and the first command you want to run.
