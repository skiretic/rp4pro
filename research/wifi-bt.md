# Wi-Fi / Bluetooth on the RP4 Pro under mainline (MT6891-Mainline 7.3.4 fork)

Date: 2026-12-02. Tags: OBS = seen in a file/log, DER = derived from OBS, INF = inference,
UNK = unknown. No device commands were run for this.

Sources:
- S1 device-snapshot/dmesg.txt (stock 4.19.191, fw 1.0.0.167), proc_modules.txt, regulators.txt, live.dts
- S2 dumps/fw167-adb/super.img -> vendor_a (LP extent: sector 6643712, 3783960 sectors, ext4),
  carved and listed with 7z (scratchpad only, not in git)
- S3 dumps/fw167-adb/nvdata.img (ext4)
- S4 kernel tree /Volumes/rp4build/mt6891-linux branch rp4pro-boot (a090e0c44):
  drivers/misc/mediatek/connectivity/{Kconfig,Makefile,conninfra,wlan_drv_gen4m,bt/mt66xx},
  drivers/misc/mediatek/btif, arch/arm64/configs/{chopin,rp4pro}_defconfig, mt6893.dtsi
- S5 MT6891-Mainline/docs @5b0a40282f94: chopin/linux/06-wireless.md, archive/WIFI-PORT.md,
  archive/BT-HANDOFF.md, archive/BT-HID.md
- S6 MT6895-Mainline/linux branch 7.3-mt6895-xiaomi-xaga (public): wlan_drv_gen4m
  chips/soc3_0/{soc3_0.c,dbg_soc3_0.c}, include/chips/hal_dmashdl_soc3_0.h
- S7 stock vendor modules (S2): lib/modules/{wlan_drv_gen4m,conninfra,bt_drv_6893}.ko

## 1. What the hardware is

| Item | Finding | Tag / source |
| --- | --- | --- |
| Arch | CONNAC2 "SOC3_0" connsys integrated in MT6893 (consys@18000000 "mediatek,mt6893-consys", wifi@18000000, bt@18000000, fm, gps@18c00000) | OBS S1 live.dts:10281, 4127, 5356 |
| RF | external A-die MT6635 (`A-die chipid detection done, found chipid=[6635]`, `A-die CHIP_ID=0x66358a11`); FM chip mt6635 | OBS S1 dmesg:8922, 9727; build.prop persist.vendor.connsys.fm_chipid=mt6635 |
| Wi-Fi gen | `soc3_0` gen4m chip; Wi-Fi 6 2x2 class (INF from MT6635 = Wi-Fi 6 + BT 5.2 combo) | OBS S1 (soc3_0_* fw names); INF for capabilities |
| Bus | AXI/WFDMA, CSR ioremap 0x700000 @0x18000000, IRQs GIC 0x177/0x17a (wifi), 0x178/0x179 (bt) | OBS S1 dmesg:9693, live.dts |
| BT transport | BTIF@1100c000 (+APDMA 0x11000d80/0x11000e00), BT patch downloaded to EMI | OBS S1 dmesg:2130-2158, 9806-9827 |
| No modem (MT8797-style) | `ECCCI Driver is not supported`, `MCIF is not supported` (no MD shared EMI, no MD coex) | OBS S1 dmesg:8898-8899 |
| FEM | no external FEM context (`connfem ... No ConnFem context`, `Internal load: 0`) | OBS S1 dmesg:8860, 9891 |
| Rails | consys consumes vcn13, vcn18, vcn33_1_bt, vcn33_1_wifi, vcn33_2_wifi (MT6359P); nothing else in the stock DT uses vcn* | OBS S1 dmesg:8902-8906, regulators.txt:11-27; DER (grep of live.dts) |
| Carve-outs (stock, dynamic) | consys 0x450000 @0x8fb00000, wifi 0xf20000 @0xbc000000 | OBS S1 dmesg:9699, 9817; first-boot.md:85 |

## 2. Stock driver stack (4.19.191 vendor)

- OBS (S1 proc_modules, S7): out-of-tree modules conninfra.ko, connfem.ko, wmt_chrdev_wifi.ko,
  wlan_drv_gen4m.ko (`ro.vendor.wlan.gen=gen4m`), bt_drv_6893.ko (`ro.vendor.bt.platform=6893`,
  "MTK BT Driver Version : 7.0.2020121701"), fmradio_drv_connac2x.ko, gps_drv.ko.
  No WMT (the old wmt_drv) for Wi-Fi power: conninfra replaces it on CONNAC2.
- OBS: userspace glue: init.conninfra.rc/conninfra_loader, wlan_assistant pushes NVRAM through
  /dev/wmtWifi (`WIFI_write WR-BUF:NVRAM ... length 6156`), wpa_supplicant + wifi HAL.
- OBS: firmware loaded (dmesg:9806-10627):
  soc3_0_ram_mcu_1a_1_hdr.bin, soc3_0_ram_bt_1a_1_hdr.bin (BT, by bt_drv),
  soc3_0_ram_wmmcu_1a_1_hdr.bin, soc3_0_ram_wifi_1a_1_hdr.bin, soc3_0_patch_wmmcu_1a_1_hdr.bin,
  WIFI_RAM_CODE_soc3_0_1a_1.bin (Wi-Fi). DT `flavor_bin = "a"`.

## 3. Firmware on our vendor partition (fw 1.0.0.167)

OBS (S2, /vendor/firmware):

| File | Size | Version / date |
| --- | --- | --- |
| WIFI_RAM_CODE_soc3_0_1a_1.bin | 958040 | manifest t-neptune-main-soc3_0-2118-PETRUS_P_SOC3_0_E1_ASIC-20230720192901, tailer 20230720193303 |
| soc3_0_patch_wmmcu_1a_1_hdr.bin | 5726 | 20230720193223a, HW/SW 0x8a10 |
| soc3_0_ram_wifi_1a_1_hdr.bin | 296916 | 20230720193223a |
| soc3_0_ram_wmmcu_1a_1_hdr.bin | 49868 | 20230720193208a |
| soc3_0_ram_mcu_1a_1_hdr.bin (= _1_1, same sha256) | 165376 | 230720192901 ALPS |
| soc3_0_ram_mcu_e1_hdr.bin | 165280 | 201222212204 (E1 ECO, unused) |
| soc3_0_ram_bt_1a_1_hdr.bin | 671816 | 20230720193143, PETRUS_P_SOC3_0_E1_ASIC |
| soc3_0_ram_bt_1_1_hdr.bin | 671624 | 20230720193134, PETRUS_SOC3_0_E1_ASIC |
| BT_FW.cfg, WMT_SOC.cfg, conninfra.cfg (`co_clock_flag=1`), fm_cust.cfg, mt6635_fm_v1_{coeff,patch}.bin | small | - |

OBS (S3 nvdata): APCFG/APRDEB/WIFI (6146 B, same size as chopin's), APCFG/APRDEB/BT_Addr (440 B),
WIFI_CUSTOM (6 B). The fork loads these as /lib/firmware/mediatek/mt6893/WIFI and .../BT_Addr
(OBS S4 gl_init.c:2468 CHOPIN_WIFI_NVRAM_FW, btmtk_main.c:4141). BT_Addr must be converted: first
6 bytes are in display order, the driver wants 6 bytes reversed (OBS S5 BT-HANDOFF.md sec. 3).
DER: file names and flavor (`1a_1`, flavor "a") match what the fork requests, so the
vendor partition has a complete, name-compatible set. Nothing needs to be downloaded.

## 4. What the fork has (chopin) and the RP4 delta

- OBS (S4): drivers/misc/mediatek/connectivity is the vendor gen4m + conninfra + connfem + connadp
  stack, imported from MT6895-Mainline (already modernised to 7.2/7.3) with conninfra/platform/mt6893
  byte-identical to chopin's stock 4.14 (S5 WIFI-PORT.md sec. 1-2). It is a built-in (obj-y)
  fullmac cfg80211 driver (Kconfig MTK_COMBO, MTK_COMBO_CHIP_CONSYS_6893, MTK_COMBO_WIFI;
  Makefile: CONNAC2X2_SOC3_0, WLAN_CHIP_ID=6893, HIF axi). Not mt76.
- OBS: power uses `MTK_CONNINFRA_CLOCK_BUFFER_API_AVAILABLE=0` (conninfra/Kbuild:20): the mt6893
  platform code writes SPM directly (0x10006000 POWERON_CONFIG_EN key, 0x10006304 CONN_PWR_CON,
  CONN bits of INFRA_TOPAXI_PROTECTEN via SET/CLR registers, 0x1020e504 GALS). No genpd, no
  scpsys power-controller (mt6893_pos.c:133-460).
- OBS: BT source is in tree (bt/mt66xx with BT_PLATFORM=6893, drivers/misc/mediatek/btif, the
  hci_sync.c READ_SYNC_TRAIN_PARAMS tolerance) but chopin_defconfig leaves MTK_BTIF/BT=y off
  ("BT has no port yet" comment, though S5 BT-HANDOFF.md shows it working on chopin 7.2.8).
- OBS: rp4pro_defconfig turns MTK_COMBO* off; first-boot.md:109-110 gives the reason as the
  blanket "nothing may reprogram or power down LK's display pipe". rp4pro.dts disables &wifi,
  drops the wifi memory-region and omits the consys/wifi pools; consys inherits
  `memory-region = <0xed>` from mt6893.dtsi, a raw chopin phandle that does not exist in the RP4 tree.

### 4.1 Firmware/driver ABI: the RP4 needs the newer soc3_0 chip files (important)

- OBS (S5 WIFI-PORT.md sec. 2): chopin swapped chips/soc3_0/soc3_0.c, dbg_soc3_0.c and
  hal_dmashdl_soc3_0.h back to chopin's 4.14 versions, because MT6895-Mainline carried a newer
  MTK release whose WFDMA TX ring layout (AP DATA1/2, MD DATA1/2 on RING2/4/10/12 instead of
  RING1/2/9/10) and DMASHDL groups (0/2/4 instead of 0/1/2) differ, and chopin's firmware is the old one.
- OBS (S7, decoded from the stock RP4 wlan_drv_gen4m.ko .data): soc3_0_wfmda_host_tx_group
  points AP DATA1/2 at 0x7c025320/0x7c025340 (RING2/RING4) and MD DATA1/2 at 0x7c0253a0/0x7c0253c0
  (RING10/12); rMT6885DmashdlCfg has refill on groups 0/2/4, max 0x15d, queue 0-3 -> group 0,
  queue 4-7 -> group 2. The stock module also has soc3_0EnableTxDataRingPrefetch, which chopin's
  soc3_0.c lacks.
- OBS (S6): MT6895-Mainline 7.3 soc3_0.c/hal_dmashdl_soc3_0.h have exactly those values
  (RING0/2/4, 8/10/12; refill 0/2/4; queue map 0/2) and enable tx_done_0/2/4 interrupts.
- DER: the RP4 firmware (2023-07-20, PETRUS_P) pairs with the newer release, so the RP4 build must
  use the MT6895-Mainline soc3_0 files, not chopin's. With chopin's files the host would program
  and wait on TX rings/interrupts the RP4 firmware does not use (INF: TX stall or DMA errors on
  DATA1/DATA2 and band-1 traffic, not a probe failure).
- Done on branch rp4pro-wifi (sec. 7).

## 5. Mainline mt76 / upstream Bluetooth relevance (precise)

- OBS (S4 drivers/net/wireless/mediatek/mt76, 7.3 tree): SoC (platform) WMAC support exists only
  for router SoCs: mt7603/soc.c "mediatek,mt7628-wmac", mt7615/soc.c "mediatek,mt7622-wmac",
  mt7915/soc.c "mediatek,mt7981-wmac" and "mediatek,mt7986-wmac". mt7921/mt7925 (MT7961 =
  MT7921 chip id; fw mediatek/WIFI_RAM_CODE_MT7961_1.bin) are PCIe/SDIO/USB only (mt792x.h:46-51).
  No mt76 driver binds an MT68xx phone/tablet connsys ("mediatek,wifi" + conninfra + EMI download).
- INF: MT6893 soc3_0 is CONNAC2-generation like MT7921/MT7915, and its firmware family is the
  gen4m one MT7921 firmware also comes from, so an mt76 port is conceivable (mt76_connac2 MCU
  + a new AXI bus glue + conninfra power-on, A-die init and EMI patch download, which mt76 has only
  for mt7986's own topsys/A-die MT7975/7976). It would be a new driver, not a DT/compatible addition.
  UNK: whether anyone works on it; none found in this tree.
- OBS: upstream Bluetooth: btmtkuart binds "mediatek,mt7622-bluetooth" (SoC BT over UART) and
  MT7663U/MT7668U; btusb/btmtksdio cover MT7921/7922/7961. Nothing for BTIF + EMI patch download.
  DER: on this kernel BT means the vendor bt/mt66xx (bt_drv_6893) + btif, as on chopin.

## 6. Staged bring-up plan

Stage W0 (build only, done): `make rp4pro_defconfig rp4pro_wifi.config` on branch rp4pro-wifi (sec. 7).

Stage W1 Wi-Fi (needs a boot test with the owner's go-ahead, RAM boot only):
1. Kernel: MTK_COMBO, MTK_COMBO_CHIP_CONSYS_6893, MTK_COMBO_WIFI, CFG80211/MAC80211/RFKILL built in.
2. DT: consys + wifi okay, consys memory-region -> consys carve-out (0x8fb00000+0x450000, pinned
   to the stock address), wifi memory-region -> shared-dma-pool at 0xbc000000+0xf20000 with an extra
   `size` property (gen4m's axiGetRsvMemSizeRsvedByKernel reads `size`, axi.c:557-575; a reg-only
   node makes the HIF pool size 0). Supplies and pmic phandle already in mt6893.dtsi.
3. Firmware into the initramfs (or rootfs /lib/firmware, but then early enough):
   /lib/firmware/{WIFI_RAM_CODE_soc3_0_1a_1.bin, soc3_0_patch_wmmcu_1a_1_hdr.bin,
   soc3_0_ram_wifi_1a_1_hdr.bin, soc3_0_ram_wmmcu_1a_1_hdr.bin, soc3_0_ram_mcu_1a_1_hdr.bin}
   and /lib/firmware/mediatek/mt6893/WIFI (copy of nvdata APCFG/APRDEB/WIFI). Source: our
   vendor_a/nvdata dumps; blobs stay out of git. OBS (S5 06-wireless.md): conninfra pre-cal waits
   only ~30 s for NVRAM; if it is late the chip can stay wedged (driver loads, no scan).
   The wlan driver itself retries NVRAM every 250 ms for ~120 s (S5 WIFI-PORT.md sec. 4).
4. Leave conninfra.cfg out at first (S5: co_clock_flag/COTMS behaviour without modem unverified;
   UNK for RP4, whose stock kernel does read it).
5. Expected log: `A-die chipid ... [6635]`, `Polling chip id success`, the five fw files ret=0,
   `wlan0`; then `iw dev wlan0 scan`, wpa_supplicant. Disable Wi-Fi power save on chopin-style
   corruption (S5 WIFI-PORT.md sec. 10: wifi.powersave=2).

Stage B1 Bluetooth (after W1 works; shares conninfra):
1. Kernel: MTK_BTIF=y, BT=y (BREDR+LE), BT_HIDP=y, MTK_COMBO_BT=y, UHID=y (BlueZ HID needs uhid,
   S5 BT-HID.md). btif node is already okay in mt6893.dtsi with mainline infracfg_ao clock IDs.
2. Firmware: soc3_0_ram_bt_1a_1_hdr.bin (+ _1_1 backup), soc3_0_ram_mcu_1a_1_hdr.bin,
   BT_FW.cfg copied as bt.cfg, /lib/firmware/mediatek/mt6893/BT_Addr (6 bytes, reversed from nvdata).
3. Expected: `load binary [soc3_0_ram_bt_1a_1_hdr.bin]`, hci0 version 11 manufacturer 70.
Not planned: FM (mt6635 FM, fmradio_drv_connac2x) and GPS (gps_drv): not in the fork's build.

### Risks

- R1 display (INF, low): the power-on path touches SPM (0x10006000 key + CONN_PWR_CON only),
  infra bus protection (SET/CLR registers, CONN bits only) and 0x1020e504; no DISP MTCMOS, no
  scpsys power-controller bind, no mmsys/SMI. The rails are vcn* only (no display consumer, OBS).
  The blanket "COMBO off" in rp4pro_defconfig was a first-boot precaution, not a found conflict.
  Still test W1 on the plain first-boot tree (fb console) before combining with DRM stage B.
- R2 firmware ABI (DER, mitigated): chopin's soc3_0 files do not match the RP4 firmware (sec. 4.1);
  rp4pro-wifi uses the MT6895-Mainline files. If TX still stalls, compare remaining soc3_0 and
  chips/common code against the stock module (S7 keeps symbols).
- R3 carve-outs (INF): pinned to stock addresses; not overlapping any rp4pro static reservation
  (checked against rp4pro.dts). EMI MPU calls compile to nothing without CONFIG_MTK_EMI
  (mt6893_emi.c:90), as on chopin; LK's MPU setup is UNK but chopin works the same way.
- R4 timing: firmware/NVRAM must be in /lib/firmware within ~30 s of boot (initramfs is safest).
- R5 mt6893_pmic.c treats ERR_PTR from devm_regulator_get_optional as valid (S5): all five
  supplies must resolve; they do in mt6893.dtsi (raw phandles 0x11e/0x11f/0x127 are explicit
  in the dtsi, so they survive the RP4 tree).
- R6 consys clock: `clocks = <&scpsys 1>` is not used (COMMON_KERNEL_CLK_SUPPORT=1 on >=5.4,
  clock_mng.h:30, so no devm_clk_get); pm_runtime without a power-domain is a no-op.
- R7 coex/antenna: no FEM, no modem; RP4 stock conninfra.cfg/WMT_SOC.cfg differ from chopin (UNK
  impact). BT A2DP was flaky on chopin (S5 06-wireless.md).

## 7. Branch rp4pro-wifi (built, not booted)

Worktree /Volumes/rp4build/wt-wifi, branch rp4pro-wifi from rp4pro-boot a090e0c44 (local only).
- wlan_drv_gen4m: chips/soc3_0/soc3_0.c, chips/soc3_0/dbg_soc3_0.c,
  include/chips/hal_dmashdl_soc3_0.h replaced with the MT6895-Mainline 7.3 versions (S6).
- arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-wifi.dtsi (carve-outs, consys/wifi okay),
  included at the end of mt6893-retroid-rp4pro.dts (so -drm/-gpu inherit it). Without the
  config fragment only the 20.3 MB of carve-outs change; no driver binds.
- arch/arm64/configs/rp4pro_wifi.config: COMBO + BT fragment.
- Build: `orb -m debian bash /Volumes/rp4build/out-wifi/build.sh`, O=/Volumes/rp4build/out-wifi/obj.
  Result (2026-12-02): BUILD-OK, Image 48572928 B, 0 warnings in build.log; System.map has
  conninfra_core_init, mtk_axi_probe, wlanProbe, btmtk_cif_probe, mtk_btif_probe; both
  mt6893-retroid-rp4pro.dtb and the embedded rp4pro-board.dtb carry the carve-outs, consys/wifi
  memory-region and wifi `size`. Not booted. Copies: kernel/wifi/ in this repo.

## 8. Approach for "nothing at boot" (2026-12-03, wifi15 agent)

Goal: Wi-Fi (then BT) usable on our kernel without connsys being touched at boot unless asked.

(c) Mainline mt76 - NOT viable (assessed first):
- OBS (sec. 5, 7.3 tree): mt76 binds platform WMACs only for router SoCs (mt7628, mt7622, mt7981,
  mt7986). mt7921/mt7925 (the CONNAC2 chips whose firmware family is closest) only have PCIe, SDIO
  and USB glue. There is no "mediatek,mt6893-consys"/"mediatek,wifi" binding anywhere upstream.
- DER: what a mt76 port would have to add, none of which exists in mt76: (1) the conninfra power
  sequence (SPM CONN_PWR_CON + infra bus protection + 5 MT6359P vcn rails, mt6893_pos.c/pmic.c);
  (2) the EMI carve-out and connsys remap CR (stock: `remap cr: connsys=[0x00008fb0]`); (3) ROM
  patch + RAM code download INTO EMI before the WM MCU starts (CFG_POWER_ON_DOWNLOAD_EMI_ROM_PATCH,
  soc3_0_patch_wmmcu / ram_wmmcu / ram_wifi), not the MT7921 MCU-driven download over a bus;
  (4) the soc3_0 WFDMA ring/DMASHDL layout of the PETRUS firmware (sec. 4.1); (5) NVRAM (6146 B
  calibration blob) injection; (6) BT is a separate BTIF + EMI patch path with no upstream driver.
  mt76_connac_mcu could perhaps talk to the soc3_0 WM firmware after boot (same gen4m command
  family, INF, unverified), but everything up to "firmware running" is a new driver. That is a
  multi-week project with no reference implementation; out of scope.

(b) Built-in, deferred power-on - possible but worse: the whole stack (~15 MB of code, threads,
chrdevs, regulator_get, platform probes) would still run at every boot, any bug in it hits every
boot, and the boot image grows. The RP4 kernel already loads panfrost, audio and UFS as modules.

(a) CHOSEN: loadable modules. The vendor stack IS a module stack on stock Android (sec. 2:
conninfra.ko, connfem.ko, wmt_chrdev_wifi.ko, wlan_drv_gen4m.ko, bt_drv_6893.ko); its KO code
paths are still in the source (module_init/module_exit under !MTK_WCN_REMOVE_KERNEL_MODULE,
!MTK_WCN_BUILT_IN_DRIVER, !CFG_BUILT_IN_DRIVER). The chopin port only forced obj-y and the
built-in init chain (conninfra late_initcall -> do_connectivity_driver_init -> WIFI_init +
initWlan). So the port is build glue plus a clean module exit.
OBS: none of the modules carries an OF/platform modalias (no MODULE_DEVICE_TABLE(of, ...)), so
udev cannot autoload them; /init loads only its fixed list. Loading is always by hand.
OBS (conninfra/platform/mt6893/mt6893.c:567): A-die "detection" on mt6893 returns the constant
0x6635, so loading conninfra does not power connsys; it only gets the regulators and maps
registers. Power is first applied when the Wi-Fi driver asks (wlan module load, see autopower)
or by pre-cal, which wlan registration triggers.

## 9. Branch rp4pro-wifi15 (modules; built, not booted)

Worktree /Volumes/rp4build/wt-wifi15, branch rp4pro-wifi15 on rp4pro-boot14 8fcddddac (local only,
kernel origin is PUBLIC: never push). Commits:
- 820d4e361 = rp4pro-wifi a0db498fe cherry-picked (soc3_0 files from MT6895-Mainline, wifi dtsi
  with the carve-outs, fragment). Conflict at the end of mt6893-retroid-rp4pro.dts resolved by
  keeping image 14's thermal/fan/cpufreq/touch block and appending the wifi include.
- f15e8dfe3 connectivity as modules (see below).
- 445b90718 modpost fixes for the module build (see below).
Copies: kernel/wifi15/0001-0003 + build.sh/build2.sh in this repo.

Module build (connectivity/Kconfig, Makefile, sub-Kbuilds):
- MTK_COMBO, MTK_COMBO_WIFI, MTK_COMBO_BT tristate; each directory is
  `obj-$(CONFIG_MTK_COMBO*)`; the built-in-only defines (MTK_WCN_REMOVE_KERNEL_MODULE in
  conninfra + KBUILD_SUBDIR_CCFLAGS for wlan, MTK_WCN_BUILT_IN_DRIVER in wlan_adaptor) are set
  only for =y. =y keeps the old behaviour exactly.
- bt_drv_6893 is now gated by MTK_COMBO_BT (it was built whenever MTK_BTIF was set).
- gl_init.c: module param `autopower` (default 1 = chopin behaviour: power on as soon as the
  module is loaded and NVRAM is there; 0 = only register, power with `echo 1 > /dev/wmtWifi`).
  exitWlan() now cancels the deferred NVRAM/power-on work and powers Wi-Fi off through the
  wmt_chrdev_wifi thread (FUNC_OFF = wlanRemove + conninfra off) before unregistering; before,
  rmmod with Wi-Fi up would have freed the wiphy under a running chip and a pending work item.
- modpost fixes (445b90718): wlan Makefile built nothing as =m (the stock
  `ifeq ($(CONFIG_MTK_WIFI_ONLY),$(filter ...))` is true for an empty symbol -> obj-$(empty); the
  old obj-y hid it); kalSetTaskUtilMinPct() (uclamp hint via unexported sched_setattr/
  find_task_by_vpid) is a no-op under MODULE; EXPORT_SYMBOL(conninfra_core_pre_cal_blocking);
  connfem MODULE_IMPORT_NS("IIO_CONSUMER"); bt_drv sched_setscheduler -> sched_set_fifo/
  sched_set_normal (exported).
- rp4pro_wifi.config now selects modules: MTK_COMBO=m, MTK_COMBO_WIFI=m, MTK_BTIF=m, BT=m,
  MTK_COMBO_BT=m, BT_HIDP=m, UHID=m. CFG80211/RFKILL stay built in as rp4pro_defconfig has them.
- Check build: `orb -m debian bash /Volumes/rp4build/out-wifi15/build.sh` (rp4pro_defconfig +
  rp4pro_drm_gpu_audio.config + rp4pro_wifi.config, i.e. image 14 + Wi-Fi; Image + modules +
  drm-gpu-audio dtb, modules_install + depmod -e into out-wifi15/modfull).
  Result 2026-12-03: full build failed at modpost (4 symbols, fixed in 445b90718), then
  `out-wifi15/build2.sh` (incremental, same O=) BUILD-OK, rel 7.3.4-rp4pro-gf15e8dfe31c2-dirty
  (built before the fix commit; rebuild for a clean release string). Image 48867840 B.
  modpost: only the pre-existing mtk_logstore section mismatch + 3 "missing MODULE_DESCRIPTION".
  `depmod -e` clean (no unresolved symbols). Modules (stripped) and modinfo depends:
  connadp 52880 (-), conninfra 389456 (connadp), connfem 64872 (-), wmt_chrdev_wifi 85896
  (conninfra), wlan_drv_gen4m_6893 2097768 (conninfra, wmt_chrdev_wifi, connadp, connfem),
  btif_drv 177560 (-), bt_drv_6893 359640 (btif_drv, conninfra, connadp, bluetooth, connfem).
  None has an alias (no autoload). wlan parm: autopower. ~3.2 MB total.
  The MTK_COMBO=y path was not rebuilt after these changes (the edits are =y-neutral by
  construction: defines gated on =y, MODULE-only stub, extra export/import); rebuild it before
  relying on a built-in variant.

## 10. Test plan (Wi-Fi scan-only first, then BT) - needs the owner's go-ahead

Preconditions:
- Image = 14-equivalent built from rp4pro-wifi15 with the Wi-Fi modules (closure of
  wlan_drv_gen4m_6893 and bt_drv_6893) in the initramfs /lib/modules, and the firmware tree from
  `tools/wifi-firmware.sh` (default /Volumes/rp4build/wifi-fw/lib/firmware) in the initramfs
  /lib/firmware. netroot copies both into Debian. Nothing loads them at boot.
- Rootfs needs `iw`, `rfkill`, `wireless-regdb` (scan), later `wpasupplicant`, `bluez` (BT).
  v7 has none of these: download the trixie arm64 .debs and dpkg -i them after netroot, or add
  them to a rootfs build (handoff-rootfs).
- Before anything: confirm connsys is cold: `ls /sys/bus/platform/drivers | grep -i -E "conninfra|wlan|axi"`
  (nothing) and `lsmod` (no conninfra).

Load order (as root, in Debian or the busybox stage; dmesg -w in a second shell):
1. `modprobe conninfra` (pulls connadp). Expect: conninfra probe of 18000000.consys,
   `emi_base=0x8fb00000` (carve-out found), no "power on" lines, no SPM writes yet.
   Abort if: probe error on memory-region, regulator get failures (R5), any oops.
2. `modprobe connfem` -> `No ConnFem context` is expected (stock says the same).
3. `modprobe wmt_chrdev_wifi` -> /dev/wmtWifi appears; still no power.
4. Scan-only, safest form: `modprobe wlan_drv_gen4m_6893 autopower=0`. Expect `initWlan`,
   `CHOPIN-NVRAM: loaded 'mediatek/mt6893/WIFI', size=6146` and `autopower=0 ... waiting`.
   Pre-cal may start here (conninfra powers connsys for calibration): watch for
   `Polling chip id success`, `[pre_cal]` lines and that it finishes (or fails cleanly).
5. `echo 1 > /dev/wmtWifi` (or load with autopower=1 instead of 4+5). Expect, in order:
   SPM power-on, `Polling chip id success (0x...)`, the four Wi-Fi firmware files `ret=0`
   (soc3_0_patch_wmmcu, ram_wmmcu, ram_wifi, WIFI_RAM_CODE), `downloadFirmware N9 ret=0`,
   wlan0/p2p0/ap0 netdevs, phy0 + an rfkill entry.
6. `rfkill list` (phy0 unblocked). `ip link set wlan0 up; iw dev wlan0 scan | grep -E "SSID|freq"`
   twice; 2.4 and 5 GHz BSSs expected. NO connect in this stage.
7. Watch for: TX/DMA timeouts or `WFDMA` errors (R2, ring layout), `fw own`/`driver own` timeouts,
   `ser`/chip-reset lines, conninfra coredump, display glitches (R1), temperature of the board.
Unload (reverse): `ip link set wlan0 down; echo 0 > /dev/wmtWifi` (powers connsys off), then
`rmmod wlan_drv_gen4m_6893 wmt_chrdev_wifi connfem conninfra connadp`. Unload is new code
(exitWlan fix) and the vendor exits were never exercised upstream: if rmmod hangs or warns,
do not retry, reboot instead (the watchdog of image 14 recovers a hang). `echo 0 > /dev/wmtWifi`
alone is the reliable "off" and is enough for the first runs.
rfkill: `rfkill block wifi` goes through cfg80211 rfkill -> driver radio off (gen4m handles
it as interface down; it does not power connsys off - use /dev/wmtWifi "0" for that, INF).
Next stage (after a good scan): wpa_supplicant connect, DHCP, iperf; Wi-Fi power save off
(`iw dev wlan0 set power_save off`; chopin saw corruption with it on, sec. 6 W1.5).

BT (after Wi-Fi works; shares conninfra): `modprobe btif_drv; modprobe bt_drv_6893`; expect
`load binary [soc3_0_ram_bt_1a_1_hdr.bin]`, hci0 (version 11 manufacturer 70 in `btmgmt info`).
BT_Addr comes from /lib/firmware/mediatek/mt6893/BT_Addr (reversed by wifi-firmware.sh; it
checks the address is unicast). `hciconfig hci0 up` / `bluetoothctl scan on` (needs bluez).
Unload: `rmmod bt_drv_6893 btif_drv` (BT off first: `hciconfig hci0 down`).

Risks for this plan:
- Connsys power (R1, unchanged): only SPM CONN_PWR_CON, CONN bus-protect bits, vcn* rails.
  With modules, nothing happens before step 4/5, so a bad power sequence is isolated to the
  modprobe and recovers by reboot.
- Reserved memory (checked): stock live.dts reserves consys-reserve-memory (size 0x450000,
  alloc-ranges 0x50000000-0x90000000, 1 MiB aligned, no-map), wifi-reserve-memory
  (shared-dma-pool 0xf20000, alloc-ranges 0x40000000-0xc0000000, 16 MiB aligned, no-map) and
  gps-reserve-memory (1 MiB, GPS not built). Stock placed them at 0x8fb00000 and 0xbc000000
  (dmesg `emi_base=0x8fb00000`, `DMA memory pool at 0x00000000bc000000`; proc_iomem has the
  matching System RAM holes 8fb00000-8ff4ffff and bc000000-bcf1ffff). Our dtsi pins both at
  those addresses with no-map, inside the stock alloc-ranges. Checked in the embedded tree
  of the wifi15 build (rp4pro-drm-gpu-audio-board.dtb): consys-reserve-memory@8fb00000 (0x450000)
  and wifi-reserve-memory@bc000000 (0xf20000, + `size`), consys/wifi memory-region point at them,
  wifi flavor_bin "a", both okay; no overlap with any of the 28 static reservations (nearest:
  SCP 0x9fb00000, vpu_binary 0xbe0b0000). Note: the carve-outs (20.3 MB) are in the base dts, so
  every image built from this branch reserves them, with or without the modules.
- EMI MPU: stock conninfra programs an EMI MPU region for the consys EMI
  (`consys_emi_mpu_set_region_protection_mt6893`, emimpu driver). Our kernel has no
  CONFIG_MTK_EMI, so that call is empty (as on chopin, where Wi-Fi works). The region is then
  only protected by being no-map; the AP cannot be stopped from DMA-ing into it by a buggy
  driver, but connsys access is not blocked either (INF from chopin; LK/ATF MPU setup UNK).
- Firmware/NVRAM missing -> the driver retries NVRAM for 30 s, then gives up quietly; Wi-Fi
  power-on is not attempted without NVRAM in autopower mode. Copy firmware first.
- Pre-cal racing the probe: handled in wifi_pwr_on.c (waits for pre-cal); chopin saw
  "WIFI pwr_on callback is not back" at boot when NVRAM was late - with the modules the NVRAM is
  present at load, so pre-cal should run with everything in place (UNK whether it succeeds).
- conninfra.cfg deliberately not installed (co_clock_flag, sec. 6 W1.4).

## 11. Handoff (wifi15 agent, 2026-12-03)

Done: approach decided (sec. 8, modules; mt76 not viable), branch rp4pro-wifi15 (3 commits,
local only) builds Image + modules + dtb with the stack as 7 modules, nothing autoloads;
tools/wifi-firmware.sh extracts the 11 firmware/NVRAM files (default /Volumes/rp4build/wifi-fw,
outside git; sizes checked, BT_Addr reversed and checked unicast); tools/rootfs-reoverlay.sh
takes EXTRA_OVERLAY=<dir> to add that tree to a rootfs; test plan sec. 10.
Not done / next:
1. Integrator: an image from rp4pro-wifi15 (queue note in handoff-integrator.md): add
   `wlan_drv_gen4m_6893 bt_drv_6893` to the module WANT list and the wifi-fw tree to the
   initramfs /lib/firmware; nothing in /init. Clean tree (release string), not -dirty.
2. Rootfs: iw, rfkill, wireless-regdb, wpasupplicant, bluez (none in v7).
3. Device test per sec. 10 (owner go-ahead). First run: steps 1-4 with autopower=0, then 5-6.
4. If the image is built with MTK_COMBO=y somewhere: rebuild-check the =y path first.
5. Unknowns to watch: pre-cal at wlan load (chopin failed it at boot); rmmod path (new);
   rfkill vs connsys power; conninfra.cfg left out.

## 12. Image 17 result, country code and boot integration (rootfs v9, 2026-12-03, offline)

Device result on image 17 + v8 (by hand, LOG 2026-12-03): the sec. 10 sequence works (pre-cal ok, fw ret=0,
wlan0/wlan1/p2p0/ap0, WPA2 2.4 GHz connect, udhcpc lease; BT hci0 + scan). Open: regdomain stuck at 00 (5 GHz only
5220 MHz seen, owner's 5 GHz AP invisible; `iw reg set US` no effect), networkd left wlan0 unmanaged.

| # | tag | finding | source |
|---|---|---|---|
| WB1 | OBS | cfg80211 is built in (CONFIG_CFG80211=y, REQUIRE_SIGNED_REGDB, USE_KERNEL_REGDB_KEYS: sforshee + wens). At 1.55 s it requests regulatory.db from the initramfs (absent): "Direct firmware load for regulatory.db failed with error -2", "failed to load regulatory.db" -> regdb = ERR_PTR(-ENODATA) | run17/klog-T10.1.txt; net/wireless/reg.c regdb_fw_cb |
| WB2 | OBS | query_regdb_file() never retries once regdb is set (`if (regdb) return query_regdb()` -> PTR_ERR), so every later user hint (`iw reg set US`) finds no rules and is dropped before any wiphy notifier runs. Only NL80211_CMD_RELOAD_REGDB (`iw reg reload`, reg_reload_regdb) reloads | net/wireless/reg.c:971-1075 |
| WB3 | OBS | Debian's default alternative is regulatory.db-debian signed by CN=benh@debian.org: does NOT verify against the kernel's keys; regulatory.db.p7s-upstream (CN=wens) verifies (`openssl cms -verify` with wens.hex as signer cert: "CMS Verification successful"). So even a reload with v8's default db would fail | v8 /usr/lib/firmware, net/wireless/certs/wens.hex |
| WB4 | OBS | The vendor driver does not use cfg80211's db anyway: CFG_SUPPORT_SINGLE_SKU=1 + SINGLE_SKU_LOCAL_DB=1 -> wiphy REGULATORY_CUSTOM_REG with its own rules (mgmt/reg_rule.c has "US"), CORE hints ignored, own state machine (INIT/WW_CORE/COUNTRY_USER/COUNTRY_DRIVER). Default = WW | include/config.h:1313; gl_cfg80211.c mtk_reg_notify, cfg80211_regd_set_wiphy; rlm_domain.c rlmDomainResetCtrlInfo |
| WB5 | OBS | Driver-side country setters: (a) wifi.cfg key `Country` (request_firmware "wifi.cfg" in wlanGetConfig at wlanOnPreAdapterStart; applied by wlanCfgSetCountryCode in wlanOnWhenProbeSuccess -> rlmDomainOidSetCountry -> local DB -> mtk_reg_notify(SET_BY_DRIVER) -> mtk_apply_custom_regulatory + channel parse + rlmDomainSendCmd to fw; non-single-SKU fw path: u2CountryCode + rlmDomainSendCmd + wlanUpdateChannelTable); (b) /proc/net/wlan/country write -> wlanoidSetCountryCode (same paths); (c) user hint via cfg80211 (blocked by WB2). Read: /proc/net/wlan/country "Current Country Code: %d" (u32 LE alpha2: US = 0x5355 = 21333) | common/wlan_lib.c:8611, os/linux/gl_init.c:4515/4885, os/linux/gl_proc.c:933-999, common/wlan_oid.c:12228 |
| WB6 | OBS | wifi.cfg format: one `Key Value` per line, space/tab/comma separators, `#` comments, buffer 2048 B, < 4000 chars; the cfg entries are also sent to fw as customer cfg (wlanFeatureToFw); stock has no wifi.cfg (fw tree sec. 3) | wlan_lib.c wlanCfgFindNextToken, wlanCfgParse (EASY_DEBUG variant), WLAN_CFG_FILE_BUF_SIZE |
| WB7 | INF | Mixing is refused: after the DRIVER hint (wifi.cfg/proc) a USER hint (`iw reg set`, wpa_supplicant country=) is an invalid transition (rlmDomainStateTransition) -> "Transit to invalid state" + WARN_ON. So: never use `iw reg set` / `country=` with this driver | rlm_domain.c:7153-7210, gl_cfg80211.c:6068-6077 |
| WB8 | UNK | networkd "unmanaged" cause on v8: systemd 257 only enters unmanaged for no matching .network, Unmanaged=yes, or udev ID_NET_MANAGED_BY != io.systemd.Network (networkd-link.c:1290-1374, 1711-1717); no v8 rule sets ID_NET_MANAGED_BY, networkd.conf is default, not test mode. The /run file used on the device was not captured. v9 ships a minimal Name=wlan0 file + udev ID_NET_MANAGED_BY=io.systemd.Network; test-18-v9.md B6 has the debug capture if it recurs | systemd v257 sources |

Chosen (rootfs v9, handoff-rootfs.md): /lib/firmware/wifi.cfg `Country US` (persistent, applied by the driver at
every Wi-Fi power-on, before wpa_supplicant), rp4-wireless reads /proc/net/wlan/country after wlan0 appears and writes
COUNTRY there only if it differs (fallback b); regulatory.db alternative -> upstream + `iw reg reload` before the
driver loads (cfg80211 consistency only; a reload after the wiphy exists would run restore_regulatory_settings over
the custom channels, so it is done first). Unverified on device: whether the fw reports single SKU (path a1 vs a2),
whether US opens ch 149-165 and the owner's AP, wifi.cfg customer-cfg side effects in fw.
Boot integration: rp4-wireless.service (sec. 10 sequence, kill switch, never fatal), wpa_supplicant@wlan0 via udev,
networkd 30-wlan0.network (metric 600; usb0 default route metric 2048), bluetooth.service after hci0.

## 13. Country stays "00" and the 5 GHz AP is not seen (image 18 + v9, 2026-12-03, offline)

Device report (image 18 + v9): `/proc/net/wlan/country` = 12336 (0x3030 "00") before and after
`printf US > /proc/net/wlan/country` (rc 0); wifi.cfg present, no wifi.cfg line in dmesg; `iw reg get`
global 00, phy#0 "99"; `iw phy` 5180 "Maximum TX power: 0.0 dBm"; 5 GHz scans only return BSSs on 5220 MHz,
the owner's 5 GHz AP never; 2.4 GHz AP at -44 dBm.

| # | tag | finding | source |
|---|---|---|---|
| WC1 | OBS | The RP4 firmware does NOT enable single SKU: stock Android dmesg runs the legacy path (`rlmDomainGetDomainInfo: No matched country code, use the default regulatory domain`, `rlmDomainGetChnlList: Not support ch169`); `regd_is_single_sku_en()` is only set by the fw capability TAG_CAP_SINGLE_SKU (rlmDomainExtractSingleSkuInfoFromFirmware), and GetChnlList/GetDomainInfo are only reached with it off | device-snapshot/dmesg.txt 10721, 11875; mgmt/rlm_domain.c 1452, 7496; nic/nic_cmd_event.c 88 |
| WC2 | OBS | Legacy mode keeps the country in `rWifiVar.u2CountryCode` (wifi.cfg Country -> wlanCfgSetCountryCode; proc write -> wlanoidSetCountryCode: both set it, re-send domain info + passive-scan info to fw and rebuild the wiphy channel table). `/proc/net/wlan/country` reads `rlmDomainGetCountryCode()` = `g_mtk_regd_control.alpha2`, which only the single-SKU path writes; rlmDomainResetCtrlInfo sets it to COUNTRY_CODE_WW. So 12336 is a read-back artifact: US was most likely applied both by wifi.cfg and by the proc write | common/wlan_lib.c wlanCfgSetCountryCode, common/wlan_oid.c 12228, os/linux/gl_proc.c procCountryRead, mgmt/rlm_domain.c 7067 |
| WC3 | OBS | No wifi.cfg line is expected on success: request_firmware() only prints on failure; kalRequestFirmware's "OK" is a DBGLOG and (WC6) all DBGLOG is compiled out. A "Direct firmware load for wifi_sigma.cfg failed" line (tried first) and no wifi.cfg line = wifi.cfg loaded. wifi.cfg is read in wlanAdapterStart's pre-start and applied in wlanOnWhenProbeSuccess, after the NVRAM country (wlanLoadManufactureData), so it wins. Format/parse checked (tokenizer, '#' comments, 2-arg line) | os/linux/gl_init.c 3682 wlanGetConfig, 4885; common/wlan_lib.c 9577 wlanCfgParse, wlanCfgFindNextToken |
| WC4 | OBS | Legacy US (g_u2CountryGroup17) = 2.4 GHz ch 1-11; 5 GHz 36-48, 52-64 DFS, 100-144 DFS, 149-165. Default (no match, what stock ran with) = ch 1-13 and the SAME 5 GHz set. Passive-scan table (both): 52-64, 100-144. So US vs 00 only removes 2.4 GHz ch 12/13; the country cannot be what hides a 5 GHz AP. Live proof of US: `iw phy` shows 2467/2472 MHz [12]/[13] disabled | mgmt/rlm_domain.c 807 (US), default group, arSupportedRegDomains_Passive; os/linux/gl_init.c wlanUpdateChannelFlagByBand |
| WC5 | OBS | "phy#0 country 99" = the driver's local default regd (default_regdom_ww, alpha2 "99", applied by cfg80211_regd_set_wiphy at wiphy creation; covers 2.4 + all 5 GHz, no NO_IR). REG_RULE_LIGHT has max_eirp 0, so every channel shows "Maximum TX power: 0.0 dBm": cosmetic, the fullmac fw uses its own power tables (stock log: "LM: Set Max Tx Power Limit 20") | mgmt/rlm_domain.c 347-380, include/mgmt/rlm_domain.h 611 |
| WC6 | OBS | Every DBGLOG is compiled out on images 16-18: the connectivity Makefile exports TARGET_BUILD_VARIANT=user (for conninfra), the wlan Makefile then sets BUILD_QA_DBG=0 and gl_kal.h defines kalPrint() empty; the image-18 .ko has no DBGLOG strings, so `/proc/net/wlan/dbgLevel` does nothing (only the chopin pr_info "CHOPIN-*" lines print) | drivers/misc/mediatek/connectivity/Makefile, wlan_drv_gen4m/Makefile 427, gl_kal.h 931; strings of obj-18 .ko |
| WC7 | OBS | rtnl self-deadlock hazard: cfg80211 calls wiphy->reg_notifier with rtnl held (reg_todo, wiphy_register); for any non-CORE hint mtk_reg_notify -> mtk_apply_custom_regulatory -> wiphy_apply_custom_regulatory, which in this kernel does rtnl_lock(). With regulatory.db now loaded (v9 `iw reg reload`), `iw reg set XX` or wpa_supplicant `country=` would hang all networking on the image-18 driver (on image 17 the hint died earlier for lack of a db, WB2). COUNTRY_IE hints are skipped (wiphy sets REGULATORY_COUNTRY_IE_IGNORE, reg.c 3641). Supersedes WB7's "invalid transition" | net/wireless/reg.c 3237 reg_todo, wiphy_apply_custom_regulatory; gl_cfg80211.c mtk_reg_notify |
| WC8 | OBS | Stock Android (device-snapshot) connected to the owner's 5 GHz AP on **ch 52** (5260 MHz, DFS, 80 MHz, "ChGrant ch=52 sco=1", RSSI -48), found by a 38-channel active scan in which ch 52 is passive (per-channel beacon/probe count 2 there, 0 on ch 44 at that time). DFS channels are passive in the fw table: only the AP's beacons can reveal it. Our scans see BSSs only on ch 44 | device-snapshot/dmesg.txt 11436-11608, 11677-11683, 11852 |
| WC9 | UNK | Why ch 52 is not found now. Candidates, in order: (a) the AP moved (DFS radar events move APs; ch 44 was empty at stock time and now has BSSs -> ask/check the router's current channel); (b) passive dwell/beacon timing on DFS channels (fw default dwell, same as stock unless the scan request differs - compare the ScanReqV2 line with stock's `ScanType=1 ... ChannelType=4,Num=32,Ext=6 ... Dw=0,Min=0,Func=0x11`); (c) 5 GHz RX path weaker than stock (connfem/eLNA) - compare RSSI of the ch-44 BSSs and of the AP from another device. Not (d) country (WC4) nor cfg80211 filtering (nl80211_trigger_scan only drops DISABLED channels; DFS channels carry RADAR, not DISABLED) | net/wireless/nl80211.c nl80211_trigger_scan; mgmt/scan_fsm.c 355 (fgSkipDFS default 0) |

Kernel branch rp4pro-wifi19 (worktree /Volumes/rp4build/wt-wifi19, local, on rp4pro-boot18 8730b00ab;
kernel/wifi19/0001-0002):
- 3ab4ca539: /proc/net/wlan/country reports u2CountryCode when single SKU is off (same 21333 = US encoding) +
  a "Regulatory mode:" line; mtk_reg_notify ignores hints that come from cfg80211 (alpha2 set; the driver's own
  requests are zeroed) except CORE -> no rtnl deadlock; "RP4-REG:" pr_info when wifi.cfg / proc sets the country.
- 6cf1c29f4: DBGLOG printk backend kept in the user build (CFG_RP4_WLAN_LOG; default level ERROR only), so
  `/proc/net/wlan/dbgLevel` works (RLM 0x0e, SCN 0x13, REQ 0x03, AIS 0x0d, CNM 0x10).
- Module only, no new boot image: kernel/wifi19/build19.sh (orb) builds against obj-18's .config +
  Module.symvers with CONFIG_LOCALVERSION="-rp4pro-g8730b00ab852", LOCALVERSION_AUTO off -> kernel release
  identical to image 18. /Volumes/rp4build/out-wifi19/wlan_drv_gen4m_6893.ko (stripped, 4126824 B, sha256
  43d8f91ac95af9924d47ddad5a3bddda6411e469323f56cb7fbc32594b46c814), vermagic "7.3.4-rp4pro-g8730b00ab852 SMP
  preempt mod_unload aarch64" = image 18's, same depends, no MODVERSIONS/module signing. Not loaded on a device yet.

Rootfs (tools/rootfs-overlay, for the next rootfs): rp4-wireless country(): with the wifi19 driver it trusts the
read-back; with the image-18 driver it just re-applies COUNTRY via proc (harmless) and logs the ch-13 state;
README.wireless / wireless.conf / wifi.cfg comments corrected (legacy mode, `iw reg set` deadlock warning).

### 13.1 Live test plan (image 18 + v9, no rebuild), in order

Never run `iw reg set` or a wpa_supplicant `country=` on image 18 (WC7).

A. Is US in effect already (expected yes)?
1. `iw phy | grep -E '\[(11|12|13)\]'` -> [12] and [13] "(disabled)" = US table active (00/default would enable them).
2. `echo GET_COUNTRY > /proc/net/wlan/driver; cat /proc/net/wlan/driver` -> "Not Supported." = single SKU off (WC1).
3. `cat /proc/net/wlan/cfg | grep -i country` -> `Country|US` = wifi.cfg parsed.
4. `dmesg | grep -iE 'wifi(_sigma)?\.cfg'` -> only the wifi_sigma.cfg failure (wifi.cfg loaded silently).
5. If [12]/[13] are still enabled: `printf US > /proc/net/wlan/country` and repeat 1.
B. 5 GHz AP:
6. Ask the owner which channel the 5 GHz AP uses now (router UI or a phone app). Stock saw it on ch 52 (DFS).
7. `iw phy | grep -E '52[68]0|5300|5320'` -> enabled (radar detection is normal), not "(disabled)".
8. `for i in 1 2 3; do iw dev wlan0 scan freq 5260 5280 5300 5320 | grep -E '^BSS|freq|signal|SSID'; done`
   (targeted DFS scan, repeated: passive, beacon timing).
9. `iw dev wlan0 scan | grep -E '^BSS|freq|signal'` and note the ch-44 RSSIs; `dmesg | grep CHOPIN-SCN | tail`
   (n_channels should be 36 = 11 + 25 under US).
C. With the wifi19 module (still image 18, no reflash):
10. Host: `cd /Volumes/rp4build/out-wifi19 && python3 -m http.server 8019` (leave :8000 alone).
11. Device: `touch /mnt/sd/rp4pro/no-wireless; reboot` (stack must not be loaded; unload is untested). After boot:
    `wget -O /tmp/wlan19.ko http://10.55.0.2:8019/wlan_drv_gen4m_6893.ko; sha256sum /tmp/wlan19.ko` (43d8f91a...),
    `cp /tmp/wlan19.ko /lib/modules/$(uname -r)/kernel/drivers/misc/mediatek/connectivity/wlan_drv_gen4m/wlan_drv_gen4m_6893.ko`
    (netroot rootfs is in RAM), `rm /mnt/sd/rp4pro/no-wireless; rp4-wireless start`.
12. `cat /proc/net/wlan/country` -> "Current Country Code: 21333" + "Regulatory mode: legacy domain table (fw single
    SKU off)"; `dmesg | grep RP4-REG` -> "wifi.cfg Country US (legacy domain table)".
13. `echo 0x13:0x3f,0x0e:0x3f,0x03:0x3f > /proc/net/wlan/dbgLevel; iw dev wlan0 scan >/dev/null; dmesg | grep -E
    'SCANLOG|ScanReqV2|scnFsmDumpScanDoneInfo' | tail -20` -> scan channel list sent to fw and per-channel
    "BAndPCnt" (beacons + probe responses heard). ch 52 BAndPCnt > 0 but no BSS in `iw scan` = host-side drop;
    0 = the fw heard nothing there (AP elsewhere, or RX). Compare with stock (WC8). Set back with
    `echo 0xff:0x01 > /proc/net/wlan/dbgLevel`.
14. Optional, only with the wifi19 module: `iw reg set US` must print "RP4-REG: ignoring cfg80211 hint US" and
    networking must stay responsive (`ip link` returns).

## 14. 5 GHz AP seen but never joined (image 18 + v9, 2026-12-03, offline)

Device report: country US in effect (ch 12/13 disabled). 2.4 GHz BSS of the owner's router (ch 1, -38 dBm) works
(WPA2-PSK CCMP, DHCP). The router's 5 GHz BSS 02:61:e2:00:0f:42 (ch 52 = 5260 MHz, DFS, -49 dBm) appears in some
scans only. `wpa_cli bssid 0 02:61:e2:00:0f:42` + reconnect: wpa_supplicant's own scan_results contained the BSS,
but in 20-25 s there was no "Trying to associate"/auth line, wpa_state stayed SCANNING. freq_list/scan_freq 5260
on network 0 did nothing either.

| # | tag | finding | source |
|---|---|---|---|
| WD1 | OBS | **The 5 GHz BSS has its own SSID, different from the 2.4 GHz one.** Stock Android joined it with `wlanoidSetConnect: ... ssid <the 5 GHz SSID>, bssid_hint 02:61:e2:00:0f:42`; that SSID is not the 2.4 GHz network's name (it carries a 5 GHz suffix; not repeated here, see the stock line) | device-snapshot/dmesg.txt 11658 |
| WD2 | INF | So `bssid 0 <5 GHz BSSID>` pins network 0 (2.4 GHz SSID) to a BSSID that never carries that SSID: wpa_supplicant's BSS match drops it ("skip - SSID mismatch" at debug level), finds no candidate, rescans forever = wpa_state SCANNING with no association attempt. freq_list=5260 on network 0 fails the same way (only the other SSID lives there). Fits every observation | wpa_supplicant events.c wpa_scan_res_match (SSID check precedes BSSID/freq checks); ctrl_iface BSSID (00:00:00:00:00:00 clears) |
| WD3 | OBS | Nothing below wpa_supplicant was even asked: without "Trying to associate" no NL80211_CMD_CONNECT was sent, so cfg80211, the DFS flag and gen4m are not in the path of this failure | wpa_supplicant sme/driver_nl80211 flow |
| WD4 | OBS | cfg80211 does not block a STA connect on ch 52: the driver registers 52-64/100-144 with IEEE80211_CHAN_RADAR only (no NO_IR, not DISABLED; wlanUpdateChannelFlagByBand only toggles DISABLED/RADAR); nl80211_connect rejects only DISABLED channels; wpa_supplicant skips only DISABLED freqs. A fullmac driver does its own join | os/linux/gl_init.c 295-303, 2085-2135, 2285-2305; net/wireless/nl80211.c |
| WD5 | OBS | The same gen4m driver joined this BSS on ch 52 under stock (REQ_CHANNEL_JOIN -> ChGrant ch=52 sco=1 -> SAA auth/assoc in 30 ms -> 4-way, RSSI -49), with WPA2-PSK: auth_type 0, wpa_versions 2, pairwise CCMP (fac04), AKM 00-0f-ac:2 (fac02), "Assign client PMF flag = 0". So no SAE/WPA3 and no PMF requirement (as of the stock capture) and no DFS restriction for STA join in this driver; nothing in ais_fsm/scan.c tests DFS for AIS | dmesg.txt 11649-11930, 11951; mgmt/ais_fsm.c, mgmt/scan.c (grep dfs/radar: none on the AIS path) |
| WD6 | OBS | Why the BSS shows in only some scans: DFS channels are passive (beacons only); while connected to 2.4 GHz the scan is an online (off-channel) scan, and gen4m's Full2Partial (CFG_SUPPORT_FULL2PARTIAL_SCAN=1) turns every full scan within 60 s of the last full scan into a partial scan of only the channels where that full scan found BSSs. If the full scan missed ch 52, ch 52 is not scanned at all for the next 60 s. Plus the scan cache (CFG_SUPPORT_SCAN_CACHE_RESULT=1): while connected, a scan within 7 s of the last one returns the cached list without scanning. Not the association blocker, but it makes 5 GHz discovery slow while associated on 2.4 GHz | mgmt/scan.c 405-500, mgmt/scan_cache.c 222-290, include/config.h 1138-1146 |
| WD7 | INF | No driver change is needed for this. A second network block with the 5 GHz SSID (and its passphrase, which may differ from the 2.4 GHz one) is the fix; optional `priority` makes wpa_supplicant prefer it when both are visible | - |

Ranked hypotheses for "no association attempt":
1. SSID mismatch (WD1/WD2): very likely; one command proves it (step 2 below).
2. Network 0 temp-disabled/blocklisted from earlier failed tries, or still pinned/limited by the earlier `bssid`,
   `freq_list`, `scan_freq` edits (all live in the running wpa_supplicant until restart): check list_networks flags,
   clear them.
3. Key management mismatch if the router changed since the stock capture (5 GHz BSS now SAE-only/WPA3 or PMF
   required while the block has WPA-PSK): compare `flags=` of both BSSs.
4. BSS aged out of wpa_supplicant's table by the time it selects (passive DFS + Full2Partial, WD6): only if the debug
   log shows the BSS missing from the candidate list rather than skipped.
5. Driver join on a DFS channel (only if wpa_supplicant does print "Trying to associate" and then times out):
   very unlikely given WD5; diagnose with the wifi19 module's AIS/SAA/CNM logs against stock lines 11649-11930.

### 14.1 Live sequence (image 18 + v9, as root, no rebuild)

Never paste SSIDs or passphrases into the repo or captures; the comparisons below print SAME/DIFFERENT only.
`B=02:61:e2:00:0f:42`.

1. State: `wpa_cli -i wlan0 status | grep -E 'wpa_state|bssid|freq|key_mgmt'; wpa_cli -i wlan0 list_networks`
   (look for [TEMP-DISABLED] / [DISABLED]).
2. SSID test: `A=$(wpa_cli -i wlan0 bss $B | sed -n 's/^ssid=//p'); S=$(wpa_cli -i wlan0 get_network 0 ssid | tr -d '"'); [ -n "$A" ] && { [ "$A" = "$S" ] && echo SAME || echo DIFFERENT; } || echo "BSS not in table, scan first"`.
   (If missing: `wpa_cli -i wlan0 scan; sleep 6; wpa_cli -i wlan0 scan_results | grep -ci 5260` and repeat.)
3. Security: `wpa_cli -i wlan0 bss $B | grep -E '^(flags|freq|level|age)='` and the same for the 2.4 GHz BSSID
   (`wpa_cli -i wlan0 status | sed -n 's/^bssid=//p'`). Expected `[WPA2-PSK-CCMP][ESS]` on both (WD5). SAE/`-SAE`
   or `[RSN-...SAE...]` only = needs `key_mgmt SAE` + `ieee80211w 2` in the new block.
4. Undo the earlier test edits: `systemctl restart wpa_supplicant@wlan0` (bssid/freq_list/scan_freq set via
   wpa_cli live only in the running process unless save_config ran; check the conf for them if it did), or at
   least `wpa_cli -i wlan0 bssid 0 00:00:00:00:00:00` (all-zero clears the pin). Re-run step 2's scan after.
5. Debug on: `wpa_cli -i wlan0 log_level DEBUG` (wpa_supplicant runs without -s, so it goes to the journal);
   second shell: `journalctl -fu wpa_supplicant@wlan0 | grep -E 'skip|Trying|SME|Associat|CTRL-EVENT|selected|5260'`;
   third shell: `iw event -t`.
6. If step 2 said DIFFERENT, add the 5 GHz network (owner types the passphrase; nothing lands in shell history):
   `N=$(wpa_cli -i wlan0 add_network | tail -n1); wpa_cli -i wlan0 set_network $N ssid "\"$A\""`;
   `stty -echo; read P; stty echo; wpa_cli -i wlan0 set_network $N psk "\"$P\""; unset P`;
   `wpa_cli -i wlan0 set_network $N priority 5; wpa_cli -i wlan0 select_network $N`.
   Expect in the journal "Trying to associate with 02:61:e2:00:0f:42 (SSID=... freq=5260 MHz)" then
   CTRL-EVENT-CONNECTED; `iw event` shows connected/ch 5260. Then `iw dev wlan0 link`,
   `networkctl status wlan0 | head`, `ping -c 5 -I wlan0 1.1.1.1`.
   Then `wpa_cli -i wlan0 enable_network all` (select_network disables the others).
   If step 2 said SAME: the debug lines from step 5 after `wpa_cli -i wlan0 reassociate` name the skip reason
   (hyp. 2-4).
7. Driver path (only if "Trying to associate" appears but no CONNECTED), needs the wifi19 module (s13.1 C.10-11):
   `echo 0x0d:0x3f,0x14:0x3f,0x11:0x3f,0x10:0x3f,0x13:0x3f,0x03:0x3f > /proc/net/wlan/dbgLevel` (AIS, SAA, RSN,
   CNM, SCN, REQ), retry, `dmesg | grep -E 'aisFsm|saaFsm|ChGrant|SCANLOG|mtk_cfg80211_connect|scanSearchBssDesc' | tail -60`,
   compare with stock 11649-11930; reset with `echo 0xff:0x01 > /proc/net/wlan/dbgLevel`.
8. Optional DFS join test without wpa_supplicant (proves the driver can auth on ch 52; the AP will refuse or drop
   an unencrypted association, any auth/assoc status is a PASS for the channel):
   `systemctl stop wpa_supplicant@wlan0; iw dev wlan0 connect -w "$A" 5260 $B; iw dev wlan0 disconnect;
   systemctl start wpa_supplicant@wlan0`.
9. Debug off: `wpa_cli -i wlan0 log_level INFO`.
10. Persist (RAM rootfs): append a block for the 5 GHz SSID to /mnt/sd/rp4pro/wifi.conf (as README.wireless,
    `wpa_passphrase`, add `priority=5`, delete the `#psk=` line); never to git.

No driver patch and no rp4pro-wifi20 branch: nothing in the driver blocks this (WD3-WD5). README.wireless now notes
separate 2.4/5 GHz SSIDs. Hygiene note: device-snapshot/dmesg.txt (tracked) contains the 5 GHz SSID (line 11658);
the repo is private.
