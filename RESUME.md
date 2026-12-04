# Resume prompt (paste into a new thread)

Continue the RP4 Pro mainline project in /Volumes/external2/rp4pro (call it "the handheld", never "phone").
Read STATUS.md first, then the tail of LOG.md, then memory (~/.claude/projects/-Volumes-external2-rp4pro/memory).
Follow CLAUDE.md and the push rules: main -> skiretic/rp4pro (PUBLIC, standing OK after checks + scan for
secrets/firmware/binaries), memory -> skiretic/rp4pro-memory (PRIVATE), never push the kernel tree.

State: handheld powered off on 21v (boot_a). Ready to flash, all checks pass, none run on hardware yet:
- 23 (cd5ae8ad): CPU DVFS fix + schedutil default, no LED node. Test: research/cpufreq-fan.md s8.
- 23s (1bd5e2ff): 23 + SD-card boot (init v7), uses 23's tarball. Test: research/sd-install.md s12.
- 23u (c35cad54): 23 + USB host. Test: research/usb-host-dp.md s6.
- 23z (d53189b6): 23 + deep sleep commits, own tarball. Test: research/suspend.md s8.3 (busybox has no rtcwake).
Per-image details and tarball names: STATUS.md "Ready to flash" and research/handoff-integrator.md.
Copy each image's modules tarball (+ .sha256) into /Volumes/rp4build/rootfs/v11 before netroot.
ROCKNIX is built on the 23 kernel (/Volumes/rp4build/rocknix-mt6893-out-23), not booted yet; never write its
img.gz to my SD card (it holds my ROMs). Disk is tight (~77 GB free, I can't buy more): delete superseded obj-*
dirs as we go.

Plan, with me present: 1) flash 23, run the cpufreq tests + a game; 2) stage the SD card (dry run first) and
boot 23s; 3) 23u with a USB device; 4) 23z deep sleep; 5) talk about booting ROCKNIX. Flash ready images rather
than wait on compiles; keep kernel+ramdisk <= 25 MiB. Start by telling me the handheld's state and the first
command you want to run.
