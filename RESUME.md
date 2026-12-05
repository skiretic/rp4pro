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

State (2026-12-05 ~16:45, session 6): boot_a = image 33 (323ad70e), the NEW BASE: sleep (28), second charger kept off
(30), SVS per-chip voltages = stock's + 18.75 mV (31; cooler, stable), DP alt-mode USB-C side with PR_Swap -> sink (32dp/33,
FINDINGS D16-D18). 28w proved UFS writes. Building: 34dp = first external picture (DP TX + SW HPD) on top of 33. Hands-free
reboot after a flash does not work: I power it up (tools/flash-boot2.sh still does write + read-back verify).

Next: review 34dp, flash + test with the PM1562 (and that the internal panel did not regress). Then, required before the
kernel is done: SVS run-time temperature bands like stock (<=18 C +8, 18-85 C +0, >=85 C +3); faster charging
(research/dual-charging-design.md: GPIO127 polarity, per-charger current) and the 9 V sink PDO decision; deepest idle
state default; final re-check; then ROCKNIX rebuild + first boot from the spare card (userspace: power key ignores the
wake press, fan modes, floors, brightness x4). README.md Status gets updated with every meaningful change. Every flash,
expdb/MCUPM write and storage write needs my go at that moment.

Cards: my ROM card (RP4SD) is in the slot; my spare microSD in the USB-C reader holds an old-kernel ROCKNIX image
(rebuild before booting it) and is the USB host test device.

Start by telling me the handheld's state and the first command you want to run.
