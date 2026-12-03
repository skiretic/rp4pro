# Watchdog + pstore: unattended hangs reboot and keep the log

Written 2026-12-02/03 by the wdt agent after the 23:33 hang: image 12 + v5, glmark2-es2-drm, the ACM
console went dead, USB stayed enumerated, the device never rebooted, and no log was captured. No device
commands were run for this doc. Kernel branch `rp4pro-wdt` (worktree /Volumes/rp4build/wt-wdt) on
rp4pro-boot 67ebb1be5; patches in kernel/wdt/; check build in /Volumes/rp4build/out-wdt.

Tags: OBS = seen in a log, dump or source; DER = follows from OBS; INF = likely, not shown; UNK = open.

## 1. Findings

| # | tag | finding | source |
|---|---|---|---|
| W1 | OBS | Mainline mtk_wdt already binds on our tree: compatible "mediatek,mt6589-wdt" on toprgu@10007000, CONFIG_MEDIATEK_WATCHDOG=y. Boot log: "mtk-wdt 10007000.toprgu: Watchdog enabled (timeout=31 sec, nowayout=0)". Max timeout 31 s (WDT_MAX_TIMEOUT) | captures/run8a-dmesg.txt:505; drivers/watchdog/mtk_wdt.c |
| W2 | OBS | LK leaves the watchdog RUNNING when it jumps to the kernel: every session logs `mtk_wdt_mode_config LK mode value=7d`, then looks for /toprgu@10007000 in the boot.img dtb, fails, and logs "keep original wdt settings". Our boot.img dtb section is byte-identical to stock, so LK behaves the same for our kernel (DER) | expdb-after.txt:101656-101874, 107649-107867 |
| W3 | DER | So mtk_wdt sees WDT_MODE_EN at probe, sets WDOG_HW_RUNNING, and the watchdog core feeds it from a FIFO kthread + hrtimer until userspace opens /dev/watchdog (CONFIG_WATCHDOG_HANDLE_BOOT_ENABLED). A hang in which the kernel still schedules (D-state task, userspace or tty stuck) is NOT caught by the hardware watchdog alone | W2; watchdog_dev.c |
| W4 | OBS | Mode 0x7d = EN, EXRST_EN, IRQ_EN, AUTO_START (0x10), bit 0x20 (UNK meaning), DUAL_EN. In dual mode the first expiry raises the bark interrupt and the reset only follows the second expiry | mtk_wdt.c WDT_MODE_* |
| W5 | OBS | Stock watchdog@10007000 has NO interrupts property (compatible mt6893-wdt, mt6589-wdt, toprgu, syscon, simple-mfd; reboot-mode child). Our mt6893.dtsi (chopin port) gives toprgu SPI 0x1b1, so mtk_wdt requested "wdt_bark" and enabled pretimeout | live.dts:7901-7918; mt6893.dtsi:1735 |
| W6 | INF | On stock the bark goes to ATF as a FIQ ("RAM_CONSOLE wdt_status/fiq_step", stock kernel registers an AEE callback). With IRQ_EN+DUAL_EN kept and no kernel callback, an expiry first lands in ATF; whether ATF then lets the second expiry reset is UNK. Candidate reason why a dead kernel did not reboot tonight (not shown; W3 is the other candidate) | expdb RAM_CONSOLE lines; W4, W5 |
| W7 | OBS | Old mtk_wdt_init() only reloaded the length for a running watchdog, so the LK mode (IRQ/dual) stayed as is | mtk_wdt.c:288-298 (67ebb1be5) |
| W8 | OBS | panic=0 in our forced cmdline: a panic waits forever (no reboot). Stock config has no softlockup/hung-task detectors either (relied on AEE hang_detect + per-CPU wdtk kickers) | rp4pro_defconfig CONFIG_CMDLINE; stock-kernel-4.19.191.config:5618-5621; device-snapshot/dmesg.txt:2112-2162 |
| W9 | OBS | Restart handlers: PSCI SYSTEM_RESET (priority 129) runs before mtk_wdt_restart (128). The preloader logs a kernel-issued reset as "[RGU] rst from: kernel, STA 0x40000000", g_rgu_status 2, "bypass pwrkey: set", RAM_CONSOLE wdt_status 0x2 exp_type 0x0 = normal boot, no kedump. NONRST_REG2 (0x10007024) survives: 0x2C002003 -> "[FASTBOOT] reboot to boot loader" | expdb-after.txt:115351-116421; psci.c:327-329; FINDINGS M9 |
| W10 | DER | A panic with panic=10 reboots through the same path as `echo b > /proc/sysrq-trigger` (tested many times): normal boot into boot_a -> busybox ACM console, unless the 0x10007024 nibble was set to 3 (fastboot) before | W9 |
| W11 | OBS | Exception boots (LK crash in run 1: "rst from: lk", STA 0xE0000000, g_rgu_status 6, exp_type 6) make LK do an "mrdump boot": `video_hw_init: mrdump boot`, then kedump copies to expdb (partition 6) SYS_RAMCONSOLE_RAW, **SYS_PSTORE_RAW e0000@48090000** (our ramoops region, raw), SYS_MINI_RDUMP, SSPM/SCP/MCUPM dumps, ATF ramdump; "ddr reserve mode disabled", mrdump_output internal-storage. LK then resets again; run 1 ended in a normal stock boot without help (LOG 19:04) | expdb-after.txt:102267-102600, 101961; LOG.md |
| W12 | DER/UNK | A HW watchdog timeout (STA bit 31, not seen in any log) is "abnormal" for the preloader/LK, so expect W11: kedump (~0.3 s + ATF dump), one extra reset, then boot_a. UNK: whether that extra reset is warm (pstore stays in DRAM) or a PMIC full reset (DRAM lost; the kedump copy in expdb remains). UNK: "bypass pwrkey" for HW-WDT status (seen "set" for status 2 and 6) | W11 |
| W13 | OBS | ramoops is already in place: cmdline params, LK's pstore region 0x48090000+0xe0000 (reserved no-map in our tree as mblock-14-pstore), console 256 KiB, pmsg 64 KiB, ftrace 4 KiB, dump records 4 KiB x ~143, kmsg_bytes 256 KiB; PSTORE_RAM/CONSOLE/PMSG=y. Region is not used by LK/preloader/TF-A except that LK copies it (W11) and stock Android attaches at the same place | rp4pro_defconfig; first-boot.md section gap table; dmesg.txt:190 |
| W14 | OBS | Warm-reset survival works but with bit flips at ecc=0: run 5 console-ramoops-0 (38 KB) has ~167 non-printable bytes and character flips ("K    0.000000]", "ove2riding", "byTeS") | captures/run5/console-ramoops-0.txt |
| W15 | OBS | No DDR-reserve mode under mainline: stock kernel enables it ("mrdump_dbgtop_dram_reserved: DDR reserved mode enable ok", dbgtop@1000d000); LK logs "DDR reserve mode disabled"/"ddr reserve mode not be enabled yet" for our boots. DRAM is not held in self-refresh across the RGU reset, which explains W14 (INF) | dmesg.txt:206-209; expdb |
| W16 | OBS | rootfs v5 has systemd-pstore.service enabled (sysinit.target.wants) with the default pstore.conf (Storage=external, Unlink=yes): at every Debian boot it moves /sys/fs/pstore into /var/lib/systemd/pstore (RAM overlay, lost on reboot) and ERASES the ramoops records | unsquashfs of v5 |
| W17 | DER | The watchdog core stops a running watchdog on SYS_DOWN/SYS_HALT/SYS_POWER_OFF (watchdog_stop_on_reboot), so the HW watchdog is not what brings the device back after `systemctl poweroff` (STATUS open item). systemd's RebootWatchdogSec (default 10 min) does arm it during shutdown: a shutdown that hangs before kernel_power_off would reset after 10 min | watchdog_core.c:159-177; v5 system.conf |
| W18 | UNK | Tonight's hang type: (a) kernel alive (W3) or (b) dead kernel + bark detour (W6) or (c) panic with panic=0 (W8) but then W2/W3 should still have reset unless (b). Pstore of that session may still be in DRAM if the owner's long-press is a warm reset (first-boot.md: UNK) | LOG 23:33 |

## 2. What rp4pro-wdt changes (kernel/wdt/0001-0003)

1. **4956e7126** watchdog: mtk_wdt: a watchdog the bootloader left running is now programmed with
   `mtk_wdt_start()` (same as a userspace open): timeout set, IRQ_EN/DUAL_EN cleared when there is no
   pretimeout, `mediatek,disable-extrst` / `reset-by-toprgu` read before it. Driver only.
2. **6954cb575** dts (base mt6893-retroid-rp4pro.dts, reaches every board tree): `&toprgu`
   `/delete-property/ interrupts;` as stock. Together with 1: mode 0x7d -> 0x35 at probe, an expiry is a
   plain TOPRGU reset after 31 s without feeding.
3. **ca7a2abea** rp4pro_defconfig: WATCHDOG_SYSFS, HANDLE_BOOT_ENABLED, OPEN_TIMEOUT=0;
   SOFTLOCKUP_DETECTOR + BOOTPARAM_SOFTLOCKUP_PANIC=1 (20 s), HARDLOCKUP_DETECTOR buddy +
   BOOTPARAM_HARDLOCKUP_PANIC (10 s), DETECT_HUNG_TASK 120 s + BOOTPARAM_HUNG_TASK_PANIC=1,
   PANIC_ON_OOPS, PANIC_TIMEOUT=10. Cmdline: `panic=0` -> `panic=10 softlockup_all_cpu_backtrace=1`,
   `ramoops.ecc=0` -> `ramoops.ecc=16`. Same ramoops region and zone sizes. Ftrace stays off
   (CONFIG_FTRACE is not set in the tree).

Hang coverage after this (DER): oops/panic -> 10 s -> SW reset, normal boot (W10). CPU spinning with
IRQs on > 20 s -> softlockup panic. IRQs off > 10 s on one CPU -> buddy hardlockup panic. Task in D > 120 s
-> hung-task panic. Whole kernel dead -> HW watchdog 31 s -> LK exception path (W12). Kernel alive but
userspace frozen -> systemd RuntimeWatchdogSec (rootfs, section 4). In every case the console log up to the
hang is in console-ramoops (written synchronously by printk); panics also leave dmesg-ramoops-N.

## 3. Risks

- Boot loop instead of a hang if a driver softlocks or a probe blocks > 120 s on every boot. Same recovery
  as a hang (BROM/mtkclient), but the log is in pstore/expdb.
- hung_task_panic kills a session whose task legitimately waits > 120 s in D (slow I/O). Owner-present
  sessions can relax it at runtime: `echo 0 > /proc/sys/kernel/hung_task_panic`.
- ecc=16 changes the record layout: stock Android can no longer parse our records, and image 14's first
  boot drops the ecc=0 records left by image 12/13. **Read /sys/fs/pstore on the old image before flashing 14.**
  ECC also takes ~11% of each zone (console ~227 KiB usable).
- HW watchdog expiry goes through LK's mrdump/kedump path (W11/W12): an extra reset and ~1-2 s; whether DRAM
  survives that second reset is UNK, so the expdb copy (SYS_PSTORE_RAW) is the fallback.
- If W2 does not hold for some boot path (watchdog not running at kernel start), nothing starts it until
  systemd opens /dev/watchdog; the busybox stage then has no hardware watchdog (detectors still work).
- The fastboot flag path is unchanged: 0x10007024 is NONRST_REG2, not touched by mtk_wdt; sysrq b still goes
  PSCI -> RGU SW reset. A watchdog/panic reboot boots normally unless the nibble was already 3.

## 4. Rootfs side (queue note in handoff-rootfs.md)

- `/etc/systemd/system.conf.d/50-rp4-watchdog.conf`: `[Manager] RuntimeWatchdogSec=30s`,
  `RebootWatchdogSec=2min`. systemd opens /dev/watchdog0 and the kernel stops feeding it; PID 1 frozen
  > 30 s -> reset. A hung reboot/poweroff resets after 2 min (set `off` if poweroff must never come back).
- `/etc/systemd/pstore.conf`: `[PStore] Unlink=no` (W16), so records stay in ramoops.
- A oneshot `rp4-pstore-save.service` (After=systemd-pstore, local-fs): `cp -a /sys/fs/pstore/.
  /root/pstore/$(date +%s)/` and log the first lines of any dmesg-ramoops-* to the journal. The rootfs is
  RAM only, so this is for the current session; the real read point is the busybox console right after
  the reboot: `ls -l /sys/fs/pstore; cat /sys/fs/pstore/console-ramoops-0`.

## 5. Test plan for image 14 (main session; 2 and 3 reboot the device)

1. Read-only, busybox console:
   - `cat /proc/sys/kernel/panic /proc/sys/kernel/panic_on_oops /proc/sys/kernel/softlockup_panic /proc/sys/kernel/hardlockup_panic /proc/sys/kernel/hung_task_panic`
     -> 10 1 1 1 1; `cat /proc/sys/kernel/nmi_watchdog` -> 1.
   - `dmesg | grep -E "mtk-wdt|ramoops|lockup"` -> "Watchdog enabled (timeout=31 sec", "ramoops: using
     0xe0000@0x48090000, ecc: 16", a buddy hardlockup line.
   - `busybox devmem 0x10007000 32` -> bit 0 set, bits 3 and 6 clear (0x35 expected). Bit 0 clear = W2 does
     not hold on this path (risk above).
   - `cat /sys/class/watchdog/watchdog0/{state,timeout,bootstatus}`.
2. Panic test: `echo 1 > /proc/sys/kernel/sysrq; echo c > /proc/sysrq-trigger`. Expect ACM back after
   ~10 s + boot, `ls /sys/fs/pstore` shows dmesg-ramoops-0.. with "sysrq triggered crash".
3. Watchdog test (exercises W12): `echo 1 > /dev/watchdog` (opens, pings, closes without 'V': "watchdog did
   not stop!"; the kernel stops feeding it). Expect a reset ~31 s later, maybe one extra LK reset, then ACM.
   Record the time to ACM and whether console-ramoops-0 survived. When UFS read-only works, read expdb for
   "[RGU] STA", "kedump: boot_reason", SYS_PSTORE_RAW.
4. Before flashing 14: read the pstore of the 23:33 session on image 12 (busybox console after the owner's
   long-press): `ls -l /sys/fs/pstore; cat /sys/fs/pstore/console-ramoops-0 | tail -200`.

## 6. Open

- DDR-reserve mode (dbgtop@1000d000) would stop the bit flips and let LK's full mrdump work; needs the
  DBGTOP register sequence from vendor source (not ported).
- A real IRQs-off hang test (needs a test module) and the HW-WDT boot reason in expdb.

## 7. Image 16d: stale and corrupt pstore records; image 17 changes (2026-12-03, offline)

Inputs: captures/run16d-pstore-summary.txt (16d boot, uptime 104 s), run16d-psp-*.txt (boot after the
PPSSPP reset), run16d-prev-console-tail.txt, init v1/v2 sources, fs/pstore in the 7.3.4 tree. No device
commands.

| # | tag | finding | source |
|---|---|---|---|
| W19 | OBS | The console-ramoops-0 seen in every 16d boot is text written by **/init v1** ("pstore (previous boot): ..." without v2's "(summary: ...)" suffix; v1's gamepad test; panfrost probe freeze at 7.55 s) = an image-16 loop boot. No 16d boot (init v2 writes kmsg marks, a 2 s heartbeat and an rp4-diag dump to pmsg) ever shows up in a later boot's records | run16d-psp-console-tail.txt, init vs init.v2 |
| W20 | OBS | pmsg-ramoops-0 existed after the 16 loop ("console-ramoops-0 dmesg-ramoops-0.enc.z pmsg-ramoops-0") but is absent in every 16d listing, although v2 writes pmsg at every boot | same |
| W21 | OBS | The same `dmesg-ramoops-0.enc.z`, 2156 bytes, mtime "Apr 13 2026", "ECC: 6 Corrected bytes, 4 unrecoverable blocks", was already listed by the 16d boot captured at uptime 104 s, and the 16 loop boot listed a dmesg-ramoops-0.enc.z too | run16d-pstore-summary.txt, console text |
| W22 | DER | So the "Panic#1" record is NOT from the PPSSPP reset. Its readable start is Debian/systemd early-boot lines at 68.6 s, which fits the image-14 + v7 `sysrq c` test (LOG, 11:05: Debian booted, then the forced panic). "Apr 13 2026" vs Dec 2026 = "1776..." vs "1796..." in the header's epoch seconds: a flipped digit, the header itself is damaged | W21, LOG.md |
| W23 | DER | Since the image-16 loop, NOTHING a boot writes to the ramoops region (console, pmsg, dmesg dumps) is seen by the next boot; the old content stays and slowly decays (14: readable; 16 loop: already .enc.z). The reset cause of the third PPSSPP run is therefore unknown (panic or hardware-watchdog freeze) | W19-W22 |
| W24 | UNK | Where the writes go: (a) they never reach DRAM in the running boot (EMI MPU write-protect of 0x48090000 set by LK/ATF/GZ on some boot path, mapping problem) or (b) they reach DRAM but a reset/boot path puts older content back (LK/kedump/expdb restore, DRAM init) or wipes only the headers. Writes did persist on 12/13 (run 13 hang2 console tail) and the 16 loop | |
| W25 | OBS | Compression makes a damaged record useless: pstore compresses dump records with deflate (CONFIG_PSTORE_COMPRESS=y, ~6.8 KB of text into a 4 KB record); one ECC-unrecoverable 255-byte block breaks the stream for everything after it. Uncompressed, the damage stays local | fs/pstore/platform.c:204-349 |
| W26 | OBS | `pstore.compress=none` is honoured by allocate_buf_for_compression() (no big_oops_buf, records written as text, header 'D'); old compressed records then stay .enc.z | platform.c:210-213, 583-600 |

Image 17 (rp4pro-boot17) for B:
- f54c50af8 pstore/ram: the attach state of every zone is printed at boot (pr_debug -> pr_info):
  "ramoops: ramoops:console: found existing buffer, size N, start M" / "found existing empty buffer" /
  "no valid data in buffer (sig = ...)" / "found existing invalid buffer" + "attached ... 0x..@0x..".
  One boot log then tells whether the previous boot's writes were there (size/start moved) or not.
- ed6593b80 cmdline: `pstore.compress=none`, `ramoops.record_size=0x10000` (8 dmesg records of 0x11e00 in the same
  0x8f000 dump area; Part1 holds the last ~64 KiB of the log). Region, console 256 KiB, pmsg 64 KiB, ftrace 4 KiB, ecc=16
  unchanged. The old .enc.z record is kept as is.
- initramfs: /bin/rp4-pstore-check reads the live zone headers (sig/start/size) of dmesg0 (0x48090000), console
  (0x4811f000) and pmsg (0x4815f000) from DRAM with busybox devmem (uncached /dev/mem map; STRICT_DEVMEM allows it,
  the region is no-map). `rp4-pstore-check mark` writes a unique "rp4mark-<id>-<uptime>" to kmsg and pmsg, re-reads the
  headers (start must advance) and prints the console/pmsg bytes just before the write position from DRAM (the marker
  must be there). /init v3 prints the boot id in its first mark, and the summary greps the previous records for boot ids
  and markers, prints the attach lines, and for each dmesg record the panic/oops lines and the last 30 lines.
- Live kernel log over USB: `usbnet ecmlog` = ECM + a second ACM port (acm.gs1 -> /dev/ttyGS1) with
  `cat /dev/kmsg > /dev/ttyGS1` respawned; on the Mac tools/acm/acmklog.py reads the highest-sorted cu.usbmodem* (the
  shell tools now take the lowest-sorted one, sorted()[0]). The pump dies at netroot (busybox init kills all processes);
  in Debian restart it from the ACM shell:
  `setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' </dev/null >/dev/null 2>&1 &`.
  If the host does not configure the 3-function gadget in 30 s, usbnet falls back to ACM only (as before).

Test plan B (image 17, busybox console, before Debian):
1. `dmesg | grep -a ramoops` -> attach lines; note console/pmsg "size, start". `cat /tmp/pstore-summary.txt`.
2. `rp4-pstore-check mark` -> start advances and the marker text shows in the console and pmsg dumps = writes reach
   DRAM in this boot (W24 a excluded). If the headers do not move or the bytes do not show the marker: W24 a (writes
   lost before DRAM) -> next: check EMI MPU, try `ramoops.mem_type=1` (Device mapping).
3. Warm reset: `echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger`. Next boot: summary "boot ids / markers"
   must list the marker, console-ramoops-0 must end with this boot's lines, and the attach line for console must show
   the size/start that step 2 printed. If not: the PSCI/RGU reset path or LK puts old content back (W24 b).
4. Repeat 2 then `echo c > /proc/sysrq-trigger` (panic=10 -> reset): next boot must have a plain-text dmesg-ramoops-0
   with "sysrq triggered crash" and the marker in the console record.
5. Repeat 2 then the hardware watchdog path: `echo 1 > /dev/watchdog` (reset after ~31 s; LK exception/kedump path,
   W11/W12). Next boot: same checks. A difference between 3/4 and 5 localises the loss to the exception path.
6. Only then run the PPSSPP test (gpu-bringup.md s10) with `usbnet ecmlog` + acmklog.py running, so the log up to the
   death is on the Mac whatever pstore does.

## 8. Root cause: LK restores an old expdb kedump over the pstore range on every boot (2026-12-03, offline)

Inputs: dumps/fw167-adb/lk_a.img (LK, Thumb-2, PIC, loaded at 0x48200000 = file offset 0x200; disassembled with r2
plus a PC-relative string resolver), research/captures/firstboot1/expdb-after.{img,txt}, run17/klog-T10.1.txt,
strings of dumps/fw167-adb/super.img, `git diff rp4pro-boot14 rp4pro-boot17`. No device commands.

| # | tag | finding | source |
|---|---|---|---|
| W27 | OBS | No kernel change explains it: 14..17 touch neither the ramoops region (mblock-14-pstore 0x48090000+0xe0000 no-map, same cmdline region) nor RGU/NONRST. New in 16: wifi carve-outs 0x8fb00000/0xbc000000, PWRHOLD power-off (sys-off POWER_OFF only, not restart), idle states default-off, mtk_wdt suspend/resume; 17: attach log, compress=none, record_size | git diff rp4pro-boot14..rp4pro-boot17 |
| W28 | OBS | LK runs `kedump_mini` on EVERY boot ("kedump mini start", "boot_reason(N)"). Normal boots print "kedump: last is (not) full pmic reset!" and then BOTH branches call the expdb restore routine at lk 0x48233e58 (call site 0x482352b4) | lk 0x48235282-0x482352b4, 0x482358ca; expdb-after.txt:103333, 108277, 117747 |
| W29 | OBS | Restore routine 0x48233e58: reads 0x1030 bytes at expdb offset 0; needs magic 0xaee0dead and entry count > 16; prints "kedump: found content in expdb"; walks the 0x40-byte entries for KEDUMP_CRC, SYS_RAMCONSOLE_RAW and SYS_PSTORE_RAW; reads both into temp buffers and checks crc32 against KEDUMP_CRC ("temp pstore crc fail" otherwise); then if `ram_console_should_restore(saved_rc)` (0x48237bcc) it prints "kedump: ram_console_should_restore" and memcpy()s the saved ram_console over SRAM 0x11d000 and the saved 0xe0000 pstore image over pstore_addr (0x48090000, from the preloader's memory_info: "RAM_CONSOLE pstore_addr:0x48090000, pstore_size:0xE0000") | lk 0x48233e8e-0x48233ed0, 0x48233f5c-0x482341fa; memcpy calls 0x482341f6, 0x48234208 |
| W30 | OBS | `ram_console_should_restore` returns 1 if any non-zero saved field differs from this boot's: saved wdt_status (rc+0x40) vs current, saved fiq_step (rc+off_linux) vs current, saved exp_type (rc+off_linux+4, tag 0xaeedead0) vs current. An exception dump (watchdog/LK crash) vs a normal boot (wdt_status 2 after a kernel reset, exp_type 0) always differs | lk 0x48237bcc-0x48237c60; current values set at 0x482379a4-0x482379bc |
| W31 | OBS | Nothing in LK clears the expdb header after restoring (only rc+0x24 "lk dump step" is zeroed, 0x4823836c). Stock Android's AEE daemon has write access to expdb and an erase step: aee_aedv strings "ipanic_blk_erase", "erase ipanic partition before read", "There is already a wdt_status(0x%x) read from expdb"; sepolicy `allow aee_aedv expdb_block_device (blk_file (... write ...))` | super.img strings |
| W32 | OBS | The format matches the run-1 capture: expdb offset 0 = magic 0xaee0dead, 17 entries, SYS_RAMCONSOLE_RAW @0x2000+0x800, SYS_PSTORE_RAW @0x2800+0xe0000, KEDUMP_CRC @0xe2800 = crc32 of both (verified: 0x44b8ff4b, 0x5432ee8a); saved wdt_status 6, exp_type 6 | tools/expdb-kedump.py on firstboot1/expdb-after.img |
| W33 | DER | Root cause: the image-16 loop ended in a hardware-watchdog exception boot, LK's kedump saved the pstore range (= the v1 loop console, 54592 bytes ending at panfrost 7.55 s, plus the old "Apr 13" dmesg record) to expdb, and full-PMIC-reset into a normal boot. Since then no stock Android boot has run to erase the header, so on EVERY boot (16 loop, 16d, 17, after sysrq-b, after panic) LK copies that same snapshot over 0x48090000 before the kernel starts. The kernel's writes do reach DRAM (17 marker seen via /dev/mem) and are overwritten at the next boot. Explains W19-W24: identical attach lines every boot, pmsg "empty" (empty at dump time), dmesg1-7 sig 0xffffffff, marker gone | W28-W32, klog-T10.1.txt:246-297 |
| W34 | INF | Why 12/13/14 were not hit after the run-1 LK-crash dump: run 1 ended in a stock Android boot whose aee_aedv processed the dump and erased the header (W31); the expdb copy in firstboot1 was taken during that stock boot. The stock boot's console-ramoops (262132 bytes, "old session") was itself LK's restore | LOG 19:04; W31 |
| W35 | UNK | Whether later exception boots (16d's panfrost freeze, the PSP reset) re-dumped: the record never changed, so either they did not dump (LK skips when its ram_console "dump step" rc+0x24 is set, "kedump: last lk dump is not finished at step %u", or another guard) or they dumped the same restored image. Reading expdb answers it | lk 0x4823837c, 0x48235f34 |

Not the cause (checked): DT ramoops vs cmdline (cmdline only, unchanged), mem_type/caching (writes seen in DRAM through an
uncached /dev/mem map), overlap (0x48090000 is only mblock-14-pstore; neighbours aee_debug_kinfo 0x48080000, minirdump
0x48170000), RGU/PWRHOLD/boot-reason patches (no NONRST/MODE writes in 14..17 beyond mtk_wdt mode at probe).

Fix (two parts):
1. Clear the stale dump (makes image 17 persist again, no rebuild). Read expdb first, it is also the direct proof:
   `<mtkvenv>/bin/mtk r expdb expdb-17.bin --preloader ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (same
   preloader-window procedure as STATUS "No console"), then offline `python3 -I tools/expdb-kedump.py expdb-17.bin`
   -> expect magic VALID, CRCs ok, saved wdt_status/exp_type of a watchdog exception, pstore console "size 54592".
   The LK text log in the same dump should show "kedump: found content in expdb" and "kedump:
   ram_console_should_restore" in every boot since the loop. Then `tools/expdb-kedump.py expdb-17.bin --clean
   expdb-17-clean.bin` (zeroes only the first 4 KiB) and `mtk w expdb expdb-17-clean.bin --preloader ...`. Booting
   stock Android once should do the same (aee_aedv, W31), but is not verified.
   Every later exception boot (hardware watchdog, LK crash) re-arms it until the header is cleared again; a durable
   clear needs UFS writes to expdb (13u write guard would need an expdb-only exception).
2. Kernel branch rp4pro-boot17p (local, off rp4pro-boot17; patches kernel/rp4pro-boot/patches-run17p; NOT built,
   /Volumes/rp4build has 3 GiB free): 75c0306e0 dts: no-map carve-out `rp4pro-ramoops@200000000` (1 MiB, mid rank 1,
   clear of LK mblocks, 0x49100000 kedump/fastboot buffer, RKP 0xd0000000, DRAMC calibration pages); LK's pstore mblock
   stays reserved, unused. 804da40ab cmdline `ramoops.mem_address=0x200000000` (sizes/ECC/layout unchanged: dmesg
   0x200000000, console 0x20008f000, pmsg 0x2000cf000), marker firstboot17p. LK's restore then cannot touch live
   records, whatever expdb holds. Trade-off: LK only saves its own range to expdb, so a hang that goes through the LK
   exception path (watchdog -> kedump -> full PMIC reset) keeps its log only if DRAM survives that reset (UNK). With
   part 1 alone, such hangs ARE captured via expdb (that is how the loop record survived), at the price of re-clearing.
   Recommendation: do part 1 now; build 17p when disk allows and use it if exceptions keep re-arming the restore.
   initramfs rp4-pstore-check (source updated, needs a re-pack) reads the zones from the cmdline, so it follows the
   move; on 17p it also prints the LK window headers (lk-dmesg0/lk-console): "size 54592" there = restore still armed.

Device test plan C (owner; mtkclient steps reboot the device):
1. Before anything: on the running image, `dmesg | grep -a ramoops` (attach lines, note console size/start).
2. mtkclient `r expdb` (preloader window), offline expdb-kedump.py: confirm W33 (magic, CRC ok, console 54592).
   grep the LK text in the dump for "found content in expdb" / "ram_console_should_restore".
3. Write the cleaned copy back; boot image 17. This first boot's attach lines show whatever DRAM held (the last
   restored snapshot, maybe plus the previous boot's text): not a test yet. `rp4-pstore-check mark`, then
   `echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger`.
4. Next boot: console attach size/start = the values after the mark, summary lists the marker; dmesg 1-7 still
   empty. Then plan B steps 4 (sysrq c) and 5 (`echo 1 > /dev/watchdog`). After step 5 (exception path) expect the
   restore to be armed again: next boot shows the step-5 log (good), the boot after that shows it AGAIN even after a
   new mark (re-armed); re-read + clean expdb.
5. 17p (when built): same marks; persistence across sysrq b/c must hold with expdb left dirty; lk-console shows the
   stale snapshot. Step 5 on 17p tells whether DRAM survives the exception path's full PMIC reset.
