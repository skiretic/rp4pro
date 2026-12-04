# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after checks + scan for
secrets/firmware/binaries), memory -> skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.

State: handheld powered off on 21v (boot_a). Ready to flash, untested on hardware:
- 23 (cd5ae8ad): DVFS fix + schedutil default, no LED node. Test plan research/cpufreq-fan.md s8.
- 22s (3ff8ba41): SD-card boot (init v7). Test plan research/sd-install.md "first device test".
- 23u (c35cad54): 23 + USB host. Test plan research/usb-host-dp.md s6.
Copy each image's modules tarball (+ .sha256) into /Volumes/rp4build/rootfs/v11 before netroot.
ROCKNIX first full build done on lolbook (provisional kernel, do not flash; outputs in /Volumes/rp4build/rocknix-mt6893-out). Disk: 91 GB free after cleanup; delete superseded obj-* dirs as we go.

Built after this prompt was written (check LOG.md, research/handoff-integrator.md, out-rp4pro for results):
- 23s = 23 + SD-card boot (use instead of 22s for the SD test if it passed its checks).
- 23z = 23 + deep-sleep commits from rp4pro-sleep21 (research/suspend.md).
- ROCKNIX rebuilt on the 23 kernel -> /Volumes/rp4build/rocknix-mt6893-out-23 (research/rocknix.md).

Plan, with me present: 1) flash 23 and run the cpufreq tests + a game; 2) stage the SD card (dry run first) and
boot 22s; 3) 23u with a USB device; 4) deep sleep. Flash ready images rather than wait on compiles; keep
kernel+ramdisk <= 25 MiB. Start by telling me the handheld's state and the first command you want to run.
