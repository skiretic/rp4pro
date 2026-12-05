# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then PLAN.md (order of the remaining work), TESTING.md (how we test), the tail of LOG.md, then
memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after the remote check and a scan
for secrets / firmware / binaries; do not push when the scan shows a hit you have not looked at), memory ->
skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.
Subagents: Opus 5.5 at medium effort, no Fable agents. Wall time is the scarcest resource: keep the handheld and the
agents busy in parallel, never idle-wait. Long jobs: write a progress log, but only tell me the path when I ask. The
Debian test userland is only a kernel test vehicle; the goal is ROCKNIX on this kernel, booting from the SD card, with
all hardware working. The kernel will go to testers on other units: no per-unit tuned defaults. The internal drive is
not to be wiped.

State (2026-12-05 ~16:10, session 6): sleep works (28). Images 30 (second charger kept off), 31 (SVS per-chip voltages,
= stock's values + 18.75 mV; cooler, stable), 28w (UFS write proof) and 32dp (USB-C DP alt-mode side, both orientations)
all PASSED on hardware today; boot_a = 32dp. Building: image 33 = new base (31 + 32dp + PR_Swap fix) and 34dp = first
DP picture (DP TX + SW HPD). Hands-free flash script tools/flash-boot2.sh needs its next try (RB2_TIMEOUT=3000).

Next: review 33, flash + check (SVS applied, SGM off, crossbar, PR_Swap with the PM1562 -> sink); rebase 34dp on 33,
test the picture; then the README refresh (owner wants it once the new base has everything that works); then faster
charging (research/dual-charging-design.md: GPIO127 polarity, per-charger current), 9 V sink PDOs (decision), sleep
leftovers, final re-check, ROCKNIX rebuild + first boot from the spare card (userspace: power key ignores the wake press,
fan modes, floors, brightness curve x4). Every flash, expdb/MCUPM write and storage write needs my go at that moment.

Cards: my ROM card (RP4SD) is in the slot; my spare microSD in the USB-C reader holds an old-kernel ROCKNIX image
(rebuild before booting it) and is the USB host test device.

Start by telling me the handheld's state and the first command you want to run.
