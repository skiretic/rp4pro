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
