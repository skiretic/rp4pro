# RP4 Pro native display bring-up (DRM pipeline + DSI + panel driver)

Date: 2026-12-02. No device was touched. Kernel tree work is on a separate worktree:
/Volumes/rp4build/wt-display, branch `rp4pro-display` (from `rp4pro-boot` d14df5bcb), build dir
/Volumes/rp4build/out-display. Nothing pushed. Patches: kernel/display/ in this repo.

Tags: OBS = seen in a file/log (source given), DER = computed from OBS, INF = inference (with the check
that confirms it), UNK = open. "dtsi" = arch/arm64/boot/dts/mediatek/mt6893.dtsi, "v2" =
drivers/gpu/drm/mediatek/mediatek_v2/, "LK log" = LK text in dumps/fw167-adb/expdb.img (byte offsets).

## 1. What chopin does, and what we reuse

| # | Tag | Finding | Source |
|---|---|---|---|
| C1 | OBS | chopin runs the vendor MediaTek display stack. chopin_defconfig: DRM_MEDIATEK=y, DRM_MEDIATEK_V2=y (the whole v2 Makefile; Makefile.chopin/Kconfig.chopin are not referenced), MTK_MMSYS=y, MTK_MML=y, DRM_PANEL_K10A_36_02_0A=y; cmdline iommu.passthrough=1 clk_ignore_unused pd_ignore_unused regulator_ignore_unused. The BUILT chopin kernel (out-chopin/.config) additionally has MTK_CMDQ_MBOX_EXT=y (vendor GCE mailbox, default y with V2), MTK_IOMMU=y and MTK_SMI=y (selected by MTK_IOMMU) despite the defconfig comment | arch/arm64/configs/chopin_defconfig:90,989-995; /Volumes/rp4build/out-chopin/.config; drivers/misc/mediatek/Kconfig:4-7 |
| C1b | OBS | Without MTK_CMDQ_MBOX_EXT the v2 + mml objects do not link (cmdq_pkt_*, cmdq_util_* undefined: first stage-B build); with it, v2 defines MTK_DRM_CMDQ_ASYNC / CONFIG_MTK_DISPLAY_CMDQ, i.e. it programs the pipe through GCE | out-display/build.log (run 1); v2/mtk_drm_drv.h:44-48 |
| C1c | DER | chopin's MTK_IOMMU/MTK_SMI bind nothing: iommu0 is "mediatek,iommu_v0" (mtk_iommu matches "mediatek,mt6893-iommu-mm"), the SMI nodes are "mediatek,smi_larb*"/"mediatek,mt6873-smi-*" (mtk-smi matches "mediatek,mt6893-smi-*") | dtsi:2582-2592,4638-4680,6262-6290; drivers/iommu/mtk_iommu.c:1906; drivers/memory/mtk-smi.c:553,848 |
| C2 | OBS | v2 adopts LK's display state: CONFIG_MTK_DISP_NO_LK deliberately NOT defined (chopin note: with it on, full init ran and the screen stayed black). DSI0 probe takes the engine/digital clocks, powers the PHY and sets output_en=true, clk_refcnt=1 ("Assume DSI0 enable already in LK"); CRTC 0 is treated as enabled from LK | v2/mtk_drm_drv.h:24-42; v2/mtk_dsi.c:9007-9030; v2/mtk_drm_drv.c:1023-1033 |
| C3 | OBS | Because output_en is already true, the first DSI enable takes the "dsi is initialized" branch and does not call drm_panel_prepare(); later enables call drm_panel_prepare()/enable(), disables call drm_panel_disable()/unprepare() (the core helpers, so the panel core's prepared/enabled flags apply) | v2/mtk_dsi.c:2900-2935,3215-3245 |
| C4 | OBS | chopin's panel driver (panel-k10a-bringup.c, compatible "l16_36_02_0b_dsc_vdo,lcm") registers MTK panel params via mtk_panel_ext_create(), marks itself prepared at probe, DT: &dsi0 { panel@0 {...; port { panel_in } }; ports { port { dsi_out } } } | drivers/gpu/drm/panel/panel-k10a-bringup.c:1395-1560; mt6893-xiaomi-chopin.dts:3434-3500 |
| C5 | OBS | v2 DSI takes the link rate from the panel ext params: data_rate, else pll_clk*2, else computed from the mode; without ext params the PS programming is skipped | v2/mtk_dsi.c:926-960,1470-1480 |
| C6 | OBS | v2 resolves the panel from the DSI node's first of_graph endpoint, on demand (panel registers after DSI probe) | v2/mtk_dsi.c:3422-3470 |
| C7 | OBS | v2 MT6885/6893 main path: OVL0_2L, OVL0, OVL0_VIRTUAL0, RDMA0, RDMA0_VIRTUAL0, COLOR0, CCORR0, AAL0, GAMMA0, POSTMASK0, DITHER0, DSI0, PWM0; dispsys_config matches mt6885_mmsys_driver_data | v2/mtk_drm_drv.c:1707-1714,3225-3236,5987-5990 |
| C8 | OBS | v2 treats PWM0 as a register-less component (regs NULL), so pwm-mtk-disp can own disp_pwm0 alongside v2 | v2/mtk_drm_ddp_comp.c:778-783 |
| C9 | OBS | v2 removes conflicting firmware framebuffers (simplefb) when it binds: aperture_remove_all_conflicting_devices("mediatekdrmfb") | v2/mtk_drm_drv.c:5794 |
| C10 | OBS | mtk-mmsys (mainline driver, "mediatek,mt6893-mmsys") registers the MM clock gates (clk-mt6893-mm) and creates the "mediatek-drm" child bound to the dispsys_config node; its probe writes no register | drivers/soc/mediatek/mtk-mmsys.c:395-500 |
| C11 | OBS | dsi0/mipi_tx in the dtsi use the mt6873 compatibles; stock RP4 uses "mediatek,mt6885-dsi" / "mediatek,mt6885-mipi-tx". In v2 the mipitx data are identical; the DSI data differ in need_bypass_shadow/need_wait_fifo (true on mt6873) and max_vfp | dtsi:4369-4385,4762-4770; live.dts:1226-1231,7610-7612; v2/mtk_dsi.c:8659-8740 |

Reused as is: the v2 stack and its mmsys/mutex/path code, the chopin config set (C1), the dtsi display
nodes, the DT panel/port layout (C4), the adopt-LK-state model (C2). Ours: panel driver, panel rails,
disp_pwm fix + pwm-backlight, DT variant, Kconfig embed switch.

## 2. Panel driver: drivers/gpu/drm/panel/panel-retroid-rp4pro.c

- Compatible "retroid,rp4pro-panel". UNK: the controller (ID 68 52 02, FF 30 52 0n paging; LK name
  fc11339_wuxga_7) could not be matched to a public part, so the name is board-specific (panel-nt36672a.md 0).
- OBS (panel-nt36672a.md 1-4): init table (137 writes, <=0xAF DCS / >0xAF generic, then 0x11 +120 ms,
  0x29 +20 ms), off (0x28 50 ms, 0x10 50 ms), reset H20/L50/H20, rails vdd18 -> 20 ms -> ENP, ENN -> 20 ms,
  3 lanes, RGB888, flags 0xa01, mode 74927 kHz h 750/824/827/901 v 1334/1363/1367/1384, pll_clk 312.
  All copied 1:1; the table in the driver was checked against the doc listing.
- DER: 4.19 flag 0xa01 = MIPI_DSI_MODE_VIDEO | BIT(9) | MIPI_DSI_MODE_LPM; BIT(9) is mainline
  MIPI_DSI_MODE_NO_EOT_PACKET (include/drm/drm_mipi_dsi.h:134). The v2 DSI ignores EOT/LPM flags; only
  BURST/SYNC_PULSE matter (v2/mtk_dsi.c:1343-1346) -> sync-event video mode as stock.
- Supplies (regulator API, all from DT): vci (vdd28, GPIO13), vddi (vdd18, GPIO14), vsp (ENP, GPIO27),
  vsn (ENN, GPIO28); reset-gpios GPIO42 ACTIVE_LOW. GPIO22 (MCU power) is NOT touched: it belongs to the
  gamepad driver (power-gpios) - INF from panel-nt36672a.md 2 (stock drops it 125 jiffies after screen off).
- Handoff: reset requested GPIOD_ASIS; if the line is an output and deasserted, the panel is adopted:
  one reference on every supply, panel.prepared = panel.enabled = true. DER (C3): the first blank then runs
  our unprepare (0x28/0x10/reset/rails off) and the next unblank runs the full init; without this the
  first blank would be skipped by the panel core ("Skipping unprepare") and leave the panel lit.
- v2 glue (only if CONFIG_DRM_MEDIATEK_V2): mtk_panel_ext_create() with pll_clk = 312 (stock params,
  DER 624 Mbps/lane >= 599 needed), physical 58.5 x 103.9 mm.
- INF: physical size. Stock reports 64 x 129 mm (vendor placeholder, 5.7"); a 4.7" 750x1334 active area
  is ~58.5 x 103.9 mm. Confirm with a ruler.
- DER: rotation = <90> -> DRM_MODE_PANEL_ORIENTATION_RIGHT_UP -> DRM_MODE_ROTATE_270 -> FB_ROTATE_CW,
  i.e. the same as the fbcon=rotate:1 that gave correct landscape in run 4 (M10)
  (drm_of.c:237-258, drm_client_modeset.c:975-979, drm_fb_helper.c:1686-1693).
- Not done: DCS 0x04 ID read (stock does it for logging only; skipped to avoid a DSI read through v2 at
  prepare), DCS 0x51 backlight (stock has lcm_setbacklight_cmdq, but the DT backlight is disp_pwm0).

## 3. Bias, rails, backlight

| # | Tag | Finding | Source |
|---|---|---|---|
| B1 | OBS | Stock never writes the OCP2131 (i2c6 0x3e): only reads regs 0-3 (0x0f 0x0f 0x00 0x13); bias = GPIO27/28 | panel-nt36672a.md 1 |
| B2 | DER | So no regulator driver for OCP2131: four regulator-fixed with enable GPIOs (13, 14, 27, 28) reproduce stock exactly. A TPS65132-style driver would only matter to change +-5.5 V (INF coding) | B1 |
| B3 | DER | regulator-boot-on is mandatory on these: regulator-fixed requests its GPIO OUT_LOW otherwise and would cut the panel LK left on; vdd28 is also always-on (stock never switches it) | drivers/regulator/fixed.c behaviour; panel-nt36672a.md 1 |
| B4 | OBS | Stock backlight: pwmleds pwms = <&disp_pwm 0 0x99d9> (39385 ns), max 255; disp_pwm compatible "mediatek,mt6885-disp-pwm" | live.dts:6667-6673,10152-10159 |
| B5 | OBS | Stock pwm-mtk-disp match data for mt6885 (= mt6779): enable BIT(0), con0 0x18, con0_sel 0, con1 0x1c, has_commit 1, commit 0x0c, mask 1, no bls_debug. Struct layout confirmed by decoding mt2701/mt8173 entries, which equal mainline | stock vmlinux.elf of_device_id @file 0x11276b8, data VA 0xffffff80091a7af0 |
| B6 | OBS | LK writes the same layout: CON_0 0x1100e018, CON_1 0x1100e01c, commit 0x1100e00c pulses 1/0, EN 0x1100e000; at boot logo: level 255 -> CON_1 = 0x03ff03ff, EN = 1. Readback after commit shows CON_0/CON_1 = 0 | LK log @132181640 (and lines around it) |
| B7 | OBS/DER | LK sets disp_pwm_sel = parent 0 (CLK_CFG_9 bits 18:16 cleared, update bit 7) = clk26m (clk-mt6893-topckgen.c:432-438,712-713); DER 26 MHz / 1024 = 39385 ns = the stock DT period | LK log @132157173 |
| B8 | OBS | Mainline pwm-mtk-disp has no MT6885 entry; mt8183 data differs (no commit, bls_debug 0x80) | drivers/pwm/pwm-mtk-disp.c |
| B9 | DER | The dtsi disp_pwm clocks (infracfg_ao 0x37, topckgen 0x27/0x8a) are CLK_INFRA_AO_SPI5 / CLK_TOP_UNIVPLL_192M_D4 / CLK_TOP_DPMAIF_MAIN_SEL in this tree's header; the right ones are CLK_INFRA_AO_DISP_PWM (38) and CLK_TOP_DISP_PWM_SEL (122) | include/dt-bindings/clock/mediatek,mt6893-clk.h; dtsi:4228-4236 |
| B10 | DER | pwm-mtk-disp get_state() enables then disables its clocks; on a PWM LK left running that gates infra_ao_disp_pwm until the first apply() (backlight blink, longer if pwm_bl is a module). Patched: keep the clocks when found enabled. Also: get_state() cannot recover the duty (B6 readback 0), so pwm-backlight's default-brightness-level decides the first level -> 255 = LK's | pwm-mtk-disp.c:172-225 |

## 4. Handoff risks (LK leaves the panel on; DRM takes over)

| # | Tag | Risk | Assessment / mitigation |
|---|---|---|---|
| R1 | OBS | Power domains | Our image disables only the mainline power-controller, which models audio alone (dtsi:6192-6206). The display MTCMOS is `<&scpsys 0x14>`, a no-op placeholder clock in clk-mt6893-pg (enable returns 0, is_enabled 1; only MFG indices 2-8 write SPM) (clk-mt6893-pg.c:1-21,52-125,137-190). DER: nothing in stage A or B can power the DIS domain down or re-sequence it; the kernel relies on LK's power-on. Consequence: no real runtime PM of the display (fine for now). |
| R2 | OBS/DER | IOMMU / M4U | LK: "ddp path m4u off" (LK log @132159913, @132888891) -> larbs in PA mode. iommu0 is "mediatek,iommu_v0" (dtsi:2582-2592); mainline mtk_iommu matches only "mediatek,mt6893-iommu-mm" (drivers/iommu/mtk_iommu.c:1906), so even chopin's MTK_IOMMU=y binds nothing. Keep iommu0 disabled (our -disabled.dtsi) so of_iommu does not defer the OVL/RDMA probes; DMA then uses CMA physical buffers (CMA_SIZE_MBYTES=256). INF: works because larb MMU_EN stays 0; check: SMI larb0 0x14118000 + 0x380 + 4*port (SMI_LARB_NONSEC_CON, F_MMU_EN bit0, drivers/memory/mtk-smi.c:81-82) = 0 via devmem. |
| R3 | OBS | SMI / larb | No SMI driver binds (C1c); v2 tolerates missing larb devices (v2/mtk_drm_ddp_comp.c:620-655, v2/mtk_drm_drv.c:5450-5475). The dtsi "smi_larb0@14003000" alias nodes overlap disp_rdma0 - keep them disabled. |
| R3b | DER | GCE | GCE is live in stage B (C1b): gce_mbox/gce_mbox_m enabled (our first-boot tree disables them). The dtsi GCE clocks (infracfg_ao 0xa/0xb/0x1b) are CLK_INFRA_AO_PWM1/PWM2/CPUM in this tree's header; the stage-B tree uses CLK_INFRA_AO_GCE/GCE2/GCE_26M (2/3/19) instead (chopin runs with the wrong ones, saved by clk_ignore_unused + LK leaving the gates open: INF). |
| R4 | OBS | Clocks | MM gates come from clk-mt6893-mm, registered only when MTK_MMSYS=y (stage B). clk_ignore_unused stays on the cmdline (as chopin), so gates LK opened are not closed at late_init. v2 takes its own references at probe (C2). disp_pwm: B9/B10. |
| R5 | OBS/INF | Path difference | LK's path inserts MDP_AAL4 between CCORR0 and AAL0 (LK log @132173808: "connect in_s ccorr0 to mdp_aal4"); v2's main path is CCORR0 -> AAL0 (C7), mdp_aal4 is disabled in the dtsi. INF: v2 re-muxes on its first full path config; same situation as chopin (same SoC, same v2 path). Watch for a frozen/black frame after the first commit. |
| R6 | OBS | LK framebuffer | Our tree has no "atag,videolfb" (LK's tree is replaced, as on chopin), so v2's mtk_drm_lcm_is_connect() is false: no ESD/TE waits, and v2 never frees the LK fb (mblock-18 stays reserved) (v2/mtk_drm_drv.c:1084-1105, v2/mtk_drm_crtc.c:3317-3323,6166). Stock's tree has it (live.dts:8045). |
| R7 | DER | Panel power rails | B3 (boot-on) + panel adopt (section 2). If the reset line is not read back as a driven-high output, the driver assumes "off" and the first unblank runs a full reset + init on a live panel: a visible re-init, not a failure. |
| R8 | OBS | Vendor ESD pinctrl | dispsys_config carries chopin pinctrl states for GPIO42 (lcm_rst) and a DSI TE pin, used by v2's ESD path (v2/mtk_disp_recovery.c:385-398). Deleted in the stage-B tree. |
| R9 | INF | DSI compat | chopin-proven mt6873 data vs stock mt6885 (C11). Start with mt6873 (proven with this exact driver code on this die); fall back to "mediatek,mt6885-dsi" if the link fails. |
| R10 | INF | Link rate | LK runs BURST mode, PLL 312, cont clock, ssc off; stock kernel non-burst with pll_clk 312 (panel-nt36672a.md 4). The v2 driver keeps LK's DSI programming until the first re-enable, so a wrong rate only shows after the first blank/unblank. |
| R11 | OBS | Logstore console | drivers/misc/mtk-logstore-console.c only writes framebuffer memory (stripes, overlay clear), not OVL/DSI registers; harmless in both stages. |
| R12 | UNK | Suspend | v2 suspend/resume on chopin needed fixes (v2/mtk_drm_drv.c:5950-5966, mtk_dsi.c:2497-2545); out of scope until the panel blanks/unblanks reliably. |

## 5. Staged plan

Stage A - backlight only, on top of the current simplefb image (note: the image uses fbdev simplefb,
CONFIG_FB_SIMPLE=y; SIMPLEDRM is off).
- DT: mt6893-retroid-rp4pro-backlight.dtsi (included by mt6893-retroid-rp4pro.dts): disp_pwm with the
  mt6885 compatible and the right clocks, pwm-backlight node (39385 ns, 0..255, default 255). Every other
  display node stays disabled; LK's pipe is not touched.
- Driver: pwm-mtk-disp MT6885 data + keep-clocks-when-running. defconfig: PWM_MTK_DISP=y, BACKLIGHT_PWM=y
  (no module loading needed).
- Test (owner): /sys/class/backlight/backlight/{max_brightness,brightness}; echo 0, 64, 255 -> visible
  dimming; `devmem 0x1100e01c` follows ((level*1023/255)<<16 | 0x3ff). Expect no change at boot.
- Done when: brightness changes, no blink at probe, console unaffected.

Stage B - full DRM pipeline replacing simplefb.
- Build: `make rp4pro_defconfig rp4pro_drm.config` (DRM_MEDIATEK, DRM_MEDIATEK_V2, MTK_MMSYS, MTK_MML,
  MTK_CMDQ_MBOX_EXT, DRM_PANEL_RETROID_RP4PRO, MT6893_EMBEDDED_DTB_RP4PRO_DRM). The embedded tree becomes
  mt6893-retroid-rp4pro-drm.dts: stage A + pipeline nodes (ovl0, ovl0_2l, rdma0, wdma0, color0, ccorr0,
  aal0, gamma0, dither0, postmask0, mutex0, mipi_tx0, dsi0, gce_mbox, gce_mbox_m) + panel@0 + four rail
  regulators. iommu0, SMI, power-controller stay disabled. Keep simplefb in the tree: v2 removes it when it binds (C9);
  if v2 fails, the console stays on simplefb.
- B1: first boot. Expect in dmesg: mediatek-drm bind, "panel left on by the bootloader, adopted",
  fbcon switching to the DRM fb, picture continuous (LK fb -> CMA fb). Check `cat /sys/class/drm/*/modes`
  = 750x1334, backlight under /sys/class/backlight.
- B2: blank/unblank (`echo 1 > /sys/class/graphics/fb0/blank`, then 0): exercises our unprepare/prepare
  (init table over v2's DSI). If black after unblank: R9 compat fallback, then R10 (try MIPI_DSI_MODE_VIDEO_BURST
  as LK, or data_rate), then compare DSI regs 0x1400e000.. against an LK-state dump taken in B1.
- B3: vsync: `modetest -v` / kmscube page flips at ~60.09 Hz.
- Rollback for every step: the boot_a image of stage A (BROM path, M7).

## 6. Files

| File (worktree) | What |
|---|---|
| drivers/gpu/drm/panel/panel-retroid-rp4pro.c (+Kconfig/Makefile) | panel driver |
| drivers/pwm/pwm-mtk-disp.c | MT6885 data, keep clocks of a running PWM |
| arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-backlight.dtsi | stage A |
| arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm.dts | stage B |
| arch/arm64/kernel/rp4pro-drm-board.dts, chopin-dtb.S, Makefile, Kconfig.platforms | stage-B embed switch |
| arch/arm64/configs/rp4pro_defconfig, rp4pro_drm.config | stage A config, stage B fragment |

Patches (git format-patch rp4pro-boot..rp4pro-display): kernel/display/0001-0004 (tip ede7afe98), 0005-0007 run 8a fix (tip 123de2daf, section 8)
(pwm-mtk-disp; panel driver; stage A dts+defconfig; stage B dts, embed switch, rp4pro_drm.config).

## 7. Build check (OrbStack VM debian, gcc 14.2.0, O=/Volumes/rp4build/out-display)

- OBS: `make rp4pro_defconfig rp4pro_drm.config && make Image.gz dtbs` -> EXIT 0 (build2.log); Image.gz
  17864991 bytes; the embedded tree is rp4pro-drm-board.dtb ("retroid,rp4pro-panel" present in
  chopin-dtb.o and vmlinux). First attempt without MTK_CMDQ_MBOX_EXT failed to link (C1b).
- OBS: `make W=1 drivers/gpu/drm/panel/panel-retroid-rp4pro.o drivers/pwm/pwm-mtk-disp.o`: no warnings.
- OBS: mt6893-retroid-rp4pro.dtb (stage A) and -drm.dtb build; the only dtc warnings are pre-existing
  (duplicate label from -disabled.dtsi:51, audio-controller interrupts at rp4pro.dts:227). Decompiled
  -drm.dtb shows panel@0, disp_pwm0 (mt6885, clocks 38/122) and the backlight node as intended.
- Not built: a stage-A-only kernel (rp4pro_defconfig alone); it differs from the checked build only by
  the v2 stack being off, and its DTB and both changed drivers were built above.
- Nothing flashed or run; no device command issued.

## 8. Run 8a analysis + fix

Source: research/captures/run8a-dmesg.txt (line numbers below). No device command issued for this.

| # | Tag | Finding | Source |
|---|---|---|---|
| A1 | OBS | mediatek-drm probes only at 16.62 s; simpledrm had fb0 since 0.69 s | log 366-368, 608 |
| A2 | OBS/DER | dispsys_config mboxes include gce_mbox_sec (3x CLIENT_SEC_CFG), compatible "mediatek,mailbox-gce-sec", status okay, no driver in the tree. DER: fw_devlink holds dispsys_config -> mmsys -> mediatek-drm until the deferred-probe timeout (INF: the timer is re-armed by driver registrations; the /init gadget setup ends at 6.6 s, +10 s = 16.6 s). v2 never uses the SEC clients (DECLARE_GCE_CLIENT has none) | embedded dtb; v2/mtk_drm_crtc.h:439-446 |
| A3 | OBS | "Console: switching to colour dummy device" at 16.68 s, before any component bound: v2 called aperture_remove_all_conflicting_devices() in mtk_drm_probe, so simpledrm was gone whatever bind did afterwards -> no /dev/dri | log 619; v2/mtk_drm_drv.c (probe) |
| A4 | OBS | Both disp_ovl@14000000 and @14001000 get comp_id 28 (OVL0); the second fails "Failed to register component: -16", the master bind fails -16 and that returns through mtk_dsi_probe's component_add | log 608-609, 641-644 |
| A5 | DER | Cause of A4: mtk_ddp_comp_get_id() uses of_alias_get_id(node, "ovl"); our board tree has no display aliases (chopin's has ovl0/ovl3/... ), so every node resolves to the first table entry of its type | v2/mtk_drm_ddp_comp.c:581-600, mt6893-xiaomi-chopin.dts:255-290 |
| A6 | OBS | mtk_dsi_probe error path returns -EPROBE_DEFER for any error and unregisters the host -> panel device removed each pass; the loop repeats on every deferred-probe trigger | log 646-906; v2/mtk_dsi.c (probe) |
| A7 | OBS | On that remove: WARN mipi_dsi_detach (core already detached in mipi_dsi_remove_device_fn, our remove detached again), 4x WARN _regulator_put (adoption held enable refs, remove never dropped them) | log 646-694, 696-890; drm_mipi_dsi.c:350-358,401 |
| A8 | OBS/DER | Oops "find_panel_ext+0x54", x19 = 0xfffffffffffffff0: mtk_panel_ext_create() puts a devm-allocated ctx on a global list, nothing removes it; after the first panel remove the list holds freed entries | log 1448-1474; v2/mtk_panel_ext.c:32-37,100-130,133-159 |
| A9 | OBS | Early traces (0.72 s, 0.75 s, log 388/424) are cmdq_probe -> cmdq_mbox_create(own node, 0) on gce nodes without "mboxes": dump_stack() then NULL prebuilt client. Harmless noise | drivers/misc/mediatek/cmdq/mailbox/mtk-cmdq-mailbox-ext.c:2473 |
| A10 | OBS | "Fixed dependency cycle(s)" dsi <-> panel at 0.18 s is fw_devlink relaxing the parent/port cycle; informational, the panel did probe synchronously inside mtk_dsi_probe | log 275-276, 638 |
| A11 | OBS | The panel kept LK's picture throughout: nothing touched DSI/OVL (bind never completed), rails were leaked on | log; owner report |

Fix (branch rp4pro-display, on top of ede7afe98; patches kernel/display/0005-0007):
- a553a990e panel: devm action removes the MTK ext ctx from the global list (A8); detach only if
  attached (A7); adopted state holds no regulator refs, first unprepare takes then releases them,
  remove() of an adopted panel leaves LK's state so the next probe re-adopts (A7). Relies on
  regulator_ignore_unused in the forced cmdline (OBS log 128, 1502 "Not disabling unused").
- 2ca837e51 v2: DSI host registered only after every deferrable resource; real error returned,
  host unregistered on every later error path, runtime-PM get balanced; LK clock/PHY refs kept on
  failure (dropping them would blank the panel) (A6). Aperture removal moved from probe into bind
  after mtk_drm_kms_init(), right before drm_dev_register() (A3). cmdq prebuilt client only if the
  node has "mboxes" (A9).
- 123de2daf drm tree: chopin display aliases (ovl0, ovl3 = OVL0_2L, rdma0, wdma0, color0, ccorr0,
  aal0, gamma0, dither0, postmask0, dsi0) (A5); gce_mbox_sec/gce_mbox_m_sec disabled and the
  SEC_CFG channels dropped from dispsys_config (A2).

Build: OBS `make rp4pro_defconfig rp4pro_drm.config && make Image.gz dtbs` EXIT 0 (out-display/build3.log),
only pre-existing warnings; panel W=1 clean; decompiled rp4pro-drm-board.dtb shows the aliases, both
sec nodes disabled, 7 mboxes / 7 gce-client-names. The three commits apply cleanly on rp4pro-boot
26d903274 (git merge-tree).

Expected in 8a2 dmesg (INF until run): mediatek-drm bind during initcalls (< 2 s); "adopted" once;
"bound ... ovl" for both OVLs (ovl@14001000 as OVL0_2L); no WARN/oops; simpledrm removed only then
"Console: switching to colour frame buffer device" on mediatekdrmfb; /dev/dri/card0, fb0,
`cat /sys/class/drm/card0-DSI-1/modes` = 750x1334. UNK: v2 behaviour on the first commit (R5 path
re-mux, R10 rate) - bind was never reached before.

## 9. Run 12: "swiotlb buffer is full" from mediatek-drm (M23)

Written 2026-12-02, no device commands. Worktree /Volumes/rp4build/wt-dma, branch `rp4pro-dma`
on rp4pro-boot 67ebb1be5 (image 12). Patch: kernel/display/0008.

| # | Tag | Finding | Source |
|---|---|---|---|
| S1 | OBS | Forced cmdline has `swiotlb=0` (since the first-boot defconfig 353d8674d) and `iommu.passthrough=1`; CONFIG_MTK_IOMMU is off | rp4pro_defconfig:90; obj-drm-gpu-audio/.config |
| S2 | DER | `swiotlb=0` -> default_nslabs 0, rounded up to IO_TLB_SEGSIZE x nareas = 128 x 8 = 1024 slots (2 MiB) = the logged "total 1024". One bounce is capped at 128 slots (256 KiB), so a 2 MiB segment can NEVER be bounced, whatever the pool size | kernel/dma/swiotlb.c:252-286, 130-139; include/linux/swiotlb.h:25,31 |
| S3 | OBS | The logging device is mediatek-drm.7.auto = drm->dev, the platform device mmsys creates (no OF node, default 32-bit mask). v2 uses drm_gem_prime_import, so PRIME attachments are made on drm->dev; allocations and scanout use private->dma_dev (OVL) | v2/mtk_drm_drv.c:4653-4671, 4985 |
| S4 | OBS | DRAM is 8 GiB at 0x4000_0000-0x2_3fff_ffff (LK /memory) | mt6893-retroid-rp4pro.dts:80-84 |
| S5 | DER | So every imported page above 4 GiB fails dma_capable() on drm->dev and goes to swiotlb_map(); 2 MiB segments (panfrost shmem pages that happen to be contiguous) fail -> "swiotlb buffer is full", the import fails. The ~4-5 s period is the dev_warn_ratelimited window, not the event rate (INF: likely every direct-scanout attempt) | kernel/dma/direct.c:668-722; swiotlb.c:1589-1594 |
| S6 | INF | Importer = sway/wlroots trying client (RetroArch) buffers from panfrost for direct scanout. Its own swapchain is mediatek dumb BOs via Mesa kmsro (driver name "mediatek"), a self-import that never maps | v2 DRIVER_NAME; display works on 12 |
| S7 | OBS | The OVL data for mt6873/mt6885 has is_support_34bits = false: only 32 address bits are programmed (ADDR_MSB unused), no M4U -> scanout must be one physically contiguous range below 4 GiB | v2/mtk_disp_ovl.c:3803-3915, 1405-1455 |
| S8 | OBS | mtk_gem_prime_import_sg_table's contiguity check is compiled out (IF_ZERO); it takes sg_dma_address(first) as the scanout address | v2/mtk_drm_gem.c:470-516 |
| S9 | DER | Hence enlarging swiotlb is WRONG for this: 2 MiB still fails (S2), and smaller segments would bounce "successfully" and the OVL would scan out a stale, scattered bounce copy (S8). The failure today is the safe outcome, just noisy and wasteful | S2, S7, S8 |

Fix (0641c0219, kernel/display/0008):
- drm->dev gets a 64-bit streaming mask (it does no DMA itself; coherent mask untouched), so PRIME
  imports map 1:1 and never touch swiotlb.
- mtk_gem_prime_import_sg_table() refuses (-EINVAL) a buffer that is not one contiguous DMA range
  inside min(dma mask, bus limit) of private->dma_dev (the OVL, 32-bit). One
  "PRIME import refused" info line on the first refusal; the rest under drm.debug=0x8.
- Net effect: same composition fallback as now, no swiotlb attempt/noise; a contiguous low buffer
  (e.g. CMA-backed) can be scanned out directly and correctly.
- swiotlb=0 stays: no other device logged swiotlb use on 12 (check with tools/dma-gpu-diag.sh).
  If a 32-bit-mask device (SD/USB/UFS) ever needs bouncing, raise it (e.g. swiotlb=16384 = 32 MiB);
  that is unrelated to DRM.

Not done (larger): real M4U (mtk_iommu for MT6893 + larb/SMI) would allow scattered buffers.

Expected on 13 (INF until run): no "swiotlb buffer is full"; at most one "PRIME import refused"
line under sway + RetroArch; display and game unchanged. Diagnostic: `sh tools/dma-gpu-diag.sh`.
