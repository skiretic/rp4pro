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
