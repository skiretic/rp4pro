# RP4 Pro: per-chip CPU voltage calibration (stock EEM / mainline SVS) on our MCUPM DVFS

2026-12-05, design only (svs agent). No device commands, no kernel change, no build, nothing pushed.
Tags as FINDINGS.md. Kernel source read from branch `rp4pro-boot28` (747cc0b27) of /Volumes/rp4build/wt-boot23z
with `git show`; vendor source = werunplugged/UP01-Kernel kernel-4.19 `eem_v2/mt6893` (fetched 2026-12-05).

## Summary

- The fork's MT6893 SVS cannot work on our board as it is. It hands its result to the Linux OPP library
  (`dev_pm_opp_adjust_voltage`) for mediatek-cpufreq and mtk-cci-devfreq, which set the MT6315 regulators directly. We
  run neither driver. The SVS probe would fail on the disabled `cci` node. Enabling `cci` would bring up
  mtk-cci-devfreq on the MT6315 rails, which M14 forbids. It also computes the B core on the L cluster's frequencies.
- The calibration inputs are present and good on this unit (OBS):
  - LK's `/chosen/atag,devinfo` (884 bytes) is captured and restored into our embedded tree.
  - eFuse: FT_PGM 3, segment 0x10, calibrated (RES1 != 0).
  - The preloader's Picachu step kept the raw eFuse (its RES0-13 equal ORIG_RES0-13).
- Our MCUPM driver (boot28) writes the constant FY_26G26G table once and has no path for adjusted voltages. Branch
  23v (c86fd6b09, never flashed) has the stock run-time update sequence (`mcupm_vmargin_apply`).
- Recommended design:
  - Port the fork's segmented INIT02 computation into the MCUPM cpufreq driver: four detectors, one per DVFS domain
    (LL, L, B, CCI), as the vendor does.
  - Write the result into the table that we hand the firmware at INIT_PTBL. The firmware path for the initial table
    is proven on hardware. The stock run-time path (+0x300 flag) never has been.
  - Each OPP is clamped to `max(floor, nominal - max_drop) <= v <= nominal`. Any failure or doubt leaves the nominal
    table, which is exactly today's kernel.
  - The run-time flag path comes second. It is needed for an on/off toggle within one boot and for temperature
    bands, and it is tested on hardware first.
- Estimate: 2 images minimum (A: compute and log only, plus a run-time apply through debugfs; B: apply at boot by
  default), 3 likely (one fix round). 5-7 device sessions. Details in s5.

## 1. What the fork's MT6893 SVS does (drivers/soc/mediatek/mtk-svs.c, merged "pr5-mt6893-svs" 48783d25a)

- OBS, binding: `mediatek,mt6893-svs` -> `svs_mt6893_platform_data` (mtk-svs.c:3536):
  - `use_atag_devinfo`, `segmented_init02`.
  - Registers: svs_regs_v2 at `svs@11278c00` (mt6893.dtsi:3634, 0x400, IRQ SPI 0xa8, clock infracfg_ao 4 "main").
  - The stock `eem_fsm@11278000` uses the same IRQ 0xa8 (live.dts).
- OBS, eFuse source:
  - The fork does not use nvmem. It reads `/chosen/atag,devinfo` (`svs_mt6893_read_atag_devinfo`, :2741):
    - word 0 = count;
    - data words 50..63 = 14 EEM words;
    - data word 30 = segment.
  - It refuses (-ENODEV, nominal) when:
    - the tree carries `chopin,devinfo-static` (the static chopin fallback);
    - the property is short;
    - RES1 == 0 ("uncalibrated");
    - FT_PGM < 2.
  - It does not check the segment.
- OBS, the devinfo source in our boot: the kernel swaps LK's FDT for our embedded tree.
  - setup.c `chopin_save_lk_devinfo()` copies LK's `atag,devinfo` before the swap.
  - The early_initcall `chopin_restore_lk_devinfo()` writes it into our `/chosen`.
  - Our boots log "CHOPIN-DTB: captured LK /chosen/atag,devinfo (884 bytes)" (several captures) and "CHOPIN-DTB:
    restored LK /chosen/atag,devinfo" (captures/run24/klog.txt, run25/klog.txt, run8a-dmesg.txt).
- OBS, decoded on this unit (device-snapshot/live.dts atag,devinfo, little-endian words; the expdb preloader log of
  boot 27z gives the same words):
  - FT_PGM 3, FT_BIN 0, segment 0x10, RES1 != 0.
  - The words the fork uses (RES 1-5, 7-13) are all non-zero; RES6 = 0 and is not used.
  - Picachu: "target pgm:0x3 seg:0x10". Every line ends in "WARN: RollBa..." (DER: rollback), and the final RES0-13 =
    ORIG_RES0-13. The fork's input therefore equals what stock EEM would have used on this boot.
- OBS, banks (`svs_mt6893_cfgs`, :2382; `svs_mt6893_banks`, :2915):

  | fork bank | OPP device it adjusts | subbanks (fuse words) | turn freqs MHz |
  |---|---|---|---|
  | 0 "CPU little" | cpu0 -> cpu_opp_table_ll (LL, 2000..500) | L (1, 2), 2 segments | 2000/1600 |
  | 1 "CPU big" | cpu4 -> cpu_opp_table_bl (L table 2600..437; cpu4-7 all point at it) | BL (3, 4, 5) + B (7, 8, 9), per-OPP max | BL 2800/2600/1740, B 3000/2600/1820 |
  | 2 "CCI" | `cci` device -> opp-table-cci (1700..520) | CCI (10, 11, 12) | 1700/1400/1200 |

  - EXT: the vendor has four detectors, one per DVFS domain (mtk_eem_internal.c):
    - EEM_DET_L = LL cluster, EEM_DET_BL = L cluster, EEM_DET_B = B core, EEM_DET_CCI.
    - Each detector runs on its own cluster's frequencies (`detid_to_dvfsid`, `mt_cpufreq_get_freq_by_idx`).
    - The same ctl0, turn frequencies, VCO 0x10, DVTFIXED 6, DETWINDOW 0xa28, DTHI/DTLO, AGECONFIG, DCCONFIG,
      CHKSHIFT 0x87 and EEMEN 5 (SEC_MOD_SEL 0) as the fork.
    - BL copies OPP14 to OPP15 (!SUPPORT_BL_ULV).
    - FT_PGM >= 2 selects BL_MAX_FREQ_BASE_V2 2600.
  - DER: the fork's register programming matches the vendor's. The fork deviates in two ways:
    - It merges BL and B onto the L frequencies, so it never computes the B core's own 2600..659 table.
    - It drops the vendor's MON phase (below).
- OBS, modes: INIT02 only (`mode_support = SVSB_MODE_INIT02`), no INIT01 and no MON.
  - Each subbank runs one INIT02 per frequency segment, slowest first (`svs_mt6893_run_subbank`, :2444): CORESEL,
    DESCHAR/TEMPCHAR/DETCHAR from the fuses, FREQPCT30 = the segment's end points.
  - It waits up to 5 s for the IRQ. `svs_mt6893_isr` takes INTSTS == F0_COMPLETE with SVSEN == INIT02 and reads
    VDESIGN30.
  - Each segment's two end voltages come from that read; the voltages between them are interpolated by frequency
    percentage.
  - EXT: the vendor's eem_init01() only calls eem_init02(). The vendor then enters MON (FEA_MON on all four CPU
    detectors, live.dts eem-initmon-* = 0x0f). In MON the hardware tracks the LVTS sensors (MTS/BTS) and re-raises the
    interrupt. eem_set_eem_volt() and get_volt_table_in_thread() then recompute the table with the current
    temperature offset and push it again.
- OBS, thermal input and result (`svs_mt6893_init02`, :2626):
  - per OPP: `v = clamp(max(subbanks) + guardband, vmin 0x20 = 600 mV, vmax 0x99)`, then `min(v, DT nominal)`, then
    non-rising.
  - guardband = +3 steps (18.75 mV) always. It is +8 (50 mV) if the bank's zone (cpu-little0-thermal for LL and
    CCI, cpu-big0-thermal for big) reads <= 18 C at probe.
  - The temperature is read once, at probe. A failed read counts as warm (+3).
  - EXT (P19): the vendor adds 0 between 18 and 85 C, +2/+3 steps from 85/95 C, and +8 at <= 18 C. At <= 18 C the
    vendor also raises the clamp by 8 above the table. Its floor is VMIN 0x18 = 550 mV.
  - DER: the fork is more conservative than stock above 18 C (+3 even when cool) and at the floor (600 mV). It is
    less generous at <= 18 C: capped at nominal, while stock may go up to nominal + 50 mV.
- OBS, how it applies:
  - `svs_adjust_pm_opp_volts()` (:645) -> `dev_pm_opp_adjust_voltage(opp_dev, freq, v, v, nominal)` on the OPP
    tables of cpu0, cpu4 and the `cci` device.
  - `svs_bank_resource_setup` does `devm_pm_opp_of_add_table(opp_dev)` and reads the 16 nominal (freq, uV) pairs
    from those tables.
  - The fork writes no regulator and no MCUPM. The consumers are the OPP-notifier users: mediatek-cpufreq (direct
    ARMPLL + MT6315) and mtk-cci-devfreq.
  - `dry_run` (module parameter) computes and logs only.
  - debugfs `/sys/kernel/debug/svs/{dump,<bank>/enable,status}`. `enable 0` restores nominal and `1` re-applies.
  - Suspend restores nominal; resume re-runs INIT02.
- DER, on our board:
  - (a) Our board sets `&svs { status = "disabled"; }` and `&cci { status = "disabled"; }`
    (mt6893-retroid-rp4pro-disabled.dtsi:61-63).
  - (b) With svs enabled and cci disabled, `svs_mt6893_platform_probe` -> `svs_add_device_link(svsp, "cci")` ->
    `of_find_device_by_node` = NULL -> -ENXIO. The probe fails ("failed to get OPP device for bank 2").
  - (c) Enabling `cci` would bind mtk-cci-devfreq, which has proc/sram supplies on MT6315 vbuck3 / vsram_proc2
    (mt6893.dtsi:6292): forbidden (M14).
  - (d) Even if it probed, the OPP voltages it adjusts are read by nothing: our cpufreq driver uses its own
    frequency tables, not the OPP library. The result would be logged and lost.
  - So the fork assumes the kernel-driven path. "Just enable the node" is either useless or unsafe.
- OBS config: CONFIG_MTK_SVS=y and NVMEM_MTK_EFUSE=y in the built obj-23z .config (/Volumes/rp4build/out-rp4pro/obj-23z).
  CONFIG_ARM_MEDIATEK_CPUFREQ is off and ARM_MEDIATEK_CPUFREQ_MCUPM=y (rp4pro_defconfig:108-109).
- UNK: whether the fork's MT6893 path was ever run on hardware (the PR does not say; chopin uses the direct path).

## 2. How stock EEM hands its result to MCUPM; what our driver has

- EXT (cpu-glitch.md s6.3, re-read here):
  - Chain: eem get_volt_table_in_thread() -> set_volt_cpu() -> mt_cpufreq_update_volt(id, tbl, 16) ->
    cpuhvfs_update_volt().
  - For one domain (0 LL, 1 L, 2 B, 3 CCI):
    `recordRef[36*id + i] = ((volt[i] & 0xfff) << 16) | (recordRef[...] & 0xffff)` for i = 0..15 (CSRAM
    +0x10 + 0x90*id + 4*i, bits 27:16 = vproc in 6.25 mV PMIC steps, low 16 bits = MHz kept).
  - Then `csram_write(0x300 + 4*id, 1)` (OFFS_EEM_S, "EEM Update Flag"). No IPI.
  - The vendor skips the update if any voltage is 0 and only sends a non-rising table.
- EXT: in MON the vendor repeats this on every MON interrupt. A temperature-band change rewrites the table at run
  time.
- OBS, our driver on boot28 (drivers/cpufreq/mediatek-cpufreq-mcupm.c):
  - The table is `static const fy_26g26g[64][4]`.
  - `mcupm_write_tables()` writes it once before INIT_PTBL.
  - `table_sane()` and `csram_intact()` compare against the constant.
  - There is no run-time voltage path, and the `mediatek,cpu-level` DT property is not checked against the eFuse
    (it is hard-coded `<0>`; the probe only refuses level != 0).
- OBS: branch rp4pro-boot23v (c86fd6b09, only that branch) adds:
  - an "effective table" (nominal + margin, each OPP capped at its domain's OPP 0);
  - `mcupm_vmargin_apply()` = the vendor sequence with mb() and read-back, refusing unless DVFS is running and the
    CSRAM frequency fields are ours;
  - `table_sane` extended to the effective table;
  - debugfs `vmargin`;
  - a boot-time parameter that bakes the margin into the initial table.
  - It was tested in the VM only (tools/stress/vmargin-ut.sh) and never flashed: the glitch root cause was found
    elsewhere (P32, LOG 2026-12-04 20:50).
- UNK (firmware): whether MCUPM clears the +0x300 flag, re-reads at once or at the next OPP change, and whether the
  flag changes anything else. Stock always sets it; mainline never has.
- OBS (P20): the firmware does not always run the table voltage. LL OPP 0 (table 1000 mV) ran with vproc2 962.5 and
  987.5 mV. The cause is UNK.
  - INF: the firmware may already apply its own correction. An SVS-lowered table could stack with it, so every test
    leg checks rail against table.

## 3. Recommended design

### 3.1 Shape
1. Compute: port the fork's segmented INIT02 engine (fuse parse, `run_subbank`, segment split, interpolation, merge)
   into the MCUPM cpufreq driver as a small `mcupm_eem` part, about 300 lines taken from mtk-svs.c.
   - Four single-subbank detectors as the vendor has them: LL (fuse 1, 2; LL frequencies), L (3, 4, 5; L
     frequencies; copy OPP14 to OPP15), B (7, 8, 9; **B frequencies 2600..659**), CCI (10, 11, 12; CCI frequencies).
   - The nominal (MHz, uV) pairs come from the same `fy_26g26g` the driver writes, so the frequency list is the one
     the firmware runs.
   - Hardware: map `svs` 0x11278c00 (0x400) as a new reg-name of the cpufreq node and enable clock infracfg_ao 4.
     Poll INTSTS/SVSEN with the ISR's exact completion test (F0_COMPLETE with SVSEN == INIT02), 5 s timeout, instead
     of requesting IRQ 0xa8.
   - The svs DT node stays disabled, so mtk-svs never binds and never touches the block.
   - Why in the driver and not in mtk-svs:
     - the CSRAM has one owner;
     - the computation must happen before INIT_PTBL, which rules out cross-driver probe order and deferral
       deadlocks;
     - no OPP-library, cpu-device or `cci` dependencies.
   - Alternative (not recommended): give mtk-svs an "MCUPM sink" mode (4 banks, no OPP lib, no cci link, results
     pushed through an exported driver call). This works only with the run-time flag path (s3.3), because SVS can
     probe after DVFS started.
2. Apply (v1, at boot): build an effective table, per domain d and OPP i:
   `eff[d][i] = min(nominal[d][i], max(svs[d][i] + guard, floor[d][i]))`, then make it non-rising, then
   `table_sane()`, then `mcupm_write_tables()` with `eff`.
   - INIT_PTBL, INIT_VOLT and DVFS_INIT are unchanged. This is the 23v boot-time path, and the firmware already
     consumes whatever table we hand it (P10/P11).
   - `guard` = +3 steps; +8 steps when the zone reads <= 18 C, or when the zone is not readable yet at probe (vendor:
     invalid temperature = low-temperature band).
   - `floor[d][i]` = max(600 mV, nominal - `max_drop`). `max_drop` is a module parameter, default 100 mV (INF; set it
     from image A's numbers).
     - It catches a decode or interpolation error. It is not a calibration limit.
     - Stock's only datapoint, vproc1 618.75 mV, is 31.25 mV under the lowest L/B nominal of 650 mV.
   - The CCI domain is in the same table (+0x1c0), so it needs no extra piece. The firmware picks the CCI OPP; vproc2
     follows max(LL, CCI).
   - Domain mask parameter `eem_mask` (default 0xf), so LL/L/B can be brought up before CCI if needed.
3. Firmware hand-off checks:
   - after write: read back the 64 table words against `eff` (existing csram_intact, retargeted);
   - debugfs `state` prints nominal / svs-raw / effective per OPP and "csram matches";
   - railwatch compares firmware rails (+0x32c) and PMIC read-back against max(eff) of the rail's two domains.
4. Kill switch and modes, module parameters on the kernel command line:
   - `mediatek_cpufreq_mcupm.eem=0` nominal (the default in image A), `1` compute and log only, `2` compute and apply.
   - `eem_mask`, `max_drop`.
   - Nothing is stored; a reboot without the parameter is today's kernel.

### 3.2 Failure behaviour (every case = nominal table, one dev_warn with the reason)
- No live devinfo (`chopin,devinfo-static`, short or missing property).
- RES1 == 0.
- FT_PGM < 2.
- **Segment != 0x10**: FY_26G26G and the fork's constants are only known for 0x10, and the vendor special-cases
  0x40.
- Picachu signature 0xA5 at the DRAM base in EEMSPARE0 + 0x60000 with words that differ from devinfo: stock would use
  Picachu's words.
  - v1 stays nominal and logs both sets. Reading it needs the 0x5ff00000 reservation, which our board tree has
    (rp4pro.dts:146).
  - INF: optional in v1. Skipping Picachu is only safe while it rolls back, as it does here.
- INIT02 timeout, HW error, CORESEL mismatch, or a zero VDESIGN30 for any segment of a detector: that domain stays
  nominal, the others proceed.
- Any computed OPP < floor, i.e. more than `max_drop` under nominal: that domain stays nominal (not clamped up: a
  value that far off means a wrong decode).
- Clock or register mapping missing: all nominal, and DVFS starts as today.
- Any `table_sane` or read-back failure with `eff`: rewrite with nominal and continue. If that fails too: today's
  abort path.

### 3.3 v2: run-time path (needed for an in-boot on/off toggle and for temperature bands)
- Port `mcupm_vmargin_apply()` from 23v, generalized from "nominal + N" to "any eff with floor <= eff <= nominal,
  non-rising".
- Every word stays within [final, nominal] during the ascending-index rewrite. DER from 23v: each OPP's voltage is
  between the old and new value at every step.
- Temperature bands (replaces the vendor MON offsets without MON): a 2 s delayed work reads cpu-little0 and cpu-big0
  to cpu-big3.
  - Band cold (<= 18 C, or the read fails) -> nominal.
  - Band hot (>= 85 C) -> nominal (INF: covers the unknown MON VOP rise at heat; the 82 C passive trip throttles
    first anyway).
  - Otherwise eff.
  - Hysteresis 3 C. Rewrite only on a band change.
- Suspend: after resume, re-check CSRAM against eff and re-apply if it differs. UNK whether MCUPM CSRAM keeps its
  contents across our suspend.
- Gate: the flag semantics test (s4 step A3) has to pass on hardware first.

### 3.4 GPU, CCI
- CCI: included (s3.1). It needs nothing unbuilt.
- GPU: left out.
  - EXT: vendor mtk_eem_config.h `ENABLE_GPU (0)`: stock does not run GPU EEM on MT6893.
  - The `eemgpu_fsm@1100b000` node shares its address with lvts_ap.
  - Our GPU DVFS sets 7_vbuck1 directly with its own OPP table (rp4pro-gpu.dtsi).

### 3.5 What has to be true on other units for this to be safe
1. Segment 0x10 / cpu level 0. Our MCUPM driver also assumes it without checking.
   - Recommendation, independent of SVS: the driver reads devinfo word 30 and refuses mode=1 on anything else. A
     tester with another bin would otherwise get FY_26G26G voltages, nominal or not.
2. Live LK devinfo restored (CHOPIN-DTB "captured"/"restored" lines); FT_PGM >= 2; RES1 != 0.
3. Picachu either rolls back (as here) or its words equal devinfo.
4. The same MCUPM firmware.
   - UNK: no version read-out is known. Testers on another stock OTA could carry another tinysys-mcupm. The existing
     liveness and "firmware follows request" checks are the only guard; log a CRC of CSRAM after INIT_PTBL as a
     fingerprint.
5. Results inside [nominal - max_drop, nominal] on every OPP of every applied domain.
6. A kill switch that testers can use without rebuilding: `mediatek_cpufreq_mcupm.eem=0` on the command line.

## 4. Test plan on the handheld (owner runs; flash = device write, owner's go first)

Baseline first: the glitch root cause is fixed (P32, image 23f+), so a nominal-voltage run must be clean before SVS
counts. Use the same image, `eem=0`.

### Image A (eem default 0; `eem=1` logs only; debugfs `eem_apply` = the run-time path for the flag test)
- A1 compute only (`eem=1`):
  - `dmesg | grep -i -E "eem|svs|CHOPIN-DTB"` must show:
    - devinfo restored;
    - "EEM efuse: FT_PGM=3 FT_BIN=0 seg=0x10";
    - Picachu state;
    - per detector, per segment: OPP range, VDESIGN30, v_hi/v_lo;
    - per OPP: nominal -> eff (delta) and the guard band with temperature;
    - "table NOT applied (eem=1)".
  - `cat /sys/kernel/debug/mtk-mcupm-cpufreq/state`: the CSRAM still matches nominal.
  - Expectations (INF):
    - every delta <= 0 and >= -max_drop;
    - the deltas grow toward the higher OPPs within a segment;
    - L or B at OPP 15 near 618.75 mV, the only stock datapoint (that OPP is UNK).
  - Repeat on a second boot and on a cold boot (handheld off >= 30 min). VDESIGN30 must be identical from boot to
    boot; only the guard may change.
- A2 rail check, still `eem=1` (nominal): `railwatch.py` at fixed OPPs (`glitchctl.sh fix` low/mid/top plus
  `gov performance`). This re-measures P20, the firmware's own deviation, as the reference.
- A3 run-time flag test: `echo 1 > .../eem_apply` (one domain first: B, the most isolated).
  - Read the +0x300..0x30c flags at once and after 20 ms / 1 s.
  - Move the cluster through another OPP, then read the rails.
  - Pass = the rail follows eff, and the flag behaviour is recorded (cleared or not). That is a FINDINGS line
    either way.
  - `echo 0` restores nominal: the rail returns.
  - Then all domains, then the stability legs below at eff, with the same-boot nominal leg as the control.

### Image B (eem default 2 = apply at boot; image A behaviour via `eem=0/1`)
- B1: dmesg "table applied", `state` shows csram = eff, railwatch at the fixed OPPs: each rail = max(eff) of its two
  domains, never below. A rail below eff means the P20 firmware correction stacks on ours. Stop, report, and lower
  `max_drop` or apply no SVS to that rail.
- Stability, eff vs nominal (nominal = reboot with `eem=0`; or, with v2, the in-boot toggle). Each leg is the
  existing tool:
  - `fpcheck` all cores 60 s (the 0-error baseline of 23f).
  - tools/stress `cpucheck` and `glitchprobe -t 110 -m all` at fix-low / fix-mid / performance / schedutil, each
    with `loginloop.sh 600`.
  - The PS2 load (armsx2) 20 min.
  - A suspend/resume cycle if suspend is in the image (check `state` after resume).
  - Pass = the same zero counts as nominal; any event at eff and none at nominal = stop, eff off, report the leg and
    the OPP.
- Temperature corners: a cold boot (zone <= 18 C, guard +8 logged), and a sustained load to the 82 C trip with the
  rails watched.

### Heat A/B (eff vs nominal; alternate the order ABBA, two pairs)
- Fan fixed (pwm1 128, fan trips disabled), the same room, cooled start: hottest zone < 40 C before each leg.
- Leg = `fpcheck` all-core 60 s plus a logger every 2 s: hottest zone, per-cluster kHz, firmware vproc1/vproc2, and
  battery power (current_now x voltage_now, discharging).
- Metrics:
  - time to the first 82 C passive trip;
  - peak zone at 60 s;
  - mean kHz of L/B over the leg (throttling);
  - fpcheck windows completed;
  - mean battery power.
- Game sample: one PS2 title, the same scene, 10 min per leg, with the same logger and the fps counter.
- Expected (INF): a few % lower power at the same kHz, or more kHz under the same trip. Effective-voltage deltas
  from A1 give the prediction: dynamic power ~ V^2 (1050 -> 1000 mV = about -9 %).

## 5. Risks, unknowns, estimate

| # | Risk / unknown | Tag | Handling |
|---|---|---|---|
| 1 | Firmware semantics of the +0x300 EEM flag (never run on hardware) | UNK | v1 avoids it (bakes at boot); A3 measures it before v2 |
| 2 | INIT02 only, no MON: at heat the vendor uses MON's VOP (temperature-tracked) + 2/3 steps; ours uses the static INIT02 + 3 | UNK | v1 always +3; v2 hot band -> nominal; trip at 82 C limits exposure |
| 3 | <= 18 C: stock may exceed the table by 50 mV, we cap at nominal (same as today's kernel). Boot warm, then cold, keeps +3 in v1 | EXT/INF | v1: probe-time +8 when cold; v2: cold band -> nominal |
| 4 | The firmware's own deviation (P20, 37.5 mV under the table at LL OPP 0) stacking with SVS | OBS/UNK | rail-vs-eff check in A2/B1; per-rail opt-out |
| 5 | Fork code never run on hardware by us; the computation is a port | UNK | A1 logs raw VDESIGN30 per segment; boot-to-boot repeatability; max_drop plausibility window |
| 6 | Picachu non-rollback on other units | EXT/UNK | detect signature; nominal if it differs (v1) |
| 7 | Other bins (segment != 0x10) and other MCUPM firmware on tester units | INF | segment check in SVS and in the DVFS start; CSRAM fingerprint log |
| 8 | Shared rails: LL with CCI, L with B; one domain's eff can be hidden by the other's need | DER | railwatch reads the rail; the mask isolates domains |
| 9 | Suspend: CSRAM retention under our suspend path | UNK | v2 re-check after resume; v1's table is re-written only at boot (no change from today) |
| 10 | Mild over-voltage relative to stock (+3 always) costs a little of the gain | DER | accepted; revisit after A1/heat data |

Estimate (images and steps):
- Code, no device, one step:
  - the port into the MCUPM driver;
  - the eem/eem_mask/max_drop parameters;
  - the segment and Picachu checks;
  - `state` extended;
  - `eem_apply` debugfs from 23v.
  Build and VM unit check (the existing vmargin-ut approach extended to eff tables), then image A.
- Device, image A: A1 (2-3 boots incl. one cold), A2 (one session), A3 (one session).
- Image B: apply at boot, plus fixes from A. B1 + stability (one long session), heat A/B (one session, ABBA), game
  sample (one session).
- v2 (bands + run-time toggle), only if A3 passes: image C plus one stability and one cold/hot session.
- Total: 2 images minimum, 3 likely (B needs a fix), 4 with v2. 5-7 device sessions.

## 6. Verified vs assumed
- Verified by reading (OBS/EXT):
  - the fork's code paths and constants;
  - our board's svs/cci disabled lines;
  - the devinfo capture and restore and its boot log lines;
  - this unit's eFuse header (FT_PGM 3, segment 0x10, RES1 set);
  - Picachu's rollback in the preloader log;
  - the vendor's four detectors, offsets, ENABLE_GPU 0, and the update sequence;
  - our boot28 driver has no voltage path;
  - the 23v code exists only on rp4pro-boot23v.
- Assumed (INF/UNK):
  - INIT02 polling instead of the IRQ is equivalent;
  - INIT02 needs no rail or clock state beyond the therm clock;
  - `max_drop` 100 mV;
  - the firmware treats a lowered initial table exactly like the nominal one;
  - the +0x300 flag semantics;
  - MON-vs-INIT02 behaviour at heat;
  - Picachu on other units;
  - the firmware version on tester units;
  - the P20 interaction.

## Image 28e notes (build agent, 2026-12-05; points where the code differs from or sharpens the design above)

Image 28e = image A, part A1 only (compute and log; the run-time `eem_apply` path of s4 A3 is NOT in it). Source read:
fork mtk-svs.c (rp4pro-boot28) and vendor UP01-Kernel eem_v2/mt6893 mtk_eem.c, mtk_eem_internal.c, mtk_eem_platform.c,
mtk_eem_config.h, mtk_defeem.h, mtk_eem.h (EXT, fetched again 2026-12-05 with gh api, not copied into git).

- s1 "the fork's register programming matches the vendor's": one exception. LIMITVALS.VMIN: fork 0x20 (600 mV,
  `MT6893_SVS_VMIN_SAFE`), vendor `VMIN_VAL` 0x18 (550 mV). The hardware bounds VDESIGN30 by LIMITVALS, so with the fork's
  value a raw result below 600 mV would read as 600 mV. 28e programs the vendor's 0x18 (the raw value stock sees) and applies
  the 600 mV floor in software afterwards. A raw value at the bound is logged as a WARN.
- Interpolation: the fork's `interpolate()` and the vendor's (mtk_eem.c: ratio = ceil((pct_str - pct_end) x 100 /
  (v_str - v_end)), v = v_str - floor(ceil((pct_str - pct) x 10000 / ratio) / 100)) round differently, up to one 6.25 mV
  step apart. 28e uses the vendor's formula (DER: same values as stock for the same VDESIGN30).
- Not in the fork or the design: the vendor subtracts one step from the BL and B results of phase INIT020 when the MCUCFG
  aging flag is set (`eem_aging`). On FY_26G26G neither BL (turn 2800) nor B (turn 3000) has an OPP in INIT020 (DER from the
  segment split below), so it changes nothing here; 28e does not read MCUCFG_AGING.
- Segments on FY_26G26G (DER from the vendor split rule and the driver's table; the boot log prints them): LL seg0 OPP0..3
  (2000..1625), seg1 OPP4..15; L (BL detector, base 2600) seg1 OPP0..5 (2600..1855), seg2 OPP6..15, seg0 unused; B (base
  2000) seg1 OPP0..6 (2600..1938), seg2 OPP7..15, seg0 unused; CCI seg0 OPP0..1, seg1 OPP2..5, seg2 OPP6..15. FREQPCT is
  relative to the vendor `*_MAX_FREQ_BASE` (L/LL 1000, BL 2600 with FT_PGM >= 2, B 2000, CCI 1000), so LL and CCI use
  percentages above 100 (up to 200); that is the vendor's encoding, not an error.
- s3.1.2 vs s3.2 (floor): the formula clamps UP to the floor, the failure list says "below floor = domain nominal, not
  clamped up". 28e does both, with two different floors: a candidate (raw + guard) more than `max_drop` (100 mV) under
  nominal = domain nominal (wrong-decode detector); otherwise effective = min(nominal, max(candidate, 600 mV)), then
  non-rising, then a final check (<= nominal, >= 600 mV, within 100 mV, non-rising) or the domain is nominal.
- Hardware access (s3.1.1 said "map svs as a new reg-name of the cpufreq node"): 28e takes reg and clock from the DISABLED
  svs node itself (checks reg = 0x11278c00/0x400, `clocks = <&infracfg_ao 4>` = CLK_INFRA_AO_THERM "infra_ao_therm", the
  same clock lvts_ap/lvts_mcu hold), so the device tree stays byte-identical to 28's. It also requires lvts-mcu
  (11278000, the thermal controller the SVS block sits behind; the fork device-links it) to be bound, else all nominal.
- Picachu (s3.2): vendor `get_picachu_efuse()`: base = EEMSPARE0 = eem_fsm 0x11278000 + 0xF20 = svs block + 0x320 (fork
  SPARE0); signature word at base + 0x60000 (bits 31:24 = 0xA5, bits 15:8 = word count, capped at 14), the words follow;
  the vendor ignores them if the first data word is 0. 28e: SPARE0 = 0 -> devinfo (as stock); SPARE0 = 0x5ff00000 (our no-map
  reservation) -> read and compare, any difference = all nominal; any other base -> all nominal (not read).
- Temperature for the guard: the fork reads one zone per bank (cpu-little0 for LL/CCI, cpu-big0 for big). 28e takes the
  coldest of the four zones of the domain (cpu-little0..3 for LL/CCI, cpu-big0..3 for L/B); any unreadable zone = +8.
- Timeout (s3.2 "the others proceed"): 28e stops after the first INIT02 timeout and marks the remaining detectors nominal, so a
  dead block costs at most 5 s of boot instead of 4 x 5 s. Error / zero VDESIGN30 / CORESEL mismatch: that domain nominal,
  the others proceed (as designed).
- Before touching anything, 28e reads SVSEN of all four detectors; any detector already enabled = all nominal, nothing
  written except CORESEL (restored). After INIT02 every detector is set back to SVSEN 0, its INTEN as found, INTSTS cleared,
  and CORESEL restored; the clock reference is dropped.
- UNK / INF kept from the design: polling vs IRQ equivalence; INIT02 needing nothing but the therm clock (the CPUs are
  online and the CPU-off idle states are still disabled at cpufreq probe time, about 1 s; mtk-mcupm-lp enables them at
  60 s); CORESEL bit 8 (the fork sets 0x0fff010x; the vendor keeps bit 8 only with CFG_LVTS_DOMINATOR, comment "get temp from
  AUXADC" otherwise) is the fork's choice, not verified against the vendor build's config.

## Image 28a notes (apply build agent, 2026-12-05) and the 28e boot-1/2 numbers against the vendor source

28a = image B (apply at INIT_PTBL with eem=2, all or nothing; details in handoff-integrator.md "Image 28a"). Design choice
recorded: the calibrated table goes in BEFORE the firmware start (s3.1.2), the +0x300 EEM flags are never written (s5 #1).

28e boots 1-2 (captures/run28e/): INIT02 completes on all four detectors (INTSTS 1, ~6 ms), identical VDESIGN30/VOP30 on both
boots, but raw is 106-181 mV under nominal at the top OPPs (LL OPP0 818.75 vs 1000, L/B OPP0 912.5 vs 1050, CCI OPP1 850 vs
1000), so every domain falls back under the 100 mV rule and 28a would apply nothing. Vendor source read again
(werunplugged/UP01-Kernel kernel-4.19 eem_v2/mt6893, fetched with gh api by a read-only research agent; file:line from that copy;
the two points marked "re-read" were re-read by the 28a agent):
- EXT (re-read): read_volt_from_VOP() (mtk_eem.c:2118) reads EEM_VDESIGN30, not VOP30, into volt_tbl, as 28e does. VOP30 =
  VDESIGN30 + DVTFIXED (6) in every capture (OBS); the vendor uses VOP only for logs. (The sibling mt6885 reads VOP30.)
- EXT (re-read): the per-OPP value handed to MCUPM (mtk_eem.c:1438-1503) = min(clamp(eem_2_pmic(volt_tbl + volt_offset +
  low_temp_offset + volt_aging), VMIN 0x18, VMAX 0x99), volt_tbl_orig + volt_clamp + t_clamp), then non-rising. Between 18 and
  85 C low_temp_offset = 0. eem_2_pmic(e) = e + 64 PMIC steps (400 mV base, 6.25 mV) as 28e.
- EXT (agent): volt_offset 0 (DT eem-offset 0xff = unchanged), volt_clamp 0, volt_aging 0 (never computed at boot); <= 18 C:
  +8 and the cap rises by 8 (max 0xB3); >= 85 C / >= 95 C: +3 (seg 0x10; the 2/3/6 values are seg 0x40 only); an invalid
  temperature only sets a flag (no +8: 28e's "unreadable = +8" is not stock); no DVTFIXED added, no max-drop rule, floor 550 mV.
  cpuhvfs_update_volt adds nothing.
- EXT (agent): DCCONFIG, AGECONFIG, RUNCONFIG, DETWINDOW, DETMAX, LIMITVALS, VCO, DVTFIXED 6, CHKSHIFT, CTL0, INTEN, EEMEN,
  DESCHAR/TEMPCHAR/DETCHAR packing, fuse decode, FREQPCT bases, turn points, interpolation and CORESEL bit 8 (CFG_LVTS_DOMINATOR
  = 1 in mt6893 mtk_thermal.h) all match 28e. Differences: the vendor never writes INIT2VALS or FREQPCT74 (28e writes 0 to
  both); CORESEL read-modify-write vs 28e's constant (same value here); vendor runs the four detectors overlapped by IRQ, 28e
  in sequence polled. No INIT01 in the vendor either.
- DER (agent): 28e's "VDESIGN30 at a LIMITVALS bound" WARN is a false alarm: VDESIGN30 is not bounded by LIMITVALS (L seg2 v_lo
  0x12, LL seg1 0x15 are below VMIN 0x18); the 0x18 bytes are VOP30's unused slots. In 28a this WARN still blocks the apply
  (all-or-nothing on any WARN), so on this unit 28a refuses for two reasons.
- INF (agent), ranked: (1) no port error: this chip's calibration is that aggressive and stock would hand MCUPM 28e's raw
  column (floored at 550 mV, capped at nominal; +50 mV at <= 18 C, +18.75 mV at >= 85 C); stock's two rail datapoints (vproc1
  618.75, vproc2 718.75 mV) equal computed L/B and CCI mid OPPs (OPP at the time UNK); (2) the block's TEMP input differs from
  stock (not logged: svs+0x50); (3) INIT2VALS non-zero on stock (svs+0x3c/0x40/0x44 not logged); (4) VDESIGN-vs-VOP is a vendor
  quirk (stock 37.5 mV more aggressive than VOP); (5) arithmetic error in the port: none found. Oddity: L seg1 and B seg1 both
  return VDESIGN30 0x3652 though MDES differs.
- Cheap next checks (no rule change): log svs TEMP (+0x50), INIT2VALS/DCVALUES/AGEVALUES (+0x3c/+0x40/+0x44) read-only per
  segment; on stock Android read /proc/eem/eem_dump (per detector/phase register snapshots incl. VDESIGN30 and TEMP) and
  /proc/eem/EEM_DET_{L,BL,B,CCI}/eem_cur_volt (per OPP eem= raw, pmic=, volt=) to compare with 28e directly.

## Image 31 notes (image-31 build agent, 2026-12-05; owner decision after P46)

31 = image 30 + the 28e computation + the 28a apply step, with the apply rules changed (details: handoff-integrator.md "Image 31").
- Why: P46 (OBS, rooted stock): stock's applied EEM codes = 28e's raw INIT02 codes, all 64, on 3 boots incl. cold; stock adds no guard at
  44-48 C and +3 steps at ~100 C. So the computation is right and the two 28a blockers were our own: the 100 mV rule (s3.1.2 `max_drop`,
  "INF; set it from image A's numbers": image A's numbers are 106-181 mV under nominal raw, up to 168.75 mV with the +3 guard) and the
  LIMITVALS WARN (a false alarm, "Image 28a notes").
- Rules in 31 (code, both layers): effective = min(nominal, max(raw + guard, 600 mV)), non-rising; guard +3 steps always (= stock's hot
  case; 18.75 mV above what stock runs at 44-48 C), +8 when the coldest zone of the domain is <= 18 C or a zone is unreadable (unchanged
  from 28e; the vendor's invalid-temperature case is not +8, ours stays more careful). Floor kept at 600 mV (the fork's VMIN; vendor
  550 mV): on this unit it lifts the slowest OPPs (LL OPP12-15, L OPP14-15, B OPP15, CCI OPP15) by up to 50 mV over raw + guard, a
  cost of nothing at those clocks. Never above nominal (stock may go nominal + 50 mV at <= 18 C: not done). All four domains or none.
- The 100 mV rule is replaced by a 200 mV sanity bound (MAX_DROP_STEPS / EEM_MAX_DROP_STEPS 32): a candidate more than 200 mV under
  nominal = that domain FALLBACK (= all nominal under all-or-nothing), and the offered table and the driver's own check refuse any OPP more
  than 200 mV under. Why 200: it only has to catch nonsense (a wrong fuse decode, a detector returning its floor code, an interpolation bug),
  not calibrate; this unit's largest real drop with the guard is 168.75 mV (CCI), stock has no such rule, and nonsense of the kinds above
  lands far lower (a dead VDESIGN30 byte of 0x18 at the top OPP = 568.75 mV with the guard, 481 mV under L/B nominal). DER: it leaves
  31.25 mV of headroom above this unit; a unit calibrated more aggressively than 200 mV would fall back to nominal (safe side), and the
  log line names the OPP.
- The "VDESIGN30 at a LIMITVALS bound" line is INFO (eem_info(): "eem: INFO ...", listed in debugfs eem) and never blocks. Every other
  WARN (v_hi < v_lo, the segment guard) still blocks.
- Expected on this unit (host test apply-ut31 with run28e/raw-boot1.txt; boots 2 and 3 identical): applied on all four domains, OPP0 LL
  837.5, L 931.25, B 931.25, CCI 912.5 mV (nominal 1000 / 1050 / 1050 / 1000); cold (+8) 868.75 / 962.5 / 962.5 / 943.75 mV.
- Unchanged and still UNK: the firmware running a lowered INIT_PTBL table exactly like the nominal one (never run on hardware); the P20
  firmware deviation stacking with ours (railwatch check); no MON / no run-time temperature bands (the +3 guard always on replaces
  stock's hot +3; stock at <= 18 C runs +8, ours too when the probe-time zone is cold).
