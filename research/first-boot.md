# RP4 Pro mainline first boot: what was built and why

Date: 2026-12-02. Built in the OrbStack Debian VM. No device was touched (no adb,
fastboot or mtk command was run). Tags as in the other reports: OBS = seen in a
file (path:line / byte offset), DER = computed, INF = inference (with the check
that confirms it), UNK = open.

## 1. Outputs

| What | Path |
|---|---|
| Boot image (header v2) | /Volumes/rp4build/out-rp4pro/boot-rp4pro.img (17995776 bytes, sha256 5468db16...cff52a) |
| Kernel (gzip, FLG=0, no FNAME) | /Volumes/rp4build/out-rp4pro/Image.gz (16762143 bytes; Image 45619712) |
| Board DTB (also embedded in the Image) | /Volumes/rp4build/out-rp4pro/mt6893-retroid-rp4pro.dtb (158002 bytes) |
| Initramfs | /Volumes/rp4build/out-rp4pro/initramfs.cpio.gz (1017938 bytes; also built into the Image) |
| Build tree | /Volumes/rp4build/out-rp4pro/obj (O= build dir) |
| Text copies | /Volumes/external2/rp4pro/kernel/rp4pro-boot/ (DTS, disabled.dtsi, defconfig, initramfs init + list, format-patch of the commit, python tools) |

Boot it (RAM only, nothing is flashed):

    fastboot boot /Volumes/rp4build/out-rp4pro/boot-rp4pro.img

## 2. Branch and commits

Kernel tree /Volumes/rp4build/mt6891-linux, origin = MT6891-Mainline/linux (PUBLIC, not ours).
Nothing was pushed. Branch rp4pro-boot has no upstream configured (git branch --unset-upstream).

| Commit | What |
|---|---|
| 48783d25a | origin 7.3.4-mt6893-xiaomi-chopin (shallow fetch, depth 1) |
| fa130c307 | cherry-pick of e1a2d9096 "Input: add Retroid Pocket 4 Pro gamepad driver (UART MCU)" |
| 353d8674d | "arm64: mt6893: Retroid Pocket 4 Pro first-boot board tree and defconfig" |

Committer: skiretic <skiretic@users.noreply.github.com>.

## 3. Embedded-DTB hook (task 2): exactly what changed

The M6891 tree replaces LK's FDT in setup_arch() with a tree linked into the Image
(arch/arm64/kernel/setup.c, block after setup_machine_fdt(); OBS). setup.c is unchanged.

- arch/arm64/Kconfig.platforms: new choice "MT6893 board tree embedded in the kernel
  image": MT6893_EMBEDDED_DTB_CHOPIN (default) / MT6893_EMBEDDED_DTB_RP4PRO.
  chopin_defconfig does not mention it, so chopin keeps building its own tree.
- arch/arm64/kernel/chopin-dtb.S: `.incbin` picks rp4pro-board.dtb under
  `#ifdef CONFIG_MT6893_EMBEDDED_DTB_RP4PRO`, else chopin-board.dtb. Symbol names
  (_binary_chopin_board_dtb_start/end) are kept, so setup.c needs no change.
- arch/arm64/kernel/Makefile: `board-dtb-$(CONFIG_...)` selects which dtb is a target
  and a dependency of chopin-dtb.o.
- arch/arm64/kernel/rp4pro-board.dts (new): `#include "../boot/dts/mediatek/mt6893-retroid-rp4pro.dts"`.
- arch/arm64/boot/dts/mediatek/Makefile: also builds mt6893-retroid-rp4pro.dtb.
- OBS: the built embedded dtb (obj/arch/arm64/kernel/rp4pro-board.dtb) is byte-identical to
  the standalone mt6893-retroid-rp4pro.dtb (cmp).
- Not tested: a chopin build after this change (the choice default keeps it on chopin; INF).

Two chopin-only bring-up aids had to follow the board (they write fixed physical addresses):

- arch/arm64/kernel/head.S: the pre-MMU "K00..K03" stripes painted 0x78e0c000 / 0x77a20000
  (chopin framebuffers; plain System RAM on the RP4). With RP4PRO they paint 0x7eb90000
  (green) and 0x7e3b0000 (red) with a 3072-byte stride. The log_store tag writes
  (0x7ffbf000 ring, SRAM header 0x11df00) are unchanged: OBS same addresses on the RP4
  (live.dts mblock-5-log_store 0x7ffbf000; LK /chosen log_store = <0xdf1100 ...> = 0x0011df00 LE).
- drivers/misc/mtk-logstore-console.c: same retarget (FB_CAND0 0x7eb90000, FB_CAND1 0x7e3b0000,
  stride 3072, region = mblock-18-framebuffer 0x7e3b0000+0xc4e000, mirror size 3072*1334).
  The driver's existing 2 s mirror copies CAND0 into CAND1, so fbcon is visible whichever
  buffer LK leaves scanning. Its "[mtk-fb]" lines read the OVL/RDMA address registers at
  boot, which answers the live-buffer question in the log.

## 4. Board DTS decisions (task 1)

File: arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro.dts (+ -disabled.dtsi).
Base: mt6893.dtsi from the 7.3.4 branch. The dtsi is not standalone (OBS: compiling it alone
fails on 12 labels: gic, clk26m, clk12m, extcon_usb, mmc_fixed_*, mt6360_pmu,
mt_pmic_vmch_ldo_reg, u2port, ufs_fixed_vcc, vusb33, wifi_mem). The board file supplies
gic/clocks/vusb33/tphy+u2port/wifi_mem (copied from chopin with chopin's phandle values),
and drops the other references with /delete-property/ on nodes it disables.

| Item | Decision | Source |
|---|---|---|
| model/compatible | "Retroid Pocket 4 Pro"; "retroid,rp4pro", "mediatek,mt6893" | task |
| /memory | reg <0 0x40000000 2 0> (8 GiB). Informational: setup_machine_fdt() already took /memory from LK's tree before the swap | OBS live.dts:1357-1359; OBS expdb "orig_dram num: 0x2" (gap 1.1); OBS setup.c comment + fdt.c |
| initrd | NOT in /chosen: a second early_init_dt_scan_chosen() would overwrite LK's linux,initrd-* (chopin's DTS hardcodes stale values) | OBS drivers/of/fdt.c:806-834; OBS live.dts chosen has initrd-start 0x51100000 |
| reserved-memory | every fixed-address LK mblock region of the live stock tree, no-map exactly as LK set it | OBS live.dts:3454-3693 |
| framebuffer region | mblock-18 0x7e3b0000+0xc4e000 made no-map (needed: arm64 refuses ioremap of mapped RAM) | OBS live.dts; chopin-usb.dtsi comment (simplefb -12 failure on chopin) |
| extra LK regions | logo_db 0x7d3b0000+0x1000000 and display-others_logo_fb 0x7cfc0000+0x3f0000 reserved no-map | OBS expdb mblock_reserve-R lines; OBS proc_iomem.txt hole 0x7d3b0000-0x7e3affff |
| dynamic pools | omitted (ssmr cma, ion, consys, wifi, gps, sspm/mcupm/adsp/scp share, dummy reads) | DER: every unexplained /proc/iomem hole matches one of their sizes (scp 0x320000 @0x8f000000, consys 0x450000 @0x8fb00000, sspm+mcupm 0xb10000 @0x9eff0000, wifi 0xf20000 @0xbc000000, gps 0x100000 @0xbdf00000, ion 0xc000 @0xbff74000) |
| ramoops | LK's pstore region 0x48090000+0xe0000 stays no-map; ramoops attached from the cmdline with the STOCK layout (mem 0xe0000, record 0x1000, console 0x40000, ftrace 0x1000, pmsg 0x10000, ecc 0) so stock Android can parse it after a warm reboot. No collision: aee_debug_kinfo ends at 0x48090000, minirdump starts at 0x48170000 | OBS dmesg.txt:38,190 ("attached 0xe0000@0x48090000, ecc: 0/0"); stock 4.19 defaults record/ftrace = 4096 (INF from 4.19 ramoops.c) |
| simple-framebuffer | reg 0x7eb90000 size 0x3e9000, 750x1334, stride 3072, "a8r8g8b8" | OBS expdb: every fastboot session logs "mt_disp_update: 0x7eb90000" and OVL "module 1 layer 0 addr=0x7eb90000 pitch=3072 fmt=eBGRA8888" (@133693454.., @133669022); normal boots switch to 0x7e3b0000 at mt_disp_show_boot_logo (@132195266, @132937328) |
| why not 0x7e3b0000 (task said so) | the image is started with "fastboot boot", i.e. from fastboot mode; no log of a fastboot-boot exists, so which buffer is live at handoff is UNK. The logstore mirror covers 0x7e3b0000 too (2 s lag) | INF; confirm with the stripe colour or the [mtk-fb] lines |
| alpha | OVL layers have aen=1, alpha=255 (per-pixel alpha on BGRA). simplefb sets alpha 0xff in its palette, so fbcon pixels are opaque | OBS expdb OVL lines; OBS drivers/video/fbdev/simplefb.c:62-66 |
| top layer | OVL module 0 layer 1 (0x7e7a0000, pitch 3000) is also enabled in every session; INF it is transparent, since LK's fastboot text in 0x7eb90000 is visible | OBS expdb; INF |
| keys | no gpio-keys: RP4 uses the same MTK keypad as chopin (kp@10010000, map 0x73/0x72, sw-pwrkey 0x74) plus MT6359 PWRKEY; both are in the dtsi and kept | OBS live.dts:8701-8719 vs mt6893.dtsi:2343; gap 1.7 |
| uart0 | enabled, ttyS0 921600 (stock console); pads UNK | OBS proc_cmdline.txt |
| uart1 + gamepad | &apuart1 okay, child `gamepad { compatible = "retroid,rp4pro-gamepad"; power-gpios = <&pio 22 GPIO_ACTIVE_HIGH>; }`; pins left as LK muxed them | OBS controller-re.md D2-D5, D8; panel-nt36672a.md 2 |
| USB | chopin's approach unchanged: mtu3 usb@11201000 dr_mode otg + usb-role-switch, default peripheral, no vbus-supply, high-speed; tphy u2port with force-session-valid. Only change: phys = <&u2port PHY_TYPE_USB2> (the dtsi spells 3 as "&mt6360_pmu") | OBS mt6893.dtsi:6208-6261; chopin dts:2334-2355 |
| disabled | UFS, mmc0, msdc1, wifi, SPMI (MT6315 CPU/GPU rails: slave ids not checked), SVS, CCI, all spi0-7 and i2c0-13 (no RP4 children yet), UFS PHY, SCPSYS power-controller (so no SPM power register is written), and the whole display/SMI/M4U/GCE/disp_pwm/mali block | -disabled.dtsi; list from tools/fdt_bindable.py |
| still bound | clocks (topckgen/infracfg_ao/apmixed/...), pinctrl, toprgu watchdog (kept so a running LK watchdog is serviced; INF), pwrap + MT6359 (keys, RTC, accdet, auxadc), keypad, LVTS thermal, uart0/1, mtu3+xhci, tphy, simplefb, log_store | OBS bindable3.txt in out-rp4pro |

## 5. Defconfig decisions (task 3)

arch/arm64/configs/rp4pro_defconfig = chopin_defconfig edited in place + an appended RP4 block.

- On: MT6893_EMBEDDED_DTB_RP4PRO, FB_SIMPLE, FRAMEBUFFER_CONSOLE (+ROTATION), VT, FONTS
  (8x16, SUN12x22, TER16x32), PSTORE/PSTORE_RAM/PSTORE_CONSOLE/PSTORE_PMSG, SERIAL_DEV_BUS +
  SERIAL_DEV_CTRL_TTYPORT, INPUT_JOYSTICK + JOYSTICK_RETROID_POCKET=y, USB_MTU3(+DUAL_ROLE),
  USB_ROLE_SWITCH, USB_CONFIGFS=y (was m) + ACM + LIBCOMPOSITE, DEVTMPFS(+MOUNT),
  BLK_DEV_INITRD, INITRAMFS_SOURCE (fallback copy of the initramfs inside the Image),
  MTK_LOGSTORE_CONSOLE (kept from chopin), LOCALVERSION "-rp4pro".
- Off: DRM_MEDIATEK/_V2 (+DP/HDMI), DRM_PANEL_K10A, DRM_SIMPLEDRM, MTK_MMSYS, MTK_MML,
  MTK_IOMMU, (MTK_SMI then drops out), MTK_COMBO Wi-Fi, NT36xxx touch, WL2866D, FB_EFI,
  HIBERNATION. Reason: nothing may reprogram or power down LK's display pipe.
- CONFIG_CMDLINE (CMDLINE_FORCE=y; LK's cmdline is ignored, LK still reads bootopt from the header):

      console=ttyS0,921600n8 console=tty0 earlycon=mtk8250,mmio32,0x11002000
      clk_ignore_unused pd_ignore_unused regulator_ignore_unused swiotlb=0
      iommu.passthrough=1 loglevel=8 panic=0 consoleblank=0 printk.devkmsg=on
      fbcon=rotate:0 fbcon=font:SUN12x22 log_buf_len=4194304 rdinit=/init
      pstore.kmsg_bytes=262144 ramoops.mem_address=0x48090000 ramoops.mem_size=0xe0000
      ramoops.record_size=0x1000 ramoops.console_size=0x40000 ramoops.ftrace_size=0x1000
      ramoops.pmsg_size=0x10000 ramoops.ecc=0 rp4pro=firstboot1

  earlycon has no baud on purpose: the 8250 early code then keeps LK's 921600 divisor instead
  of recomputing it with a guessed uartclk (INF). tty0 is last, so /dev/console = the panel.
  panic=0 keeps a panic on screen. SUN12x22 gives 62x60 characters (8x16 would be ~1.2 mm tall).

## 6. Initramfs (task 4)

Static Debian busybox 1.37.0 (busybox-static 1:1.37.0-6+b9) + /init, packed with the kernel's
gen_init_cpio (includes /dev/console, /dev/null, /dev/tty1 nodes), gzip -9 -n.
/init: mounts proc/sys/devtmpfs/devpts/configfs/pstore/debugfs/tmpfs; prints to tty1 and
/dev/kmsg a banner, uname -a, /proc/cmdline, /proc/fb, MemTotal, online CPUs, pstore
contents of the previous boot, key dmesg lines ([mtk-fb], simplefb, ramoops, gamepad, mtu3,
udc), the N:/H: lines of /proc/bus/input/devices, then 5 s of raw events from the
"Retroid Pocket Controller" event node (byte count + hexdump). Waits up to 10 s for a UDC,
builds a configfs ACM gadget (1d6b:0104, serial "rp4pro-firstboot"), copies its report to
/dev/pmsg0, writes an inittab and execs busybox init: shell on tty1 and a shell on ttyGS0
(respawned). If the exec fails, it loops forever (PID 1 never exits).

## 7. Header comparison (task 5)

tools/compare_hdr.py stock = dumps/fw167/boot_a.bin, new = boot-rp4pro.img:

| Field | Result |
|---|---|
| kernel_addr 0x40080000, ramdisk_addr 0x51100000, second_size 0, second_addr 0, tags_addr 0x47c80000, page_size 2048, header_version 2, os_version 12.0.0 / patch 2023-08 (raw 0x18000178), name "", cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug", recovery_dtbo 0/0, header_size 1660, dtb_size 210272, dtb_addr 0x47c80000 | same |
| dtb section bytes | IDENTICAL (copied from stock; DT-table container, 1 entry) |
| kernel_size | differs (stock 11691309, new 16762143) - expected |
| ramdisk_size | differs (stock 15306441, new 1017938) - expected |
| id (SHA1 over the payloads) | differs - expected, follows the payloads |
| kernel payload | gzip, FLG byte 0x00 (no FNAME), as LK requires |

unpack_bootimg (Debian mkbootimg 34.0.5) reads the new image back with the same values.
mkbootimg flags: --header_version 2 --base 0 --kernel_offset 0x40080000 --ramdisk_offset
0x51100000 --second_offset 0 --tags_offset 0x47c80000 --dtb_offset 0x47c80000 --pagesize 2048
--os_version 12.0.0 --os_patch_level 2023-08 --dtb <stock dtb section>.

Image placement: header image_size 0x2c50000 -> ends at 0x42cd0000, below LK's FDT at
0x47c80000 (DER).

## 8. Expected on-screen behaviour

1. Fastboot screen, then LK jumps (no new LK logo expected from "fastboot boot"; INF).
2. Within a second: coloured stripes at the top of the panel, one 16-line band per early boot
   stage (head.S K00-K03, then setup.c breadcrumbs). Green = 0x7eb90000 is live, red =
   0x7e3b0000 is live. A solid blue top band = stuck in __enable_mmu.
3. fbcon takes over (penguin logo row, then kernel log, SUN12x22 font). If the live buffer is
   0x7e3b0000 the text appears through the mirror, refreshed every 2 s.
4. The banner, input devices, 5 s gamepad window ("press buttons"), USB gadget status, then a
   shell prompt "rp4pro#" on tty1 (no keyboard on the device; use the USB shell).
5. Host side: a CDC ACM port appears (Linux /dev/ttyACM0, macOS /dev/cu.usbmodem*); open it at
   any baud for a root shell.

## 9. Recovery

"fastboot boot" only loads the image into RAM; no partition is written. Any reboot returns
to stock Android: `reboot` in a shell (USB or tty1), or hold power ~10 s (PMIC reset).
Stock boot_a, dtbo_a and vbmeta are untouched.

## 10. If the screen stays at the LK/fastboot picture or goes black

Read-back order (all from rooted stock Android after the next boot, read-only):

1. Warm reboot is best (`reboot` from the USB shell, or a kernel panic -> panic=0 waits, so
   then hold power). Pstore survives a warm reset; a long power-press is a PMIC reset that may
   or may not keep DRAM (UNK).
2. Boot stock Android, then as root:
   `ls -l /sys/fs/pstore/` and `cat /sys/fs/pstore/console-ramoops-0` (our kernel log, same
   layout as stock), `cat /sys/fs/pstore/pmsg-ramoops-0` (the init report), dmesg-ramoops-*
   (panic records). Stock attaches ramoops at the same address with the same sizes (OBS
   dmesg.txt:190), so it should parse our records. Copy them off before the next boot.
3. If pstore is empty (death before ramoops probes): the log_store ring. MT6891's
   mtk-logstore-console mirrors every printk into 0x7ffbf000 (+0x800 low window, +0x20000 high
   window) and head.S drops "K00".."K03" tags there; LK relays the ring into the expdb
   partition on the next boot. Dump expdb as root (`dd if=/dev/block/by-name/expdb
   of=/sdcard/expdb.img`) and search it for "K00", "[BC " and "rp4pro".
4. Stripe reading without any log: no stripes at all = died before head.S (LK refused the image
   or decompression failed; check the LK log in expdb for "decompress kernel image fail" or
   "dtb_overlay fail"); stripes but no text = fbcon not on the live buffer or simplefb failed
   (look for "[mtk-fb]" and "simple-framebuffer" in the logs); blue band = MMU enable stuck.
5. Screen goes black after the stripes: something powered the display down. Look in the log for
   a driver touching disp/SMI/power domains, and for pd_ignore_unused/clk_ignore_unused in
   the printed command line.

## 11. Open risks

- Live buffer at handoff from "fastboot boot": 0x7eb90000 (INF) vs 0x7e3b0000; mirrored both
  ways round, stripe colour tells. Stride 3072 is OBS for both buffers; 3000 belongs to
  0x7e7a0000 (top layer, INF transparent).
- Memory map: reserved list = live LK tree; dynamic vendor pools left to the allocator.
  If LK's own logo/aux buffers outside mblock-18 are read by a still-running block, pages
  could be reused (INF low; logo_db/others are reserved anyway).
- LK dtbo application: boot.img keeps the stock DT-table dtb section byte for byte, so LK
  should apply dtbo_a as on every stock boot (OBS chopin behaviour, BOOT-CHAIN.md). If LK
  prints "dtb_overlay fail" the image is refused before the kernel runs.
- earlycon/ttyS0 output is unobservable (UART0 pads UNK).
- MT6359 regulators and LVTS thermal are bound; CPU DVFS is not (SPMI off), so CPUs stay at
  LK's OPP and the fan is not driven: keep the session short.
- The gamepad driver power-cycles the MCU (GPIO22 requested low, then high) at probe.
- head.S still writes the log_store SRAM header at 0x11df00 as on chopin (same SoC, INF safe).

## Run 1 (2026-12-02 ~19:03): `fastboot boot boot-rp4pro.img` -> LK panic, kernel never ran

Evidence: research/captures/firstboot1/ (expdb-after.img / .txt, console-ramoops-0.txt,
pmsg-ramoops-0.bin), LK disassembly of dumps/fw167-adb/lk_a.img (512-byte header stripped,
load base 0x48200000, Thumb-2, llvm-objdump).

- OBS (expdb-after.txt:103784-103817): `download:01129800` (= 17995776 bytes, our image),
  then `[fastboot: command buf]-[boot]`, `boot image is NULL`,
  `panic (caller 0x4822c8af): boot image decapsulate fail!`. The next lines are a new
  GenieZone/LK boot. That explains ro.boot.bootreason = lk_crash: LK panicked and reset.
- OBS: no "booting linux", "jump to linux", "boot linux-64 via EL2" and no K00 tag after that
  download; console-ramoops holds only the previous stock session. DER: our kernel never got
  control, so the empty screen (no stripes) is expected.
- OBS (disassembly): cmd_boot is at 0x4822c874. It mallocs 0x67c bytes, copies the header from the
  download buffer, then calls 0x4824f758 (boot image decap; return address 0x4822c8af = the
  panic caller). That function never reads its argument. It looks up the image named "boot" in
  LK's static image table (lookup 0x482503b0, buffer pointer at entry+0xc), then "vendor_boot".
  The "boot" entry is only filled when LK loads the boot partition (normal boot path, "load boot
  image takes ..."). In fastboot mode it is NULL -> "boot image is NULL" -> panic.
- DER: `fastboot boot` cannot work on this LK, whatever image is sent. Nothing about our image
  was tested yet (LK never parsed past the header copy).

Fix: boot the image from a boot partition. Proposed, needs the owner's go-ahead (device write):

    fastboot flash boot_b /Volumes/rp4build/out-rp4pro/boot-rp4pro-2.img
    fastboot set_active b
    fastboot reboot
    # back to stock: enter fastboot with the key combo, then
    fastboot set_active a && fastboot reboot

boot_a, dtbo_a and vbmeta_a stay untouched. The image is 17997824 bytes, and boot_b is 64 MiB
like boot_a (INF, same layout). UNK: what is in boot_b now; dump it first
(read-only) if it should be kept. UNK: LK's A/B retry count. A kernel that never marks
the slot successful may fall back to slot a by itself after some tries. That is harmless.

boot-rp4pro-2.img (commit f7e1354e5): on the normal-boot path LK shows its logo from 0x7e3b0000
(OBS @132195266, @132937328), so that buffer is now the simple-framebuffer and the green
stripe buffer. 0x7eb90000 (the fastboot screen) gets the 2 s mirror and the red stripes. The cmdline
marker is rp4pro=firstboot2. Header vs stock: only kernel_size, ramdisk_size and id differ.
The dtb section is identical and the kernel gzip FLG is 0x00.
sha256 4563aa44b2aa347dda2435eb05c559938750c60eb170be7f5a8f52c39b1ef64c.

## Run 2 (2026-12-02): boot-rp4pro-2.img flashed to boot_a (owner go): kernel boots

Observed (coordinator/owner; research/captures/firstboot2/acm-session1.txt, screen-run2.jpg):
- OBS: the kernel reaches busybox init. The Mac enumerates "RP4 Pro mainline console"
  (cu.usbmodem1101) and the "rp4pro#" prompt appears. The USB gadget works.
- OBS: fbcon works on the panel (portrait, kernel log, rp4pro-init banner, gamepad
  "144 bytes of events (6 input_event records)", "usb: ACM gadget bound to 11201000.usb",
  "rp4pro#" on tty1). DER: 0x7e3b0000 with stride 3072 is the live buffer on the normal-boot
  path, and the gamepad driver gets frames from the MCU.
- OBS: LK's "Orange State / Your device has been unlocked" text ghosts over the console.
  INF: it lives in the top OVL layer (module 0 layer 1, 0x7e7a0000, pitch 3000, aen=1 per the
  LK log), not in our buffer. The 2 s mirror only writes 0x7eb90000, which is not displayed.
- OBS: the ACM shell respawned every ~1 s (banner + ESC[6n each second), typed input was split
  between two shells, and one attempt printed "can't set tty process group". Cause (DER from the
  init script): gs-shell ran `exec setsid -c sh`. busybox setsid forks when the caller is already
  a process-group leader (init children are), so the parent exited at once. init respawned it
  while the forked shell kept reading ttyGS0, which left several readers.

Changes for boot-rp4pro-3.img (kernel commit 0253c4efb, cmdline marker rp4pro=firstboot3):
- ACM console: inittab `::respawn:/sbin/getty -n -l /bin/gs-login -L 0 ttyGS0 vt100`. getty
  opens ttyGS0 and makes it the controlling tty (one process, one reader). gs-login ignores
  getty's arguments and execs `sh -l`. The line is only added when /dev/ttyGS0 exists, because
  busybox init does not throttle respawns.
- Diagnostics without a shell: /bin/rp4-diag writes the init report, /proc/cmdline, /proc/fb,
  /sys/class/graphics, fb0 name/virtual_size/stride and the last 40 KB of dmesg to /tmp and
  /dev/pmsg0. It runs at the end of /init and again 20 s later; the later copy wins in the
  64 KiB pmsg ring. Read it back from stock Android after a warm reboot:
  /sys/fs/pstore/pmsg-ramoops-0.
- Overlay: mtk-logstore-console (RP4 only) zeroes 0x7e7a0000 (3000*1334 bytes, inside the
  no-map mblock-18 window it already maps) once, about 1 s after boot. That makes LK's top
  layer fully transparent. It logs "[mtk-fb] cleared LK overlay buffer". The 0x7eb90000 mirror
  now starts off (debugfs fb_mirror can still turn it on).
- No autoreboot; the owner holds power to exit.

boot-rp4pro-3.img: /Volumes/rp4build/out-rp4pro/boot-rp4pro-3.img, 17995776 bytes,
sha256 66fb19357b24b2599e0ba468dceb996f3a99087b4dc419217728c6c594e28396.
Header vs stock: only kernel_size (0xffc6be), ramdisk_size (0xf8a3f) and id differ. The dtb
section is identical and the kernel gzip FLG is 0x00. The initramfs is also embedded in the Image (same content).
Not verified: whether the overlay really is in 0x7e7a0000 (INF). If the Orange State text
stays, the dmesg line above confirms the clear ran, and the layer is elsewhere.

## Run 3 (2026-12-02): boot-rp4pro-3.img written to boot_a via BROM/mtkclient

- OBS (coordinator; FINDINGS M6-M8; research/captures/firstboot2/dmesg-run3.txt): the getty
  ACM shell works with a single reader. The LK "Orange State" ghost is gone after the
  0x7e7a0000 clear, which confirms the overlay layer. evtest over ACM shows all 16 pad
  buttons, 6 axes, Vol+/Vol- (mtk-kpd) and Power (pmic-keys). Thermal zones read 37-43 C at idle.
- OBS (M7): the owner could not reach LK fastboot with a key combo (see the next subsection), so
  reflashing goes through BROM + mtkclient.

### LK boot-time keys (OBS expdb + lk_a.img strings, DER/INF as marked)

- OBS (LK log, every boot): `kpd_hw_recovery_key = 0, kpd_hw_factory_key = 0`,
  `MT65XX_FACTORY_KEY 0x1`, `MT65XX_BOOT_MENU_KEY 0x0`, `MT65XX_RECOVERY_KEY 0x0`. The keypad
  hw map is <0x73 0x72 ...>, so key index 0 = KEY_VOLUMEUP and index 1 = KEY_VOLUMEDOWN (DER).
- OBS (the one session that reached recovery, expdb @132180643-132185998): at LK t=1460 ms
  `key 0 is pressed`, `[FACTORY] Check  boot menu`, `Wait 50ms for special keys`. Then
  t=1494 ms `Switch to [Recovery    Mode] mode.`, t=1524 ms `Boot mode:[Recovery    Mode] is
  selected!`. The menu strings in LK are "Select Boot Mode:" and "[VOLUME_UP to select.  VOLUME_DOWN
  is OK.]", with entries [Recovery Mode] / [Fastboot Mode] / [Normal Boot].
- DER: LK samples the keys once, about 1.46 s after LK starts (after the preloader), in a
  50 ms window. Only Vol-Up (key 0) opens the boot menu. Vol-Down (factory key) does not lead to
  fastboot (there is a "%s Forbidden" path; INF it is refused on this build), which matches
  "Vol-Down+Pwr boots normally".
- Combo (INF from the above): from power-off, hold Vol-Up, press Power, and keep Vol-Up held
  until the "Select Boot Mode" menu appears (a few seconds; releasing at the first vibration is
  too early). Then: Vol-Up moves the "<<==" marker (Recovery -> Fastboot -> Normal), and
  Vol-Down confirms. In the logged session the menu went to Recovery and was confirmed 30 ms
  later, so the menu may pick up a still-held key. Release Vol-Up as soon as the menu shows.
  INF: the long vibration seen with some attempts is the PMIC long-press / power-key path, not
  this menu.
- Alternative from mainline (image 4): `reboot-bootloader` (see below).

## Run 4 plan: boot-rp4pro-4.img (kernel commit d14df5bcb, cmdline marker rp4pro=firstboot4)

/Volumes/rp4build/out-rp4pro/boot-rp4pro-4.img, 18575360 bytes,
sha256 1c6f798c892b91d91c089c9f1922dff246e85c1d8ed80929e845b0efab646d16.
Header vs stock: only kernel_size (0x1046210), ramdisk_size (0x13c270) and id differ. The dtb section
is identical and the kernel gzip FLG is 0x00.

1. reboot bootloader / recovery. OBS: the stock tree has `syscon-reboot-mode` under the
   watchdog (live.dts:7901-7918) with offset 0x24, mask 0xf, bootloader 3, recovery 2, charger 1,
   kpoc 5, ddr-reserve 6, meta 7, rpmbpk 8, dm-verity 4. Stock "reboot bootloader" lands in
   LK fastboot (expdb "[FASTBOOT] reboot to boot loader"). Image 4 adds "syscon" and "simple-mfd"
   to our toprgu node and the same reboot-mode child (CONFIG_SYSCON_REBOOT_MODE=y). The
   initramfs has /bin/reboot-bootloader and /bin/reboot-recovery (script /bin/reboot-to). It
   first sets the RGU nibble directly (read-modify-write with devmem; the method the coordinator
   tested in run 3: `devmem 0x10007024 32 0x40002003; reboot -f` -> LK fastboot, the register
   was 0x40002000). It then calls /bin/reboot-mode <mode> (static C, reboot(2)
   LINUX_REBOOT_CMD_RESTART2, which goes through syscon-reboot-mode), and falls back to `reboot -f`.
   Busybox `reboot` still does a plain reboot.
   UNK: whether the restart path (mtk_wdt or PSCI) keeps RGU 0x24. Stock used the same driver
   pair, so INF yes.
   Test: `reboot-bootloader` -> LK "=> FASTBOOT mode..." screen -> `fastboot getvar unlocked`.
2. Landscape console: fbcon=rotate:1 (90 degrees clockwise). DER: in portrait the text is upright
   with the D-pad at the panel top. Held landscape with the D-pad on the left, the panel top is
   on the user's left and "up" is the panel's right edge, which is rotate 1 (CW). Flip at
   runtime: `echo 3 > /sys/class/graphics/fbcon/rotate_all` (0 = portrait), or change
   fbcon=rotate:N in CONFIG_CMDLINE.
3. microSD. OBS: stock mmc1 (live.dts:8092-8114) uses vmmc = phandle 0x7a = MT6360 LDO5 "VMCH"
   (2.7-3.6 V) and vqmmc = 0x7b = MT6360 LDO3 "VMC" (1.2-3.6 V) (live.dts ~1640-1660). Those are
   MT6360 LDOs on i2c5, not MT6359 (corrects H11). Pins: GPIO51 clk, GPIO52-56 cmd/dat, mode 1,
   stock pull up/down. Clocks: the stock ids <infracfg_ao 0x18 / 0x1e> equal the mainline header
   CLK_INFRA_AO_MSDC1 / _MSDC1_SRC; the source is CLK_TOP_MSDC30_1_SEL.
   Image 4: i2c5 enabled at 400 kHz open-drain (stock/chopin use 3.4 MHz push-pull) with
   only the MT6360 node and its regulator child (ldo3/ldo5 constraints as stock, LDO3 capped at
   3.3 V). CHARGER_MT6360, TYPEC_MT6360 and MEDIATEK_MT6360_ADC are off, so only the MFD core
   (IRQ masks) and the regulator block run. msdc1 = "mediatek,mt8183-mmc" + top 0x11e10000
   (MT8192-style), 4-bit, cd-gpios GPIO23 active-low, high-speed 50 MHz only (UHS left off for the
   first try). EXFAT_FS and NLS_UTF8 are on. /init waits up to 10 s for mmcblk*p1 and mounts it
   read-only at /mnt/sd (exfat, then vfat, then auto); it never writes.
   Risks: MT6360 MFD probe on a live charger PMIC (INF low: no charger driver); the LDO3/LDO5
   voltage set by the regulator core at registration; mtk-sd tuning on this SoC (HS only).
   Check: `dmesg | grep -i -e mmc -e mt6360 -e msdc`, `cat /proc/partitions`, `ls /mnt/sd`.
4. Unchanged: UFS disabled, display/MM untouched, SPMI off, overlay clear, getty ACM shell,
   pmsg diagnostics.

## Run 4 (2026-12-02): boot-rp4pro-4.img results (owner/coordinator)

- OK: landscape (fbcon rotate 1 correct), fbcon console, ACM getty shell, reboot-bootloader.
- MT6360 adc/chg/led/tcpc "Failed to locate of_node": harmless (drivers off/unused).
  Regulators vmc 3000000 / vmch 2950000 registered, disabled, unused (msdc never probed).
- Gamepad 5 s test: 0 events (nobody pressing; expected).
- SD FAIL: 11240000.msdc present, no driver bound, no mmcblk. Manual bind -> EINVAL with
  "mt6893-pinctrl 10005000.pinctrl: Invalid pull argument" / "pin_config_group_set op failed
  for group 52". OBS (pinctrl-mt6893.c mt6893_pull_type): GPIO10-15 and 46-56 are
  MTK_PULL_PUPD_R1R0_TYPE; mtk_pinconf_bias_set_pupd_r1_r0() accepts only MTK_DISABLE or
  MTK_PUPD_SET_R1R0_00..11 (100..103), so a bare bias-pull-up (arg 1) is rejected. The pinctrl
  core applies the "default" state before probe, so mtk-sd printed nothing.
  Fix (image 5): cmd/dat bias-pull-up = <MTK_PUPD_SET_R1R0_01> (0x65), clk bias-pull-down =
  <MTK_PUPD_SET_R1R0_10> (0x66), = stock live.dts values. drive-strength 4 mA is valid for
  mtk_pinconf_drive_set_rev1. msdc_drv_probe is wrapped so every failure ends in
  dev_err_probe("msdc probe failed") and success logs "msdc probed".

## Run 5 plan: boot-rp4pro-5.img (kernel 06c87fd6f, cmdline marker rp4pro=firstboot5)

sha256 1d442594ae5aa10a6763b4a145cbeff45b94e3c35555c893cb6508a2f9dff060, 18702336 bytes.
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section byte-identical;
gzip FLG 0. Commits: b6e97e410 (mtk-sd probe errors), 06c87fd6f (DTS + defconfig).

1. microSD: pinctrl fix above. Check: `dmesg | grep -i -e msdc -e mmc`, `cat /proc/partitions`,
   `ls /mnt/sd`.
2. Display: simplefb replaced by simpledrm (same /chosen framebuffer@7e3b0000 node, a8r8g8b8,
   750x1334, stride 3072) + DRM_FBDEV_EMULATION, default client fbdev. Expect /dev/dri/card0
   and /dev/fb0 ("simpledrmdrmfb"). The framebuffer node has panel = <&rp4_panel>, a bare
   /panel node with rotation = <90>. DER (drm_of.c, drm_client_modeset.c, drm_fb_helper.c):
   90 -> "Right Side Up" -> DRM_MODE_ROTATE_270 -> fbcon hint FB_ROTATE_CW = rotate 1, so the
   hint agrees with fbcon=rotate:1 (the cmdline wins anyway). Compositors see the connector's
   "panel orientation" = Right Side Up. Risk: simpledrm copies a shadow buffer on damage; if
   the console stays at the LK picture, the fbdev client did not start (check dmesg [drm]).
3. USB: composite gadget (class EF/02/01) ACM + NCM, fixed MACs dev 02:52:50:34:00:01 host
   02:52:50:34:00:02. Device usb0 = 10.55.0.1/24; busybox udhcpd leases exactly 10.55.0.2 to
   the host, subnet only, no router/dns (the Mac keeps its default route). macOS: CDC-NCM class
   driver, interface shows up as "RP4 Pro mainline console" / enX; no sudo needed.
   Test: `ping 10.55.0.1` from the Mac.
4. netroot (in the initramfs): `netroot [url]`, default http://10.55.0.2:8000/rootfs.squashfs
   (Mac: `python3 -m http.server 8000` in the folder with rootfs.squashfs). It wgets into its
   own tmpfs (size cap 7g), loop-mounts the squashfs read-only, tmpfs upper, overlayfs on
   /newroot, checks /newroot/sbin/init, then `kill -QUIT 1`: busybox init's ::restart: action
   execs /bin/netroot-switch as PID 1, which moves /dev /proc /sys (/run if mounted) and
   execs switch_root /newroot /sbin/init. Any failure before the switch unmounts and stays in
   the initramfs; netroot-switch without a ready root falls back to busybox init.
   Auto mode: kernel cmdline rp4pro.netroot=1, OR a file /mnt/sd/rp4pro/netroot on the SD card
   (its first line, if any, is the URL). NOTE: the cmdline is CONFIG_CMDLINE_FORCE (LK's
   bootargs are ignored), so image 5 carries rp4pro.netroot=0 and the SD flag file is the
   practical switch. Auto mode retries 12 x 5 s, then falls back to busybox init.
   After switch_root: busybox init and udhcpd are killed; the gadget (configfs, kernel) and
   usb0's address stay. The rootfs must start its own getty on ttyGS0
   (serial-getty@ttyGS0.service) and must not reconfigure usb0 (or must reproduce
   10.55.0.1/24); the Mac's lease is 10 days. All drivers are built in (no modules).
5. Kernel config for that rootfs: OVERLAY_FS=y (was m), SQUASHFS + XZ/ZSTD/LZ4/LZO/XATTR,
   BLK_DEV_LOOP, TMPFS(+XATTR), CGROUPS (+memcg, pids, bpf), NAMESPACES (uts/ipc/user/pid/net),
   FHANDLE, AUTOFS, INOTIFY_USER, SIGNALFD, TIMERFD, EPOLL, EVENTFD, SECCOMP_FILTER, UNIX,
   INET, IPV6, PACKET, FW_LOADER, INPUT_EVDEV, CRYPTO_USER_API_HASH, DEVTMPFS.
6. Unchanged: UFS disabled, display/MM hardware untouched, SPMI off, overlay clear, getty ACM
   shell, pmsg diagnostics (key dmesg grep now also covers simpledrm/[drm]/msdc/mmc/mt6360).

## Run 5 (2026-12-02): boot-rp4pro-5.img results (pstore captures in captures/run5/, ecc=0 bit flips)

- OK: SD (msdc probed, mmc0 high-speed SDXC 119 GiB, mmcblk0p1 mounted ro on /mnt/sd), gamepad
  events (121 records), init complete, gadget bound ("pullup D+"), usb0 + udhcpd up.
- FAIL display: "platform 7e3b0000.framebuffer: deferred probe pending: platform: wait for
  supplier /panel". fw_devlink turned framebuffer.panel into a supplier link, and /panel has
  no driver, so simpledrm never probed and fbcon never started (owner saw stripes over the logo).
- FAIL USB on the Mac: nothing in ioreg, no cu.usbmodem, no network interface, although the
  device logged the same "gadget (high-speed) pullup D+" as image 4. The device logs nothing
  on enumeration, so the cause is UNK (candidates: class EF/02/01 + NCM descriptor set,
  macOS NCM matching, or host side). No further data in the captures.

## Run 6 plan: boot-rp4pro-6.img (kernel a4d50af69, cmdline marker rp4pro=firstboot6)

sha256 8704e5e01f58541e15fbe64701d7d490656b0da12f3d2f21ff062260a1e6a0b5, 18706432 bytes. Header vs stock: only
kernel_size, ramdisk_size, id differ; dtb section byte-identical; gzip FLG 0.

Conservative: the image 4 behaviour is the default; network is an opt-in that reverts itself.
1. Display: framebuffer node keeps simpledrm, panel phandle and /panel node removed; rotation
   only via fbcon=rotate:1 (as images 4/5). No other supplier properties on the node.
2. USB at boot: exactly the image 4 gadget (ACM only, class 0, same strings/ids); no NCM, no
   udhcpd at boot. The /init gadget block diffs clean against image 4's.
3. `usbnet [ecm|ncm]` (default ecm; macOS has CDC-ECM and CDC-NCM class drivers) from the ACM
   shell: detaches with setsid (the ACM session drops), unbinds, adds ecm.usb0 (MACs dev
   02:52:50:34:00:01, host 02:52:50:34:00:02), class EF/02/01, rebinds, and polls
   /sys/class/udc/<udc>/state for "configured" for 30 s. Not configured -> unlink the function,
   class 0, rebind ACM only (image 4 again; reconnect the serial port). Configured -> usb0
   10.55.0.1/24 + udhcpd (host gets 10.55.0.2, subnet only). Progress lines go to dmesg and
   tty1 ("usbnet: ..."). If ECM also fails, `usbnet ncm` tries NCM; each failure reverts.
   Auto: SD flag file /mnt/sd/rp4pro/usbnet (first line ecm|ncm) runs the worker from /init
   before busybox init (blocks <= 31 s; the ACM getty starts afterwards either way).
4. netroot: unchanged, but refuses to run unless 10.55.0.1 is up ("run usbnet first").
   Auto netroot (SD flag /mnt/sd/rp4pro/netroot or rp4pro.netroot=1) runs the usbnet worker
   first.
5. Kernel: unchanged from image 5 besides the DTS (msdc fix, simpledrm, systemd/overlay config).

## Run 6 (2026-12-02): boot-rp4pro-6.img results (coordinator)

- OK: simpledrm card0 + fbcon landscape (8 tux), SD mounted ro, `usbnet ecm` -> Mac en9
  10.55.0.2 via udhcpd, ping 0.4 ms, ACM stays up.
- Bug (runs 5 and 6, not run 4): after `fastboot reboot` -> Linux the gadget binds ("pullup D+")
  but the Mac never enumerates until a cable replug (then udc state = configured).
  Fix queued for the next image (initramfs only, not built yet): after binding, /init runs a
  background watcher that reads /sys/class/udc/<udc>/state; while it is not "configured" it
  re-pulses D+ via soft_connect (disconnect, 1 s, connect) after 8, 8, 16, 32, 64 s
  (5 tries), logging each try as "rp4pro-init: usb: ... re-pulse n/5" in dmesg.

## Run 7 plan: boot-rp4pro-7.img (kernel a513e7f2e, cmdline marker rp4pro=firstboot7)

sha256 f44151a5b810a9f7e5c5f112a1a8521efb480864df17dc8f839c7f346dc65d8d, 18708480 bytes.
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section byte-identical; gzip FLG 0.
Contents = image 6 plus:
- Display stage A (cherry-picked from rp4pro-display: 446024ef4 -> b27faa055, 1575f9f9a ->
  5871e5f69): pwm-mtk-disp mt6885 data (commit reg 0x0c) and clocks kept for a PWM found running;
  disp_pwm0 okay; pwm-backlight 0..255, default 255 (LK's level). PWM_MTK_DISP=y,
  BACKLIGHT_PWM=y. No DSI/OVL/mmsys node, so simpledrm stays; stage B (ede7afe98) and the panel
  driver (7f7ea3d36) are NOT included. Stage A has no panel GPIO regulators.
- GPU stage 1 (from rp4pro-gpu: 6edf7b10b -> 7b50648dd, f10a0596b -> 0d6c1ef3e): SPMI (PMIF
  SWINF2) on, MT6315 usid 7 only (usid 6/3 deleted), vbuck1 0.3-1.19375 V with no always-on and
  no fixed voltage, so binding writes nothing; vbuck3 node deleted; CPU/CCI proc/sram supplies
  removed. mt6893-pg prints a read-only MFG/SPM/bus-protection snapshot at probe. The mali node
  stays disabled (checked in the built DTB).
- Not included: GPU stage 2 (fe2bac587, 9b3a3639d). Its DT sets 7_vbuck1 = 550 mV and
  vsram_others = 750 mV with min == max, and the regulator core writes those voltages when the
  regulator registers at boot, i.e. before and without modprobe. That breaks the rule that
  nothing GPU-side happens until modprobe. So no panfrost module, and no /lib/modules in the
  initramfs (every driver used is built in). netroot now copies /lib/modules/$(uname -r) into the
  new root when the initramfs carries it (a no-op in image 7), so a later stage-2 image only needs
  to add the files.
- /init: soft_connect re-pulse watcher (run 6 bug: no enumeration after fastboot reboot).

Test commands (ACM shell):
```sh
# boot / USB
dmesg | grep -E "rp4pro-init: usb|soft_connect|re-pulse"; cat /sys/class/udc/*/state
# backlight (stage A): expect no blink at probe; 0 = dark, 64 = dim, 255 = LK level
dmesg | grep -iE "pwm|backlight"
ls /sys/class/backlight/; cat /sys/class/backlight/*/max_brightness /sys/class/backlight/*/brightness
echo 64 > /sys/class/backlight/*/brightness; sleep 2
echo 0 > /sys/class/backlight/*/brightness; sleep 2
echo 255 > /sys/class/backlight/*/brightness
# GPU stage 1: SPMI / MT6315 usid 7, read-only
dmesg | grep -iE "spmi|mt6315|pmif|mtcmos|PWR_STATUS|MFG[0-6]_PWR|bus prot"
ls /sys/bus/spmi/devices/            # expect 0-07 only
cat /sys/kernel/debug/regulator/regulator_summary
for r in /sys/class/regulator/regulator.*; do echo $r $(cat $r/name $r/microvolts $r/state 2>/dev/null); done
cat /sys/kernel/debug/clk/mfg_sel/clk_rate /sys/kernel/debug/clk/mfgpll/clk_rate 2>/dev/null
# unchanged checks
ls /dev/dri; cat /proc/fb; ls /mnt/sd
```
Pass: brightness steps visible and the console unaffected; SPMI/MT6315 probe without errors or
SError; 7_vbuck1 readable; CPUs stable; reboot/poweroff behave. Stop: any SError/hang in the SPMI
probe, display blink or black at PWM probe (go back to image 6).
Note: `echo 0` makes the panel dark; the ACM shell still works, so `echo 255` brings it back.

## Run 7 (2026-12-02): boot-rp4pro-7.img results (coordinator)

Passed: backlight 40/0/255 visible, SPMI up with MT6315 0-07 only, 7_vbuck1 750 mV enabled,
MFG0-6 off, the USB soft_connect re-pulse fixed the post-fastboot enumeration, Debian netroot works.

## Run 8 plan: three images, all with cmdline marker rp4pro=firstboot8

Common to 8a, 8b and 8c (rp4pro-boot up to a090e0c44):
- Gamepad (f9e0e288e, e364c0cdb): runtime params in /sys/module/retroid_pocket_gamepad/parameters/:
  deadzone_left (64), deadzone_right (96), radial around a per-stick center, with the rest of the
  travel rescaled to the full range (abs flat now 0). auto_recenter (1): a stick within
  2x deadzone of its center that moves < 16 counts for 3 s gets the window mean as its center
  (capped at +-400). Each adoption is logged as "<side> stick center (x,y) -> (x,y)". Limit: a
  rest position beyond 2x deadzone from the current center is never adopted.
  Face buttons are positional (Nintendo layout): B -> BTN_SOUTH, A -> BTN_EAST (were swapped),
  Y -> BTN_WEST, X -> BTN_NORTH.
- /init: gadget MaxPower 500. MT6360 charger raise at the start of /init (constant
  CHG_RAISE=1): the MT6360 bus is found from /sys/bus/i2c/devices/*-0034; i2cset -f reg 0x13 =
  0x72 (AICR 1500 mA) and reg 0x17 = 0x38 (ICHG 1500 mA), read back into the banner and
  firstboot.txt.
- New commands (also copied by netroot to /usr/local/bin): `batt` (MT6359 auxadc
  in_resistance0_raw * 6300 / 32768 mV, MT6360 CHG_STAT from reg 0x4a bits 7:6, AICR/ICHG regs);
  `rp4-shot [out]` (dumps /dev/fb0 to /tmp/shot.raw plus a .txt with the geometry and an ffmpeg
  line, bgra); `gpu-test` (8c).
- netroot copies /lib/modules/$(uname -r) when present (8c) and the helper scripts.

8b = fallback (simpledrm, as image 7 + the above): /Volumes/rp4build/out-rp4pro/boot-rp4pro-8b.img
  sha256 64ec28aaaf5a749339bf9911f2fc8783374bdb604372715aa34bb2f1dea3a353, 18712576 bytes.
8c = 8b + GPU stage 2 (cherry-pick fe2bac587 -> 11f83dfe5, DT from 9b3a3639d as the separate
  embedded tree mt6893-retroid-rp4pro-gpu.dts, commit a090e0c44; config fragment rp4pro_gpu.config):
  /Volumes/rp4build/out-rp4pro/boot-rp4pro-8c.img sha256
  85718e54d74aa7f0ff13529f55404f8a2a9c625990d40bdc8cade0d6e329caa5, 18837504 bytes.
  mali okay, mali-supply = 7_vbuck1 fixed 600 mV (DER choice: the doc's R6 fallback rather than the
  stock seg-1 OPP-40 550 mV, because stock adds PTPOD/aging margin at runtime and a GPU hang needs
  hands), sram-supply = vsram_others fixed 750 mV. The regulator core programs both voltages at
  boot (owner accepted); enabling happens only in panfrost probe. panfrost and gpu-sched are
  modules in the embedded initramfs (/lib/modules/7.3.4-rp4pro-ga090e0c44541, depmod'ed,
  vermagic checked); built single-target with KBUILD_MODPOST_WARN=1 (no MODVERSIONS, so symbols
  resolve at load; modules.dep: panfrost -> gpu-sched).
  Test: `gpu-test` (regulator summary, modprobe panfrost, dmesg panfrost/mali/rails,
  /dev/dri, renderD* driver + uevent). Stop if modprobe hangs: power off by hand, then read the
  pstore MFG/bus-prot dump.
8a = 8b + display stage B (cherry-pick 7f7ea3d36 -> 144450f10, ede7afe98 -> d2d9427f2;
  rp4pro_drm.config): see the 8a line appended below. Risk: the vendor mediatek_v2 stack probes
  during initcalls, before /init, so a hang in its probe also blocks the ACM shell.
  async probing does not help (kernel_init waits with async_synchronize_full). A display failure
  that returns an error (no hang) leaves the kernel and ACM running, with the panel either on LK's
  scanout or black. Fallback = 8b.
  Test (display-bringup.md B1-B3): `dmesg | grep -iE "mediatek-drm|mtk_drm|dsi|panel|cmdq|gce"`,
  `ls /dev/dri; cat /sys/class/drm/*/status /sys/class/drm/*/modes`,
  `echo 1 > /sys/class/graphics/fb0/blank; sleep 2; echo 0 > /sys/class/graphics/fb0/blank`,
  `rp4-shot`, backlight echo as in run 7.
8a built: /Volumes/rp4build/out-rp4pro/boot-rp4pro-8a.img sha256
  ee565e26e4063c0a075ba3b9488cd2c408858a7052315bd1f2c4b21e1ab2a524, 19447808 bytes (same header
  result; ramdisk = 8b's). Embedded tree: panel + 4 boot-on rails, mali disabled, the simpledrm
  node is still present (v2 removes it via aperture handoff when it binds).

## Run 9 plan: boot-rp4pro-9.img (kernel 26d903274, cmdline marker rp4pro=firstboot9)

Image: /Volumes/rp4build/out-rp4pro/boot-rp4pro-9.img, 18855936 bytes, sha256
1f4a7f73829454039ce48d116c527fac399a3bfa6a36094400457e0e5e2aabc0. Release
7.3.4-rp4pro-g26d9032748f1. Config rp4pro_defconfig + rp4pro_gpu.config, embedded tree
rp4pro-gpu-board.dtb (8c tree; the base dts now carries fan/thermal/cpufreq/touch).
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG 0.
Modules in the initramfs (vermagic 7.3.4-rp4pro-g26d9032748f1 SMP preempt mod_unload aarch64,
all undefined symbols exported by vmlinux/gpu-sched): gpu-sched, panfrost, hynitron_cstxxx.
Script: out-rp4pro/build9.sh (copy kernel/rp4pro-boot/build9.sh); patches kernel/rp4pro-boot/patches-run9.

Contents = 8c (a090e0c44) + rp4pro-cpufreq 3b39f08ef/341905951/3b60485a6 + 45c5783eb without its
cooling maps + rp4pro-touch b43ae7750/433cdcb85/6ede1bc45 + 26d903274:
- Thermal: hot 95 C (hyst 5) and critical 110 C (orderly poweroff) on the 8 CPU LVTS zones.
- Fan: pwm-fan on PWM_1 (GPIO148, mt8183-pwm data, 40 us), fan-supply GPIO18 regulator
  "fan-vdd", cooling levels 0/77/140/255 (off/30/55/100 %), active trips 50/60/70 C hyst 5 C
  on cpu-big0..3. pwm-fan starts at the top level (255) at probe; step_wise then sets the level
  from the temperature, so a short full-speed burst during boot is expected.
- cpufreq: mediatek-cpufreq-mcupm built in, mode 0 (read-only: maps CSRAM/mailbox, logs,
  reads the 4 CPU rails; no writes). mode=1 is NOT in the forced cmdline. Old
  mediatek-cpufreq (direct PLL/regulator) is off. No cpufreq cooling maps (left on
  rp4pro-cpufreq for the DVFS stage). Expect no /sys/devices/system/cpu/cpufreq/policy*.
- Touch: i2c0 okay at 400 kHz, hynitron,cst340 @0x1a (IRQ GPIO21, reset GPIO20, vdd MT6360
  LDO2 "vtp" 2.8 V). Driver is a MODULE, not loaded by /init, so the bus can be checked
  read-only first (forced cmdline rules out initcall_blacklist). netroot's udev will autoload it.
- New commands: `fan-status` (read-only: pwm-fan cur/max state, hwmon pwm1/pwm1_enable, fan-vdd,
  every thermal zone temp/policy/trips, every cooling device), `fan-test` (fan cur_state
  1,2,3 for 3 s each then 0, prints state + pwm1 at each step). netroot copies both.

Test (in order, ACM shell):
1. `cat /proc/cmdline | grep -o firstboot9; uname -r` -> firstboot9, 7.3.4-rp4pro-g26d9032748f1.
   `dmesg | grep -iE "pwm-fan|pwm-mediatek|11006000|fan-vdd|mcupm|thermal|hynitron|11015000" | head -60`.
2. `fan-status`. Pass: cpu-big*/cpu-little* temps 20000-60000 at idle; each of the 8 zones lists
   hot 95000 (hyst 5000) and critical 110000; cpu-big0..3 also active 50000/60000/70000 hyst
   5000 and the chopin passive 82/90/96 C; a cooling device "pwm-fan" with max_state 3; hwmon
   "pwmfan" present. Also `cat /sys/kernel/debug/pwm` (pwm-1 requested, period 40000),
   `grep -E "^ *(gpio-)?18|148" /sys/kernel/debug/gpio`, and
   `grep -E "pin 148" /sys/kernel/debug/pinctrl/*/pinmux-pins`.
3. `fan-test` and listen. Pass: audible speed steps at 1, 2, 3 and stop (or near stop) at 0.
   If it does not stop at 0: `echo 3 > /sys/class/hwmon/hwmonN/pwm1_enable` (cuts fan-vdd at
   level 0), rerun. If it never spins: record step 2's debugfs lines; next image tries another
   PWM channel or the fan-gpio fallback dtsi.
4. cpufreq read-only: `dmesg | grep -i mcupm` -> csram guard/cluster lines, rail readings, then
   "read-only mode; mediatek_cpufreq_mcupm.mode=1 to start DVFS".
   `cat /sys/kernel/debug/mtk-mcupm-cpufreq/csram > /tmp/csram.txt` and save it (or
   copy to /mnt/sd if mounted read-write later). Expect vproc 0.6-1.05 V, vsram 0.85-1.12 V.
5. Touch, read-only first:
   `ls -l /sys/bus/i2c/devices/ | grep 11015000` -> bus N (i2c-N).
   `ls /sys/bus/i2c/devices/ | grep 0034` still shows the MT6360; `batt` still prints sane values
   (i2c bus numbers may shift now that i2c0 exists).
   `for r in /sys/class/regulator/regulator.*; do grep -q vtp $r/name && echo $r $(cat $r/state); done`.
   `i2cdetect -y -r N 0x1a 0x1a` -> 1a. `i2ctransfer -y N w2@0x1a 0xd0 0x00 r7` (junk or byte 6 0xab).
   Then `modprobe hynitron_cstxxx; dmesg | tail -20` -> no ic mismatch / firmware missing /
   bootloader errors; `cat /proc/bus/input/devices` -> "Hynitron cst3xx Touchscreen" eventK;
   `grep -i hyn /proc/interrupts` count rises on touch; `hexdump -C /dev/input/eventK | head -40`
   while touching. In netroot: `evtest` per research/touch.md section 5 steps 4-5 (orientation).
6. Regression: `gpu-test` -> panfrost probes Mali-G77 MC9 as in 8c (or after netroot, glmark2).
7. Optional load (netroot): `stress-ng --cpu 8 --timeout 120` with `watch -n 2 fan-status`:
   fan level follows 50/60/70 C; no zone reaches 95 C.

Stop rules: hang or SError at boot (no ACM) -> reflash 8c. Any zone at idle reading < 0 or > 90 C
(bogus LVTS: the critical trip could power off) -> back to 8c, report. Device powers off on its own
-> read pstore, report the zone. Fan stuck at full speed with no control -> note, continue tests,
fall back to 8c for daily use. mcupm rails 0/garbage -> record only (driver wrote nothing).
modprobe hynitron hangs or i2c0 errors flood dmesg -> `rmmod hynitron_cstxxx`, report.
Fallback = 8c (85718e54...), then 8b.

## Run 10 plan: boot-rp4pro-10.img (kernel bd4a4e5a9, cmdline marker rp4pro=firstboot10)

Image: /Volumes/rp4build/out-rp4pro/boot-rp4pro-10.img, 19595264 bytes, sha256
5864d26c9bc77999be75dcbe9cbea4a52fae219049f38d846699d947dd64ba03. Release
7.3.4-rp4pro-gbd4a4e5a962d. Config rp4pro_defconfig + rp4pro_drm_gpu.config, embedded tree
rp4pro-drm-gpu-board.dtb (= mt6893-retroid-rp4pro-drm.dts + mt6893-retroid-rp4pro-gpu.dtsi).
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG 0.
Modules (vermagic 7.3.4-rp4pro-gbd4a4e5a962d SMP preempt mod_unload aarch64, all undefined
symbols exported by vmlinux/gpu-sched): gpu-sched, panfrost, hynitron_cstxxx. Script build10.sh.

Contents = image 9 + rp4pro-display a553a990e/2ca837e51/123de2daf (8a fix, display-bringup.md
section 8) + 938553080 (combined tree, Kconfig MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU) +
rp4pro-touch 491ab0124 (probe reads firmware info first, bootloader only as fallback; touch stays =m).
Embedded tree checked: display aliases (ovl3 = OVL0_2L ...), both gce-sec nodes disabled, panel
on dsi0, mali okay (vgpu 600 mV, vsram_others 750 mV), simple-framebuffer at 0x7e3b0000 still
present (v2 removes it in bind), pwm-fan, thermal trips, cpufreq@11bc00 (read-only), touch@1a.
fan-status, fan-test, gpu-test, batt, rp4-shot unchanged.

Risk: mediatek_v2 binds during initcalls, before /init; a hang there also blocks the ACM shell.
Fallback = 9 (or 8c).

Test (ACM shell):
1. `cat /proc/cmdline | grep -o firstboot10; uname -r`.
   `dmesg | grep -iE "mediatek-drm|mtk_drm|mtk_dsi|dsi|panel|adopt|bound|cmdq|gce|simple|Console:" | head -80`.
   Pass: bind during initcalls (< ~3 s), panel "adopted" once, both OVLs bound, no WARN/Oops,
   simpledrm removed only after bind, "Console: switching to colour frame buffer device".
2. DRM: `ls -l /dev/dri; for c in /sys/class/drm/card*; do echo $c $(basename $(readlink
   $c/device/driver) 2>/dev/null); done`; `cat /sys/class/drm/card*-*/status
   /sys/class/drm/card*-*/modes` -> DSI-1 connected, 750x1334.
   `cat /sys/class/graphics/fb0/name` -> mediatekdrmfb (not simpledrm); fbcon text visible,
   landscape (fbcon=rotate:1). `rp4-shot` for the record.
3. Blank/unblank: `echo 1 > /sys/class/graphics/fb0/blank; sleep 2; echo 0 >
   /sys/class/graphics/fb0/blank` -> panel off then back with text. Backlight:
   `echo 40 > /sys/class/backlight/*/brightness`, then 255.
4. GPU: `gpu-test` -> panfrost probes Mali-G77 MC9; /dev/dri now also has the panfrost card +
   renderD128. Note which cardN is mediatek and which is panfrost.
5. Onscreen (netroot Debian; stop any fbcon-writing job first): `kmscube -D /dev/dri/cardM`
   (M = the mediatek card; mesa kmsro pairs it with panfrost), then
   `glmark2-es2-drm` (both 10-20 s). Pass: animated cube / scenes on the panel, glmark2 score
   printed. If kmsro fails ("failed to create gbm"/no renderer), record the error and run
   `glmark2-es2-drm --off-screen` for comparison with 8c's 1853.
6. Regression: `fan-status` (trips, pwm-fan), `fan-test` audible, `batt` sane.
7. Touch: `modprobe hynitron_cstxxx; dmesg | tail -20` -> "cst3xx firmware version 0x01000003",
   no bootloader error; `cat /proc/bus/input/devices` shows "Hynitron cst3xx Touchscreen";
   `hexdump -C /dev/input/eventK | head` while touching (evtest in netroot).

Stop rules: no ACM after boot (hang in DRM bind) -> hard power off, BROM/fastboot back to 9, read
pstore. WARN/Oops in mtk_dsi/panel -> capture dmesg, back to 9. Panel black but shell alive ->
capture dmesg + /sys/class/drm, try step 3 unblank once, then back to 9. GPU hang in step 4/5 ->
power off, report (8c proved panfrost alone). Touch modprobe failure -> rmmod, report only.

## Run 11 plan: boot-rp4pro-11.img (kernel 0dc7b4b4e, cmdline marker rp4pro=firstboot11)

Image: /Volumes/rp4build/out-rp4pro/boot-rp4pro-11.img, 20776960 bytes, sha256
a6c9c80d4abe17367fa1380f6e050ed17efe40fa0dbce0a155048fb12f5f22b9. Release
7.3.4-rp4pro-g0dc7b4b4edd4. Config rp4pro_defconfig + rp4pro_drm_gpu_audio.config, embedded tree
rp4pro-drm-gpu-audio-board.dtb (= image 10 drm-gpu tree + mt6893-retroid-rp4pro-audio.dtsi).
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG 0.
.config vs image 10: only marker, INITRAMFS_SOURCE (initramfs-11.cpio), _DRM_GPU_AUDIO and the
5 sound symbols (+AW88395_LIB). Embedded tree vs 10: only additions (MTKAIF pin states, pmic
#sound-dai-cells + audio-codec, ACCDET props, i2c7 okay + AW87390 @58/@5a, SPM power-controller
okay, sound node); existing phandles unchanged. Script build11.sh (full `make modules`, initramfs
gets the depmod closure; `depmod -e` clean = every symbol resolved). Modules (vermagic
7.3.4-rp4pro-g0dc7b4b4edd4 SMP preempt mod_unload aarch64): gpu-sched, panfrost, hynitron_cstxxx,
soundcore, snd, snd-timer, snd-pcm, snd-pcm-dmaengine, snd-compress, snd-soc-core,
snd-soc-mtk-common, snd-soc-mt8192-afe, snd-soc-mt6359, mt6359-accdet, snd-soc-aw88395-lib,
snd-soc-aw87390, mt6893-rp4pro.

Contents = image 10 + rp4pro-audio 23e5483fa/aab1353da/f0300052d (here 2a0a61608, bcd3d60d2,
e6eb50dd7; research/audio.md) + 0dc7b4b4e (audio overrides as a dtsi, combined tree, Kconfig
MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO, marker).
Firmware: /lib/firmware/aw87390_acf.bin (1336 B, sha256 d71e5941..., generated by build11.sh with
tools/aw87390-acf.py from /Volumes/rp4build/audio-vendor/x/firmware/aw87xxx_acf.bin; vendor blob,
only in the initramfs, never in git). netroot now also copies /lib/firmware into Debian
(/lib/firmware = /usr/lib/firmware, tmpfs upper).
/init (new, after the ACM gadget + SD mount): `modprobe panfrost` (renderD128 for the kiosk;
stays loaded across netroot), then snd-soc-mt8192-afe snd-soc-mt6359 mt6359-accdet
snd-soc-aw87390 mt6893-rp4pro, waits up to 10 s for "rp4pro" in /proc/asound/cards and logs
"audio: card up" or the last sound dmesg lines (tty1, kmsg, /tmp/firstboot.txt). SD flags
/mnt/sd/rp4pro/nogpu and /mnt/sd/rp4pro/noaudio skip either group. Pre-11 /init/netroot are kept
as initramfs-src/init.run10 / netroot.run10.

Rootfs v3 has libasound but no alsa-utils: /Volumes/rp4build/out-rp4pro/run11/ holds
alsa-utils_1.2.14-1_arm64.deb + libatopology2t64_1.2.14-1+deb13u1_arm64.deb (trixie; the other
deps are in v3) and 2 s 440 Hz test tones at -20 dBFS, 48 kHz S16 stereo: tone440-20dB-stereo.wav,
-left.wav, -right.wav. (Rootfs agent: add alsa-utils to PKGS.)

Risks: the SPM power-controller binds for the first time (audio MTCMOS only); AFE register access
with the island off hangs the bus -> it would hang during the /init modprobe (shell already up,
but a bus hang takes the SoC). MTKAIF/ADDA playback is unproven on MT6893. Fallback = 10, or 11
with the SD flag noaudio.

GAIN NOTE: MT6359 "Headset Volume" / "Lineout Volume" are raw PGA indexes 0..18 with
0 = +8 dB (LOUDEST) and 18 = -10 dB (quietest); the TLV is not inverted, so amixer's dB labels
are backwards. Always start at 18,18.

Test (ACM shell first, then Debian):
1. `grep -o firstboot11 /proc/cmdline; uname -r; grep -E "gpu:|audio:" /tmp/firstboot.txt`.
   Pass: "gpu: modprobe panfrost rc=0 (card0 card1 renderD128)", "audio: card up: 0 [rp4pro ...".
   `dmesg | grep -iE "scpsys|mtk-pm|power-domain|11210000|afe|mt6359|accdet|aw87390|rp4pro|asoc" | head -60`.
   Look for: audio domain registered, AFE probe without "init clock error", two aw87390 7-0058 /
   7-005a chip id 0x76 and "load [aw87390_acf.bin]" OK, ACCDET bound, no -EPROBE_DEFER left
   (`cat /sys/kernel/debug/devices_deferred`). Regression: steps 1-2 of Run 10 (DRM card1,
   panfrost card0), `fan-status`, `batt`.
2. Netroot as usual (`usbnet ecm`; Mac serves rootfs; `netroot`). In Debian:
   `ls /dev/dri /lib/firmware/aw87390_acf.bin; lsmod | grep -E "panfrost|snd_soc"`.
   Kiosk: `systemctl status rp4-kiosk` should find renderD128 with no manual modprobe.
3. Install the tools (Mac): `scp /Volumes/rp4build/out-rp4pro/run11/*.deb
   /Volumes/rp4build/out-rp4pro/run11/*.wav root@10.55.0.1:/tmp/`; device:
   `dpkg -i /tmp/libatopology2t64_*.deb /tmp/alsa-utils_*.deb`.
   `aplay -l` -> card 0: rp4pro, device 0 Playback_1. `amixer -c rp4pro controls > /tmp/ctl.txt`
   (save it: the exact names below come from audio.md and the drivers, verify them there).
4. Headphones first (earphones plugged in but AWAY from the ears; no amps involved):
   ```
   amixer -c rp4pro cset name='Headset Volume' 18,18          # quietest (-10 dB)
   amixer -c rp4pro cset name='ADDA_DL_CH1 DL1_CH1' 1
   amixer -c rp4pro cset name='ADDA_DL_CH2 DL1_CH2' 1
   amixer -c rp4pro cset name='DAC In Mux' 'Normal Path'
   amixer -c rp4pro cset name='HP Mux' 'Audio Playback'
   amixer -c rp4pro cset name='Headphones Switch' on
   aplay -D hw:rp4pro,0 /tmp/tone440-20dB-stereo.wav
   ```
   Then `speaker-test -D hw:rp4pro,0 -c 2 -r 48000 -t sine -f 440 -l 1`. Raise only by
   decreasing the index (18 -> 14 -> 10). If silent: `grep -i aud_afe` in dmesg (the card logs
   when AUDIO_TOP_CON0 bit 2 is closed), `cat /proc/asound/card0/pcm0p/sub0/status` while playing
   (hw_ptr must move), `devmem 0x11210000` bit 2 = 0 while playing (busybox in /usr/local/bin? use
   `busybox devmem`).
5. Jack detect: `cat /proc/bus/input/devices` -> "rp4pro Headset Jack"; `evtest` on it while
   plugging/unplugging; `amixer -c rp4pro cget name='Headphones Jack'` with and without the plug.
   Pass: SW_HEADPHONE_INSERT (and SW_MICROPHONE_INSERT for a headset) toggles, the jack control
   follows. Note the 3-key events (KEY_PLAYPAUSE / VOLUMEUP / VOLUMEDOWN) on a headset remote.
6. Speakers (UNPLUG the jack: plug-in turns the "Speakers" pin off):
   ```
   amixer -c rp4pro cset name='Lineout Volume' 18,18          # quietest (-10 dB)
   amixer -c rp4pro cset name='ADDA_DL_CH3 DL1_CH1' 1
   amixer -c rp4pro cset name='DAC In Mux' 'Normal Path'
   amixer -c rp4pro cset name='LOL Mux' 'Playback'
   amixer -c rp4pro cset name='Speakers Switch' on
   aplay -D hw:rp4pro,0 /tmp/tone440-20dB-stereo.wav
   ```
   Then -left.wav and -right.wav: expected left plays on both speakers, right silent (LINEOUT L
   only, A10/A11). While playing: `i2cget -y -f 7 0x58 0x01` and `0x5a 0x01` -> 0x07 (Music
   profile, SYSCTRL). Alternative if DAC_3RD is silent: `amixer -c rp4pro cset name='LOL Mux'
   'Playback_L_DAC'` (uses DACL; needs ADDA_DL_CH1 DL1_CH1 from step 4). Then
   `speaker-test -D plughw:rp4pro,0 -c 2 -t sine -f 440 -l 1`.
7. RetroArch (kiosk, alsa): on the device edit /root/.config/retroarch/retroarch.cfg (tmpfs; for
   good: tools/rootfs-overlay/root/.config/retroarch/retroarch.cfg):
   ```
   sed -i -e 's/^audio_driver = .*/audio_driver = "alsa"/' \
          -e 's/^audio_enable = .*/audio_enable = "true"/' /root/.config/retroarch/retroarch.cfg
   grep -q '^audio_device' /root/.config/retroarch/retroarch.cfg || \
     echo 'audio_device = "plughw:rp4pro,0"' >> /root/.config/retroarch/retroarch.cfg
   systemctl restart rp4-kiosk
   ```
   (keep the mixer settings of step 4/6 first: the driver stores none; `alsactl store` saves them
   to /var/lib/alsa/asound.state for this session.) Play a homebrew ROM (thwaite.nes); expect
   audio on the selected output, mono on the speakers. Check `/run/rp4-retroarch.log` for ALSA
   errors and underruns.

Stop rules: hang during the /init modprobe (no new ACM output, panel frozen) -> hard power off,
put `noaudio` on the SD (/mnt/sd/rp4pro/noaudio) or flash 10; read pstore. Oops in AFE/codec ->
capture dmesg, `rmmod mt6893-rp4pro`, report. Never raise gain while a tone is not audible
"because it might be off": find the routing fault first (status/hw_ptr, aud_afe, i2c 0x07).

## Run 12 plan: boot-rp4pro-12.img (kernel 67ebb1be5, cmdline marker rp4pro=firstboot12)

Image: /Volumes/rp4build/out-rp4pro/boot-rp4pro-12.img, 20779008 bytes, sha256
3d8d6ea921ba91b54f17ea1c98ec94f31d71905b3a5d1a85c9bb27a135d00b5f. Release
7.3.4-rp4pro-g67ebb1be5866. Same config and embedded tree as 11 (rp4pro_defconfig +
rp4pro_drm_gpu_audio.config, rp4pro-drm-gpu-audio-board.dtb) plus:
- e3bde3f4c audio 0004 (rp4pro-audio-hp 0c8cd7016): Spk0/Spk1 IN from "Headphone L/R Ext Spk
  Amp"; LOL no longer feeds the amps.
- 99e31a895, be4b09762 GPU DVFS (rp4pro-gpu-dvfs 2022b654a, dec7950dc; gpu-bringup.md section 7):
  11 OPPs 350-836 MHz, simple_ondemand, 7_vbuck1 600-750 mV, gpu0/gpu1 zones (fan 50/60/70,
  passive 85 -> mali devfreq, hot 95, crit 110).
- d07513c46 touch 0005 (rp4pro-touch 9b783d787; touch.md section 9): vtp boot-on + always-on,
  i2c0 pins GPIO204/205 func 1 pull-up, EINT21 pull-up.
- 57d3646a4 marker firstboot12; 67ebb1be5 CONFIG_INPUT_UINPUT=y (built in; virtual gamepad
  input for unattended tests).
All four cherry-picks applied clean. Embedded tree checked: audio-routing "Spk0 IN", "Headphone L
Ext Spk Amp", "Spk1 IN", "Headphone R Ext Spk Amp"; opp-table-gpu 350..836 (836 = 750/750 mV);
7_vbuck1 min 600000 max 750000; mali operating-points-v2 + #cooling-cells; gpu0/gpu1-thermal;
vtp boot-on/always-on; i2c0 pinctrl-0 = i2c0-pins (0xcc01 0xcd01 bias-pull-up; the only other
nodes muxing 204/205 are the unreferenced xmusb350 states); EINT21 bias-pull-up.
Header vs stock: only kernel_size, ramdisk_size, id differ; dtb section IDENTICAL; gzip FLG 0.
Modules (same 17 as 11) vermagic 7.3.4-rp4pro-g67ebb1be5866; `depmod -e` empty; embedded cpio ==
initramfs-12.cpio. Script build12.sh (= build11.sh; overrides INITRAMFS_SOURCE in the O= .config,
since the fragment pins initramfs-11.cpio). /init, netroot and firmware unchanged from 11.
Mixer: the initramfs has no amixer, so /init sets no mixer state; the rootfs does it
(handoff-rootfs.md queue note, rp4-mixer-default oneshot). Until v5: set it by hand (step 2).

Risks: DVFS is new (clock switch per OPP, /2 postdiv at 755+, no PTPOD) -> GPU job timeouts or a
hang at a high step; fallback pin max_freq 350000000 (= image 11 GPU). vtp always-on changes the
MT6360 boot state only. Fallback image = 11 (or 11 for GPU/touch, 12 for audio).

Test (ACM shell first, then Debian):
1. Boot + regressions: `grep -o firstboot12 /proc/cmdline; uname -r; grep -E "gpu:|audio:"
   /tmp/firstboot.txt` (card up as in 11). `ls -l /dev/uinput` (char 10,223; uinput is built
   in). Run 10/11 checks: DRM card1 + panfrost card0, panel/backlight, gamepad 5 s dump, `fan-status`,
   `batt` (i2c numbering unchanged? vtp is MT6360 too), SD mount, usbnet + netroot, kiosk
   (sway gles2, RetroArch), `cat /sys/kernel/debug/devices_deferred` empty.
2. Audio auto-routing (Debian, alsa-utils side-loaded as run 11; jack UNPLUGGED). Without any
   LOL setting, only the HP path:
   ```
   amixer -c rp4pro cset name='Headset Volume' 18,18      # 18 = QUIETEST (-10 dB)
   amixer -c rp4pro cset name='ADDA_DL_CH1 DL1_CH1' 1
   amixer -c rp4pro cset name='ADDA_DL_CH2 DL1_CH2' 1
   amixer -c rp4pro cset name='DAC In Mux' 'Normal Path'
   amixer -c rp4pro cset name='HP Mux' 'Audio Playback'
   amixer -c rp4pro cset name='Speakers Switch' on
   amixer -c rp4pro cget name='LOL Mux'                   # expect Open; leave it
   ```
   or `IMG11=0 W=/tmp tools/audio-diag.sh hp`. Pass: stereo tone from both speakers, -left.wav on
   the left only, -right.wav right only; `i2cget -y -f 7 0x58 0x01` / `0x5a 0x01` -> 0x07 while
   playing and the amps off (DAPM) when idle (`grep -l ": On" /sys/kernel/debug/asoc/rp4pro/*/dapm/*`
   shows Spk0/Spk1 only during playback). Then plug the jack: speakers go silent, headphones play
   after `Headphones Switch` on; unplug: speakers back. RetroArch alsa (run 11 step 7) with this state.
3. GPU devfreq (gpu-bringup.md section 7, full recipe there):
   `dmesg | grep -iE "panfrost|GPU DVFS|GPU rails|OPP|devfreq"` -> "GPU DVFS: vgpu 600000 uV, vsram
   750000 uV", no "OPP not supported". D=/sys/class/devfreq/13000000.mali:
   available_frequencies = 11 rates, governor simple_ondemand, cur_freq 350000000 idle.
   Start the section 7 logger (f, gpu0/gpu1 temp, devfreq cdev, fan state, 7_vbuck1 uV) in a second
   shell. Per step ascending (pin: write max first going up, min first going down; going up
   max=min=F): check cur_freq, mfgpll clk_rate, vgpu = table row; `glmark2-es2-drm --off-screen`
   score (or `kmscube` 60 s if glmark2 is missing; Mesa env from /opt/mesa-g77/env.sh), then a
   10 min terrain soak; stop at the first "job timeout|mmu fault|gpu fault|panfrost reset".
   Then SUSTAINED SOAK AT 836: 30 min of glmark2 terrain --run-forever or a heavy RetroArch GLES
   core (flycast/ppsspp/mupen64plus); log max gpu0/gpu1 temp, fan state, whether the 85 C passive trip
   engages (cdev > 0, cur_freq drops) and that 95 C is never reached. Release (min 350, max 836) and
   check trans_stat moves both ways under a game and idles at 350.
   Record per step: score, vgpu uV, mfgpll rate, max temps, fan state.
4. Touch (touch.md section 9 "Expected"): boot log vtp enabled 2.8 V and no disable later;
   before modprobe `i2cdetect -y -r 0 0x1a 0x1a` (may NACK: chip in reset until the driver);
   `modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" and an input "Hynitron cst3xx
   Touchscreen"; after it `i2cdetect -y -r 0` shows 1a (UU if bound). `evtest` on it: slots,
   X 0..749, Y 0..1333, IRQ count rising in /proc/interrupts; orientation check (touch.md section 5
   step 5). Still -6: run the touch.md section 9 diagnostic (valid now, vtp stays on) and report.
5. uinput: `ls -l /dev/uinput`; main-session virtual-pad injection test (python3-evdev UInput in
   Debian) shows a new event device and RetroArch reacts.

Stop rules: GPU fault/hang at a step -> pin max_freq one step lower (or 350000000), note the step,
next image raises that row +12.5 mV; hard hang -> power off, flash 11. Audio: never raise gain
(lower index) while a tone is inaudible; find the routing fault first. Touch: no manual i2c writes.
