# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then PLAN.md (the order of the remaining kernel work), then the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after checks + scan for
secrets/firmware/binaries), memory -> skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.
Subagents: Opus 5.5 at high effort (no more Fable agents, owner 12-04 night). Long jobs: write a progress log, but only tell me the path when I ask. The Debian test userland is only a
kernel test vehicle; the goal is ROCKNIX with full hardware support. Kernel work comes first.

State (2026-12-04 night): boot_a = image 24 (46bcc167) = 23u3 + the glitch fix + CPU capacities. The compute/crypto
glitch is SOLVED: the display driver file mtk_drm_crtc.c was built with SIMD allowed and zeroed register v31 of user
programs 60 times a second (FINDINGS P30-P33, research/cpu-glitch.md s7; detector tools/stress/fpcheck.c). Every
older image has the bug, including the prepared ROCKNIX boot_a (ada5beaf): build new things on rp4pro-boot24.
On image 24: USB-C host works without manual steps (attach, read, detach, back to the Mac), but a second host
session in the same boot fails because the xHCI controller dies after the first unplug (U17); a Fable agent was
building image 25 with a fix when this was written (research/usb-host-dp.md s9 when done). Emulation frame drops:
schedutil lets the big cores idle at their lowest clocks; stock-like floors (1350/1335/1370 MHz) made it "much
better" for me (P35, P36); they are only set by hand so far. Blank screen on some boots (P34) follows a hard
restart out of the running Debian desktop; restarts from the boot shell are fine.
Cards: my ROM card (RP4SD) in the slot holds the SD system + ROM sample; my spare microSD in the USB-C reader holds
the ROCKNIX image (not booted yet). Image 23v (voltage diagnostic) and 23z2 (sleep aids) exist but lack the glitch fix.

Plan (kernel first): 1) take image 25 from the agent, flash, run its USB test; 2) make the CPU floors the default
and test a GPU floor; 3) blank-screen: clean reboot vs sysrq-b; 4) rebuild the SD-boot image and the sleep image on
the fixed kernel, then the sleep ladder (research/suspend.md s9.5); 5) UFS stage 2 (writes); 6) rebuild ROCKNIX on
the fixed kernel and do its first boot. Every flash, every expdb or MCUPM write and every card wipe needs my go.
Start by telling me the handheld's state and the first command you want to run.
