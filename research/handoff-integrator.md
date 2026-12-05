# Handoff: rp4pro-boot integrator (boot images for the Retroid Pocket 4 Pro)

Written 2026-12-02 by the first-boot/integrator agent; updated 2026-12-02 after images 9 and 10 (second integrator). Read
`research/first-boot.md` (runs 1-8) for the full history. Everything below is local only:
nothing was pushed, and the kernel tree's origin is the PUBLIC MT6891-Mainline/linux, so never
push it. Commit with
`git -c user.name=skiretic -c user.email=skiretic@users.noreply.github.com commit ...`.

## 1. Branch state

Tree /Volumes/rp4build/mt6891-linux, branch `rp4pro-boot` (no upstream configured), HEAD 67ebb1be5.

| commit | what | origin |
|---|---|---|
| 48783d25a | base 7.3.4-mt6893-xiaomi-chopin | origin |
| fa130c307 | gamepad driver | cherry-pick |
| 353d8674d, f7e1354e5, 0253c4efb, d14df5bcb | board tree, embedded-DTB hook, simplefb on 0x7e3b0000, overlay clear, reboot modes, microSD, landscape | first-boot |
| b6e97e410, 06c87fd6f, a4d50af69 | mtk-sd probe errors, msdc1 R1R0 pulls, simpledrm, netroot config, panel link dropped | first-boot |
| b27faa055, 5871e5f69 | display stage A (pwm-mtk-disp mt6885, pwm-backlight) | rp4pro-display 446024ef4, 1575f9f9a |
| 7b50648dd, 0d6c1ef3e | GPU stage 1 (mt6893-pg MFG log/bus-prot, SPMI MT6315 usid 7 read-only) | rp4pro-gpu 6edf7b10b, f10a0596b |
| a513e7f2e | cmdline marker firstboot7 | |
| 144450f10, d2d9427f2 | panel driver, display stage B tree (embed switch MT6893_EMBEDDED_DTB_RP4PRO_DRM, rp4pro_drm.config) | rp4pro-display 7f7ea3d36, ede7afe98 |
| f9e0e288e, e364c0cdb | gamepad deadzones/auto-recenter, positional face buttons; marker firstboot8 | |
| 11f83dfe5 | panfrost DT rails | rp4pro-gpu fe2bac587 |
| a090e0c44 | GPU stage 2 tree (MT6893_EMBEDDED_DTB_RP4PRO_GPU, rp4pro_gpu.config, vbuck1 600 mV) | from rp4pro-gpu 9b3a3639d, rewritten as a separate tree |
| 049fd9692, 9218bc377, 43427e099 | thermal hot/critical trips, pwm-fan, MCUPM cpufreq driver | rp4pro-cpufreq 3b39f08ef, 341905951, 3b60485a6 |
| cefe37494 | MCUPM cpufreq node + defconfig, WITHOUT the cpufreq cooling maps | rp4pro-cpufreq 45c5783eb, trimmed (maps need mode=1) |
| a41f3f03a, b71fe045e, be19716ad | hynitron driver vdd/ack, cst340 binding, i2c0 touch node | rp4pro-touch b43ae7750, 433cdcb85, 6ede1bc45 (dts conflict: kept both include blocks) |
| 26d903274 | image 9: marker firstboot9; rp4pro_gpu.config builds hynitron_cstxxx =m | |
| d11f83786, 231dcab7a, 3dc2d9b34 | 8a fix: panel survives DSI host unregister, v2 DSI defer/late aperture/cmdq, drm tree aliases + no secure GCE | rp4pro-display a553a990e, 2ca837e51, 123de2daf |
| 938553080 | image 10 tree: GPU overrides moved to mt6893-retroid-rp4pro-gpu.dtsi; mt6893-retroid-rp4pro-drm-gpu.dts; Kconfig _DRM_GPU; rp4pro_drm_gpu.config; marker firstboot10 | |
| bd4a4e5a9 | hynitron probe: firmware info first, bootloader only as fallback | rp4pro-touch 491ab0124 |
| 2a0a61608, bcd3d60d2, e6eb50dd7 | accdet id table, rp4pro sound card, audio stage 1 tree (_AUDIO, now also !_DRM_GPU) | rp4pro-audio 23e5483fa, aab1353da, f0300052d |
| 0dc7b4b4e | image 11 tree: audio overrides in mt6893-retroid-rp4pro-audio.dtsi; mt6893-retroid-rp4pro-drm-gpu-audio.dts; Kconfig _DRM_GPU_AUDIO (on top of _DRM_GPU); rp4pro_drm_gpu_audio.config; marker firstboot11 | |
| e3bde3f4c | audio 0004: speakers from the MT6359 HP buffer | rp4pro-audio-hp 0c8cd7016 |
| 99e31a895, be4b09762 | GPU DVFS 350-836 MHz, gpu0/gpu1 thermal zones | rp4pro-gpu-dvfs 2022b654a, dec7950dc |
| d07513c46 | touch 0005: vtp always-on, i2c0/EINT21 pinctrl | rp4pro-touch 9b783d787 |
| 57d3646a4, 67ebb1be5 | image 12: marker firstboot12; CONFIG_INPUT_UINPUT=y in rp4pro_drm_gpu_audio.config | |

Image 13 is on the separate local branch `rp4pro-boot13` (worktree /Volumes/rp4build/wt-boot13), on 67ebb1be5:

| commit | what | origin |
|---|---|---|
| 094bd82eb, b519e3d33, 25858884f | touch 0006 split read; audio 0005/0006 ADDA_DL_GAIN hold + DT default 8000 | rp4pro-fix13 (fast-forward) |
| 5c02719d0, 13caa21dc | display 0008 PRIME import 1:1; gpu 0007 timeout state line | rp4pro-dma 0641c0219, 60ea7f209 |
| 7befbf307 | marker firstboot13 | |
| 6ec9c790d | touch 0007: i2c0 pads bias-pull-up RSEL 011 (0xcb), 1000 uA | rp4pro-touch14 1fa807463 |

Image 14 is on the local branch `rp4pro-boot14` (worktree /Volumes/rp4build/wt-boot14), on rp4pro-boot13 6ec9c790d:

| commit | what | origin |
|---|---|---|
| 51ddbdfad, cea88951b | cpufreq 0005 driver rework, 0006 dtsi (mbox0, mbox1 IRQ, cooling maps); NOT 0007 (mode=1 fragment), so mode=0 = read-only | rp4pro-cpufreq-c 587979db8, 717132b20 |
| 0cb98978b, 692332e93, 4874ccc07 | mtk_wdt boot-enabled mode, toprgu without interrupts, hang-recovery defconfig (panic=10, ramoops.ecc=16) | rp4pro-wdt 4956e7126, 6954cb575, ca7a2abea (CMDLINE conflict resolved by hand, kept both edits) |
| 8fcddddac | marker firstboot14 | |

Image 16 is on the local branch `rp4pro-boot16` (worktree /Volumes/rp4build/wt-boot16), on rp4pro-boot14 8fcddddac
(patches kernel/rp4pro-boot/patches-run16, 0001-0017):

| commit | what | origin |
|---|---|---|
| b4a6ac94a, 03edb9b59, 66e4cdd21, 37ce05892 | panfrost AArch64 pgtable, wedge guard, fault owner/PTE, L2 slow clock | rp4pro-gpu15 28f92ce4e 0c716dbe1 372468f57 95463f31c |
| 5bfbc4f01, 56116efe4 | hynitron fw-info retry; i2c0 100 kHz | rp4pro-touch15 ab33926c5 5859c4af7 |
| 796fe96c4, b6f37c61e | MT6359 PWRHOLD power-off driver; pmic-poweroff node | rp4pro-poweroff 955c883f6 5f4c56780 |
| 54e92685e, 532cad7db, a4b089463 | Wi-Fi/BT stage, connectivity as modules, modpost fixes | rp4pro-wifi15 820d4e361 f15e8dfe3 445b90718 |
| c3ee05620, 4e6d03c45, 0614208bf, b922bdccb, 1a9ba03ea | cpuidle default-off, idle states, mtk_wdt stop/restart across sleep, rp4pro card PM, s2idle + PM_DEBUG | rp4pro-suspend 72520be9a 5df7c2752 (dts conflict with the wifi include: kept both, idle-state block then the wifi include at the end) 03e35ead4 60368d105 406a6027a (no CMDLINE conflict: suspend sits on boot14) |
| 05323335b | marker firstboot16 | |

Branch `rp4pro-boot13u` (wt-boot13u) = rp4pro-boot13 + UFS 7c21cab34, 65c877f2b (rp4pro-ufs 6f304db82, 30f88ea35)
+ 46ceccf9b (rp4pro_ufs_mod.config). rp4pro-boot itself still ends at 67ebb1be5.

Not taken from rp4pro-gpu: 9b3a3639d itself (it edits the base DTS; the 8c tree carries the same
content at 600 mV instead of 550 mV). Worktrees /Volumes/rp4build/wt-* belong to other agents:
cherry-pick from their branches, never edit them.

Source copies for the project repo: /Volumes/external2/rp4pro/kernel/rp4pro-boot/ (DTS/dtsi files incl. thermal/fan-pwm/fan-gpio/cpufreq,
defconfig + fragments, format-patches, `patches-run8/`, `initramfs/`, `patches-run9/`, build8bc*.sh, build9.sh).

## 2. Variants (one tree, chosen by config)

The cmdline is CONFIG_CMDLINE_FORCE: LK's bootargs are ignored, so anything that varies needs its
own build. The embedded DTB (chopin-dtb.S, arch/arm64/kernel/Makefile `board-dtb-*`) replaces
LK's FDT in setup_arch().

| image | config | embedded tree | build dir |
|---|---|---|---|
| 8b (default/fallback) | rp4pro_defconfig | rp4pro-board.dtb = mt6893-retroid-rp4pro.dts | out-rp4pro/obj |
| 8c (GPU stage 2) | rp4pro_defconfig rp4pro_gpu.config | rp4pro-gpu-board.dtb | out-rp4pro/obj-gpu |
| 8a (display stage B) | rp4pro_defconfig rp4pro_drm.config | rp4pro-drm-board.dtb | out-rp4pro/obj-drm |
| 9 (= 8c + fan/thermal + cpufreq read-only + touch) | rp4pro_defconfig rp4pro_gpu.config | rp4pro-gpu-board.dtb | out-rp4pro/obj-gpu |
| 10 (= 9 + display stage B) | rp4pro_defconfig rp4pro_drm_gpu.config | rp4pro-drm-gpu-board.dtb | out-rp4pro/obj-drm-gpu (build10.sh) |
| 11 (= 10 + audio) | rp4pro_defconfig rp4pro_drm_gpu_audio.config | rp4pro-drm-gpu-audio-board.dtb | out-rp4pro/obj-drm-gpu-audio (build11.sh, own initramfs-11.cpio / list-11.txt) |
| 12 (= 11 + audio HP, GPU DVFS, touch 0005, uinput) | same as 11 | same as 11 | same dir (build12.sh, initramfs-12.cpio / list-12.txt; overrides INITRAMFS_SOURCE in the O= .config because the fragment pins initramfs-11.cpio) |
| 13 (= 12 + fix13 + dma + touch 0007) | same as 11 | same as 11 | out-rp4pro/obj-13 (build13.sh from wt-boot13, initramfs-13.cpio / list-13.txt; pack13.sh <tag> <obj> <cpio>) |
| 13u (= 13 + UFS read-only as modules) | + rp4pro_ufs_mod.config | same as 11 | out-rp4pro/obj-13u (build13u.sh from wt-boot13u) |
| 14 (= 13 + wdt + cpufreq 0005/0006, mode=0) | same as 11 | same as 11 | out-rp4pro/obj-14 (build14.sh from wt-boot14, initramfs-14.cpio / list-14.txt; pack14.sh) |
| 16 (= 14 + gpu15 + touch15 + poweroff + wifi15 + suspend) | rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config (wifi LAST) | same as 11 | out-rp4pro/obj-16 (build16.sh from wt-boot16, initramfs-16.cpio / list-16.txt, firmware staged in fw-16/; pack16.sh) |

Since 26d903274 the base dts (all variants) carries thermal, fan, MCUPM node and touch; the
touch driver is =y in rp4pro_defconfig (8b-style builds) and =m with rp4pro_gpu.config.

Note: _DRM, _GPU, _DRM_GPU and _AUDIO are mutually exclusive (Kconfig); _DRM_GPU_AUDIO is an add-on to _DRM_GPU. Audio overrides live in mt6893-retroid-rp4pro-audio.dtsi. _DRM_GPU embeds the DRM tree +
mt6893-retroid-rp4pro-gpu.dtsi; edit GPU overrides in that dtsi only.

## 3. Build and pack (exact)

The build runs in the OrbStack VM (macOS make is 3.81): `orb -m debian bash -c '...'`. It is a
native aarch64 gcc 14.2, so no CROSS_COMPILE. Paths are shared.

1. Initramfs (embedded via CONFIG_INITRAMFS_SOURCE, so regenerate it BEFORE `make Image`):
   ```
   cd /Volumes/rp4build/out-rp4pro
   ./gen_init_cpio initramfs-src/list.txt > initramfs.cpio            # 8a/8b
   ./gen_init_cpio initramfs-src/list-gpu.txt > initramfs-gpu.cpio    # 8c (list.txt + /lib/modules)
   ```
   Source: /Volumes/rp4build/out-rp4pro/initramfs-src/ (init, list*.txt, busybox 1.37 static,
   reboot-mode (static C, src in kernel/rp4pro-boot/reboot-mode.c), reboot-to, usbnet, netroot,
   netroot-switch, rp4-shot, batt, gpu-test).
2. Kernel:
   ```
   cd /Volumes/rp4build/mt6891-linux
   make O=$O ARCH=arm64 rp4pro_defconfig [rp4pro_gpu.config|rp4pro_drm.config]
   make O=$O ARCH=arm64 -j11 Image mediatek/<tree>.dtb
   ```
   For 8c see out-rp4pro/build8bc.sh and build8bc2.sh. Image 9 (current): out-rp4pro/build9.sh
   does all of it in one go (initramfs, config, Image + dtb + 3 modules, modstage-9, depmod,
   list-gpu.txt, cpio, Image pass 2); run it with `orb -m debian bash -c .../build9.sh` from a
   CLEAN tree (the release string carries the hash; -dirty breaks vermagic). modinfo/depmod
   live in /sbin in the VM. Verify the embedded cpio: `gzip -dc obj-gpu/usr/initramfs_inc_data
   | cmp - initramfs-gpu.cpio`. The sequence: Image + the single-target
   modules `drivers/gpu/drm/scheduler/gpu-sched.ko drivers/gpu/drm/panfrost/panfrost.ko
   KBUILD_MODPOST_WARN=1` (single-target modpost cannot see the other module's exports; there is
   no MODVERSIONS, so this is safe), then copy and `strip --strip-debug` into modstage-8c,
   `depmod -b modstage-8c -F obj-gpu/System.map <release>`, append the files to list-gpu.txt,
   regenerate initramfs-gpu.cpio, `make Image` again. The release string carries the git hash
   (7.3.4-rp4pro-g<hash>): rebuild the modules after any commit.
3. Pack:
   ```
   gzip -9 -n -c $O/arch/arm64/boot/Image > Image-N.gz      # FLG must be 0 (-n)
   gzip -9 -n -c initramfs[-gpu].cpio > initramfs-N.cpio.gz
   orb -m debian bash -c 'cd /Volumes/rp4build/out-rp4pro && mkbootimg --header_version 2 \
     --kernel Image-N.gz --ramdisk initramfs-N.cpio.gz --dtb stock-boot/dtb --base 0 \
     --kernel_offset 0x40080000 --ramdisk_offset 0x51100000 --second_offset 0 \
     --tags_offset 0x47c80000 --dtb_offset 0x47c80000 --pagesize 2048 --os_version 12.0.0 \
     --os_patch_level 2023-08 --cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug" \
     -o boot-rp4pro-N.img'
   python3 -I tools/compare_hdr.py /Volumes/external2/rp4pro/dumps/fw167/boot_a.bin boot-rp4pro-N.img tools
   shasum -a 256 boot-rp4pro-N.img
   ```
   Pass: only kernel_size, ramdisk_size and id differ; "dtb section bytes IDENTICAL"; kernel
   gzip FLG 0x00. stock-boot/dtb is the stock DT-table section (210272 bytes). LK needs it
   byte-identical, plus header v2 and bootopt.
4. Check the embedded tree: `dtc -I dtb -O dts $O/arch/arm64/kernel/<variant>-board.dtb`. That
   file, not the boot.img dtb, is what the kernel uses.
5. Bump the cmdline marker `rp4pro=firstbootN` in rp4pro_defconfig CONFIG_CMDLINE for each image.

Flashing: images must be FLASHED to boot_a; `fastboot boot` panics this LK (run 1). Device
writes need the owner's go-ahead. The fastboot key combo does not work for the owner, so
recovery from a bad image is BROM/mtkclient. From a running image: `reboot-bootloader`.

## 4. /init features and flags (initramfs-src/init)

- Mounts proc/sys/devtmpfs/devpts/configfs/pstore/debugfs/tmpfs. Banner and checks go to tty1,
  kmsg and /tmp/firstboot.txt. `rp4-diag` copies them to /dev/pmsg0 at init and at +20 s; they
  survive a warm reboot as /sys/fs/pstore/pmsg-ramoops-0 (ecc=0, so expect bit flips).
- MT6360 charger raise (constant CHG_RAISE=1): AICR and ICHG 1500 mA via i2cset -f.
- 5 s gamepad raw-event dump.
- USB: ACM-only configfs gadget (1d6b:0104, MaxPower 500), getty on ttyGS0 (busybox init
  respawn, gs-login). Background watcher: while the UDC is not "configured", re-pulse
  soft_connect at 8/8/16/32/64 s (fixes no enumeration after fastboot reboot).
- `usbnet [ecm|ncm]` (default ecm): detached rebind as ACM+ECM; reverts to ACM-only if the host
  has not configured it within 30 s. The device is 10.55.0.1/24; udhcpd gives the host 10.55.0.2
  (no router/dns). Works on macOS (en9). ACM+NCM at boot (image 5) never enumerated on the Mac.
- microSD: mmcblk*p1 mounted read-only at /mnt/sd (exfat, then vfat, then auto).
- `netroot [url]` (default http://10.55.0.2:8000/rootfs.squashfs; needs usbnet up): squashfs in
  tmpfs, loop, overlay with a tmpfs upper, copies /lib/modules/$(uname -r) and the helpers into
  /usr/local/bin, then `kill -QUIT 1` -> busybox init ::restart: -> netroot-switch (PID 1) moves
  /dev /proc /sys /run and switch_roots to /sbin/init. Auto flags on the SD card:
  /mnt/sd/rp4pro/usbnet (first line ecm|ncm) and /mnt/sd/rp4pro/netroot (first line = URL);
  kernel rp4pro.netroot=1 is honoured too, but the forced cmdline carries =0.
- Helpers: reboot-bootloader / reboot-recovery (RGU 0x10007024 nibble + syscon-reboot-mode),
  rp4-shot, batt, gpu-test, fan-status (read-only fan/thermal dump), fan-test (fan cdev
  cur_state 1,2,3 x 3 s then 0). netroot copies rp4-shot rp4-diag batt gpu-test fan-status fan-test.
- Modules in the 9/10 initramfs: gpu-sched, panfrost, hynitron_cstxxx. /init loads none of them
  (no mdev/modalias); gpu-test loads panfrost; touch is `modprobe hynitron_cstxxx`.
- Image 11 /init (after gadget + SD mount): modprobe panfrost, then the sound modules
  (snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet snd-soc-aw87390 mt6893-rp4pro), waits 10 s for
  the rp4pro card; SD flags nogpu / noaudio skip. Firmware /lib/firmware/aw87390_acf.bin in the
  initramfs (generated by build11.sh from the vendor blob, not in git); netroot copies /lib/firmware
  into Debian. build11.sh: full `make modules`, modules_install to modfull-11, closure of the wanted
  modules into modstage-11, `depmod -e` (empty log = all symbols resolved). Pre-11 init/netroot kept
  as initramfs-src/init.run10 / netroot.run10 (list.txt now points at the 11 init).
- fbcon=rotate:1 = landscape, D-pad on the left.

## 5. Open issues

- 8c RUNS (panfrost Mali-G77 MC9, glmark2 offscreen 1853, FINDINGS M16/M17). 9 is untested:
  /Volumes/rp4build/out-rp4pro/boot-rp4pro-9.img sha256
  1f4a7f73829454039ce48d116c527fac399a3bfa6a36094400457e0e5e2aabc0 (plan: first-boot.md Run 9).
  pwm-fan starts at full speed at probe until step_wise sets the level. Bus numbering may shift
  with i2c0 enabled (MT6360 lookup by *-0034 is name-based; check batt).
- 9 ran (coordinator): fan PWM states 1/2/3 = pwm 77/140/255 audible, trips OK, batt OK on i2c-1;
  touch probe failed "cst3xx_bootloader_enter unable to enter bootloader mode" (vtp 1.8->2.8 V) ->
  fixed in bd4a4e5a9 (untested).
- 10 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-10.img sha256
  5864d26c9bc77999be75dcbe9cbea4a52fae219049f38d846699d947dd64ba03 (plan: first-boot.md Run 10).
  DRM binds during initcalls: a hang blocks ACM; fallback 9.
- 10 RAN (FINDINGS M20): mediatek-drm card1 + panfrost card0, sway gles2, RetroArch.
- 11 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-11.img sha256
  a6c9c80d4abe17367fa1380f6e050ed17efe40fa0dbce0a155048fb12f5f22b9 (plan: first-boot.md Run 11).
  alsa-utils debs + test tones in out-rp4pro/run11/ (rootfs v3 lacks alsa-utils). Fallback 10.
- 11 RAN: display+GPU, sound card up, speakers work via the HP path (FINDINGS M21).
- 12 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-12.img sha256
  3d8d6ea921ba91b54f17ea1c98ec94f31d71905b3a5d1a85c9bb27a135d00b5f (plan: first-boot.md Run 12).
  No amixer in the initramfs: default speaker mixer state is a rootfs job (handoff-rootfs.md
  queue note). Fallback 11 (GPU: pin max_freq 350000000).
- 13 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-13.img sha256
  0f21afd3a42966bd36098c6b12e0a08623d35416a6b2b19b8dc6b1d102c68a94, rel 7.3.4-rp4pro-g6ec9c790dae3. Config vs 12:
  only the marker and INITRAMFS_SOURCE. Without touch 0007 (superseded, do not flash):
  boot-rp4pro-13-pre14.img 0075d983c10d0b4b1122cae8275c8f735131328b4b6db2aaefed2159921529d7 (g7befbf3071bb).
  Test plan: the DMA/fix13/touch queue notes below. Fallback 12.
- 14 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-14.img sha256
  1601184b625b86a9f5e53ab50fcbf70e265abc930ef3ee1585fc858556412d7c, rel 7.3.4-rp4pro-g8fcddddac2ba (branch rp4pro-boot14,
  patches kernel/rp4pro-boot/patches-run14). Checks: compare_hdr only sizes/id differ, dtb section IDENTICAL, gzip FLG 0;
  embedded cpio matches; depmod -e clean; all modules vermagic g8fcddddac2ba; embedded tree toprgu@10007000 has no
  interrupts, cpufreq@11bc00 (4 regs, irq 0xb3) + cooling maps, adda-dl-gain 0x1f40, i2c0 0xcb/1000 uA, opp-836000000;
  Image cmdline panic=10 softlockup_all_cpu_backtrace=1 ... ramoops.ecc=16 rp4pro=firstboot14, no
  mediatek_cpufreq_mcupm.mode= (driver default 0). Pair with rootfs v7. Test plan watchdog-pstore.md s5 + cpufreq-fan.md
  s4 stage B (vsram now read from the MT6359P registers). Read the old image's pstore BEFORE flashing. Fallback 13.
- 16 untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-16.img sha256
  85e2c7241534b9bbe63c0e4a8cbd2d34ea298d60f384af67f8fc63f24a6d597d (26329088 B), rel 7.3.4-rp4pro-g05323335b91f (branch rp4pro-boot16,
  patches kernel/rp4pro-boot/patches-run16, build16.sh/pack16.sh). Checks: compare_hdr only kernel_size/ramdisk_size/id differ, dtb
  section IDENTICAL, kernel gzip FLG 0x00; embedded cpio matches initramfs-16.cpio; tree clean (not -dirty); depmod -e empty; all 28
  modules vermagic g05323335b91f; modpost only the old mtk_logstore mismatch + 3 missing MODULE_DESCRIPTION (connectivity);
  MTK_COMBO/_WIFI/_BT/BTIF =m, BT=m, CFG80211/RFKILL =y, POWER_RESET_MT6359=y, PM_DEBUG/PM_SLEEP_DEBUG=y. Embedded tree
  (rp4pro-drm-gpu-audio-board.dtb): mali "mediatek,mt6893-mali" (driver forces AArch64 pgtable; panfrost.ko parms legacy_pgtable,
  l2_slow_pwr), i2c0 clock-frequency 0x186a0, pmic-poweroff (mediatek,mt6359-pwrc), consys-reserve-memory@8fb00000 (0x450000) +
  wifi-reserve-memory@bc000000 (0xf20000, size) no-map, consys/wifi okay, toprgu@10007000 without interrupts, 6x
  linux,cpuidle-default-off. Image cmdline: panic=10 softlockup_all_cpu_backtrace=1 ... ramoops.ecc=16 mem_sleep_default=s2idle
  rp4pro=firstboot16. Initramfs: list.txt part identical to 14 (same /init: loads panfrost + sound only, NONE of the Wi-Fi/BT
  modules); modules = 14's closure + connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893 bluetooth
  ecdh_generic ecc kpp (the 7 vendor modules have no alias); /lib/firmware = aw87390_acf.bin + the 11 files of
  /Volumes/rp4build/wifi-fw/lib/firmware (SHA256SUMS ok; mediatek/mt6893/WIFI + BT_Addr). In Debian: netroot `cp -a
  /lib/firmware/. /newroot/lib/firmware/`; Debian /lib is the RELATIVE symlink usr/lib, so the files land in
  /usr/lib/firmware next to regulatory.db (v8) = the kernel loader path /lib/firmware; the drivers use request_firmware with
  relative names (gl_init.c "mediatek/mt6893/WIFI", btmtk_main.c "mediatek/mt6893/BT_Addr"). bluetooth.ko has the normal
  net-pf-31 alias (socket autoload of the BT core only; it powers nothing; bluetooth.service is gated on /sys/class/bluetooth).
  Watchdog: suspend 03e35ead4 + wdt 4956e7126 coexist (stop does not clear WDOG_HW_RUNNING; resume re-runs mtk_wdt_start in the
  same reset-only mode). Pair with rootfs v8. Test plans: gpu-bringup.md s9 T7-T9, touch.md 12, poweroff.md s4, wifi-bt.md s10,
  suspend.md s3. Fallback 14.
- 13u untested: /Volumes/rp4build/out-rp4pro/boot-rp4pro-13u.img sha256
  15ef48be5e3814f188f70c973902e63e9711d0113ce1db91d5a00ab3eac9b1cb, rel 7.3.4-rp4pro-g46ceccf9bbc0 (branch rp4pro-boot13u,
  patches kernel/rp4pro-boot/patches-run13u). = 13 + UFS write guard + DT ufshci/ufs_mphy okay, UFS built as modules
  (ufshcd-core, ufshcd-pltfrm, ufs-mediatek, phy-mtk-ufs in the initramfs); BSG/CRYPTO off. Nothing loads them at
  boot: busybox /init loads no UFS module, and the cmdline carries modprobe.blacklist=ufs_mediatek,phy_mtk_ufs so
  Debian udev skips the OF aliases. Load by hand (explicit names ignore the blacklist), then the block-layer ro sweep:
  `modprobe phy-mtk-ufs && modprobe ufs-mediatek && sh /bin/ufs-ro.sh` (busybox stage; /bin/ufs-ro.sh is in the
  initramfs, not copied into Debian). Check `cat /sys/module/ufshcd_core/parameters/wp_guard` = Y. Stage 1 plan:
  research/ufs-bringup.md section 4. Wi-Fi NOT in 13u: MTK_COMBO/_WIFI/_BT are bool and the connectivity Makefile is
  built-in only (obj-y, MTK_WCN_REMOVE_KERNEL_MODULE), so rp4pro-wifi a0db498fe cannot be modules without porting
  the vendor stack; built in, it would power connsys at boot. Firmware for it is local: vendor_a.img
  (/Volumes/rp4build/audio-vendor/vendor_a.img, /firmware: WIFI_RAM_CODE_soc3_0_1a_1.bin, soc3_0_* , BT_FW.cfg) and
  dumps/fw167-adb/nvdata.img (/APCFG/APRDEB/WIFI, BT_Addr); debugfs -R 'dump ...' in the VM.
- 8a ran and failed (see Run 8a in first-boot.md / LOG); fixed in 10. 8b untested. Images in /Volumes/rp4build/out-rp4pro/, sha256 (full in first-boot.md Run 8):
  8a ee565e26e4063c0a075ba3b9488cd2c408858a7052315bd1f2c4b21e1ab2a524,
  8b 64ec28aaaf5a749339bf9911f2fc8783374bdb604372715aa34bb2f1dea3a353,
  8c 85718e54d74aa7f0ff13529f55404f8a2a9c625990d40bdc8cade0d6e329caa5.
  8a's vendor DRM probes during initcalls; a hang there also takes the ACM shell (no /init yet).
- GPU: 600 mV/350 MHz fixed, no devfreq up to image 11; image 12 adds DVFS 350-836 MHz.
- The section-mismatch modpost warning (mtk_logstore_probe -> fb_probe_display) predates this work.
- MT6360 adc/chg/led/tcpc "Failed to locate of_node": harmless (those drivers are off).
- Gamepad auto_recenter never adopts a rest position beyond 2x deadzone; the right stick drifts
  mechanically, so tune deadzone_right at runtime.
- `batt` reads iio:device0 by index; verify it stays the MT6359 auxadc when more IIO drivers
  are enabled.
- Panel physical orientation is not exported to userspace under simpledrm (the DT panel link
  deferred simpledrm forever, run 5). Compositors need their own transform (sway: transform 90).

## 6. Integration queue (other agents' branches; each needs the owner's go-ahead to test)

| item | branch / worktree | doc | notes |
|---|---|---|---|
| Touch | rp4pro-touch | research/touch.md | IN image 9 (module). Next: orientation result -> maybe drop touchscreen-inverted-x |
| cpufreq + fan | rp4pro-cpufreq | research/cpufreq-fan.md | Fan + trips + read-only MCUPM IN image 9. Next (stage C): image with mediatek_cpufreq_mcupm.mode=1 in the forced cmdline + the cooling maps from 45c5783eb (dropped in cefe37494); owner go needed |
| UFS | rp4pro-ufs (wt-ufs): 6f304db82, 30f88ea35 | research/ufs-bringup.md | Write guard + read-only; stage 1 allows no writes. The base tree disables ufshci and ufs_mphy, so the branch must flip those |
| Wi-Fi/BT | rp4pro-wifi15 (wt-wifi15): 820d4e361 f15e8dfe3 445b90718 (supersedes rp4pro-wifi) | research/wifi-bt.md s8-11 | IN image 16 (modules + firmware in initramfs, not autoloaded) |
| Audio | rp4pro-audio (wt-audio): 23e5483fa aab1353da f0300052d | research/audio.md | IN image 11 (modules + firmware in initramfs) |
| Display stage B follow-up | rp4pro-display | research/display-bringup.md | After 8a: B2 blank/unblank, B3 vsync; then the panel orientation property |
| GPU stage 3 | rp4pro-gpu | research/gpu-bringup.md | Mesa (/Volumes/rp4build/mesa-*); OPP/devfreq later |

Merging more than one fragment needs a combined embedded tree (the Kconfig choices are
exclusive): add a new board dts that includes the base and each stage's overrides.

Queue note (display agent, 2026-12-02; DONE in image 10, commits d11f83786 231dcab7a 3dc2d9b34): image 8a2 = run 8a fix. Cherry-pick from rp4pro-display, in
order: a553a990e (panel), 2ca837e51 (v2 DSI probe/aperture/cmdq), 123de2daf (drm tree aliases + no
secure GCE). They apply cleanly on rp4pro-boot 26d903274 (merge-tree check, no checkout touched).
Build as 8a: rp4pro_defconfig rp4pro_drm.config (MT6893_EMBEDDED_DTB_RP4PRO_DRM); bump the marker.
Only the DRM tree changes; 8b/8c/9 trees are untouched. Check the embedded dtb has aliases ovl0/ovl3/..
and gce_mbox_sec disabled. What to look for: research/display-bringup.md section 8 (end).

Queue note (touch agent, 2026-12-02; DONE in image 10, bd4a4e5a9): run 9 touch fix. Apply rp4pro-touch 491ab0124
(kernel/touch/0004-Input-hynitron_cstxxx-read-firmware-info-first-bootl.patch) on top of the
image 9 tree (0001-0003 are already in 26d903274; driver-only change, no DT/config change).
Probe now reads firmware info first and enters the bootloader only as a fallback (stock order).
Keep touch =m for the next image. Before building, the main session should run the read-only
diagnostic in research/touch.md section 8 on image 9. Look for: "cst3xx firmware version
0x01000003" after modprobe and an input device "Hynitron cst3xx Touchscreen".

Queue note (touch agent, 2026-12-02): run 10 touch NACK [DONE in image 12] (-6 at 0x1a). Apply rp4pro-touch 9b783d787
(kernel/touch/0005-arm64-dts-mt6893-rp4pro-touch-keep-VTP-on-claim-i2c0.patch) on rp4pro-boot; DT only
(mt6893-retroid-rp4pro.dts, so every board tree that includes it gets it), merge-tree clean on
rp4pro-boot 0dc7b4b4e. Changes: MT6360 LDO2 vtp boot-on + always-on (stock regulator-default-on), i2c0
pinctrl GPIO204/205 SCL0/SDA0 pull-up, EINT21 pull-up. Keep touch =m. Before building, the main
session can run the read-only diagnostic in research/touch.md section 9 on image 10. Look for: boot
log vtp enabled 2.8 V; `modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" + input
"Hynitron cst3xx Touchscreen". Still -6 -> run the section 9 diagnostic (valid after a failure now).

Queue note (GPU DVFS agent, 2026-12-02; for image 12, after image 11 audio) [DONE in image 12]: GPU DVFS 350-836 MHz.
Branch `rp4pro-gpu-dvfs` (wt-gpu), on bd4a4e5a9: cherry-pick, in order, 2022b654a (panfrost:
MT6893 OPP config with VGPU+VSRAM, vendor order/settle, mfgpll park/relock as config_clks;
core_clk_rate knob -EBUSY with DT rails) and dec7950dc (rp4pro-gpu.dtsi: 11-step OPP table,
7_vbuck1 range 600-750 mV instead of fixed 600, mali operating-points-v2 + #cooling-cells,
gpu0/gpu1 zones: fan 50/60/70 C, passive 85 C -> GPU devfreq, hot 95, critical 110).
Copies: kernel/gpu/0005-*, 0006-*. `git merge-tree --merge-base=bd4a4e5a9 0dc7b4b4e dec7950dc`
is clean (image 11 touches no GPU file; its drm-gpu-audio tree includes drm-gpu.dts -> gpu.dtsi).
No config change (devfreq/OPP/thermal options already =y, G32). panfrost.ko changes: rebuild the
modules after the commit (release hash) as in build11.sh; bump the marker to firstboot12.
Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb | grep -A3
opp-836000000` and 7_vbuck1 min 600000 / max 750000. Max is 836, not 886: the stock kernel caps
this MT6891-SKU unit at 836 (research/gpu-bringup.md G26). Test recipe: gpu-bringup.md section 7
(per-step pinned soak + thermals). Fallback if the GPU misbehaves: pin
`/sys/class/devfreq/13000000.mali/max_freq` to 350000000 (= image 10/11 behaviour, 600 mV).

Queue note (audio agent, 2026-12-02; run 11 speakers silent) [DONE in image 12]: the speakers are on the MT6359
HEADPHONE buffer, not LINEOUT L (stock AudioParamOptions.xml: MTK_AUDIO_SPEAKER_PATH=int_hp_buf,
SPK_PATH_HP=yes; research/audio.md section 6). Branch `rp4pro-audio-hp` (wt-audio) on rp4pro-boot
0dc7b4b4e: cherry-pick 0c8cd7016 (copy kernel/audio/0004-*). DT: Spk0/Spk1 IN routed from
"Headphone L/R Ext Spk Amp" instead of LINEOUT L (mt6893-retroid-rp4pro-audio.dtsi), plus comments
in mt6893-rp4pro.c (no code change, the .ko only changes by the release hash). Builds with dtc
clean (drm-gpu-audio tree). Rebuild as build11.sh; bump the marker. Check the embedded tree:
`dtc -I dtb -O dts ...drm-gpu-audio-board.dtb | grep audio-routing` shows "Headphone L Ext Spk Amp".
BEFORE rebuilding, the main session can confirm on image 11 with no new kernel:
`W=/tmp tools/audio-diag.sh hp` (amixer only, no raw register writes; reads regmap debugfs).
Test on the new image: `IMG11=0 W=/tmp tools/audio-diag.sh hp`; Headset Volume starts at 18 (-10 dB),
stock speaker gain is index 4 (+4 dB).

Queue note (DMA/GPU-timeout agent, 2026-12-02; for image 13) [DONE in image 13, 5c02719d0 13caa21dc]: run 12 M23 swiotlb + js=1 timeout.
Branch `rp4pro-dma` (worktree /Volumes/rp4build/wt-dma) on rp4pro-boot 67ebb1be5 (= image 12 tip):
fast-forward or cherry-pick, in order, 0641c0219 (mediatek_v2: drm->dev 64-bit streaming mask for
PRIME imports, import refuses non-contiguous / beyond-OVL-mask buffers; built-in, kernel/display/0008)
and 60ea7f209 (panfrost: second "timeout state:" line with live power/MMU/clock state; heap-BO dump
message at info; panfrost.ko changes, kernel/gpu/0007). No DT, no config, no cmdline change
(swiotlb=0 stays on purpose: enlarging it would not help, display-bringup.md S9). Build as
build12.sh (rebuild modules after the commits for vermagic); bump the marker to firstboot13.
Build check done in /Volumes/rp4build/out-dma (Image + modules + dtb, rp4pro_drm_gpu_audio).
On 13: run sway + RetroArch as on 12, then `sh tools/dma-gpu-diag.sh` (read-only). Expect no
"swiotlb buffer is full", at most one "PRIME import refused" info line, display/game unchanged.
If a panfrost timeout recurs, send the FULL two lines ("gpu sched timeout ..." + "timeout state:
...") and the saved /tmp/panfrost-coredump-*.bin; reading guide in gpu-bringup.md section 8.
Fallback: image 12.

Queue note (fix13 agent, 2026-12-02; for image 13) [DONE in image 13, 094bd82eb b519e3d33 25858884f]: touch split read + ADDA_DL_GAIN hold.
Branch `rp4pro-fix13` (worktree /Volumes/rp4build/wt-fix13) on rp4pro-boot 67ebb1be5 (image 12), 3 commits,
fast-forward from 67ebb1be5 (cherry-pick in order or `git merge --ff-only rp4pro-fix13`):
- 094bd82eb Input: hynitron_cstxxx - read registers without a repeated START (kernel/touch/0006). Driver
  only: register pointer write and data read as two transfers under one bus lock, as stock hyn_ts
  (research/touch.md section 10). Keep touch =m.
- b519e3d33 ASoC: mediatek: mt8192: keep the ADDA_DL_GAIN value across streams (kernel/audio/0005):
  gain stored in afe_priv, hw_params uses it; optional DT `mediatek,adda-dl-gain` (+ binding yaml).
- 25858884f arm64: dts: mt6893: rp4pro: ADDA DL gain default 8000 (kernel/audio/0006): rp4pro-audio.dtsi.
Build as build12.sh (same config rp4pro_defconfig + rp4pro_drm_gpu_audio.config, same tree
drm-gpu-audio); full modules again (release hash changes; snd-soc-mt8192-afe and hynitron_cstxxx .ko
change); bump the marker to firstboot13. Check build: /Volumes/rp4build/out-fix13/build.sh (O=out-fix13/obj,
no initramfs/pack), result: Image + modules + drm-gpu-audio dtb exit 0, W=1 on hynitron_cstxxx.o and mt8192-dai-adda.o clean, embedded tree has mediatek,adda-dl-gain = <0x1f40>.
Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb | grep adda-dl-gain`
= <0x1f40>.
Before flashing 13, the main session can run the touch diagnostic in research/touch.md section 10 on image
12 (no register writes; one pointer write + separate read shows whether the split read is the fix).
What to look for on 13: `modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" + input
"Hynitron cst3xx Touchscreen" (then touch.md section 5 steps 3-6). Audio: `amixer -c rp4pro cget
name=ADDA_DL_GAIN` = 8000 at boot and still 8000 after a stream; set 4000, play again, still 4000.
Rootfs: v6 overlay (built: /Volumes/rp4build/rootfs/v6) sets 8000 too and steps it with the volume keys (handoff-rootfs.md).

Queue note (touch14 agent, 2026-12-02; for image 13, after fix13) [DONE in image 13, 6ec9c790d]: touch i2c0 pad state.
Branch `rp4pro-touch14` (worktree /Volumes/rp4build/wt-touch14) on rp4pro-fix13 25858884f, 1 commit, fast-forward
from fix13 (or cherry-pick after it):
- 1fa807463 arm64: dts: mt6893: rp4pro: touch i2c0 pads RSEL 011 + 1000 uA as stock (kernel/touch/0007). DT only
  (base mt6893-retroid-rp4pro.dts i2c0_pins; reaches every tree through the include). 0005's plain bias-pull-up
  made pinctrl clear the I2C pad EH bits of GPIO204/205; stock/reference is RSEL 3 + EH 7 (research/touch.md
  section 11). No config/driver change; keep touch =m.
Build as build12.sh / fix13; check build /Volumes/rp4build/out-touch14/build.sh (O=out-touch14/obj, no initramfs/pack).
Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb | grep -A6 i2c0-pins` shows
`bias-pull-up = <0xcb>` and `drive-strength-microamp = <0x3e8>`.
Before building, the main session can test the same pad values on image 12 with tools/touch-pad.py (touch.md 11,
SoC pad registers only, reversible, owner go). On 13: `python3 tools/touch-pad.py read` -> eh 7/7, rsel 3/3; then
`modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" + "Hynitron cst3xx Touchscreen".

Queue note (cpufreq stage C agent, 2026-12-03) [0005+0006 IN image 14]: CPU DVFS image 13b, owner-present test only.
Branch `rp4pro-cpufreq-c` (worktree /Volumes/rp4build/wt-cpufreqc) on rp4pro-boot 67ebb1be5:
587979db8 driver rework (MT6359P vsram registers fixed, vendor-limit checks, alive ping, stale-bit
clear, slowest-OPP request before on-marks, CSRAM read-back, mbox1 IRQ for MCUPM notifications,
"firmware at OPP 15" check, on/off marks), 717132b20 dtsi (mbox0 reg, mbox1 GIC SPI 179, cpufreq
cooling maps), 44369bc8c rp4pro_mcupm_dvfs.config (forced cmdline mode=1, marker firstboot13b).
Copies kernel/cpufreq/0005-0007. Built by out-rp4pro/build13b.sh (O=obj-13b, initramfs-13b.cpio,
list-13b.txt; same initramfs content as 12): boot-rp4pro-13b.img sha256
a7e2914cf837803c634648c2825945dd52a738774a32908b855a32f23055b3a9 (checks in cpufreq-fan.md section 5). Test: cpufreq-fan.md section 4 stage C. Fallback 12. For the next integrated image
take 0005 + 0006 only (mode=0 stays read-only but prints correct vsram); add 0007 only for a DVFS image.

Queue note (wdt agent, 2026-12-03; for image 14) [DONE in image 14, 0cb98978b 692332e93 4874ccc07]: hang recovery - watchdog, lockup/hung-task panic, panic=10,
ramoops ECC. Branch `rp4pro-wdt` (worktree /Volumes/rp4build/wt-wdt) on rp4pro-boot 67ebb1be5, 3 commits
(kernel/wdt/0001-0003); research/watchdog-pstore.md. Cherry-pick in order onto the image 13 tip:
- 4956e7126 watchdog: mtk_wdt: program the mode of a bootloader-started watchdog (driver, built in).
- 6954cb575 dts: base mt6893-retroid-rp4pro.dts `&toprgu` `/delete-property/ interrupts;` (as stock).
- ca7a2abea rp4pro_defconfig: WATCHDOG_SYSFS, soft/hard(buddy)lockup + hung-task (120 s) detectors that
  panic, PANIC_ON_OOPS; CMDLINE `panic=0` -> `panic=10 softlockup_all_cpu_backtrace=1`, `ramoops.ecc=0` -> `=16`.
  CONFLICT EXPECTED on the CONFIG_CMDLINE line with the firstboot13/14 marker bump: resolve by hand, keep
  both edits. No fragment overrides any of these options (checked).
Check build: /Volumes/rp4build/out-wdt/build.sh (rp4pro_defconfig + rp4pro_drm_gpu_audio.config,
Image + modules + drm-gpu-audio dtb, W=1 mtk_wdt.o). Check the embedded tree: `dtc -I dtb -O dts
.../rp4pro-drm-gpu-audio-board.dtb | grep -A8 "toprgu@10007000"` has no `interrupts`. `grep -E
"panic=10|ecc=16" obj/.config`.
BEFORE flashing 14: read /sys/fs/pstore of the old image (ecc=16 discards the ecc=0 records). Test plan
(read-only checks, then a sysrq-c panic test and a /dev/watchdog expiry test, both reboot): watchdog-pstore.md
section 5. Rootfs side (RuntimeWatchdogSec, pstore Unlink=no): handoff-rootfs.md wdt queue note.
Fallback: image 13.

Queue note (touch15 agent, 2026-12-03; for image 15) [DONE in image 16]: image 13 touch result analysed (touch.md section 12).
Branch `rp4pro-touch15` (worktree /Volumes/rp4build/wt-touch15) on rp4pro-boot14 8fcddddac, 2 commits, fast-forward:
- ab33926c5 Input: hynitron_cstxxx: retry firmware info after reset (3 tries), chkcode hex + raw bytes, reset after
  a failed bootloader handshake (kernel/touch/0008). Driver only, touch stays =m.
- 5859c4af7 arm64: dts: rp4pro: i2c0 clock-frequency 100 kHz (kernel/touch/0009). DT only (base dts; reaches every tree).
Check build: /Volumes/rp4build/out-touch15/build.sh (rp4pro_defconfig + rp4pro_drm_gpu_audio.config, Image + drm-gpu-audio
+ base dtb, W=1 hynitron_cstxxx.o). Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb |
awk '/i2c0@11015000 \{/{f=1} f&&/clock-frequency/{print;exit}'` -> `clock-frequency = <0x186a0>;`.
Before image 15, the main session can run tools/touch-i2c.py on 13/14 (touch.md 12.1; stock writes + GPIO20 reset only).
Test on 15: `modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" + "Hynitron cst3xx Touchscreen".
Fallback: 14.

Queue note (poweroff agent, 2026-12-03; for the image after 14) [DONE in image 16]: MT6359 power-off as stock + boot-reason log.
Branch `rp4pro-poweroff` (worktree /Volumes/rp4build/wt-poweroff) on rp4pro-boot14 8fcddddac, 2 commits
(kernel/poweroff/0001-0002), fast-forward from boot14; research/poweroff.md.
- 955c883f6 power: reset: add MT6359 PWRHOLD power-off driver (drivers/power/reset/mt6359-poweroff.c,
  POWER_RESET_MT6359, rp4pro_defconfig =y): sys-off handler clears 0xa08 bit 0 like stock
  mt6358_power_off, waits up to 8 s for the power key release first, PSCI SYSTEM_OFF stays fallback;
  probe logs PONSTS/POFFSTS (read-only).
- 5f4c56780 dts: base mt6893-retroid-rp4pro.dts root node `pmic-poweroff` (mediatek,mt6359-pwrc,
  mediatek,pwrap-pmic = <&main_pmic>).
Finding: mainline already powers off through ATF (PSCI SYSTEM_OFF = same PWRHOLD clear); the likely
cause of "does not stay off" is USB attached -> LK charger boot -> our kernel (stock does the same,
showing a charging screen), or the power key still held (rp4-powerkey fires while held). The driver adds
the log to tell which. Check build: /Volumes/rp4build/out-poweroff/build.sh (O=out-poweroff/obj, no
initramfs/pack). Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb | grep -A3
pmic-poweroff`. Test plan: poweroff.md section 4. Fallback: image 14.

Queue note (GPU fault agent, 2026-12-03; for the image after 14) [DONE in image 16]: panfrost fixes + diagnostics for the run-13
PPSSPP faults/wedge (gpu-bringup.md s9). Branch `rp4pro-gpu15` (worktree /Volumes/rp4build/wt-gpu15) on
rp4pro-boot14 8fcddddac, 4 commits, fast-forward from boot14, panfrost only (kernel/gpu/0008-0011):
- 28f92ce4e mt6893 AArch64 page tables by default (stock kbase r32p1 has only this mode; upstream did the same
  for MT8188/8192); `panfrost.legacy_pgtable` 0644 switch for new contexts.
- 0c716dbe1 wedge guard: register snapshot ("wedge state") at the first soft reset timeout / AS_ACTIVE stuck;
  after 3 soft reset timeouts in a row the GPU is marked wedged (no more resets, no 100 ms atomic spins, jobs
  fail -EIO) so the system stays alive instead of the run-13b reset storm.
- 372468f57 fault lines name the owning process and say whether the CPU page table maps the faulting VA.
- 95463f31c GPU2017-1336 workaround: GPU clock parked on 26 MHz around L2 power transitions; `panfrost.l2_slow_pwr`.
Standalone diag image: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build15g.sh` then
`orb -m debian bash -c 'cd /Volumes/rp4build/out-rp4pro && ./pack14.sh 15g obj-15g initramfs-15g.cpio'`
(obj-15g, modstage-15g, initramfs-15g.cpio; marker stays firstboot14). BUILT: /Volumes/rp4build/out-rp4pro/boot-rp4pro-15g.img sha256 47760a54dea6fcd623db5e4d591083d80a52088d8bb9195e9fa7352cdad628ff, rel 7.3.4-rp4pro-g95463f31c268, embedded cpio matches, compare_hdr pass (dtb section IDENTICAL, FLG 0x00); no new panfrost warnings. Not flashed. Test plan:
gpu-bringup.md s9 (T1-T6 on 14 without a new kernel, T7-T9 on 15g). Fallback: 14.

Queue note (wifi15 agent, 2026-12-03; for the next image after 14) [DONE in image 16] : Wi-Fi/BT as loadable modules, nothing at boot.
Branch `rp4pro-wifi15` (worktree /Volumes/rp4build/wt-wifi15) = rp4pro-boot14 8fcddddac + 3 commits (kernel/wifi15/0001-0003):
- 820d4e361 rp4pro-wifi a0db498fe cherry-picked (soc3_0 files for the RP4 firmware ABI, wifi dtsi with the consys/wifi
  carve-outs at 0x8fb00000/0xbc000000, fragment). Conflict at the end of mt6893-retroid-rp4pro.dts: keep 14's block, append
  the wifi include. The carve-outs (20.3 MB, no-map) apply to every variant built from this tree.
- f15e8dfe3 MTK_COMBO/_WIFI/_BT tristate, per-directory modules, wlan `autopower` param + clean exitWlan.
- 445b90718 modpost fixes.
Build: `make rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config` (fragment LAST; it only adds =m options plus
MTK_COMBO_CHIP_CONSYS_6893/DEDICATED_LOG_PATH=y; cfg80211/rfkill stay =y). Check build: /Volumes/rp4build/out-wifi15/build.sh +
build2.sh (BUILD-OK, depmod -e clean). For the image, as build14.sh: append `wlan_drv_gen4m_6893 bt_drv_6893` to WANT (closure
adds connadp conninfra connfem wmt_chrdev_wifi btif_drv bluetooth, ~3.2 MB stripped), and add the firmware tree:
run `tools/wifi-firmware.sh` (writes /Volumes/rp4build/wifi-fw/lib/firmware, VENDOR BLOBS: never into git) and put its
files into the initramfs /lib/firmware next to aw87390_acf.bin (mediatek/mt6893/ subdir included); netroot copies both into
Debian. /init must NOT load any of these modules; no modalias exists, so udev will not either.
Check: `modinfo -F alias` empty for all 7; embedded tree has consys-reserve-memory@8fb00000 + wifi-reserve-memory@bc000000
(with `size`), consys/wifi okay. Test plan: research/wifi-bt.md section 10 (scan only first; owner go-ahead). Rootfs needs
iw rfkill wireless-regdb (scan), wpasupplicant, bluez (handoff-rootfs).


Queue note (suspend agent, 2026-12-03; for the next image after 14) [DONE in image 16]: suspend stage 1 groundwork, research/suspend.md.
Branch `rp4pro-suspend` (worktree /Volumes/rp4build/wt-suspend) on rp4pro-boot14 8fcddddac, 5 commits, fast-forward
(copies kernel/suspend/0001-0005):
- 72520be9a cpuidle: dt_idle_states honours `linux,cpuidle-default-off` (local) -> state registered but disabled.
- 5df7c2752 dts (base rp4pro.dts, every tree): the six stock idle states get "arm,idle-state" + default-off. Today
  cpuidle-psci registers none (only "mediatek,idle-state"), so CPUs only WFI.
- 03e35ead4 mtk_wdt: stop/restart a kernel-fed running watchdog (WDOG_HW_RUNNING, no opener) across system sleep.
- 60368d105 ASoC rp4pro card: snd_soc_pm_ops (snd-soc-mt6893-rp4pro .ko changes).
- 406a6027a rp4pro_defconfig: CMDLINE `mem_sleep_default=s2idle` (TF-A advertises SYSTEM_SUSPEND, so "mem" would be deep),
  PM_DEBUG + PM_SLEEP_DEBUG. CONFLICT EXPECTED on CONFIG_CMDLINE with a marker bump: keep both.
Check build PASSED: /Volumes/rp4build/out-suspend/build.sh (rp4pro_defconfig + rp4pro_drm_gpu_audio.config, Image +
modules + drm-gpu-audio dtb, W=1 on the 3 touched .o). Rebuild modules after the commits (release hash).
Check the embedded tree: `dtc -I dtb -O dts .../rp4pro-drm-gpu-audio-board.dtb | grep -c cpuidle-default-off` = 6
and `grep mem_sleep_default obj/.config`.
Boot behaviour unchanged with no user action (states disabled, nothing suspends by itself). Test: suspend.md section 3
(stage 0 read-only on any image; 1a idle states at runtime; 1b-1d s2idle with pm_test + rtcwake). Fallback: image 14.

Queue note (boot-loop agent, 2026-12-03; image 16 boot loop, offline analysis, no device commands): 16 = enumerates "RP4 Pro
mainline console" ~18 s after the preloader, ACM silent, reset ~25 s later, loop. Diff 16 vs 14 by what actually RUNS before
the busybox getty:
- /init (unchanged since 11, identical in 14/15g/16 cpio) binds the ACM gadget, mounts SD, then SYNCHRONOUSLY `modprobe panfrost`
  + the 5 sound modules (+10 s card wait), and only then `exec busybox init`, which starts the ttyGS0 getty. So "enumerated
  but zero bytes" = /init never got past the module stage; a reset ~25 s later = hard stall (buddy hardlockup 10 s + panic=10,
  or the 31 s TOPRGU watchdog), not a deadlock (hung-task is 120 s).
- gpu15: only 37ce05892 (L2 slow clock) changes the probe path: panfrost_device_reset() at the end of probe (and every runtime
  resume/suspend, first one 50 ms after probe) now parks mfg_sel on 26 MHz (clk_set_parent) and holds devfreq->lock across the
  soft reset + L2 power-on/off. AArch64 pgtable (b4a6ac94a) only acts at context creation (no client in busybox), wedge guard
  and fault-owner only on resets/faults. 15g (= 14 + gpu15 only) also never gave a console (confounded run). -> TOP SUSPECT.
- suspend branch: mtk_wdt change (0614208bf) only in mtk_wdt_suspend/resume (system sleep), nothing at boot; the ASoC pm_ops
  only at sleep; idle states are registered with CPUIDLE_FLAG_OFF (core sets DISABLED_BY_USER in __cpuidle_register_device),
  only WFI runs, but cpuidle-psci now registers and the TIMER_STOP states turn tick broadcast on. -> second.
- wifi15: no built-in consys code (System.map), modules never loaded; carve-outs 0x8fb00000+0x450000 and 0xbc000000+0xf20000
  overlap no other reserved region; kernel _end 0x43290000 phys (0x40080000 + 52.9 MB) far below the 0x47c80000 dtb/tags and
  0x48090000 pstore; initramfs gzip 4.7 MB embedded, unpack < 1 s. Gadget appears, so the kernel boots. -> unlikely.
- touch15: hynitron is =m and not loaded by /init (100 kHz only matters once bound). poweroff: probe only reads 5 PMIC regs and
  registers a sys-off handler. -> unlikely.
Bisect images (all /init v2: getty first, module stage in the background 15 s later, `touch /tmp/hold` skips it,
`rp4-modules` runs it by hand; progress + uptime to kmsg AND /dev/pmsg0, heartbeat every 2 s for 150 s; previous boot's
pstore copied to /tmp/pstore-prev + summary in /tmp/pstore-summary.txt; per-image /etc/rp4-bisect). Sources:
initramfs-src/init.v2 + bisect/rp4-bisect-<tag>, list-<tag>.txt; build16x.sh (16d/16n/16g, image-16 kernel, only the
embedded cpio differs, obj-16 restored afterwards) + pack16x.sh; build16s.sh (branch rp4pro-boot16s, wt-boot16s,
obj-16s) + pack16.sh 16s obj-16s initramfs-16s.cpio. Copies in kernel/rp4pro-boot/ (initramfs/init.v2, initramfs/bisect,
patches-run16s). In likelihood order:
1. `boot-rp4pro-16n.img` sha256 1b1de048deb3c45296cfb742855aa012e2eda7dcdd74a018afe66dd8ab34ef59 - 16 kernel, panfrost loaded
   with `l2_slow_pwr=0`: tests the L2 slow-clock WA 37ce05892. Boots + GPU up = that commit (fix: default 0 or rework).
2. `boot-rp4pro-16g.img` sha256 3b8ade70ed2b3e90de46053f3df2bf6c79e79f4723403b7ca9e4668173abf2e4 - 16 kernel, panfrost NOT
   auto-loaded (audio still is): tests "panfrost probe at all". 16g ok + 16n loops = other gpu15 code at probe.
3. `boot-rp4pro-16d.img` sha256 7f71711a9eff5423a49f368d2ac9909f0dcdea05557dd6b79ecb8cb41a128515 - 16 kernel, defaults
   (as 16) with /init v2: reproduces with logs. Expect a prompt ~2 s after enumeration; if it dies ~10-25 s after
   "gpu: modprobe panfrost (BEGIN)" the module stage is it. On the NEXT boot, inside the 15 s window: `touch /tmp/hold;
   cat /tmp/pstore-summary.txt`. Then by hand: `modprobe panfrost l2_slow_pwr=0` (or `rp4-modules`).
4. `boot-rp4pro-16s.img` sha256 f29bb0d60c507cd1ea921361a2fe30239102ec78eac10e607ddca5ad611b3e58 - 16 WITHOUT the 5
   rp4pro-suspend commits (branch rp4pro-boot16s a738203dc, rel g a738203dce17, marker firstboot16s, no mem_sleep_default,
   no idle states in the embedded tree), defaults: tests cpuidle registration / wdt / pm_ops.
All four: compare_hdr pass (dtb section IDENTICAL, FLG 0x00), embedded cpio matches, depmod -e clean (16s). Suggested
order on the device: 16d first if a read of the 16 pstore is wanted (the first 16d boot shows the last 16 loop's
console-ramoops in /tmp/pstore-summary.txt, if DRAM survived the flash path), else 16n. Fallback 14. Note: v2 /init loads
modules 15 s after the console instead of before it; netroot right away may start before panfrost is loaded (wait for
"rp4pro-init: ... modules: done" in dmesg, or run rp4-modules first). Auto-netroot (SD flag) still loads them first.

### Image 17 (queue note 2026-12-03, l2/pstore/ptw agent; built, NOT flashed, nothing pushed)
Branch rp4pro-boot17 (worktree /Volumes/rp4build/wt-boot17) = rp4pro-boot16 05323335b + 4 commits
(kernel/rp4pro-boot/patches-run17): 5c8305558 panfrost l2_slow_pwr default 0 (param kept; =1 froze the SoC at probe),
f54c50af8 pstore/ram attach state per zone at pr_info, ed6593b80 cmdline `pstore.compress=none`,
`ramoops.record_size=0x10000`, marker firstboot17, 47f34af16 panfrost `ptw_uncached` switch (0644, default 0).
Build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build17.sh` (obj-17 = the renamed obj-15g, disk was at 3.7 GiB
free), pack: `cd /Volumes/rp4build/out-rp4pro && orb -m debian bash -c './pack16.sh 17 obj-17 initramfs-17.cpio'`.
Image: `/Volumes/rp4build/out-rp4pro/boot-rp4pro-17.img` sha256 ed57c67f57b90bf8ddd7bffd4dd1c89ea7d317dd94a7b109a83e6bd89bb435ca (rel 7.3.4-rp4pro-g47f34af16111).
initramfs = list.txt with /init = initramfs-src/init.v3 (v2 shell-first + boot id, pstore attach lines/markers/plain-text
crash summary), /bin/usbnet = usbnet.v17 (`usbnet ecmlog`: ECM + second ACM port ttyGS1 streaming /dev/kmsg; default
`usbnet`/`usbnet ecm` unchanged), /bin/rp4-pstore-check; same modules (rebuilt for this release) + Wi-Fi/BT firmware as 16.
No /etc/rp4-bisect (v3 defaults: VARIANT=17, MOD_DELAY=15, panfrost with no extra args). Copies: kernel/rp4pro-boot/
initramfs/{init.v3,usbnet.v17,rp4-pstore-check}, build17.sh, rp4pro_defconfig. Host: tools/acm/*.py now pick
sorted(cu.usbmodem*)[0] (the shell); tools/acm/acmklog.py reads the highest one (log port).
Checks: compare_hdr vs stock boot_a: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG 0x00. Embedded cpio matches initramfs-17.cpio; /init, /bin/usbnet, /bin/rp4-pstore-check byte-identical to the v3 sources (busybox sh -n ok); depmod -e clean; all vermagic g47f34af16111; panfrost.ko has parm ptw_uncached + l2_slow_pwr "default off"; Image carries rp4pro=firstboot17, pstore.compress=none, record_size 0x10000; wifi-fw SHA256SUMS ok.
Test order: watchdog-pstore.md s7 "Test plan B" steps 1-5 (pstore persistence, busybox only) then gpu-bringup.md s10 (T10.1-T10.5). Pair with
rootfs v8. Fallback 16d (with `modprobe panfrost l2_slow_pwr=0`) or 14.

### Image 18 (queue note 2026-12-03; built, NOT flashed, nothing pushed)
Branch rp4pro-boot18 (worktree /Volumes/rp4build/wt-boot18) = rp4pro-boot17p 804da40ab (75c0306e0 ramoops carve-out
rp4pro-ramoops@200000000, 804da40ab cmdline ramoops.mem_address=0x200000000) + 8730b00ab marker firstboot18
(kernel/rp4pro-boot/patches-run18). Nothing else in the kernel.
Build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build18.sh` (fresh obj-18, full build), pack:
`cd /Volumes/rp4build/out-rp4pro && orb -m debian bash -c './pack16.sh 18 obj-18 initramfs-18.cpio'`.
Image: `/Volumes/rp4build/out-rp4pro/boot-rp4pro-18.img` sha256 9b9f18c60cf115a66b417b51025b34e8a902b253c2d0576fcfc100186904220a
(26339328 B, rel 7.3.4-rp4pro-g8730b00ab852).
initramfs: /init = kernel/rp4pro-boot/initramfs/init.v4 (= repo init.v3 with the prog() fix, VARIANT=18, "init v4"
marks; module stage unchanged: panfrost + sound after 15 s, /tmp/hold skips), /bin/usbnet = usbnet.v17 (unchanged,
ecmlog), /bin/rp4-pstore-check = repo version (17p: also prints the LK window headers lk-dmesg0/lk-console), copied
to initramfs-src/rp4-pstore-check.18 (17's copy left intact). Modules/firmware: same file list as 17 (28 .ko,
12 firmware files incl. Wi-Fi/BT vendor blobs, not in git).
Checks: compare_hdr vs dumps/fw167/boot_a.bin: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL;
gzip FLG 0x00. Embedded cpio matches initramfs-18.cpio; /init, /bin/usbnet, /bin/rp4-pstore-check byte-identical to
the repo sources (busybox sh -n ok); depmod -e clean; all 28 vermagic g8730b00ab852; 7 Wi-Fi/BT modules, no
aliases; wifi-fw SHA256SUMS ok; Image cmdline has ramoops.mem_address=0x200000000, pstore.compress=none,
rp4pro=firstboot18; built dtb has rp4pro-ramoops@200000000 (1 MiB, no-map).
Pair with rootfs v9 (handoff-rootfs.md). Test list: research/test-18-v9.md (A: pstore marker on the new region,
B: Wi-Fi/BT/country/5 GHz/networkd/touch). Fallback 17 (+v8), 16d, 14.

### Image 21v: CPU DVFS fix test image (2026-12-03, cpufreq21v agent; built, NOT flashed, nothing pushed)
Run 21t (image 21 kernel, mode=1) started MCUPM DVFS but no OPP ever changed. Root cause (research/cpufreq-fan.md s7,
FINDINGS P9): mcupm_fast_switch() used cpufreq_table_find_index_dl() on the driver's ascending table, so every
schedutil request became OPP 15. Branch rp4pro-boot21v (worktree /Volumes/rp4build/wt-boot21v, LOCAL ONLY) =
rp4pro-boot21 c83f90cee + a20b8aad7 (fix: cpufreq_table_find_index_l) + e0c242841 (debugfs state/fwlog, trace=N
monitor) + 7f519649c (rp4pro_21v.config). Patches kernel/cpufreq/0010-0012.
- Cmdline = image 21's with `cpufreq.default_governor=userspace mediatek_cpufreq_mcupm.trace=240 rp4pro=firstboot21v
  mediatek_cpufreq_mcupm.mode=1` (userspace default ONLY for this test image: OPP steps by hand first).
- Build `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build21v.sh'` (obj-21v; = build21.sh + tree/fragment/
  extra checks), pack `./pack16.sh 21v obj-21v initramfs-tiny.cpio`, check `./check21v.sh` (repo copies in
  kernel/rp4pro-boot/). Embedded initramfs = image 21's (40 modules + firmware), tiny packed ramdisk.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21v.img sha256
  8fb27c232d2654d35edd6ea196b4fc9f66cc8639f50adb5cb4f361a13b372f0c (22116352 B, rel 7.3.4-rp4pro-g7f519649c05e);
  kernel_size 0x14e29c8 + ramdisk_size 0x5a = 21899810 B = 20.885 MiB (<= 25 MiB).
- Test: research/cpufreq-fan.md s7 "Device test plan for 21v", helper tools/acm/rp4-cpufreq-test.
- For the next integrated image (22 line): cherry-pick a20b8aad7 (and e0c242841 if the diagnostics are wanted; they
  are silent with trace=0); do NOT take 7f519649c. Any image that keeps mode=1 without a20b8aad7 runs every cluster
  at its slowest OPP under schedutil.

### Images 23 / 23u: 22 + CPU DVFS (mode=1, schedutil) + no LEDs (2026-12-03 night; built, NOT flashed, nothing pushed)
Branches (LOCAL ONLY, worktrees /Volumes/rp4build/wt-boot23, wt-boot23u; patches kernel/rp4pro-boot/patches-run23/{23,23u}):
- rp4pro-boot23 = rp4pro-boot22 (c83f90cee + 464f1785c + 10ac23bdb) + ac90e46c0 (= a20b8aad7, fast-switch lookup fix)
  + e4362eb8e (= e0c242841, diagnostics; trace 0 = silent) + c6ca6d22b (MT6360 led-controller node removed: the handheld
  has no indicator LED, the pinhole is the microphone; leds-mt6360 never binds, the sinks stay as the bootloader left
  them, ISINK1 in hardware charge-indicator mode) + 585117b26 rp4pro_23.config (22 cmdline, firstboot23, mode=1; no
  governor/trace on the cmdline, schedutil = defconfig default). MCUPM driver source byte-identical to 21v's.
- rp4pro-boot23u = rp4pro-boot23 + the 22u USB-C picks (4bef31796 3807a2c7c baf7eee09 218010497 77c652485, clean) +
  e8d071250 rp4pro_23u.config (firstboot23u). tcpci_mt6360 + mt6360_charger =m without modalias (load by hand, charger first).
Why schedutil: research/cpufreq-fan.md s8 (run 21v: schedutil drove all clusters to the top OPP via fast_switch and
the 82 C trip stepped L/B down; the "stuck at minimum" load output was the helper's 80 C guard). Runtime fallback:
`sh /tmp/cft down` or echo userspace into each policy's scaling_governor.
LED choice: dropped instead of restoring 21's two software LEDs (led@1/@2): nothing is wired, so exposing
/sys/class/leds/*:indicator only invites userspace to drive unconnected sinks. leds-mt6360/ledtrig modules stay in the
tarball (inert without the node).
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23.sh 23 23u'` (= build23.sh via snapshot, pack16.sh <V>
obj-<V> initramfs-tiny.cpio, check23.sh <V>; repo copies kernel/rp4pro-boot/{build,check,run}23.sh). Embedded cpio and
initramfs scripts = 22's (init.v6 VARIANT=23/23u).
- 23: /Volumes/rp4build/out-rp4pro/boot-rp4pro-23.img sha256 cd5ae8adc79b0387c88d2e0aeac69341a984e6f777fb2d140751b429be05443a
  (18092032 B, rel 7.3.4-rp4pro-g585117b2665c); sum 0x110c646 + 0x5a = 17876640 B = 17.048 MiB (8337760 B under 25 MiB).
  Tarball mods/rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz (4059295 B) sha256 b0933d1a5661e2178a22430cc0b1aa3426e6d096f02308d4e405f83f443ad9a0.
- 23u: /Volumes/rp4build/out-rp4pro/boot-rp4pro-23u.img sha256 c35cad5473d40c85b3ac91b0df7ab5e27d5bc61aee33c7ff9eb594c78ae8b92e
  (18092032 B, rel 7.3.4-rp4pro-ge8d071250667); sum 0x110c2d4 + 0x5a = 17875758 B = 17.048 MiB (8338642 B under 25 MiB).
  Tarball mods/rp4pro-mods-7.3.4-rp4pro-ge8d071250667.tar.gz (4065915 B) sha256 399403ad5df3c7e2bdbee6112fea16a22097528af320815b369b333c1deb8d2b.
Checks (check23.sh = check22.sh adapted, both PASS): header vs fw167 boot_a (only sizes/id differ, dtb IDENTICAL, FLG 0),
tiny ramdisk, packed kernel = obj Image, sum <= 25 MiB, minimal embedded cpio (16 files) byte-identical scripts, Image
cmdline firstboot<V> mode=1 + UFS blacklist, no governor/trace override, .config schedutil default + MCUPM =y, driver =
21v source + diagnostics strings in the Image, 'not settled'; tarball sha/owners/layout/vermagic/depmod -e (+UFS)/Wi-Fi fw
sums/no aliases; panfrost + built-in params; embedded DT: cpufreq-mcupm node, no mt6360-led / no indicator, 800 mV GPU
ceilings, ramoops, misc20, UFS okay + ldo_vemc_1 (+ TCPC/charger/OTG on 23u).
Test: LOG.md 2026-12-03 night image23 entry / the agent report (flash, rp4-modules with the 23 tarball, cft schedutil
steps). Fallback 22 (8e7f44b2) or 21v (8fb27c23).

### Images 22 / 22u: option B (minimal embedded initramfs, modules+firmware tarball) (2026-12-03; built, NOT flashed, nothing pushed)
Branches (LOCAL ONLY, worktrees /Volumes/rp4build/wt-boot22, wt-boot22u; patches kernel/rp4pro-boot/patches-run22/{22,22u}):
- rp4pro-boot22 = rp4pro-boot21 c83f90cee + 464f1785c rp4pro_22.config (21n cmdline with marker firstboot22: CPU DVFS
  mode=0, UFS blacklist) + 10ac23bdb misc dtsi: all four MT6360 sinks as plain software LEDs (led@0 ISINK1 enabled,
  no trigger, default off; new led@3 ISNKML white indicator; 6 mA cap, ISNKML rounds to 5 mA) to find the D-pad LED.
  Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config rp4pro_22.config rp4pro_ufs_mod.config.
  DT = 21n's (ufshci/ufs_mphy okay, ldo_vemc_1, VUFS always-on: never booted before; the 21n loops were size only).
- rp4pro-boot22u = rp4pro-boot22 + rp4pro-usb21 picks (86bd24cfa 9f8ccb7d0 32df85c22 d24bd3498 dcf846116; dts include
  conflict with misc20 resolved by keeping both) + rp4pro_22u.config (marker firstboot22u). Config adds rp4pro_usb.config
  before rp4pro_22u.config. tcpci_mt6360 + mt6360_charger =m WITHOUT modalias (load by hand, charger first).
Option B (FINDINGS M18): embedded cpio = list.txt + rp4-pstore-check, rp4-fetch-mods, rp4-ufs-ro, ufs-ro.sh, dir /lib
(16 files, 2.6 MB raw, 1.31 MB gz; no modules, no firmware); packed ramdisk = initramfs-tiny.cpio (512 B).
Modules + firmware + UFS stack: out-rp4pro/mods/rp4pro-mods-<rel>.tar.gz (+ .sha256), entries lib/modules/<rel>
(closure + depmod files), lib/firmware (aw87390 + Wi-Fi/BT VENDOR blobs: never in git/public), lib/ufs-ro (order + 4 .ko).
initramfs scripts (repo kernel/rp4pro-boot/initramfs): init.v6 (= v5 + rp4-modules fetches the tarball when
/lib/modules/<rel>/modules.dep is absent; auto stage at 15 s logs and exits if it cannot; SD auto-netroot order now
usbnet -> netroot --prepare -> rp4-modules auto -> switch), netroot.v6 (fetches the tarball from the rootfs URL's
directory, or the SD, before copying /lib/modules + /lib/firmware; failure = warning, switch continues),
rp4-fetch-mods (sources: arg, /mnt/sd/rp4pro/<name>, /mnt/sd/rp4pro/mods-url, http://10.55.0.2:8000/; sha256 check when
the .sha256 is served; refuses entries outside lib/modules/<rel>, lib/firmware, lib/ufs-ro; lock against parallel runs;
chroot-tested: no-network fail, http ok, already-installed, bad sha, SD without sha, foreign entry, 404),
rp4-ufs-ro.v6 (fetches first when /lib/ufs-ro is absent). Rescue unchanged (ACM, pstore summary, touch /tmp/hold).
Serve: copy rp4pro-mods-<rel>.tar.gz and .sha256 into the rootfs http.server directory (e.g. /Volumes/rp4build/rootfs/v11/;
rootfs.squashfs untouched) or into /rp4pro/ on the microSD.
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run22.sh 22'` (= build22.sh via snapshot, pack16.sh <V> obj-<V>
initramfs-tiny.cpio, check22.sh <V>; logs run<V>.log, check<V>.log). Single kernel pass. build22.sh copies modules.builtin from
the obj dir when modules_install skips it (seen on 22).
- 22: /Volumes/rp4build/out-rp4pro/boot-rp4pro-22.img sha256 8e7f44b2d14f58fe77fca839d25cff296aeaa425a5bf045eefc9875b48a005d8
  (18089984 B, rel 7.3.4-rp4pro-g10ac23bdb85b); sum 0x110bcbb + 0x5a = 0x110bd15 = 17874197 B (8340203 B under 25 MiB).
  Tarball mods/rp4pro-mods-7.3.4-rp4pro-g10ac23bdb85b.tar.gz (4059236 B) sha256 57783a03daff503fd02efbae0bd950d1e822dcccf326438f2a2d910adee489cd.
- 22u: /Volumes/rp4build/out-rp4pro/boot-rp4pro-22u.img sha256 c089454752a949f0185416a1a5e49f5b9b0e3cab8ab8ab37c1fece784c3424c6
  (18087936 B, rel 7.3.4-rp4pro-g1f1e92272255); sum 0x110b6a1 + 0x5a = 0x110b6fb = 17872635 B (8341765 B under 25 MiB).
  Tarball mods/rp4pro-mods-7.3.4-rp4pro-g1f1e92272255.tar.gz (4065814 B) sha256 8a2f3de20c0291ad5f34faa1cd2db4cf7dd18b467957ca2fb2a45aab450e67de
  (38 modules = 22's 36 + tcpci_mt6360, mt6360_charger).
Checks (check22.sh, both PASS): compare_hdr vs fw167 boot_a only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL,
FLG 0; packed ramdisk = tiny cpio; packed kernel = obj Image; sum <= 25 MiB; embedded cpio = initramfs-<V>.cpio, no
modules/firmware, scripts byte-identical to the repo; Image cmdline firstboot<V> mode=0 + UFS blacklist; 'not settled';
tarball sha256, root-owned, only the 3 trees, all vermagic = rel, depmod -e clean (and with UFS), shipped modules.dep =
regenerated, no ufs alias; Wi-Fi/BT fw = wifi-fw SHA256SUMS; 7 Wi-Fi/BT modules no aliases; RP4-REG; misc20/touch/sound
modules; panfrost params (0012-0016, clk_switch, clk_trace, vgpu_boost_*); built-in mfg_park_parent, mfgpll_vendor_postdiv,
gamepad invert_x/rx/y (+ mtu3 phy_host_mode on 22u); embedded DT: 800 mV ceilings, ramoops, misc20, led@0-3 enabled, UFS
okay + ldo_vemc_1 (+ MT6360 TCPC/charger/usb-otg-vbus on 22u; usb-c modules without aliases).
Test (22, then 22u): flash boot_a; ACM console; usbnet ecmlog; Mac serves the rootfs dir (with the tarball) on 10.55.0.2:8000;
`rp4-modules` (expect "sha256 ok", "installed ...", panfrost + rp4pro card); `netroot`; Debian checks as 21a + LEDs
(`echo 255 > /sys/class/leds/<red|green|blue|white>:indicator/brightness` one at a time). 22u adds research/usb-host-dp.md s6
(modprobe mt6360_charger; modprobe tcpci_mt6360; OTG adapter). Fallback 21a / 21dt.

### Images 21d-21h + 21dt: the 21n "boot loop" is an LK panic on payload size (2026-12-03; built, NOT flashed, nothing pushed)
ROOT CAUSE (evidence: research/captures/run21-lk-panic.txt, from /Volumes/rp4build/expdb-backup-20261203.bin):
the kernel never runs. Every loop-era boot (0:49-0:55 UTC, also 20g in the stuck state) ends in LK with
`load boot image takes 5031 ms` + `panic ... ASSERT at (platform/common/boot/boot_info.c:617): g_boot_info.hdr_loaded`
-> LK WDT reset. AVB fails first in every custom boot ("vbmeta Magic is incorrect", avb_ret 6, unlocked -> "boot
state: orange"), LK then waits 5 s for its iothread to load the boot image header and asserts. The "2-5 s after
LK hands off" was LK still showing the logo. Stock LK boot for reference: avb_ret 0, kernel_addr_mb 0x40080000 sz
0x7c00000, ramdisk_addr_mb 0x51100000 sz 0x4000000, dtb 0x47c80000 sz 0x80000, scratch 0x49100000 sz 0x8000000,
LK 0x48200000 sz 0x900000; header load 1033 ms.
Size table (kernel_size + ramdisk_size from the v2 header; page 2048, kernel 0x40080000, ramdisk 0x51100000,
tags/dtb 0x47c80000, os 12.0.0, same for all; stock fw167 boot_a: kernel 0xb2652d + ramdisk 0xe98ec9 = 0x19bf3f6):
  boots:  20g 0x18ebe64, 19 0x19ce648, 21a 0x19dcfd8, (21b 0x19f16ab untested)
  loops:  21c 0x1a0027f, 21n 0x1a00394, 21d 0x1a003f3, 21g 0x1a5dae4 (21e 0x1a0033c untested)
  Every looper is 639-1011 bytes ABOVE 26 MiB (0x1A00000); every booter is below. The ramdisk alone cannot be the
  limit (stock ramdisk 15.3 MB); a kernel-only limit (0x14de254..0x14e2883) has no round value. Working limit:
  kernel_size + ramdisk_size <= 0x1A00000 (LK internals not disassembled; which buffer it overruns is unknown).
  SAFE RULE: keep the sum <= 25 MiB (0x1900000), 1 MiB margin. 19/21a/21h had only 140-250 KB margin.
Persistence (unproven): once LK has panicked, every later LK boot logs "RAM_CONSOLE detect abnormal boot
exp_type:0x6" (kedump restores wdt_status 0x6 / exp_type 0x6) and the header load fails for any image size.
Best guess: LK takes a different path in the abnormal-boot state, and only a kernel that runs the MTK
ram_console/aee code (stock Android) clears the flag (SRAM RAM_CONSOLE 0x11d000 and/or PMIC/RTC spare); our
mainline kernel never runs in the loop and does not have that code. The expdb header clear did not help.
FIX (no feature loss): the boot ramdisk duplicates the embedded initramfs (same 5.2 MB cpio twice). Pack a tiny
ramdisk (512-byte cpio with `dir /dev`; LK asserts bootimg_ramdisk_sz != 0, so not empty) and keep the embedded
one: sum ~0x14e2a2d (~21 MB, 5 MB margin). pack16.sh: `./pack16.sh <tag> obj-<V> initramfs-tiny.cpio`. Optional:
xz for the embedded cpio (RD_XZ=y), firmware/modules via netroot.
Branches (LOCAL ONLY, CPU DVFS mode=0, UFS blacklist; patches kernel/rp4pro-boot/patches-bis21/<V>):
- rp4pro-bis21d (wt-bis21d) a64983bb1 = 21c (938fa04dd) + 084a24a55 ufshci/ufs_mphy "disabled" + marker. HW: LOOPS.
  boot-rp4pro-21d.img c8ed261f3373b8246f8c191bc9e66203277bc27ca5d4392cafdd2cb70549aa7c
- rp4pro-bis21e (wt-bis21e) 2f4867935 = 21n minus the DT part of 99484136a (6637d1187) + marker; DT = 21a's, config
  = 21c's, /lib/ufs-ro stage kept. Size 0x1a0033c -> predicted LOOP. Low value now.
  boot-rp4pro-21e.img afa59db3bbd55c0af19afb8de0177691f3d8201fcf58c91ad828a06ca7330fac
- rp4pro-bis21f (wt-bis21f) 948ae6f2f = 21a minus misc20 (reverts 04601b827 d4641b52d d6edd0cce 8976646aa) + marker;
  DT = 20g's, config == 20g's (apart from cmdline/cpio). For the (since explained) display storm; low priority.
  Sum 0x19cecd8. boot-rp4pro-21f.img c25e3a0ef22a513d97f9b8c07677f676e746ccf511a0831401eecb4e6639119d
- rp4pro-bis21g (wt-bis21g) 7a2dc7722 = 21a + /lib/rp4pad.bin (256 KiB sha256-counter bytes, build21x.sh) + marker.
  HW: LOOPS (size test positive). boot-rp4pro-21g.img cbae005ae63a4aee0f9408869babc079f4eb0849813ada805ae4bfc9a440772d
- rp4pro-bis21h (wt-bis21h) bbec5a065 = 21d without the /lib/ufs-ro stage (UFS =m built, not packed) + marker.
  Sum 0x19c209d -> predicted BOOT. boot-rp4pro-21h.img 552d3d9d29614c43292d8e9853c3de89e28187357de61d4ef8e9face8b7ab964
- 21dt = obj-21d Image (looper kernel, marker firstboot21d, same embedded cpio) repacked with initramfs-tiny.cpio:
  kernel_size identical to 21d, sum 0x14e2a2d. Boots -> the limit is on the sum and the tiny-ramdisk fix works;
  loops -> the limit is on kernel_size (then drop the embedded initramfs instead, INITRAMFS_SOURCE="", and keep
  the packed ramdisk). boot-rp4pro-21dt.img f63960d6fc66a855b8f6c092b3afd722316f01e2adfcc9544534dbb91bf0436a
Checks: build exit 0, check21x.sh (header vs stock: only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL,
gzip FLG 0, packed ramdisk = cpio, packed kernel = obj Image); config 21d == 21e == 21c, 21g == 21a, 21h == 21d
(apart from cmdline/INITRAMFS_SOURCE); dtb 21g == 21a, 21h == 21d, 21e == 21a source; cpio lists 21d/21e == 21c,
21g = 21a + /lib/rp4pad.bin, 21h = 21d minus /lib/ufs-ro + 2 scripts; dtb UFS status checked per variant.
HEADROOM PLAN (for USB host 19h, sleep21, CPU DVFS, LK logo reserved-memory, DP/HDMI): busybox needs NO module
to reach USB ACM/ECM + netroot (USB_MTU3, PHY_MTK_TPHY, USB_CONFIGFS_ACM/ECM, SQUASHFS, BLK_DEV_LOOP, OVERLAY_FS
all =y). Measured on 21h: embedded cpio gz 5236221 B = modules 9.5 MB raw (panfrost, sound, Wi-Fi/BT, touch,
misc20) + firmware 2.8 MB (vendor Wi-Fi/BT + aw87390, not in git) + scripts/busybox; the minimal cpio (/init,
busybox, usbnet, netroot, netroot-switch, rp4-* tools; list initramfs-src/list-min-21h.txt) is 2.6 MB raw,
1305396 B gz. Kernel gz without any cpio ~16.54 MB (21772960 - 5236221).
  A) full embedded + tiny packed ramdisk: sum ~21.77 MB -> 5.49 MB under 26 MiB (4.44 MB under the 25 MiB rule).
  B) minimal embedded + tiny packed: sum ~17.84 MB (file ~18.1 MB) -> 9.42 MB under 26 MiB (8.37 MB under the rule),
     and modules/firmware no longer count against the limit at all.
  For B, netroot must fetch /lib/modules/<rel> + /lib/firmware instead of copying them from the initramfs (it does
  `cp -a /lib/modules/$(uname -r)` + `/lib/firmware` today): e.g. `wget $URL/modules-<rel>.tar` from the same
  http.server (bind 10.55.0.2) or read it from the SD (/mnt/sd/rp4pro, already mounted ro); per kernel release,
  built by build21x.sh. Cost: the busybox-only module stage (panfrost + audio at 15 s, rp4-modules, rp4-ufs-ro)
  needs that fetch first; the pstore/console/ACM rescue path is unchanged. Vendor firmware stays out of git.
Build: build21x.sh now knows 21d-21h (repo copy kernel/rp4pro-boot/build21x.sh); run via a snapshot copy
(run-build21x.snapshot*.sh) so an edit never hits a running bash; run21defg.sh runs variants in sequence.
Test order: 21dt (or 21h), from a clean state. Confirm a loop with an expdb read (mtkclient, read-only): look for
`hdr_loaded`.

### Images 21a / 21b / 21c: bisect of the 21n boot loop (2026-12-03; built, NOT flashed, nothing pushed)
Analysis (21n vs 20g, built-in code + DT only; the loop is before the ~15 s module stage):
- The ONLY change that makes built-in code write the PMIC at boot is the UFS DT (boot21 99484136a = ufs20 8cda09ba4),
  REGULATOR_MT6359=y: new node ldo_vemc_1 (MT6359P VEMC = UFS VCC) min 2.5 / max 3.3 V + always-on, and VUFS
  always-on. min && max set -> of_regulator sets apply_uV -> at registration the core reads VEMC through
  mt6359p_vemc_get_voltage_sel (selects ELR_0 0x1b4c or ELR_0+2 from the WHOLE TOP_TRAP register 0x50, unmasked;
  any value other than 0/1 = -EINVAL = the whole mt6359-regulator probe fails). If the selector maps to 0 uV the core
  "brings" it to 2.5 V: TMA_KEY 0x9CA6 unlock, ELR selector write, relock. always-on writes RG_EN if it reads 0
  (VEMC and VUFS). PMIC LDO/ELR registers survive SoC warm resets; stock Android's ufshci (vcc-supply = vemc, stock
  vemc 3.0 V / vufs 1.8 V, device-snapshot/regulators.txt) re-sets VEMC, which fits "booting stock clears it".
  13u/18u (same DT) were never booted on the RP4 Pro. Missing link: no confirmed path from a changed UFS rail to a
  20g kernel (UFS host disabled) resetting 2-5 s in; the bisect decides.
- Ruled out / low: regulator_late_cleanup (regulator_ignore_unused on every cmdline); misc20 (all =m; its DT adds
  only consumers/children: VIBR consumer, MT6360 led-controller child with LED driver =m, battery-monitor, ACCDET
  property read by a module); cpufreq e9593511e (read-only check, mode=0); gamepad invert, CHOPIN (software);
  UFS code (=m, unloaded; 20g had it =y unbound); DRAM ramoops content (image 17 also looped, ramoops 0x48090000);
  Image size (21n smaller than 19).
Branches (LOCAL ONLY, all off rp4pro-boot21 c83f90cee, CPU DVFS mode=0, UFS blacklist kept on the cmdline):
- rp4pro-bis21a (wt-bis21a) 92a798aa7: reverts 016114db4 baa7afe2e 6604e285f 9e2fd4e5a 99484136a 36b8bbd94 (all UFS)
  + marker firstboot21a. Config defconfig drm_gpu_audio wifi misc 21a: UFS config = 20g's; DT = 20g + misc20 nodes.
- rp4pro-bis21b (wt-bis21b) f83ab544c: reverts c24744644 a1f4de092 ecea20231 c0714fa47 (misc20) + marker firstboot21b.
  Config defconfig drm_gpu_audio wifi 21b ufs_mod. DT = 21n minus the misc20 nodes.
- rp4pro-bis21c (wt-bis21c) 9f735c7e0: 938fa04dd drops ONLY ldo_vemc_1 and VUFS always-on (ufshci okay, vcc-supply
  deleted) + marker firstboot21c. Config = 21n's apart from the cmdline; DT = 21n minus those 3 properties/nodes.
Build: kernel/rp4pro-boot/build21x.sh (copy in out-rp4pro; `orb -m debian bash -c '.../build21x.sh 21a'`), pack
`./pack16.sh 21a obj-21a initramfs-21a.cpio` in the VM, check `out-rp4pro/check21x.sh 21a` (repo copy alongside).
Marker/DT patches: kernel/rp4pro-boot/patches-bis21/{21a,21b,21c}.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21a.img sha256 bdabd86b876750df832b94623c009ed772f8bdae7eca764e5c3535da85d89e65 (rel g92a798aa7149)
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21b.img sha256 29c0691da583d0a962acfe58b3278f599a85a81e542b761bcf15972f319fcd24 (rel gf83ab544c972)
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21c.img sha256 bc5139b890b45517920a7274916ead6ef5c438e0339d5e7649e1c89a4fd0f78c (rel g9f735c7e0d9f)
Checks (all three): build exit 0; cmdline firstboot<V> mode=0 + UFS blacklist in the Image; 'not settled' string;
embedded cpio = initramfs-<V>.cpio = packed ramdisk; packed kernel = obj Image; header vs fw167 boot_a only
kernel_size/ramdisk_size/id differ, dtb section IDENTICAL, gzip FLG 0; depmod -e clean (and with UFS for 21b/21c);
wifi-fw SHA256SUMS ok, 7 Wi-Fi/BT modules without aliases; panfrost/clk/gamepad params; 800 mV rail ceilings;
ramoops@200000000; misc20 present (21a/21c) or absent (21b, incl. config); UFS host present (21b/21c) or 20g's (21a);
ldo_vemc_1 only in 21b, VUFS always-on only in 21b.
Expected if the analysis is right: 21a and 21c boot, 21b loops. The bad state persists, so do the stock-boot
recovery before EVERY test, and after a looping image recover again before the next one. Order: 21c first (most
informative; if it boots, the regulator DT is the cause), then 21b to confirm.

### Images 21 / 21n (queue note 2026-12-03; built, NOT flashed, nothing pushed)
Branch rp4pro-boot21 (worktree /Volumes/rp4build/wt-boot21, LOCAL ONLY) = rp4pro-boot19 e676afe66 + clean picks, each its
own commit: gpu20 0017-0021 (fd99f7235 43a68d5b5 d60781e38 fde8a39bb 936c8018f; clk_switch=1 default), 3148fe0d5 gamepad
invert_x (left X, measured reversed) + invert_rx (right X, UNVERIFIED, same default; both 0444, cmdline
retroid_pocket_gamepad.invert_rx=0 to flip), cpufreq20 e9593511e (rail check = stock start state), misc20 173804f44
fa9577cb9 629e67dce 10bdde26a (battery, ACCDET mode, vibrator, MT6360 LEDs; rp4pro_misc.config, all =m), ufs20 26676b403
8cda09ba4 04868df33 f728fd1c6 2baa8f4cd + 016114db4 (ufs fragment without its own cmdline), 330787a54 (CHOPIN-WAKEUP/ABORT
keep the pr_info line, dump_stack only with /sys/power/pm_debug_messages), c83f90cee marker: cmdline
`rp4pro=firstboot21 mediatek_cpufreq_mcupm.mode=1 modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core`
(cmdline part of cpufreq20 aa8423a80 + 18u blacklist); rp4pro_21n.config = same with firstboot21n and mode=0.
Series: kernel/rp4pro-boot/patches-run21 (0001-0019, on top of rp4pro-boot19). Config: rp4pro_defconfig
rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_misc.config [rp4pro_21n.config] rp4pro_ufs_mod.config.
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build21.sh 21'` (and `21n`; repo copy kernel/rp4pro-boot/build21.sh;
cmdline is forced into the Image, so own obj dirs obj-21 / obj-21n), pack `./pack16.sh 21 obj-21 initramfs-21.cpio` /
`./pack16.sh 21n obj-21n initramfs-21n.cpio` in the VM.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21.img  sha256 6556066f4fb8c2f35d8906944cbcc460bfeebb00a70112cc97180c85dc411d23
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21n.img sha256 4997306c3cadaf8a77efb03b30f1fbb2da432a95385007bf649615eacbe7a83a
  (both 27480064 B, rel 7.3.4-rp4pro-gc83f90cee510)
initramfs: /init = init.v5 with only VARIANT=21 / 21n (2 lines, checked by the script), usbnet.v17, rp4-pstore-check,
ufs-ro.sh, rp4-ufs-ro = repo; 36 modules in /lib/modules (19's 28 + misc20 closure), no UFS module there and no ufs
modalias; /lib/ufs-ro/{order,4 .ko} as 18u; same firmware (vendor blobs, not in git).
Checks (both): compare_hdr vs dumps/fw167/boot_a.bin only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL,
gzip FLG 0; embedded cpio = initramfs-2x.cpio = packed ramdisk; depmod -e clean (stage and stage+UFS); all 40 .ko vermagic
gc83f90cee510; 7 Wi-Fi/BT modules no aliases; wifi-fw SHA256SUMS ok; panfrost parms 0012-0016 + clk_switch/clk_trace/
vgpu_boost_uv/vgpu_boost_min_mhz; built-in modinfo mfg_park_parent, mfgpll_vendor_postdiv, gamepad invert_x/invert_rx/invert_y;
DTB 7_vbuck1 and vsram_others max 800 mV, rp4pro-ramoops@200000000, battery/haptic/mt6360-led/eint mode/ufs nodes; CHARGER_MT6360
off, RO_LOCK=y, UFS BSG/crypto/RPMB/sg off; Image cmdline as above; 'not settled' cpufreq string present. Config vs obj-19:
only misc20 + UFS lines (UFS was =y unbound in 19, =m now). DTB 21 == 21n; 21 vs 21n config: cmdline only.
Pair with rootfs v11 (handoff-rootfs.md). 21n = fallback with CPU DVFS off; then 19 (+v10), 18 (+v9).
Test focus: cpufreq-fan.md s6 test plan (mode=1), stick X/right stick, gpu.conf no cap (v11), misc-hw.md s6, ufs-bringup.md
s7.3 (rp4-ufs-ro, busybox only), sleep: `dmesg | grep CHOPIN` names only, no stacks.

### Image 19 (queue note 2026-12-03; built, NOT flashed, nothing pushed)
Branch rp4pro-boot19 (worktree /Volumes/rp4build/wt-boot19) = rp4pro-boot18 8730b00ab + clean cherry-picks of
rp4pro-gpu18 0012-0016 (a27340073 fault audit, f6df55161 hard-stop before AS disable, 0ae50ad7a l2_pwr_max_mhz,
96b22be12 mmu_kbase_flush/memattr_impl, 7cdcf8bf6 dvfs_log; defaults as 17g: fault_audit=8, fault_stop_first=1,
l2_pwr_max_mhz=0, mmu_kbase_flush=0, memattr_impl=0, dvfs_log=200) + rp4pro-wifi19 (5856f352c country read-back /
ignore cfg80211 hints, 3fbdb9d81 DBGLOG backend) + e676afe66 marker firstboot19. Series: kernel/rp4pro-boot/patches-run19
(0001-0008). Nothing else in the kernel; config identical to 18 except cmdline marker + INITRAMFS_SOURCE; built dtb
byte-identical to 18's.
Build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build19.sh` (fresh obj-19; copy kernel/rp4pro-boot/build19.sh;
adds checks: panfrost parms of 0012-0016 present, RP4-REG strings in wlan .ko), pack:
`cd /Volumes/rp4build/out-rp4pro && orb -m debian bash -c './pack16.sh 19 obj-19 initramfs-19.cpio'`.
Image: `/Volumes/rp4build/out-rp4pro/boot-rp4pro-19.img` sha256 658a48ac40ef0bf9401e7086ef43b9c7a02194f34b8ab57bd07f44c53ec0c8bc
(27275264 B, rel 7.3.4-rp4pro-ge676afe66d59).
initramfs: /init = kernel/rp4pro-boot/initramfs/init.v5 (= v4 + heartbeat "rp4pro-init: hb N" to /dev/pmsg0 only, so it no
longer scrolls on the panel with loglevel=8; pstore summary shows the last 3 hb lines of the previous boot's
pmsg-ramoops-0; VARIANT=19, "init v5" marks; everything else unchanged), /bin/usbnet = usbnet.v17, /bin/rp4-pstore-check =
repo (copy initramfs-src/rp4-pstore-check.19). Same 28 modules + 12 firmware files (vendor blobs, not in git) as 18.
Checks: compare_hdr vs dumps/fw167/boot_a.bin: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG
0x00. Embedded cpio = initramfs-19.cpio = packed ramdisk; /init, /bin/usbnet, /bin/rp4-pstore-check byte-identical to the
repo sources (busybox sh -n ok); depmod -e clean; all 28 vermagic ge676afe66d59; 7 Wi-Fi/BT modules, no aliases;
wifi-fw SHA256SUMS ok; Image cmdline rp4pro=firstboot19, ramoops.mem_address=0x200000000, pstore.compress=none; dtb has
rp4pro-ramoops@200000000. Build warnings: only the pre-existing panfrost_device.c regulator_enable unused-result ones.
Pair with rootfs v10 (handoff-rootfs.md). Tests: research/test-19-v10.md. Fallback 18 (+v9), 17, 14.

### Image 18u (queue note 2026-12-03, UFS agent; built, NOT flashed, nothing pushed)
Branch rp4pro-ufs20 (worktree /Volumes/rp4build/wt-ufs20) = rp4pro-boot18 8730b00ab + 26676b403, 8cda09ba4, 04868df33
(13u UFS commits) + f728fd1c6 (SCSI_UFS_RP4PRO_RO_LOCK: guard forced on, no write window, WP reported in MODE SENSE so
sd sets the disks ro, SYNCHRONIZE CACHE refused, system suspend refused while bound) + 2baa8f4cd (rp4pro_ufs_mod.config
for 18u: UFS =m, lock =y, BSG/crypto/hwmon/RPMB/sg off, image 18 cmdline + rp4pro=firstboot18u +
modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core). Patches kernel/rp4pro-boot/patches-run18u.
Config: rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config rp4pro_ufs_mod.config (ufs last).
Build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build18u.sh` (obj-ufs20), pack:
`cd /Volumes/rp4build/out-rp4pro && orb -m debian bash -c './pack16.sh 18u obj-ufs20 initramfs-18u.cpio'`.
Image: `/Volumes/rp4build/out-rp4pro/boot-rp4pro-18u.img` sha256 916a56db01fd7d0f0b017e789d09eefb1c7a2b9ca05a137e8e70b4860c676b72
(26480640 B, rel 7.3.4-rp4pro-g2baa8f4cdf7f). initramfs = image 18's entries byte-identical (init v4 etc., same 28
modules rebuilt) + /lib/ufs-ro/{order,4 .ko} (outside /lib/modules: no modalias, netroot never copies them) +
/bin/ufs-ro.sh + /bin/rp4-ufs-ro. Checks as image 18 (all pass; list in ufs-bringup.md s7.2).
Without `rp4-ufs-ro` it behaves as image 18 (only built-in difference: VEMC/VUFS regulator-always-on in the DT).
Test: research/ufs-bringup.md s7.3 (busybox stage, read-only, no netroot before step 5). Fallback 18.
For image 19+: to carry UFS, cherry-pick the five commits and add the build18u.sh initramfs block (ufs-ro dir +
scripts); keep the ufs fragment LAST (it sets CONFIG_CMDLINE, so re-base its cmdline on the new defconfig's).

### Images 23s / 23z (2026-12-04, integrator agent; built + checked, NOT flashed, nothing pushed)
Both are image 23 (rp4pro-boot23 585117b26: DVFS fix, mode=1, schedutil, no MT6360 LED node) plus one thing each.
Packed with the 512-byte tiny ramdisk (pack16.sh), both well under the 25 MiB rule (FINDINGS M18).

| Image | sha256 | file B | kernel+ramdisk | release | modules tarball (out-rp4pro/mods/) |
|---|---|---|---|---|---|
| boot-rp4pro-23s.img | 1bd5e2ff14da557ee320919385b94ad7e2d73f48abb75760220964791adedec7 | 18397184 | 18180736 B = 17.339 MiB (margin 8033664 B) | 7.3.4-rp4pro-g585117b2665c (= 23) | 23's: rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz |
| boot-rp4pro-23z.img | d53189b6ae57dd78a78c3ce59ff48fe550cbe69c6f66ea831d8ced85d476bca4 | 18089984 | 17874681 B = 17.047 MiB (margin 8339719 B) | 7.3.4-rp4pro-gb3e160facab8 | own: rp4pro-mods-7.3.4-rp4pro-gb3e160facab8.tar.gz (sha256 ba2a148c0551a14a...) |

**23s = 23 + SD boot (init v7, as 22s = 22 + init v7).** No kernel commit: same tree (wt-boot23 @ 585117b2665c), obj-23s
= APFS clone of obj-23, .config = obj-23's except CONFIG_CMDLINE (marker rp4pro=firstboot23s, sed as 22s did) and
CONFIG_INITRAMFS_SOURCE, so the release and the tarball are image 23's. Embedded cpio = 23's + init.v7 (VARIANT=23s),
/bin/rp4-sdboot, static aarch64 /bin/rp4-sdmap, /sdroot. Scripts: kernel/rp4pro-boot/build23s.sh, run23s.sh (Mac:
clone + build + pack + check), check23x.sh 23s. Check PASS (check23s.log): all check23.sh checks (header, dtb
section identical, FLG 0, tiny ramdisk, size rule, cmdline mode=1 and no governor/trace, 21v driver, tarball
sha256/vermagic/depmod -e, firmware sums, DT: no LED node) + check22s.sh's SD checks (init.v7 + VARIANT only,
rp4-sdboot = repo, rp4-sdmap static aarch64, SD boot path =y) + .config/cmdline = 23's except the marker.
Test: research/sd-install.md s12 "first device test", with these substitutions: stage the card with
`--mods /Volumes/rp4build/out-rp4pro/mods/rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz` (23's tarball) and flash
boot-rp4pro-23s.img in step 2; the banner says variant 23s / firstboot23s. Fallback 23 (v7 off = flash 23 or 22).
Then 23's own checks (research/cpufreq-fan.md s8) apply on the SD-booted Debian as well.

**23z = 23 + the rp4pro-sleep21 deep-sleep groundwork.** Branch rp4pro-boot23z (worktree /Volumes/rp4build/wt-boot23z,
local only) = rp4pro-boot23 + four clean cherry-picks (no conflicts, none obsolete: 23 descends from boot19 = the
sleep21 base, none of the four was in 23) + config commit:
494766cab (= b22e24710) cpuidle-psci ->enter_s2idle for states with linux,s2idle-state; a4ca94c26 (= f99623451) the
six idle states get linux,s2idle-state; 912f9ab5a (= 6cea479fd) mtk_wdt.sleep_guard (default 0); 0faa334b0
(= 759a74acb) systimer@10017000 = SYST broadcast clockevent, 13 MHz fixed clock; b3e160fac rp4pro_23z.config
(= rp4pro_23.config with marker firstboot23z). Series kernel/rp4pro-boot/patches-run23/23z/0001-0005. No other config
change needed (MTK_TIMER, ARM_PSCI_CPUIDLE, PM_DEBUG, PM_SLEEP_DEBUG, SUSPEND already =y in 23). Build:
build23.sh 23z (obj-23z = APFS clone of obj-23; new worktree, so effectively a full build), pack16.sh 23z obj-23z
initramfs-tiny.cpio, check23x.sh 23z. Build warnings: 2102, same count as 23; dtc warnings pre-existing.
Check PASS (check23z.log): all check23.sh checks + embedded dtb has 6x "arm,idle-state" + linux,cpuidle-default-off
+ linux,s2idle-state, sys_timer@10017000 with mediatek,mt6765-timer and the 13 MHz rp4-clk13m, builtin param
mtk_wdt.sleep_guard, vmlinux has the s2idle-state hook, mem_sleep_default=s2idle on the cmdline. Initramfs = 23's
(init v6, VARIANT=23z). Boot behaviour should equal 23 (states default-off, guard 0); the one boot-time change is
the SYST timer registering as the broadcast device (only programmed while a CPU is in a local-timer-stop state).
If timers misbehave, drop 0faa334b0 (suspend.md 8.5).
Test (research/suspend.md s8.3, one step per boot session, owner present, USB cable unplugged for the sleep itself):
1. Boot 23z, busybox stage. Load modules as usual (needs the 23z tarball on the card / rootfs server, NOT 23's).
2. Step 0 (read-only): `cat /sys/power/mem_sleep /sys/power/state; ls /sys/devices/system/cpu/cpu0/cpuidle/`
   (expect state0-4, state1-4 disabled), `cat /sys/devices/system/clockevents/broadcast/current_device`
   (expect mtk-clkevt), MCUPM mbox3 and SPM baseline devmem reads as in s8.3 step 0. Also 23's cpufreq status.
3. Wait for uptime > 60 s. Step 2 (first deep experiment): `echo N > /sys/module/printk/parameters/console_suspend;
   echo 1 > /sys/module/mtk_wdt/parameters/sleep_guard; echo 1 > /sys/power/pm_print_times`; SPM baseline;
   `for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle; do echo 0 > $c/state4/disable; done`. The busybox has NO
   rtcwake applet (devmem yes): use `echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +20 >
   /sys/class/rtc/rtc0/wakealarm; echo freeze > /sys/power/state` (or rtcwake -m freeze -s 20 from Debian). Then
   `dmesg | tail -60`, SPM regs again, `cat /sys/devices/system/cpu/cpu*/cpuidle/state4/s2idle/usage`.
   PASS = back after ~20 s, s2idle/usage = 1 on all 8 CPUs, SPM_BK_PCM_TIMER / BK_WAKE_EVENT changed (bit 6 EINT).
   Then power-key wake (`echo mem > /sys/power/state`, press within 25 s while the guard is on).
4. Steps 3-7 of s8.3 only after step 2 passes. Hang = guard resets in <= 31 s (warm, pstore kept); if it does
   not, long-press power, then read pstore + expdb. Never leave sleep_guard on with a sleep > 31 s.
Device-only unknowns (cannot be settled offline): MCUPM handshake need (S23/S30a), SPM with no modem (S30b), TF-A
rc defaults (S30c), whether TOPRGU counts in SPM sleep (S30d).

### Image 23u2 (2026-12-04, build agent; built + checked, NOT flashed, nothing pushed)
23u2 = 23u + one fix for FINDINGS U1/U2 (23u: 11f00000.i2c5 deferred forever, so no MT6360, SD card, touch, battery).
Cause confirmed from source (wt-boot23u): mtk_i2c_probe -> devm_regulator_get_optional(dev, "vbus")
(i2c-mt65xx.c:1420) -> _regulator_get(OPTIONAL_GET) -> regulator_dev_lookup -> regulator_dt_lookup ->
of_regulator_dev_lookup -> of_get_regulator: no vbus-supply on the i2c5 node, then of_get_child_regulator()
(of_regulator.c:582-628) recurses through every descendant and returns the phandle target of pmic@34/tcpc
vbus-supply (usb-otg-vbus-regulator). No regulator device exists for that node (mt6360_charger is a module behind
this bus), so of_regulator_dev_lookup returns -EPROBE_DEFER (of_regulator.c:680), _regulator_get_common passes it
on, and the probe returns it at line 1425 with no message ("reason unknown"). Had the charger been bound, the bus
would have taken the OTG boost as its bus regulator and enabled 5 V VBUS around every transfer (mtk_i2c_transfer),
so the old name was wrong in either load order. 19h, 22u and branch rp4pro-usb21 carry the same property: do not
flash 19h/22u.
Fix (branch rp4pro-boot23u2, LOCAL ONLY, checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series
kernel/rp4pro-boot/patches-run23/23u2/0001-0002):
- 1e6341cb7 tcpc node: `otg-vbus-supply = <&otg_vbus>;` (was vbus-supply); tcpci_mt6360.c:
  devm_regulator_get_optional(&pdev->dev, "otg-vbus") (was "vbus"), still optional, same error handling; comments.
- 1555fa8b6 rp4pro_23u2.config (= rp4pro_23u.config with marker rp4pro=firstboot23u2).
Checked before building: the tcpc property was the only vbus-supply in the whole embedded dtb (25 *-supply
properties; below i2c buses only touchscreen@1a vdd-supply and this one); i2c-mt65xx asks only for "vbus"; the
MT6360 core, ADC and charger request no supply; the MT6360 regulators resolve BUCK1_VIN/BUCK2_VIN/LDO_VIN1-3 through
the pmic@34 node (no such properties, dummy as on 23); tcpm/tcpci_register_port request none (tcpci.c "vdd" is the
generic I2C tcpci_probe, not used here); nothing asks for "otg-vbus" and no regulator is named "vbus" or "otg-vbus".
fw_devlink sees "-supply" either way (tcpc -> charger link unchanged, only matters once the modules load).
With neither module loaded the built-in code equals 23u's (only the dtb, the marker and the release differ), so the
gadget path is 23u's (seen working, U1) and i2c5 -> MT6360 core -> ldo2/ldo3/ldo5 -> msdc, touch, battery is 23's.
Expect in the log: no 'deferred probe pending' for i2c5, 'Failed to locate of_node' only for mt6360-adc and
mt6360-led (chg and tcpc now have nodes), 'vtp: Bringing ...', mmc0/mmcblk0.
Build (no second tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23u2.sh'` =
build23.sh 23u2 (K=wt-boot23u, O=obj-23u rebuilt in place, incremental, 90 s; new branch check) + pack16.sh 23u2
obj-23u initramfs-tiny.cpio + check23x.sh 23u2. obj-23u now holds 23u2: check23.sh 23u can no longer be rerun;
boot-rp4pro-23u.img, Image-23u.gz and 23u's tarball are untouched. Embedded initramfs = 23u's (init v6,
VARIANT=23u2, own cpio initramfs-23u2.cpio).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-23u2.img sha256 cafe73bbcfe3f1677588ea6da08fb4414bbdca07fae00130898318679317d3ff
  (18092032 B, rel 7.3.4-rp4pro-g1555fa8b6e3a); kernel 0x110c2b9 + ramdisk 0x5a = 17875731 B = 17.048 MiB
  (8338669 B under 25 MiB, 9387245 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g1555fa8b6e3a.tar.gz (4065851 B) sha256
  56aa379c896615985c049c1261322ed2405665bcbe81a6eabc4e913ea19e7955, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check23u2.log): all check23.sh 23u checks (header vs fw167 boot_a: only kernel_size,
ramdisk_size, id differ; dtb section IDENTICAL; FLG 0; tiny ramdisk 512 B; size rule; minimal 16-file cpio;
cmdline firstboot23u2 mode=1, no governor/trace; 21v driver; tarball sha256, 38 + 4 modules all vermagic,
depmod -e clean with and without UFS, Wi-Fi/BT firmware sums 11 files, no aliases; DT: TCPC + charger + OTG, no LED)
plus the fix checks: release = HEAD 1555fa8b6e3a and branch = 23u + 2 commits (3 files); embedded board dtb (found
byte-identical inside the Image) has no vbus-supply anywhere; tcpc otg-vbus-supply = <0x23> ->
/i2c5@11F00000/pmic@34/charger/usb-otg-vbus-regulator ("usb-otg-vbus"); tcpci_mt6360.ko has the string "otg-vbus"
and no bare "vbus" (23u's module has it: control). Build log: 0 warnings in the rebuilt files.
Test: flash 23u2 instead of 23u, rp4-modules with the g1555fa8b6e3a tarball, confirm SD card / touch / battery as
on 23, then the 23u host-mode plan (modprobe mt6360_charger, then tcpci_mt6360). Fallback 23 (cd5ae8ad).
Note: research/captures/run23u/klog.txt is an empty file; the 'deferred probe pending' line of U1 is not in the
saved captures (01-boot.txt holds only the mtu3 lines).

### Image 23u3 (2026-12-04, build agent; built + checked, NOT flashed, nothing pushed)
23u3 = 23u2 + two driver fixes for what the 23u2 host test showed (FINDINGS U4/U5 and the lost gadget,
captures/run23u2/04, 06-10). Cause, cycle analysis, autoload note and the device test: research/usb-host-dp.md s8.
Branch rp4pro-boot23u3 (LOCAL ONLY, checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series
kernel/rp4pro-boot/patches-run23/23u3/0001-0003) = rp4pro-boot23u2 + 3 commits:
- ada800523 tcpci_mt6360.c: ALERT_MASK 0x007f (was 0x007d): the power-status alert is unmasked, so TCPM gets VBUS
  present / absent as a source too. tcpci_init() asks for that alert (controls_vbus) but only stores its mask; the
  chopin hand copy in the glue driver had left the bit out. Module only. Logs "alert mask 0x007f (power status on)".
- 5caea0de0 mtu3_core.c: mtu3_stop() sets softconnect again after its soft disconnect. Since the chopin suspend
  change mtu3_dev_on_off() clears the flag, so a host -> device switch came back without the pullup (UDC "not
  attached" after a host session, on every image with the role switch). Built in (mtu3 = y).
- 27f391f8a rp4pro_23u3.config (= rp4pro_23u2.config with marker rp4pro=firstboot23u3).
Nothing else changed: no DT change, tcpci.c and tcpm.c byte-identical to image 23's, modules still without
modalias and loaded by hand (autoload: usb-host-dp.md s8.4, not in this image).
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23u3.sh'` = build23.sh 23u3
(K=wt-boot23u, O=obj-23u rebuilt in place, incremental, 90 s) + pack16.sh 23u3 obj-23u initramfs-tiny.cpio +
check23x.sh 23u3. build23.sh and check23x.sh got a 23u3 case (additive; check23x.sh's 23u2 branch checks now take
the variant name, same output for 23u2). obj-23u now holds 23u3: check23x.sh 23u2 can no longer be rerun;
boot-rp4pro-23u2.img, Image-23u2.gz, modstage-23u2 and 23u2's tarball are untouched. Embedded initramfs = 23u2's
except VARIANT (init v6, VARIANT=23u3, own cpio initramfs-23u3.cpio). out-rp4pro/ctl-23u2-mtu3_core.o = the mtu3
object of the 23u2 build, kept as the control for the disassembly check.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-23u3.img sha256 82ec942d77c555ff9535b5ec2a215d118e2a4b50b9025ba97fdd23e6d61b78c1
  (18089984 B, rel 7.3.4-rp4pro-g27f391f8a060); kernel 0x110bdf7 + ramdisk 0x5a = 17874513 B = 17.046 MiB
  (8339887 B under 25 MiB, 9388463 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g27f391f8a060.tar.gz (4065554 B) sha256
  64ac72bf586ef2472b7f49c2a9c441acba16dda9d982481f09d276af7da6b702, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check23u3.log): every 23u2 check (header vs fw167 boot_a: only kernel_size, ramdisk_size, id
differ; dtb section IDENTICAL; FLG 0; tiny ramdisk; size rule; minimal 16-file cpio; cmdline firstboot23u3 mode=1;
21v driver; tarball sha256, 38 + 4 modules all vermagic, depmod -e clean with and without UFS, firmware sums, no
aliases; DT: TCPC + charger + OTG, no LED, no vbus-supply, otg-vbus-supply -> usb-otg-vbus) plus the 23u3 checks:
release = HEAD 27f391f8a060; branch = 23u2 + 3 commits touching only tcpci_mt6360.c, mtu3_core.c and
rp4pro_23u3.config; cmdline = 23u2's with the marker; cpio = 23u2's except /init's two VARIANT lines;
tcpci_mt6360.ko (from the tarball) writes 0x007f to register 0x12 in mt6360_tcpc_probe (disassembly; the 23u2 module
writes 0x007d: control) and has the "alert mask" string; mtu3_stop in vmlinux and mtu3_core.o sets the softconnect
bit (bit 4) again after mtu3_dev_on_off (disassembly; the 23u2 control object does not). Build log: 0 warnings.
Not verified (needs the device): everything at run time. In particular that the gadget enumerates after a host
session with the PHY forced back to device mode (a rebind test on 23u2 can show it today, usb-host-dp.md s8.2), the
VBUS decay time on an empty port, and the sink path with the alert now live (expected unchanged).
Test: flash 23u3 instead of 23u2, rp4-modules with the g27f391f8a060 tarball, then usb-host-dp.md s8.5 (T0-T7).
Fallback 23u2 (cafe73bb) or 23 (cd5ae8ad). The first 23u3 builds of this session (g99b94d44c78e, g6cc95f5ae0d1:
mask fix only, superseded) were removed again; only g27f391f8a060 exists.

### Image 23v (2026-12-04, vmargin agent; built + checked, NOT flashed, nothing pushed)
23v = 23u2 (1555fa8b6, the kernel all of today's glitch baselines come from; NOT 23u3) + the MCUPM cpufreq
voltage-margin DIAGNOSTIC for the compute glitch. What it does, the stock function it copies, the device A/B and how
to read it: research/cpu-glitch.md s6. Run-time switching exists (debugfs mtk-mcupm-cpufreq/vmargin), so ONE image;
the two-image boot-time fallback (23v4 / 23vmax) was not needed and not built.
Branch rp4pro-boot23v (LOCAL ONLY, checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series
kernel/rp4pro-boot/patches-run23/23v/0001-0002) = rp4pro-boot23u2 + 2 commits:
- c86fd6b09 mediatek-cpufreq-mcupm.c: parameters vmargin (N steps of 6.25 mV, 0..64, default 0) and vmargin_mask
  (bit 0 LL, 1 L, 2 B, 3 CCI, default 0xf), both 0444; each selected OPP = min(table + N, that domain's OPP 0
  voltage). Boot: the table written at start carries the margin. Run time: debugfs file `vmargin`, write
  "N [MASK] [force]" = the vendor EEM update sequence (cpuhvfs_update_volt(): voltage field of the 16 table words of
  a domain, then 1 to CSRAM +0x300 + 4 * domain; no IPI), refused unless the driver runs DVFS and the CSRAM table is
  ours, read back after writing. table_sane() extended; `state` and `vmargin` show margin, mask, EEM flags, update
  counts and MHz:uV of every OPP; dev_warn "DIAGNOSTIC vmargin ..." while a margin is active. Built in (=y).
- ef8c92ad3 rp4pro_23v.config (= rp4pro_23u2.config with marker rp4pro=firstboot23v; no vmargin on the cmdline).
Nothing else changed: no DT change, same fragments as 23u2, tcpci_mt6360 / mtu3 as 23u2 (the two 23u3 fixes are NOT in).
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23v.sh'` = build23.sh 23v
(K=wt-boot23u, O=obj-23u rebuilt in place, incremental, 2.5 min with pack and check; LIVELOG=1 puts the compiler
output into run23v.log too, so `tail -f run23v.log` follows it) + pack16.sh 23v obj-23u initramfs-tiny.cpio +
check23x.sh 23v. build23.sh and check23x.sh got a 23v case (additive; the "driver = 21v's" test became "23u2's driver
= 21v's and the branch adds only the driver commit + its fragment" for 23v, unchanged for the others). obj-23u now
holds 23v: check23x.sh 23u3 can no longer be rerun; boot-rp4pro-23u3.img (82ec942d), Image-23u3.gz, modstage-23u3
and both older tarballs are untouched (sha256 re-checked after the build). Controls saved from the 23u3 build before
the rebuild: out-rp4pro/ctl-23u3.config, ctl-23u3-board.dtb, ctl-23u3-mcupm.o. Embedded initramfs = 23u2's except
VARIANT (init v6, VARIANT=23v, own cpio initramfs-23v.cpio).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-23v.img sha256 2be8a7e37a6e0e5bea5aa01bc6d748d97fb0588c931ca84b06ddaee4927cbd6b
  (18094080 B, rel 7.3.4-rp4pro-gef8c92ad3486; .sha256 beside it); kernel 0x110ca57 + ramdisk 0x5a = 17877681 B =
  17.049 MiB (8336719 B under 25 MiB, 9385295 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gef8c92ad3486.tar.gz (4066086 B) sha256
  bda638e56836b07de5da7e37077370f1964ea89c5d7a84b5d2e395392f3ee75d, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check23v.log; the whole run in run23v.log): every 23u2 check (header vs fw167 boot_a: only
kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; FLG 0; tiny ramdisk; size rule; minimal 16-file cpio;
cmdline firstboot23v mode=1, no governor/trace; 21v diagnostics strings; tarball sha256, 38 + 4 modules all vermagic
7.3.4-rp4pro-gef8c92ad3486, depmod -e clean with and without UFS, firmware sums, no aliases; DT: TCPC + charger + OTG,
no LED, no vbus-supply, otg-vbus-supply -> usb-otg-vbus) plus the 23v checks:
- release = HEAD ef8c92ad3486; branch = 23u2 + 2 commits, not on 23u3, touching only the driver and rp4pro_23v.config;
  23u2's driver = 21v's; exported patches = the two commits (patch-id).
- fragment and Image cmdline = 23u2's (taken from Image-23u2.gz) with only the marker changed, no vmargin.
- .config = 23u2's except CONFIG_CMDLINE + CONFIG_INITRAMFS_SOURCE (4 diff lines; 23u2's .config regenerated in a
  temp dir from the same tree with the 23u2 fragment list, the way build23.sh does), and = the saved 23u3 .config
  except the same two lines.
- DT: no source change under arch/arm64/boot/dts between 23u2, 23u3 and 23v; the embedded board dtb (173160 B) is
  byte-identical to the 23u3 build's and found byte-identical inside image 23u2's kernel and inside the new Image.
- embedded cpio = 23u2's except /init's two VARIANT lines.
- diagnostic off as built: vmlinux has vmargin in .bss (0) and vmargin_mask in .data = 0xf; parameters
  mediatek_cpufreq_mcupm.vmargin / .vmargin_mask in modules.builtin.modinfo; vmargin strings in the Image and none in
  the control object of the 23u3 build; DEBUG_FS=y.
- tools/stress/vmargin-ut.sh on the driver source (table + opp_vproc() + opp_word() extracted and compiled natively):
  with N = 0 (any mask) or mask 0 (any N) all 64 table words equal the expression image 23u2 writes; for every N 0..64
  and mask 0..15 each OPP = min(stock + N, OPP 0), OPP 0 unchanged, non-rising, frequency field untouched; N = 64
  saturates; N > 64 acts as 64; every intermediate table of a rewrite stays within [stock, OPP 0 voltage].
Also checked by hand: build log has the same 4 modpost warnings as 23u3 and the dtc warnings of 23u2, none from the
driver (a W=1 compile of the driver object was clean before the last one-line change to the force rule; not
repeated after it, to leave obj-23u as built); checkpatch (long lines ignored) reports only the missing Signed-off-by; the request
path functions (fast_switch, target_index, get, ipi, notify irq, cpu_init) have the same instruction counts as in the
control object (differences: .bss offsets and register choice only, where any).
"Diagnostic at 0 = 23u2" argued from the code: mcupm_write_tables() and csram_intact() now use opp_word(), which the
unit test shows equal to the old expression when vmargin is 0; table_sane() adds conditions that are false for the
stock table (unit test: stock voltages non-rising, eff = stock); the run-time path writes nothing while every table
word already matches (so `glitchctl.sh restore` on a fresh boot writes no CSRAM word); mcupm_start() only adds a
range clamp + warning that need a non-zero parameter. The rest of the driver is textually unchanged.
Not verified (needs the device): everything at run time, first of all what the MCUPM firmware does with the EEM
update flag (UNK: when it re-reads the table, whether it clears the flag, whether the flag changes anything else).
The plan checks the rails with railwatch.py before each leg for that reason. glitchctl.sh vmargin / vkick, the new
railwatch.py and t6v.sh were only run against fake debugfs files / syntax-checked (dash in the VM).
Tools changed for it (tools/stress/): glitchctl.sh (vmargin, vkick; status shows it through `state`; restore sets
vmargin 0), railwatch.py (table = the voltage field of the CSRAM table words, i.e. the effective table; says how it
differs from stock; --all), t6v.sh (the A/B from the Mac, T12-style legs), vmargin-ut.sh + vmargin-ut.c,
mcupm-vmargin-diag.patch marked superseded.
Test: flash 23v instead of 23u2 (owner's go), rp4-modules with the gef8c92ad3486 tarball, confirm it behaves as 23u2
with the margin at 0 (leg mid-off), then cpu-glitch.md s6.4 (`bash tools/stress/t6v.sh` or by hand). Fallback 23u2
(cafe73bb). If the firmware turns out to ignore run-time updates (cpu-glitch.md s6.5), the boot-time fallback is two
more images from this branch: a fragment each (rp4pro_23v4.config / rp4pro_23vmax.config = rp4pro_23v.config with its
own marker and `mediatek_cpufreq_mcupm.vmargin=4` / `=64` appended at the END of the cmdline, since the scripts grep
the "rp4pro=firstboot<V> mediatek_cpufreq_mcupm.mode=1 modprobe.blacklist=..." sequence), one commit each (own
release + tarball), and a build23.sh / check23x.sh case that allows vmargin on the cmdline (the 23v case refuses it).

### Image 25 (2026-12-04, USB agent; built + checked, NOT flashed, nothing pushed)
25 = 24 + one mtu3 fix for FINDINGS U17 (image 24: the xHCI host controller died on the first USB-C detach, no
later attach enumerated; captures/run24/04-09). Cause, fix, sequences and the device test: research/usb-host-dp.md s9.
Branch rp4pro-boot25 (LOCAL ONLY, checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series
kernel/rp4pro-boot/patches-run23/25/0001-0002) = rp4pro-boot24 (2903472ba) + 2 commits:
- 25d6cb8d5 drivers/usb/mtu3 (mtu3.h, mtu3_dr.c, mtu3_dr.h, mtu3_host.c): the role work unregisters the xHCI
  platform device (of_platform_depopulate) as the first step of every switch away from a host session, while port0
  is still host, and registers it again (of_platform_populate) as the last step of every switch to host. 24 switched
  port0 to device (IDDIG, PHY mode, U2 port PDN/DIS, HOST_SEL) 2 ms after the unplug, under the hub driver's
  teardown: its Configure Endpoint command never completed, the abort failed, HC dead until reboot. The stock kernel
  unregisters the xHCI the same way (mediatek,clk-mgr). The host registered at probe is kept until the first host
  session ends, so boot and the first attach are as on 24. New parameter mtu3.host_unregister (0644, default Y;
  N = 24's behavior for an A/B). Built in (mtu3 = y).
- a1a8f3811 rp4pro_25.config (= rp4pro_24.config with marker rp4pro=firstboot25).
Nothing else changed: .config = 24's except CMDLINE + INITRAMFS_SOURCE, board dtb byte-identical, cpio = 24's except
VARIANT, all 42 modules' code byte-identical to 24's tarball (new release in vermagic only), xhci / USB core / TCPM /
PHY sources untouched. Modules still without modalias, loaded by hand.
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run25.sh'` = build23.sh 25
(K=wt-boot23u, O=obj-23u rebuilt in place, incremental, under 2 min) + pack16.sh 25 obj-23u initramfs-tiny.cpio +
check23x.sh 25; log run25.log from the first second, check25.log. build23.sh and check23x.sh got a 25 case (additive;
check23x.sh's 24 branch checks now name rp4pro-boot24 explicitly so they also run for 25, same output for 24).
obj-23u now holds 25: check23x.sh 24 can no longer be rerun; boot-rp4pro-24.img, Image-24.gz, modstage-24 and 24's
tarball are untouched. Controls saved from the 24 build before the rebuild: out-rp4pro/ctl-24-mtu3_dr.o,
ctl-24-mtu3_host.o, ctl-24.config, ctl-24-board.dtb, ctl-24-modules.builtin.modinfo.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-25.img sha256 832198a4ca6930a152458e042ed02ab3f8a80ef2fcf865f59a8d9bbb13e28723
  (18089984 B, rel 7.3.4-rp4pro-ga1a8f38115a8); kernel 0x110bf5c + ramdisk 0x5a = 17874870 B = 17.047 MiB
  (8339530 B under 25 MiB, 9388106 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-ga1a8f38115a8.tar.gz (4065553 B) sha256
  7161e47785b8a5cd46e172d1d34fdd443c965208d89eb363cb40ec68e36b62c1, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check25.log): every 24 check (header vs fw167 boot_a, dtb section IDENTICAL, FLG 0, tiny
ramdisk, size rule, minimal 16-file cpio, cmdline firstboot25 mode=1, 21v driver, tarball sha256, 38 + 4 modules all
vermagic, depmod -e clean with and without UFS, firmware sums, no aliases, DT checks, ALERT_MASK 0x007f, mtu3_stop
pullup fix, no SIMD in mtk_drm_crtc.o, capacities) plus the 25 checks: release = HEAD a1a8f38115a8; branch = 24 + 2
commits touching only the four mtu3 files and rp4pro_25.config; exported patches = the commits (patch-id); in
vmlinux ssusb_mode_sw_work()'s device branch is __pm_runtime_resume, the host_session test, ssusb_host_unregister,
then ssusb_set_force_mode ... mtu3_start, and its host branch is mtu3_stop ... ssusb_check_clocks ... host_session
set, ssusb_host_register, __pm_runtime_idle (control-flow walk of the disassembly); the two functions call
of_platform_depopulate / of_platform_populate; ssusb_host_init() still registers at probe; mtu3.host_unregister in
the builtin modinfo and 1 as built; the 24 build's objects, kernel and modinfo have none of it (controls); the
"nothing else changed" list above. The two changed files compile without a warning (recompiled to a scratch object,
identical to the built ones); the build log's only mtu3 warning is the old unused label in mtu3_plat.c.
Not verified (needs the handheld): everything at run time. In particular that a re-registered xHCI enumerates
(sessions 2+; the xhci-mtk remove path has never run on this board), that the gadget comes back with the xHCI
unregistered, and which of the port0 writes froze the command engine on 24 (inference; the fix does not depend on
it). s2idle not looked at (after the first host session there is no xhci-mtk device in the device role).
Test: flash 25 instead of 24, rp4-modules with the ga1a8f38115a8 tarball, then usb-host-dp.md s9.5 (T0-T10).
Fallback 24 (46bcc167). Two earlier 25 builds of this session (ga763bdf57dcd, gdbe39f2b56b9: first shape of the fix,
superseded) were removed again; only ga1a8f38115a8 exists.

### Image 26 (2026-12-04, build agent; built + checked, NOT flashed, nothing pushed)
26 = 25 + the microphone capture series of rp4pro-mic (research/audio-mic.md s5). Branch rp4pro-boot26 (LOCAL ONLY,
checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series kernel/rp4pro-boot/patches-run23/26/0001-0005)
= rp4pro-boot25 (a1a8f3811) + 5 commits; the first four are clean cherry-picks of rp4pro-mic (no conflict):
- 014012403 (= bc1b626b0) mt6893-retroid-rp4pro-audio.dtsi: mediatek,mic-type-0/1/2 = <3> (DCC) in the MT6359 codec.
- f2e48f326 (= ebae54930) same file: plain bias-pull-down in the five MTKAIF *_off pin groups (was the R1R0
  argument 101 that pinctrl rejected with "Invalid pull argument" on run 21v).
- 22bf41a3f (= 18193b9e1) sound/soc/mediatek/mt8192/mt6893-rp4pro.c: FE Capture_1 (UL1, capture only, 48 kHz, 1-2 ch);
  ADDA_BE no longer playback only.
- bf235ab58 (= 23be596c2) same file: MTKAIF calibration at card init, result always logged ("mtkaif calibration ...").
- 999c52ec4 rp4pro_26.config (= rp4pro_25.config with marker rp4pro=firstboot26).
The card driver is a module (mt6893-rp4pro.ko); the DT commits change the board dtb embedded in the Image.
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run26.sh'` = build23.sh 26
(K=wt-boot23u, O=obj-23u rebuilt in place, incremental, about 1 min) + pack16.sh 26 obj-23u initramfs-tiny.cpio +
check23x.sh 26; log run26.log from the first second, check26.log. build23.sh and check23x.sh got a 26 case (additive;
the 25 branch checks in check23x.sh now name the tip of 25 as B25 = HEAD for 25 and rp4pro-boot25 for 26, the module
comparison takes the previous image's tarball as its base: 24's for 25, 25's without mt6893-rp4pro.ko for 26).
obj-23u now holds 26: check23x.sh 25 can no longer be rerun; boot-rp4pro-25.img, Image-25.gz, modstage-25 and 25's
tarball are untouched. Controls saved from the 25 build before the rebuild (out-rp4pro, sums in ctl-25.sha256, which
the check verifies): ctl-25.config, ctl-25-board.dtb, ctl-25-modules.builtin.modinfo, ctl-25-mt6893-rp4pro.o/.ko,
ctl-25-mtu3_dr.o, ctl-25-mtu3_host.o, ctl-25-mtu3_core.o, ctl-25-mtk_drm_crtc.o, ctl-25-vmlinux, ctl-25-System.map,
ctl-25-vmlinux.a.list, and ctl-25-builtin/ (every vmlinux.a member of the 25 build + version-timestamp.o +
.vmlinux.export.o, 383 MB).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-26.img sha256 d0d3da8d17a3849eac33a07e3164368ce78b5973e39a7f318077973d18171eec
  (18089984 B, rel 7.3.4-rp4pro-g999c52ec49ea); kernel 0x110bffa + ramdisk 0x5a = 17875028 B = 17.047 MiB
  (8339372 B under 25 MiB, 9387948 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g999c52ec49ea.tar.gz (4066200 B) sha256
  1e50a397ffb48a102540d29d219de3df1b4997389a792073f1da642650db629e, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check26.log): every 25 check (header vs fw167 boot_a, dtb section IDENTICAL, FLG 0, tiny ramdisk,
size rule, minimal 16-file cpio, cmdline firstboot26 mode=1, 21v driver, tarball sha256, 38 + 4 modules all vermagic,
depmod -e clean with and without UFS, firmware sums, no aliases, USB DT checks, ALERT_MASK 0x007f, mtu3_stop pullup
fix, the 25 xHCI host register/unregister checks on the sources, objects and vmlinux disassembly, no SIMD in
mtk_drm_crtc.o, capacities) plus the 26 checks:
- release = HEAD 999c52ec49ea, not dirty; branch = 25 + 5 touching only the audio dtsi, mt6893-rp4pro.c and
  rp4pro_26.config; each of the 4 mic commits = its rp4pro-mic commit by patch-id and message, and
  `git diff rp4pro-boot25 HEAD~1` = `git diff rp4pro-boot24 rp4pro-mic` byte for byte; exported patches = the 5 commits.
- fragment = 25's with the marker; .config = ctl-25.config except CONFIG_CMDLINE (marker) and INITRAMFS_SOURCE
  (cpio name); Image cmdline = 25's with the marker; cpio = 25's except /init's two VARIANT lines.
- board dtb (dtc of both, node by node): same 1183 nodes in the same order; only the MT6359 codec node gained
  mic-type-0/1/2 = <0x03> and the five off-state groups changed bias-pull-down = <0x65> to bias-pull-down; nothing else.
  The dtc diff is printed in the log. 25's dtb = 24's.
- mt6893-rp4pro.ko (tarball = modstage): "Capture_1" and the three "mtkaif calibration" messages; it uses the MT6359
  calibration exports, mt8192_afe_gpio_request and mtk_soundcard_common_capture_ops (25's module uses none of them and
  has neither string); modules.dep has snd-soc-mt6359 / snd-soc-mt8192-afe / snd-soc-mtk-common for it.
- the other 41 modules: every ELF section identical to 25's module except .modinfo (= 25's with the release replaced)
  and the build-id note.
- no FP/SIMD/SVE instruction in mt6893-rp4pro.o, mt6893-rp4pro.ko or mtk_drm_crtc.o (decoded from the instruction
  encodings; controls: aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131).
- built-in: mtu3_dr.o, mtu3_host.o, mtu3_core.o, mtk_drm_crtc.o and modules.builtin.modinfo byte-identical to the 25
  build's; of the 4636 vmlinux.a members + version-timestamp.o + .vmlinux.export.o, exactly 10 differ and each is
  explained: chopin-dtb.o (= the dtb), initramfs_data.o (= the cpio gz), configs.o (= the IKCONFIG gz) differ only in
  the payload and its end symbol; version.o, idreg-override.pi.o, sys.o, module/main.o, firmware_loader/main.o, fdt.o
  and version-timestamp.o are 25's after replacing the release, the marker and UTS_VERSION (same lengths).
- vmlinux vs ctl-25-vmlinux (both shown to objcopy to the packed Images): code sections at the same addresses and
  sizes; symbols move only behind the bigger dtb (+88/+64 B up to the next 4 KiB alignment in .rodata) and, when the
  cpio gz grows, behind the initramfs (+8 B); every differing byte of every loaded section is explained (payloads, the
  substituted strings, build-id, kallsyms tables decoded and equal up to the moved addresses, .relr.dyn places mapped,
  pointers / prel32 words / adrp+add/ldr pairs whose target is the moved target). A control run with one changed .text
  bit fails as it should.
Fixed on the way: the "no SIMD in mtk_drm_crtc.o" check of 24/25 used a grep pattern that matches nothing ("\]" does
not escape inside a bracket expression, so it wanted a literal "]"): it reported 0 even on image 23's object, which has
131 FP/SIMD instructions. It is now made from the instruction encodings with that control; on the real objects the
answer is unchanged (0 for 24/25/26's mtk_drm_crtc.o, which is byte-identical in 25 and 26).
Not shown: the EFI stub objects (drivers/firmware/efi/libstub/lib.a members) of the 25 build were not saved, so they are
compared only inside vmlinux; non-loaded vmlinux sections (.debug_*, .symtab) are not compared byte for byte (symbols via
nm). The gen_init_cpio archive records file mtimes, so every build's cpio gz has a slightly different size (contents
compared, not bytes).
Not verified (needs the handheld): everything at run time (research/audio-mic.md s5.2): that the calibration finds
phases, that MISO carries data, the right mic type / MICBIAS / PGA gain, that the new off-state pulls do not change
playback, the Capture_1 device number. USB behaviour is assumed unchanged from 25 (same objects).
Test: flash 26 instead of 25, install the g999c52ec49ea tarball (rp4-fetch-mods), then audio-mic.md s5.3. Fallback 25
(832198a4). An earlier 26 build of this session (same release, other build stamp) was overwritten by the final run.

### Image 27 (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
27 = 26 + display fix A of research/display-adopt.md s6 (the LK takeover; NOT fix B, the underflow-storm net). Branch
rp4pro-boot27 (LOCAL ONLY, checked out in the SAME worktree /Volumes/rp4build/wt-boot23u; series
kernel/rp4pro-boot/patches-run23/27/0001-0002) = rp4pro-boot26 (999c52ec4) + 2 commits:
- bc7dfda41 drm/mediatek (mtk_drm_crtc.c, mtk_drm_crtc.h, mtk_dsi.c): once per boot, in the first CRTC0 enable (the fbcon
  modeset), after mtk_crtc_ddp_prepare() + cmdq_mbox_enable() and before the trigger loop / connect / config, CPU writes
  only (no GCE):
  0. log what LK left: "rp4pro: crtc0 LK takeover: found: OVL0_2L EN .. FLOW_CTRL_DBG .. ADDCON_DBG .. L0_RDMA_DBG ..;
     OVL0 ...; RDMA0 GLOBAL_CON .. INT_STATUS .."
  1. mtk_dsi_lk_takeover_stop(): read DSI START/MODE/CON/INTEN/INTSTA/DBG7/+0x168/+0x1c4, clear INTSTA, wait <= 50 ms for
     FRAME_DONE (it latches with INTEN 0), CMD_MODE + DSI_START 0, mtk_dsi_poll_for_idle(NULL) (CPU, <= 100 ms), engine
     reset, mtk_dsi_stop(), data_rate = mtk_dsi_default_rate() (= pll_clk*2 = 624; it was 0 on the adopt path and
     mtk_dsi_phy_timconfig() divides by it: the draft would have programmed garbage PHY timings), output_en = false,
     probe's clock reference dropped (2 -> 1; the bring-up's mtk_dsi_poweron takes it back, no PLL/clk_set_rate). Logged
     as "stopped DSI0 START ...".
  2. the register writes of the vendor .stop of each comp (OVL INTEN 0 / EN bit0 0 / RST pulse / INTSTA 0, RDMA soft reset,
     AAL/GAMMA EN 0, POSTMASK INTEN/EN/INTSTA 0; COLOR, CCORR, DITHER, PWM, DSI .stop write nothing).
  3. MMSYS software reset of OVL0_2L (SW0_RST_B +0x160 bit 16), OVL0 (bit 2), RDMA0 (SW1_RST_B +0x164 bit 8), 1 ms held,
     only if both read 0xffffffff; OVL_EN and RDMA +0xbc (bypass-shadow bits written by the prepare) saved and written
     back. Added after the main session's storm2 evidence (OVL_RST via a CRTC disable/enable does not clear a wedged
     OVL0_2L). The register and bits are INFERRED (reset bit = CG_CON gate bit and SW0_RST_B at +0x160 on MT8192/MT8186;
     MT6893 CG: OVL0 CG0 2, OVL0_2L CG0 16, RDMA0 CG1 8), not from a MediaTek source for MT6893. Logged as "MMSYS reset
     ... asserted <a0> <a1>, released <d0> <d1>": the asserted readback shows whether the bits are writable.
  4. mtk_crtc_disconnect_default_path() (mutex off, mout / mutex mods removed), then "path stopped and reset, now: ..."
     with OVL FLOW_CTRL_DBG after the reset (h_w_rst = FSM 0x100 must be gone).
  Then the normal enable runs; the encoder enable does the full DSI bring-up (mtk_preconfig_dsi_enable, set_mode =
  SYNC_EVENT, clk HS, start); drm_panel_prepare/enable skip the adopted panel (two "Skipping ... already" warnings).
- f8d5c3db2 rp4pro_27.config (= rp4pro_26.config with marker rp4pro=firstboot27).
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run27.sh'` = build23.sh 27 (obj-23u in place) + pack16.sh 27
+ check23x.sh 27; run27.log, check27.log. obj-23u now holds 27: check23x.sh 26 can no longer be rerun. Controls of the 26
build saved first (out-rp4pro, sums in ctl-26.sha256): ctl-26.config, -board.dtb, -modules.builtin.modinfo,
-mtk_drm_crtc.o, -mtk_dsi.o, -mtk_drm_ddp_comp.o, -mtk_drm_drv.o, -mtk_disp_ovl.o, -mtk_disp_rdma.o, -vmlinux, -System.map,
-vmlinux.a.list, ctl-26-builtin/ (383 MB).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-27.img sha256 f305494fd673afc252faf66106ff730acb2aa54001679940e4798fb93714b0ff
  (18092032 B, rel 7.3.4-rp4pro-gf8d5c3db2f1c); kernel 0x110c4e5 + ramdisk 0x5a = 17876287 B = 17.048 MiB.
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gf8d5c3db2f1c.tar.gz (4066176 B) sha256
  3dc3a856eb8743235d2dee5a3fd60f5eace91be8016a17819520ba37154b139b, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/.
Check PASS (check27.log): every 26 check that does not compare built objects with the 25 build (branch checks now name
rp4pro-boot26 as T26), plus: branch = 26 + 2 touching only the 4 files (header = one appended prototype + comment, no line
removed anywhere); patches = commits; fragment/.config/cmdline/cpio = 26's except marker/VARIANT; board dtb byte-identical
to 26's and found in image 26's kernel; source order (takeover after ddp_prepare + cmdq_mbox_enable, before trigger loop /
connect / config; static done + CRTC0; no cmdq call; MMSYS masks; no part B); all 42 modules = 26's except .modinfo release
and build-id (control: same compare vs 25's tarball fails on mt6893-rp4pro.ko); builtin modinfo = 26's; the fix in
mtk_drm_crtc.o / mtk_dsi.o (symbols, calls, strings; control: the 26 objects fail); vmlinux control flow of
mtk_drm_crtc_enable and mtk_dsi_lk_takeover_stop (control: ctl-26-vmlinux fails); no FP/SIMD in the two objects (encodings
and simdscan.py, controls 996 / 131); of 4638 vmlinux.a members 4627 byte-identical to 26's, 11 differ: the two fix
objects + 9 explained by release / marker / UTS_VERSION / cpio / IKCONFIG; vmlinux symbols = 26's + done,
mtk_crtc_lk_takeover_state, mtk_dsi_lk_takeover_stop, readl (an out-of-line copy in mtk_drm_crtc.o).
Not shown: vmlinux byte-level diff vs 26 (the code moves); run time on hardware. Concerns: the DSI full bring-up path
(non-adopt mtk_output_dsi_enable) has never shown a picture on this board; it rewrites LK's DSI setup (BURST -> SYNC_EVENT,
VFP 23 -> 29, HBP_WC 220 -> 224, PHY TIMECON0 0x070a0606 -> 0x070b0608 by calculation) and enables DSI IRQs (underrun
-> the existing mtk_disp_recover_all path). The MMSYS reset bits are inferred. Test: boot 27, grep "LK takeover" in
dmesg, underflow count (0 expected on every boot), picture; 10 reboots for the storm count. Fallback 26 (d0d3da8d).

### Image 26z (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
26z = image 26 (25 + microphone capture) + the deep-sleep commits of 23z and 23z2 (research/suspend.md s9.4-9.6; PLAN.md
s2 step 1: the sleep series on the passing base, so it carries the 23f SIMD fix that 23z2 lacks). Branch rp4pro-boot26z
(LOCAL ONLY, checked out in /Volumes/rp4build/wt-boot23z; series kernel/rp4pro-boot/patches-run23/26z/0001-0007) =
rp4pro-boot26 (999c52ec4) + 7 commits; the six picks applied cleanly (no conflict, nothing changed by hand):
- 019cd9481 (= 494766cab) cpuidle-psci: ->enter_s2idle for flat states marked linux,s2idle-state.
- be351007d (= a4ca94c26) the six idle states get linux,s2idle-state (still linux,cpuidle-default-off).
- 19355a651 (= 912f9ab5a) mtk_wdt.sleep_guard (default 0).
- 7efd2603f (= 0faa334b0) sys_timer@10017000 = SYST broadcast clockevent, 13 MHz fixed clock rp4-clk13m.
- 0f03b1db7 (= 53f34cd98) cpuidle_psci.s2idle_trace (default 0).
- a18a813d6 (= 1c6d5af52) timer_mediatek.s2idle_wake_ms (default 0).
- bc25f2275 rp4pro_26z.config = rp4pro_26.config's CONFIG_CMDLINE with the marker rp4pro=firstboot26z. No other config
  change: MTK_TIMER, ARM_PSCI_CPUIDLE, PM_DEBUG, PM_SLEEP_DEBUG, SUSPEND are =y in 26 and mem_sleep_default=s2idle is
  already on 26's command line. Not picked: the old markers b3e160fac (23z) and 65266e09c (23z2).
cpuidle-psci.c, timer-mediatek.c and mtk_wdt.c are 23z2's byte for byte (none changed 23 -> 26); the dts change has the
same changed lines as 23 -> 23z2.
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run26z.sh'` = build23z2.sh 26z
(new case: USB=1 like 26, K=wt-boot23z, O=obj-23z rebuilt in place) + pack16.sh 26z obj-23z initramfs-tiny.cpio +
check23z2.sh 26z (new case + the 26z block); logs run26z.log, build26z.log, check26z.log. build23.sh / check23x.sh were
not touched (the image-27 agent uses them). obj-23z now holds 26z: check23z2.sh 23z2 can no longer be rerun;
boot-rp4pro-23z2.img, Image-23z2.gz and 23z2's tarball are untouched; the 23z2 objects the check uses are in
out-rp4pro/ctl-23z2/ (cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o, board dtb, config, builtin modinfo; sums in
ctl-23z2.sha256). An earlier 26z build of this session (same release, build #4, sha 2ee796f9) was overwritten by the
final run26z.sh run (#5). 0 compiler warnings in the three sleep files.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-26z.img sha256 221f9152d63db2f3ee59eaa4ca64e90ddff4ebfd72ed13949e1395dffa754ffb
  (18092032 B, rel 7.3.4-rp4pro-gbc25f2275f8a); kernel 0x110c719 + ramdisk 0x5a = 17876851 B = 17.049 MiB
  (8337549 B under 25 MiB, 9386125 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gbc25f2275f8a.tar.gz (4066334 B) sha256
  a78ab1f3096f26bdfe1b26162ccca92ed76742dc9f567b83c4b8e23a7bd761ea, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check26z.log): the check23z2.sh checks with SLEEP=1 and USB=1 (header vs fw167 boot_a, dtb section
IDENTICAL, FLG 0, tiny ramdisk, size rule, minimal 16-file cpio, cmdline firstboot26z mode=1, 21v driver, tarball sha256,
38 + 4 modules all vermagic, depmod -e clean with and without UFS, firmware sums, no aliases, USB-C DT, idle states / SYST
timer / sleep_guard / s2idle hook) plus the 26z block:
- release = HEAD bc25f2275f8a, tree clean; branch = rp4pro-boot26 + 7; each of the 6 picks = its 23z / 23z2 commit by
  patch-id and message; last commit = the fragment only, = 26's with the marker; exported series = the 7 commits.
- .config = ctl-26.config except CONFIG_CMDLINE (marker) and INITRAMFS_SOURCE; Image cmdline = 26's (Image-26.gz) with the
  marker; cpio = initramfs-26.cpio except /init's two VARIANT lines. (Against 23z2: .config differs only by
  CHARGER_MT6360=m and TYPEC_MT6360=m, cpio only by VARIANT.)
- board dtb vs ctl-26-board.dtb (dtc, node by node): only rp4-clk13m added, the six idle states + linux,s2idle-state,
  sys_timer@10017000 compatible "mediatek,mt6893-timer", "mediatek,mt6765-timer", reg-names gone, clocks = <rp4-clk13m>.
  dtc numbers phandles in tree order, so the new node shifts 60 later phandles by one (136 property lines differ only by
  such a mapped phandle cell); everything else identical. The same test passes on 23 -> 23z2. Controls run by hand: 26 vs
  26, one unrelated property changed, one s2idle-state removed, a duplicated phandle: all fail.
- sleep items (11: the three builtin params, the objects' strings and __param_ symbols, psci_enter_s2idle_flat, vmlinux
  symbols and strings, the DT properties): all present in 26z; the same test on the 26 build's files (ctl-26-builtin,
  ctl-26-modules.builtin.modinfo, ctl-26-vmlinux, ctl-26-board.dtb) finds 0 of 11 (the control is part of the check).
  psci_s2idle_trace, s2idle_wake_ms, sleep_guard are in .bss (0 at boot) and not on the cmdline.
- SIMD (23f fix): mtk_drm_crtc.o 0 FP/SIMD/SVE instructions (encodings) and 0 by tools/stress/simdscan.py; positive
  controls image 23's pre-fix object 131 (both scans), aes-neonbs-core.o 996; the object equals 26's (debug info aside).
  Every changed object with code: 0 FP/SIMD (cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o, and the string-only ones).
- built-in: same 4636 vmlinux.a members as the 26 build; compared with debug info stripped and the same-length paths
  obj-23u/wt-boot23u mapped to obj-23z/wt-boot23z (only DWARF names them): 4624 identical, 14 differ, each explained:
  the 3 sleep objects (= the 23z2 build's, byte for byte), chopin-dtb.o / initramfs_data.o / configs.o (payload only),
  vdso-wrap.o (20 bytes, the vdso build-id), version.o, version-timestamp.o, sys.o, module/main.o, firmware_loader/main.o
  (release, UTS_VERSION), fdt.o and idreg-override.pi.o (the marker, one byte longer: padding / __pi_cmdline.0 size).
  Controls run by hand: a flipped .text bit in sys.o and a changed banner byte in version.o both fail.
- modules: same file list as 26's tarball; all 42 modules identical to 26's in every section except .modinfo (release)
  and the build-id; modules.dep/alias/symbols = 26's; builtin modinfo = 26's + the 5 sleep parameter lines.
Not shown: vmlinux byte-level comparison with 26 (the code moves; the objects are compared instead); run time.
Scripts tools/stress/zidle.sh, zmcupm.sh, ztest.sh fit 26z unchanged: the parameters are
/sys/module/{cpuidle_psci/parameters/s2idle_trace, timer_mediatek/parameters/s2idle_wake_ms, mtk_wdt/parameters/sleep_guard}
(0644, built in, names checked in the builtin modinfo), cpu-idle-states of every CPU and the six state nodes are 23z2's
(state1 cpuoff ... state4 s2idle), the broadcast device and RTC path are unchanged, the busybox is 23z2's (devmem,
taskset, usleep, awk, dmesg; no rtcwake). Only cosmetic: ztest.sh says "image 23z2 only" / "older than 23z2" for
ZSYST/ZTRACE, which applies to 26z too. Difference from run 23z worth knowing: 26z has 26's USB stack (mtu3 role
switch, xHCI unregister, tcpci/charger modules by hand) and the mic card driver in the device suspend path.
Test: flash 26z, install the gbc25f2275f8a tarball (rp4-fetch-mods), then suspend.md s9.5 from step 0 (26z stands for
23z2 in the "image" column). Fallback 26 (d0d3da8d).

### Image 27z (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
27z = image 27 (26 + display LK takeover, the base that fixed the blank-screen storm) + the same six deep-sleep commits as
26z (research/suspend.md s9.4-9.6). Branch rp4pro-boot27z (LOCAL ONLY, checked out in /Volumes/rp4build/wt-boot23z; series
kernel/rp4pro-boot/patches-run23/27z/0001-0007) = rp4pro-boot27 (f8d5c3db2) + 7 commits; the six were cherry-picked from
rp4pro-boot26z (rp4pro-boot26..rp4pro-boot26z~1, not 26z's marker) and applied cleanly (no conflict, nothing changed by hand):
- d81f7f0db (= 26z 019cd9481 = 494766cab) cpuidle-psci ->enter_s2idle for linux,s2idle-state flat states.
- e0b95abd5 (= be351007d = a4ca94c26) the six idle states get linux,s2idle-state.
- 38a07c976 (= 19355a651 = 912f9ab5a) mtk_wdt.sleep_guard (default 0).
- 0bf8e709a (= 7efd2603f = 0faa334b0) sys_timer@10017000 = SYST broadcast clockevent, 13 MHz rp4-clk13m.
- 69b2e26f4 (= 0f03b1db7 = 53f34cd98) cpuidle_psci.s2idle_trace (default 0).
- 8085e6c40 (= a18a813d6 = 1c6d5af52) timer_mediatek.s2idle_wake_ms (default 0).
- 90a05d131 rp4pro_27z.config = rp4pro_27.config's CONFIG_CMDLINE with the marker rp4pro=firstboot27z (no other change).
Build (no new tree or obj dir): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run27z.sh'` = build23z2.sh 27z (new case,
USB=1, K=wt-boot23z, O=obj-23z rebuilt in place) + pack16.sh 27z obj-23z initramfs-tiny.cpio + check23z2.sh 27z; logs
run27z.log, build27z.log, check27z.log. wt-boot23u / obj-23u (image 27's build) were only read and still hold 27 (the check
verifies Image = Image-27.gz). obj-23z now holds 27z: check23z2.sh 26z can no longer be rerun; boot-rp4pro-26z.img, Image-26z.gz
and 26z's tarball are untouched. Controls saved before the build (out-rp4pro): ctl-26z-* from obj-23z (config, board.dtb,
modules.builtin.modinfo, mtk_drm_crtc.o, mtk_dsi.o, vmlinux, System.map, vmlinux.a.list, ctl-26z-builtin/ 4638 files; sums
ctl-26z.sha256, ctl-26z-builtin.sha256) and the same set ctl-27-* copied from obj-23u (sums ctl-27.sha256, ctl-27-builtin.sha256).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-27z.img sha256 dbae445b758f842990c7702c7b1772c8d8eacaa980c5c1f75a87de9c21e05ecc
  (18094080 B, rel 7.3.4-rp4pro-g90a05d131ff1); kernel 0x110cc57 + ramdisk 0x5a = 17878193 B = 17.050 MiB
  (8336207 B under 25 MiB, 9384783 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g90a05d131ff1.tar.gz (4066211 B) sha256
  fe558e45bf6cc58e79bd572bbe37a24414be98ee9fe342041fc2faca7407386c, also copied with its .sha256 to
  /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check27z.log). The 26z block of check23z2.sh now takes its base as BV (26 for 26z, 27 for 27z; the 26z
logic is unchanged apart from the variable) and runs with BV=27, plus a 27z block:
- release = HEAD 90a05d131ff1, tree clean; branch = rp4pro-boot27 + 7; each of the 6 picks = 26z's pick AND the 23z/23z2
  commit by patch-id and message; `git diff rp4pro-boot27 HEAD~1` = `git diff rp4pro-boot26 rp4pro-boot26z~1` byte for byte;
  the 3 C files + dts = 26z's; last commit = the fragment only (= 27's with the marker); exported series = the 7 commits.
- .config = ctl-27.config except CONFIG_CMDLINE (marker) and INITRAMFS_SOURCE; Image cmdline = Image-27.gz's with the
  marker; cpio = initramfs-27.cpio except /init's two VARIANT lines.
- board dtb vs ctl-27-board.dtb (node diff): only the sleep change (rp4-clk13m added, 6x linux,s2idle-state, sys_timer
  compatible/clocks/reg-names; 60 phandles renumbered by dtc) and byte-identical to 26z's dtb (27's dtb = 26's).
- sleep items 11 of 11 present; the same test on the 27 build's files (ctl-27-builtin, -modinfo, -vmlinux, -board.dtb) finds 0
  of 11 (the control is part of the check). Test-aid variables in .bss, not on the cmdline.
- display fix of 27 still there: mtk_dsi_lk_takeover_stop defined in mtk_dsi.o and called from mtk_drm_crtc.o (with
  mtk_crtc_lk_takeover_state.constprop.0.isra.0, the calls to disconnect / write_mask_cpu / poll_for_idle / poweroff /
  default_rate, the takeover log strings); passes on ctl-27-* objects, FAILS on ctl-26-* (control); Image has the takeover
  strings, Image-26.gz has none; vmlinux control-flow test of mtk_drm_crtc_enable / mtk_dsi_lk_takeover_stop passes on 27z and
  ctl-27-vmlinux, fails on ctl-26-vmlinux (control); mtk_drm_crtc.o and mtk_dsi.o = the 27 build's (debug info stripped, paths
  mapped). vmlinux symbol names = 27's + 16 sleep symbols; the only "missing" names are two initcalls renamed by
  __COUNTER__/line in the changed cpuidle-psci.c / mtk_wdt.c (the check pairs them; the first run failed on exactly that, the
  test was then made to allow only that rename; run27z.log shows both runs).
- SIMD: 0 FP/SIMD/SVE in mtk_drm_crtc.o, mtk_dsi.o and every changed object with code, by the check's encoding scan and by
  tools/stress/simdscan.py (12 objects); positive controls aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131.
- built-in: same 4636 vmlinux.a members as 27; 4624 identical (stripped, paths mapped), 14 differ, each explained exactly as for
  26z (3 sleep objects = 23z2's and 26z's byte for byte, dtb / cpio / IKCONFIG payloads, vdso build-id, release / UTS / marker).
- modules: same file list as 27's tarball; all 42 identical to 27's in every section except .modinfo release and build-id;
  modules.dep/alias/symbols = 27's; builtin modinfo = 27's + the 5 sleep parameter lines (= 26z's).
Not shown: vmlinux byte-level comparison with 27 (code moves; objects compared instead); run time (no device touched).
Assumed, not verified: that the sleep path and the LK takeover do not interact at run time (the takeover runs once, at the first
CRTC0 enable; a suspend/resume that re-enables the CRTC skips it because of the static done flag, as in 27); everything in
suspend.md s9.5. Test: flash 27z, install the g90a05d131ff1 tarball (rp4-fetch-mods), check "LK takeover" in dmesg and the
picture first, then suspend.md s9.5 from step 0 (27z stands for 23z2/26z). Fallback 27 (f305494f).

### Image 28 (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
28 = image 27z + the MCUPM boot handshake in the kernel + the CPU-off idle states on by default (heat fix and s2idle
without manual steps; PLAN.md s2 / s5, FINDINGS Z15-Z21). Branch rp4pro-boot28 (LOCAL ONLY, checked out in
/Volumes/rp4build/wt-boot23z; series kernel/rp4pro-boot/patches-run23/28/0001-0002) = rp4pro-boot27z (90a05d131) + 2 commits:
- 41ae964d3 soc: mediatek: mt6893: new built-in driver drivers/soc/mediatek/mtk-mcupm-lp.c (CONFIG_MTK_MCUPM_LP, bool, in
  drivers/soc/mediatek/Kconfig + one Makefile line). At late_initcall it maps the "mbox3_base" reg of the existing
  mediatek,mcupm node (must be 0x1031fec0, else it refuses) and starts the kthread rp4pro_mcupm_lp:
  1. handshake (= vendor mtk_wait_mbox_init_done + mtk_notify_subsys_ap_ready = tools/stress/zmcupm.sh apply): log the slots
     ("before"), wait in 1 s steps (max 60 s) for TASK_STA (slot 8) == 1 and write NOTHING otherwise; then writel ARMPLL_MODE
     (slot 7) = 2, BUCK_MODE (6) = 2, PWR_CTRL_EN (4) = 0x7, AP_READY (0) = 1 in that order; log "wrote ..." and "after".
  2. gate (= vendor mtk_lp_plat_wait_depd_condition): every 1 s read TASK_STA until 2 or 3 (max 60 s after the handshake),
     then wait until boottime > 60 s; log "gate: ..." with the slots, then clear the user-disable of cpuoff_l/b,
     clusteroff_l/b and mcusysoff on every CPU (states 1-3) under cpuidle_pause_and_lock, log "cpuidle: enabled ...: N states
     on M CPUs". The s2idle state (state 4, SPM suspend) is not touched: still disabled until user space enables it.
  Parameters (built in, /sys/module/mtk_mcupm_lp/parameters): handshake (bool 0444, default 1; 0 = mailbox never written,
  then the gate opens only if MCUPM already reports ready), deep_idle (bool 0644, default 1; 0 = states stay disabled as on
  27z; read when the gate opens, so writing 0 within the first 60 s works).
- 747cc0b27 rp4pro_28.config = rp4pro_27z.config's CONFIG_CMDLINE with the marker rp4pro=firstboot28 + CONFIG_MTK_MCUPM_LP=y.
Where the default-off came from (asked): the device tree. All six idle states carry linux,cpuidle-default-off
(mt6893-retroid-rp4pro.dts, commit 4e6d03c45), honoured by our local dt_idle_states patch c3ee05620 (CPUIDLE_FLAG_OFF ->
disable bit set at registration). The initramfs /init only PRINTS the states (init.v6 line 160 "cpuidle cpu0: ..."); cpuidle
itself has no default-off. 28 leaves the DT byte-identical and enables states 1-3 from the new driver, so the DT keeps every
state off until the gate (that also keeps s2idle in WFI before the gate, which a QoS request would not).
Why a new driver and not our cpufreq driver: mediatek-cpufreq-mcupm.c is the hardware-tested 21v driver, and build23z2.sh /
check23z2.sh refuse any image whose copy differs from wt-boot21v's; it does CPU DVFS through mailboxes 0/1 and is read-only
unless mode=1, while this is the low-power platform side (the vendor keeps it in lpm/modules/platform, not in cpufreq); a
separate bool object is one file, cannot change DVFS, and can be compiled out with one config line.
Why the gate is a DT default-off + late enable instead of the vendor's 2 us QoS: a CPU latency QoS request holds back only
runtime idle; s2idle ignores it (cpuidle_enter_s2idle uses no latency limit). With the states disabled until the gate, an
s2idle in the first 60 s (or with MCUPM not ready) stays in WFI, which is stricter than the vendor and needs no QoS object.
Not mirrored: the vendor's CPU-hotplug block (cpuhp callbacks that hold the QoS during hotplug): we do not hotplug CPUs
(suspend.md S30(e)); assumed harmless, not tested.
Values and their sources: slot numbers, the four values, their order and "write only if TASK_STA == 1", ready = TASK_STA 2 or 3,
60 s boot-time limit, 1 s poll: vendor 4.19 mtk_lp_plat_apmcu_mbox.c/.h and mtk_lp_plat_apmcu.c (TALIH tree, read again
today via gh api, not copied into git; OBS from source). mbox3 base 0x1031fec0 and the 4-byte slots: mt6893.dtsi mcupm node
(S24, DER) and confirmed by run 27z step M (TASK_STA 1 -> 3 after exactly these writes, Z17, OBS). PWR_CTRL_EN = 7 without
CM 8: vendor adds CM only with CONFIG_MTK_CM_MGR; whether the stock kernel had CM_MGR is UNK, 7 is the value tested on the
handheld. No SSPM write: the vendor's SSPM mailbox write is commented out in its own source (apmcu_sspm_mailbox_write), so
the vendor kernel effectively writes MCUPM only (OBS from source; zmcupm.sh apply-sspm is not needed). Bounded waits (60 s for
INIT, 60 s for ready): ours; the vendor loops forever.
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28.sh'` = build23z2.sh 28 (new case, USB=1, K=wt-boot23z,
O=obj-23z rebuilt in place) + pack16.sh 28 obj-23z initramfs-tiny.cpio + check23z2.sh 28 (new case + Z28 block); logs
run28.log, build28.log, check28.log in out-rp4pro. Controls of the 27z build saved first by save-ctl-27z.sh (out-rp4pro
ctl-27z-config/-board.dtb/-modules.builtin.modinfo/-mtk_drm_crtc.o/-mtk_dsi.o/-vmlinux/-System.map/-vmlinux.a.list,
ctl-27z-builtin/ 4638 files; sums ctl-27z.sha256 (also Image-27z.gz, initramfs-27z.cpio, boot-rp4pro-27z.img dbae445b) and
ctl-27z-builtin.sha256). obj-23z now holds 28: check23z2.sh 27z can no longer be rerun; boot-rp4pro-27z.img, Image-27z.gz and
27z's tarball are untouched. 0 compiler warnings in mtk-mcupm-lp.c (also with W=1). Scripts copied to kernel/rp4pro-boot/
(build23z2.sh, check23z2.sh, run28.sh, save-ctl-27z.sh, controls28.sh).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-28.img sha256 43ebbbd4eefc9c9de72c0dfc18b0d3ea432fec482ad7f3db8c49302a4d155f29
  (18096128 B, rel 7.3.4-rp4pro-g747cc0b27f57); kernel 0x110d335 + ramdisk 0x5a = 17879951 B = 17.052 MiB (8334449 B under
  25 MiB, 9383025 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g747cc0b27f57.tar.gz (4066167 B) sha256
  94b1aba2194ecaf5f8fe2387b9f40d5a941965c5ca29bd3d812499425b2e110f, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check28.log, "== 28 checks PASS", 0 FAIL lines): all common check23z2.sh checks (header vs fw167 boot_a,
dtb section identical, FLG 0, tiny ramdisk, size rule, minimal cpio, cmdline firstboot28 mode=1, 21v cpufreq driver, tarball
sha256 / vermagic / depmod -e, firmware sums, USB-C DT, the six idle states still default-off + s2idle-state, SYST timer,
sleep_guard) plus the Z28 block, each new test with a control that must fail (in the check unless marked *, those in
out-rp4pro/controls28.log by controls28.sh: 11 of 11 controls failed as they should):
- release = HEAD 747cc0b27f57, tree clean, differs from 26/26z/27/27z; branch = rp4pro-boot27z + exactly the two named commits
  (subjects checked), commit 1 touches only Kconfig / Makefile / mtk-mcupm-lp.c, commit 2 only rp4pro_28.config (control: base
  rp4pro-boot27 fails); Kconfig = one new bool symbol, Makefile = one added line, nothing removed (*controls); fragment = 27z's
  cmdline with the marker + CONFIG_MTK_MCUPM_LP=y (*); exported series = the commits by patch-id (*).
- .config = ctl-27z.config except CONFIG_CMDLINE (marker), INITRAMFS_SOURCE and the added CONFIG_MTK_MCUPM_LP=y (control:
  ctl-27.config fails); Image cmdline = Image-27z.gz's with the marker, no mtk_mcupm_lp parameter on it (*); cpio = 27z's except
  VARIANT (*).
- board dtb byte-identical to ctl-27z-board.dtb (control: ctl-27-board.dtb differs); DT sources untouched.
- new code present 9 of 9 in this build and 0 of 9 in the 27z build (ctl-27z-*, Image-27z.gz): builtin modinfo parmtypes, the log
  strings and DT / state names in the object, symbols + calls (cpuidle_pause_and_lock, cpuidle_resume_and_unlock,
  cpuidle_get_cpu_driver, kthread_create_on_node, of_iomap, msleep, ktime_get_coarse_with_offset, ...), .data handshake = 1 and
  deep_idle = 1, the handshake stores decoded from the disassembly (TASK_STA at +0x20 read and compared with 1, then
  +0x1c = 2, +0x18 = 2, +0x10 = 7, +0x0 = 1, each behind dmb oshst, no other store to the mailbox; controls: the same test on a
  disassembly with the +0x1c/+0x18 offsets swapped fails, and * with the compare changed to 2 fails), vmlinux symbols, vmlinux and
  Image strings, and a vmlinux control-flow test (cpuidle_pause_and_lock in mcupm_lp_thread is reachable only through the
  boot-time read and msleep). vmlinux: handshake / deep_idle in .data, mbox3 in .bss (* control on 27z's vmlinux).
- FP/SIMD: 0 in mtk-mcupm-lp.o (encodings, 386 instructions) and 0 by simdscan.py; every changed object with code has the same
  count as 27z's (all 0) and 0 by simdscan.py; positive controls in the same run aes-neonbs-core.o 996, image 23's pre-fix
  mtk_drm_crtc.o 131 (* control: the equality test on a SIMD object vs a non-SIMD one fails).
- built-in: vmlinux.a = 27z's 4636 members + mtk-mcupm-lp.o; 4629 byte-identical to 27z's WITH debug info (same tree and obj
  dir), 9 differ, each explained: initramfs_data.o (cpio), configs.o (the .config payload is 7 bytes longer; the proc_ops tail,
  its relocations and kernel_config_data_end moved +8, checked entry by entry), version.o, version-timestamp.o, sys.o,
  module/main.o, firmware_loader/main.o (release / UTS_VERSION), fdt.o and idreg-override.pi.o (marker one byte shorter)
  (control: one flipped .text byte in a copy of sys.o fails). cpuidle-psci.o, dt_idle_states.o, timer-mediatek.o, mtk_wdt.o,
  mtk_drm_crtc.o, mtk_dsi.o, mediatek-cpufreq-mcupm.o, chopin-dtb.o byte-identical to 27z's. vmlinux symbol names = 27z's +
  the driver's + 3 linker erratum-843419 veneers (* control: ctl-27-vmlinux fails).
- modules: same file list as 27z's tarball, all 42 identical in every section except .modinfo release and the build-id
  (control: one flipped .text byte in a copy of panfrost.ko fails); modules.dep/alias/symbols/builtin/order = 27z's; builtin
  modinfo = 27z's + the 4 mtk_mcupm_lp parameter lines (* control: 27's modinfo fails).
Not shown: run time on hardware; vmlinux byte-level comparison with 27z (code moves; objects compared instead).
Verified (OBS build): everything in the check list above. Verified on hardware earlier, by hand (run 27z, Z15-Z18): the same four
writes move TASK_STA 1 -> 3 within 1 s; after them states 1-3 at runtime on all CPUs (30 s each) and s2idle in states 3 and 4
wake (SYST, RTC; power key in states 2 and 4). Assumed, not verified: (a) the handshake at about 1 s uptime behaves as the one
at 665 s did (the vendor does it at boot; MCUPM read TASK_STA 1 at 75 s on 27z); (b) states 1-3 left on for hours, with the
Debian desktop, GPU, Wi-Fi and USB host in use, do not hang (run 27z had 30-60 s per state in busybox, display on); (c) s2idle
with the default depth = state 3 (mcusysoff; state 4 stays off unless enabled) wakes on the power key (shown on 27z for states
2 and 4, for state 3 only by SYST and RTC); (d) no hotplug interaction (we never hotplug); (e) PWR_CTRL_EN 7 vs the stock
value (CM bit) does not matter. Escape hatches: mtk_mcupm_lp.deep_idle=0 in sysfs within the first 60 s, or
`echo 1 > /sys/devices/system/cpu/cpuN/cpuidle/stateM/disable` at any time; handshake=0 needs a rebuilt image because
CONFIG_CMDLINE_FORCE=y (the boot loader's command line is ignored). zmcupm.sh apply on 28 prints "TASK_STA is not 1: nothing
written" (expected).
Design point for the owner (not decided by this agent): s2idle uses the deepest ENABLED state; 28 keeps state 4 as it was
(disabled), so a plain `echo mem > /sys/power/state` after the gate sleeps in state 3 (mcusysoff). To make state 4 (SPM
suspend, stock's s2idle) the default too, either enable it at boot (stock leaves it enabled and keeps runtime away only by its
min-residency 0xffffffff us) or enable it only around suspend (PM notifier). Neither was done here.
Test plan on the handheld (busybox stage first, then Debian):
1. Flash 28 (owner go), install the g747cc0b27f57 tarball (rp4-fetch-mods). `uname -r` = 7.3.4-rp4pro-g747cc0b27f57, cmdline
   rp4pro=firstboot28; LK takeover lines and 0 underflow lines as on 27/27z; fpcheck -t 60 = 0 events (after the gate, with the
   states on: this also tests FP/SIMD state across CPU power-down).
2. `dmesg | grep rp4pro-mcupm` expected: "before: AP_READY 0 PWR_CTRL_EN 0 BUCK_MODE 0 ARMPLL_MODE 0 TASK_STA 0x1" (27z step 0
   values), "wrote ARMPLL_MODE 2, BUCK_MODE 2, PWR_CTRL_EN 0x7, AP_READY 1 (TASK_STA was 1)", "after: AP_READY 0x1 PWR_CTRL_EN
   0x7 BUCK_MODE 0x2 ARMPLL_MODE 0x2 TASK_STA 0x1 (or 0x3)", "MCUPM ready: TASK_STA 0x3, 1 s after the handshake", then at
   about 61 s "gate: ... TASK_STA 0x3" and "cpuidle: enabled cpuoff/clusteroff/mcusysoff: 24 states on 8 CPUs". Any "nothing
   written" / "not ready" line = stop, read `sh /tmp/zmcupm.sh`. The rp4-init "cpuidle cpu0: ... dis1" line at 1.4 s is
   expected (it prints before the gate).
3. `sh /tmp/zmcupm.sh` (read only): AP_READY 1, PWR_CTRL_EN 7, BUCK 2, ARMPLL 2, TASK_STA 3, as after step M on 27z.
4. cpuidle at idle: `for c in 0 4 7; do for s in 1 2 3 4; do d=/sys/devices/system/cpu/cpu$c/cpuidle/state$s; echo cpu$c
   $(cat $d/name) dis=$(cat $d/disable) usage=$(cat $d/usage) time=$(cat $d/time) rej=$(cat $d/rejected); done; done`, twice 30 s
   apart, idle: state1-3 disable 0 and usage/time growing, state4 disable 1 and usage 0; rejected < a few % (27z R1-R3 rates).
5. Idle temperature against 27z: same position, cable state and screen state, 5 min idle, per-second hottest CPU die sensor and
   fan level (as run25/31): 28 vs 27z (27z with the states off = the 27z default). Same in the Debian desktop idle. Expect lower
   die temperature on 28 (INF; not measured).
6. s2idle without manual steps (after 60 s, cable out, nothing written to cpuidle): `echo mem > /sys/power/state`, wake with the
   power key; display back, 0 underflow; `state3/s2idle/usage` +1 on all 8 CPUs. Then the RTC (ztest.sh with ZSYST=0) and the
   escape hatch: one boot with `echo 0 > /sys/module/mtk_mcupm_lp/parameters/deep_idle` written before 60 s -> "deep_idle=0:
   CPU-off idle states left disabled", states 1-3 disable 1.
7. Load and soak: a game or rp4-cpufreq-test run and 30+ min of desktop idle with Wi-Fi and USB on: no hang, clocks and
   fpcheck as on 27. Fallback 27z (dbae445b) or 27 (f305494f).

### Image 29 (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
29 = image 28 + an Android-like fan default + the stock board temperature sensor as a thermal zone (research/fan-thermal.md
d1). Branch rp4pro-boot29 (LOCAL ONLY, checked out in /Volumes/rp4build/wt-boot23z; series kernel/rp4pro-boot/patches-run23/29/
0001-0003) = rp4pro-boot28 (747cc0b27) + 3 commits, one untested hardware piece each:
- d0e5bc406 fan (drivers/hwmon/pwm-fan.c, mt6893-retroid-rp4pro-fan-pwm.dtsi, mt6893-retroid-rp4pro-gpu.dtsi, comment lines of
  mt6893-retroid-rp4pro.dts). DT: cooling-levels <0 77 140 255> -> <77 128 191 255> (state 0 = QUIET 30 %, the boot duty); the
  50/60/70 C active trips + maps on cpu-big0..3 and gpu0/1 replaced by ONE trip-fan-emergency per zone (90000 mC, hysteresis
  20000 = released below 70 C, "active") mapped <&fan 3 3> (255). The 82/90/96 C passive, 85 C GPU passive, hot 95 and critical
  110 trips are untouched (the dtb check proves it). pwm-fan: duty = max(pwm1, cooling floor) (see "why" below).
- 398ef488c board zone (mt6893-retroid-rp4pro-thermal.dtsi only): &auxadc compatible "mediatek,mt6893-auxadc",
  "mediatek,mt8173-auxadc" + clocks <&infracfg_ao CLK_INFRA_AO_AUXADC> (26); new node /thermistor-board (ntc_thermistor
  "murata,ncp03wf104", io-channels <&auxadc 0>, pullup-uv 1800000, pullup-ohm 100000, pulldown-ohm 0, NTC to ground,
  #thermal-sensor-cells 0); new zone /thermal-zones/board-thermal (polling-delay 5000, polling-delay-passive 0, no trips, no
  cooling maps). Zone type in sysfs: "board-thermal" (as "cpu-big0-thermal" etc.).
- 71791cde8 rp4pro_29.config = rp4pro_28.config's CONFIG lines with the marker firstboot29 + CONFIG_MEDIATEK_MT6577_AUXADC=y
  (was =m) + CONFIG_SENSORS_NTC_THERMISTOR=y (was not set): built in, so the zone exists in the busybox stage.

How pwm-fan + the thermal core behave (read in the tree: drivers/hwmon/pwm-fan.c, drivers/thermal/gov_step_wise.c,
thermal_helpers.c, thermal_core.c; OBS from source, not run):
- Probe: pwm-fan sets cooling-levels[max] (255, regulator GPIO18 on) and cooling state = max (upstream, kept). When the cooling
  device binds to a zone (at its own registration or the zone's, whichever is later), the core runs the zone once: step_wise
  sees the new instance uninitialized and below its trip -> THERMAL_NO_TARGET, marks the cdev for update, __thermal_cdev_update
  takes the max target over all instances (none -> 0) and calls set_cur_state(0). So: full for a moment at probe, then 77.
  If no zone ever binds (LVTS missing), the fan stays at 255 (upstream behaviour, now also not lowerable by pwm1: see below).
- Upstream conflict (why the driver change): a pwm1 write runs set_pwm and pwm_fan_update_state, i.e. it also MOVES the cooling
  state. step_wise only re-applies a target when the target changes (thermal_cdev_update checks cdev->updated), so (a) during an
  emergency a userspace write (e.g. a SMART loop writing 77) would drop the fan from 255 and the kernel would not restore it
  until the trip cleared and crossed again; (b) when the trip clears, set_cur_state(0) writes cooling-levels[0] = 77, losing the
  user's level (128 / 182 / 0). Both pieces cannot hold with upstream pwm-fan and a bound cooling device.
- 29's design (keeps both): ctx->user_pwm = the last pwm1 write (starts at cooling-levels[0] = 77); the cooling state belongs to
  the thermal core only (pwm1 writes and pwm1_enable no longer touch it); duty = user_pwm when the state is 0, max(user_pwm,
  cooling-levels[state]) otherwise. Result: below 90 C userspace owns the fan completely (0..255, the kernel never writes it,
  because no instance target ever changes); above 90 C on any of the 6 zones the duty is at least 255 and a pwm1 write is only
  stored; below 70 C (and a falling sample) the state returns to 0 and the duty returns to the stored pwm1 value. pwm1 reads the
  duty actually applied (255 during an emergency). pwm1_enable keeps the upstream meaning: 0 = hard off (also over the floor),
  3 = PWM and GPIO18 off while the duty is 0 (an emergency still powers the fan on), 1 = probe default. The cooling device's
  cur_state (sysfs) stays writable: 1 = floor 128, 2 = floor 191. dmesg at probe: "rp4pro: duty = max(pwm1, cooling floor),
  pwm1 77 at boot, full until a thermal zone binds".
- step_wise detail: once crossed, the trip threshold is 90 - 20 = 70 C; target 3 holds while T >= 70 C, and also below 70 C until
  a sample with a falling trend (get_tz_trend), i.e. normally the next 1 s poll.

Board sensor sources (what is verified and what is assumed):
- OBS (stock fw 167): live.dts tboard_thermistor1 io-channels <auxadc 0> (compatible mediatek,mtboard-thermistor1 = mtk_ts_bts.c);
  stock auxadc@11001000 compatible mediatek,mt6768-auxadc, clocks <infracfg_ao_clk 0x1a>; dmesg "mtkts_bts_prepare_table
  table_num=7" at 3.57 s and again by thermal_manager at 11.66 s; dmesg "mt6577-auxadc 11001000.auxadc: failed to get mtk_efuse
  device" = stock reads the AUXADC WITHOUT efuse calibration. Stock config CONFIG_MACH_MT6893=y.
- EXT (werunplugged/UP01-Kernel kernel-4.19, read today via gh api, copies only in the scratchpad): thermal/Makefile picks
  PDIR=mt6893 for CONFIG_MACH_MT6893; thermal/mt6893/inc/tmp_bts.h: BTS_RAP_PULL_UP_R 100000, PULL_UP_VOLTAGE 1800, NTC_TABLE 7
  "NCP15WF104F03RC(100K)", ADC channel AUX_IN0 (0). CORRECTION to fan-thermal.md (a)/(d1.4): the 390 kOhm there comes from
  thermal/mt6885/inc/tmp_bts.h, which this stock kernel does not build; 29 uses 100 kOhm. thermal_manager rewrites the
  parameters at boot through /proc/driver/thermal/tzbts_param (mtkts_bts_param_write: PUP_R, PUP_VOLT, OVER_CRITICAL_L,
  NTC_TABLE); its value comes from an obfuscated .tp file: UNK. mtk_ts_bts.c: R = Rpu * V / (Vpu - V) (= ntc_thermistor's
  ground-connected formula with pulldown 0). Stock 4.19 mt6577_auxadc.c: full range 1500 mV / 4096 (= mainline), mt6768 ->
  mt6765_compat (no global-idle poll, calibration on but efuse missing).
- Verified in the tree: ntc_thermistor's NCPxxWF104 table (34 points, -40..125 C every 5 C) equals the vendor table 7 at every
  one of those points (script compare); the mainline binding mediatek,mt2701-auxadc.yaml pairs "mediatek,mt6893-auxadc" with
  the "mediatek,mt8173-auxadc" fallback (mt8173_compat: global-idle poll of AUXADC_CON2, no calibration); CLK_INFRA_AO_AUXADC =
  26 = stock's 0x1a, gate INFRA_AO1 bit 10 from clk26m in clk-mt6893-infra_ao.c (mt6893.dtsi carried a vendor-numbered 0x25);
  hwmon registers the NTC's temp1 as thermal sensor of the zone (HWMON_C_REGISTER_TZ, of_node = /thermistor-board); a zone
  without trips is legal (thermal_of_trips_init returns none) and is still polled (monitor_thermal_zone uses polling-delay).
- Assumed: (a) the 100 kOhm pull-up (vs 390 kOhm or a thermal_manager value); (b) the exact part: NCP15WF104F03RC per the vendor
  default, i.e. 100 kOhm at 25 C, B25/50 4250 K (the table is the same for any NCPxxWF104); (c) the mt8173 data (CON2 idle poll)
  works on MT6893 as the binding says (stock used the mt6765 data without that poll); (d) channel 0 wiring as on stock (stock DT
  says so); (e) no calibration error worth noting (stock had none either).
- Expected readings (DER from the formula, 1.8 V, 100 kOhm): 25 C -> 900 mV, 35 C -> 697 mV, 45 C -> 523 mV, 60 C -> 329 mV. If the
  real pull-up were 390 kOhm, a 35 C board would read 251 mV and the zone would show about 68 C; if the real pull-up were 100 kOhm
  and we had used 390 kOhm, the zone would show about 7 C. So the idle reading alone tells which is right (test 4).

Decompiled DT diff (28 -> 29), normalized (phandle numbers replaced by the target path where dtc renumbered them; full file
research/captures/run28/dt29.diff, 200 +/- lines; the raw dtc -O dts diff, 298 lines, is out-rp4pro/dt29-raw.diff). Same block
for cpu-big1..3 and gpu0/1 as shown for cpu-big0:
```
 /auxadc@11001000 {
-	compatible = "mediatek,mt6768-auxadc";
+	compatible = "mediatek,mt6893-auxadc", "mediatek,mt8173-auxadc";
-	clocks = <&/infracfg_ao@10001000 0x25>;
+	clocks = <&/infracfg_ao@10001000 0x1a>;
 /pwm-fan {
-	cooling-levels = <0x0 0x4d 0x8c 0xff>;
+	cooling-levels = <0x4d 0x80 0xbf 0xff>;
+/thermal-zones/board-thermal {
+	polling-delay-passive = <0x0>;
+	polling-delay = <0x1388>;
+	thermal-sensors = <&/thermistor-board>;
+};
-/thermal-zones/cpu-big0-thermal/cooling-maps/map-fan-{low,mid,full}  (<&/pwm-fan 1 1>, <2 2>, <3 3>)
+/thermal-zones/cpu-big0-thermal/cooling-maps/map-fan-emergency {
+	trip = <&/thermal-zones/cpu-big0-thermal/trips/trip-fan-emergency>;
+	cooling-device = <&/pwm-fan 0x3 0x3>;
-/thermal-zones/cpu-big0-thermal/trips/trip-fan-{low,mid,full}  (50000 / 60000 / 70000, hysteresis 5000, active)
+/thermal-zones/cpu-big0-thermal/trips/trip-fan-emergency {
+	temperature = <0x15f90>;	(90000)
+	hysteresis = <0x4e20>;		(20000)
+	type = "active";
+/thermistor-board {
+	compatible = "murata,ncp03wf104";
+	io-channels = <&/auxadc@11001000 0x0>;
+	pullup-uv = <0x1b7740>;		(1800000)
+	pullup-ohm = <0x186a0>;		(100000)
+	pulldown-ohm = <0x0>;
+	#thermal-sensor-cells = <0x0>;
```
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run29.sh'` = build23z2.sh 29 (new case, USB=1, K=wt-boot23z, O=obj-23z
rebuilt in place) + pack16.sh 29 obj-23z initramfs-tiny.cpio + check23z2.sh 29 (new case + Z29 block). This run executed the
same steps separately: build + pack -> out-rp4pro/build29-run.log, build29.log; check -> check29.log (copy in
research/captures/run28/check29.log); controls29.sh -> controls29.log (copy there too). Controls of the 28 build saved first by
save-ctl-28.sh (ctl-28-config/-board.dtb/-modules.builtin.modinfo/-mtk_drm_crtc.o/-mtk_dsi.o/-vmlinux/-System.map/
-vmlinux.a.list, ctl-28-builtin/ 4639 files; sums ctl-28.sha256 incl. Image-28.gz, initramfs-28.cpio, boot-rp4pro-28.img
43ebbbd4, and ctl-28-builtin.sha256). obj-23z now holds 29: check23z2.sh 28 can no longer be rerun; boot-rp4pro-28.img,
Image-28.gz and 28's tarball are untouched. No new compiler or dtc warning (the dtc warnings are the old mt6893.dtsi ones).
Scripts copied to kernel/rp4pro-boot/ (build23z2.sh, check23z2.sh, run29.sh, save-ctl-28.sh, controls29.sh).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-29.img sha256 13c44f7dc1dbae80c272de1575fb63148fef9b0455cb5b26b93735e353b3b843
  (18100224 B, rel 7.3.4-rp4pro-g71791cde83d8); kernel 0x110e316 + ramdisk 0x5a = 17884016 B = 17.056 MiB (8330384 B under
  25 MiB, 9378960 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g71791cde83d8.tar.gz (4067102 B) sha256
  daddd73cedbb7cc9470f47b46f13ad467f7b657cc4418b0ba74717cce38cee37, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check29.log, "== 29 checks PASS"; its 6 FAIL mentions are the built-in controls failing as they should):
all common check23z2.sh checks (as for 28) plus the Z29 block, each new test with a control that must fail (in the check, or
* in controls29.log by controls29.sh: 15 of 15 controls failed as they should):
- release = HEAD 71791cde83d8, tree clean, differs from 26/26z/27/27z/28; branch = rp4pro-boot28 + exactly the three named
  commits, commit 1 = the 4 fan files, commit 2 = thermal.dtsi only, commit 3 = rp4pro_29.config only (control: base
  rp4pro-boot27z fails); rp4pro.dts changes comment lines only (*); gpu.dtsi removes only fan trip / map lines and adds only the
  emergency ones (* x2); fragment = 28's + the two lines (*); exported series = the commits by patch-id (*).
- .config = ctl-28.config except CONFIG_CMDLINE (marker), INITRAMFS_SOURCE, MEDIATEK_MT6577_AUXADC m -> y,
  SENSORS_NTC_THERMISTOR not set -> y, nothing added or removed (control: ctl-27z.config fails); Image cmdline = Image-28.gz's
  with the marker (*); cpio = 28's except VARIANT (*).
- dtb: structured compare of ctl-28-board.dtb and the new one (dt29.py: every node and property equal except the listed
  changes; a differing cell is accepted only if both values are phandles of nodes with the same path; 22 properties differ only
  that way); removed exactly the 36 fan trip / map nodes, added exactly the 12 emergency nodes + thermistor-board + board-thermal
  with their exact values, changed exactly cooling-levels and auxadc compatible / clocks; in the new tree the only active trips
  and fan maps are the six emergency ones (controls: 28's dtb as the new one fails; 29's dtb with cpu-big0's 82 C passive trip
  changed by 1 mC fails).
- new code present 7 of 7 in this build and 0 of 7 in the 28 build (ctl-28-*, Image-28.gz): the probe log string in pwm-fan.o,
  vmlinux and Image; the max() as csel ..., hs in pwm_fan_set_cur_state and in pwm_fan_write (pwm_fan_apply and __set_pwm are
  inlined; 28's object has no csel in either; controls: the same test with the csel replaced by mov in set_cur_state fails,
  * and in pwm_fan_write fails); mt6577_auxadc + ntc_thermistor in builtin modinfo with their of: aliases; the match strings and
  "Thermistor type: %s successfully probed." in vmlinux.
- FP/SIMD: 0 in pwm-fan.o (1133 instructions), mt6577_auxadc.o (432), ntc_thermistor.o (398) by encodings and by simdscan.py;
  every changed object with code has the same count as 28's (all 0); positive controls in the same run aes-neonbs-core.o 996,
  image 23's pre-fix mtk_drm_crtc.o 131 (* control: the equality test on a SIMD object vs 28's pwm-fan.o fails).
- built-in: vmlinux.a = 28's 4637 members + mt6577_auxadc.o + ntc_thermistor.o (*control: 27z's list fails); 4627 members
  byte-identical to 28's WITH debug info, 12 differ, each explained: pwm-fan.o (commit 1), chopin-dtb.o (.rodata = exactly the
  new dtb; control: naming 28's dtb as 29's fails), .vmlinux.export.o (only .modinfo + 55 alias strings of the two newly built-in
  drivers and the renumbered __UNIQUE_ID_modinfo symbols; * control: one flipped __ksymtab_strings byte fails), initramfs_data.o,
  configs.o, version.o, version-timestamp.o, sys.o, module/main.o, firmware_loader/main.o, fdt.o, idreg-override.pi.o (control:
  one flipped .text byte in a copy of sys.o fails). Byte-identical to 28's: mtk-mcupm-lp.o, cpuidle-psci.o, dt_idle_states.o,
  timer-mediatek.o, mtk_wdt.o, mtk_drm_crtc.o, mtk_dsi.o, mediatek-cpufreq-mcupm.o, thermal_core.o, thermal_of.o,
  gov_step_wise.o, thermal_helpers.o, hwmon.o, pwm-mediatek.o. vmlinux symbol names = 28's minus 2 (pwm-fan's initcall name, one
  linker veneer) plus 36 defined in the three objects or veneers (* control: ctl-27z-vmlinux fails).
- modules: same file list as 28's tarball, all 42 identical in every section except .modinfo release and the build-id (control:
  one flipped .text byte in a copy of panfrost.ko fails); modules.dep/alias/symbols = 28's; modules.builtin = 28's + the two
  drivers, modules.order = 28's without mt6577_auxadc (* x2: 28's copies with a line removed fail); builtin modinfo = 28's + 65
  lines, all mt6577_auxadc.* / ntc_thermistor.* (* control: 27z's modinfo fails).
Not shown: anything at run time; whether the AUXADC returns sane values on this SoC; vmlinux byte-level compare (objects compared
instead).
Test plan on the handheld (busybox stage first, then Debian; HW = hwmon of pwm-fan: `for h in /sys/class/hwmon/hwmon*; do echo
$h $(cat $h/name); done`, name "pwmfan"; NTC hwmon name "ncp03wf104"):
1. Flash 29 (owner go), install the g71791cde83d8 tarball. `uname -r` = 7.3.4-rp4pro-g71791cde83d8, cmdline rp4pro=firstboot29;
   LK takeover lines, 0 underflow, rp4pro-mcupm lines as on 28; fpcheck -t 60 = 0 events.
2. Fan at boot: `dmesg | grep -i 'pwm-fan\|rp4pro: duty'` -> "rp4pro: duty = max(pwm1, cooling floor), pwm1 77 at boot, full until
   a thermal zone binds"; `cat $HW/pwm1` = 77, `cat $HW/pwm1_enable` = 1; cooling device: `grep . /sys/class/thermal/cooling_device*/type`
   -> the "pwm-fan" one, its cur_state 0, max_state 3; listen: a quiet steady fan from the first seconds (a short full-speed
   burst at probe is expected). Zones: `for z in /sys/class/thermal/thermal_zone*; do echo $(cat $z/type) $(cat $z/temp); done`:
   cpu-big0..3 and gpu0..1 each have exactly one active trip (trip_point_N_type "active", temp 90000, hyst 20000).
3. pwm1 writes hold below 90 C: write 0, 77, 128, 182 in turn, each held 60 s idle and 60 s under fpcheck (or a game), logging
   every second `cat $HW/pwm1`, the hottest cpu-big / gpu zone and cooling_deviceN/cur_state: pwm1 must stay at the written value
   and cur_state 0 the whole time while every zone stays < 90 C (the 82 C passive trip should hold the die below 90). Also `echo 3
   > $HW/pwm1_enable` after pwm1 0: fan silent, GPIO18 off. Restore `echo 1 > pwm1_enable; echo 77 > pwm1`.
4. Board zone: `cat /sys/class/thermal/thermal_zone*/type | grep -n board` -> "board-thermal"; its temp every 5 s; raw voltage
   `cat /sys/bus/iio/devices/iio:device*/in_voltage0_input` (mV; the AUXADC's IIO device name 11001000.auxadc). At idle, cool
   handheld, screen on: board should read a few C under the die zones (stock 34.3 vs mtktscpu 36.5) and change slowly (tens of
   seconds) under fpcheck. Check the pull-up: R = 100000 * mV / (1800 - mV); if the zone shows ~60-70 C at idle while the dies
   show ~40, the pull-up is 390 kOhm (rebuild with pullup-ohm 390000); if it shows below ~15 C, the opposite. dmesg must not show
   "wait for auxadc idle time out" / "data ready time out" (would mean the mt8173 data is wrong for this AUXADC: switch the DT to
   the stock-equivalent mt6765 data). Log board, cpu-big0, gpu0 every 5 s for 5 min idle then 5 min under load.
5. Emergency trip: hard to reach on purpose (82/90 C passive trips hold the die). Option A (no heat needed): lower one trip at run
   time: trip temperatures from DT are writable as root (thermal_of sets THERMAL_TRIP_FLAG_RW_TEMP; hysteresis is read-only):
   find the zone of cpu-big0 and its active trip index N, with pwm1 at 0 write a value 5 C under the zone temp (e.g. `echo 35000 > trip_point_N_temp`): within a poll (1 s)
   pwm1 reads 255, cur_state 3, fan full; `echo 77 > pwm1` during it: pwm1 stays 255; restore `echo 90000 > trip_point_N_temp`
   (threshold back to 70 C): after the next falling sample (a few s) pwm1 reads 77 (the stored value), cur_state 0. Option B:
   fpcheck with the fan off and see whether any zone reaches 90 C (then same observations, release below 70 C).
6. Soak: 30+ min game / desktop: no fan on/off cycling by itself; pwm1 changes only when userspace writes it; fallback 28 (43ebbbd4).

### Image 28w (2026-12-05, UFS write-proof build agent; built + checked, NOT flashed, nothing pushed)

Purpose: PLAN.md 3 step 2, the internal-storage WRITE proof without data loss (owner ruling 12-04: no wipe, Android's
data stays). 28w = image 28 + exactly ONE write window compiled into the UFS RO lock, chosen so that nothing is at risk:
GPT partition init_boot_a (all zeros, unused: FINDINGS D10), not boot_b (stock Android = our recovery path).

Target (two independent sources, both checked by check23w.sh):
- LUN 2 (user-data LU; read-only runs UFS1/run25: sdc = hctl 0:0:0:2, "LU 2: enable 2 boot_lun_id 0" so the guard's
  LU check admits it), 4096-byte LBAs 206080..208127 (2048 blocks, 8 MiB), partition 32.
- Source 1: GPT dump dumps/fw167/gpt.bin (header + entry-array CRC valid; gpt_backup.bin identical) entry 32
  "init_boot_a" first 206080 last 208127. Source 2: mtkclient dump log dumps/fw167/mtkclient-r-boot-attempt2.log
  "Dumped sector 206080 with sector count 2048 as init_boot_a.bin". Cross-checks: adb list sdc32 = init_boot_a, size
  8388608; mainline capture ufs1/02 places boot_a at 1386496/8 = 173312 and boot_b at 314624, = the same GPT dump.
  Neighbours: vendor_boot_a ends at 206079, dtbo_a starts at 208128.
- Content: both dumps (mtkclient init_boot_a.bin, adb init_boot_a.img) and sha256-device.txt = 8 MiB of zeros
  (2daeb1f3...3e74). The device content today is NOT known until the script's read step (it re-checks before writing).

Kernel: branch rp4pro-boot28w in wt-boot23u (local only; origin is PUBLIC MT6891-Mainline: never push) =
rp4pro-boot28 747cc0b27 + 2 commits, patches kernel/rp4pro-boot/patches-run23/28w/:
- 11b6dd6ef scsi: ufs: core: rp4pro: one compiled-in write window for the write proof (init_boot_a): new bool
  SCSI_UFS_RP4PRO_WRITE_WINDOW (depends on SCSI_UFS_RP4PRO_RO_LOCK, default n). With it the lock in ufshcd_core_init()
  still forces wp_guard=1 / conservative_pm=1 and ignores every cmdline / modprobe value, but sets wp_lun=2,
  wp_first_lba=206080, wp_last_lba=208127 (constants in the source, not parameters) and logs "rp4pro ro lock: write guard
  locked on, ONE write window: LUN 2 LBA 206080..208127 (init_boot_a), all else refused". Without the option the code is
  18u's lock. Nothing else in the guard changed: WRITE(10)/(16) only wholly inside the window on LUN 2; SYNCHRONIZE CACHE
  only on LUN 2; every other opcode / LBA / LU, every query and descriptor write (except the 3 volatile ones), raw UPIU and
  system suspend stay refused. Consequence (by design, DER from the guard code): MODE SENSE no longer sets WP for LUN 2, so
  sdc is rw at disk level and sd may enable the write cache there; boot LUs stay WP.
- 8785a3130 marker firstboot28w: rp4pro_28w.config = 28's CONFIG_CMDLINE with the marker + the option; applied AFTER
  rp4pro_ufs_mod.config (the option depends on the RO lock that fragment sets).
- rp4-ufs-ro (unchanged, in the initramfs) REFUSES this kernel by design: its lock check wants wp_lun=-1, so it unloads
  and stops before the host starts. The write proof uses its own loader (tools/ufs/ufs-wproof.sh).

Build (scripts copied to kernel/rp4pro-boot/; build23z2.sh / check23z2.sh untouched, another agent extends them):
1. run28r.sh: obj-23u (held image 27) rebuilt to 28 = build23w.sh 28r (branch rp4pro-boot28 in wt-boot23u, same marker,
   embeds initramfs-28.cpio itself after a content compare; outputs never overwrite 28's: tarball in mods-28r/) +
   save-ctl-28r.sh (ctl-28r-*: config, dtb, builtin modinfo, Image, vmlinux, System.map, ufshcd.o, 4639 built-in objects,
   1647 unstripped modules; sums ctl-28r*.sha256). 28r Image = Image-28 except 52 bytes, all in the UTS_VERSION strings
   and build-id notes. obj-23u no longer holds 27 (27's controls are ctl-27-*).
2. run28w.sh = build23w.sh 28w (obj-23u rebuilt in place from 28r: only ufshcd.o and the release / marker objects
   recompiled) + pack16.sh 28w obj-23u initramfs-tiny.cpio + check23w.sh 28w. Logs out-rp4pro run28r.log, run28w.log,
   build28w.log, check28w.log.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-28w.img sha256 bb5e0c38771559a69d94fd9e5f2131e2398d80f6e8babd3bef76b12340a3ea8c
  (18096128 B, rel 7.3.4-rp4pro-g8785a3130ba6); kernel 0x110d43a + ramdisk 0x5a = 17880212 B = 17.052 MiB (8334188 B
  under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g8785a3130ba6.tar.gz (4066202 B) sha256
  bc653e183cbda7c963e38a5f6bd731ffd3d8e933fab042c7be48d2333ab2b96d, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (check28w.log "== 28w checks PASS"; the 3 "FAIL" strings in it are control outputs): all common checks of
check23z2.sh (as committed with 28) plus the 28w block, every new test with a control that must fail it: 28r = image 28
(control Image-27z fails, on size); branch = 28 + the 2 named commits (control base 27z fails); Kconfig = one new bool
depending on the lock; ufshcd.c = one hunk inside ufshcd_core_init, constants once, no other guard assignment (controls:
diff with 206079, diff with an extra wp_lun assignment); window = GPT entry 32 (control: mutated GPT copy) and the mtkclient
line, dumps all zeros; fragment (control 27z's), build order, patches by patch-id; .config = 28's except marker / cpio path
+ the option (control 27z's); cmdline = 28's + marker, no ufshcd_core param (control: cmdline + param); cpio = 28's except
VARIANT (control 27z's); dtb and builtin modinfo = 28's (controls 27's); vmlinux.a = 28r's except image 28's explained 9,
those with code identical function by function and executable sections byte-identical, config / cpio payloads checked
(control: flipped byte in a sys.o copy); window decoded from the disassembly (tools/ufs/wpstores.py): the only stores to
the guard parameters in ufshcd.o and the shipped ufshcd-core.ko are wp_lun=2, first=0x32500, last=0x32cff (+ guard/pm = 1);
28r's ufshcd.o and 28's / 28r's shipped ko show -1 / 0 / 0 and fail; window string present, "no write window" absent
(reverse in 28 / 28r); every ufshcd-core function except the module init = 28r's and image 28's (tools/ufs/funccmp.py;
control: flipped byte in ufshcd_queuecommand found); 41 other modules = 28r's and image 28's except .modinfo release and
build-id (control: flipped panfrost byte); FP/SIMD 0 in ufshcd.o / ufshcd-core.ko / changed objects (positive controls
aes-neonbs-core.o 996, image 23's mtk_drm_crtc.o 131; simdscan.py agrees); the script's constants = the kernel's;
ufs-sgw rebuilds identical, static aarch64, verdict selftest 0 mismatches.

Device test tools (push with tools/acm/acmpush.py; nothing goes in the image):
- tools/ufs/ufs-wproof.sh (busybox sh). `check` = steps 0-2, writes NOTHING; `run` = all steps, first FAIL stops it:
  0 marker firstboot28w + helper + modules; 1 load like rp4-ufs-ro (same order, same ufs-ro.sh sweep, but with
  UFS_RW_PARTLABEL=init_boot_a, and the parameter check wants the 28w window), lock + probe lines show the window, no SCSI
  refusal; 2 read-only identify: LUN 2 disk size 249921536, 4 KiB blocks, boot LUs ro, init_boot_a = partition 32, start
  206080, 2048 blocks, neighbours adjacent, every other partition ro=1, init_boot_a sha256 = 8 MiB zeros (else STOP),
  before-hashes of vendor_boot_a, dtbo_a (vs the dumps), both boot LUs, the neighbour blocks, LBA 1023 of both boot LUs
  (must be zero, as in the dumps); 3 guard: O_DIRECT writes of each block's OWN bytes to LBA 206079, 208128 and
  208127+208128 (straddle) through /dev/sdc: each EIO + exactly one "write guard: refused opcode 0x2a to LUN 2", content
  unchanged; SG_IO WRITE(10) of LBA 1023's own (zero) bytes to LUN 0 and LUN 1 (ufs-sgw): DATA PROTECT/27 + one refused
  line each; total 5; 4 step a: first NA (4) MiB and last 1 MiB (ends at LBA 208127) read, written back (O_DIRECT, fsync),
  sync, drop caches, read back equal; 5 step b: NB (4) MiB per-block pattern at +1 MiB (block 0 stays zero), read back
  equal, whole partition = zeros + pattern, then zeros back: whole partition = zero image; on a failure after the pattern
  went out it writes zeros back before exiting; 6 final: neighbours, boot LUs, init_boot_a unchanged / zero, 5 refused
  lines, no new UFS / sd error line after step 3. The expected probe-time query refusals (idn 0x03, RTC idn 0x0f) are not
  counted.
- tools/ufs/ufs-sgw.c -> /Volumes/rp4build/out-rp4pro/ufsw/ufs-sgw (static aarch64, sha256 be88b6310d66758c...): reads a
  block, sends one SG_IO WRITE(10) of those same bytes; exit 0 only for DATA PROTECT / ASC 0x27, 1 if the write completed.
- Dry runs (OrbStack VM, tools/ufs/mock/run-mock.sh: fake sysfs / dev from the fw167 dumps, mock dd that acts as the
  guard): pass case ALL PASS; broken guard -> FAIL 3, corrupting write path -> FAIL 5 + zeros restored, non-zero
  init_boot_a -> FAIL 2, no window (image 28) -> FAIL 1, partition one block off -> FAIL 2, abort line during writes ->
  FAIL 4 (out-rp4pro/ufsw/mock-*.txt). Run by dash with the busybox applets (busybox sh would bypass the mocks).

What the owner must approve (device writes; each needs the owner's go at that moment):
(a) flashing 28w to boot_a (as every image); (b) `run` of the script = writes to the internal drive: same-bytes and
pattern writes inside init_boot_a, and the 5 refused write attempts outside it (same bytes, aimed at the last block of
vendor_boot_a, the first block of dtbo_a, and LBA 1023 of each boot LU = the preloader LUs; refused by the guard, would
change nothing even if not). `check` writes nothing and can run first without a go beyond the flash.
Exact device steps:
1. Flash 28w (owner go): `mtk w boot_a boot-rp4pro-28w.img` as in TESTING s3; boot; `uname -r` =
   7.3.4-rp4pro-g8785a3130ba6, `grep -o 'rp4pro=firstboot28w' /proc/cmdline`. Do NOT run rp4-ufs-ro (it refuses 28w).
2. usbnet ecmlog + acmklog.py (klog.txt into research/captures/runNN/), rp4-fetch-mods (g8785a3130ba6 tarball).
3. Push: `python3 tools/acm/acmpush.py tools/ufs/ufs-wproof.sh /tmp/ufs-wproof.sh` and
   `python3 tools/acm/acmpush.py /Volumes/rp4build/out-rp4pro/ufsw/ufs-sgw /tmp/ufs-sgw` (compare the printed sha256s).
4. `sh /tmp/ufs-wproof.sh check 2>&1 | tee /tmp/ufsw-check.txt`: expect PASS 0, 1, 2 and "check mode: nothing was
   written". Copy it to the capture. Stop here on any FAIL.
5. Owner go for the writes, then `sh /tmp/ufs-wproof.sh run 2>&1 | tee /tmp/ufsw-run.txt`: expect PASS 3-before, 3-after,
   3-straddle, 3-lun0, 3-lun1, 3, 4-head, 4-tail, 4, 5-pattern, 5, 6 and "ALL PASS". Save /tmp/ufsw-run.txt and dmesg.
6. fpcheck -t 60 = 0; reboot, flash back 28 (or keep 28w only for this test), and on the next boot of 28 (rp4-ufs-ro, read
   only) init_boot_a must still hash 2daeb1f3...3e74 and the UFS2 reference partitions must still match.
Recovery if anything is off: init_boot_a is restorable from the Mac with mtkclient (`mtk w init_boot_a
dumps/fw167/init_boot_a.bin`, 8 MiB zeros); boot_b (stock) is untouched; boot_a back to 28 (43ebbbd4) as usual.
Verified (OBS build): the check list above, the mock dry runs, busybox dd O_DIRECT + seek_bytes on a 4 KiB loop device.
Assumed, not verified on hardware: (a) the device's init_boot_a is still all zeros (dump of 12-02; the script re-checks
before writing); (b) a DATA PROTECT completion from the guard reaches userspace as EIO through sd + O_DIRECT (DER:
scsi_result_to_blk_status -> BLK_STS_IOERR) and SG_IO returns it as status 0x02 with fixed sense 7/27 (DER from
scsi_build_sense); (c) LK does not read init_boot_a when it is zero and is not affected by a transient pattern at +1 MiB
(block 0 is never written non-zero; a crash mid-step-b leaves a pattern there until zeros are written back); (d) with
LUN 2 not WP, sd enables the device write cache and SYNCHRONIZE CACHE (allowed on LUN 2) flushes it on fsync; (e)
nothing else in busybox / the kernel writes to sdc while it is rw at disk level (the host guard refuses it anyway).

### Image 29i (2026-12-05, build agent; built + checked, NOT flashed, nothing pushed)
29i = image 29 + ONLY the i2c3 bus enabled so the second charger, SGM41513 at 0x1a, can be READ from userspace (research/
charging.md s3 "step 0"). Branch rp4pro-boot29i (LOCAL ONLY, checked out in /Volumes/rp4build/wt-boot23z; series kernel/
rp4pro-boot/patches-run23/29i/0001-0002) = rp4pro-boot29 (71791cde8) + 2 commits:
- d618f3e9f mt6893-retroid-rp4pro.dts only, 50 lines added, 0 removed: `&pio { i2c3_pins: pins-bus pinmux <0xa001>, <0xa101>
  (GPIO160 SCL3 / GPIO161 SDA3, function 1), bias-pull-up = <MTK_PULL_SET_RSEL_011>, drive-strength-microamp = <1000> }` and
  `&i2c3 { status "okay"; clock-frequency 100000; clocks = <&imp_iic_wrap_e CLK_IMP_IIC_WRAP_E_AP_I2C3>, <&infracfg_ao
  CLK_INFRA_AO_APDMA>, <&infracfg_ao CLK_INFRA_AO_I2C3>; clock-names "main", "dma", "arb"; pinctrl default }`. NO child node,
  no compatible, no reg, nothing about GPIO127 (nCE) or GPIO5 (nINT): both stay exactly as in 29 (not configured by our DT).
- c1d17ddc0 rp4pro_29i.config = rp4pro_29.config's CONFIG lines with the marker firstboot29i, nothing else. CONFIG_I2C_CHARDEV=y
  is already in rp4pro_defconfig (built in, /dev/i2c-N exists in busybox and Debian; nothing new in the tarball).

Why these values (OBS unless tagged):
- Clocks: stock's i2c3 node (live.dts:8392) uses <imp_iic_wrap_e 0> as "main" and infracfg_ao APDMA as "dma"; mainline MT8192
  i2c3 does the same (EXT, mt8192.dtsi). mt6893.dtsi had infra_ao I2C3 (8) as main. Both gates are now held on during a
  transfer (wrap_e as main, infra_ao I2C3 as the optional "arb" clock, which i2c-mt65xx only enables/disables with the
  others); both have parent i2c_sel, so the SCL rate computation is the same. Which gate really gates the block: UNK.
- Pins: the preloader gpio_init table (stock-image/dtbo/dtbo_a_0.dts:2170, tuple = pin, mode, dir, dout, pullen, pullsel, x;
  field order cross-checked on GPIO20/21/204/205, touch.md T5) sets GPIO160/161 to mode 1 + pull-up; stock has no pinctrl
  state for i2c3. Claimed explicitly with the i2c0 pad recipe (same PU_PD_RSEL + DRV_ADV pad type, pinctrl-mt6893.c), so a
  pinconf state does not clear DRV_ADV (touch.md U1).
- 100 kHz instead of stock 400 kHz: reads only, most margin (SGM41513 supports 100 and 400 kHz, datasheet PDF p.32).

Does enabling the bus write anything to a device? (source read in the tree; OBS from source, not run)
- i2c-mt65xx probe: ioremap, clocks, mtk_i2c_init_hw = controller registers only (soft reset, IO config open drain, timing,
  EXT_CONF), no START on the bus; then i2c_add_adapter. No bus recovery, no "vbus" regulator.
- i2c core registration: of_i2c_register_devices finds no child node; no board info on DT arm64; i2c_detect (class-based
  auto-detect) returns at `if (!(adapter->class & driver->class))` because i2c-mt65xx sets no adapter class (the check greps it,
  control: the same grep finds i2c-i801's). Other scanners in the tree: chromeos_of_hw_prober only runs on google,* machines;
  i2c_register_spd only from x86 SMBus drivers. i2c-dev creates /dev/i2c-N without bus traffic.
- No charger driver can bind: no sgm*/bq2* alias in the tarball, CONFIG_CHARGER_SGM41542 / BQ256XX / BQ24190 / BQ2515X not set,
  and without a child node nothing would match anyway (the check verifies all three).
- Userspace on the images: init.v6 (busybox) and rp4-charge (Debian) find the MT6360 by its bound client N-0034 (of_node
  mediatek,mt6360), not by number, so they never write to i2c3. tools/touch-i2c.py hardcodes /dev/i2c-0 = i2c0 (unchanged).

Bus number (INF): adapters are numbered dynamically in probe order (no i2c aliases in our DT). Expected on 29i: i2c-0 = i2c0
(touch), i2c-1 = i2c3 (NEW), i2c-2 = i2c5 (MT6360, was i2c-1 on 23u2..29), i2c-3 = i2c7 (speaker amps). Always resolve it:
`B=$(basename $(dirname $(ls -d /sys/devices/platform/11cb0000.i2c3/i2c-*/name)) | cut -d- -f2); echo i2c3 = /dev/i2c-$B`
(or `ls -d /sys/devices/platform/11cb0000.i2c3/i2c-*`). WARNING: on 29i any hand command copied from charging.md s5.1 with a
hardcoded MT6360 bus "1" would address i2c3: resolve the MT6360 bus the same way (11f00000.i2c5) before every i2cget.

Read-only commands (no -f needed: no driver owns 0x1a; if i2cget says "Device or resource busy", something bound to it: STOP;
NEVER i2cset, NEVER -f writes, do NOT run i2cdetect on this bus, do NOT use i2cdump mode i/s/c):
```
B=$(basename $(dirname $(ls -d /sys/devices/platform/11cb0000.i2c3/i2c-*/name)) | cut -d- -f2)
i2cdump -y -r 0x00-0x0f $B 0x1a b                  # Debian (i2c-tools); 16 single-byte register reads
for r in 0 1 2 3 4 5 6 7 8 9 9 a b c d e f; do echo "REG0$r $(i2cget -y $B 0x1a 0x0$r b)"; done   # busybox or Debian;
                                                   # REG09 is read twice on purpose (first = latched history, second = now)
```
Side effect to know (datasheet PDF p.30): REG09 (faults) and REG0E (flags) are latched and CLEARED BY A READ (first read = history
since the last read, second = current). Reading them changes no charging setting, but the history is gone after the first
read: record both reads. i2cdump b mode reads each register singly; the chip's multi-read skips REG09/REG0E, so a block read
(mode i) would misalign. Registers beyond 0x0F read 0xFF.
Do the dump twice: cable OUT, then cable IN (charging from the usual 5 V source, battery below ~95 %), plus the pin state of
GPIO127 / GPIO5 (`mount -t debugfs none /sys/kernel/debug 2>/dev/null; grep -E '^pin (5|127) ' /sys/kernel/debug/pinctrl/*/pins`,
format "mode dir out in drive smt ies pullen pullup").

SGM41513 register decode (EXT: SG Micro datasheet SGM41513/A/D, Rev. Sept 2022, LCSC copy C5153778, sha256 21a9a86d...;
read today, PDF pages 37-48; "PDF p." = page index in that file). "Stock" = stock probe dump (device-snapshot/dmesg.txt:3350-3373) decoded with this table:
| Reg | Bits | Field | Decode | POR | Stock |
|---|---|---|---|---|---|
| 00 | 7 | EN_HIZ | 1 = input disconnected (HIZ) | 0 | 0x04: 0 |
| 00 | 6:5 | EN_ICHG_MON | STAT pin function | 00 | 00 |
| 00 | 4:0 | IINDPM | input limit = 100 + 100 n mA (100..3200) | 10111 = 2400 | 4 = 500 mA (run time code 14 = 1500) |
| 01 | 7 | PFM_DIS | 1 = PFM off | 0 | 0x9b: 1 |
| 01 | 6 | WD_RST | write 1 = kick watchdog (reads 0) | 0 | 0 |
| 01 | 5 | OTG_CONFIG | 1 = boost (OTG) on, has priority over charging | 0 | 0 |
| 01 | 4 | CHG_CONFIG | 1 = charge enabled (charging needs this = 1 AND nCE low) | 1 | 1 |
| 01 | 3:1 | SYS_MIN | 2.6 + 0.2 n V up to 3.4, then 3.5/3.6/3.7 | 101 = 3.5 V | 101 = 3.5 V |
| 02 | 7 | BOOST_LIM | 0 = 0.5 A, 1 = 1.2 A | 1 | 0xb0: 1 |
| 02 | 6 | Q1_FULLON | | 0 | 0 |
| 02 | 5:0 | ICHG | table: 0-7: 5n; 8-15: 40 + 10(n-8); 16-23: 130 + 20(n-16); 24-31: 300 + 30(n-24); 32-47: 540 + 60(n-32); 48-60: 1500 + 120(n-48); 61-63: 3000 mA | 110100 = 1980 mA | 110000 = 1500 mA |
| 03 | 7:4 | IPRECHG | 0-3: 5,10,15,20; 4-7: 30..60; 8-15: 80,100,120,140,160,180,200,240 mA | 1010 = 120 | 1111 = 240 mA |
| 03 | 3:0 | ITERM | same table (x6 if REG0D bit 0 = 0 and ICHG > 300 mA) | 1010 = 120 | 1101 = 180 mA |
| 04 | 7:3 | VREG | 3856 + 32 n mV (n <= 24, n != 15); n = 15: 4350 mV; n > 24: 4624 mV | 01011 = 4208 mV | 0x88: 10001 = 4400 mV |
| 04 | 2:1 | TOPOFF_TIMER | 00 off, 15/30/45 min | 00 | 00 |
| 04 | 0 | VRECHG | recharge at VREG - 100 mV (0) / - 200 mV (1) | 0 | 0 |
| 05 | 7 | EN_TERM | 1 = termination on | 1 | 0x87: 1 |
| 05 | 6 | ITERM_TIMER | deglitch 200 ms / 16 ms | 0 | 0 |
| 05 | 5:4 | WATCHDOG | 00 off, 01 40 s, 10 80 s, 11 160 s | 11 | 00 (off) |
| 05 | 3 | EN_TIMER | safety timer on | 1 | 0 (off) |
| 05 | 2 | CHG_TIMER | 0 = 7 h, 1 = 16 h | 1 | 1 |
| 05 | 1 | TREG | thermal regulation 80 C (0) / 120 C (1) | 1 | 1 |
| 05 | 0 | JEITA_ISET_L | cool current 50 % / 20 % | 1 | 1 |
| 06 | 7:6 | OVP | VAC OVP 5.5 / 6.5 / 10.5 / 14 V | 11 | 0xe0: 11 = 14 V |
| 06 | 5:4 | BOOSTV | 4.85 / 5.00 / 5.15 / 5.30 V | 10 | 10 = 5.15 V |
| 06 | 3:0 | VINDPM | offset (REG0F 1:0: 3.9/5.9/7.5/10.5 V) + 0.1 n V | 0110 = 4.5 V | 0 = 3.9 V |
| 07 | 7..0 | IINDET_EN, TMR2X_EN, BATFET_DIS, JEITA_VSET_H, BATFET_DLY, BATFET_RST_EN, VDPM_BAT_TRACK | BATFET_DIS 1 = battery FET off | 0x4c | 0x4c (= POR) |
| 08 | 7:5 | VBUS_STAT (RO) | 000 none, 001 SDP (500 mA, PSEL high), 010 adapter 2.4 A (PSEL low), 111 OTG | - | 0x34: 001 SDP |
| 08 | 4:3 | CHRG_STAT (RO) | 00 not charging, 01 pre-charge, 10 fast charge (CC or CV), 11 terminated | - | 10 fast |
| 08 | 2 | PG_STAT (RO) | 1 = input power good | - | 1 |
| 08 | 1 | THERM_STAT (RO) | 1 = in thermal regulation | - | 0 |
| 08 | 0 | VSYS_STAT (RO) | 1 = VBAT < SYS_MIN | - | 0 |
| 09 | 7 | WATCHDOG_FAULT (RO, latched, read clears) | 1 = watchdog expired (default mode) | - | 0x00 |
| 09 | 6 | BOOST_FAULT | | - | 0 |
| 09 | 5:4 | CHRG_FAULT | 01 input fault, 10 thermal shutdown, 11 safety timer expired | - | 00 |
| 09 | 3 | BAT_FAULT | battery OVP | - | 0 |
| 09 | 2:0 | NTC_FAULT (real time) | 000 normal, 010 warm, 011 cool, 101 cold, 110 hot | - | 000 |
| 0A | 7 | VBUS_GD (RO) | good VBUS attached | - | 0xa0: 1 |
| 0A | 6 / 5 | VINDPM_STAT / IINDPM_STAT | in input voltage / current regulation | - | 0 / 1 |
| 0A | 3 / 2 | TOPOFF_ACTIVE / ACOV_STAT | | - | 0 / 0 |
| 0A | 1:0 | VINDPM / IINDPM INT masks (R/W) | | 00 | 00 |
| 0B | 7 | REG_RST | write 1 = reset all R/W registers (NEVER) | 0 | 0 |
| 0B | 6:3 | PN | 0000 = SGM41513, 0001 = SGM41513A/D | - | 0x00: 0000 = SGM41513 |
| 0B | 2 / 1:0 | SGMPART / DEV_REV | | - | 0 / 00 |
| 0C | 7:0 | JEITA settings | | 0x75 | 0x75 (= POR) |
| 0D | 7:1 | PUMPX, D+/D- drive | | 0x01 | 0x01 (= POR) |
| 0D | 0 | OTGF_ITREMR | charge mode: 1 = ITERM as table, 0 = x6 | 1 | 1 |
| 0E | 7 | INPUT_DET_DONE (RO, latched) | | - | 0x80: 1 |
| 0F | 7:6 | VREG_FT | 00 none, 01 +8 mV, 10 -8 mV, 11 -16 mV | 00 | 0x00 |
| 0F | 4 / 3:2 / 1:0 | ISHORT_SET / STAT_SET / VINDPM_OS | trickle 90/30 mA; STAT LED; VINDPM offset | 00 | 0 / 00 / 00 |
Corrections to charging.md s1.3 (that table was INF): ICHG code 48 = 1500 mA exactly (not ~1.72 A); IPRECHG 0xf = 240 mA, ITERM
0xd = 180 mA (= DT 180); REG06 0xe0 = OVP 14 V, BOOSTV 5.15 V, VINDPM 3.9 V; default VREG 4.208 V and default ICHG 1980 mA confirmed.

How to tell (cable IN, from the dump):
- Charging allowed by register: REG01 bit 4 (CHG_CONFIG) = 1, REG01 bit 5 (OTG) = 0, REG00 bit 7 (EN_HIZ) = 0, REG07 bit 5
  (BATFET_DIS) = 0.
- Charging NOW: REG08 bits 4:3 = 01 or 10 (pre / fast), with PG_STAT (REG08 bit 2) = 1 and VBUS_GD (REG0A bit 7) = 1.
  `echo $(( (0xXX >> 3) & 3 ))` on REG08. 11 = terminated (battery at VREG and below ITERM).
- VREG = 3856 + 32 x (REG04 >> 3) mV (code 15 = 4350, > 24 = 4624), + REG0F bits 7:6 fine tune. Stock's held value: 0x88 -> 4400.
- ICHG = table above on (REG02 & 0x3f). IINDPM = 100 + 100 x (REG00 & 0x1f) mA.
- Default mode (watchdog expired or power-on reset = registers at defaults): REG05 bits 5:4 = 11 (watchdog 160 s, not kicked by
  anyone -> it stays expired), REG04 0x58 (4.208 V), REG02 0xb4 (1980 mA), REG05 0xbf, REG01 0x1a, and REG09 bit 7 = 1 on the
  first read. Note IINDPM, VINDPM, VINDPM_OS, BATFET_DLY / BATFET_DIS keep their values across a watchdog reset (PDF p.23).
  Stock-programmed (watchdog off, values survived): REG05 bits 5:4 = 00 with REG04 0x88 / REG02 0xb0 / REG01 0x9b / REG05 0x87.
- Map to charging.md's cases: S1 (idle) = CHRG_STAT 00 with cable in, PG 1, no REG09 fault, NTC 000; S2 (stock values held) =
  REG04 0x88 + WATCHDOG 00 + CHRG_STAT 01/10 = charging to 4.40 V unmanaged; S3 (defaults) = REG04 0x58 + WATCHDOG 11 +
  CHRG_STAT 01/10 = charging at 1980 mA to 4.208 V (MT6360 finishes to 4.35 V).
- nCE polarity on this board (EXT datasheet PDF p.5, p.11, p.23: nCE pin 9 is ACTIVE LOW: charging is enabled when CHG_CONFIG = 1 AND nCE
  is pulled low; VIL 0.35 V, VIH 0.9 V, so 1.8 V logic drives it). Board: GPIO127 per stock DT "sgm,chg-en-gpio = <&pio 127 0>";
  inverter or not UNK. The preloader table sets GPIO127 = GPIO mode, OUTPUT, LOW, pull-down (DER from dtbo_a_0.dts with the field
  order above) and our DT never touches it, so INF: GPIO127 is still driven low under mainline. Decide with the cable-in dump:
  GPIO127 out 0 / in 0 + CHG_CONFIG 1 + CHRG_STAT 01/10 => nCE low = enabled, wired directly (no inverter): driving GPIO127 HIGH
  would disable the SGM (a hog "output-high" is the future fix, own image). GPIO127 low + CHG_CONFIG 1 + PG 1 + no fault + NTC
  000 + battery not full + CHRG_STAT 00 => the pin path is inverted (or nCE is held high elsewhere).

Build: same steps as 29, run separately (run29i.sh = the chain, for a rerun): save-ctl-29.sh first (ctl-29-config/-board.dtb/
-modules.builtin.modinfo/-mtk_drm_crtc.o/-mtk_dsi.o/-vmlinux/-System.map/-vmlinux.a.list, ctl-29-builtin/ 4641 files, sums
ctl-29.sha256 incl. Image-29.gz, initramfs-29.cpio, boot-rp4pro-29.img 13c44f7d, ctl-29-builtin.sha256); then build23z2.sh 29i +
pack16.sh 29i obj-23z initramfs-tiny.cpio (out-rp4pro/build29i-run.log, build29i.log; compiler / dtc / modpost warnings identical
to 29's build29.log), then check23z2.sh 29i (out-rp4pro/check29i.log, copy research/captures/run28/check29i.log). obj-23z now
holds 29i: check23z2.sh 29 can no longer be rerun; boot-rp4pro-29.img, Image-29.gz and 29's tarball are untouched. Scripts copied
to kernel/rp4pro-boot/ (build23z2.sh, check23z2.sh with the new 29i case + Z29I block, run29i.sh, save-ctl-29.sh).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-29i.img sha256 02a728dcfafa9011b902323558d3c29e9adc2748e3e83a71b71482ccce82a17b
  (18100224 B, rel 7.3.4-rp4pro-gc1d17ddc0eef); kernel 0x110e4be + ramdisk 0x5a = 17884440 B = 17.056 MiB (8329960 B under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gc1d17ddc0eef.tar.gz (4067076 B) sha256
  b155828f113fa92233a053fc313e7b2bce5ca6e4527af5eb6578b9ab8e4dc87a, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS ("== 29i checks PASS"; every FAIL line in the log is a control failing as it should), the common checks plus Z29I:
- release = HEAD c1d17ddc0eef, tree clean, differs from 26..29; branch = rp4pro-boot29 + exactly the 2 named commits, commit 1 =
  rp4pro.dts only, commit 2 = rp4pro_29i.config only (control: base rp4pro-boot28 fails); the rp4pro.dts change adds lines only
  and its code lines are exactly the pins group + i2c3 override, no compatible / reg / gpios / @ / 127 (controls: 28..29's dts
  change fails; the diff with a "charger@1a { compatible; reg }" line added fails); fragment = 29's + marker (control: 28's
  fragment fails); exported series = the commits by patch-id; no adapter class in i2c-mt65xx.c (control: i2c-i801.c's found).
- .config = ctl-29.config except CMDLINE (marker) and INITRAMFS_SOURCE; I2C_CHARDEV / I2C_MT65XX / CLK IMP_IIC_WRAP / PINCTRL_MT6893
  =y, no SGM / BQ charger driver (control: ctl-28.config fails); Image cmdline = 29's with the marker; cpio = 29's except VARIANT.
- dtb (structured compare vs ctl-29-board.dtb): 1162 -> 1164 nodes, added exactly /pinctrl/i2c3-pins + pins-bus with the exact
  values; /i2c3@11CB0000 status disabled -> okay, clock-frequency 400000 -> 100000, clocks <&infracfg_ao 8 &infracfg_ao 73> ->
  <&imp_iic_wrap_e 0 &infracfg_ao 73 &infracfg_ao 8>, clock-names + "arb", + pinctrl-names / pinctrl-0; everything else equal (38
  values differ only by renumbered phandles to the same path); no i2c3 child; no pinmux of GPIO5/127 and no <&pio 5|127>
  reference anywhere (controls: 29's dtb as new fails; cpu-big0 82 C trip +1 mC fails; pinmux 0xa001 -> 0x7f01 fails on the
  GPIO127 rule; one i2c3 clock-frequency byte changed fails). Decompiled diff of the change: research/captures/run28/
  dt29i-i2c3.diff; raw full dtc diff out-rp4pro/dt29i-raw.diff (162 lines, the rest phandle renumbering).
- objects: vmlinux.a member list = 29's exactly; all members byte-identical to 29's (with debug info) except chopin-dtb.o (.rodata
  = exactly the new dtb), initramfs_data.o, configs.o and the release / marker string objects, each explained;
  .vmlinux.export.o identical (controls: a .text byte flipped in sys.o fails; 29's dtb named as 29i's fails; a __ksymtab_strings
  byte flipped in .vmlinux.export.o fails). Named byte-identical: i2c-mt65xx.o, i2c-core-base.o, i2c-core-of.o, i2c-core-smbus.o,
  i2c-dev.o, clk-mt6893-imp_iic_wrap.o, clk-mt6893-infra_ao.o, pinctrl-paris.o, pinctrl-mtk-common-v2.o, pinctrl-mt6893.o,
  chromeos_of_hw_prober.o, pwm-fan.o, mt6577_auxadc.o, ntc_thermistor.o, mtk-mcupm-lp.o, mtk_drm_crtc.o, mtk_dsi.o,
  mediatek-cpufreq-mcupm.o.
- FP/SIMD: 0 in every changed object with code and in the i2c path objects (i2c-mt65xx.o, i2c-dev.o, i2c-core-base.o,
  i2c-core-smbus.o), = 29's counts, by encodings and simdscan.py; positive controls in the same run aes-neonbs-core.o 996, image
  23's pre-fix mtk_drm_crtc.o 131 (control: the equality test aes-neonbs vs 29's pwm-fan.o fails).
- vmlinux symbol names = 29's (control: ctl-28-vmlinux fails); modules: same 42 files, every section = 29's except .modinfo release
  and build-id (control: flipped panfrost.ko byte fails); modules.dep/alias/symbols/builtin/order and builtin modinfo = 29's.
Not shown: anything at run time (that the bus works with these clocks / pads, the bus number, the chip answering); the boot
loaders' real GPIO127 level.
Test plan on the handheld (owner go; read only):
1. Flash 29i (owner go), install the gc1d17ddc0eef tarball. `uname -r` = 7.3.4-rp4pro-gc1d17ddc0eef, cmdline rp4pro=firstboot29i.
   Boot looks like 29 (fan, board zone, 0 underflow). Fallback: 29 (13c44f7d). If it hangs at i2c3 probe (clock gate), that is the
   failure mode to report (pstore).
2. `dmesg | grep -i 11cb0000`: no error lines; `ls -d /sys/devices/platform/11cb0000.i2c3/i2c-*` -> the bus; `ls
   /sys/devices/platform/11cb0000.i2c3/i2c-*/` must show NO "N-001a" device; dev node /dev/i2c-$B exists.
3. MT6360 bus check (it moved): `ls -d /sys/devices/platform/11f00000.i2c5/i2c-*`; rp4pro-init's "charger: i2c-N 0x34" line names it.
4. Pins: GPIO127 / GPIO5 lines (above), cable out and in.
5. Dump with cable OUT, then IN (commands above), both REG09 reads. Compare with the table; decide S1 / S2 / S3 and the nCE
   polarity as above. If CHRG_STAT = 01/10 and VREG = 4.40 V (0x88): S2 confirmed = keep the owner's rule (do not leave it on the
   charger unattended) until the SGM-off image exists.

### Image 33 (2026-12-05, image-33 agent; built + checked, NOT flashed, nothing pushed)
33 = the new base kernel = image 31 (30 + SVS/EEM applied at the DVFS start, eem=2; PASS + soak PASS on hardware) + the code of
image 32dp (U11 + the USB-C side of DP alt mode; PASS both orientations, FINDINGS D17) + ONE new commit for D17's open point (no
PR_Swap from the PM1562) + marker firstboot33. Branch rp4pro-boot33 (LOCAL ONLY, own worktree /Volumes/rp4build/wt-33, obj dir
out-rp4pro/obj-33; series kernel/rp4pro-boot/patches-run23/33/0001-0005) = rp4pro-boot31 (f10bd2b44) + 5 commits:
- fc4d22730 = cherry-pick of 32dp 5a660476c (U11, = rp4pro-u11 9fe59ce76 by patch-id): tcpci_mt6360 re-applies ALERT_MASK 0x007f
  after a TCPC reset.
- c005be37a = cherry-pick of 32dp b31b49e59 (rp4pro-dpxbar typec switch + mux for the i2c6 0x50 crossbar, Kconfig, Makefile).
- bd85f7c57 = cherry-pick of 32dp cb0e589a6 (usbc dtsi: connector altmodes/displayport 0xff01 / 0x1c46, SS port graph, i2c6 on,
  typec-mux@50). All three picks applied clean; patch-ids equal (checked).
- 7bc9ad3cd NEW: usbc dtsi connector `source-pdos` 0x04019064 -> 0x26019064 (+ dual-role power, + dual-role data), comment updated.
  Nothing else in DT or code.
- c553a8a90 marker commit (rp4pro_33.config, below).
- rp4pro_33.config = rp4pro_31.config's CONFIG lines with firstboot33 (`mediatek_cpufreq_mcupm.eem=2` kept) +
  CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y. 32dp's marker commit 4b9ae84fe is NOT picked.

The PR_Swap fix, and the evidence for it:
- Ours (32dp, research/captures/run32dp/06): one source PDO, TCPM log "PD TX, header: 0x11a1" (Source_Capabilities, 1 object) of
  `PDO_FIXED(5000, 1000, PDO_FIXED_USB_COMM)` = 0x04019064: dual-role power bit 29 = 0, dual-role data bit 25 = 0, USB comm 1,
  externally powered 0. The PM1562 then sent Request (0x1082), took 5 V and answered every VDM, but never PR_Swap in 45 s.
- Stock (OBS, both stock DP captures, raw logs NOT copied: serials/MACs): its MT6360 PD stack logs "dpm_caps = 0x0000e18b" at
  5.47 s (the "dpm_caps: <name>" lines before it are printed for EVERY name, set or not: a missing-brace bug in UP01
  pd_core_power_flags_init(), so only the hex value counts). 0xe18b = local_dr_power | local_dr_data | local_usb_comm |
  local_no_suspend | local_vconn_supply | attemp_enter_dp_mode | attemp_discover_cable | attemp_discover_id; NOT local_ext_power,
  NOT local_usb_suspend; pr_check 0, no PR reject flag. device-snapshot/live.dts dpm_caps node says the same (OBS).
  "pd_parse_pdata src pdo 0: 0x00019096" (5 V 1.5 A, no flags in DT).
- DER (EXT source: UP01 kernel-4.19 drivers/misc/mediatek/typec/tcpc/pd_core.c pd_core_power_flags_init, inc/tcpm.h DPM_CAP_*,
  inc/pd_core.h PDO_FIXED_*): stock ORs DR_POWER -> PDO_FIXED_DUAL_ROLE, DR_DATA -> PDO_FIXED_DATA_SWAP, USB_COMM ->
  PDO_FIXED_COMM_CAP into source PDO 0, so stock's Source_Capabilities = 0x26019096 = 5 V 1.5 A + dual-role power + USB comm +
  dual-role data. Stock's own wire bytes are NOT in the capture (its PD log does not print PDOs): INF that the sent PDO is
  local_src_cap_default[0] (no later mask found in the read code path).
- Change: source-pdos = `PDO_FIXED(5000, 1000, PDO_FIXED_DUAL_ROLE | PDO_FIXED_USB_COMM | PDO_FIXED_DATA_SWAP)` = 0x26019064:
  flag bits 29:24 = stock's (0x26), current stays 1 A (not a flag; the OTG boost limit is not raised). Nothing else: sink-pdos
  (5 V 3 A, USB comm), op-sink-microwatt, data-role / power-role "dual", try-power-role "sink" unchanged; no TCPM code change.
  TCPM already accepts PR_Swap on a DRP port (tcpm.c PD_CTRL_PR_SWAP -> PR_SWAP_ACCEPT; the PD2.0 Wait branch does not apply:
  PD 3.0 negotiated) and keeps the data role.
- Why this is the cause (INF, strong): a PD sink decides whether to ask for PR_Swap from the source's Dual-Role Power bit; ours
  said "no swap". Stock with the same monitor and these flags got PR_Swap in every PM1562 session (2 in the first capture, 3 in
  the flip capture) and NONE in any Mac session (Mac sessions stayed Attached.SNK) (OBS, counts from both captures).
- Not done on purpose: no higher-voltage sink PDO (the SGM41513 is off; MT6360 alone; separate decision), so after the swap
  expect 5 V from the PM1562 (it offered 5 V 0.5 A / 9 V 1.34 A / 20 V 1 A to stock), not stock's 9 V. Sink PDO flags left as
  31/32dp (stock also sets DRP/DRD there; PD says the DRP bit should match in both: not needed for PR_Swap, and leaving it keeps
  the Mac session identical to 31). If the PM1562 still sends no PR_Swap on 33, the remaining differences to stock are: source
  current 1 A vs 1.5 A, the sink-PDO flags, stock's Get_Sink_Cap to the monitor right after SRC_READY (TCPM does not send one),
  stock's cable (SOP') discovery, and TCPM's answer to the monitor's first 5-object VDM at 221.507 s (run32dp/06: TX header 0x9b0, which decodes as
  Not_Supported, DER).

Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run31b.sh'` (baseline: rp4pro-boot31 built fresh in obj-33 by
build33.sh 31b, release gf10bd2b44feb = 31's, cpio = initramfs-31.cpio embedded; tarball mods-31b/ (not served); controls ctl-31b-*
by save-ctl-31b.sh: 4641 members, 4643 built-in files, 1646 modules), then the 5 commits, then `orb -m debian bash -c
'/Volumes/rp4build/out-rp4pro/run33.sh'` = build33.sh 33 + pack16.sh 33 obj-33 initramfs-tiny.cpio + check33.sh 33 (check33.sh =
check31.sh + variant 33; block check33-block.sh, made from check32dp-block.sh). The first check run stopped in the check itself (a
quote in a Python print of check33-block.sh); only that line changed, the build and image are the 16:18 ones (rerun noted in
run33.log). No new compiler warning (build33.log vs build31b.log). obj-31 / obj-32dp / their tarballs were only read; wt-31,
wt-32dp and every other tree / obj dir untouched. Scripts copied to kernel/rp4pro-boot/ (build33.sh, run31b.sh, save-ctl-31b.sh,
run33.sh, check33.sh, check33-block.sh).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-33.img sha256 323ad70e36d259988ac2f28ab92420276304e88d028e3986f1ef9e4f019efe66
  (18116608 B, rel 7.3.4-rp4pro-gc553a8a9010f); kernel 0x1112405 + ramdisk 0x5a = 17900639 B = 17.071 MiB (8313761 B under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gc553a8a9010f.tar.gz (4074468 B) sha256
  c4c191c28a22fdeac36b50309e01ec61c4e74632d9f4b24b26dbb6068d4445d9, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/ (vendor
  firmware inside: never in git). 39 modules in lib/modules (31's 38 + typec_displayport) + 4 in lib/ufs-ro.
Check PASS (out-rp4pro/check33.log, copy research/captures/run32dp/check33.log, "== 33 checks PASS"; every FAIL line in it is a
control failing as it should): all common checks (header vs stock, dtb section identical, FLG 0, tiny ramdisk, size, minimal cpio,
cmdline with eem=2, tarball / vermagic / depmod -e, firmware sums, USB-C DT, idle states, SYST, sleep_guard) plus the 33 block:
- release = HEAD c553a8a9010f, differs from 26..32dp; branch = 31 + exactly the 5 commits, each only its files, picks = 32dp's
  5a660476c / b31b49e59 / cb0e589a6 by patch-id (and those are 32dp's three code commits) (control: base rp4pro-boot30 fails);
  mux Makefile +1 / Kconfig +11; exported series patches-run23/33 = the commits; repo driver copy = committed file.
- U11 in source and module (0x12=0x7f in mt6360_tcpc_init; control: 31's module lacks it); crossbar driver emulation (xbar-emu,
  gcc -Werror) 14/14 scenarios exact, 8 mutants each fail; driver linkage whitelist (control: + request_threaded_irq fails).
- DT source: the picked commit adds exactly 32dp's 48 code lines (control: enable on GPIO110 fails); the PDO commit changes exactly
  the source-pdos line (controls: + EXTPOWER fails; a sink-pdos change fails); sink PDO still one 5 V 3 A PDO.
- dtb (structured vs ctl-31b-board.dtb = 31's = 30's): 1165 -> 1175 nodes, 32dp's 10 new nodes and i2c6 properties, connector
  source-pdos 0x04019064 -> 0x26019064 with flag bits = those derived from stock's dpm_caps 0xe18b, sink PDO / op-sink / roles /
  try-power-role unchanged (controls: 31b's dtb as new, reg 0x56, enable 110, vdo 0x1c45, source PDO + EXTPOWER, sink PDO + DRP:
  each fails). vs image 32dp's own dtb (obj-32dp): every node and property identical except source-pdos; 1 byte differs (control:
  the enable-110 copy fails). Raw diff research/captures/run32dp/dt33-raw.diff.
- fragment / .config / Image cmdline / cpio = 31's + marker 31 -> 33 (eem=2 kept) + TYPEC_MUX_RP4PRO_DPXBAR=y (controls: =m, eem=1
  fragment, 30s's config: each fails).
- objects vs 31b: vmlinux.a = 31b's 4641 + rp4pro-dpxbar.o; 4631 byte-identical WITH debug info, 11 differ, each explained
  (chopin-dtb.o = the new dtb, .vmlinux.export.o + rp4pro_dpxbar aliases, cpio / configs / release / UTS / marker ones) (controls:
  flipped sys.o .text, 31b's dtb named as 33's, flipped __ksymtab_strings). Byte-identical by name: 32dp's list (i2c, typec class /
  mux / bus, tcpm, tcpci, mtu3, roles, gpiolib, pinctrl, IIC_WRAP clock, sgm41513, pwm-fan, mcupm-lp, cpuidle, timer, wdt, drm
  crtc / dsi, base/core, of/property) + mediatek-cpufreq-mcupm.o and mediatek-cpufreq-mcupm-eem.o (31's SVS apply), mtk-svs.o,
  lvts_thermal.o, thermal_core.o, mt6577_auxadc.o, ntc_thermistor.o.
- 32dp parts = 32dp's: rp4pro-dpxbar.o = obj-32dp's after strip-debug (control: pwm-fan.o in its place fails); EVERY module of the
  tarball (tcpci_mt6360.ko, typec_displayport.ko included) = image 32dp's tarball (ed7642bf), same file list, every section except
  release / build-id (control: flipped panfrost copy fails).
- modules vs 31b: 41 identical, file list + typec_displayport.ko, typec_displayport.ko = 31b's own build of it; modules.* = 31b's +
  typec_displayport lines; builtin modinfo + rp4pro_dpxbar only; vs image 31's tarball (8cf32865): 41 identical.
- baseline: 31b's built-in objects = image 31's (obj-31) after strip-debug except vdso build-id and timestamp (control: changed
  sys.o fails); controls boot-rp4pro-31.img 050c26a1, boot-rp4pro-32dp.img 45743922, both tarballs verify.
- FP/SIMD: rp4pro-dpxbar.o 0 (-mgeneral-regs-only), tcpci_mt6360.ko 0, typec_displayport.ko 0, every changed object = 31b's count
  (0); simdscan 0; positive controls aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131 (control: aes vs pwm-fan fails).
- vmlinux symbols = 31b's + the 20 of rp4pro-dpxbar.o (control: without them fails).
- host tests rerun on 33's source: apply-ut31 34 cases PASS (28e raw codes applied), eem-ut31 UT PASS (controls: MAX_DROP_STEPS
  32 -> 16 in the EEM object, EEM_MAX_DROP_STEPS 32 -> 16 in the driver: each fails); xbar-emu as above.
Not shown: anything at run time; whether the PM1562 sends PR_Swap with these flags (INF, see above); TCPM's sink-side behaviour
after the swap on this TCPC (vSafe0V / VBUS timing during the swap is untested on our side).

How to test on the handheld (owner go to flash; nothing below writes anything by hand):
0. Flash 33, install the gc553a8a9010f tarball. `uname -r` = 7.3.4-rp4pro-gc553a8a9010f, cmdline `rp4pro=firstboot33 ...
   mediatek_cpufreq_mcupm.mode=1 mediatek_cpufreq_mcupm.eem=2`.
1. Image 31's checks (handoff "Image 31"): `dmesg | grep -E "eem:|MCUPM CPU DVFS"`: INIT02 ok all 4, 3 INFO lines, "APPLIED:
   calibrated table (4 domains, largest drop 168750 uV)" (warm), debugfs eem_table active CALIBRATED, csram == active yes, +0x300
   flags 0; fpcheck 60 s 0 events; clocks reach 2.0 / 2.6 GHz; image 30's: sgm41513 "after" 01=8b 04=58, pwm1 77, board-thermal;
   a 1800 s fansoak as on 31 (max under the 82 C trip).
2. Image 32dp's checks (handoff "Image 32dp" steps 0-4): dpxbar probe lines, `state`/`regs`, Mac attach (sink/device, gadget,
   power-on crossbar bytes), PM1562 both orientations: SRC attach -> host, Discover / Enter Mode / Configure ACK, partner altmode
   ff01 pin_assignment [C], hpd 1, crossbar readback = stock bytes (normal 22 06 25x4 e0, reverse 32 06 25x4 f3), GPIO112 high;
   detach -> GPIO112 low, safe bytes. Monitor "no signal" still expected (no DP TX).
3. NEW, the PR_Swap check, PM1562 powered from a PD charger on its other port: within ~2 s of attach
   - `cat /sys/kernel/debug/usb/tcpm-*/log`: after SRC_READY (and the VDM discovery, which may interleave) "PD RX" of a control
     message PR_Swap, then "state change SRC_READY -> PR_SWAP_ACCEPT", PR_SWAP_START, PR_SWAP_SRC_SNK_TRANSITION_OFF,
     PR_SWAP_SRC_SNK_SOURCE_OFF(_CC_DEBOUNCED), PR_SWAP_SRC_SNK_SINK_ON, SNK_STARTUP ... SNK_WAIT_CAPABILITIES, " PDO 0: ... PDO
     1/2 ..." (the PM1562's 5 V / 9 V / 20 V), "Requesting PDO 0: 5000 mV ...", SNK_TRANSITION_SINK -> SNK_READY. No DR_SWAP.
   - `cat /sys/class/typec/port0/power_role` = source [sink]; `data_role` = [host] device (unchanged by the swap).
   - partner altmode still active, pin_assignment [C], hpd 1; crossbar regs unchanged ("now" bytes), GPIO112 high (the second
     orientation set after the swap must not toggle it).
   - power: `cat /sys/class/power_supply/*/online` tcpm-source-psy online 1, 5 V (the PM1562's 5 V offer; no 9 V by design);
     battery status Charging or Full; SGM REG01 still 0x8b (`i2cget -f`, read only).
   - Optional: plug-turned repeat; then unplug: detach as on 32dp.
   - Save dmesg, the tcpm log, typec sysfs, regs, power_supply to captures/run33/.
4. Mac again: as on 31 / 32dp (sink/device, gadget configured, no PR_Swap; the Mac now sees DRP in our Source_Capabilities only if
   it asks for them: stock had the same flags and stayed sink with the Mac).
Pass: 1 and 2 as on 31 / 32dp; 3: PR_SWAP_ACCEPT ... SNK_READY, power_role [sink], data_role [host], DP state kept.
FAIL / report: no PR_Swap again (then the list of remaining differences above), a PR_Swap that ends in a hard reset or
ERROR_RECOVERY, data_role flipping to device, the crossbar going to safe after the swap, any change with the Mac.
Fallback: 31 (050c26a1) (32dp 45743922 for the DP side alone).

Verified (OBS build / host test): everything in the check list. Taken from stock (OBS): dpm_caps 0x0000e18b in both stock DP
captures, live.dts dpm_caps node, src pdo 0x00019096, PR_Swap only in PM1562 sessions (never with the Mac). DER (from the UP01
source, EXT): stock's source PDO flags = DRP | USB comm | DRD. INFERRED: that the Dual-Role Power bit is what the PM1562 checks
before sending PR_Swap; that TCPM completes the swap on the MT6360 TCPC; that stock's wire PDO is the computed one (its log never
prints it). UNK: the PM1562's own rule; behaviour with other DRP partners.

### Image 32dp (2026-12-05, image-32dp agent; built + checked, NOT flashed, nothing pushed)
32dp = image 30 + U11 + the USB-C side of DisplayPort alt mode (stages S1 + S2 of research/dp-altmode.md, as revised by
stage 0 and the flip capture). No DP TX and no HPD glue (S3/S4): the monitor gets no picture from this image. What it shows
on the handheld, without a picture: attach as source/host, PR_Swap accepted, Discover / Enter Mode / Configure pin C, the
crossbar programmed with stock's bytes, GPIO112 high while attached. Branch rp4pro-boot32dp (LOCAL ONLY, own tree
/Volumes/rp4build/wt-32dp, obj dir out-rp4pro/obj-32dp; series kernel/rp4pro-boot/patches-run23/32dp/0001-0004) =
rp4pro-boot30 (a07b446cc) + 4 commits:
- 5a660476c U11 = rp4pro-u11 9fe59ce76 (same patch-id): tcpci_mt6360 sets irq_ready in probe and, once set, re-applies
  ALERT_MASK 0x007f at the end of mt6360_tcpc_init() (the TCPC-reset path), log "TCPC re-init: alert mask 0x007f restored".
- b31b49e59 new drivers/usb/typec/mux/rp4pro-dpxbar.c (copy kernel/rp4pro-boot/rp4pro-dpxbar.c) + Kconfig
  TYPEC_MUX_RP4PRO_DPXBAR + 1 Makefile line. Typec orientation switch + mode switch for the crossbar at i2c6 0x50:
  - probe: GPIO113 output high (static, stock "dp_pwr_high"), GPIO112 output low (stock detached level); logs both pins'
    boot state; the chip is NOT addressed at probe (it NACKs while GPIO112 is low: that is why stock's probe fails), so probe
    never depends on it. GPIO errors other than -EPROBE_DEFER are logged and leave that pin unused (probe still registers).
  - orientation normal/reverse (TCPM attach): GPIO112 high once per attach (a second set, e.g. after PR_Swap or a hard
    reset, does not toggle it); none (detach): GPIO112 low.
  - mode DP pin C (or E, same lane map in the reference driver): normal = B3 0x22 (CONF 2), B4 0x06, B5..B8 0x25, B9 0xe0;
    reverse = B3 0x32 (CONF 3), same lane bytes, B9 0xf3. Both are stock readbacks (stage 0 + the flip capture: picture in
    both orientations). Written as stock orders them: bytes 0..9 with CONF cleared, then bytes 0..3 with CONF; B0..B2 and
    B3's low nibble written back as read, B10..B12 never written; read back and compared (13-byte I2C-block read at command
    0 = stock's read). Up to 3 tries.
  - safe / USB / pin D / other: the power-on defaults (CONF 0, B4..B9 00 07 07 07 07 e0). Nothing is written while the chip
    is known to hold them (fresh power-on), as stock writes nothing on a plain attach. Pin D: warning, no DP lanes (no stock
    bytes for it; the PM1562 offers C only).
  - errors are logged and never returned to the Type-C core (a crossbar fault cannot abort an attach).
  - sysfs on the i2c device: `state` (GPIO112/113, orientation, mode, CONF, at_default) and root-only `regs` (the stock
    13-byte read, only while GPIO112 is high, else "off").
- cb0e589a6 mt6893-retroid-rp4pro-usbc.dtsi: connector altmodes/displayport (svid 0xff01, vdo 0x1c46 = DFP_D, DP1.3,
  receptacle, pins C|D|E; stock's node) + connector ports/port@1 (SuperSpeed) <-> typec-mux@50 endpoint; &i2c6 okay 400 kHz,
  clocks imp_iic_wrap_n AP_I2C6 / infra_ao APDMA / infra_ao I2C6 ("arb"; the i2c3 recipe), pins GPIO200/201 f1 with stock's
  pad values (RSEL 3 pull-up, 1000 uA); its only child typec-mux@50 "retroid,rp4pro-dpxbar" (enable-gpios GPIO112,
  power-gpios GPIO113, orientation-switch, mode-switch). Nothing else on i2c6 is described (UFS buck 0x56, DRAM buck 0x51,
  panel bias 0x3e, amp 0x34): no driver binds to them and the kernel never addresses them. GPIO110/111, fusb304, ptn36241g
  untouched. Sink PDOs UNCHANGED (5 V only, charging safety): stock took 9 V 1.34 A from the PM1562 (dp-altmode.md S0.5);
  under 32dp expect 5 V at the PM1562's 5 V offer (0.5 A). A 9 V sink PDO is separate work.
- 4b9ae84fe rp4pro_32dp.config = rp4pro_30.config with marker firstboot32dp + CONFIG_TYPEC_MUX_RP4PRO_DPXBAR=y (built in: the
  TCPC port registration defers until its switch exists, so the switch must not depend on a module load).
- typec_displayport.ko (CONFIG_TYPEC_DP_ALTMODE=m, unchanged) is now in the modules tarball. It carries the alias typec:idFF01,
  so with udev it autoloads when a DP partner altmode appears (only possible after tcpci_mt6360 is loaded by hand); load it by
  hand before plugging the monitor anyway. It has no "displayport" phandle to a DRM connector: HPD goes nowhere in 32dp.
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run30d.sh'` (baseline: rp4pro-boot30 built FRESH in obj-32dp by
build32dp.sh 30d, release ga07b446cce8d = 30's, tarball mods-30d/ 1c94e8ab, not served; controls saved by save-ctl-30d.sh as
ctl-30d-*: 4640 members, 4642 built-in files, 1646 modules), then `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run32dp.sh'`
= build32dp.sh 32dp + pack16.sh 32dp obj-32dp initramfs-tiny.cpio + check32dp.sh 32dp (check32dp.sh = check30.sh + the 32dp
variant; block in check32dp-block.sh). Logs out-rp4pro run30d.log, run32dp.log, build32dp.log (no compiler warning; dtc
warnings = image 30's exactly), check32dp.log (copy research/captures/run30/check32dp.log). The first check run stopped on
the new driver's symbol whitelist (__dev_fwnode, mutex_init_generic missing), then twice on the DT tests themselves (git
-U0 pairs the file's last closing braces with either block: braces now compared by count; GPIO110..113 invariants were
absolute and hit chopin leftovers present in 30 too, e.g. the unused xmusb350 pin states: now relative to 30d's dtb); only
check32dp-block.sh changed between runs, the build and image are the 14:57 ones. obj-chg (image 30) read only; wt-31 /
obj-31 / wt-boot23z / wt-boot23u / wt-svs / wt-chg not used. Scripts copied to kernel/rp4pro-boot/ (build32dp.sh, run30d.sh,
save-ctl-30d.sh, run32dp.sh, check32dp.sh, check32dp-block.sh); host test kernel/rp4pro-boot/xbar-emu/ (emu.c, stub.h,
expect.txt).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-32dp.img sha256 457439228a6ff75c5265b591282d19e53d219933757e50a3024520db16b65af2
  (18106368 B, rel 7.3.4-rp4pro-g4b9ae84fea9c); kernel 0x110fe50 + ramdisk 0x5a = 17890986 B = 17.062 MiB (8323414 B under
  25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g4b9ae84fea9c.tar.gz sha256 ed7642bf0c4234b9a5a893df8d42f680d285d0477c29e720c8a7d1b2de7906f1,
  copied with its .sha256 to /Volumes/rp4build/rootfs/v11/ (vendor firmware inside: never in git). 39 modules in lib/modules
  (30's 38 + typec_displayport) + 4 in lib/ufs-ro.
Check PASS ("== 32dp checks PASS"; every FAIL line in the log is a control failing as it should): all common checks of
check30.sh (header vs stock, dtb section identical, FLG 0, tiny ramdisk, size, minimal cpio, cmdline, tarball / vermagic /
depmod -e, firmware sums, USB-C DT, idle states, SYST, sleep_guard) plus the 32dp block, each new test with a control:
- release = HEAD 4b9ae84fea9c, differs from 26..31; branch = 30 + exactly the 4 commits, each only its files, commit 1 =
  rp4pro-u11 by patch-id (control: base 29i fails); mux Makefile +1 line, Kconfig +11 (one symbol), nothing removed;
  exported series = the commits; repo driver copy = committed file.
- U11 in source (1 line replaced) and in the module: mt6360_tcpc_init 2-byte writes 0x12=0x0 ... 0x12=0x7f, probe 0x12=0x7f
  (control: 30's module has no 0x12=0x7f in init); log string present only in 32dp's module.
- driver behaviour: the committed .c compiled (gcc -Werror) against an emulated crossbar (answers only with GPIO112 and
  GPIO113 high and >= 5 ms after power-on; power-on bytes = stock's; no register pointer): 14 scenarios exact (probe with
  the chip NACKing; LK left GPIO112 high -> driven low; Mac attach; PM1562 attach + PR_Swap + DP C + exit; hard-reset path;
  reverse -> 13 12 20 32 06 25 25 25 25 f3 fc fc 71; pin D; pin E; DP 0 ms after attach (first access at 21 ms); DP twice;
  mux while detached; dead chip; chip ignoring writes; no power GPIO). Controls: 8 one-line mutants each fail (CONF 2->3,
  B4 0x06->0x0d, reverse B9 f3->e0, CONF write dropped, settle 0, GPIO112 not dropped on detach, B3 low nibble lost,
  13-byte write).
- linkage: undefined symbols on a whitelist (I2C-block read + raw send, GPIO consumer, typec switch/mux, sleep, log, sysfs,
  mutex): no SMBus write, regulator, IRQ, regmap, pinctrl (control: + request_threaded_irq fails); strings in object and
  vmlinux, absent from 30d's.
- DT source: added code = exactly the 48 expected lines, no PDO line, nothing on GPIO110/111 (control: enable on 110 fails).
  dtb (structured vs ctl-30d-board.dtb): 1165 -> 1175 nodes, exactly the 10 new nodes; i2c6 changes only status / clocks /
  clock-names / pinctrl; typec-mux@50 its only child; endpoints point at each other; connector PDOs / roles unchanged; no
  new pinmux of GPIO110..113, the only new <&pio 110..113> users are the crossbar's enable 112 / power 113 (controls: 30d's
  dtb as new, reg 0x50->0x56, enable 112->110, vdo 0x1c46->0x1c45 each fail). Raw diff out-rp4pro/dt32dp-raw.diff (copy
  research/captures/run30/).
- fragment / .config = 30's + the one symbol except CMDLINE (marker) and INITRAMFS_SOURCE (control: 29is's config fails);
  TYPEC_DP_ALTMODE=m, TCPC / charger =m, TYPEC / TCPM / TCPCI / I2C_MT65XX / SGM guard =y; Image cmdline = 30's with the
  marker; cpio = 30's except VARIANT.
- objects: vmlinux.a = 30d's 4640 + rp4pro-dpxbar.o; 4630 byte-identical WITH debug info, 11 differ, each explained
  (chopin-dtb.o = the new dtb; .vmlinux.export.o = + rp4pro_dpxbar alias; cpio, configs, release / UTS / marker strings)
  (controls: flipped sys.o .text, 30d's dtb named as 32dp's, flipped __ksymtab_strings fail). Byte-identical by name:
  i2c-mt65xx, i2c-core-*, i2c-dev, typec class / mux / bus, tcpm, tcpci, mtu3_dr / mtu3_core, roles/class, gpiolib(-of),
  pinctrl-paris / -mt6893, clk-mt6893-imp_iic_wrap, rp4pro-sgm41513, power_supply_core, pwm-fan, mtk-mcupm-lp, cpuidle-psci,
  timer-mediatek, mtk_wdt, mtk_drm_crtc, mtk_dsi, mediatek-cpufreq-mcupm, base/core (fw_devlink), of/property.
- FP/SIMD: rp4pro-dpxbar.o 0 (built with -mgeneral-regs-only), tcpci_mt6360.ko 0, typec_displayport.ko 0, every changed
  object = 30d's count; simdscan.py 0; positive controls aes-neonbs-core.o, image 23's pre-fix mtk_drm_crtc.o.
- vmlinux symbols = 30d's + the new object's (control fails without them); modules: file list = 30d's + typec_displayport.ko,
  41 others identical to 30d's AND to image 30's tarball (e7fef9c1) except release / build-id (control: flipped panfrost);
  typec_displayport.ko = the 30d build's own (control: another module in its place fails), no dependencies;
  modules.dep / alias / symbols = 30d's + typec_displayport lines only; modules.builtin + rp4pro-dpxbar.
- baseline: 30d's built-in objects = image 30's (obj-chg) after strip-debug except vdso build-id and timestamp.
Not shown: anything at run time (i2c6 probing with these clocks, fw_devlink handling the connector <-> crossbar graph cycle
as upstream Genio does, the chip ACKing 20 ms after GPIO112 high, the PM1562 completing discovery with mainline TCPM).

How to test on the handheld (owner go to flash; nothing below writes to the crossbar or the TCPC by hand):
0. Flash 32dp, install the g4b9ae84fea9c tarball (rp4-fetch-mods), boot to Debian netroot; access over Wi-Fi SSH (the Mac
   comes off the port in step 2). `uname -r` = 7.3.4-rp4pro-g4b9ae84fea9c, cmdline rp4pro=firstboot32dp; otherwise as 30
   (sgm41513 "after" line, pwm1 77, 0 underflow).
   - `dmesg | grep -i 'dpxbar\|11f01000'`: "power-gpios: boot state ... -> output 1 (0)", "enable-gpios: boot state ... ->
     output 0 (0)", "ready: orientation switch + mode switch ...". `B=$(basename $(ls -d /sys/devices/platform/11f01000.i2c6/i2c-*) | cut -d- -f2)`;
     `D=/sys/bus/i2c/devices/$B-0050; readlink $D/driver` -> rp4pro-dpxbar; `cat $D/state` -> enable(GPIO112)=0 power(GPIO113)=1;
     `cat $D/regs` -> off. `cat /sys/kernel/debug/devices_deferred` empty (after step 1 too).
1. R with the Mac (as image 30 step 5): modprobe mt6360_charger, tcpci_mt6360 (+ `modprobe typec_displayport`): TCPM PD
   contract, sink/device, udc configured, ACM/ECM up, "alert mask 0x007f (power status on)". New lines: "attached,
   orientation normal|reverse: GPIO112 high, crossbar on (power-on defaults)", "mode usb: crossbar at its power-on defaults,
   nothing written". `cat $D/state` enable=1; `cat $D/regs` and `i2cget -f -y $B 0x50 0x00 i 13` (the stock driver's own
   13-byte read: I2C-block read at command 0; never i2cset): 0x13 0x12 0x20 0x02 0x00 0x07 0x07 0x07 0x07 0xe0 0xfc 0xfc
   0x71. `grep -E 'gpio-11[23] ' /sys/kernel/debug/gpio`: 112 out hi, 113 out hi.
2. DP (S1a-style): unplug the Mac (Wi-Fi SSH stays). Power the PM1562 from a PD charger on its second port, use the known-good
   video cable, plug it into the handheld. Save `dmesg`, `cat /sys/kernel/debug/usb/tcpm-*/log`, and for each command
   below its output, at about 10 s and again at 60 s.
   - expected tcpm log order (stock did the same): CC Rd seen -> SRC_ATTACH_WAIT -> SNK_TRY (Try.SNK fails: Rp, no VBUS)
     -> SRC_TRYWAIT -> SRC_ATTACHED, "Requesting mux state 1, usb-role 1, orientation 1|2", VBUS source on (5 V to the
     monitor for ~1.3 s, as stock) -> SRC_SEND_CAPABILITIES -> SRC_READY; VDM Discover Identity / SVIDs (ff01) / Modes (VDO
     0x405) ACK; Enter Mode ACK; DP Status Update; Configure ACK; PR_Swap from the monitor -> PR_SWAP_ACCEPT ...
     PR_SWAP_SRC_SNK_SINK_ON -> SNK_STARTUP ... SNK_READY. No DR_SWAP anywhere. (Discovery and PR_Swap may interleave.)
   - `cat /sys/class/typec/port0/data_role` = [host] device; `power_role` = source [sink] (after PR_Swap).
   - `ls /sys/bus/typec/devices/`: port0.0 (port altmode), port0-partner, port0-partner.0; `cat
     /sys/bus/typec/devices/port0-partner.0/{svid,vdo,active}` = ff01, 0x00000405, yes;
     `cat /sys/bus/typec/devices/port0-partner.0/displayport/{configuration,pin_assignment,hpd}` = "USB [source] ..." (current bracketed), "[C] ...", 1.
   - dmesg rp4pro-dpxbar: "attached, orientation normal|reverse ...", "mode usb/safe: ... nothing written", then
     "dp-c: CONF 2, B3..B9 = 22 06 25 25 25 25 e0 written; was 13 12 20 02 00 07 07 07 07 e0 fc fc 71, now 13 12 20 22 06 25
     25 25 25 e0 fc fc 71" (reverse: "dp-c, orientation reverse: CONF 3, B9 0xf3 (stock flip capture)" + "B3..B9 = 32 06 25 25
     25 25 f3 ... now 13 12 20 32 06 25 25 25 25 f3 fc fc 71"). Note the plug orientation (orientation 1/2 in the tcpm log).
   - `cat $D/state` enable=1 conf=2|3; `cat $D/regs` and `i2cget -f -y $B 0x50 0x00 i 13` = the "now" bytes above.
   - `grep -E 'gpio-11[23] ' /sys/kernel/debug/gpio`: 112 out hi, 113 out hi.
   - power: `cat /sys/class/power_supply/*/online` (tcpm-source-psy online 1; expect 5 V at <= 0.5 A, not stock's 9 V).
   - monitor: "no signal" is EXPECTED (no DP TX in 32dp).
   - If the port lands in SNK/device first (no SRC_ATTACHED, data_role device): record it; `echo host >
     /sys/class/typec/port0/data_role` (DR_Swap) is the fallback, owner's call.
   - Optional, same session: unplug, turn the plug at the handheld end, plug again: reverse expected as above.
3. Unplug the PM1562: "detached: GPIO112 low, crossbar off"; `cat $D/regs` = off; state enable=0; port0-partner gone;
   data_role device; gpio-112 out lo.
4. Back to the Mac: as step 1 (sink/device, gadget configured, regs = power-on bytes), R T6/T8 of usb-host-dp.md s9.5.
5. U11 (optional, needs an owner go: it WRITES the TCPC): as LOG 10:48, `i2cset 0x14 0xff` on the TCPC + replug the reader,
   expect "TCPC re-init: alert mask 0x007f restored" and a host session.
Pass criteria: step 0/1 lines as stated and R unchanged from 30 with the Mac; step 2: SRC attach -> host, PR_Swap accepted ->
sink, no DR_SWAP, Discover / Enter Mode / Configure ACK, partner altmode ff01 pin_assignment [C], hpd 1 within ~2 s of
Configure, crossbar readback = stock's bytes for the orientation, GPIO112 high; step 3 GPIO112 low + partner gone; step 4
Mac back. FAIL = a probe error / deferred TCPC, any crossbar err line, a mismatch in the readback, attach flapping, the Mac
or charging behaving differently from 30.
Fallback: image 30 (e8f60180).
Verified (OBS build / host test): everything in the check list above. Taken from stock captures (OBS): pin C, CONF 2 / 3 and
the B3..B9 bytes for both orientations, GPIO112 / 113 behaviour, PR_Swap, no DR_Swap. INFERRED: the chip is a PI3DPX1205A or
compatible; B9 0xf3 is written by stock rather than set by the chip (written by 32dp either way); 20 ms is enough after
GPIO112 high (stock: < 50 ms); the i2c6 clock recipe (as i2c3, proven there); mainline TCPM ends as stock did with the
PM1562 (S0.7). UNK: pin D / other monitors' EQ needs.

### Image 30 (2026-12-05, image-30 agent; built + checked, NOT flashed, nothing pushed)
30 = image 29i + the second charger SGM41513 (i2c3 0x1a) put into a fixed SAFE state at every boot; the MT6360 does all
charging (as on 29i after the owner's 12:14 hand write REG01 0x9b -> 0x8b). Branch rp4pro-boot30 (LOCAL ONLY, own tree
/Volumes/rp4build/wt-chg, obj dir out-rp4pro/obj-chg; series kernel/rp4pro-boot/patches-run23/30/0001-0003) = rp4pro-boot29i
(c1d17ddc0) + 3 commits:
- ac72d4aca new drivers/power/supply/rp4pro-sgm41513.c (181 lines, copy kernel/rp4pro-boot/rp4pro-sgm41513.c) + Kconfig symbol
  CHARGER_RP4PRO_SGM41513 + 1 Makefile line. Probe only, in this order, read-modify-write, every other bit kept: REG05 WATCHDOG
  -> 00 (off: an expired watchdog restores the power-on defaults, CHG_CONFIG 1 included), REG01 CHG_CONFIG -> 0 (charging off by
  register), REG04 VREG -> code 11 = 4208 mV (the chip's own POR value: second limit if anyone re-enables charging by hand).
  Read back + verified, up to 3 tries. Acts only if REG0B PN = 0000 (SGM41513) or 0001 (SGM41513A/D); another part or no ACK =
  NOTHING written, dev_crit "NOT made safe", -ENODEV. Never reads REG09 / REG0E (clear-on-read fault history stays for you).
  No power_supply, no IRQ, no GPIO, no run-time or suspend/resume access, no module parameters, no per-unit values. Logs:
  "rp4pro-sgm41513 before: 00=.. 01=.. ... 0b=.." / "after: ..." / "rp4pro-sgm41513: charging off (CHG_CONFIG 0), watchdog off,
  VREG 4208 mV; REG08 0x.. CHRG_STAT n".
- 707f78100 rp4pro.dts: child `charger@1a { compatible = "retroid,rp4pro-sgm41513"; reg = <0x1a>; }` under &i2c3 + the i2c3
  comment block updated. No interrupts, no gpios: GPIO127 (nCE) and GPIO5 stay as the boot loaders left them (the evidence:
  GPIO127 output low + CHG_CONFIG 1 = charging (12:07 + 12:14), so nCE low = enabled, INF wired direct; register-only off needs
  no pin change, so the pins are left alone).
- a07b446cc rp4pro_30.config = 29i's CONFIG lines with the marker firstboot30 + CONFIG_CHARGER_RP4PRO_SGM41513=y (built in: acts
  in the busybox stage, before and without the modules tarball).

Why this and not an upstream driver (OBS from the tree, 7.3.4): no SGM41513 driver exists (none on the lists either, web search
2026-12-05). bq256xx_charger.c and sgm41542_charger.c both encode ICHG as 60 mA x code (SGM41513's table is nonlinear: code 48 =
1500 mA; they would program the wrong current), ITERM / IPRECHG tables differ, both take the IRQ and register an OTG regulator.
The full dual-charging design (SGM bulk + MT6360 finish, VREG <= 4.35 V, watchdog fail-safe, handover, JEITA on the board NTC,
PD budget, suspend, the missing data and the test for each): research/dual-charging-design.md.
Why safe at every boot: the writes persist while the SGM has power (watchdog off), so a reboot into 29i or older keeps the SGM off
until the battery is disconnected; after a power-on reset (POR: CHG_CONFIG 1, VREG 4.208 V, ICHG 1.98 A, watchdog 160 s) the SGM
charges to at most 4.208 V until this kernel boots and switches it off. In no state can it charge above 4.35 V under image 30.

Build (build30.sh = build28e.sh's pattern: own tree + obj dir, same-tree baseline first): run29is.sh = build30.sh 29is
(rp4pro-boot29i built in wt-chg/obj-chg, embeds initramfs-29i.cpio itself, tarball to mods-29is/ 216ef0fb, release
gc1d17ddc0eef = 29i's); save-ctl-29is.sh -> ctl-29is-* (4639 members, 4641 builtin files, 1646 modules); then run30.sh =
build30.sh 30 + pack16.sh 30 obj-chg initramfs-tiny.cpio + check30.sh 30. The first run30 check stopped in the emulation harness
(gcc -Werror on the stub file; build untouched); harness fixed, memset added to the symbol whitelist (stack-init of the log
buffer), CHARGER_BQ25890 (=m already in 29i, not shipped) dropped from the "not set" list; check rerun alone: PASS. No compiler
warning for the new file (build30.log: only the old dtc warnings). obj-23z / wt-boot23z / obj-23u / obj-svs untouched (obj-23z
only read by the check).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-30.img sha256 e8f60180a951c23f562ef8753c2f94791912f03a711ee9467be807bf6256d434
  (18102272 B, rel 7.3.4-rp4pro-ga07b446cce8d); kernel 0x110e8bb + ramdisk 0x5a = 17885461 B = 17.057 MiB (8328939 B under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-ga07b446cce8d.tar.gz (4068168 B) sha256
  e7fef9c1586a64e563031f252f5641086c6c9f5f196fc2552d46ff86df95347d, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check30.log, copy research/captures/run29/check30.log, "== 30 checks PASS"): all common check23z2.sh checks
(SLEEP=1, USB=1) plus the 30 block (kernel/rp4pro-boot/check30-block.sh), each new test with a control that must fail:
- release = HEAD a07b446cce8d, tree clean, differs from 26..29i; branch = 29i + exactly the 3 commits with their files (control:
  base rp4pro-boot29 fails); Makefile +1 line, Kconfig +10 lines, nothing removed; dts: removed lines are comments only, added code
  = exactly the 4 lines of charger@1a (control: + an interrupts-extended <&pio 5> line fails); fragment = 29i's + marker + the
  symbol (control: =m fails); exported series = the commits by patch-id; repo copy of the driver = committed file.
- driver behaviour: the committed .c compiled (gcc) against an emulated SGM41513 register file (kernel/rp4pro-boot/sgm-emu/), 9
  scenarios with the exact write sequence and final registers: stock state 9b/88/87 -> writes 01:8b 04:58; owner's hand state ->
  04:58 only; POR state (05 bf) -> 05:8f FIRST, then 01:0a; SGM41513A/D PN -> as stock; foreign PN, NACK -> no write, -ENODEV,
  crit; write errors / a chip ignoring writes -> -EIO after 3 tries, crit; OTG bit and REG04 low bits kept; REG09/0E never read.
  Controls: 4 one-line mutants (CHG_CONFIG bit 5, VREG code 15, watchdog step removed, REG09 in the log list) each fail.
- driver linkage: undefined symbols = i2c_smbus_read/write_byte_data, _dev_info, _dev_crit, scnprintf, i2c_(un)register_driver,
  memset, __stack_chk_fail: no GPIO / IRQ / regulator / power_supply / regmap (control: + gpiod_get fails); its strings in vmlinux,
  absent from 29is's.
- controls: boot-rp4pro-29i.img 02a728dc, ctl-29is sums, 29i tarball verify; 29is = image 29i's build (obj-23z, read only) in
  release, dtb, builtin modinfo, .config, member list, and every built-in object after strip-debug except vdso-wrap.o (build-id)
  and version-timestamp.o (control: changed sys.o fails); 30's modules = 29i's tarball modules (release / build-id aside).
- .config = ctl-29is.config + CHARGER_RP4PRO_SGM41513=y except CMDLINE (marker) and INITRAMFS_SOURCE; no SGM41542 / BQ256XX /
  BQ24190 / BQ2515X; MT6360 charger / TCPC =m, TCPM, I2C_MT65XX, pwm-fan, NTC unchanged (control: ctl-29.config fails); Image
  cmdline = 29i's with the marker; cpio = 29i's except VARIANT.
- dtb (structured vs ctl-29is-board.dtb): 1164 -> 1165 nodes, added exactly /i2c3@11CB0000/charger@1a {compatible, reg 0x1a},
  i2c3 and everything else equal; no pinmux of GPIO5/127, no <&pio 5|127> anywhere (controls: 29is's dtb as new fails; reg 0x1b
  fails; one i2c3 clock-frequency byte fails). Raw dtc diff research/captures/run29/dt30-raw.diff (4 lines).
- objects: vmlinux.a = 29is's 4639 + rp4pro-sgm41513.o; 4629 members byte-identical WITH debug info, 11 differ, each explained
  (chopin-dtb.o = the new dtb; .vmlinux.export.o = + 2 rp4pro_sgm41513 of: aliases; payload / release / marker objects)
  (controls: flipped sys.o .text fails, 29is's dtb named as 30's fails, flipped __ksymtab_strings fails). Byte-identical by name:
  i2c-mt65xx.o, i2c-core-base/of/smbus.o, i2c-dev.o, power_supply_core.o, tcpm.o, tcpci.o, pwm-fan.o, mt6577_auxadc.o,
  ntc_thermistor.o, thermal_core.o, mtk-mcupm-lp.o, cpuidle-psci.o, timer-mediatek.o, mtk_wdt.o, mtk_drm_crtc.o, mtk_dsi.o,
  mediatek-cpufreq-mcupm.o, pinctrl-paris.o, pinctrl-mt6893.o. The MT6360 charger / TCPC are modules: identical to 29i's.
- FP/SIMD: rp4pro-sgm41513.o 0 of 227 instructions; every changed object with code = 29is's (0), encodings + simdscan.py;
  positive controls aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131 (control: equality test aes vs pwm-fan fails).
- vmlinux symbols = 29is's + 8 defined in the new object (control: without them fails); modules: same 42, every section = 29is's
  except release / build-id (control: flipped panfrost.ko fails); modules.dep/alias/symbols/softdep/order = 29is's; modules.builtin
  + rp4pro-sgm41513; builtin modinfo + 5 rp4pro_sgm41513.* lines; no sgm*/bq2* alias in the tarball.
Not shown: anything at run time (that the writes ACK on this bus at boot, the real CHRG_STAT afterwards, other units' parts).

Test plan on the handheld (owner go to flash; every SGM command below is READ ONLY):
1. Flash 30 (owner go), install the ga07b446cce8d tarball. `uname -r` = 7.3.4-rp4pro-ga07b446cce8d, cmdline rp4pro=firstboot30.
   Boot otherwise like 29i (fan pwm1 77, board-thermal ~38 C idle, 0 underflow, rp4pro-mcupm lines).
2. `dmesg | grep -i 'sgm41513\|11cb0000'`: expect the "before:" line (01=8b if the 12:14 hand write survived, 9b after a POR),
   the "after:" line with 01=8b (bit 4 clear), 04=58, 05=87 (bits 5:4 = 00), and "charging off (CHG_CONFIG 0), watchdog off, VREG
   4208 mV". FAIL = any "NOT made safe" / "safe state NOT reached" crit line, or no line at all (then the i2c3 bus or the bind
   failed: `ls /sys/bus/i2c/devices/` should show 1-001a with driver rp4pro-sgm41513).
3. The driver now OWNS 0x1a, so reads need -f (still read-only; NEVER i2cset): `B=$(basename $(dirname $(ls -d
   /sys/devices/platform/11cb0000.i2c3/i2c-*/name)) | cut -d- -f2); for r in 0 1 2 3 4 5 6 7 8 a b; do echo REG0$r $(i2cget -f -y
   $B 0x1a 0x0$r b); done` (REG09/0E only if you want the fault history: read twice, record both).
   Pass: REG01 & 0x10 = 0; REG04 >> 3 = 11 (0x58 with stock's low bits 000); (REG05 >> 4) & 3 = 0; cable IN: REG08 bits 4:3 = 00
   (not charging) with PG (bit 2) = 1, REG0A bit 7 = 1.
4. MT6360 still charges: `cat /sys/class/power_supply/*/status` Charging with the cable in (rp4pro battery), chgro.sh MT6360 0x4a
   bits 7:6 = 01/10 while charging (the SGM no longer adds current: expect the slower MT6360-only rate, LK's 500 mA unless set).
5. Unchanged pieces: TCPM/PD (plug the usual charger + the Mac, `dmesg | grep -i tcpm`, power_supply tcpm-source-psy-* online),
   fan (pwm1 writes hold as on 29), board-thermal, s2idle (ztest state 3 + state 4, cable out): after each resume repeat step 3:
   REG01/04/05 unchanged.
6. Charge to Full with the cable in, then `cat /sys/class/power_supply/battery/voltage_now` every 10 s for 10 min: <= ~4.36 V (the
   MT6360's 4.35 V CV); clearly above = stop and report.
7. Cold path (optional, needs nothing written by hand): a full power-off with the cable out, boot again: step 2 shows the same
   "after" state.
Fallback: 29i (02a728dc). Falling back keeps the SGM off (the state persists while it has power) until the battery is disconnected.

### Image 28e (2026-12-05, SVS build agent; built + checked, NOT flashed, nothing pushed)
28e = image 28 + the SVS/EEM INIT02 calculation inside our MCUPM cpufreq driver, COMPUTE AND LOG ONLY (research/svs-eem.md v1,
image A part A1; the run-time `eem_apply` path of A3 is not in it) + marker firstboot28e. The table MCUPM gets is 28's nominal
FY_26G26G. Branch rp4pro-boot28e (LOCAL ONLY, own worktree /Volumes/rp4build/wt-svs; series
kernel/rp4pro-boot/patches-run23/28e/0001-0002) = rp4pro-boot28 (747cc0b27) + 2 commits:
- cd61f702f cpufreq: mediatek-mcupm: new object drivers/cpufreq/mediatek-cpufreq-mcupm-eem.c/.h (one Makefile line, same
  CONFIG_ARM_MEDIATEK_CPUFREQ_MCUPM) + 28 added lines in mediatek-cpufreq-mcupm.c (no line changed): parameter
  `mediatek_cpufreq_mcupm.eem` (int 0444; 0 default = not run, 1 compute and log, 2 = apply, NOT built in: behaves as 1),
  the call `mcupm_eem_run(dev, eem, mode, fy_26g26g)` in probe after the rail read and before the firmware start, and the
  debugfs file `mtk-mcupm-cpufreq/eem`. The EEM object gets the table as `const u16 (*)[4]`, has no CSRAM pointer and returns
  nothing.
- 731e9e3ec rp4pro_28e.config = rp4pro_28.config's cmdline with marker firstboot28e and `mediatek_cpufreq_mcupm.eem=1` after
  the mode. No new config symbol; DT untouched (byte-identical dtb; the svs node stays disabled, mtk-svs never binds).
What runs at boot (eem=1), in order; every failure = that domain or all domains nominal, with a "FALLBACK" line:
1. devinfo from /chosen/atag,devinfo (refuses chopin,devinfo-static, short property, count < 64); RES1 != 0; FT_PGM >= 2;
   segment (data word 30) = 0x10. Separate segment guard for the DVFS start: a WARN only in 28e (nothing refused).
2. SVS block: reg + clock from the disabled `mediatek,mt6893-svs` node (must be 0x11278c00/0x400; clock infra_ao_therm, the
   one lvts holds already); lvts-mcu must be bound; all four detectors must read SVSEN 0 (else nothing is run).
3. Picachu: EEMSPARE0 (svs + 0x320) = 0 -> devinfo used; = 0x5ff00000 (our no-map reservation) -> signature 0xA5 + words read
   and compared, any difference = all nominal; any other base = all nominal.
4. Guard: coldest of cpu-little0..3 (LL, CCI) / cpu-big0..3 (L, B): +3 steps, +8 at <= 18 C or if a zone is unreadable.
5. INIT02 per detector (LL fuse RES1-2, L RES3-5, B RES7-9, CCI RES10-12, DCxDET from RES13) on its own FY_26G26G
   frequencies, one run per frequency segment, slowest first; completion polled (INTST bit low, then INTSTS == 1 and SVSEN[2:0]
   == 5), 5 s timeout (after a timeout the remaining detectors are skipped); error / zero VDESIGN30 / CORESEL mismatch = that
   domain nominal. Afterwards every detector SVSEN 0, INTEN as found, INTSTS cleared, CORESEL restored, clock reference dropped.
6. Clamp per OPP (PMIC steps of 6.25 mV): candidate = raw + guard; candidate more than 100 mV under nominal = domain nominal;
   else effective = min(nominal, max(candidate, 600 mV)), non-rising, final check. Then "result NOT applied".
Differences from the design and the fork found in the code: research/svs-eem.md "Image 28e notes" (LIMITVALS VMIN = vendor
0x18 not the fork's 0x20; vendor interpolation; the two floors; coldest of four zones; one timeout max; segment split).
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28s.sh'` (baseline: rp4pro-boot28 built FRESH in
/Volumes/rp4build/out-rp4pro/obj-svs by build28e.sh 28s, controls saved by save-ctl-28s.sh as ctl-28s-* with sums ctl-28s.sha256,
ctl-28s-builtin.sha256 (4639 files), ctl-28s-ko.sha256 (1647 modules); 28s tarball in mods-28s/, not served), then
`orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28e.sh'` = build28e.sh 28e (obj-svs rebuilt in place) + pack16.sh 28e
obj-svs initramfs-tiny.cpio + check28e.sh 28e (check23z2.sh copy + 28e case; block in check28e-block.sh / check28e-objs.sh).
Logs out-rp4pro run28s.log, run28e.log, build28e.log (0 warnings; the two cpufreq objects also 0 with W=1), check28e.log. The
first check run stopped in the check itself (the EEM-object symbol whitelist lacked __ioremap_prot / arm64_use_ng_mappings /
seq_write / strcpy; the function compare needed normalizing for alignment nops and moved strings); only the check scripts
were changed after that, the build and image are the ones from 11:24 (rerun appended to run28e.log). obj-23z / obj-23u /
wt-boot23z / wt-boot23u were not used. Scripts copied to kernel/rp4pro-boot/ (build28e.sh, check28e.sh, check28e-block.sh,
check28e-objs.sh, run28s.sh, run28e.sh, save-ctl-28s.sh); host unit test of the computation kernel/rp4pro-boot/eem-ut/eem-ut.sh
(segment split, interpolation, clamp invariants; a 150 mV-low domain must fall back: UT PASS).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-28e.img sha256 721b2d383b8737a0fa5ae8c04d4ee1467bc5ff9e2c5fde4389be1be7ec010d30
  (18104320 B, rel 7.3.4-rp4pro-g731e9e3ec3af); kernel 0x110f462 + ramdisk 0x5a = 17888444 B = 17.060 MiB (8325956 B under
  25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g731e9e3ec3af.tar.gz (4066234 B) sha256
  0c398d3e8009cd701106e73d53af4a5f4b33333acc5b1fe1051a3dddec5ba77e, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (out-rp4pro/check28e.log, "== 28e checks PASS"; every FAIL line in it is a control that failed as it should): all
common checks (header vs fw167 boot_a, dtb section identical, FLG 0, tiny ramdisk, size rule, minimal cpio, cmdline, tarball
sha256 / vermagic / depmod -e, firmware sums, USB-C DT, idle states, SYST, sleep_guard; the cpufreq line made variant-aware:
28's driver = 21v's and 28e only adds lines) plus the 28e block, each new test with a control that must fail:
- release = HEAD 731e9e3ec3af, tree clean, differs from 26..29; branch = rp4pro-boot28 + exactly the two named commits, commit 1
  only the 4 cpufreq files, commit 2 only the fragment (control: base 27z fails); Makefile = one added line; exported series =
  the commits by patch-id; fragment = 28's + marker + eem=1 (control: eem=2 copy fails).
- driver source: 28e = 28 (= 21v) + 28 inserted lines in 5 places, none changed or removed; fy_26g26g, cci_26g26g, dvfs_row,
  rails_sane, table_sane, mcupm_write_tables, csram_intact, mcupm_mark_clusters, mcupm_start, mcupm_check_running, mcupm_set_idx,
  mcupm_build_tables, mcupm_read_rails, mcupm_ipi, mcupm_dvfs_ipi textually identical (control: one changed line in
  mcupm_write_tables fails).
- "no voltage change" at object level: fy_26g26g and cci_26g26g in .rodata, 512 B each, equal to the 28s object's; the EEM
  object's 32 undefined symbols are all on a whitelist (log, clock, ioremap, OF, thermal, time, sleep, string, seq_file: no
  driver table, no CSRAM, no regulator, no mailbox; control: the driver object itself fails it); driver.o disassembly vs 28s
  (normalized for addresses, alignment nops, in-function branch targets, moved strings): 24 functions unchanged incl.
  mcupm_ipi / mcupm_dvfs_ipi / csram_intact.isra.0, only mcupm_cpufreq_probe changed, and the probe (which inlines
  mcupm_start, mcupm_write_tables, table_sane, csram_intact in both builds) keeps all 192 relocations of 28s's probe and adds
  only the hook's 4 (mcupm_eem_run, debugfs_create_file_full, the "eem" string x2) (controls: a changed store in mcupm_ipi and a
  retargeted probe relocation both fail); EEM source: the table is a const pointer read once, no pointer casts (control: a
  (u16 *) cast copy fails).
- .config = 28's (ctl-28s = ctl-28) except CONFIG_CMDLINE (marker + eem=1) and INITRAMFS_SOURCE (control: 27z's fails);
  Image cmdline = Image-28.gz's with the marker and eem=1; cpio = 28's except VARIANT; board dtb byte-identical to 28's;
  svs@11278c00 disabled (control: an okay copy fails).
- new code present 7 of 7 (strings in object / vmlinux / Image, modinfo parm + parmtype eem:int, probe calls mcupm_eem_run,
  debugfs show calls mcupm_eem_show, vmlinux T symbols) and 0 of 7 in the 28s build (control: a disassembly with the call
  renamed fails).
- FP/SIMD: -mgeneral-regs-only in the .cmd of both cpufreq objects (drivers/cpufreq gets the arm64 default; control: image 23's
  pre-fix mtk_drm_crtc.o command lacks it); 0 FP/SIMD in the EEM object (1890 instructions) and the driver object (2747), every
  changed object = 28s's count (all 0), simdscan.py 0; positive controls in the same run aes-neonbs-core.o 996, image 23's
  pre-fix mtk_drm_crtc.o 131.
- built-in objects: vmlinux.a = 28s's 4637 + the EEM object; 4629 members byte-identical to 28s's WITH debug info, 10 differ,
  each explained (initramfs_data.o cpio, configs.o +8, idreg-override.pi.o / fdt.o cmdline string (+30 B, string moves and the
  15 fdt.o relocations into it checked), version / version-timestamp / module main / firmware_loader main / sys.o release or
  UTS, mediatek-cpufreq-mcupm.o = the hook) (controls: a flipped .text byte in sys.o fails; a cmdline told eem=2 fails);
  mtk-mcupm-lp.o, cpuidle/timer/wdt sleep objects, mtk_drm_crtc.o, mtk_dsi.o, chopin-dtb.o, mtk-svs.o, lvts_thermal.o
  byte-identical; vmlinux symbols = 28s's + the two objects' names.
- baseline = image 28: the 28s built-in objects equal ctl-28-builtin after strip-debug (4631 differ only in debug paths) except
  version-timestamp.o and vdso-wrap.o (vdso.so differs only in its 20-byte GNU build-id) (control: changed sys.o fails).
- modules: the 42 equal 28s's AND image 28's tarball's (94b1aba2) in every section except .modinfo release and build-id;
  modules.dep/alias/symbols/builtin/order = 28s's; builtin modinfo = 28s's + the 2 eem lines (control: flipped panfrost byte).
How to read it on the handheld (read-only, nothing to write):
- `uname -r` = 7.3.4-rp4pro-g731e9e3ec3af, cmdline has `rp4pro=firstboot28e ... mediatek_cpufreq_mcupm.eem=1`.
- `dmesg | grep -E "eem:|CHOPIN-DTB"` (about 100 lines at about 1 s, before "ipi 0"): "mode eem=1 (compute and log)", devinfo
  RES0-13 + seg word, "efuse FT_PGM=3 FT_BIN=0 seg=0x10" (expected on this unit), "segment guard: ... = FY_26G26G", per detector
  "before: SVSEN 0x00000000 ...", "svs CORESEL at start ...; picachu: ...", per domain a header line (INIT02 ok, coldest zone,
  guard), per segment "seg<n> fuse RES<k> OPP<a>..<b> ... FREQPCT30 ... VDESIGN30 0x... VOP30 ... v_hi/v_lo", per OPP
  "OPP<nn> <MHz> pct ..: nominal <uV> raw 0x.. <uV> +guard <uV> -> effective <uV> (<delta> uV)", any "FALLBACK"/"WARN" lines,
  and last "result NOT applied (eem=1, ...)". Then the 28 lines (ipi 0 / 10 / 1, "MCUPM CPU DVFS running") must follow as on 28.
- `cat /sys/kernel/debug/mtk-mcupm-cpufreq/eem`: the same report plus the notes and the line "csram guards + OPP table ==
  nominal FY_26G26G: yes (mode 1, cpufreq registered)". `cat /sys/module/mediatek_cpufreq_mcupm/parameters/eem` = 1.
- Save both to captures/run28e/ on every boot (dmesg lines + debugfs file + `cat .../state`).
Pass criteria (svs-eem.md s4 A1):
1. No FALLBACK line on this unit (all four domains "INIT02 ok"); "result NOT applied"; debugfs "== nominal FY_26G26G: yes";
   DVFS starts exactly as on 28 (cluster 0/1/2 "firmware at OPP 15", "MCUPM CPU DVFS running") and fpcheck 60 s = 0 events.
2. Plausibility (INF): every delta <= 0 and >= -100 mV; within a segment the deltas grow toward the faster OPPs; no "at a
   LIMITVALS bound" WARN; L or B at OPP 15 near 618.75 mV (stock's only datapoint, UNK).
3. Repeatability: the devinfo words and every VDESIGN30 / VOP30 / raw value IDENTICAL over at least three boots, one of them a
   cold boot (handheld off >= 30 min, then the guard line should show +8 if a zone reads <= 18 C); only the guard (and so
   effective) may change between warm and cold. Any raw value that changes between boots = stop: the computation is not
   deterministic and image B must not be built on it.
4. Timing: the "eem:" block costs well under 1 s of boot (INIT02 time is logged as "INIT02 of all detectors took N us").
Fallback: 28 (43ebbbd4). Escape hatch: none needed on the device (the result is never applied); eem=0 needs a rebuild
(CONFIG_CMDLINE_FORCE).
Verified (OBS build): everything in the check list above; the computation on synthetic INIT02 results (eem-ut). NOT shown /
assumed (INF/UNK): that INIT02 completes on this silicon when polled at about 1 s uptime (CPUs online, CPU-off idle states still
disabled until 60 s); that the therm clock + lvts-mcu bound is all INIT02 needs; that CORESEL 0x0fff010x (fork value, bit 8 =
LVTS temperature source) is right; that writing CORESEL / INTEN and leaving the block disabled has no effect on LVTS readings
(check: thermal zones read as before after the eem block); that IRQ SPI 0xa8 staying unrequested is harmless while INTEN is
set during the runs; the vendor-vs-fork VMIN choice (0x18); Picachu on other units; whether the raw results match what stock
EEM computed (no stock capture of VDESIGN30 exists).

### Image 28a (2026-12-05, SVS apply build agent; built + checked, NOT flashed, nothing pushed)
28a = image 28e + the SVS/EEM APPLY step (research/svs-eem.md v1, image B) + marker firstboot28a, cmdline
`mediatek_cpufreq_mcupm.eem=2`. Gate (owner): flash only after 28e's results agree over >= 3 boots incl. one cold boot. On
this unit, with 28e's boot-1/2 numbers, 28a applies NOTHING (see "Expected on this unit" below). Branch rp4pro-boot28a (LOCAL
ONLY, worktree /Volumes/rp4build/wt-svs; series kernel/rp4pro-boot/patches-run23/28a/0001-0002) = rp4pro-boot28e (731e9e3ec) + 2:
- 63dd92aaa cpufreq: mediatek-mcupm: SVS/EEM apply at DVFS start with eem=2 (mediatek-cpufreq-mcupm.c, -eem.c, -eem.h only).
- dd9846c83 rp4pro_28a.config = rp4pro_28e.config with firstboot28a and eem=1 -> eem=2; nothing else.
Parameter `mediatek_cpufreq_mcupm.eem` (0444): 0 = nominal, SVS not run; 1 = compute and log only (= 28e exactly); 2 = compute
and apply if every check passes. Nothing is stored: a boot with eem=0/1 is the nominal table. (CONFIG_CMDLINE is forced, so on
28a eem=1 needs a rebuild; fallback image 28e IS the eem=1 kernel.)
When it applies, and why there (design choice):
- Once in probe, after the 28e INIT02 computation and BEFORE mcupm_start(): the calibrated table replaces FY_26G26G in the table
  written to CSRAM before IPI_DVFS_INIT_PTBL; INIT_VOLT and DVFS_INIT are unchanged. The firmware never runs the nominal table
  first and then switches; it takes the calibrated one exactly as it takes the nominal one today.
- Why: svs-eem.md s3.1.2 ("write the result into the table that we hand the firmware at INIT_PTBL. The firmware path for the
  initial table is proven on hardware. The stock run-time path (+0x300 flag) never has been") and s5 risk #1 ("v1 avoids it").
  The stock run-time sequence (vendor cpuhvfs_update_volt(): voltage fields, then 1 to CSRAM +0x300 + 4*domain; 23v's
  mcupm_vmargin_apply) is what stock uses AFTER its firmware has started (EEM runs at late_initcall, then MON); its firmware
  semantics are UNK on our side. 28a therefore does NOT write the +0x300 flags at all (the driver has no store to them; the
  check proves it in source and object); the INIT_PTBL IPI is the signal for the initial table. The flags are shown read-only
  in debugfs (expected 0: mcupm_write_tables clears that area).
Checks before the apply (all or nothing; any failure = nominal FY_26G26G for ALL four domains + one line
"eem: APPLY REFUSED (<reason>): nominal FY_26G26G table"):
1. EEM object (mcupm_eem_effective / eem_apply_refusal): eem=2; eFuse words + SVS block ok; no global FALLBACK; NO FALLBACK
   AND NO WARN line at all (stricter than "no FALLBACK": the LIMITVALS-bound WARN also blocks); all four domains INIT02 ok;
   guard >= 3 steps; per OPP nominal - 100 mV <= eff <= nominal, eff >= 600 mV, eff >= min(nominal, raw + guard),
   non-rising; at least one OPP under nominal.
2. Driver, independently, against its own fy_26g26g (eem_tbl_check): <= nominal, <= 100 mV under, >= 600 mV, inside the vendor
   vproc range 600..1120 mV, non-rising; then table_sane() on the calibrated table.
3. Only then opp_tbl (the pointer dvfs_row() reads) = eem_tbl (a copy of fy_26g26g with only the vproc column replaced); set
   once, never changed. write_tables / csram_intact / table_sane are textually unchanged and so write and check the active
   table (read-back after write, after INIT_PTBL, after DVFS_INIT, as on 28).
Not handled (as 28): a CSRAM read-back failure with the calibrated table aborts the start like on 28 (no retry with nominal;
same SRAM, it would fail the same way).
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run28a.sh'` (= build28a.sh 28a + pack16.sh 28a obj-svs
initramfs-tiny.cpio + check28a.sh 28a). 28e's built objects were saved first by save-ctl-28e.sh as ctl-28e-* (ctl-28e.sha256,
ctl-28e-builtin.sha256 4640 files, ctl-28e-ko.sha256 1647 modules; Image = Image-28e.gz checked); boot-rp4pro-28e.img
(721b2d38) and its tarball (0c398d3e) untouched (re-verified by the check). obj-svs now holds 28a. Logs out-rp4pro
run28a.log, build28a.log (C: 0 warnings; the 18 DT warnings are 28e's), check28a.log. Scripts in kernel/rp4pro-boot/
(build28a.sh, run28a.sh, save-ctl-28e.sh, check28a.sh, check28a-block.sh, check28a-objs.sh); host tests
kernel/rp4pro-boot/eem-ut/apply-ut.sh (+ apply-ut.c, extract-apply.py).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-28a.img sha256 cf56494d7fc1c71eedfc15967352dcd6db028d28d4074973a4cd69c6510028de
  (18106368 B, rel 7.3.4-rp4pro-gdd9846c833d1); kernel 0x110fd4e + ramdisk 0x5a = 17890728 B = 17.062 MiB (8323672 B under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gdd9846c833d1.tar.gz (4066220 B) sha256
  257ddcabf2a054e8109ec571c1df70947de22fad35125d28d08fff77d8364211, copied with .sha256 to /Volumes/rp4build/rootfs/v11/
  (vendor firmware inside: never in git).
Check PASS (check28a.log "== 28a checks PASS"; every FAIL line in it is a control failing as it should): all common checks of
check28e.sh (header, FLG, tiny ramdisk, size, cmdline, tarball/vermagic/depmod, firmware, DT items, sleep) plus the 28a block:
- release = HEAD dd9846c833d1, differs from 26..29 and 28e; branch = 28e + exactly the 2 named commits, each only its files
  (control: base 28 fails); Makefile and DT sources unchanged; exported series = commits (patch-id).
- driver source vs 28e: only 7 of 28e's lines changed, all on a fixed list (eem text, dvfs_row -> opp_tbl, debugfs text, a
  comment); fy_26g26g, cci_26g26g, rails_sane, table_sane, mcupm_write_tables, csram_intact, mcupm_start, mcupm_check_running,
  mcupm_ipi, mcupm_dvfs_ipi and 9 more textually identical; no write to OFFS_EEM_S; opp_tbl = eem_tbl only in mcupm_eem_apply,
  called once in probe between mcupm_eem_run and mcupm_start (controls: a changed line in mcupm_write_tables, a copy writing 1
  to OFFS_EEM_S both fail). EEM source keeps 28e's const-table rule and drops the "eem=2 not built in" note (control: 28e's file
  fails).
- fragment / .config / Image cmdline / cpio = 28e's except marker, eem=1 -> 2, cpio path, VARIANT (controls: eem=1 copy, 28's
  config fail); board dtb byte-identical to 28e's and 28's; svs node disabled (control: okay copy fails).
- objects: vmlinux.a members = 28e's; 4629 of 4640 byte-identical to 28e's WITH debug info; 11 differ, each explained (cpio,
  configs.o, cmdline/release/UTS ones, the two cpufreq objects) (controls: a flipped sys.o byte, eem=1 as the new cmdline fail);
  mtk-mcupm-lp, sleep objects, mtk_drm_crtc, mtk_dsi, chopin-dtb, mtk-svs, lvts_thermal byte-identical.
- new code 8 of 8 present, 0 of 8 in 28e's build (control: the call to mcupm_eem_effective renamed fails); EEM object's 32
  undefined symbols on 28e's whitelist (no CSRAM / driver table / regulator / mailbox; control: driver object fails).
- driver.o per function vs 28e: 16 unchanged incl. mcupm_ipi / mcupm_dvfs_ipi; 9 changed only by data layout (new .data/.bss
  variables move the section-anchored offsets) / the dvfs_row pointer load (register allocation), each with the same calls,
  strings and store mnemonics as 28e (csram_intact.isra.0, mcupm_get, mcupm_target_index, mcupm_state_show, ...); probe keeps
  every call and string of 28e's except those of table_sane, now out of line and called from probe and mcupm_eem_apply
  (controls: a str->strb in mcupm_ipi, a retargeted probe call both fail). No store with offset 0x300..0x30c in the object.
- FP/SIMD: -mgeneral-regs-only in both cpufreq objects' commands; 0 FP/SIMD in both (2048 / 3190 instructions) and in every
  changed object, simdscan 0; positive controls aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131.
- modules = image 28e's tarball's in every section except .modinfo release and build-id (control: flipped panfrost byte);
  modules.* = 28e's; builtin modinfo = 28e's except the eem parameter description.
- host tests: apply-ut.sh 20 cases PASS (accept a plausible table and applied == logged effective; refuse eem=1, a FALLBACK
  domain, a WARN line, a global fallback, a domain not run, guard < 3, each clamp rule violated, eff == nominal, the 28e boot-1
  hardware values; the driver's own check catches each rule); controls: apply-ut FAILS with the WARN/FALLBACK refusal removed
  and with the driver's 100 mV rule removed; 28e's eem-ut.sh PASS on 28a's source.
Expected on this unit (from 28e boots 1-2, research/captures/run28e/): every domain FALLBACKs (raw + guard 106-181 mV under
nominal at the top OPPs, > 100 mV rule) and three LIMITVALS-bound WARNs => 28a logs "APPLY REFUSED (a FALLBACK or WARN line)"
and runs the nominal table: 28a behaves as 28e. It applies only on a unit whose numbers pass, or after the owner changes the
rules (not done here). See svs-eem.md "Image 28a notes" for the vendor-source assessment of these numbers.
How to verify on the handheld (read-only):
1. `uname -r` = 7.3.4-rp4pro-gdd9846c833d1; cmdline has `rp4pro=firstboot28a ... mediatek_cpufreq_mcupm.eem=2`;
   `cat /sys/module/mediatek_cpufreq_mcupm/parameters/eem` = 2. Install tarball 257ddcab.
2. `dmesg | grep -E "eem:|CHOPIN-DTB|MCUPM CPU DVFS"`: the 28e block, then either "eem: result passes every check (eem=2)" +
   "eem: APPLIED: calibrated table (4 domains, largest drop N uV) handed to MCUPM at INIT_PTBL" + after "MCUPM CPU DVFS running"
   "eem: firmware runs the CALIBRATED table ...", or "eem: APPLY REFUSED (<reason>): nominal FY_26G26G table". DVFS start lines
   as on 28 (cluster 0/1/2 "firmware at OPP 15").
3. `cat /sys/kernel/debug/mtk-mcupm-cpufreq/eem_table`: header (apply state, "active table CALIBRATED|nominal", "csram ... ==
   active table: yes", EEM flags 0 0 0 0), 64 lines "<dom> OPPnn MHz: nominal X uV active Y uV (delta) csram Z uV", last line
   "N of 64 OPPs differ from nominal; 0 csram words differ from the active table". Applied == logged: for every OPP the
   eem_table "active" and "csram" columns equal the dmesg "-> effective" value of the same domain/OPP (script: compare the two
   column sets; any difference or MISMATCH = stop). `cat .../eem` ends with "apply: ..." and "csram ... == active table
   (CALIBRATED): yes". Save dmesg lines, eem, eem_table, state to captures/run28a/ every boot.
4. Rails: `cat .../state` / railwatch.py at fixed OPPs (glitchctl.sh fix low/mid/top): firmware vproc of each rail >=
   max(active) of its two domains (LL+CCI = vproc2, L+B = vproc1); a rail BELOW the active table = the P20 firmware
   correction stacks on ours: stop, report.
Pass criteria (applied case): no FALLBACK/WARN, APPLIED line, eem_table 0 mismatches and active == logged effective; DVFS
starts as on 28; fpcheck all cores 60 s = 0 events; stability soak = svs-eem.md s4 image B legs (cpucheck + glitchprobe -t 110 -m
all at fix-low / fix-mid / performance / schedutil with loginloop.sh 600, PS2 load 20 min, a suspend/resume cycle then eem_table
still 0 mismatches) with the same zero counts as 28e on the same day; any event on 28a and none on 28e = stop, back to 28e,
report leg + OPP. Temperatures/clocks under fpcheck vs 28e: fpab-style ABBA (28e, 28a, 28a, 28e; fan fixed pwm1 128, hottest
zone < 40 C at each start): time to the 82 C passive trip, peak zone at 60 s, mean L/B kHz, cpu4/cpu7 fpcheck windows, mean
battery power; expect (INF) later trip / higher mean kHz / lower power at the same kHz on 28a. Refused case: pass = "APPLY
REFUSED" with the expected reason, eem_table "active table nominal", 0 mismatches, everything else as 28e.
Fallback: 28e (721b2d38; same computation, log only), then 28 (43ebbbd4).
Verified (OBS build/host): everything in the check list; the apply/refusal logic on synthetic and 28e-captured inputs. NOT
shown (INF/UNK): that the firmware runs a lowered INIT_PTBL table exactly like the nominal one (only the nominal table has run
on hardware); P20 interaction; anything at run time.

### Image 31 (2026-12-05, image-31 agent; built + checked, NOT flashed, nothing pushed)
31 = image 30 (29i + SGM41513 kept off) + the SVS/EEM per-chip CPU voltage calibration of 28e/28a, APPLIED at the DVFS start
(`mediatek_cpufreq_mcupm.eem=2`) with the owner's vendor-like rules of 2026-12-05 (FINDINGS P46: stock applies exactly 28e's raw codes;
details and the reasoning for the bound: research/svs-eem.md "Image 31 notes") + marker firstboot31. Branch rp4pro-boot31 (LOCAL ONLY,
own worktree /Volumes/rp4build/wt-31, obj dir out-rp4pro/obj-31; series kernel/rp4pro-boot/patches-run23/31/0001-0004, file copies
kernel/rp4pro-boot/31/) = rp4pro-boot30 (a07b446cc) + 4 commits:
- 06082261e = cherry-pick of 28e cd61f702f (EEM INIT02 object + hook, patch-id equal), 1ce8f42e0 = cherry-pick of 28a 63dd92aaa (apply
  at INIT_PTBL before mcupm_start, all or nothing, driver re-check, debugfs eem_table, no +0x300 flag writes; patch-id equal). The
  marker/config commits of 28e/28a (731e9e3ec, dd9846c83) are NOT picked.
- 9124ebe39 rule change (mediatek-cpufreq-mcupm-eem.c/.h, mediatek-cpufreq-mcupm.c): MAX_DROP_STEPS and the driver's
  EEM_MAX_DROP_STEPS 16 -> 32 (100 mV rule -> 200 mV nonsense bound, in the clamp, the refusal and eem_tbl_check); the "VDESIGN30 at a
  LIMITVALS bound" WARN becomes an INFO line (new eem_info(): "eem: INFO ...", kept in E.info, listed in debugfs eem, NOT counted in the
  blocking notes). Code diff vs 28a = exactly those lines (check: src31.py).
- f10bd2b44 rp4pro_31.config = rp4pro_30.config's CONFIG lines with firstboot31 and `mediatek_cpufreq_mcupm.eem=2` after the mode.
Rules (EEM object and, independently, the driver): effective = min(nominal, max(raw + guard, 600 mV)), non-rising toward the faster
OPPs; guard +3 steps (18.75 mV) always = stock's hot case, +8 (50 mV) when the coldest zone of the domain is <= 18 C or a zone is
unreadable; floor 600 mV kept (vendor 550); never above nominal; a candidate > 200 mV under nominal = FALLBACK; all four domains or
none (any FALLBACK / blocking WARN / INIT02 failure / global fallback = nominal FY_26G26G for all, "eem: APPLY REFUSED (...)"); eFuse
(FT_PGM, RES1, segment 0x10), Picachu, SVS-block idle and lvts-mcu checks unchanged; driver eem_tbl_check (<= nominal, <= 200 mV
under, >= 600 mV, vendor vproc range, non-rising) and table_sane() unchanged otherwise. No per-unit values: each handheld runs its
own INIT02 at boot; the result is only the runtime one.
Expected on this unit (host test apply-ut31 with research/captures/run28e/raw-boot1.txt, = boot 2 = cold boot 3): APPLIED, all four
domains. Warm (+3): OPP0 LL 837.5 mV (nominal 1000), L 931.25 (1050), B 931.25 (1050), CCI 912.5 (1000); largest drop 168.75 mV (CCI);
slowest OPPs held at the 600 mV floor (LL OPP12-15, L OPP14-15, B OPP15, CCI OPP15). Cold (+8, zone <= 18 C at probe): OPP0 868.75 /
962.5 / 962.5 / 943.75 mV. Three "eem: INFO ... LIMITVALS ..." lines (LL seg1, L seg2, CCI seg2) are expected and do not block.
Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run30s.sh'` (baseline: rp4pro-boot30 built fresh in obj-31 by build31.sh 30s,
release ga07b446cce8d = 30's; controls ctl-30s-* by save-ctl-30s.sh: 4640 members, 4642 builtin files, 1646 modules; 30s tarball in
mods-30s/, not served), then the 31 commits, then `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run31.sh'` = build31.sh 31 +
pack16.sh 31 obj-31 initramfs-tiny.cpio + check31.sh 31 (check30.sh copy + 31 case; block in check31-block.sh / check31-objs.sh /
check31-fd.py). The first check run stopped in the check itself (objs28a.py extraction pattern, check31-fd.py not yet written); only
check scripts changed afterwards, build and image are the 14:44 ones (rerun noted in run31.log). 28a's two cpufreq objects + .cmd were
copied read-only from obj-svs (release gdd9846c833d1, Image = Image-28a.gz) to out-rp4pro/ctl-28a-cpufreq/ (ctl-28a-cpufreq.sha256).
wt-boot23z/obj-23z, wt-boot23u/obj-23u, wt-svs/obj-svs, wt-chg/obj-chg not written (obj-chg / obj-svs read only). Scripts copied to
kernel/rp4pro-boot/ (build31.sh, run30s.sh, run31.sh, save-ctl-30s.sh, check31.sh, check31-block.sh, check31-objs.sh, check31-fd.py);
host tests kernel/rp4pro-boot/eem-ut/apply-ut31.sh/.c and eem-ut31.sh/ut31.c (28a's apply-ut and 28e's eem-ut left unchanged).
No compiler warning in the two cpufreq objects (build31.log).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-31.img sha256 050c26a1806695f9909698e6021cee876e55d8a9ac76f5f8ef649dd2b4b5a90b
  (18112512 B, rel 7.3.4-rp4pro-gf10bd2b44feb); kernel 0x111172d + ramdisk 0x5a = 17897351 B = 17.068 MiB (8317049 B under 25 MiB).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-gf10bd2b44feb.tar.gz (4068043 B) sha256
  8cf32865626ac84cb81cf8e682c2ef5dafcb2d3544e090e349ac523d63492a0b, copied with its .sha256 to /Volumes/rp4build/rootfs/v11/ (vendor
  firmware inside: never in git).
Check PASS (out-rp4pro/check31.log, copy research/captures/run30/check31.log, "== 31 checks PASS"; every FAIL line in it is a control
failing as it should): all common checks (header, FLG 0, tiny ramdisk, size, cmdline with eem=2, cpio, tarball / vermagic / depmod,
firmware, DT items, sleep) plus the 31 block:
- release = HEAD f10bd2b44feb, differs from 26..30, 28e, 28a, 28w; branch = 30 + the 4 commits, picks = cd61f702f / 63dd92aaa by
  patch-id, each commit only its files (control: base 29i fails); Makefile +1 line; DT / power / soc / thermal sources unchanged;
  exported series and repo copies = commits.
- source vs 28a: code (comments stripped) differs by exactly the 25 listed lines in the EEM object, 0 in the header, the one #define in
  the driver (controls: floor 550 mV, the unreadable-zone +8 removed, the driver's 200 mV bound removed: each fails).
- fragment / .config / Image cmdline / cpio = 30's + marker + eem=2 (controls: eem=1, 29i's config); board dtb byte-identical to 30s's
  and image 30's; svs@11278c00 disabled (control: okay copy fails).
- controls: boot-rp4pro-30.img e8f60180, 30's tarball e7fef9c1, ctl-30s sums, 30s = image 30's build (obj-chg) in release, dtb,
  builtin modinfo, config, member list and every built-in object after strip-debug (control: changed sys.o fails);
  boot-rp4pro-28a.img cf56494d, ctl-28a-cpufreq sums.
- objects vs 30s: vmlinux.a = 30s's 4640 + the EEM object; 4632 byte-identical WITH debug info, 10 differ, each explained (cpio,
  configs.o, release / UTS / cmdline ones, the driver object, the new EEM object) (controls: flipped sys.o, eem=1 as the cmdline);
  byte-identical by name: mtk-mcupm-lp, cpuidle-psci, dt_idle_states, timer-mediatek, mtk_wdt, mtk_drm_crtc, mtk_dsi, chopin-dtb,
  mtk-svs, lvts_thermal, thermal_core, rp4pro-sgm41513, pwm-fan, mt6577_auxadc, ntc_thermistor, i2c-mt65xx, .vmlinux.export.o.
- cpufreq objects vs 28a's (per function, normalized, cut at symbol size): driver.o 30 functions identical, only mcupm_eem_apply
  differs by one instruction (add #0x10 -> #0x20 = the bound); EEM object 8 identical, new eem_info, eem_apply_refusal (one immediate
  #0x10 -> #0x20 + the 200 mV text), eem_report (+1 eem_out call for the INFO lines), mcupm_eem_run (eem_note -> eem_info once; clamp
  add #0x10/#0x50 -> #0x20/#0x60, FALLBACK text 100000 -> 200000 uV), same strings otherwise and same stores (controls: a store
  changed in mcupm_ipi, 28a's driver object as the new one, the clamp bound back to #0x10: each fails). No store at +0x300..0x30c.
  EEM object's 32 undefined symbols on 28e's whitelist (control: driver object fails).
- FP/SIMD: -mgeneral-regs-only in both cpufreq .cmd files (control: image 23's pre-fix mtk_drm_crtc.o lacks it); 0 FP/SIMD in the EEM
  object (2113 instructions) and the driver (3190), every changed object = 30s's count (0), simdscan 0; positive controls
  aes-neonbs-core.o 996, image 23's pre-fix mtk_drm_crtc.o 131 (control: equality test aes vs pwm-fan fails).
- new code 8 of 8 present (200 mV and INFO strings, apply / debugfs strings, no 28a rule strings left, modinfo eem int, probe ->
  mcupm_eem_run / mcupm_eem_effective, vmlinux T symbols), 0 of 8 in 30s (controls: call renamed; 28a's EEM object lacks the 31 strings).
- vmlinux symbols = 30s's + the two objects' names; modules = image 30's tarball in every section except release / build-id (control:
  flipped panfrost byte); modules.* = 30's; builtin modinfo = 30s's + the eem parameter (description, int).
- host tests: apply-ut31.sh 34 cases PASS: R0 the boot-1 VDESIGN30 bytes through the interpolation give exactly the captured 64 codes;
  ACCEPT 28e's real values warm and cold, with 3 INFO lines, exactly-200-mV table, synthetic plausible; REFUSE eem=1, a domain FALLBACK
  (> 200 mV), an INIT02 timeout, a domain not run, a global FALLBACK, a blocking WARN, rising, above nominal, under 600 mV, > 200 mV
  under, guard < 3, under raw + guard, missing raw, eff == nominal (each refused by the EEM object itself); the driver's own check
  catches above nominal, rising, > 200 mV, < 600 mV, accepts the real table. Controls: apply-ut31 fails with each of 6 mutants (EEM bound
  16, driver bound 16, driver bound removed, WARN refusal removed, floor refusal removed, rising refusal removed); 28a's apply-ut fails
  on 31's source. eem-ut31.sh PASS (control: fails on 28a's EEM source).
Not shown (INF/UNK): anything at run time; that the firmware runs a lowered INIT_PTBL table like the nominal one (only the nominal table
has ever run on hardware); the P20 firmware deviation stacking with ours; stability at these voltages under our kernel (stock runs the
same codes 18.75 mV lower at normal temperature: INF strong support, not proof); other units' calibration.
On-handheld checks (owner go to flash; all read-only):
1. Flash 31, install tarball 8cf32865. `uname -r` = 7.3.4-rp4pro-gf10bd2b44feb, cmdline `rp4pro=firstboot31 mediatek_cpufreq_mcupm.mode=1
   mediatek_cpufreq_mcupm.eem=2`; `cat /sys/module/mediatek_cpufreq_mcupm/parameters/eem` = 2.
2. `dmesg | grep -E "eem:|CHOPIN-DTB|MCUPM CPU DVFS"`: the 28e block with 3 "eem: INFO ... LIMITVALS" lines, NO "FALLBACK", no "WARN";
   per domain "INIT02 ok ... effective = calibrated"; per OPP "-> effective" = the expected values above (warm) or cold ones; then
   "eem: result passes every check (eem=2)", "eem: APPLIED: calibrated table (4 domains, largest drop 168750 uV) handed to MCUPM at
   INIT_PTBL", DVFS start lines as on 30 (cluster 0/1/2 "firmware at OPP 15", "MCUPM CPU DVFS running"), then "eem: firmware runs the
   CALIBRATED table". "APPLY REFUSED" on this unit = stop and capture.
3. `cat /sys/kernel/debug/mtk-mcupm-cpufreq/eem_table`: "active table CALIBRATED", "csram ... == active table: yes", flags 0 0 0 0, the
   64 lines with active == csram, no MISMATCH, last line "N of 64 OPPs differ from nominal; 0 csram words differ". Script: every
   eem_table "active" and "csram" value == the dmesg "-> effective" of that domain/OPP (0 mismatches). `cat .../eem` ends "apply:
   APPLIED ..." and "csram ... (CALIBRATED): yes", INFO lines listed. Save dmesg lines, eem, eem_table, state to captures/run31/.
4. Rails: `cat .../state` / railwatch.py at fixed OPPs: firmware vproc of each rail >= max(active) of its two domains (LL+CCI = vproc2,
   L+B = vproc1); below = P20 stacking: stop.
5. SGM state as image 30: "rp4pro-sgm41513 ... after: 01=8b 04=58", i2cget -f read-back equal. Fan as 30: pwm1 77 at boot,
   board-thermal ~38 C idle.
Tests (each with image 30 as the control on the same day): fpcheck all cores 60 s = 0 events at each step of a soak; an A/B of
temperatures and clocks under fpcheck vs image 30 (ABBA 30, 31, 31, 30; fan fixed; hottest zone < 40 C at each start: time to the 82 C
passive trip, peak zone at 60 s, mean L/B kHz, cpu4/cpu7 fpcheck windows, battery power); a 30 min game/desktop soak (sway + RetroArch,
a PS2 title) with fpcheck / dmesg clean; sleep/resume cycles (state 3 and 4), after each resume eem_table still 0 mismatches and
"active table CALIBRATED". Any event on 31 and none on 30 = stop, back to 30, report leg + OPP.
Fallback: image 30 (e8f60180). eem=0/1 needs a rebuild (CONFIG_CMDLINE is forced).
