# RP4 Pro: how stock drives the fan, stock thermal limits, CPU voltage (EEM), kernel proposal

Date: 2026-12-05. Read-only research, no device commands. Tags: OBS seen in a file (cited file:line),
DER derived from OBS, INF inference, UNK unknown, EXT external source.
EXT = werunplugged/UP01-Kernel branch main, kernel-4.19 (the stock code base, cpufreq-fan.md s3: same
"yeet" print as stock dmesg), read 2026-12-05 via `gh api`, copies only in the session scratchpad.
"dmesg" = device-snapshot/dmesg.txt (stock fw 167). "b.java" = decompiled/RP3Settings/sources/p029j1/b.java.

## Summary
- Stock has NO thermal control of the fan in the kernel or in MTK thermal. The fan is set by the Retroid
  app RP3Settings from a user mode. Off / QUIET / SPORT / CUSTOM are fixed duty cycles that do not
  change with temperature. Only SMART follows a temperature: the board thermistor mtktsAP (not the die),
  sampled every 5 s. That explains the owner's report: warm with the fan off (mode off, which Normal
  performance mode selects), and slow changes when it runs.
- Our fan follows the die sensors, which jump about 40 C within seconds (43 -> 83 C in under 10 s,
  run28/04-fpab.txt). The die-sensor trips therefore switch the fan between off and full. The fix is to
  stop driving the fan from the die (section d1).
- Stock thermal control is MTK ATM, a power-budget controller. It engages above a die temperature of
  77 C, aims at a die (junction) temperature of 95 C while the board is cool, and releases below 75 C.
  It lowers the target to 63 C as the board goes from 47 to 50 C. Our 82 C step_wise passive trip is
  inside the range stock allows, so it is not the cause of our extra heat.
- Stock lowers CPU voltage per chip with AP-side EEM (eem_fsm @0x11278000), which rewrites the MCUPM
  CSRAM OPP table. Our driver writes the nominal table, and the firmware runs exactly the nominal
  voltages (L/B 2600 MHz = 1050 mV). We have no EEM: that is a real source of extra heat. Its size on
  this unit is UNK.
- Image 27z boot 1 ran cpu4-7 at 2600 MHz for the whole 60 s fpcheck (155.9 k windows). Image 28 is
  throttled to about 2.1 GHz average (127-135 k) whether deep idle is on or off. So the difference
  between the two images tracks the MCUPM handshake or the boot conditions. Nothing in the vendor
  source ties the handshake to active voltage (INF). Measure it with the driver's `state` file (s(c)).

## (a) How stock drives the fan

### Who writes it
- OBS: the stock kernel has no fan cooling device. The 134 cooling devices in device-snapshot/thermal.txt:1-134
  are mtk-cl-*, cpuNN, cpu_adaptive_N, *-sysrst, clnothingN, backlight and modem; none is a fan or PWM. The kernel
  driver drivers/misc/mediatek/mid/mid_custom.c only exposes sysfs `fan` (GPIO18 power) and `fan_pwm`.
  Its only error string is "fan_pwm level set error." (stock-image/Image strings). No ramp or timer strings
  were found (INF: it sets the PWM directly).
- OBS: the only writer is RP3Settings (com.retroidpocket.rp3settings).
  - Model check: ro.product.model "Retroid Pocket 4 Pro" (getprop.txt:821) selects class `f`. S0/f.java:60-62
    is `l()`. `m()` is the "4.0" model and does not match, because ro.vendor.retro.name is "4.0P"
    (getprop.txt:1017, S0/f.java:64-66). The selection order is at b.java:529-551.
  - Class f (b.java:320-410): `fan` = /sys/devices/platform/odm/odm:mid_custom/fan (0/1),
    `fan_pwm` = .../fan_pwm on a 0..ro.config.fan.pwm.max.value scale, default 520 (b.java:323). The property is
    absent from getprop.txt, so the scale is 520.
- OBS stock services (getprop.txt:214-217, 239; dmesg:9137-9139): `thermal`, `thermald`, `thermalloadalgod`
  and vendor.thermal-hal-2-0.mtk run. thermal_manager is a oneshot: it loaded the policy and exited at
  11.80 s (dmesg "Service 'thermal_manager' (pid 830) exited ... oneshot"). None of these touches mid_custom:
  the fan sysfs paths appear only in RP3Settings (perf-modes.md s1 scan; this note's grep of decompiled/).

### Modes -> duty (fan_mode = Settings key "fan_mode", default 0, T0/a.java:234)
| fan_mode | name | duty (% of 520) | pwm-fan 0..255 | temperature use | source |
|---|---|---|---|---|---|
| 0 | DISABLED (off) | 0, `fan` = 0 | 0 | none | b.java:366-368, 384-397 |
| 1 | QUIET | 30 % = 156 | 77 | none | b.java:369-370, 407-409 |
| 5 | SPORT | 50 % = 260 | 128 | none | b.java:371-374, 403-405 |
| 6 | CUSTOM | fan_speed * 100 / 35000 % (default 25000 = 71 %) | 182 | none | b.java:372, T0/a.java:235 |
| 4 | SMART | see below | | board sensor every 5 s | b.java:90-103, 110-112, 349-362 |
| UI maximum | c() = 80 % | | 204 | | b.java:334-337 |

- SMART (OBS b.java:349-362): T = the board temperature in C. Duty = 30 % if T < 65, (T - 35) % if 65 <= T < 110,
  and 75 % at 110 or above. It starts the runnable at b.java:110-112 (mode 4 only), which reschedules itself
  with `postDelayed(this, 5000L)` (b.java:101). So the duty is recomputed every 5 s. There is no averaging and no
  hysteresis besides the 5 s period and the slow sensor.
- Sensor (OBS T0/d.java:19, 43-55): the first readable, non-zero entry of a list whose first entry is
  /sys/class/thermal/thermal_zone1/temp. On stock thermal_zone1 is **mtktsAP** (thermal.txt:136; 34.3 C at idle
  while mtktscpu read 36.5 C, thermal.txt:152).
  - EXT mtk_ts_bts.c + mt6885/inc/tmp_bts.h:15-25: mtktsAP is the BTS board NTC on SoC AUXADC channel 0,
    NCP15WF104F03RC 100 kOhm NTC, 390 kOhm pull-up to 1.8 V.
  - OBS live.dts:299-304: tboard_thermistor1 io-channels <auxadc 0>.
  - OBS dmesg:2553: "mtkts_bts_prepare_table table_num=7" (table 7 = NCP15WF104F03RC, EXT bts.c:1114).
- DER: SMART is constant 30 % unless the board itself exceeds 65 C. In practice it is QUIET with a safety ramp.
- Coupling to the performance mode (OBS MtkSystemUI FanTile.java:66-93, perf-modes.md s5):
  - Normal sets fan_mode DISABLED, on a real change.
  - Performance sets QUIET, unless the fan is in SMART.
  - High sets SPORT, if the fan is DISABLED or QUIET.
- Other triggers (OBS RP3Settings com/ro/settings/trigger/h.java):
  - Screen off: SMART loop stopped, fan 0 (h.java:203-215). Screen on: mode re-applied after 500 ms (h.java:217-226).
  - Shutdown: fan 0 (h.java:228).
  - USB connected while the fan is off: an option switches to QUIET, and back when unplugged (h.java:53-72).
- OBS live state: `fan` 1, `fan_pwm` 156 = QUIET (device-snapshot/extra/mid_custom_vals.txt). This matches the
  stock default of performance mode 1 (perf-modes.md s2 notes).
- Owner's observation, explained (DER):
  - "Warm with the fan off": mode DISABLED, which Normal performance mode forces. Stock never turns the fan on
    from a temperature in that mode.
  - "Ramped slowly": SMART changes the duty by 1 % per C of a board NTC, at most once every 5 s.
  - UNK: any motor soft start in the fan itself.
- UNK: the stock PWM frequency (INF 25 kHz, cpufreq-fan.md s1).

## (b) Stock thermal limits and throttling

### Mechanism (OBS dmesg + EXT mtk_cooler_atm.c)
- thermal_manager writes at boot (dmesg:9156-9162):
  - `tscpu_write_atm_setting 0 2000 10 15 1 570 0 200 0`, applied as "0 2000 10 15 1 570 3094 676 2797".
    EXT parse order (atm.c:2350-2353): cooler id 0, first step 2000 mW, theta rise 10, theta fall 15,
    minimum budget change 1, CPU power min 570 / max 3094 mW, GPU min 676 / max 2797 mW.
  - Cooler 1: 1000 mW first step, CPU min 280 mW.
  - `tscpu_write_ctm 2 95000 63000 47000 50000 75000 58000 596300 10666 341300 5666 500 500 13500 -1`. EXT order
    (atm.c:2737-2742): ctm_on 2 (cATM+), MAX_TARGET_TJ 95 C, STEADY_TARGET_TJ 63 C, TRIP_TPCB 47 C,
    STEADY_TARGET_TPCB 50 C, MAX_EXIT_TJ 75 C, STEADY_EXIT_TJ 58 C, COEF_AE/BE 596300/10666,
    COEF_AX/BX 341300/5666, K_SUM_TT 500/500, CATMP_STEADY_TTJ_DELTA 13.5 C.
  - `cmd(22) disable SSPM thermal throttle(0)` (dmesg:9170).
  - mtktscpu trips: "trip temp 1 is over 57'C (77000)", "trip temp 2 ... (76000)" (dmesg:9180-9181). The full trip
    table is not printed (UNK).
  - PMIC zone trips 136/110/100/90/80/70/65/60/55/50 C with only a sysrst cooler (dmesg:9215-9217).
- Runtime (OBS dmesg:24689-24690, at 627 s): "krtatm_thread c 58911 p 38753 ...", "tjs 77000 ttj 95000 75000 on 2".
  - DER: the ATM cooler (cpu_adaptive_0) engages when mtktscpu > 77 C (TARGET_TJS[0]).
  - Target junction temperature 95 C. Exit when below current_ETJ 75 C (EXT atm.c:2060-2085).
- EXT atm.c:2062-2085: current_ETJ = min(75, max(58, 341.3 - 5.666 * Tpcb)), with Tpcb = MTK_THERMAL_SENSOR_AP, the
  same board NTC. For ctm_on 1, TTJ = min(95, max(63, 596.3 - 10.666 * Tpcb)). DER: board <= 47 C gives TTJ 95 C;
  board 50 C gives TTJ 63 C, a linear fall in between.
- ctm_on 2 (the stock value) takes TTJ from userspace (`ta_get_ttj()`, thermalloadalgod), or 75 C if userspace is
  not ready. Its algorithm is UNK; the observed TTJ was 95 C.
- Control: every ATM period (EXT default hrtimer 50 ms, clatm_initcfg.h; runtime period UNK) the CPU+GPU power
  budget moves with the error to TTJ. PPM then picks OPPs that fit the budget. This is not trip stepping.
- OBS stock behaviour (dmesg:10070-10107, 11168, 19460-19464, 20152-20153; Performance mode, fixed clocks):
  - mtktscpu ran 72-78 C during boot and app start.
  - set_adaptive_cpu_power_limit alternated 3094 mW (= the CPU maximum, i.e. no real cut) and 0.
  - "exit but Tc(76.7) > cetj(75)".
  - DER: in this capture stock ran its CPUs at 72-78 C without a real cut. No sustained all-core stock
    capture exists (UNK how stock behaves under fpcheck).
- Other limits:
  - pservice drops the CPU pin at mtktscpu >= 110 C (perf-modes.md s2).
  - mtktscpu-sysrst at 117 C is the EXT init default (tzcpu_initcfg.h); the runtime value is UNK.
- Stock thermal governors: CONFIG_THERMAL_GOV_BACKWARD_COMPATIBLE only, no step_wise or IPA, CPU_THERMAL off
  (research/stock-kernel-4.19.191.config:2889-2900). MTK's own coolers do everything.

### Ours, for comparison (OBS tree wt-boot23z, branch rp4pro-boot28)
- cpu-big0..3: passive 82 C (hysteresis 10 C), 90 C, 96 C. step_wise. Passive polling 100 ms, idle polling 1000 ms
  (mt6893.dtsi:6605-6650). Cooling cpu7 (L+B through the B map; mt6893-retroid-rp4pro-cpufreq.dtsi:38-102).
- Little zones: 90 C passive on cpu0.
- hot 95 C and critical 110 C on all eight zones (mt6893-retroid-rp4pro-thermal.dtsi).
- DER: our first throttle (82 C) is 5 C above stock's ATM entry (77 C) and 13 C below its target (95 C). Our limits
  are not more conservative than stock's in a way that explains the throttling.
- What differs:
  - (1) Stock throttles by power (smooth); ours by OPP steps.
  - (2) Stock runs EEM voltages (c).
  - (3) Stock's default mode pins LL at 1725 MHz (931 mV). Ours lets LL reach 2000 MHz (1000 mV) under load
    (run28/04: p0 2000000 throughout). INF: LL dynamic power about 1.34x stock's
    (2000 * 1.000^2 / (1725 * 0.931^2)).

## (c) Voltages and EEM/AVS

- OBS ours: the firmware runs exactly the nominal FY_26G26G voltages (21v-dmesg.txt:765-787):
  - LL 1000 MHz 750 mV, 1450 MHz 862.5 mV, 2000 MHz 962.5-1000 mV.
  - L 1855 MHz 893.75 mV, 2354 MHz 1000 mV, 2600 MHz 1050 mV.
  - B 1938 MHz 900 mV, 2600 MHz 1050 mV.
  - At OPP 15: 650 mV, the table value (perf-modes.md s4 table).
- OBS stock: 6_vbuck1 (vproc1, L+B) 618.75 mV, 7_vbuck3 (vproc2, LL+CCI) 718.75 mV
  (device-snapshot/regulators.txt:38,40).
  - DER: vproc1 is below every nominal table entry (minimum 650 mV), so stock ran a voltage under the nominal
    table. The OPP at that moment is UNK.
- EXT, stock CPU EEM is AP-side and active:
  - mt6893 cpufreq platform.h:13-16 defines EEM_AP_SIDE under MCUPM.
  - hybrid.c:1628-1650 `cpuhvfs_update_volt` writes the EEM voltage into bits 27:16 of each CSRAM table entry and
    sets the flag at CSRAM +0x300 + 4*cluster.
  - mtk_cpufreq_main.c:930-944 is the EEM update action.
  - eem_v2/mt6893/mtk_eem.c:1466-1503: voltage = clamp(EEM result + offset + temperature offset + aging,
    VMIN 0.55 V, VMAX 1.11875 V), then min(.., nominal + volt_clamp).
  - live.dts:8633-8657: eem-clamp-* = 0 and eem-status 1.
  - DER: EEM can only lower each OPP below nominal (or keep it). Exceptions: a positive temperature offset at
    high temperature (HIGH_TEMP_OFF 2-6 steps above 85/95 C, eem_config.h:264-283), and still capped at nominal.
- OBS stock kernel: CONFIG_MTK_PTPOD=y (config:1525), strings mt_cpufreq_update_volt / "[CPU][EEM]" in
  stock-image/Image.
- DER: our kernel has no EEM, so every CPU OPP runs at nominal, at or above stock's voltage.
  - INF: typical EEM savings at the top OPPs are tens of mV. For example, 1050 -> 1000 mV would cut dynamic power
    about 9 %.
  - The real per-OPP values for this chip are UNK. They are readable only on stock (/proc/eem/*/eem_dump_vol on
    Android), or by porting EEM.
- MCUPM handshake (S23: ARMPLL_MODE 2, BUCK_MODE 2, PWR_CTRL_EN 7, AP_READY 1).
  - INF from the vendor names (mtk_lp_plat_apmcu_mbox, suspend.md S23/Z7): these give MCUPM control of the CPU
    buck and ARMPLL during MCUSYS-off, i.e. idle and suspend. Nothing in the vendor cpufreq/EEM source reads them.
  - UNK: whether the encrypted firmware (cpufreq-fan.md s6) changes buck mode or voltage behaviour once AP_READY
    is set.
  - OBS hint that it might: 27z boot 1 ran cpu4-7 155.9 k windows (2600 MHz for 60 s, run27z/02). Image 28 ran
    127-135 k with the 82 C trip active within 10 s, with deep idle on and off alike (run28/04).
  - Not excluded: room or handheld temperature, fan state, the first-run start temperature.
- Test (owner runs; the fpm.sh A/B already started):
  - Every 2 s under fpcheck before and after `zmcupm.sh apply`, log
    `cat /sys/kernel/debug/mtk-mcupm-cpufreq/state` (firmware vproc/vsram from CSRAM +0x32c, and the PMIC rails read
    live by mcupm_sample_rails, driver lines 983-1076), plus the hottest zone and the windows.
  - Same OPP and higher vproc after M -> the handshake changes voltage.
  - Same vproc but higher temperature at the same OPP -> buck mode or efficiency changed, or ambient.
  - Fix the fan at one level (pwm1 128, zones' fan trips disabled) during both legs so the fan is not a variable.

## (d) Proposal for our defaults

### d1. Fan (priority: removes the erratic behaviour)
1. Stop driving the fan from the die zones. (Sure: stock never does; OBS above.)
   In mt6893-retroid-rp4pro-fan-pwm.dtsi:
   - `cooling-levels = <77 128 191 255>;` gives state 0 QUIET 30 % (the stock default), 1 SPORT 50 %, 2 SMART top
     75 %, 3 full.
   - Delete the 50/60/70 C trips and maps on cpu-big0..3. Keep ONE emergency trip per cpu-big zone:
     `trip-fan-emergency { temperature = <90000>; hysteresis = <20000>; type = "active"; };` mapped
     `cooling-device = <&fan 3 3>;`.
   - Effect: fan at 30 % from probe, full only above a 90 C die, back to 30 % below 70 C.
   - Confidence: medium.
     - INF: pwm-fan applies level 0 when the thermal core first evaluates the zone.
     - INF: at 90/70 C the emergency trip toggles rarely, because the 82 C passive trip holds the die below 90 C.
   - Test: boot, `cat /sys/class/hwmon/hwmon*/pwm1` = 77 at idle; fpcheck 60 s: pwm1 stays 77 unless a zone
     passes 90 C; listen: a steady fan, no on/off cycling.
2. Userspace fan modes (rp4-init or a small script; sure that this mirrors stock, the values are OBS):
   - off: `echo 0 > pwm1`, plus `echo 3 > pwm1_enable` to cut GPIO18.
   - quiet: 77. sport: 128. custom: 182.
   - Screen off: 0. Screen on: re-apply the mode.
   - A write to pwm1 holds until the thermal core changes the cooling state. Only the emergency trip does that.
3. SMART (INF, tune on the handheld):
   - Until a board sensor exists: a 5 s loop over the hottest cpu-big zone averaged over the last 5 one-second
     samples. Duty 30 % below 70 C, then 30 + 3 * (T - 70) % up to 75 % at 85 C. At most +/-5 % per 5 s step.
   - Once the board NTC exists: the exact stock curve on it (30 % below 65 C, then T - 35 %, 75 % from 110 C,
     every 5 s).
   - Test: game session, log pwm1 and temperature every second; the duty must change at most every 5 s, by <= 5 %.
4. Board sensor (what stock really follows; medium-low confidence, needs a test image):
   - AUXADC @0x11001000: the mainline mt6577_auxadc has no mt6893/mt6768 match (drivers/iio/adc/mt6577_auxadc.c:312-319).
     Add "mediatek,mt6765-auxadc" data (INF same IP generation) and clock CLK_INFRA_AO_AUXADC (26, mediatek,mt6893-clk.h:213).
     The vendor dtsi clock 0x25 is vendor numbering. CONFIG_MEDIATEK_MT6577_AUXADC is =m today.
   - Add `ntc-ap { compatible = "murata,ncp15wf104"; pullup-uv = <1800000>; pullup-ohm = <390000>; pulldown-ohm = <0>;
     io-channels = <&auxadc 0>; #thermal-sensor-cells = <0>; }` (EXT tmp_bts.h:15-25; NTC to ground, so no
     `connected-positive`) and enable CONFIG_SENSORS_NTC_THERMISTOR (not set in obj-23z .config:4905).
   - Add a thermal zone "board" on it with polling-delay 5000.
   - Test: its reading must sit 2-5 C under the cpu zones at idle (stock 34.3 vs 36.5) and rise over tens of
     seconds under load.
   - UNK: the AUXADC calibration bits and whether channel 0 is wired as on stock (OBS stock DT says so).

### d2. Thermal
1. Keep step_wise with the 82/90/96 C passive trips on cpu-big and 90 C on the little zones, hot 95, critical 110.
   - Sure that this is safe: run21v/run28 show it acting. It is within stock's envelope.
2. Optional: move the cpu-big alert trip 82 -> 85 C (hysteresis 10 C). Stock lets the die run to a 95 C target with
   ATM engaging at 77 C.
   - Confidence: low-medium (UNK: LVTS mainline calibration vs stock tscpu on the same die).
   - Test: fpcheck 60 s; zones must level below 92 C; the windows count rises.
3. IPA (power_allocator) is built in (obj-23z .config:4999) but needs an energy model:
   - no dynamic-power-coefficient in any of our dtsi files (grep: 0 hits);
   - the MCUPM driver does not register an EM.
   - Not a default now. It is the closest mainline match to stock ATM (budget-based, smooth); a later item once
     the voltages per OPP are final (EEM).
4. Heat at the source, by expected effect:
   - (i) Settle the handshake question (s(c) test).
   - (ii) Default LL max 1725 MHz while the screen is on (stock's default Performance pin). Confidence medium;
     test fpcheck windows and temperatures vs now.
   - (iii) A later EEM port: eem_fsm init + per-OPP voltages written into the CSRAM table (hi 16 bits) + the
     +0x300 flag, exactly as stock. This is the main voltage gap. Large work; needs efuse PTPOD and LVTS readings.

## (e) Unknown
- The stock mtktscpu trip table beyond trips 1/2 (77/76 C) and the coolers bound to them. The .tp config files are
  obfuscated (perf-modes.md s6).
- thermalloadalgod's cATM+ TTJ algorithm. The ATM period at runtime.
- The stock per-OPP EEM voltages on this chip. The OPP at the moment of the 618.75 mV reading.
- Whether the MCUPM handshake changes active voltage or buck mode (test in s(c)). Why 27z boot 1 did not throttle.
- The PWM frequency and polarity of the stock fan driver. Any fan motor soft start.
- The board NTC on mainline: AUXADC calibration and the exact resistor network (EXT defaults; not measured).
