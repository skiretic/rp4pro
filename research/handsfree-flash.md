# Hands-free flash: boot the new boot_a without the power hold

Written 2026-12-05 by the hands-free-flash agent (no device commands, nothing flashed, nothing pushed). Goal: after a
flash the handheld boots the new boot_a by itself, so the owner no longer holds power 10-15 s. The owner's go for every
flash stays as it is (TESTING s3); this only removes the physical step.

Tags: OBS = seen in a log, dump or source; DER = follows from OBS; INF = likely, not shown; UNK = open.

## 1. Recommendation

**Option A1: keep mtkclient, but end the DA session with the DA's REBOOT form of the SHUTDOWN command
(is_dev_reboot = 1, bootup = 0, dlbit = 0) instead of mtkclient's `reset`, which is the POWER-OFF form.**
Implemented in `tools/flash-boot2.sh` (same calling convention as flash-boot.sh). It also reads boot_a back in the same
DA session and only reboots when the read-back equals the image; on a mismatch it powers off as today.
No kernel change, no change in the venv (mtkclient is patched in the script's own process only), no new storage write
beyond the boot_a write that every flash already does. If A1 does not reboot on the first try, the same script has a
fallback mode (A2, `RB2_MODE=swrst`): a TOPRGU software reset through the DA extension's register write.

Ranking: A1 > A2 > C1 (LK fastboot, broken since 12-03) > B (kernel self-flash; works without the preloader, but large,
and cannot replace mtkclient for a bad image) > C2 (A/B slots: no gain).

## 2. Why the handheld powers off today

| # | Tag | Finding | Evidence |
|---|-----|---------|----------|
| H1 | OBS | Run 31: `mtk multi "w boot_a IMG;reset"` wrote fine ("Wrote ... to sector 173312 with sector count 16384"), then "DeviceClass - [Errno 60] Operation timed out", "Reset command was sent. Disconnect usb cable to power off.", handheld OFF, owner power hold | captures/run31/00-flash31.log; LOG 15:08 |
| H2 | OBS | This handheld runs the XFLASH (V5) DA: config `damode=DAmodes.XFLASH` for hwcode MT6891/MT6893, log lines "DAXFlash - ...", extensions loaded ("Register read/write not allowed patched") | mtkclient config/brom_config.py:1826; run31 log |
| H3 | OBS | mtkclient `reset` = `mtk.daloader.shutdown(bootmode=0)` -> `DAXFlash.shutdown(async_mode=0, dl_bit=0, bootmode=0)`; it sends SHUTDOWN 0x010007 and then 8 u32 `hasflags, enablewdt, async_mode, bootmode, dl_bit, dont_resetrtc, leaveusb, 0`; `hasflags` is set to 1 ONLY if async/dl_bit/bootmode is non-zero, so `reset` sends ALL ZEROS | Library/DA/mtk_da_handler.py:1397-1401; mtk_daloader.py:315-321; xflash/xflash_lib.py:808-833 |
| H4 | OBS | MTK's own SP Flash Tool names the same fields `struct reboot_option { is_dev_reboot ("1: below arg is valid; 0: below arg is invalid"), timeout_ms, async ("1: disconnect before watchdog timeout; 0: after"), bootup ("1: enter charging after download; 0: auto boot up after download"), dlbit ("1: PreLoader enters download mode without timeout"), bNotResetRTCTime }`; its `reboot_device()` sends is_dev_reboot = 1, timeout_ms = 3000, rest 0. FlashTool_EnableWDT_Arg documents the same as a watchdog reboot | public SP-Flash-Tool sources: BootRom/common_struct.h, Cmd/ICommand.cpp (reboot_device), BootRom/flashtool_api.h:466-473 (github code search, read 2026-12-05) |
| H5 | OBS | Penumbra (independent Rust MTK tool) XFlash: `shutdown()` = all zeros (= mtkclient reset); `reboot(mode)` = is_dev_reboot 1, timeout_ms 0, bootup = mode (Normal 0, HomeScreen 1, Fastboot 2), dlbit 0, not_reset_rtc 0, not_disconnect_usb 0. Field doc: "is_dev_reboot: If set, the device will reboot into the specified bootup mode"; "dlbit: ... enter download mode on the next boot if set" | shomykohai/penumbra core/src/da/xflash/protocol.rs:496-540, structs.rs:53-71 |
| H6 | DER | So `reset` with all zeros = "is_dev_reboot 0: below args invalid" = the DA's power-off path, which is exactly H1. mtkclient has NO CLI switch for the reboot form: `reset` hard-codes bootmode 0 and nothing else calls shutdown with flags | H3-H5 |
| H7 | OBS/DER | mtkclient's comment "bootmode 0: shutdown 1: home screen, 2: fastboot" is misleading: with is_dev_reboot = 1, bootup 0 = auto boot up (normal), bootup 1 = "enter charging after download" (SP Flash Tool). Do NOT use mtkclient's HOME_SCREEN (1): per MTK it means charger mode | H4, xflash_lib.py:818 |
| H8 | OBS | A plain sysrq-b reboot with no mtkclient waiting boots LK -> boot_a by itself, the preloader's USB handshake window just times out (many times: e.g. LOG 12-04 "Plain sysrq-b reboot from 23s boots by itself"; storm counts run27) | LOG 474-475, 540 |
| H9 | OBS | The kernel's reset reaches the preloader as "[RGU] rst from: kernel, STA 0x40000000", normal boot, no kedump; NONRST_REG2 (0x10007024) survives resets and its low nibble 3 sends LK to fastboot | watchdog-pstore.md W9, FINDINGS M9 |

## 3. Options

### A1. DA reboot command (recommended)

What changes: the end of the DA session sends SHUTDOWN 0x010007 with `pack("<IIIIIIII", 1, timeout_ms, 0, 0, 0, 0, 0,
0)` = is_dev_reboot 1, timeout_ms (script default 0, as Penumbra; SP Flash Tool uses 3000), async 0, bootup 0 (normal),
dlbit 0 (preloader keeps its normal short download timeout), not_reset_rtc 0, not_disconnect_usb 0, plus the trailing 0
word that mtkclient already sends and this DA accepted in run 31.

- INF: the DA then resets the SoC through TOPRGU; the preloader comes up with the USB download window open, nobody on
  the Mac is waiting (mtkclient has exited), the window times out and it boots LK -> boot_a, the same path as H8.
- UNK-A1a: which reset the DA uses. timeout_ms 0 is probably a software reset (STA 0x40000000 as in H9 = "normal" for
  the preloader). A real watchdog expiry (perhaps timeout_ms 3000) would show STA bit 31, which the preloader / LK treat
  as abnormal (watchdog-pstore.md W12: kedump into expdb, one extra reset, then boot_a). Either way it boots by itself
  (INF), but the second case writes a kedump record into expdb (cleaned at 08:23 today). That is why the default is 0.
- UNK-A1b: whether this DA build honours is_dev_reboot (it is MTK's standard "reboot after download" path used by SP
  Flash Tool, so INF yes). If it ignores it, the handheld either powers off (as today) or stays in DA mode: nothing
  worse than today, owner power hold.
- UNK-A1c: whether the DA's reboot keeps the NONRST_REG2 nibble at 0. It reads 0x40002000 today (LOG 08:38, R3), so a
  normal boot is expected; a nibble of 3 would send LK to fastboot (visible: no mainline console, `fastboot devices`
  lists it; `fastboot reboot` then gets out of it with no button).
- Read-back verify (added): `r boot_a` in the same DA session (64 MiB read, ~5-15 s), sha256 of the first
  len(image) bytes must equal the image; this is a READ, no extra write. The rest of the 64 MiB partition is not
  compared (it holds old bytes past the image end, never used: the boot header gives the sizes).
- Cost: one extra USB read per flash; risk: none beyond today's flash (same write, same DA, the only new packet is the
  shutdown parameters).

### A2. TOPRGU software reset through the DA extension (fallback inside the same script)

`RB2_MODE=swrst`: after the verified write, `XFlashExt.custom_writeregister(0x10007014, 0x1209)` = WDT_SWRST with
its key, the same register write mainline mtk_wdt_restart() and TF-A's PSCI SYSTEM_RESET do (FINDINGS W9: the
kernel's reset is that path and boots normally). OBS: the DA extension exposes a 32-bit register write (CUSTOM_WRITEREGISTER
0x0F0004, xflash/extension/xflash.py:452-459; "Register read/write not allowed patched" in the run-31 log). Not via
`mtk da poke`: that CLI path uses CUSTOM_WRITEMEM (memory copy, access width unknown) and cannot select the register
write (mtk_da_handler.py:1248-1258, mtk_daloader.py:403-415).
- UNK-A2a: whether WDT_MODE as left by the DA routes SWRST to a full reset (mainline writes SWRST without touching
  MODE, so INF yes).
- Same NONRST_REG2 caveat as A1c.

### A3. Not useful

- `mtk reset` / `mtk multi ...;reset`: power-off (H1, H6).
- mtkclient `meta2` / `--wdt`: preloader-mode meta entry, not a reboot after a DA write.
- dl_bit = 1: the opposite of what we want (preloader waits forever in download mode).

### B. Kernel self-flash through a compiled-in boot_a window

The running test kernel receives the new image over USB networking (or Wi-Fi), writes it to boot_a through the UFS RO
lock with ONE compiled-in window on boot_a (as image 28w did for init_boot_a, FINDINGS UFS4), reads it back, compares
the sha256, then `sync; echo b > /proc/sysrq-trigger`. No preloader, no mtkclient, no USB DA session.

Window (OBS, three sources agree): LUN 2 (user LU, sdc), 4096-byte LBAs **173312..189695** (16384 blocks, 64 MiB),
GPT entry 30 "boot_a" in dumps/fw167/gpt.bin (decoded 2026-12-05: entry 30 first 173312 last 189695); mtkclient dump
log dumps/fw167/mtkclient-r-boota.log "Dumped sector 173312 with sector count 16384 as boot_a.bin"; every flash log
"Wrote ... to sector 173312 with sector count 16384"; mainline capture ufs1/02 "sdc30 boot_a start=1386496 size=131072"
(512-byte units: /8 = 173312, 131072/8 = 16384). Neighbours: **lk_a ends at 173311** (directly below: a one-block
error there bricks slot a's LK, recovery only by mtkclient), vendor_boot_a starts at 189696.

Code change (on the 28w pattern, 11b6dd6ef): a second Kconfig choice or a changed constant set:
wp_lun = 2, wp_first_lba = 173312, wp_last_lba = 189695, log line "ONE write window: LUN 2 LBA 173312..189695
(boot_a), all else refused"; everything else in the guard unchanged (WRITE(10)/(16) wholly inside the window on LUN 2,
SYNCHRONIZE CACHE on LUN 2 only, everything else refused); check script = check23w.sh's 28w block with the boot_a
constants, GPT entry 30 instead of 32, wpstores.py must decode exactly 2 / 0x2a500 / 0x2e4ff; the device helper =
ufs-wproof.sh's loader + identify step (partition 30, start 173312, 16384 blocks, neighbours adjacent, lk_a and
vendor_boot_a hashes before / after) + `dd if=new.img of=/dev/sdc30 bs=4096 oflag=direct conv=fsync` + read-back
compare after drop_caches.

Assessment:
- It only works when the CURRENT image boots far enough to load the UFS stack (rp4-ufs-ro is a module set loaded by
  hand) and bring up the network. A bad new image needs mtkclient anyway (as today), so B never replaces A.
- Every test image would then carry a writable boot_a (one window, but permanent in every build), and the window sits
  next to lk_a: a guard bug of one block is worse here than with init_boot_a (unused, zeros). 28w proved the guard on
  hardware, but only for init_boot_a.
- rp4-ufs-ro refuses windowed kernels by design (28w notes); B needs its own loader in every image.
- Gain over A1: works with no USB DA session at all (e.g. over Wi-Fi with no cable). Not needed for the power-hold
  problem. Keep as a later option (e.g. for the SD-boot / installer work).

### C1. LK fastboot via NONRST_REG2 (was hands-free; broken since 12-03)

FINDINGS M9/M18: `busybox devmem 0x10007024 32 0x40002003; sysrq b` -> LK fastboot -> `fastboot flash boot_a IMG`
-> `fastboot reboot` = no buttons at all (used runs 4-17). OBS: since the stock-Android recovery boot on 12-03 LK
ignores the flag (FINDINGS M17 (second table), LOG 12-03 "the RGU fastboot flag is still ignored: flashing still
needs one power-button hold"). UNK: why (stock Android may have changed para/misc/boot_para state that LK reads; LK
disassembly would tell). Worth a read-only look later: if fixed, `fastboot reboot` is a second hands-free route, but
fastboot cannot catch a broken boot (the image must boot to set the flag), same limit as B.

### C2. A/B slots

boot_b holds stock Android = the recovery path (TESTING s6); switching slots per test would either overwrite it or need
LK slot metadata writes (misc / boot_ctrl). No help with the power hold. Rejected.

## 4. What to try on the next flash (needs the owner's go, as every flash)

Command (main session, image and its first 8 sha256 hex digits as usual, same as flash-boot.sh plus nothing else):

    tools/flash-boot2.sh /Volumes/rp4build/out-rp4pro/boot-rp4pro-NN.img SHA8 research/captures/runNN/00-flashNN.log

Expected log tail: "Wrote ... to sector 173312 with sector count 16384", "Dumped sector 173312 with sector count 16384",
"RB2: image sha256 X, boot_a read-back first N B sha256 X", "RB2: VERIFY OK", "RB2: DA SHUTDOWN is_dev_reboot=1 ...",
then "RB2: mainline console enumerated N s after mtkclient finished" (script exit 0).

Test plan (minimal):
1. Owner go for the flash. Run the command above. Owner watches the screen but does NOT touch the power key for 90 s.
2. PASS = the script prints "mainline console enumerated" and the first checks (TESTING s3) show the new marker and
   release. Record: the time from "RB2: DA SHUTDOWN" to enumeration, the RB2 lines.
3. On the new boot (read-only): `cat /proc/cmdline` (LK's boot reason fields, if any), `busybox devmem 0x10007024 32`
   (nibble must be 0), whether pstore shows the pre-flash boot's console (= warm reset, DRAM kept) - this tells
   UNK-A1a. Optional at the next expdb read: whether a new kedump record appeared.
4. If the handheld powers off or stays in DA mode (exit 2): owner power hold as today; log it. Next flash: same with
   `RB2_TIMEOUT=3000` (SP Flash Tool's exact values); if that also fails, `RB2_MODE=swrst` (A2).
5. If it lands in fastboot (`fastboot devices` shows it): `fastboot reboot` (no write), and note NONRST_REG2.
6. Fallback at any time: `RB2_MODE=off` = run 31 behaviour, or the old tools/flash-boot.sh.

Offline checks done (no device): `sh -n` OK; `flash-boot2.sh --selftest` MATCH on an equal prefix, MISMATCH on a
one-byte change and on a missing read-back; the patched symbols exist in the venv's mtkclient 2.1.4
(Cmd.SHUTDOWN = 0x010007, DAXFlash.shutdown, XFlashExt.custom_writeregister, mtkclient.mtk.main); bad RB2_MODE and a
wrong SHA8 are refused before mtk starts.

## 5. What needs the owner's go

- Each flash with flash-boot2.sh (it writes boot_a, as every flash). The read-back and the reboot packet are not
  storage writes; the script writes nothing else.
- B (if ever wanted): a new kernel with a boot_a write window, and every self-flash, each a storage write.
- C1 investigation is read-only (LK disassembly offline; reading NONRST_REG2 on the device is a read).
- The 64 MiB read-back goes to /Volumes/rp4build/flash-rb/ (not in git; overwritten each flash).
