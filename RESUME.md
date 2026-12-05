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

State (2026-12-05 ~11:25, session 6): sleep works. On 27z the whole ladder passed; image 28 (43ebbbd4, on boot_a)
does the MCUPM handshake and enables the CPU-off idle states by itself, and suspend from the Debian desktop wakes on
the power key with everything back (FINDINGS Z13-Z22). Full-load heat is a voltage question (P44): we run the nominal
table, stock lowers it per chip (EEM). Fan: stock is userspace mode-driven (P45).

In flight when this was written: a 1 h state-4 sleep drain test on 28 (cable out, RTC wake ~11:58, before 4.2332 V /
97 %, after in /tmp/v_after.txt over Wi-Fi ssh 192.168.8.237); then I plug USB in and image 29 (13c44f7d, fan +
board sensor; go given) gets flashed. Built + reviewed: 28w (bb5e0c38, storage write proof on
init_boot_a; my go is given for its flash and run, announce each step). Agents were building: 28e (SVS compute-and-log)
and 29i (i2c3 on, to read the SGM41513 second charger). Charging (image 30) is ON HOLD: the SGM41513 does most of
stock's charging up to 4.40 V and is unmanaged on mainline (research/charging.md); do not leave me charging unattended
on mainline until it is read. Reports land in research/handoff-integrator.md; review before offering a flash. U11 patch is ready (rp4pro-u11), not in an image yet.

Next after that: read-only charger checks; test 29; 28w write proof; 29i SGM read; 28e logs over several boots incl. a cold one, then
the SVS apply image; charging per charging.md; video out per research/dp-altmode.md (S1a first: DR swap with my PM1562
monitor on 28, powered from its second port; tell me if you need rooted stock for S0); sleep leftovers; final
re-check; ROCKNIX rebuild + first boot from my spare card. Every flash, expdb/MCUPM write and storage write needs my
go at that moment.

Cards: my ROM card (RP4SD) is in the slot; my spare microSD in the USB-C reader holds an old-kernel ROCKNIX image
(rebuild before booting it) and is the USB host test device.

Start by telling me the handheld's state and the first command you want to run.
