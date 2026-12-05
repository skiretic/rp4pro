# Display adopt path and the blank-panel storm (P34, P40, P41; PLAN 1 step 3 and 4)

Read-only code study, 2026-12-05. Tree: /Volumes/rp4build/wt-boot23u, branch rp4pro-boot26
(999c52ec4, the running image 26; the checkout is on that branch). Driver:
drivers/gpu/drm/mediatek/mediatek_v2 (built with the main Makefile, real GCE/CMDQ mailbox, not
mtk_cmdq_dummy.c). Evidence: research/captures/run26/10-13, klog.txt (storm), klog-boot4-good.txt.

Labels: **[code]** = read in the source, **[dump]** = read in the register dumps or logs,
**[inf]** = my inference, not proven.

## 0. Short answer

- The kernel does not skip the component configuration. All configuration registers (stage sizes,
  OVL ROI, RDMA size, mutex routing, DSI timings and mode) are **identical** in the storm and the good
  dump. All 49 differing registers are status, debug or counter registers. The `0x00010001` values
  are **not sizes**: they are the IN_CNT / OUT_CNT counters (line 1, pixel 1). The sizes at +0x030
  read `0x02ee0536` (750 x 1334) in both dumps. [dump + code]
- What the kernel does skip [code]: it never stops, resets or restarts what LK left running. It
  re-routes the mutex and the mmsys muxes, reprograms OVL, RDMA and PQ, and enables OVL0_2L (which
  LK does not use) while LK's 60 Hz stream keeps running. The DSI is not touched at all:
  `mtk_dsi_probe` presets `output_en = true`, so `mtk_output_dsi_enable()` returns early, with no
  DSI reset, no timing or mode write and no DSI_START.
- The storm state is a **wedged pipeline**, not an unconfigured one [dump + code decode]:
  - OVL0_2L, the first stage, is stuck in its hardware warm-reset state (`h_w_rst`). Its layer-0
    read DMA sits in warm-reset state 4 with `smi_busy = 1`: a memory read that never completes.
  - OVL0 waits at pixel (0,0) for OVL0_2L's direct-link data (downstream ready, output not valid).
  - The AAL, CCORR, GAMMA and DITHER counters are frozen at 1/1, and the DSI line counters read 0.
  - Each mutex SOF then raises one more OVL underflow and one more RDMA EOF-abnormal (60 per
    second).
- Good boots show the same takeover glitch once (exactly one IRQ burst, during the fbcon modeset
  commit). The storm is the same glitch whose OVL0_2L reset never finishes. [dump] The outcome
  depends on where in LK's frame the live reprogramming lands, which explains the coin flip.
  TOPSTATUS and the cable state are only correlated noise. [inf]
- Fix (draft diff in section 6), two parts:
  - A, prevention: on the first CRTC0 enable, stop LK's stream before reprogramming. Put the DSI
    in command mode, stop and reset it, stop and reset OVL, RDMA and PQ, and disconnect the mutex
    and mmsys path. Then let the normal enable path do the full DSI bring-up. The panel stays
    adopted.
  - B, safety net: a sustained OVL underflow storm on CRTC0 triggers the existing ESD
    disable/enable cycle (`mtk_drm_esd_recover`), under the ESD thread's locks.
- **Test B's premise first, without a kernel build:** run a DPMS off/on on a storm boot (section 7).
  If a full CRTC disable/enable does not clear the OVL0_2L wedge either, the soft resets are not
  enough and an MMSYS hardware reset is needed (section 6.4).

## 1. The adopt path end to end [code]

### 1.1 Panel (drivers/gpu/drm/panel/panel-retroid-rp4pro.c)

- `rp4pro_probe`:
  - takes the reset GPIO `GPIOD_ASIS` and sets `dsi->mode_flags = VIDEO | NO_EOT_PACKET | LPM`
    with 3 lanes and RGB888 (so video mode, not burst; DSI_MODE_CTRL reads 3 in both dumps, as
    LK set it);
  - `rp4pro_adopt_bootloader_state()`: if GPIO42 is an output and deasserted, it sets
    `ctx->adopted`, `panel.prepared = true` and `panel.enabled = true`, and logs "panel left on by
    the bootloader, adopted".
- Nothing is written to the panel or the link. As a result, `drm_panel_prepare()` and
  `drm_panel_enable()` from the DSI enable path become no-ops. The first `unprepare` takes the
  rails and powers the panel down for real (header comment).
- The MTK ext params give only `pll_clk = 312`, plus the physical size.

### 1.2 DSI (mtk_dsi.c)

- `mtk_dsi_probe` (around line 9020), "Assume DSI0 enable already in LK", unconditional for DSI0
  because `CONFIG_MTK_DISP_NO_LK` is not defined anywhere in the tree:
  - `pm_runtime_get_sync`, `phy_power_on`, `clk_prepare_enable(engine)` and
    `clk_prepare_enable(digital)`;
  - `dsi->output_en = true; dsi->clk_refcnt = 1;`.
- The DSI ddp_comp funcs (`mtk_dsi_funcs`, line 8549) have only `.prepare`, `.unprepare`,
  `.config_trigger`, `.io_cmd` and `.is_busy`. There is no `.config`, `.start` or `.stop`: all DSI
  programming happens in `mtk_output_dsi_enable()`.
- `mtk_dsi_ddp_prepare` → `mtk_dsi_poweron`: `++clk_refcnt` becomes 2, so it returns before the
  data rate, PHY lane config and clock enables. Then it writes `DSI_INTSTA = 0` directly, on the
  live link.
- `mtk_dsi_encoder_enable` → `mtk_output_dsi_enable(dsi, false)`: `chopin_sync_panel_ext_params()`,
  then `if (dsi->output_en) { ...; "dsi is initialized"; return; }`. **Skipped** on the adopted
  boot:
  - `mtk_preconfig_dsi_enable` (DSI_EN, PHY timing, RXTX ctrl, PS control, vdo timing, interrupt
    enable, ULPS exit);
  - `mtk_dsi_set_mode`, `mtk_dsi_clk_hs_mode`, `mtk_dsi_start`;
  - `drm_panel_prepare` and `drm_panel_enable`.

  The DSI runs exactly as LK configured it, with no reset at any point.

### 1.3 CRTC / DDP

- `mtk_drm_kms_init` → `mtk_drm_first_enable` → `mtk_drm_is_enable_from_lk(crtc0)` is true →
  `mtk_drm_crtc_first_enable()`:
  - it calls `mtk_drm_crtc_init_para()` (timing from DSI, attach comps, avail modes);
  - it then returns at the chopin early-out, because `crtc->state->enable` is false.
    `mtk_drm_crtc_reset` gives a fresh inactive state; nothing reads hardware state back.
  - So the vendor "first enable" path (`mtk_crtc_first_enable_ddp_config`, which would have turned
    LK's layers off and done first_cfg) **never runs**, and `mtk_crtc->enabled` stays false.
- First atomic commit: the fbdev/fbcon modeset, between "Console: switching to colour frame
  buffer" and "fb0: mediatekdrmfb". Commit order (mtk_drm_drv.c 1435): modeset_disables, then
  modeset_enables (CRTC first, then encoder), then planes.
  `mtk_drm_crtc_atomic_resume` → `mtk_drm_crtc_enable()` (mtk_drm_crtc.c 6049) runs the full
  vendor enable, because `enabled == false`:
  1. `mtk_crtc_attach_ddp_comp`; `SET_MMCLK_BY_DATARATE`.
  2. `mtk_drm_top_clk_prepare_enable` and `mtk_crtc_ddp_prepare`: clock prepare and refcounts
     only. MTCMOS is a stub clock here, so nothing is power-cycled and therefore nothing is reset.
  3. `cmdq_mbox_enable(CLIENT_CFG)`; `mtk_crtc_prepare_instr` (a no-op for MT6885).
  4. Trigger and SODI loop start, if configured.
  5. `mtk_crtc_connect_default_path`:
     - `mtk_ddp_add_comp_to_path` read-modify-writes the MT6885 mout and sel registers with CPU
       writes, immediately, on the live path;
     - `mtk_disp_mutex_add_comp` ORs the module bits into MUTEX0_MOD;
     - `mtk_disp_mutex_src_set` writes SOF/EOF = DSI0;
     - `mtk_disp_mutex_enable` writes EN = 1 (it was already 1).

     There is no mutex disable or reset before any of this.
  6. `mtk_crtc_config_default_path`: one GCE packet that, for each comp in the path
     (OVL0_2L, OVL0, RDMA0, COLOR0, CCORR0, AAL0, GAMMA0, POSTMASK0, DITHER0, DSI0, PWM0), runs
     `mtk_ddp_comp_config` (ROI and sizes, e.g. CCORR/AAL/GAMMA/DITHER SIZE = w<<16 | h at +0x030),
     `mtk_ddp_comp_start` and `mtk_ddp_comp_bypass`.
     - `mtk_ovl_start` writes OVL_EN = 1, FORCE_RELAY, BURST, DATAPATH_CON (SMI_ID_EN, GCLAST,
       CLAMP) and GDRDY_PRD.
     - Nothing writes OVL_RST, the RDMA soft reset or a PQ reset.
     - No wait for a frame boundary.
  7. Add-on modules; 8. `mtk_crtc_restore_plane_setting` (kernel planes only, configured on the
     first comp, OVL0_2L); 9. QoS; 11. `drm_crtc_vblank_on`; 12. ESD switch; 14. `enabled = true`.

  Then the encoder enable (1.2) returns early, then `commit_planes` enables OVL0_2L L0 with the
  fbdev buffer.
- Clock and power domains: `clk_ignore_unused` / `pd_ignore_unused` on the cmdline, MTCMOS is a
  stub, and DSI clocks are held from probe. Nothing in the path is power-gated, so no hardware
  block gets the reset a power cycle would give. [code + 10/13 clock summary: identical refcounts
  in storm and good]
- LK leftovers the kernel never cleans up:
  - OVL0 layer 1 (SRC_CON 0x102, L1 pitch 0xbb8 = 3000, 750x1334) is LK's "Orange State" overlay
    at 0x7e7a0000. drivers/misc/mtk-logstore-console.c (FB_OVERLAY_BASE) knows it and only clears
    the buffer to transparent at ~2.2 s.
  - The layer stays enabled and fetching 4 MB per frame forever, in both dumps. It is not the
    difference between good and storm, but it is direct proof that the kernel keeps LK's OVL state.
    [code + dump]

### 1.4 Which differing registers the kernel writes [code + dump]

None of the 49 differing registers is a configuration register.

| block +off | name (source) | kernel writes it? |
|---|---|---|
| OVL +0x008 | OVL_INTSTA (mtk_disp_ovl.c:76) | IRQ handler clears it (`writel(~val)`); `mtk_ovl_stop` too |
| OVL +0x0c0/+0x0e0 | OVL_RDMA_CTRL(L0/L1); bits 27:16 FIFO_USED_SZ (RO) | bit 0 by layer_on/off; the differing field is read-only |
| OVL +0x230 | OVL_SMI_DBG | never (debug) |
| OVL +0x238 | (between GREQ_LAYER_CNT 0x234 and 0x240; not named) | never |
| OVL +0x240 | OVL_FLOW_CTRL_DBG | never (debug) |
| OVL +0x244 | OVL_ADDCON_DBG (ROI_X 12:0, ROI_Y 28:16) | never (debug) |
| OVL +0x24c/+0x250 | OVL_RDMA0_DBG / RDMA1_DBG (per layer, +4) | never (debug) |
| RDMA0 +0x004 | RDMA_INT_STATUS | IRQ handler clears it |
| AAL +0x010 | DISP_AAL_STATUS (mtk_disp_aal.h:21) | never |
| AAL +0x024/+0x028 | DISP_AAL_IN_CNT / DISP_AAL_OUT_CNT (mtk_disp_aal.h:23-24) | never |
| CCORR/GAMMA/DITHER +0x010, +0x024/+0x028 | not named in the driver; same layout as AAL (CFG 0x20, SIZE 0x30) | never |
| GAMMA +0x014-01c, +0x034-03c | not named (only EN 0x0, CFG 0x20, SIZE 0x30 are) | never |
| POSTMASK +0x010-01c, 024-02c, 034-03c | not named (CFG 0x20, SIZE 0x30 are) | never |
| DSI +0x14c, +0x1c4, +0x1cc, +0x1d4 | not named in mtk_dsi.c | never |
| DSI +0x168 | "state8 WORD_COUNTER" (mtk_dsi_dump) | never |
| dispsys_config +0x0fc | not named (0x0f0 MMSYS_MISC and 0x0f4 SODI_REQ_MASK are) | never |

The configuration registers are identical in both dumps:
- the PQ sizes at +0x030;
- the OVL ROI at +0x020;
- the OVL L0/L1 setup;
- the RDMA size and FIFO setup;
- MUTEX0 (EN = 1, SOF/EOF = 0x41 = DSI0/DSI0, MOD0 = 0x02009bf7);
- the DSI registers 0x000-0x13c (mode, timings, PHY timecon);
- MMSYS_MISC / SODI_REQ_MASK and the CG registers.

These are written by the kernel through GCE on this path, or are left identical by LK; the dumps
cannot tell which. Not dumped at all (outside the 0x200/0x300 windows of dispregs.py): the MT6885
mout/sel registers, DL_VALID/DL_READY (0xe70-0xeb0), the RDMA0 counters (0x100-0x12c) and the OVL
layer addresses (0xf40+).

## 2. Decoding the storm values [code decode + dump; meaning of bits from the vendor dump helpers]

OVL_FLOW_CTRL_DBG (+0x240), decoded with `mtk_ovl_print_status` (mtk_disp_ovl.c ~3230): FSM in
bits 9:0, addcon_idle bit 10, blend_idle bit 11, out_valid bit 12, out_ready bit 13, out_idle
bit 15, rdma_idle bits 16-19, ovl_running bit 27, ovl_clr bit 29, reg_update bit 30.

| reg | storm | good |
|---|---|---|
| OVL0_2L +0x240 | 0x6804ad00: FSM 0x100 = **h_w_rst** (HW warm reset), addcon/blend idle, out_ready=1 out_valid=0, ovl_clr=1, reg_update=1 | 0x08041020: FSM 0x20 eng_act (processing), out_valid=1 |
| OVL0_2L +0x24c (L0 RDMA dbg, `ovl_print_ovl_rdma_status`) | 0x40000004: warm_rst_cs=4, **smi_busy=1**, out valid/ready 0 | 0x290b2561: warm_rst_cs=1, out_valid=1, fetching |
| OVL0_2L +0x244 ADDCON_DBG | 0x0164407a: frozen at x=122, y=356 | moving position |
| OVL0_2L +0x008 INTSTA | 0x2001: REG_CMT + **ABNORMAL_SOF** (bit 13) | 0x7fc003 incl. frame complete (bit 1) |
| OVL0 +0x240 | 0x080b2820: eng_act, blend_idle, **out_ready=1, out_valid=0** (waiting for input) | 0x080b1020: eng_act, out_valid=1 (backpressured, normal) |
| OVL0 +0x244 ADDCON_DBG | 0x00008000: **x=0, y=0** | 0x007680d9: x=217, y=118 |
| OVL0 +0x008 INTSTA | 0x4001: START + REG_CMT, no frame complete | 0x7fc003 |
| OVL0 +0x0e0 L1 RDMA_CTRL | FIFO_USED 0xfb (its own layer is full) | 0x83 |
| RDMA0 +0x004 INT_STATUS | 0x40: bit 6, not defined in mtk_disp_rdma.c (bits 0-5 are) | 0 |
| AAL/CCORR/GAMMA/DITHER +0x024/+0x028 | 0x00010001: IN_CNT = OUT_CNT = line 1, pixel 1 (frozen) | live line/pixel counts |
| DSI +0x168 word counter | 0xb8 (184) | 0x500 (1280) |
| DSI +0x1c4/+0x1cc | 0 | 0x2e0e / 0x526 (1318, close to the 1334 lines) |
| DSI +0x1d4 | 0x00010001: same frozen 1/1 pattern as the PQ counters [inf: DSI input counter] | 0x008b0068 |
| DSI +0x164 STATE_DBG7 | 0x2020, "Video data period", identical in both | |

Reading:
- OVL0_2L, the head of the path, is in a hardware warm reset that cannot finish, because its
  layer-0 read DMA still has an SMI request outstanding (`smi_busy`).
- Everything downstream is starved: OVL0 waits at (0,0) for the direct-link background
  (OVL0 DATAPATH_CON bit 2 BGCLR_IN_SEL = 1), RDMA0, the PQ stages and the DSI input all sit at
  their first pixel, and the DSI line counters stay 0.
- Each SOF the mutex raises from DSI0 finds OVL0_2L not ready (ABNORMAL_SOF), so every frame
  logs OVL0 underflow, OVL0_2L underflow and RDMA0 EOF-abnormal.
- The handler calls `mtk_crtc_vblank_irq`, so vblank keeps ticking and userspace never notices.
- The GCE frame-config callback reads OVL STA into DISP_SLOT_OVL_STATUS; that is the
  "ovl status error:0x5" plus `mtk_drm_crtc_analysis` seen only on the storm boot
  (mtk_drm_crtc.c 4281).
- Answers to the questions as asked: 0x00010001 is **not** "size 1x1, never configured" (the size
  is 750x1334 at +0x030). It means the stage accepted one pixel and stalled. DSI counters 0 means
  the DSI gets no pixels. Whether the DSI engine itself is healthy cannot be told: the DSI config
  is identical and the state machine says "video data period". [dump + inf]
- So the storm is **not** consistent with "kernel skipped component config", and only partly with
  "skipped DSI start" (the DSI is running LK's config both times). It **is** consistent with "the
  kernel reprogrammed a running path without stopping and resetting it, and on this boot OVL0_2L
  never came out of the resulting reset". [inf, strong]
- dispsys_config +0x0fc (0x0880b945 vs 0x00004fd0) is not defined anywhere in the driver for
  MT6885. It looks like a live status or debug word; it is undecoded.
- OVL +0x230 SMI_DBG differs only in bit 12 (0x33002 vs 0x30002); its meaning is not in the
  source.

## 3. Kernel logs: storm (klog.txt) vs good (klog-boot4-good.txt) [dump]

- Probe order and messages are identical up to and including the adopt line and the whole DRM
  bind. A timestamp-stripped diff of the first ~600 lines differs only in:
  - the RTC time;
  - `pmic-poweroff ... TOPSTATUS=0x2` (storm) vs `0x6` (good), already in P40/P41;
  - an async reordering of the "vmc: unsupportable voltage range" line;
  - the position of the underflow lines.
- Timing: the storm boot runs about 40-55 ms behind from the keypad and msdc probes on (adopt
  1.1602 s vs 1.1067 s). Adopt to "Console: switching" is about 35 ms in both, so this is general
  jitter, not display-specific.
- The one display difference is **where the first underflow falls relative to the fbcon modeset**:
  - Good: "Console: switching" at 1.1395, then OVL0 underflow, RDMA0 abnormal and OVL0_2L
    underflow at 1.13996, 1.13998 and 1.13999 (one IRQ round, inside the modeset commit), then
    "fb0: mediatekdrmfb" at 1.1416, then silence.
  - Storm: "Console: switching" at 1.1955, "fb0:" at 1.1967, then the first OVL0 underflow at
    1.2062 (about 10 ms later), RDMA0 abnormal at 1.2093 and OVL0_2L underflow at 1.2132, then
    "ovl status error:0x5" plus crtc_analysis, then roughly every 16-18 ms forever.
- So both boots glitch exactly when the kernel takes over LK's running path. The good boot
  recovers within the frame and the storm boot does not. This supports a phase race over a
  deterministic software difference: the driver state, clock refcounts and plane state in 10 and
  13 are identical apart from the fb id. [inf]
- Messages only in the storm log are consequences: "ovl status error", `mtk_drm_crtc_analysis`
  and underflow counts above 0. Messages only in the good log: none that are display-related.
- A DSI "buffer underrun" never appears in either log. So the existing DSI-underrun recovery
  (`mtk_dsi_schedule_underrun_recover`) never fires for this failure.

## 4. Open alternatives this does not exclude [inf]

- **LK or the previous kernel leaves OVL0_2L already wedged**, the kernel then adds it to the path,
  and it never recovers. P34 noted that storms followed sysrq-b out of a running desktop, which is a
  warm reset of a busy OVL0_2L that LK does not re-initialise. P40's power-key starts after a
  power-off argue against this as the only cause, but it is cheap to settle: in
  `fb_probe_display()` (drivers/misc/mtk-logstore-console.c ~1020), at the 14 ms early dump, add:
  - OVL0_2L +0x000c, +0x0240 and +0x024c;
  - OVL0 +0x0240 and +0x0244;
  - DSI0 +0x0168, +0x01c4 and +0x01cc;
  - AAL0 +0x0024.

  If OVL0_2L already reads h_w_rst with smi_busy at 14 ms, the kernel inherits the wedge and the
  fix must reset hardware (6.4), not only stop it.
- An SMI or larb problem specific to OVL0_2L's port. SMI is stubbed (mtk_smi_stub.o, no larb
  driver) and M4U is off. Good boots show OVL0_2L fetching normally, so a static misconfiguration
  is unlikely.

## 5. What the fix has to do

Stop trusting the running state of LK's path. Before the kernel re-routes and reprograms anything
on the first CRTC0 enable, stop the stream: DSI to command mode and DSI_START = 0, DSI engine
reset, every component stopped and reset (OVL_RST, RDMA soft reset, PQ EN = 0), mutex and mmsys
path disconnected. Then let the vendor enable path configure everything from a stopped pipeline,
and let `mtk_output_dsi_enable` do its full bring-up (`output_en = false`). The panel stays adopted,
so `drm_panel_prepare` and `drm_panel_enable` remain no-ops and the panel is not re-initialised;
the link pauses for a few ms only.

Add a detector as a net: a sustained OVL underflow storm on CRTC0 runs the existing
`mtk_drm_esd_recover()` cycle. That cycle disables the panel (real power-down of the adopted
panel), stops the CRTC with OVL/RDMA resets and a DSI engine reset, re-enables, and re-inits the
panel.

Smallest change: part B alone (about 45 lines, reuses vendor recovery) cures after the fact,
provided a disable/enable clears the wedge (test 7.1). Part A (about 45 lines) removes the cause if
the race hypothesis holds; its signature is that the good boots' 2-3 underflow lines disappear too.

Existing bug found on the way [code]: `mtk_disp_recover_all()` (mtk_disp_recovery.c 657, used by
the DSI-underrun work) calls `mtk_drm_esd_recover()` without `priv->commit.lock` and
`mtk_crtc->lock`, which the ESD thread holds (mtk_disp_recovery.c ~570). It can race a commit.
Part B takes both.

## 6. Draft patch (not applied; against rp4pro-boot26, hunks hand-written)

### 6.1 New io_cmd

```diff
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_ddp_comp.h
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_ddp_comp.h
@@ enum mtk_ddp_io_cmd {
 	CONNECTOR_IS_ENABLE,
 	CONNECTOR_PANEL_ENABLE,
 	CONNECTOR_PANEL_DISABLE,
+	DSI_LK_TAKEOVER_STOP,
 	OVL_ALL_LAYER_OFF,
```

### 6.2 Part A: DSI side (mtk_dsi.c, in `mtk_dsi_io_cmd`, next to DSI_STOP_VDO_MODE)

CPU only, no GCE: `mtk_dsi_stop_vdo_mode(dsi, NULL)` would wait for EVENT_CMD_EOF on the GCE,
which never comes on a wedged path.

```diff
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.c
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.c
@@ static int mtk_dsi_io_cmd(struct mtk_ddp_comp *comp, struct cmdq_pkt *handle,
 	case DSI_STOP_VDO_MODE:
 		mtk_dsi_stop_vdo_mode(dsi, handle);
 		break;
+	case DSI_LK_TAKEOVER_STOP:
+		/*
+		 * rp4pro: stop the video stream LK left running (output_en was
+		 * preset in mtk_dsi_probe), so the CRTC reprograms a stopped path
+		 * and mtk_output_dsi_enable() does the full bring-up.  The panel
+		 * stays adopted: drm_panel_prepare/enable are no-ops for it.
+		 */
+		if (!dsi->output_en)
+			break;
+		writel(CMD_MODE, dsi->regs + DSI_MODE_CTRL);
+		writel(0, dsi->regs + DSI_START);
+		mtk_dsi_poll_for_idle(dsi, NULL);
+		mtk_dsi_reset_engine(dsi);
+		mtk_dsi_stop(dsi);		/* START, INTEN, INTSTA = 0 */
+		dsi->output_en = false;
+		/*
+		 * Drop the reference mtk_dsi_probe() took for LK's link.
+		 * mtk_dsi_ddp_prepare() already holds one (refcnt 2 -> 1), so
+		 * nothing is gated; mtk_preconfig_dsi_enable() takes it back
+		 * (1 -> 2), the same count the adopt path ends with today.
+		 */
+		mtk_dsi_poweroff(dsi);
+		break;
```

### 6.3 Part A: CRTC side (mtk_drm_crtc.c)

```diff
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.c
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.c
@@ (above mtk_drm_crtc_enable)
+/*
+ * rp4pro: the first enable of CRTC0 takes over a path LK left streaming.
+ * Re-routing the mutex/mmsys and reprogramming OVL/RDMA/PQ under a live
+ * frame glitches every boot (2-3 underflow lines) and on about half of them
+ * wedges OVL0_2L in its warm reset with an SMI read outstanding: endless
+ * OVL underflow / RDMA abnormal, PQ counters frozen at 1/1, DSI line
+ * counters 0 (research/display-adopt.md).  Stop and reset LK's stream first.
+ */
+static void mtk_crtc_lk_takeover(struct mtk_drm_crtc *mtk_crtc)
+{
+	static bool done;
+	struct drm_crtc *crtc = &mtk_crtc->base;
+	struct mtk_ddp_comp *output_comp;
+	struct cmdq_pkt *cmdq_handle;
+
+	if (done || drm_crtc_index(crtc) != 0)
+		return;
+	done = true;
+
+	if (!mtk_crtc_is_connector_enable(mtk_crtc))
+		return;			/* LK did not leave DSI0 running */
+	output_comp = mtk_ddp_comp_request_output(mtk_crtc);
+	if (!output_comp)
+		return;
+
+	/* 1. DSI: video mode off, engine reset, output_en = false */
+	mtk_ddp_comp_io_cmd(output_comp, NULL, DSI_LK_TAKEOVER_STOP, NULL);
+
+	/*
+	 * 2. stop + reset every comp (OVL EN=0/RST, RDMA soft reset, PQ EN=0).
+	 * connector is now disabled, so mtk_crtc_stop_ddp() skips the
+	 * DSI_STOP_VDO_MODE that would wait for a frame-done event.
+	 */
+	mtk_crtc_pkt_create(&cmdq_handle, crtc,
+			    mtk_crtc->gce_obj.client[CLIENT_CFG]);
+	mtk_crtc_stop_ddp(mtk_crtc, cmdq_handle);
+	cmdq_pkt_flush(cmdq_handle);
+	cmdq_pkt_destroy(cmdq_handle);
+
+	/* 3. mutex off, mmsys mout/sel and mutex mods back to a known state */
+	mtk_crtc_disconnect_default_path(mtk_crtc);
+
+	DDPPR_ERR("crtc0: stopped and reset the path LK left running\n");
+}
+
 void mtk_drm_crtc_enable(struct drm_crtc *crtc)
 {
@@ void mtk_drm_crtc_enable(struct drm_crtc *crtc)
 	if (disp_helper_get_stage() == DISP_HELPER_STAGE_NORMAL)
 		mtk_crtc_prepare_instr(crtc);
 #endif
 
+	/* 3.1 never reprogram a path LK left streaming */
+	mtk_crtc_lk_takeover(mtk_crtc);
+
 	/* 4. start trigger loop first to keep gce alive */
```

Notes:
- The hook sits after `mtk_crtc_ddp_prepare` (clocks prepared, DSI refcount 2) and after
  `cmdq_mbox_enable` (the GCE packet can run), before the trigger loop, `connect_default_path` and
  `config_default_path`.
- `mtk_crtc_stop_ddp` (5857) and `mtk_crtc_disconnect_default_path` (5990) already exist, both
  above `mtk_drm_crtc_enable` (6049). Placed directly above `mtk_drm_crtc_enable`, the helper needs
  no forward declaration.
- The DDPPR_ERR is used because DDPMSG/DDPINFO are not printed on this build; downgrade it once
  tested.
- Optional, not in the minimal diff: also turn off LK's OVL0 L1 Orange State layer in step 2 with
  `mtk_ddp_comp_io_cmd(comp, cmdq_handle, OVL_ALL_LAYER_OFF, &(int){0})` on the OVL comps. That
  stops the leftover 4 MB per frame fetch, and the logstore memset becomes unnecessary.

### 6.4 Part B: storm detector and recovery

```diff
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_recovery.c
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_recovery.c
@@ (after mtk_disp_recover_all)
+/*
+ * rp4pro: a wedged path (OVL underflow + RDMA abnormal on every frame,
+ * nothing reaches the DSI) never recovers on its own and the DSI never
+ * reports an underrun, so the DSI-underrun recovery does not fire.  A storm
+ * of OVL underflows on CRTC0 gets the ESD disable/enable cycle, under the
+ * locks the ESD thread holds.
+ */
+#define UNDERFLOW_STORM_LIMIT		30	/* in one window; storm = ~120/s */
+#define UNDERFLOW_STORM_WINDOW		HZ
+#define UNDERFLOW_STORM_MAX_RECOVER	3	/* per boot: no endless blink loop */
+
+static struct drm_crtc *underflow_storm_crtc;
+static atomic_t underflow_storm_cnt = ATOMIC_INIT(0);
+static unsigned long underflow_storm_start;
+static unsigned int underflow_storm_recoveries;
+
+static void mtk_disp_underflow_storm_work(struct work_struct *work)
+{
+	struct drm_crtc *crtc = READ_ONCE(underflow_storm_crtc);
+	struct mtk_drm_crtc *mtk_crtc;
+	struct mtk_drm_private *priv;
+
+	if (!crtc)
+		return;
+	mtk_crtc = to_mtk_crtc(crtc);
+	priv = crtc->dev->dev_private;
+
+	mutex_lock(&priv->commit.lock);
+	DDP_MUTEX_LOCK(&mtk_crtc->lock, __func__, __LINE__);
+	if (crtc->state && crtc->state->active && mtk_crtc->enabled) {
+		DDPPR_ERR("crtc%d: underflow storm, resetting the display path (%u)\n",
+			  drm_crtc_index(crtc), underflow_storm_recoveries);
+		mtk_drm_esd_recover(crtc);
+	}
+	DDP_MUTEX_UNLOCK(&mtk_crtc->lock, __func__, __LINE__);
+	mutex_unlock(&priv->commit.lock);
+}
+static DECLARE_WORK(mtk_disp_underflow_storm_wq, mtk_disp_underflow_storm_work);
+
+/* hard IRQ context (OVL IRQ handler) */
+void mtk_disp_underflow_storm_check(struct mtk_drm_crtc *mtk_crtc)
+{
+	if (!mtk_crtc || drm_crtc_index(&mtk_crtc->base) != 0)
+		return;
+	if (READ_ONCE(underflow_storm_recoveries) >= UNDERFLOW_STORM_MAX_RECOVER)
+		return;
+	if (time_after(jiffies, READ_ONCE(underflow_storm_start) +
+				UNDERFLOW_STORM_WINDOW)) {
+		WRITE_ONCE(underflow_storm_start, jiffies);
+		atomic_set(&underflow_storm_cnt, 0);
+	}
+	if (atomic_inc_return(&underflow_storm_cnt) != UNDERFLOW_STORM_LIMIT)
+		return;
+	underflow_storm_recoveries++;
+	WRITE_ONCE(underflow_storm_crtc, &mtk_crtc->base);
+	schedule_work(&mtk_disp_underflow_storm_wq);
+}
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_recovery.h
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_recovery.h
 int mtk_disp_recover_all(struct drm_device *drm);
+struct mtk_drm_crtc;
+void mtk_disp_underflow_storm_check(struct mtk_drm_crtc *mtk_crtc);
--- a/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_ovl.c
+++ b/drivers/gpu/drm/mediatek/mediatek_v2/mtk_disp_ovl.c
+#include "mtk_disp_recovery.h"
@@ static irqreturn_t mtk_disp_ovl_irq_handler(int irq, void *dev_id)
 	if (val & (1 << 2)) {
 		DDPPR_ERR("[IRQ] %s: frame underflow! cnt=%d\n",
 			  mtk_dump_comp_str(ovl), priv->underflow_cnt);
 		priv->underflow_cnt++;
+		mtk_disp_underflow_storm_check(mtk_crtc);
```

Notes:
- `mtk_drm_esd_recover` is static in the same file, so the work item can call it directly.
- A storm gives about 2 underflows per frame (OVL0 and OVL0_2L), so it trips in about 0.25 s. Good
  boots log 2-3 underflows in total.
- `== LIMIT` fires once per window. The window resets after 1 s, so a persisting storm retries up
  to 3 times.
- The DDPPR_ERR underflow line itself should be rate-limited as well. At 60-120 lines per second
  it fills dmesg and the logstore; the storm boot reached cnt 47779.

If B's recovery does not clear the wedge (test 7.1), the next step is a hardware reset of the
block, not only `OVL_RST`. Inferred from mainline mtk-mmsys for MT8186/MT8192, the sibling SoCs:
MMSYS_SW0/1/2_RST_B are at dispsys_config +0x160/+0x164/+0x168. They read 0xffffffff in both
dumps, which fits active-low reset registers with nothing held in reset. The OVL0_2L bit is not in
this driver and would have to come from vendor or LK sources before use.

## 7. Suggested tests (for whoever has the device; nothing was run here)

1. **No build needed. Does a full CRTC disable/enable cure a storm?** On a storm boot:
   - In Debian with the compositor: `swaymsg output '*' power off; sleep 1; swaymsg output '*'
     power on`, or the wlr-randr off/on equivalent.
   - Without a compositor: `echo 4 > /sys/class/graphics/fb0/blank; sleep 1; echo 0 > ...`.
   - In both cases, check whether the underflow count stops and the picture returns, and re-dump
     with dispregs.py.
   - If yes: part B is validated and part A very likely works as well.
   - If no: OVL0_2L needs the MMSYS hardware reset (6.4 end); find the reset bits first.
2. Extend the early logstore dump (section 4). It shows whether OVL0_2L is already wedged before
   DRM touches it.
3. Extend tools/stress/dispregs.py with:
   - dispsys_config 0xe70-0xeb0 (DL_VALID/DL_READY, which show the exact stall point between
     stages);
   - RDMA0 0x100-0x130 (in/out line and pixel counters);
   - OVL 0xf40-0xfc0 (layer addresses);
   - the decoded OVL FLOW_CTRL_DBG.
4. With part A: expect the new "stopped and reset the path LK left running" line, 0 underflow lines
   on good boots (instead of 2-3), and 0 storms in 10 reboots out of the desktop (PLAN 1 step 4).
   Watch for a short panel blink or a wrong picture after the link pause. If the panel does not
   resync after the HS clock drop, fall back to a full panel cycle at takeover: call
   `CONNECTOR_PANEL_DISABLE` and `CONNECTOR_PANEL_ENABLE` around the reprogramming. That is
   deterministic and costs a 150-300 ms blank at boot.
