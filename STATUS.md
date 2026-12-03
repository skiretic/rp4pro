# STATUS (current state only) - 2026-12-02 late night

## Device now
- boot_a = **boot-rp4pro-9.img** (sha256 1f4a7f73...): mainline 7.3.4-rp4pro (MT6891-Mainline fork,
  branch rp4pro-boot 26d903274, local only, NEVER push - origin public). Busybox initramfs console,
  landscape fbcon on simpledrm (LK buffer 0x7e3b0000), USB ACM shell (cu.usbmodem1101), SD ro at /mnt/sd.
- Works in 9: gamepad (all inputs, positional A=EAST/B=SOUTH, deadzone+auto-recenter params), Vol/Power keys,
  backlight (pwm), SPMI MT6315 usid7, GPU (panfrost module, Mali-G77 MC9 @350 MHz, 600/750 mV),
  PWM fan + thermal trips (active 50/60/70, hot 95, crit 110), charger raised 1500 mA at init, `batt`.
- Broken in 9: touch (hynitron probe "unable to enter bootloader mode"; vtp 1.8->2.8 V) - agent fixing.
- Debian 13 rootfs (RetroArch, 13 extra cores, mesa-g77 in /opt) netboots into RAM: in initramfs shell
  `usbnet ecm`, Mac serves `cd /Volumes/rp4build/rootfs && python3 -m http.server 8000 --bind 10.55.0.2`,
  then `netroot`. Login root/rp4pro on ttyGS0. Current squashfs = v3 (7d11def3...).

## How to drive it (no hands)
- Fastboot from Linux: `busybox devmem 0x10007024 32 0x40002003; echo 1 > /proc/sys/kernel/sysrq;
  echo b > /proc/sysrq-trigger` (plain `reboot-bootloader` also works unless shutdown hangs). Then
  `fastboot flash boot_a <img>; fastboot reboot`. Mac may need a moment/replug to see ACM.
- Helpers in tools/acm/ (copied from scratchpad): acm2.py (busybox shell cmd), acmlogin.py (Debian login+cmd),
  acmpush.py <src> <dst> (base64 file push, verifies sha256).
- Recovery: BROM (owner holds both vol keys) + mtkclient `w boot_a <img>` --preloader
  ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img (rm dumps/fw167/.state first; re-patch libfuse
  except in mtkdafs.py:81 / mtk_da_handler.py:19 if mtkclient was refreshed). Long-press power clears
  the fastboot flag. Fastboot key combo: unreliable for owner.
- Back to Android: fastboot flash boot_a dumps/fw167/magisk_patched-31100_7CY1b.img (or boot_a.bin).

## In flight
- Integrator (agent) building **boot-rp4pro-10.img** = 9 + display stage B fixes (kernel/display 0005-0007:
  aliases, DSI probe order, simpledrm handover). Test: /dev/dri cards, connector, fb0, then GPU onscreen.
- Touch fix agent (research/touch.md).

## Ready, not yet tested (patches + docs)
- UFS read-only with write guards (kernel/ufs, research/ufs-bringup.md).
- Wi-Fi/BT vendor stack with newer soc3_0 layout (kernel/wifi, research/wifi-bt.md).
- Audio: mt8192-AFE path, MT6359 codec, 2x AW87390 amps, accdet fix (kernel/audio, research/audio.md);
  amp acf blob in /Volumes/rp4build/audio-vendor (keep out of git).
- CPU DVFS via MCUPM (kernel/cpufreq 0003/0004, log-only unless mediatek_cpufreq_mcupm.mode=1).

## Next after 10
- GPU onscreen via mediatek-drm (sway gles2, RetroArch GL rotated), GPU DVFS 350->886 MHz,
  GLES cores (mupen64plus-next, flycast, ppsspp), Mesa default in rootfs, gamepad->keyboard mapper.
- Permanent rootfs on userdata (ext4 sparse via fastboot) after UFS stage 1. SD partition also OK.
- ROCKNIX target: their fan/cooling-profile control must work on our pwmfan hwmon (verify their script + sysfs paths). ROCKNIX discord following progress.
- PS2 GOAL (big): owner ran GT4 upscaled 60 fps on stock Android (Mali blob Vulkan/GLES). Linux path: ARMSX2 (Linux ARM64 since 2026-07, libretro core exists); needs renderer check; Vulkan via PanVK-v9 work or Mali blob via libhybris.
- OC: PARKED by owner 2026-12-02 - first validate stock 886 MHz stability + thermals. Later: GPU first (kernel owns PLL + MT6315 vbuck; step above 886 MHz w/ glmark2 + temps), CPU unlikely (stock High mode already runs prime 3.0 GHz = table top, P1). Retroid High mode already pins GPU 886 = table top, so >886 is new ground.
- LATER: USB 3, real suspend, ROCKNIX userspace on our kernel, Halium alt path, PanVK v9 (no Vulkan now).

## Handoffs
- research/handoff-integrator.md (build/pack/check recipe, queue), research/handoff-rootfs.md.
- Agent policy: hand off at ~180k tokens; fresh agents start from handoff docs.
