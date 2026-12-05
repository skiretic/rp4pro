# USB-C DisplayPort alt mode (video out): design and staged plan

2026-12-05, dp agent. Read-only research: no device commands, no builds, nothing pushed, no kernel code.
Kernel tree read only as `git -C /Volumes/rp4build/wt-boot23z show rp4pro-boot28:<path>` (branch rp4pro-boot28,
747cc0b27). Builds on research/usb-host-dp.md (s2 hardware, s4.4 and s6.2 DP outline, s8-s9 host mode, images
24/25) and research/display-adopt.md (primary display path, LK takeover of image 27).

Tags: OBS = seen in a file, log or source; DER = follows from OBS; INF = likely, not shown; UNK = open;
EXT = external source. Short source names:
- live.dts = device-snapshot/live.dts (stock, running); sdmesg = device-snapshot/dmesg.txt (stock boot).
- scfg = research/stock-kernel-4.19.191.config; S167 = /Volumes/rp4build/audio-vendor/Image167(.strings).
- T28 = tree rp4pro-boot28; v2 = drivers/gpu/drm/mediatek/mediatek_v2/ in T28.
- UP01 = EXT github werunplugged/UP01-Kernel kernel-4.19 (MediaTek MT6893 vendor 4.19, read with `gh api`
  2026-12-05; copies in the session scratchpad only, not in this repo).

## 0. Answer first

- The handheld is a power sink in front of a self-powered monitor, so it starts as UFP (data role device). DP alt
  mode needs it as DFP. Mainline TCPM already supports this. Our connector is `data-role = "dual"` (T28 usbc.dtsi),
  so TCPM already ACCEPTS a DR_Swap that the monitor asks for (tcpm.c:3997-4016). It also SENDS one on
  `echo host > /sys/class/typec/port0/data_role` (tcpm_dr_set, tcpm.c:7448). No PDO flag is needed for either
  (DER). Missing pieces: the port DP altmode in the connector node, typec_displayport.ko shipped to the rootfs, a DP
  TX driver, and the HPD/orientation glue.
- Big correction to usb-host-dp.md s2/s4.4 (OBS, scfg + S167 + UP01): stock never drives the fusb304 or the
  ptn36241g. `CONFIG_MTK_USB_TYPEC_U3_MUX` is off, so their drivers (switch/fusb304.c, ptn36241g.c, mux_switch.c) are
  not in the stock kernel; the strings "mediatek,fusb304", "ptn36241g", "typec_mux_switch" and "usb_c_pinctrl" are
  absent from Image167. Their DT nodes are leftovers of the MediaTek reference design (INF).
  - What stock does build is `CONFIG_MTK_USB_TYPEC_DP_MUX=y` = typec/dp/usb_dp.c. That is the reference driver for a
    Pericom PI3DPX1205A USB/DP crossbar on I2C 0x50. That chip does not answer on the handheld ("addr:0x50, ACK
    error", probe -1, sdmesg:5061-5088), and every later read returns stack garbage (DER: the 13 "data" bytes at
    sdmesg:5541-5554 decode to a kernel pointer 0xffffff9f30d0327c).
  - The only GPIO work stock does for DP is in usbdp_pinctrl_probe at 3.93 s: GPIO113 high ("dp_pwr_high") and
    GPIO112 high ("dp_ext_pwr_high"), once, at boot, never changed by that driver (OBS UP01 usb_dp.c + sdmesg:2880 +
    live.dts pinctrl 0x200/0x201).
  - An ODM addition in the stock extcon driver also gets GPIO112 as "dp-en" (extcon_usb dp-en-gpios, live.dts:7718;
    S167 "failed to get dp_en_gpiod gpio", not in UP01). When it toggles GPIO112 is UNK.
- So the SuperSpeed path on this board is not the GPIO-mux problem s4.4 expected. What carries the DP lanes to the
  connector, and how cable flip is handled, is UNK. The cheapest way to settle it is one stock-Android capture
  (stage 0, no flash).
- DP TX: the in-tree vendor driver (v2 mtk_dp.c / mtk_dp_hal.c / mtk_dp_intf.c, from the MT6895 5.10 tree) is the
  right base. Its register map is byte-identical to the MT6885/MT6893 4.19 driver (OBS: 1079 `#define ... 0x` lines,
  0 differences), and its HAL differs from 4.19 in 113 lines. Mainline drivers/gpu/drm/mediatek/mtk_dp.c (MT8195/8188
  bridge) is the wrong base: it is only built when DRM_MEDIATEK_V2 is off (OBS drivers/gpu/drm/mediatek/Makefile), it
  needs mainline mtk_dpi plus phy-mtk-dp plus the mainline mediatek-drm, and it takes HPD only from its own HPD pin.
- Recommended first image: stage 1 (DT altmodes node + typec_displayport.ko, nothing else). Before it: stage 0 on
  stock and stage 1a on image 28 as it is. Neither needs a build.
- Count: stage 0 (stock capture, no flash), stage 1a (test only on the current image), then 4 images: S1 typec, S2
  lane/HPD plumbing, S3 DP TX bring-up without HPD, S4 HPD + orientation glue = first picture. One optional image S5
  (PDO flags) only if the PM1562 will not swap roles. Plus userspace config (no image).

## 1. Stock behavior, end to end (what we copy)

| # | Fact | Tag | Source |
|---|---|---|---|
| 1 | Stock TCPC = vendor MT6360 TCPC class (CONFIG_TCPC_CLASS, TCPC_MT6360), not TCPM; CONFIG_TYPEC_DP_ALTMODE off | OBS | scfg:1871-1877, 3994, 4006 |
| 2 | type_c_port0/displayport: 1st/2nd connection dfp_d, typec,receptacle, signal dp_v13, dfp_d pin assignments C, D, E; ufp_d empty | OBS | live.dts:8161-8175 |
| 3 | dpm_caps: attemp_discover_id, attemp_discover_cable, attemp_enter_dp_mode, local_dr_data, local_dr_power, dr_check = 0, pr_check = 0 | OBS | live.dts:8208-8219 |
| 4 | dr_check 0 = DPM_CAP_DR_CHECK_DISABLE: the vendor DPM never asks for a DR_Swap by itself, but accepts one (local_dr_data) | DER | UP01 tcpc/inc/tcpm.h:449-455, pd_dpm_reaction.c:127-145 |
| 5 | So on stock the handheld becomes DFP in front of a powered monitor only if the MONITOR asks for DR_Swap (or the monitor is unpowered and the handheld is source = DFP) | DER | 3, 4 |
| 6 | Vendor DP config prefers 4-lane C/E over D | OBS | UP01 pd_dpm_alt_mode_dp.c:261-291 |
| 7 | Vendor notifier events TCP_NOTIFY_AMA_DP_STATE (sel_config, signal, pin_assignment, polarity, active) and TCP_NOTIFY_AMA_DP_HPD_STATE (irq, state); the only consumer on stock is usb_dp.c | OBS | UP01 tcpm.h:105-107, 214; S167 strings |
| 8 | usb_dp.c on AMA_DP_STATE: crossbar conf over I2C (2/3 = 4-lane DP normal/flipped, 6/7 = USB3 + 2-lane DP), on HPD: I2C byte 4/12; every `mtk_dp_SWInterruptSet()` call is COMMENTED OUT in UP01 | OBS | UP01 dp/usb_dp.c |
| 9 | All I2C to 0x50 fails on the handheld, so stock's usb_dp does nothing but log | DER | sdmesg:5061-5088, 5472-5610; row 8 |
| 10 | DPTX probes and binds into mediatek-drm (comp_id 64, irq 182, "get phy_params fail, use default val"), dp_intf comp_id 65 | OBS | sdmesg:1553-1608, 4336-4339 |
| 11 | DPTX takes HPD from its own HW HPD interrupt (irq 0x1ae, mtk_dp_hpd_event) or from a SW call mtk_dp_SWInterruptSet(); in UP01 nothing in the TCPC path calls the SW entry | OBS | v2 mtk_dp.c:3225, 3742-3766, 3903; UP01 search (only usb_dp.c commented, pi3dpx1205azlbex.c not built, debug.c) |
| 12 | DP_TX_HPD pin function exists on GPIO18 (f1), GPIO21 (f1), GPIO100 (f4), GPIO102 (f5), GPIO109 (f4), GPIO152 (f4); GPIO18 = fan, GPIO21 = touch IRQ; no stock DT state muxes any of them to DP_TX_HPD | OBS | T28 pinctrl-mtk-mt6893.h:232/268/1054/1080/1161/1608; live.dts grep; cpufreq-fan.md; first-boot.md:613 |
| 13 | How stock DPTX gets HPD on this unit: (a) a DP_TX_HPD pin muxed by preloader/LK and driven by some part, or (b) an ODM change that calls the SW entry, or (c) it does not work. UNK | UNK | rows 8-12 |
| 14 | ODM extcon driver uses "dp-en" GPIO112 | OBS (exists) / UNK (levels) | live.dts:7718; S167 "failed to get dp_en_gpiod gpio", "%s in mtk extcon"; not in UP01 |
| 15 | D15: DP works on stock per Retroid docs + a video; not tried on this unit | EXT | FINDINGS D15 |

Fixed GPIO facts from the stock DT (OBS live.dts; pinmux 0x6e00/0x6f00/0x7000/0x7100 = GPIO110/111/112/113 func 0).
A "-" in the stock column means nothing in the stock kernel selects that state:

| Pin | Vendor role (reference design) | States in DT | Stock kernel drives |
|---|---|---|---|
| GPIO110 | fusb304 OE (enable) | "enable" = low, "disable" = low (both low: 0x226/0x227) | - |
| GPIO111 | fusb304 SEL | "sel_up" = high (orientation normal), "sel_down" = low (reverse) (0x224/0x225); usb_c_pinctrl switch_sel1 low / sel2 high (0x1fa/0x1fb) | - |
| GPIO112 | ptn36241g C2 / "dp_ext_pwr" / extcon "dp-en" | c2_active = Hi-Z input (0x222), c2_sleep = low (0x223); dp_ext_pwr_high = high (0x201) | high at 3.93 s (usbdp_pinctrl); extcon dp-en levels UNK |
| GPIO113 | ptn36241g C1 / "dp_pwr" | c1_active = high (0x220), c1_sleep = low (0x221); dp_pwr_high = high (0x200) | high at 3.93 s (usbdp_pinctrl) |

DER: the reference design states conflict on GPIO112. The redriver driver wants Hi-Z when active and the DP pinctrl
drives it high. Stock only runs the second one, so the stock levels are GPIO112 = 1 and GPIO113 = 1 from 3.93 s on.
The GPIO110/111 levels are whatever preloader/LK left (UNK). Mainline today does not touch any of the four, so
they are at the preloader/LK level there as well (DER: no T28 DT node names them).

INF (weak): pin assignment C/E puts all four SuperSpeed pairs on DP, and USB 3 is off on stock ("not_support_u3"). So
the SS pins may be wired to the DP PHY with only a fixed redriver or switch setting, and cable flip would be handled
by the DPTX itself (lane order + AUX swap). Or only one cable orientation works on stock. Stage 0 settles this.

## 2. Mainline pieces that already exist (T28)

| Piece | State | Tag | Source |
|---|---|---|---|
| TCPM + tcpci_mt6360 + mt6360_charger, connector data-role dual, power-role dual, try sink, 5 V PDOs without DATA_SWAP/DUAL_ROLE flags | in images 24/25/28, passed U15/U16/U20 | OBS | T28 mt6893-retroid-rp4pro-usbc.dtsi; FINDINGS U15-U20 |
| TCPM accepts DR_Swap when typec_caps.data == DRD (no PDO flag check); after the swap tcpm_set_roles(host) -> mtu3 host session (image 25 path) | code | OBS | tcpm.c:3997-4016, 6258-6268 |
| TCPM sends DR_Swap on sysfs data_role (needs pd_capable and SNK_READY) | code | OBS | tcpm.c:7448-7500 |
| Port altmodes from connector `altmodes { displayport { svid; vdo; } }` | code | OBS | class.c:2682-2722, tcpm.c:8967 |
| typec_displayport: HPD -> drm_connector_oob_hotplug_event(connector_fwnode); connector_fwnode = the connector's "displayport" phandle | code | OBS | altmodes/displayport.c:190, 814-818 |
| typec_displayport.ko built (CONFIG_TYPEC_DP_ALTMODE=m) but NOT in the 42-module rootfs tarball | | OBS | obj-23z/.config; obj-23z/.../typec_displayport.ko; mods/rp4pro-mods-...g71791cde83d8.tar.gz lists only tcpci_mt6360 under typec |
| MT8395 Genio (same MT6360 TCPC, TCPM, mtu3) uses DP altmode vdo 0x00001c46 with an IT5205 mux | reference | OBS | T28 mt8395-genio-common.dtsi:577-628 |
| gpio-sbu-mux: orientation-switch + mode-switch on an enable and a select GPIO (enable only in DP C/D/E) | usable for an SEL/EN part | OBS | T28 mux/gpio-sbu-mux.c; CONFIG_TYPEC_MUX_GPIO_SBU=m |
| v2 DP files present, not in the Makefile, drivers not in mtk_drm_drivers[] | | OBS | v2/Makefile; v2/mtk_drm_drv.c:6037-6071 |
| v2 match tables: "mediatek,mt6885-dp_tx" -> MTK_DISP_DPTX, "mediatek,mt6885-dp-intf" -> MTK_DP_INTF; DPTX driver matches "mediatek,dp_tx"; dp_intf driver matches mt6885 | | OBS | v2/mtk_drm_drv.c:5279, 5421; mtk_dp.c:3978; mtk_dp_intf.c:1013-1019 |
| Ext path for MT6885: OVL2_2L -> RDMA4 -> DP_INTF0; mutex mods + SOF (DPI0) + mout/sel code for it exist | | OBS | v2/mtk_drm_drv.c:1746-1754, 2656-2662, 3227; mtk_drm_ddp.c:2046-2077, 2607-2614, 7433+ |
| Component ids by alias: OVL2_2L = "ovl" 5, RDMA4 = "rdma" 4, DP_INTF0 = "dp_intf" 0, DPTX = "dptx" 0 | | OBS | v2/mtk_drm_ddp_comp.c:304-331, 394, 418, 468-469 |
| dp_intf / dp_tx DT nodes exist in mt6893.dtsi, disabled (and also in rp4pro-disabled.dtsi) | | OBS | mt6893.dtsi:4738-4760; rp4pro-disabled.dtsi |

## 3. Defects to fix for DP TX (found offline)

| # | Defect | Tag | Source | Fix |
|---|---|---|---|---|
| F1 | dp_intf clocks use another tree's numbers: `<&dispsys_config 0x2c>`, `0x35`, `<&topckgen 0x25>`, `0x7f-0x82`, `0x7e`. In our providers 44 = CLK_MM_DISP_DSC_WRAP, 53 = CLK_MM_DSI1_INTF_CLK, and topckgen 37 is not DP_SEL (120) | DER | mt6893.dtsi:4742; T28 include/dt-bindings/clock/mediatek,mt6893-clk.h:80-83, 131, 355-364 (stock live.dts uses 45/54 + UP01 TOP numbering, which matches the names) | rewrite with macros: CLK_MM_DP_INTF_MM_CLK, CLK_MM_DP_INTF_INTF_CLK, CLK_TOP_DP_SEL, CLK_TOP_TVDPLL_D2/D4/D8/D16, and "DPI_CK" = <&apmixed CLK_APMIXED_TVDPLL> (stock: TVDPLL) |
| F2 | dp_tx clock `<&scpsys 0x1b>` = MTCMOS 27 = SCP_SYS_DP_TX (stock numbering) is a no-op stub in clk-mt6893-pg.c, so nothing powers the DP_TX island. A register access with the island off can hang the bus (INF) | OBS/INF | T28 clk-mt6893-pg.c:1-25, 187-205, 262-271; UP01 mt6885-clk.h:789 |  model index 27 for real: SPM DP_TX_PWR_CON = 0x10006000 + 0x3AC, status bit 27 of PWR_STATUS (+0x16c) / PWR_STATUS_2ND (+0x170); on = PWR_ON, PWR_ON_2ND, wait both status bits, clear CLK_DIS, clear ISO, set RST_B, clear SRAM_PDN bit 8, wait bit 12 clear; no bus protection (UP01 clk-mt6885-pg.c:198, 569, 656-658, 4109-4190, 882-889) |
| F3 | dp_intf video clock: the mt6885 driver data points at the MT6983 table (apmixed compatible "mediatek,mt6983-apmixedsys", CON0 0x248 / CON1 0x24C). On MT6885/MT6893 TVDPLL is CON0 0x380 / CON1 0x384 of "mediatek,apmixed" | OBS | v2/mtk_dp_intf.c:252-263, 1001-1006; UP01 mtk_dp_intf.c:294-358; T28 clk-mt6893-apmixedsys.c:76 (tvdpll 0x380) | add an mt6885 video_clock_cfg with UP01's table (1920x1080: TVDPLL_D16, CON1 0x8216D89D, ...). Better later: clk_set_rate on tvdpll through the CCF instead of the raw write, since our apmixed driver owns that PLL |
| F4 | HAL deltas from MT6895 vs MT6885 4.19: PHY "porting from CTP" writes to 0x003C/0x0054, SSC delta tables, 0x1144/0x1244 from phy_params instead of 0x10080400, audio arrange, 0x402C toggle, efuse read stubbed (4.19 reads devinfo index 114 = 0x11C101B8) | OBS | diff UP01 mtk_dp_hal.c vs v2/mtk_dp_hal.c (113 lines) | start with 4.19 values for the PHY writes (ifdef by compatible); read the efuse word from 0x11C101B8 |
| F5 | DP ATF call: same SMC id (0xC2000523) and the same command value (DP_VIDEO_UNMUTE = 0x21) in both trees. Whether our BL31 answers it: INF yes (stock calls it: "mtk_dp_atf_call" in S167, same BL31 runs under mainline) | OBS/INF | v2/mtk_dp_hal.c:17-18, 77-90; UP01 mtk_sip_svc.h:183; v2 mtk_dp_common.h:80-84; UP01 mtk_dp_common.h:82-85 | none; log the SMC return in S3 |
| F6 | No DT aliases for ovl5/rdma4/dp_intf0/dptx0; without them mediatek_v2 maps a node to the first entry (the image 8a -EBUSY) | DER | v2/mtk_drm_ddp_comp.c alias logic; rp4pro-drm.dts:25-45 comment | add aliases |
| F7 | SIMD rule (P32): the three files hold no float type or float literal (OBS grep), and v2/Makefile no longer removes -mgeneral-regs-only (0d9a1a139). GCC fails on any FP use under that flag | OBS | v2/Makefile; grep | do NOT add CFLAGS_REMOVE for the new objects; run tools/stress/simdscan.py on the new objects as the check scripts do |

## 4. Staged plan (one image = one untested piece; smallest first)

Regression list for every image (usb-host-dp.md s9.5, images 24/25, abbreviated R):
- T0 boot + gadget, T1/T2 charger + TCPC with the Mac (sink/device, udc configured, "alert mask 0x007f").
- T3/T4 reader host attach/detach, T5 re-attach on a fresh HCD, T8 Mac again: ACM + ECM.
- T6 port not stuck (s6.1).
- Main panel unchanged: the 27 takeover line, 0 underflow storms, sway up.
- Access is Wi-Fi SSH while anything but the Mac is on the port.

PM1562 setup: always power it from its second port (Mac or charger). The handheld never powers it (s4.4).

### Stage 0 - stock capture (no flash; owner, read-only on stock Android with root)

Goal: settle D15 on this unit, and record what stock does with roles, HPD and pins.
- On stock, Magisk root, adb shell: `dmesg -c > /dev/null`.
  - Plug the PM1562 (powered from its other port). Picture? Then `dmesg > /sdcard/dp-n.txt`.
  - `cat /sys/devices/platform/*pinctrl*/mt_gpio > /sdcard/gpio-n.txt` (vendor 4.19 GPIO dump: mode, dir, level per
    pin; the path is UNK, else `find /sys -name mt_gpio`).
  - Unplug; flip the cable; repeat (dp-r, gpio-r). Also once with nothing attached (gpio-0).
- Record: picture yes/no per orientation; does the handheld charge from the monitor.
- Read from the captures:
  - pd_dbg_info lines: who sent DR_Swap; DP config = pin C/D/E; polarity.
  - "[USB_DP]... Force connect / hpd=" and "[DPTX] HPD_CON / HPD_CON_ISR / Link Training / LinkRate:..., LaneCount".
  - In gpio-*: GPIO110-113 levels per state, and which of GPIO100/102/109/152 is in DP_TX_HPD mode (f4/f5) with
    what level.
- Pass line: a capture set for both orientations. Its answers decide S2 (which pins, if any, must move with
  orientation) and S4 (HW HPD pin or SW HPD).
- Optional offline (no device): disassemble stock `chg_tcp_notifier_call` (usb_dp) and the ODM extcon function that
  uses "dp_en_gpiod". Does either call mtk_dp_SWInterruptSet / mtk_dp_aux_swap_enable, and what does it write to
  GPIO112? Needs vmlinux-to-elf on dumps/fw167/boot_a.bin (the method of poweroff.md). Installing it was refused in
  this session; owner approval needed.

### Stage 1a - DR swap on image 28 as is (no build, no flash)

Untested piece: TCPM DR_Swap + a host session with the PM1562 as partner (existing code, never run).
- Load mt6360_charger, tcpci_mt6360 as in s8.5. Unplug the Mac, plug the powered PM1562.
- `snap D1; st`: sink + PD contract (SNK_READY). Note whether the PM1562 sends DR_Swap by itself (log
  "DR_SWAP_ACCEPT"). If it stays device: `echo host > /sys/class/typec/port0/data_role; sleep 3; snap; st; hc`.
- Pass line: data_role `[host] device`, power_role `source [sink]`, "set role : host", "xHCI host registered", any hub
  of the monitor enumerates (`lsusb -t`) or the bus is empty; tcpm log shows "Discover Identity" ACK from the partner
  and its SVIDs (ff01 expected). Unplug: role device, T6 + Mac (R T8).
- If the PM1562 rejects DR_Swap (log REJECT/NOT_SUPPORTED), S5 becomes necessary (DATA_SWAP flag), or test with the
  PM1562 unpowered later (handheld = source = DFP; power limits s4.4).

### Stage 1 (image S1) - typec: port DP altmode + typec_displayport

Untested piece: the port altmode and the typec_displayport state machine (Enter Mode, Status Update, Configure,
Attention).
- DT (mt6893-retroid-rp4pro-usbc.dtsi, connector node only):
  ```
  altmodes {
          displayport {
                  svid = /bits/ 16 <0xff01>;
                  vdo = <0x00001c46>;  /* DFP_D, DP1.3 signalling, receptacle, DFP_D pins C|D|E (stock) */
          };
  };
  ```
  - DER: 0x1c46 = capability 2 (DFP_D) | signalling bit 2 | DP_CAP_RECEPTACLE bit 6 | pins (C|D|E = 0x1c) << 8
    (typec_dp.h:68-84). That is exactly stock's displayport node and Genio's value.
  - PDO flags unchanged. No "displayport" phandle yet, no mux.
- Modules: add drivers/usb/typec/altmodes/typec_displayport.ko to the rootfs set (manual load, as the TCPC). Kernel
  code: none. Size: dtb grows by under 100 bytes.
- Verified: binding and property names (class.c, typec_dp.h), TCPM accepts DR_Swap.
- Assumed: the PM1562 exposes SVID ff01 with UFP_D pins C/D/E (normal for a monitor, UNK for this one); a Mac
  that sends Discover SVIDs to the handheld (now answered with ff01) does not try to enter it (our VDO is DFP_D only,
  a Mac is DFP_D, so no UFP_D match: INF).
- Test: R first (T2, T6, T8 with the Mac are the gadget safety check). Then `modprobe typec_displayport`, stage 1a
  steps, then:
  - `ls /sys/class/typec/port0-partner/` -> `port0-partner.0` with svid ff01;
  - `cat .../port0-partner.0/displayport/{configuration,pin_assignment,hpd}`;
  - tcpm log: Enter Mode ACK, DP Status Update, DP Configure ACK.
- Pass line: configuration `source`, pin_assignment shows `[C]` (or `[D]`) bracketed, hpd `1` within 2 s with the
  monitor on; the monitor shows "no signal" (no DP TX yet); unplug -> partner gone, role device, R T6/T8 pass.

### Stage 2 (image S2) - lane switch / redriver pins and HPD pin to the stock levels

Untested piece: the GPIO112/113 levels (and GPIO110/111 + an HPD pin mux if stage 0 shows stock moving them).
Minimal version from the facts we already have:
- DT: a pinctrl default state that drives GPIO113 high and GPIO112 high at boot, the exact stock usbdp_pinctrl result.
  Put it on a consumer that is always probed (e.g. a `pinctrl-0` default on the usb-c connector's parent, or a
  gpio-hog `output-high` on &pio for 112 and 113). Do NOT drive GPIO110/111 unless stage 0 shows stock changing
  them.
- If stage 0 shows GPIO111 following cable orientation: describe it as an orientation switch. Use gpio-sbu-mux
  (`compatible = "onnn,fsusb43l10x", "gpio-sbu-mux"`: binding-compatible but semantically an SS switch, local only),
  with `select-gpios = <&pio 111 GPIO_ACTIVE_HIGH>` (normal = high = stock "sel_up", reverse = low) and
  `enable-gpios = <&pio 110 GPIO_ACTIVE_LOW>` (stock "enable" = low), linked from the connector by an
  `orientation-switch` / `mode-switch` graph port. Caveat (DER, gpio-sbu-mux.c): it only enables in DP C/D/E and
  drives enable low otherwise. With an active-low OE that means "off" in USB mode, which is harmless with USB 3 off.
  If stage 0 shows anything more than SEL/EN, it is a new ~100-line typec_switch + typec_mux driver (pattern
  ptn36241g.c/fusb304.c, pinctrl states, mainline typec_switch_register/typec_mux_register).
- If stage 0 shows a DP_TX_HPD pin muxed on stock (GPIO100/102/109/152 in f4/f5): add that pinmux to a dp_tx
  pinctrl default state here. Its effect only shows in S3/S4.
- Verified: pin numbers and stock states (live.dts); no stock driver moves GPIO110/111 (scfg, S167).
- Assumed: GPIO112/113 high are harmless to USB 2 host/device (they set the SS redriver configuration only, INF);
  what drives "dp-en" on stock (UNK, row 14).
- Test: R (host + gadget unchanged). Plus a read-only `cat /sys/kernel/debug/pinctrl/*/pinconf-pins` or
  `/sys/kernel/debug/gpio` for 110-113 (and the HPD pin), unplugged and with the PM1562 in both orientations
  (S1 steps).
- Pass line: levels equal stage 0's stock capture in every state; R passes.

### Stage 3 (image S3) - DP TX + second pipeline present, no HPD hookup

Untested piece: the vendor DPTX/dp_intf driver on MT6893 with the DP_TX island powered and the ext CRTC created.
HPD stays unconnected, so the link never trains in this image (separates "driver + power + pipeline" from "link").
- Kernel files:
  1. v2/Makefile: add `mtk_dp.o mtk_dp_hal.o mtk_dp_intf.o` to mediatek-drm-y, and mtk_dp_debug.o only if the link
     needs it. No HDCP objects (DPTX_HDCP_ENABLE stays undefined: mtk_dp.c:41-44). No CFLAGS_REMOVE (F7).
  2. v2/mtk_drm_drv.c mtk_drm_drivers[]: add `&mtk_dp_tx_driver, &mtk_dp_intf_driver`. They are defined in mtk_dp.c:3983
     and mtk_dp_intf.c:1020 but declared in no header (OBS git grep), so add `extern struct platform_driver ...;` to
     v2/mtk_drm_drv.h.
  3. v2/mtk_dp_intf.c: MT6885 video clock config (F3).
  4. v2/mtk_dp_hal.c: MT6885 PHY values / efuse (F4), guarded by compatible.
  5. drivers/clk/mediatek/clk-mt6893-pg.c: real MTCMOS 27 = DP_TX (F2).
- DT (rp4pro-drm.dts or a new mt6893-retroid-rp4pro-dp.dtsi included after the disabled list):
  - `&dp_tx` and `&dp_intf` status okay, dp_intf clocks fixed (F1);
  - `&disp_ovl2_2l` and `&disp_rdma4` status okay;
  - aliases ovl5 = &disp_ovl2_2l, rdma4 = &disp_rdma4, dp_intf0 = &dp_intf, dptx0 = &dp_tx (F6).
  - Leave dp_intf's `phys = <&dp_tx>`: the vendor driver does not use it (stock logs "could not get #phy-cells",
    sdmesg:382).
- Verified: register map, mutex/mout tables, comp ids, SMC id, MTCMOS sequence, clock names (sources in s2/s3).
- Assumed: ext CRTC creation does not disturb CRTC0's LK takeover (image 27 code runs only for CRTC0); BL31 answers
  the DP SMC; the TVDPLL write does not fight our apmixed driver.
- Size: three objects; INF about 150-250 KiB compressed. Image-28.gz is 17.9 MB (17879861 B) and
  boot-rp4pro-28.img is 18.1 MB against the 25 MiB (26214400 B) kernel+ramdisk limit, so headroom is about 8 MB.
- Test (monitor NOT attached first):
  - `dmesg | grep -E 'DPTX|dp_intf|crtc'`: "[DPTX] comp_id ..., irq ...", "reg and clock get success", "bound
    14800000.dp_tx", "bound 14125000.dp_intf".
  - `cat /sys/kernel/debug/clk/clk_summary | grep -iE 'dp|tvdpll'`; `ls /sys/class/drm/` shows card0-DP-1 (or the
    vendor connector name) "disconnected".
  - Read-only SPM check: `busybox devmem 0x1000616c 32` bit 27 = 1 once the driver holds the island.
- Pass line: R passes (main panel unchanged, 0 storms in 3 boots, sway up), DP connector present and
  "disconnected", no SError/hang, no new underflow lines. Plugging the PM1562 still gives S1's pass (hpd 1 in typec
  sysfs, DRM connector stays disconnected: expected in S3).

### Stage 4 (image S4) - HPD and orientation glue = first picture

Untested piece: typec HPD -> DPTX, and orientation -> AUX swap.
- Kernel (v2/mtk_dp.c, about 60 lines):
  - set `mtk_dp->conn.fwnode = dev_fwnode(dev)` before drm_connector_init, and add `.oob_hotplug_event` to the
    connector funcs. It maps connected -> mtk_dp_SWInterruptSet(HPD_CONNECT), disconnected -> HPD_DISCONNECT, and the
    typec irq_hpd -> HPD_INT_EVNET (the existing SW entry, mtk_dp.c:3742-3766).
  - Register the DPTX as a typec orientation switch (typec_switch_register, fwnode = dp_tx node). REVERSE ->
    mtk_dp_aux_swap_enable(true), else false (mtk_dp.c:3735-3740; applied at mtk_dp.c:2482).
  - If stage 0 shows a lane remap is needed for flip: extend with the HAL lane-mapping register. UNK which register;
    PN swap alone (mhal_DPTx_DataLanePNSwap) is not a lane-order swap.
- DT: connector `displayport = <&dp_tx>;` (displayport.c:814-816). dp_tx gets `orientation-switch;` and a port
  linked from the connector's graph (alongside S2's switch if any; typec_switch_get handles several).
- Verified: oob_hotplug plumbing in DRM and typec (drm_connector.c:3687-3697, displayport.c:190).
- Assumed: SW HPD alone is enough for the MT6885 DPTX to train (stock HPD path UNK, row 13); AUX swap is the only
  flip handling needed (UNK until stage 0).
- Test: S1 steps with the PM1562 in normal orientation, then:
  - `dmesg | grep DPTX`: HPD_CON, "CR Training Success", "EQ Training...", "LinkRate:0x.., LaneCount:..", EDID
    Manufacturer ID / Product Code;
  - `cat /sys/class/drm/*DP*/status` = connected; `cat /sys/class/drm/*DP*/modes`;
  - `swaymsg -t get_outputs` shows the second output; set a mode with
    `swaymsg output DP-1 mode 1920x1080@60Hz pos 1080 0` (name as listed).
  - Flip the cable, repeat. Unplug: connector disconnected, typec partner gone, R T6 + T8.
- Pass line: a picture on the PM1562 in both orientations (or in one, with stage 0 showing stock is the same), link
  trained at the reported rate/lanes, unplug clean, main panel and R unaffected.

### Stage 5 (optional image) - PDO flags

Only if the PM1562 rejects or never sends DR_Swap (stage 1a/S1): add `PDO_FIXED_DATA_SWAP | PDO_FIXED_DUAL_ROLE` to
sink-pdos and source-pdos (as Genio). Untested piece: a Mac seeing the DRD bits.
- Test: R with the Mac, 5 replugs. Pass line: always sink/device and gadget configured, never "DR_SWAP" in the log.
- Partner requests become possible, so keep the S1 pass as the gate.

### Userspace (no image)

sway output config for DP-1 (mode, position, scale); the vendor driver's fixed mode list (v2 mtk_dp.c:65 has
1920x1080 first) limits modes; PM1562 1080x1920 portrait panel EDID UNK.

## 5. Risks

- Mac gadget safety and data swap:
  - S1 makes TCPM answer Discover SVIDs with ff01 (previously no altmodes).
  - S5 would advertise DRD.
  - TCPM already accepts a partner's DR_Swap today (data-role dual), and the Mac has never sent one in images 24/25/28
    (OBS: U15, U16, U20 all ended sink/device).
  - Gate every image on R T2/T6/T8. Mitigation as before: modules load by hand, a reboot restores, and the busybox
    stage never loads TCPM.
- DR swap puts the handheld into a host session against the monitor (image 25 HCD register/unregister path). The
  PM1562's hub behavior is UNK, and so is the xHCI with no device. Covered by image 25's tests, but not with this
  partner.
- DP_TX island and a bus hang (F2): S3 must power the island before any 0x14800000 access. If our stub stays, the
  probe's first register read may hang a CPU (INF). The devmem read of PWR_STATUS before/after is the guard.
- Second pipeline vs LK takeover (display-adopt.md): the ext path uses OVL2_2L/RDMA4 (not in LK's path) and mutex 1
  (INF), but mmsys mout/sel writes on shared registers happen under the live CRTC0 stream. Watch the underflow count
  in S3.
- TVDPLL is written raw by the vendor code behind the CCF (F3). A CCF disable_unused could stop it, but
  clk_ignore_unused is on the cmdline (display-adopt.md 1.3).
- Size: 25 MiB kernel+ramdisk limit, about 8 MB free; DP adds well under 1 MB (INF).
- Power draw: in front of a powered monitor the handheld is a sink (it charges or holds). DPTX + TVDPLL + a second
  OVL/RDMA path add load (UNK mW). Never let the handheld source VBUS to the PM1562 in these stages: power the monitor
  from its second port (s4.4 limits: 5 V 1 A advertised, OTG OC 3 A).
- SIMD (P32): new objects in mediatek_v2 must stay -mgeneral-regs-only; check with simdscan.py (F7).
- s2idle with a DP sink attached: not covered.

## 6. Unknowns (each with the step that settles it)

| # | Unknown | Settled by |
|---|---|---|
| X1 | Does DP work on this unit on stock, in which orientations (D15) | stage 0 |
| X2 | Who asks for DR_Swap with the PM1562 (monitor or nobody) | stage 0 (pd_dbg_info), stage 1a |
| X3 | How stock DPTX gets HPD: HW pin (which GPIO) or an ODM SW call | stage 0 (mt_gpio mode of 100/102/109/152, DPTX log "HPD_CON_ISR" vs "Force connect"); disassembly |
| X4 | What carries/swaps the SS lanes; whether GPIO110/111 ever move on stock | stage 0 mt_gpio per orientation |
| X5 | GPIO112 "dp-en" timing in the ODM extcon | stage 0 mt_gpio; disassembly |
| X6 | MT6893 DPTX PHY efuse value (0x11C101B8) | read-only devmem on mainline before S3 |
| X7 | BL31 answers MTK_SIP_DP_CONTROL | S3 log of the SMC return |
| X8 | PM1562 SVID/pin assignments, hub, EDID (1080x1920 panel, mode list) | stage 1a/S1 sysfs, S4 EDID |

## 7. Number of steps

- 0 builds before the first image: stage 0 (stock capture) + stage 1a (test on image 28).
- 4 images in order: S1 (DT + module), S2 (pin levels; may be a no-op DT change if stage 0 shows stock is static),
  S3 (DP TX + power + pipeline), S4 (HPD + orientation) = first picture.
- +1 optional image S5 (PDO flags), and one more S4 iteration if flip needs a DPTX lane remap.
