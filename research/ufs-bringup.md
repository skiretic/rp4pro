# UFS bring-up: internal storage, read-only first

Goal: Linux sees the internal UFS (SK hynix HN8T05DEHKX073) and can read it, while nothing
can write to it. Later, Debian goes on the userdata partition.

Tags: OBS = seen in a source, DER = derived from OBS by a stated step, INF = inference,
UNK = unknown. Sources:
- live.dts = device-snapshot/live.dts (stock fw 167 DT)
- dmesg = device-snapshot/dmesg.txt (stock fw 167 boot)
- parts = dumps/fw167-adb/partitions.txt
- wt = kernel worktree /Volumes/rp4build/wt-ufs, branch rp4pro-ufs, based on rp4pro-boot
  a513e7f2e
- M6891-docs = MT6891-Mainline/docs @ 5b0a40282f94

Kernel branch: rp4pro-ufs (local only, never pushed) = a513e7f2e + 6f304db82 (core guard) +
30f88ea35 (DT/defconfig). OBS: builds clean (out-ufs/build1.log, Image 46279168 bytes,
embedded DTB has ufshci/ufs_mphy okay, vcc -> ldo_vemc_1). Build output: /Volumes/rp4build/out-ufs.
Patches: kernel/ufs/*.patch. The initramfs step is kernel/ufs/ufs-ro.sh.

## 1. What mainline needs for MT6893 UFS

| Item | Finding | Tag | Source |
|---|---|---|---|
| Host compatible | stock: "mediatek,mt8183-ufshci" only. wt mt6893.dtsi: "mediatek,mt6893-ufshci", "mediatek,mt8183-ufshci". The driver matches mt8183 and mt8195 only, so mt8183 binds. | OBS | live.dts:6369-6382; wt mt6893.dtsi:3135-3157; wt drivers/ufs/host/ufs-mediatek.c:51-53 |
| Host block | reg 0x11270000+0x2300, GIC SPI 0x69 level. Same in stock and wt. | OBS | live.dts:6370,6379; mt6893.dtsi:3137-3138 |
| M-PHY | wt has ufs_mphy@11fa0000 "mediatek,mt8183-ufsphy" (phy-mtk-ufs), clocks infra_ao unipro (45) and ufs_bclk (46). Stock has no PHY node; the vendor driver logs "ufs mphy is no dev". | OBS | mt6893.dtsi:3158-3165; drivers/phy/mediatek/phy-mtk-ufs.c:205; dmesg:3100 |
| Clocks | wt host: infra_ao 57 (infra_ao_ufs) + topckgen 134 (ufs_sel). Stock: infracfg 0x39/0x2d/0x2e/0x3a = ufs/unipro/mp/crypto. 0x39=57, 0x2d=45, 0x2e=46 are the same gates in the wt clock binding. | DER | live.dts:6375-6377; include/dt-bindings/clock/mediatek,mt6893-clk.h:145,232-244; clk-mt6893-infra_ao.c:132-144 |
| freq-table-hz | all zero: the driver never changes the clock rate | OBS (code) | mt6893.dtsi:3141 |
| Resets | hci/unipro/crypto/mphy = infracfg RST1 bit 15, RST2 bit 7, RST3 bit 21, RST2 bit 9. The first three match the stock ti,syscon-reset bits (0x130/0x140/0x150). The wt mphy_rst has no stock counterpart. | DER | clk-mt6893-infra_ao.c:169-181; reset.h:15-18; live.dts:1299-1300 |
| vcc | stock vcc-supply = MT6359 VEMC LDO (2.5-3.3 V) | OBS | live.dts:6378 -> 598-604 |
| vccq / vccq2 | not in the stock DT; the vendor driver logs "Unable to find vccq-supply / vccq2-supply ... assuming enabled" | OBS | dmesg:3096-3098 |
| VUFS LDO (1.7-1.9 V) | exists on the MT6359; stock tries to switch it off as unused and the vendor regulator driver refuses ("VUFS should not be disable") | OBS | live.dts:697-703; dmesg:13308 |
| VUFS role | it is the UFS 1.8 V rail (VCCQ2 class) | INF | name, range |
| ext_buck_vufs12 | 0.3-1.3 V buck on i2c6 @0x56, always-on: the UFS 1.2 V rail (VCCQ) | OBS node / INF role | live.dts:7245-7254 |
| PMIC variant | MT6359P (HWCID 0x5930). Mainline mt6359-regulator then takes the P table, which names VEMC "ldo_vemc_1". The wt dtsi has only "ldo_vemc", which never binds on this PMIC. | OBS + OBS (code) | dmesg:1406; mt6359-regulator.c:1051, 886; include/linux/mfd/mt6359p/registers.h:9 |
| Reference clock | not described. With no ref_clk clock and no ref-clk-freq property, dev_ref_clk_freq stays INVAL and the core never writes bRefClkFreq. The vendor host code handles the refclk request on its own. | OBS (code) | ufshcd.c ufshcd_set_dev_ref_clk / probe_hba ("dev_ref_clk_freq != REF_CLK_FREQ_INVAL") |
| Crypto | disabled (section 2) | - | - |
| Topology | LUN 0 and LUN 1 = 1024 x 4096-byte blocks (sda/sdb, boot LUs, preloader). LUN 2 = 31240192 x 4096-byte blocks = 127959826432 bytes (sdc, GPT, 60 partitions). Link HS-G4, 2 lanes, rate B. Write cache on sdc enabled. | OBS | dmesg:3397,3405,3412,3416,3184; parts |
| Note on "LU0" | mtkclient calls the user area LU0 (FINDINGS D11). In SCSI numbering the user area is LUN 2. | DER | D11 size 0x1dcb000000 = sdc size |
| Defconfig | SCSI_UFSHCD, SCSI_UFSHCD_PLATFORM, SCSI_UFS_MEDIATEK, PHY_MTK_UFS, BLK_DEV_SD, EFI_PARTITION are already y in rp4pro_defconfig. RPMB, CHR_DEV_SG, SCSI_UFS_HWMON are off. | OBS | out-ufs/.config |
| chopin (MT6891 fork) | UFS works there: Debian lives on userdata /dev/sdc75. The 7.3 table lists "UFS/USB OK". chopin's host node is the same dtsi node, with vcc = a fixed 3.0 V always-on dummy regulator (ufs_fixed_vcc). | OBS | M6891-docs chopin/linux/09-rootfs.md:3, 01-boot.md:13, 7.3-MIGRATION.md:94; wt mt6893-xiaomi-chopin.dts:2289-2297 |
| Vendor SIP calls | ufs-mediatek makes ATF SMC calls (device reset, ref clk, mphy backup). They work on chopin, which has the same SoC and a vendor ATF of the same line, so they should work on the RP4. | INF | ufs-mediatek.c; chopin result above |

## 2. Safety design

Principle: the kernel never writes to UFS on its own, and a userspace mistake cannot either. The
guard sits at the UFS host, below every block, SCSI, bsg and SG_IO path.

### 2.1 Kernel write guard (ufshcd core patch, default ON, read-only parameters)

ufshcd_core.wp_guard=1 (default):
- SCSI: allowlist only. TEST UNIT READY, REQUEST SENSE, INQUIRY, MODE SENSE(6/10), READ
  CAPACITY(10/16) and SERVICE ACTION IN(16), READ(6/10/12/16), READ BUFFER, REPORT LUNS,
  SECURITY PROTOCOL IN, MAINTENANCE IN, SYNCHRONIZE CACHE (flushes, adds no data), START STOP
  UNIT (needed for a clean shutdown).
  Everything else completes with CHECK CONDITION / DATA PROTECT / 27h ("write protected")
  without reaching the controller: UNMAP, WRITE SAME, FORMAT UNIT, WRITE BUFFER (firmware
  update), SECURITY PROTOCOL OUT (RPMB writes), MODE SELECT, and others.
  It is rate-limited and logged as "write guard: refused opcode 0x.. to LUN n".
- WRITE(10)/WRITE(16) pass only if all of these hold:
  - the LUN equals ufshcd_core.wp_lun (default -1 = none);
  - the whole range lies in [wp_first_lba, wp_last_lba] (in LU logical blocks of 4096 bytes,
    i.e. GPT LBAs);
  - the LU's unit descriptor was read and shows bLUEnable != 0 and bBootLunID == 0.
  A boot LU can never be made writable this way. Stage 1 sets no window, so no write passes.
- Query requests (device management): reads pass. Of the writes, only three pass, because the
  core needs them to bring the device up: set fDeviceInit, set/clear fBackgroundOpsEn,
  write wExceptionEventControl. Descriptor writes and every other attribute or flag write
  return -EPERM. That covers the configuration descriptor, bBootLunEn, bRefClkFreq,
  bConfigDescrLock, fPermanentWPEn, purge, WriteBooster, bActiveICCLevel, RTT and timestamp.
  Logged as "write guard: refused query opcode .. idn ..".
- Raw UPIU (ufs-bsg) and advanced RPMB: only NOP and read queries pass. CONFIG_SCSI_UFS_BSG
  is also off, so neither path is reachable now.
- The parameters are 0444. Only the kernel command line can change them, and that is
  CONFIG_CMDLINE (CMDLINE_FORCE=y). So a change needs a new kernel build.

Why fBackgroundOpsEn and wExceptionEventControl pass: INF, both are volatile (reset at power-on,
JEDEC UFS attribute/flag tables, not re-checked here). The core writes them during probe or on
an urgent-BKOPS event. Refusing them would only add error paths. Both change device
housekeeping, not stored data.

### 2.2 Power: no power-mode experiments (ufshcd_core.conservative_pm=1, default)

Right after the vendor init, the core masks these: clock gating, hibern8-with-gating, clock
scaling, auto-BKOPS-on-suspend, runtime autosuspend, WriteBooster (+with scaling), inline crypto,
aggressive power collapse, deep sleep, temperature notification. It also sets
UFSHCD_QUIRK_BROKEN_AUTO_HIBERN8 with ahit = 0.

The DT also sets mediatek,ufs-disable-ah8. The vendor code then writes 0 to the AHIT register
and clears the auto-hibern8 capability before the link starts.

Effect (OBS from code): one link start-up, one power-mode change to the negotiated maximum
(stock reaches HS-G4 x2 rate B, dmesg:3184), and then no gear or hibern8 changes until shutdown.

Without RPM_AUTOSUSPEND, ufshcd_sdev_configure leaves sdev->rpm_autosuspend = 0. scsi_sysfs
then calls pm_runtime_forbid on every LU and WLUN (scsi_sysfs.c:1418-1419), so the host never
runtime-suspends (DER). Stage 1 verifies this.

Rails: VEMC (vcc) and VUFS are regulator-always-on in the DT, and mediatek,ufs-broken-vcc keeps
vcc on in the driver. No vccq/vccq2 is described, so the vendor vccqx code
(ufs_mtk_vreg_fix_vccqx, which switches one of them off on UFS 3.x) has nothing to touch. The
regulator nodes have min != max, so no voltage is written. If LK left a rail on, the always-on
flag writes nothing (INF: regulator core only enables a rail found off). regulator_ignore_unused
stays on the cmdline.

### 2.3 Block layer (initramfs, kernel/ufs/ufs-ro.sh)

blockdev --setro on every sd disk and partition: a sweep at once, then every 0.2 s for 30 s,
because the UFS scan runs after /init starts. The kernel guard is the real fence. This step
makes a mistake fail with EROFS at open/mount instead of I/O errors. It needs no udev. It is
meant to be sourced from /init. /init belongs to the rp4pro-boot work, so the main session must
add it there.

### 2.4 What is NOT done by default

Nothing mounts any UFS partition. No swap. MD/DM are modules and not loaded. CHR_DEV_SG is
off. BLK_DEV_BSG is on, but SG_IO still ends at the host guard.

After switch_root to the netroot Debian, the block-layer ro flags persist; they are kernel
state. udev only reads the disks (blkid, by-partlabel links). INF:
systemd-gpt-auto-generator acts only on the disk behind /, which is not UFS on netroot. The
host guard holds in any case.

## 3. Branch rp4pro-ufs (in wt)

- drivers/ufs/core/ufshcd.c, include/ufs/ufshcd.h: the write guard and conservative_pm
  (section 2), plus one log line per LU: "LU n: enable e boot_lun_id b write_protect w". Stage 1
  maps LUNs from this line.
- arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro.dts:
  - ufshci okay, vcc-supply = new node ldo_vemc_1 (VEMC on MT6359P, 2.5-3.3 V, always-on);
  - VUFS always-on;
  - mediatek,ufs-disable-ah8;
  - vendor-only properties dropped (rpm-*, spm-level, auto-hibern8-timer, vcc-fixed-regulator);
  - ufs_mphy okay. The PHY "disabled" line was removed from -disabled.dtsi.
- rp4pro_defconfig: SCSI_UFS_BSG off, SCSI_UFS_CRYPTO off. Everything else needed was already
  on.
- CONFIG_CMDLINE is unchanged. The guard defaults need no cmdline. The rp4pro= marker is still
  that of rp4pro-boot.

## 4. Stage 1: probe, read GPT, compare hashes (read-only)

Delivery: the same way as runs 2-7. With the owner's go-ahead, run `fastboot flash boot_a
<image>` and reboot. `fastboot boot` does not work with this LK (OBS LOG.md:71). Build the image
with the first-boot packing tool, using the Image from /Volumes/rp4build/out-ufs. That LK write
to boot_a is the only write in stage 1, and Linux makes none. Restore as in LOG.md:72.
Wanted: the netroot Debian of run 7 still works with this kernel, so the tests can run there or
in the initramfs shell.

Pass criteria, in order. Stop at the first failure and pull dmesg/ramoops.

1. Probe:
   `dmesg | grep -iE 'ufs|scsi|sd[a-z]|write guard'`
   - expect: "write guard on (lun -1 lba 0..0), conservative pm on, caps 0x..";
   - expect: no "refused" line during probe, except a possible bActiveICCLevel query refusal
     (attr idn 0x03). The core logs it and continues (INF);
   - expect: three Direct-Access SKhynix LUs and "LU n: ... boot_lun_id b" lines. Write down
     which LUN has boot_lun_id != 0;
   - expect: power mode lines.
   If probe defers, check `cat /sys/kernel/debug/devices_deferred` (likely causes: the vemc
   regulator, the PHY or a clock).
2. Rails and PM, read-only:
   - `cat /sys/kernel/debug/regulator/regulator_summary | grep -iE 'vemc|vufs'` (record the
     VEMC voltage LK left; UNK today);
   - `cat /sys/devices/platform/11270000.ufshci/power/runtime_status` = active;
   - `cat /sys/devices/platform/11270000.ufshci/auto_hibern8` = 0;
   - `cat /sys/devices/platform/11270000.ufshci/device_descriptor/specification_version`
     (expect 0x0310, INF).
3. Read-only flags:
   `for d in /sys/block/sd*; do echo $d $(cat $d/ro); done` = 1 everywhere (after
   ufs-ro.sh). `cat /sys/block/sd*/size`: LU sizes 8192, 8192, 249921536 (512-byte units, DER
   from the 4096-byte counts).
4. GPT: `ls /sys/block/sdX/` shows ~60 partitions on the main LU. Map labels with
   `grep -H PARTNAME /sys/class/block/sdX*/uevent`. Record the start/size of userdata
   (`/sys/class/block/<part>/start`, `size`, both in 512-byte units; divide by 8 for 4096-byte
   LBAs). The expected size is 29304824 4096-byte blocks (DER: parts 120032559104 / 4096).
   Record whether the main LU is still named sdc. Without UFS the microSD may change the names;
   the label is what counts.
5. Hash compare (reads only; busybox sha256sum). `p() { grep -l "PARTNAME=$1$"
   /sys/class/block/*/uevent | cut -d/ -f5; }` then `sha256sum /dev/$(p boot_b)` and so on.
   Expected (dumps/fw167-adb/sha256-local.txt = sha256-device.txt):

   | partition | sha256 |
   |---|---|
   | boot_b | d037b665fb38932f56e18f62d50d2659f0869fdd5c9d226b78e4efe313d867f8 |
   | dtbo_a | 61bbda18e44be426f016abf9c7282f6c5055075823be72eca2db6eec845198e1 |
   | lk_a | d64e7ffd6e69ed0ad66c2aea567187aa807b90b2552d18a6cd60ce794b3085e3 |
   | vbmeta_a | 0113155a9b0b2e0d752dfb6bac729d5d9e7a8b2001ca8ab4d71b3e7f31c1f027 |
   | boot LU, sda in stock order (whole 4 MiB) | 3ab1f2a252069e6f358b12d8b93dbfeba4587620125a89bdee5f62af43dbff4a |
   | boot LU, sdb in stock order (whole 4 MiB) | 0915203ca06d091eb910d2bb33ea21f2cd706a8760e6505452fedb873ae47088 |

   boot_a is not used: it is the Magisk-patched one. The whole-LU reads of the boot LUs are
   reads only, and the guard still refuses any write to them.
6. Negative test of the guard (owner go-ahead: it is a write attempt, though fenced). Only if
   step 1 showed "write guard on". It rewrites one block with its own content, so even a broken
   guard would change nothing:
   `B=/dev/$(p boot_b); dd if=$B of=/tmp/blk bs=4096 count=1; blockdev --setrw $B;`
   `dd if=/tmp/blk of=$B bs=4096 count=1 conv=notrunc,fsync; blockdev --setro $B`
   Expect: the second dd fails with EIO, and dmesg shows "write guard: refused opcode 0x2a to
   LUN <main>". The block layer ro flag on the disk must be cleared for this as well, if the
   disk itself is ro (`blockdev --setrw` on the disk, then back to ro).
   Then re-hash boot_b: it must still be d037b665... (table above). Do not test with blkdiscard
   or a zero write.
7. Reboot to fastboot and boot stock as usual. The shutdown sends SYNCHRONIZE CACHE and
   START STOP UNIT (allowed), just as Android does.

## 5. Stage 2 (later): Debian on userdata

1. From the Mac, with the owner's go-ahead (device write, wipes Android data):
   `fastboot flash userdata rootfs-ext4.simg` (research/rootfs.md), or `fastboot format:ext4
   userdata`. Linux never formats. UNK: whether this LK accepts the ext4 sparse image (INF yes,
   rootfs.md:106).
2. Kernel build with the window on CONFIG_CMDLINE: `ufshcd_core.wp_lun=<main LUN from stage 1>
   ufshcd_core.wp_first_lba=<userdata start/8> ufshcd_core.wp_last_lba=<start/8 + size/8 - 1>`.
   Every write outside userdata on the main LU, and any write to a boot LU, is still refused.
3. initramfs: `UFS_RW_PARTLABEL=userdata` before sourcing ufs-ro.sh. This keeps the main disk
   rw at disk level and only userdata rw at partition level. Then mount by label only:
   `mount -t ext4 -o rw,nodiscard /dev/$(p userdata) /newroot` (busybox has no PARTLABEL=; use
   the uevent lookup).
   UNMAP stays refused (no fstrim, no discard mount option) until the guard learns to check
   UNMAP ranges.
4. Before mount, check the found partition: its start/size equal the stage-1 numbers, and
   the size is 29304824 4096-byte blocks. Otherwise do not mount.
5. Only after a few clean boots: decide whether to lift conservative_pm (runtime PM,
   auto-hibern8, WriteBooster), one feature at a time.

## 6. Open items

- UNK: VEMC output voltage left by LK (stage 1 step 2). The DT does not set one.
- UNK: whether the ATF on the RP4 answers every SIP call ufs-mediatek makes (mphy backup and
  restore with mphy_rst present; INF yes, as on chopin). If probe fails here, drop mphy_rst
  from reset-names. The stock DT has no mphy reset.
- UNK: spec version (expect UFS 3.1); the stock log only shows the vendor TurboWrite/HPB
  extensions.
- INF: the bActiveICCLevel write is refused, and the core treats that as non-fatal (the
  ufshcd_set_active_icc_lvl return is void). Check in stage 1.
- The patch is not for upstream. It is a bring-up fence for this device only.

## 7. Image 18u (2026-12-03): the read-only bring-up ported to image 18, locked

Image 13u was never run, and it lacks everything since image 13 (watchdog, pstore at
0x200000000, init v4). Image 18u = image 18 + the 13u UFS commits + a lock commit. UFS stays a
set of modules that nothing loads; image 18 behavior is unchanged until `rp4-ufs-ro` runs.

Kernel branch rp4pro-ufs20 (worktree /Volumes/rp4build/wt-ufs20, local only, origin PUBLIC:
never push) on rp4pro-boot18 8730b00ab. Patches: kernel/rp4pro-boot/patches-run18u/0001-0005.

| commit | what |
|---|---|
| 26676b403 | 13u 7c21cab34: write guard + conservative PM + "LU n" log line |
| 8cda09ba4 | 13u 65c877f2b: DT ufshci/ufs_mphy okay, VEMC (ldo_vemc_1) + VUFS always-on, ah8 off; BSG/crypto off |
| 04868df33 | 13u 46ceccf9b: rp4pro_ufs_mod.config (superseded by 2baa8f4cd) |
| f728fd1c6 | new: SCSI_UFS_RP4PRO_RO_LOCK (see 7.1) |
| 2baa8f4cd | new: fragment for 18u: UFS =m, RO_LOCK=y, BSG/crypto/hwmon/fault-injection/RPMB/sg off, image 18 cmdline + `rp4pro=firstboot18u modprobe.blacklist=ufs_mediatek,phy_mtk_ufs,ufshcd_pltfrm,ufshcd_core` |

### 7.1 Write-path review of the 13u patches, and what 18u changes

Sources: wt-ufs20 drivers/ufs/core/ufshcd.c, ufs-sysfs.c, ufs-txeq.c, ufs-rpmb.c,
drivers/ufs/host/ufs-mediatek.c, drivers/scsi/sd.c, block/. All OBS (code) unless tagged.

| path | 13u | 18u |
|---|---|---|
| Guard parameters | 0444 module params. As a module, `insmod ufshcd-core wp_guard=0` or a cmdline `ufshcd_core.wp_lun=...` would have opened it | RO_LOCK forces wp_guard=1, conservative_pm=1, wp_lun=-1, window 0..0 in module init, logs "rp4pro ro lock: write guard locked on" (and a warning if anything tried to set them). No write window can exist in this build |
| SCSI data writes (WRITE 6/10/12/16, WRITE SAME, WRITE AND VERIFY), UNMAP, FORMAT UNIT, WRITE BUFFER (firmware), SECURITY PROTOCOL OUT (RPMB, OPAL), MODE SELECT, vendor opcodes | refused at queuecommand, DATA PROTECT/27h, never reach the controller | same, on every LUN incl. the boot LUs and W-LUNs |
| SYNCHRONIZE CACHE | allowed (13u: "adds no data") | refused (10 and 16) except on the window LU, i.e. refused everywhere. sd never sends one anyway (next row) |
| Block layer | userspace sweep only (ufs-ro.sh `blockdev --setro`) | the host sets the WP bit in every MODE SENSE header of an LU without a window (after DMA unmap, on the returned data). sd_read_write_protect_flag then calls set_disk_ro() ("Write Protect is on"), sd_open refuses write opens with EROFS (sd.c:1645), and sd clears WCE on WP disks (sd.c:3243): no cache flush at all. A disk-level ro flag cannot be cleared by BLKROSET (`blockdev --setrw`). The ufs-ro.sh sweep stays as a third layer |
| Note | | bio_check_ro() only warns on a write bio to a ro bdev; it does not fail it. So the host guard remains the real fence for kernel-internal writers; ro at disk level stops userspace at open() |
| Query writes | allowed: SET fDeviceInit, SET/CLEAR fBackgroundOpsEn, WRITE wExceptionEventControl (all volatile per JEDEC, INF). Everything else -EPERM | unchanged. Every query sender (ufshcd_query_flag/attr/attr_qword/descriptor, sysfs, debugfs, txeq, HID defrag) goes through ufshcd_exec_dev_cmd, where the check sits |
| Writes refused at probe (expected log) | | `refused query opcode 0x04 idn 0x03` (bActiveICCLevel, up to 3 retries, non-fatal); maybe `opcode 0x04 idn 0x0c` (bMaxNumOfRTT, only if the device cap differs from the host's). bRefClkFreq is never attempted (no ref clock in DT). Timestamp/RTC/TX-EQ are UFS 4.0+ only (spec 3.1 here, INF) |
| WriteBooster, clock gating/scaling, auto-BKOPS-on-suspend, runtime autosuspend, auto-hibern8, crypto, deep sleep, temp notif | caps masked by conservative_pm | same (forced) |
| Raw UPIU (ufs-bsg), advanced RPMB | guarded; BSG off | same; RPMB subsystem (ufs-rpmb.c) off, and it would need SECURITY PROTOCOL OUT anyway |
| sg / SG_IO | CHR_DEV_SG off; SG_IO on /dev/sdX and /dev/bsg still ends at the host guard | same |
| DME peer sets (PA_TACTIVATE quirk, ufs-mediatek PA_ minimums, ufs-txeq) | not guarded | not guarded: UniPro link attributes, volatile (reset at power cycle, INF); they change no stored data |
| START STOP UNIT | allowed | allowed: power condition only; the core uses it at shutdown (powerdown via the device W-LUN), as Android does |
| System suspend | would run the untested UFS low-power path (SSU sleep, hibern8, vendor rail and M-PHY code) | refused with -EBUSY ("rp4pro ro lock: refusing system suspend while UFS is bound") while the host is bound. `rp4-ufs-ro off` first if a sleep test is wanted |
| Autoload | modules in /lib/modules (OF modalias) + cmdline blacklist for 2 of them | the four UFS modules live in /lib/ufs-ro in the initramfs, outside /lib/modules: no modules.alias entry exists anywhere. netroot copies only /lib/modules, so Debian never has them. Blacklist kept for all four as a backstop |
| Partition tables, fsck, automount, TRIM | | the kernel only reads GPT. Nothing mounts or fscks UFS: Debian cannot see it (no modules), busybox /init does not touch sd*. BLKDISCARD needs a write open (EROFS). UNMAP refused at the host |
| Boot LUs (LUN 0/1, preloader) | refused like everything else; the stage 2 window can never name a boot LU (bBootLunID check) | same; in 18u no window exists at all |
| Rails | VEMC/VUFS always-on (DT, built-in regulator, applies at boot) | same. INF: both are on when the kernel starts (LK loaded the boot image from UFS; stock refuses to switch VUFS off), so always-on writes nothing. This is the only UFS-related change that is active without loading a module |

### 7.2 Image

/Volumes/rp4build/out-rp4pro/boot-rp4pro-18u.img, 26480640 bytes (12930 x 2048),
sha256 916a56db01fd7d0f0b017e789d09eefb1c7a2b9ca05a137e8e70b4860c676b72, rel 7.3.4-rp4pro-g2baa8f4cdf7f.
Checks (OBS): compare_hdr vs dumps/fw167/boot_a.bin: only kernel_size, ramdisk_size, id differ, dtb section
IDENTICAL, gzip FLG 0x00; config vs obj-18: only UFS lines, cmdline, and QCOM_INLINE_CRYPTO_ENGINE (follows
UFS crypto off); depmod -e clean for the 28 /lib/modules modules and for the 4 UFS modules on top; all 32
vermagic g2baa8f4cdf7f; embedded cpio = initramfs-18u.cpio; initramfs-18u vs initramfs-18: every non-module
entry byte-identical, same 28 module names, only additions are /lib/ufs-ro/* and the two scripts (= repo
kernel/ufs); embedded DTB: ufshci okay + ufs-disable-ah8 + vendor rpm/spm/ah8 props gone, ufs_mphy okay,
vemc (ldo_vemc_1) and vufs always-on, rp4pro-ramoops@200000000 present; vmlinux cmdline carries
firstboot18u + the 4-module blacklist. Build: `orb -m debian bash -c
/Volumes/rp4build/out-rp4pro/build18u.sh` (fresh obj-ufs20), pack: `cd /Volumes/rp4build/out-rp4pro && orb -m
debian bash -c './pack16.sh 18u obj-ufs20 initramfs-18u.cpio'`. Copies: kernel/rp4pro-boot/build18u.sh,
kernel/ufs/rp4-ufs-ro.

initramfs = image 18's (same /init v4, usbnet, rp4-pstore-check, firmware, same module set rebuilt for this
release) + /lib/ufs-ro/{order, ufshcd-core.ko, ufshcd-pltfrm.ko, phy-mtk-ufs.ko, ufs-mediatek.ko} +
/bin/ufs-ro.sh + /bin/rp4-ufs-ro.

`rp4-ufs-ro` (busybox stage): insmod ufshcd-core, ufshcd-pltfrm, phy-mtk-ufs; checks the lock parameters
(else unloads and stops before the host module); starts the ufs-ro.sh sweep; insmod ufs-mediatek; waits for
sd*, prints each disk with H:C:T:L, ro, size and a warning if any disk is not ro. Subcommands: `status`,
`parts` (dev, GPT label, start, size, ro), `dev <label>` (one /dev path or failure), `off` (rmmod in reverse).

### 7.3 Device test plan, stage 1 (read-only). Owner go-ahead needed for the flash

The only device write is `fastboot flash boot_a boot-rp4pro-18u.img` (or mtkclient as in STATUS). Image 18u
without `rp4-ufs-ro` = image 18, so it can stay as the daily image. Work in the busybox shell (ACM); do
not netroot before step 5. Stop at the first failure, save dmesg (`dmesg > /tmp/u.txt`, copy over ACM),
and run `rp4-ufs-ro off` or reboot. Fallback 18.

0. Baseline: `grep -o 'firstboot18u.*ufshcd_core' /proc/cmdline`; `ls /sys/module | grep -i ufs` (empty);
   `ls /sys/block` (no sd*); `cat /lib/ufs-ro/order`.
1. Load: `rp4-ufs-ro`. Expect:
   - "rp4pro ro lock: write guard locked on, no write window"; "lock OK";
   - "write guard on LOCKED (lun -1 lba 0..0), conservative pm on";
   - only the expected query refusals (7.1), NO "refused opcode" (SCSI) line at all;
   - three SKhynix Direct-Access LUs, "LU n: enable e boot_lun_id b write_protect w" lines (record which
     LUNs have boot_lun_id != 0: INF LUN 0/1), power mode HS-G4 x2;
   - every sd disk: "Write Protect is on", "Write cache: disabled";
   - no disk printed with "WARNING: not read-only".
   If probe defers/fails: `cat /sys/kernel/debug/devices_deferred`, dmesg, `rp4-ufs-ro off`.
2. Read-only at every layer:
   - `rp4-ufs-ro status`: wp_guard=Y conservative_pm=Y wp_lun=-1 window=0..0, "lock: OK";
   - `cat /sys/block/sd*/ro` all 1; `rp4-ufs-ro parts | grep -v 'ro=1'` empty; `blockdev --getro /dev/sdX` 1;
   - `cat /sys/block/sd*/queue/write_cache` = "write through";
   - host PM: `cat /sys/bus/platform/devices/11270000.ufshci/power/runtime_status` active,
     `.../auto_hibern8` 0, `.../device_descriptor/specification_version` (expect 0x0310);
   - rails: `grep -iE 'vemc|vufs' /sys/kernel/debug/regulator/regulator_summary` (record VEMC voltage);
   - open-for-write refusal (sends nothing to the device; owner OK first): `sh -c ': 1<>/dev/sdX'` on each
     disk must fail ("Read-only file system"); dmesg must not gain a "refused" line.
3. GPT read: `rp4-ufs-ro parts`. Expect on the main LU 60 partitions with the labels and sizes of
   dumps/fw167-adb/partitions.txt (sdc1 misc ... sdc58 userdata, sdc59 mrdump, sdc60 flashinfo; size column
   there is bytes, here 512-byte sectors). Checks: boot_a size 131072, userdata size 234438592. The boot LUs
   have size 8192 and no partitions. Record the main LU's name, LUN, and userdata start (stage 2 needs it).
4. Read-only checksums (`d() { rp4-ufs-ro dev $1; }`):
   - boot_a = the flashed 18u: `dd if=$(d boot_a) bs=2048 count=<img bytes/2048> 2>/dev/null | sha256sum`
     must equal the 18u image sha256 (count=12930; must give 916a56db...; the partition is 64 MiB, only the image's length is compared);
   - whole partitions vs dumps/fw167-adb/sha256-device.txt: `sha256sum $(d boot_b) $(d dtbo_a) $(d lk_a)
     $(d lk_b) $(d vbmeta_a) $(d tee_a) $(d scp_a) $(d sspm_a) $(d gz_a)`:

     | partition | sha256 |
     |---|---|
     | boot_b | d037b665fb38932f56e18f62d50d2659f0869fdd5c9d226b78e4efe313d867f8 |
     | dtbo_a | 61bbda18e44be426f016abf9c7282f6c5055075823be72eca2db6eec845198e1 |
     | lk_a | d64e7ffd6e69ed0ad66c2aea567187aa807b90b2552d18a6cd60ce794b3085e3 |
     | lk_b | fc901039c9047a59c0450d997ed1a6d2e984d2ac6dd272387a745cae0a9da124 |
     | vbmeta_a | 0113155a9b0b2e0d752dfb6bac729d5d9e7a8b2001ca8ab4d71b3e7f31c1f027 |
     | tee_a | d37800643cbed5f20ea419e83a17c809973df88c5829d83d5d5e460a80c5b466 |
     | scp_a | 0e332848feaaa55097e39932aa75b6abbf9f6d49d0e91bd0fb68c9db33b44027 |
     | sspm_a | 720d041c34ccf5f586d0f03c0ab92103eaa5b17cc1117eb447966b4c789a698d |
     | gz_a | ce4d8ac0107f42652434dbd3888edf8dfc9e9900d3f31e23ace4b9c5163b25c8 |
     | boot LU (stock sda, whole 4 MiB) | 3ab1f2a252069e6f358b12d8b93dbfeba4587620125a89bdee5f62af43dbff4a |
     | boot LU (stock sdb, whole 4 MiB) | 0915203ca06d091eb910d2bb33ea21f2cd706a8760e6505452fedb873ae47088 |

     Boot LUs: `sha256sum /dev/sdX` for the two 8192-sector disks; match either value (Linux names may
     differ). Do not compare partitions written since the dumps (boot_a, expdb, nvdata, metadata, misc,
     para, seccfg, frp, userdata, ...).
   - read stability: `time dd if=$(d super) of=/dev/null bs=1M count=1024` (1 GiB, record MB/s), then
     re-hash lk_a: same value.
   - afterwards `dmesg | grep -c 'refused opcode'` = 0 (nothing tried to write).
5. Optional: netroot into Debian with UFS still bound (Debian has no UFS modules or helpers; the ro flags
   are kernel state). Check `lsblk -o NAME,RO,SIZE,PARTLABEL` (all RO 1) and that nothing mounted sd*
   (`grep sd /proc/mounts` empty; udisks2 is not in v9, INF). Do NOT try a suspend: it is refused by design.
6. `rp4-ufs-ro off` (exercises the remove path; record whether it returns cleanly), then reboot to fastboot
   as usual. Shutdown/reboot with UFS bound sends START STOP UNIT (allowed) and no cache flush.

Pass = 1-4 as expected. Then stage 1 is done on today's base, and the numbers for stage 2 are known.

### 7.4 Toward a permanent rootfs (plan only, nothing built)

Owner decision (LOG.md:86): userdata may be wiped for Debian as long as Android stays recoverable. userdata
(sdc58, ~111.8 GiB) is the only large spare area: everything else is small (mrdump/flashinfo 16 MiB, otp 48
MiB, the slot-b firmware partitions) or holds Android/boot (super 6 GiB, slots). No GPT change is needed or
wanted; the boot LUs and every other partition stay untouched.

1. Preconditions: stage 1 PASS on two boots; recorded main LUN, userdata start/size (4096-byte LBAs = 512-byte
   values / 8), whether the LU write_protect fields are 0.
2. Filesystem from the Mac, not from Linux (owner go-ahead; wipes Android data): `fastboot erase userdata`
   then `fastboot flash userdata rootfs-ext4.simg` (sparse ext4 built in the VM from the v9+ squashfs;
   research/rootfs.md). INF: Android afterwards needs a factory reset (metadata keys vs a foreign userdata).
3. Kernel "18w" (later image number): keep the lock, but compile the window in (new Kconfig
   SCSI_UFS_RP4PRO_WINDOW_LUN/FIRST/LAST, not cmdline or insmod options), so only userdata on the main LU can
   take WRITE(10/16) and SYNCHRONIZE CACHE; every other LU keeps WP in MODE SENSE. Since WP is per LU, the
   main LU becomes rw at disk level: ufs-ro.sh with UFS_RW_PARTLABEL=userdata sets every other partition ro,
   and the host guard still refuses writes outside the window. UNMAP stays refused (no discard, no fstrim)
   until the guard checks UNMAP ranges. System suspend stays refused until the UFS sleep path is tested on
   its own.
4. initramfs: `rp4-ufs-ro` + check that userdata's start/size equal the stage-1 numbers (else no mount,
   fall back to netroot), `e2fsck -n` (read-only check) and refuse to mount if dirty, then
   `mount -t ext4 -o rw,nodiscard,errors=remount-ro`, switch_root. Netroot remains the fallback (SD flag).
5. After clean boots: journal replay/`e2fsck -p` by policy, then one PM feature at a time (runtime PM,
   auto-hibern8, WriteBooster) with the guard still on.
6. Android recovery path stays: boot_b untouched stock, boot_a restore = dumps/fw167/magisk_patched image,
   `fastboot -w` to reformat userdata for Android.
