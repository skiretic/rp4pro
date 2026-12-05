# Dual charging (SGM41513 + MT6360) under mainline: design (follow-up to image 30)

2026-12-05, image-30 agent. Design only: nothing here is built. Image 30 ships the safe minimum (SGM41513 charging OFF at
every boot, MT6360 alone; research/handoff-integrator.md "Image 30"). Tags as in TESTING.md s1. Sources: research/
charging.md (stock analysis), handoff "Image 29i" (SGM41513 register table, EXT datasheet SG Micro SGM41513/A/D Rev. Sept
2022), device-snapshot/live.dts (stock DT), device-snapshot/dmesg.txt (stock fw 167 kernel log), LOG 2026-12-05 12:14
(SGM state read under mainline), tree rp4pro-boot30.

## 0. Answer first

- Goal: stock-like speed (stock measured 1.6-1.8 A into the battery from a 5 V / 1.5 A PD source, OBS charging.md s0.2)
  with the SGM41513 carrying the bulk and the MT6360 finishing, CV never above 4.35 V on either chip, every current at or
  below stock's.
- Architecture: two plain power_supply charger drivers (an rp4pro-local SGM41513 driver with the correct nonlinear tables,
  and upstream mt6360_charger with a small local patch) plus ONE small rp4pro coordinator (a platform driver, a single
  delayed work, 10 s period like stock's charger_thread) that owns the split and the handover. No charger-manager: it is
  not suited (see s2). No upstream SGM41513 driver exists (checked: this 7.3.4 tree has bq256xx and sgm41542 only, both with
  a linear 60 mA ICHG table that would mis-program the SGM41513; no sgm41513 series on the lists found 2026-12-05).
- Fail-safe rule: the SGM charges only while the coordinator is alive and kicks the SGM's I2C watchdog; every fault path
  (coordinator stops, kernel hangs, suspend, driver unbind, unknown state) ends with the SGM at CHG_CONFIG 0, or at its
  power-on defaults whose VREG (4.208 V) is below 4.35 V. Details s3.
- It needs four facts we do not have yet (s7); the two that block a build are the per-chip current split under our kernel
  (to validate the handover) and whether stock's 4.40 V SGM CV is reached before stock's handover (to choose our handover
  threshold). Each has a read-only or owner-approved test listed.
- Order: image 30 (safe minimum) -> 31a (MT6360 alone at stock's own values, charging.md s3 1a) -> 31b (SGM driver, still
  CHG_CONFIG 0, exposes registers read-only through power_supply) -> 31c (coordinator, SGM on, 500 mA cap first) -> 31d
  (stock currents).

## 1. What stock does (OBS unless tagged; charging.md s1)

| Item | Stock value | Source |
|---|---|---|
| Algorithm | "DualSwitchCharging", charger_thread every 10 s | live.dts:4028; dmesg |
| Battery CV (MT6360) | 4350 mV (battery_cv 0x426030) | live.dts:3963 |
| SGM CV | 4400 mV (REG04 0x88, DT usb-vreg 0x1130), never changed at run time | dmesg:3361; live.dts:8430 |
| Handover | dual_polling_ieoc 750 mA: when the current falls below it, chg2 (SGM) off, chg1 (MT6360) finishes to 150 mA IEOC | live.dts:4018; INF from the vendor algorithm name and the value; the exact compare (ibat? chg2 current? hysteresis?) UNK |
| Split at 5 V / 1.5 A PD | SGM ibat2 1.48-1.70 A, MT6360 ibat1 0.03-0.20 A; total 1.6-1.8 A | dmesg:20446ff |
| SGM run-time setting | IINDPM code 14 = 1500 mA, ICHG code 48 = 1500 mA, charge enable 1 | dmesg ("sgm41513_set_input_current ... 14", "set_current register_value = 48") |
| MT6360 run-time setting | AICR 1500 mA, ICHG 1500 mA, CV 4350, IEOC 150, MIVR 4200 -> 4600 dynamic | dmesg mt6360_dump_registers |
| DT tables | chg1_ta_ac 1800 mA, chg2_ta_ac 1860 mA, ac input 3000, usb 500, chg2_eff 120, slave_mivr_diff 100 mV | live.dts:3947-4034 |
| SGM watchdog / safety timer | both OFF (REG05 0x87) | dmesg:3364 |
| JEITA | CVs 4.04-4.34 V by band (T0..T4 0/0/10/45/50 C), but battery temperature fixed 25 C on this unit, so never acts | live.dts; FINDINGS B3 |
| PD | 9 V 2 A + PPS sink PDOs; only a 5 V 1.5 A contract ever observed | charging.md s1.5 |

So stock's total never exceeded ~1.8 A at 5 V. Stock's SGM CV is 4.40 V; stock keeps the battery at 4.35 V only through
the handover. Our design does NOT copy the 4.40 V: the SGM gets VREG 4.35 V (code 15, EXT datasheet: "n = 15: 4350 mV") or
lower, so the battery cannot pass 4.35 V even if the handover never happens.

## 2. Architecture options

| Option | Verdict |
|---|---|
| A. Upstream sgm41542 or bq256xx driver for the SGM41513 | Rejected: both encode ICHG as 60 mA x code (SGM41513: nonlinear, code 48 = 1500 mA; bq256xx would write code 25 = 300+... for "1500 mA", i.e. the wrong current), ITERM/IPRECHG tables differ, the part-number check rejects PN 0000, and both claim the IRQ (GPIO5) and register an OTG regulator. Patching them in means a third chip variant with its own tables = the same work as a small driver, plus the risk of an upstream change re-binding with other defaults. |
| B. charger-manager (drivers/power/supply/charger-manager.c) | Rejected: it is a full/not-full and temperature on/off supervisor for regulator-style chargers; it has no current split, no per-charger CV, and it is in maintenance mode upstream. |
| C. Userspace (ROCKNIX daemon) writing sysfs | Rejected for the safety part: a crashed daemon must not leave the SGM charging. Userspace may still set user limits (charge_control_end_threshold style) on top. |
| D. Two power_supply chargers + a small rp4pro coordinator in the kernel | CHOSEN. Each chip driver is plain and testable (sysfs read-back of every value); the coordinator holds the policy in one place, is the only writer of enables/currents, and its liveness is what keeps the SGM charging (watchdog, s3). |

Pieces of D:
1. rp4pro-sgm41513 (grows from image 30's guard): regmap with the nonlinear ICHG/ITERM/IPRECHG tables of the datasheet,
   power_supply "sgm41513-charger" (POWER_SUPPLY_TYPE_USB as bq256xx does, with status / charge_type /
   constant_charge_current / constant_charge_voltage / input_current_limit readable; writes only from the coordinator through
   an exported in-kernel API, sysfs read-only). Probe still leaves the
   chip at CHG_CONFIG 0 (image 30's state). Hard caps in the driver, not in DT: VREG <= 4350 mV, ICHG <= 1500 mA,
   IINDPM <= 1500 mA, EN_TERM 1, TREG 120 C kept, OTG never set. No IRQ in the first version (polling is enough at 10 s;
   GPIO5 wiring UNK). No GPIO127 (s7 D1).
2. mt6360_charger (upstream, =m today): local patch so ICHG / CV / IEOC / AICR caps come from the monitored battery
   (simple-battery: constant-charge-current-max 1500000, constant-charge-voltage-max 4350000, charge-term-current 150000)
   and AICR follows the TCPM source psy (charging.md s3 1a). That is image 31a, valuable alone.
3. rp4pro-dualchg coordinator: platform device under / with phandles to both chargers, the TCPM psy and the battery psy
   (rp4pro_battery, BATADC voltage). One delayed work every 10 s while VBUS is present (power_supply notifier wakes it on
   plug / unplug), state machine s4.

## 3. Fail-safe (the rule every other part obeys)

- The SGM charges only in coordinator state BULK, and only with its I2C watchdog ON (REG05 WATCHDOG = 01, 40 s) and kicked
  (REG01 WD_RST) by the coordinator every 10 s. If the coordinator, the I2C bus or the kernel stops, the watchdog expires
  within 40 s and the chip falls back to its power-on default mode (EXT datasheet p.23): VREG 4.208 V, ICHG 1.98 A,
  IINDPM kept. That is still charging (CHG_CONFIG resets to 1) but to 4.208 V, below the 4.35 V cell limit; the MT6360 then
  finishes at its own CV 4.35 V. This is the only failure mode where the SGM charges without the coordinator, and it is
  bounded below the cell limit. The 1.98 A default current is above stock's 1.5 A: acceptable only because the input is
  limited by IINDPM (kept across a watchdog reset, p.23) which the coordinator sets to <= the PD contract and <= 1500 mA.
  (To validate on hardware: s7 D4.)
- Leaving BULK (handover, unplug, fault, suspend, shutdown, reboot, unbind) = CHG_CONFIG 0 first, then watchdog OFF so the
  0 sticks (watchdog expiry would set CHG_CONFIG back to 1). Order matters and is the same as image 30's probe.
- Safety timer: EN_TIMER 1, CHG_TIMER 0 (7 h) while in BULK (stock had it off; on is the safer side).
- The MT6360 keeps its own safety timer (stock 12 h) and its charger watchdog as upstream sets them.
- Boot: the SGM driver probe always writes image 30's state (charging off, VREG 4.208 V, watchdog off) before the
  coordinator exists. A kernel without the coordinator (image 30, older images run after image 30) therefore stays safe.
- reboot / shutdown / kexec hooks: coordinator .shutdown and a reboot notifier run "leave BULK". If they do not run (panic),
  the 40 s watchdog does it.

## 4. Handover and state machine

States: OFF (no VBUS) -> PRECHECK -> BULK -> TAPER -> DONE, plus FAULT.
- PRECHECK (on VBUS, every 10 s): battery present, BATADC voltage valid, board / battery temperature in band (s5), MT6360
  online, SGM PN ok and no REG09 fault (REG09 read here is fine: the coordinator owns the chip; the first read after
  attach is logged as history). Input budget known: Ibudget = min(TCPM current_max (PD or Type-C Rp current), 1500 mA);
  no contract / BC1.2 SDP -> 500 mA (stock usb_charger_current) and NO BULK (the MT6360 alone handles 500 mA).
- BULK (Ibudget >= 1000 mA, Vbat >= 3.0 V and < 4.25 V): SGM ICHG = 1500 mA (stock's),
  VREG 4.35 V (code 15) [or 4.208 V for the first image, s8]; MT6360 AICR 500 mA, ICHG 500 mA, SGM IINDPM = Ibudget -
  500 mA (both chips share VBUS; the sum of input limits must stay <= the contract: SGM IINDPM + MT6360 AICR <= Ibudget). Stock's
  measured split (ibat1 0.03-0.2 A) says the MT6360 contributes little in bulk; giving it 500 mA input is within stock.
- Handover BULK -> TAPER: when the SGM's charge current (or, until that is measurable, the battery current from the gauge,
  s7 D2) falls below 750 mA (stock dual_polling_ieoc) for 2 consecutive polls, OR Vbat >= 4.25 V (a voltage guard stock did
  not need because its SGM CV did the tapering at 4.40; ours ends at 4.35 V anyway), OR the SGM reports CHRG_STAT 11
  (terminated) or CV regulation: SGM CHG_CONFIG 0 + watchdog off; MT6360 AICR = Ibudget, ICHG 1500 mA, CV 4350, IEOC
  150 mA (stock's chg1 values) finishes.
- TAPER -> DONE: MT6360 reports charge done (IEOC). Recharge: MT6360 hardware recharge only; the SGM is NOT re-enabled
  until the battery is below 4.05 V (avoids 10 s on/off cycling near full; value INF, choose after D3).
- FAULT: any read error, PN change, REG09 fault, temperature out of band, VBUS OVP -> leave BULK, MT6360 at 500 mA, log;
  retry PRECHECK after 60 s; three faults in 10 min -> SGM disabled until unplug.

## 5. Thermal / JEITA

- Battery temperature is not measurable on this unit (stock fixes it at 25 C, FINDINGS B3; no battery NTC found). Use the
  image-29 board-thermal zone (NTC near the battery side, INF) with stock's JEITA band edges applied to the board sensor,
  which runs warmer than the cell (conservative): < 10 C or > 45 C: no BULK (MT6360 alone, 500 mA); > 50 C: charging off
  on both chips (MT6360 HZ / charge disable); hysteresis 3 C (stock max_charge_temp_minus_x_degree 47 for the 50 C cut).
- Die temperature: SGM TREG 120 C (stock) and THERM_STAT bit read each poll (in regulation 3 polls in a row -> drop SGM
  ICHG one step); MT6360 TREG as upstream.
- Optional later: the coordinator registers a thermal cooling device (states 0..3 = full, SGM 1000 mA, MT6360 only,
  off) so a passive trip on board-thermal can act between polls.

## 6. PD / input limits and suspend

- Input: Ibudget from the TCPM source psy (current_max, voltage_max); sink PDOs stay 5 V only (today's PDO_FIXED(5000,
  3000)). 9 V is out of scope (stock never showed a 9 V contract on this unit; the DT 9 V currents 2.05 A input / chg1
  1.8 A / chg2 1.86 A would be the caps if it is ever added). The sum SGM IINDPM + MT6360 AICR <= Ibudget at every write;
  writes are ordered so that the sum never exceeds the budget transiently (lower first, then raise).
- Contract change (PD renegotiation, Rp change): TCPM psy notifier -> immediate poll; budget down -> lower limits first.
- Suspend (s2idle): the coordinator leaves BULK in .suspend (prepare): SGM off, watchdog off (a 40 s watchdog would expire
  during sleep and switch the SGM back to defaults = charging at 4.208 V unmanaged; INF acceptable but avoidable). The
  MT6360 keeps charging on its own at its programmed values (its CV 4.35 V and IEOC hold in hardware). Resume: PRECHECK.
  Cost: slower charging while asleep (MT6360 only, up to 1.5 A input). No wakeups needed for charging.
- Power-off charging (LK): not ours; LK programs only the MT6360 (expdb1). The SGM stays at whatever the last kernel left:
  with this design always CHG_CONFIG 0 (leave BULK on shutdown) or default mode (4.208 V) after a watchdog expiry.

## 7. Data still missing, and the smallest test for each

| # | Missing | Why it matters | Smallest test (all on image 30 unless noted) |
|---|---|---|---|
| D1 | nCE (GPIO127) wiring / polarity | A hardware enable would be a second, register-independent off switch; today only CHG_CONFIG is used | Read-only on image 30: GPIO127 is output low (OBS 12:07 on 28) and the SGM charged with CHG_CONFIG 1 (OBS 12:14) => nCE low enables, i.e. INF wired directly (active low, no inverter). Confirming test needs a write: owner-approved, with the cable in and CHG_CONFIG 1 set by hand (as at 12:14), drive GPIO127 high through debugfs/gpioset for 10 s and read REG08: CHRG_STAT 00 => direct wiring proven. Not needed for image 30. |
| D2 | Per-chip current under our kernel | Validates the split and the handover; the gauge gives only the battery total | (a) MT6360 has an ADC (IBUS/IBAT, upstream mt6360-adc IIO): read it with the SGM off then on (owner-approved hand write REG01 0x8b -> 0x9b for 60 s, cable in, then back to 0x8b). (b) USB-C meter on the source side: Ibus with SGM off vs on. (c) rp4pro_battery voltage slope. |
| D3 | Stock's exact handover compare (which current, hysteresis, re-enable threshold) | Our thresholds are INF from the DT value 750 mA | Read-only: stock kernel log in device-snapshot/dmesg.txt / expdb shows "mtk_dual_switch_charging_run" lines; a stock charge from ~80 % to full with `dmesg -w` saved (boot stock, owner go to switch slots) shows the moment chg2 is turned off and the ibat values around it. |
| D4 | SGM watchdog default-mode behaviour on this chip (CHG_CONFIG back to 1? IINDPM kept?) | The fail-safe in s3 depends on it | Owner-approved, cable OUT (no charging possible): set REG05 WATCHDOG 01 (40 s), wait 60 s, read REG09 twice + REG00/01/02/04/05: expect REG09 bit 7, REG01 0x1a-like, REG04 0x58, REG00 kept. Then rerun image 30's state (reboot into image 30). |
| D5 | Does stock's SGM reach its 4.40 V CV before the handover? | If yes, stock itself held the cell above 4.35 V at times | Read-only stock log (D3 run): Vbat at the chg2-off moment. |
| D6 | Battery capacity / rated charge current | Upper bound for ICHG total; stock total 1.8 A is the cap we use | Label on the cell or Retroid spec; gauge design capacity from stock fuelgauged config (pulled/). |
| D7 | GPIO5 (SGM nINT) wiring | Only for an IRQ-driven version | Read-only: pin state with the cable in/out (`grep '^pin 5 '` debugfs) shows a pulse level change only if wired; not needed (polling). |
| D8 | Board NTC vs cell temperature | JEITA on the board sensor | Read-only: board-thermal during a long charge vs touch temperature of the back; later with a thermocouple. |

## 8. Build order and checks (each its own image, each with a fallback)

1. Image 30 (this): SGM off at boot. Pass = REG01 bit 4 = 0, REG04 0x58, REG05 watchdog 00 after every boot.
2. 31a: MT6360 alone at stock's chg1 values (ICHG 1500, CV 4350, IEOC 150, AICR from the contract, cap 1500). Measure
   charge time 20 -> 80 % and the voltage at Full (<= 4.36 V).
3. 31b: the full SGM driver, probe = image 30's state, power_supply read-only; check its decoded values against i2cget.
4. 31c: coordinator with the SGM capped at ICHG 500 mA, IINDPM 500 mA, VREG 4.208 V for the first run (all below stock),
   handover at 4.10 V; log every transition. Then 31d: stock currents (1500/1500), VREG 4.35 V, handover per D3.
Check pattern as for every image: byte-identical objects vs the base except the named ones, FP/SIMD scan, controls that
must fail, plus an emulated-register test of the coordinator's state machine (as check30.sh does for image 30's probe).
