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
