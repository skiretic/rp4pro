# Battery charging under mainline: stock analysis and design (phase 1)

2026-12-05, charging agent (image-30 task). Offline only: no device command, nothing built, nothing pushed.
Tags as in TESTING.md s1. "live.dts" = device-snapshot/live.dts, "dmesg" = device-snapshot/dmesg.txt (stock fw 167,
charging from a 5 V / 1.5 A PD source), "expdb1" = research/captures/firstboot1/expdb-after.txt (LK + stock kernel log
kept in expdb), tree = /Volumes/rp4build/wt-boot23z at rp4pro-boot29 (71791cde8).

## 0. Answer first: STOPPED after phase 1 (safety not clear), image 30 NOT built

1. The handheld has TWO chargers, and on stock the second one carries most of the current. Besides the MT6360 there
   is an SGM41513 on i2c3 0x1a (OBS: live.dts:8421-8441 "sgm,sgm4151x", charger_name "secondary_chg"; stock config
   CONFIG_CHARGER_SGM41513=y, CONFIG_MTK_DUAL_CHARGER_SUPPORT=y; dmesg:3340-3375 probe with a 16-register dump; stock
   sysfs i2c_devices.txt "3-001a name=sgm4151x driver=sgm41513"). Algorithm "DualSwitchCharging" (live.dts charger
   node). FINDINGS M1's "SGM41513?" is settled: it exists and is populated (also mainline-gap.md 1.4).
2. On stock, with a 5 V / 1.5 A PD source, the SGM41513 delivers about 1.5-1.7 A and the MT6360 about 0.03-0.2 A of a
   total 1.6-1.8 A into the battery (OBS: dmesg:20446-20470 and repeated every 10 s, "[mtk_pdc_get_setting]
   chg2_watt:5639400 ibat2:1655200 ibat1:182500 ibat:1837700"; gauge "Ibat=16571" = 1.66 A in 0.1 mA; MT6360 own
   ADC "IBUS = 282mA ... IBAT = 132mA"). The same numbers appear in expdb1 (ibat2 1.55-1.61 A, ibat1 0-0.2 A).
3. The SGM41513 is programmed by stock to CV 4.40 V, not 4.35 V (DER: dmesg:3361 REG04 = 0x88 -> VREG code 17 ->
   3856 + 17 x 32 = 4400 mV, which equals live.dts "ti,sgm4151x,usb-vreg = 0x1130" = 4400; the stock kernel never
   logs sgm41513_set_cv_voltage in 460 s of charging, so it stays 4.40 V). Stock keeps the battery at 4.35 V only
   because its DualSwitch algorithm turns the SGM off near the end (dual_polling_ieoc 750 mA) and lets the MT6360
   (CV 4.35 V, IEOC 150 mA) finish. Stock also disables the SGM's I2C watchdog and safety timer (REG05 = 0x87:
   WATCHDOG 00, EN_TIMER 0; field layout INF, see s1.3).
4. Under mainline nobody manages the SGM41513: i2c3 is disabled (OBS: mt6893-retroid-rp4pro-disabled.dtsi:77), its
   enable pin GPIO127 (live.dts "sgm,chg-en-gpio = <&pio 127 0>") is not configured by our DT (OBS: no GPIO127 in
   any rp4pro dts/dtsi), and LK does not touch it (OBS: expdb1 LK log programs only the MT6360, no sgm line). Its
   state under our kernel is UNKNOWN. Three cases:
   - S1: /CE high or CHG_CONFIG 0 -> SGM idle; the MT6360 charges alone. Safe today.
   - S2: /CE low and the registers still hold stock's last values (watchdog off, so they survive reboots while the
     battery stays connected) -> the SGM charges at stock's chg2 setting (input 1.5 A, ICHG code 48) up to 4.40 V
     and nothing switches it off at the end. The battery would then be held at up to 4.40 V on EVERY mainline image
     so far = above stock's 4.35 V. This would be an existing hazard, independent of image 30.
   - S3: /CE low, SGM back at power-on defaults (after a full battery disconnect or a watchdog expiry) -> charges at
     its default ICHG (INF about 2 A) to its default VREG (INF 4.208 V), MT6360 finishes to 4.35 V.
   Weak hint for S1 (INF only): LK's own gauge lines in expdb1 show "(charging) curr:[2520..3643]" which, in MTK's
   usual 0.1 mA unit, is 0.25-0.36 A = what the MT6360 alone at ICHG 500 mA gives. If that unit were mA, the SGM
   would be charging at 2-3 A in LK. The unit is not verified.
5. Why this blocks image 30: the planned piece (MT6360 at stock's own values, ICHG 1.5 A and AICR following the
   contract) is safe only if the SGM is idle (S1). In S2/S3 the two chargers add up: MT6360 1.5 A + SGM 1.5-2 A =
   3-3.5 A into the battery, above stock's observed 1.6-1.8 A total, and in S2 the battery would sit at 4.40 V.
   The fix for that (force the SGM off with a GPIO127 hog, or a driver) depends on the /CE wiring polarity, which is
   only checkable by reading the SGM's own status register, which needs i2c3 enabled (a build). So: read first.

What the owner can do now on image 29, read only (s5.1): GPIO127 level from debugfs, MT6360 registers with i2cget,
the battery voltage when the MT6360 says Full with the cable still in. If the BATADC voltage at full with the cable
in goes above about 4.36 V, the SGM is charging past stock's CV (S2): do not leave the handheld on the charger
unattended on mainline until this is fixed.

## 1. Stock charging hardware and settings (a)

### 1.1 Chips and wiring

| Item | Stock | Tag, source |
|---|---|---|
| Primary charger | MT6360 PMU charger, i2c5 0x34, "primary_chg", BC1.2 detection, OTG boost (otg_vbus) | OBS live.dts:1553-1590 |
| Secondary charger | SGM41513 ("sgm,sgm4151x" node, driver sgm41513), i2c3 0x1a, IRQ GPIO5, enable GPIO127, "secondary_chg" | OBS live.dts:8421-8441; dmesg:3340-3375; i2c_devices.txt:7 |
| Part check | stock driver "hw_component_detect ret=1 val=0xf", REG0B = 0x00; driver also knows a "cx2560x" clone | OBS dmesg:3342, 3369; Image167.strings |
| Algorithm | DualSwitchCharging (mtk_dual_switch_charging), charger_thread every 10 s | OBS live.dts charger node; dmesg "mtk_dual_switch_charging_run" |
| Gauge | MT6359 gauge 3.0 + fuelgauged; battery temperature fixed 25 C | OBS FINDINGS B2, B3 |
| PE / PE+ / PE4 / PE5 | compiled out (CONFIG_MTK_PUMP_EXPRESS_*_SUPPORT not set) although the DT has enable_pe_plus / enable_pe_2 | OBS research/stock-kernel-4.19.191.config:2853-2855, 2866 |
| Fast charge path | USB PD only (mtk_pdc, "pd:3:1"), max VBUS 10 V (pd_vbus_upper_bound) | OBS dmesg "[mtk_pdc_get_setting]vbus:10000:4600:5000"; live.dts |

### 1.2 MT6360 (chg1) values

| Setting | DT (probe default) | Run time while charging (5 V 1.5 A PD) | LK (every boot) | Source |
|---|---|---|---|---|
| ICHG | 2000 mA (ichg 0x1e8480) | 1500 mA | 500 mA (I2CW[0x17]=0x10) | live.dts:1571; dmesg:10062, 20470ff "mt6360_dump_registers"; expdb1 LK |
| AICR | 500 mA (aicr 0x7a120) | 1500 mA (= PD contract current) | 500 mA (0x13=0x22) | same |
| CV | 4350 mV (cv 0x426030) | 4350 mV | 4350 mV (0x14=0x5A) | same |
| MIVR | 4400 mV (mivr 0x432380) | 4200 mV at plug-in, then 4600 mV (dynamic MIVR, mtk_pdc) | 4500 mV (0x16=0x0D) | same; live.dts enable_dynamic_mivr, min_charger_voltage_1/2 4.4/4.2 V, max_dmivr_charger_current 1.4 A |
| IEOC (termination) | 150 mA (ieoc 0x249f0), en_te 1 | 150 mA, "mt6360_enable_te: en = 1" every cycle | - | same |
| Recharge threshold | not in DT | UNK (driver/hardware default) | UNK | - |
| Safety timer | 12 h (safety_timer 0x0c) | - | - | live.dts:1566 |
| Charger watchdog | en_wdt 1 (kicked by the vendor driver) | CHG_CTRL13 written by LK 0xD2 -> 0x52 | - | live.dts; expdb1 |
| IR compensation | 25 mOhm, clamp 32 mV | - | - | live.dts ircmp_resistor/vclamp |
| AICC | post_aicc 1, aicc_once 1 ("mt6360_run_aicc: mivr stat not act") | - | - | live.dts; dmesg:10047 |

### 1.3 SGM41513 (chg2) values

Register dump at probe (dmesg:3350-3373, after the driver's hw_init) and the run-time writes (dmesg every 10 s:
"sgm41513_set_input_current current_value = 150000 register_value = 14", "sgm41513_set_current register_value = 48",
"zqb charge enable state : 1"). Field decodes are INF: the SGM41513 datasheet could not be downloaded today (both LCSC
copies returned HTML); they assume the bq2560x-family layout the SGM41513 follows, and are cross-checked only where a
DT value or a driver log gives the same number.

| Reg | Value | Decode (INF unless noted) |
|---|---|---|
| 00 | 0x04 at probe, code 14 at run time | IINDPM = 100 + 100 x code: 500 mA at probe, 1500 mA at run time (DER: the driver logs 1500 mA -> 14) |
| 01 | 0x9b | CHG_CONFIG (bit 4) = 1 (charging enabled by register), OTG 0 |
| 02 | 0xb0 | ICHG code 48 (bits 5:0). Driver asked for 1500 mA; the SGM41513 ICHG table is nonlinear: code 48 = 1500 mA per the driver, about 1.72 A by my memory of the datasheet table (UNK). Measured ibat2 1.48-1.70 A |
| 03 | 0xfd | IPRECHG / ITERM codes 0xf / 0xd; DT asks 256 mA / 180 mA (mapping UNK) |
| 04 | 0x88 | VREG code 17 -> 4400 mV (DER: = DT usb-vreg 4400), VRECHG bit 0 = 0 (100 mV) |
| 05 | 0x87 | EN_TERM 1, WATCHDOG 00 (off), EN_TIMER 0 (safety timer off), TREG 1 |
| 06 | 0xe0 | OVP 14 V class, VINDPM code 0 (DT usb-vlim 4600 mV, vac-ovp 6500 mV) |
| 08 | 0x34 | status: VBUS type SDP, CHRG_STAT fast charge, power good (at 4.4 s on stock) |
| 0a | 0xa0 | VBUS good, IINDPM active |
| 0b | 0x00 | part number field |

Enable pin: DT "sgm,chg-en-gpio = <&pio 127 0>". The SGM41513 /CE pin is active low (EXT, general knowledge of the
part family, datasheet not read today); the board wiring (inverter or not) and the stock driver's level are UNK.
GPIO127 is also described as an IR-TX PWM pin, but CONFIG_MTK_IRTX_PWM_SUPPORT is not set (OBS stock config), so
the pin is the SGM enable only.

### 1.4 Input current per source type (stock DT "charger" node, live.dts:3947-4034; OBS values)

| Source | Input (chg1 AICR) | Charge current (total target) |
|---|---|---|
| SDP (USB data port) | usb_charger_current 500 mA (unconfigured 70 mA, suspend 0) | 500 mA |
| CDP | charging_host_charger_current 1500 mA | - |
| DCP / AC | ac_charger_input_current 3000 mA | ac_charger_current 2000 mA |
| Non-standard | non_std_ac_charger_current 500 mA | - |
| Apple 1 A | 650 mA | - |
| PD (5 V 1.5 A source, observed) | 1500 mA = contract current | "current:2000000" (2.0 A total target); actual chg1 ICHG 1.5 A + chg2 ICHG code 48 |
| PD high voltage | ta_ac_9v/7v/12v_input_current 2050 mA, max VBUS 10 V | ta_ac_charger_current 2000 mA; chg1_ta 1800 / chg2_ta 1860 mA |
| PE4 (compiled out) | pe40 dual input 3000 mA | pe40 chg1 / chg2 2000 mA each |

### 1.5 PD / Type-C sink policy (OBS live.dts:8144-8220, dmesg:4185-4210)

- Sink PDOs: fixed 9 V 2 A (0x0002d0c8) + PPS APDO 3.0-5.9 V 3 A (0xc0761e3c) (decoded here; the vendor stack's
  vSafe5V entry is implicit). Source PDO 5 V 1.5 A. Rp 1.5 A, Try.SNK (role_def 5).
- mtk_pdc picks the PDO with VBUS <= 10 V; observed only a 5 V 1.5 A source: "[pd_get_cap]:0 mv:[5000,5000] 1500",
  AICR = 1500. No 9 V contract was ever observed on this unit (UNK how stock splits current at 9 V).

### 1.6 Thermal protection on stock

- Battery temperature: fixed 25 C (B3), so JEITA (T0-T4 0/0/10/45/50 C, CVs 4.04-4.34 V) and max_charge_temp 50 C
  never act (OBS: every line "tmp:25 (jeita:0 ...)", "T=25").
- Charger cooling devices exist (mtk-cl-bcct00..02, abcct, abcct_lcmoff; device-snapshot/thermal.txt:117-121), all
  cur 0; thermal_manager wrote "chrlmt_set_limit -1 -1" (= no limit) at 11.78 s (dmesg:9242-9251). Which zone and
  temperature would make thermal_manager limit charging is in its obfuscated .mtc policy: UNK.
- mtktscharger zone reads -127 (no sensor); MT6360 junction temperature read each cycle "mt6360_get_tchg: tchg =
  35-37" (OBS) but no limit action seen. Chip-internal thermal regulation (MT6360 TREG, SGM TREG bit 1) is the only
  protection that certainly acts. The board NTC (mtktsAP = our board-thermal of image 29) reads about 34 C on stock.
- Stock safety: MT6360 safety timer 12 h; SGM safety timer OFF.

## 2. What mainline mt6360_charger + TCPM can do (b) (tree rp4pro-boot29; OBS from source)

- mt6360_charger.c (862 lines) reads only richtek,vinovp-microvolt from DT. Probe WRITES: VINOVP, BC1.2 off
  (USBCHGEN), IINLMTSEL = AICR (input limit then = AICR register, no longer the BC1.2 result), ILIM off, OTG OC 3 A
  (mt6360_chg_init_setting, lines 743-776). It never writes ICHG, CV, AICR, MIVR, IEOC except through power_supply
  set_property (constant_charge_current, constant_charge_voltage, input_current_limit, input_voltage_limit,
  precharge_current, charge_term_current: all writable from sysfs).
- No power_supply_get_battery_info (simple-battery values are not used), no external_power_changed, no
  supplied_from: nothing feeds it the PD contract. tcpci has no set_current_limit; TCPM's own psy
  "tcpm-source-psy-<dev>" exposes current_max / voltage_max / usb_type (tcpm.c:8560-8629, 8794-8824) and calls
  power_supply_changed(), but no charger listens.
- So nothing in mainline sets ICHG/AICR above the register contents without userspace. BUT the register contents
  are not the hardware defaults: LK writes ICHG 500 / AICR 500 / CV 4.35 V / MIVR 4.5 V on every boot (expdb1), and
  on image 23u2 the charger sysfs read input_current_limit 1500000 and constant_charge_current 1500000 with status
  Full (OBS research/captures/run23u2/02-T1-charger.txt), i.e. ICHG was already 1.5 A then (most likely the hand
  i2cset of FINDINGS M15, which LK should have overwritten on the next boot: when exactly is UNK). Brief's "today
  500/500" is therefore INF; read 0x13/0x17 first (s5.1).
- Loading the module changes the effective input limit: IINLMTSEL = AICR. With AICR at LK's 500 mA nothing changes
  for the battery; with a leftover 1500 it becomes 1.5 A.
- The OTG boost (otg_vbus) is in the same driver: host mode (U1-U20) needs the module loaded; tcpci_mt6360 defers
  until it is (U12).

## 3. Design (c), for after the SGM question is answered

Smallest design giving close to stock speed, never above a stock value, in the order it should be built:

0. Read-only image piece (no charging change): enable i2c3 (bus only, no driver binds: no "sgm" compatible in the
   tree) so the SGM registers and its status (REG08 CHRG_STAT, REG0A) can be read with i2cget. One DT line
   (&i2c3 status okay, plus its pinctrl if the bus needs it). Outcome decides 1a or 1b.
1a. S1 confirmed (SGM idle, or /CE polarity confirmed so a GPIO127 hog keeps it idle): MT6360 alone.
   - CHARGER_MT6360=y or keep =m with the modalias back (careful: tcpci_mt6360 binds once it exists, U12; host
     mode and gadget then come up in the busybox stage too, which 8.4 of usb-host-dp.md wanted kept manual).
     My preference: keep =m, add mt6360_charger to the rp4-modules list (Debian + busybox) so the recovery stage
     stays as it is.
   - Charger reads the monitored battery (local patch): constant-charge-current-max-microamp 1500000 (= stock MT6360
     run-time ICHG), constant-charge-voltage-max 4350000 (stock CV), charge-term-current 150000 (stock IEOC),
     precharge left at hardware default; MIVR 4.4 V static (stock DT value; stock's dynamic MIVR 4.2-4.6 V not
     reproduced, conservative side = lower VBUS draw is not the issue, MIVR only protects the source).
   - Input current follows the contract: TCPM psy as supplier (power-supplies = <&tcpc> on the charger node), and an
     external_power_changed hook: AICR = min(tcpm current_max, 1500 mA). Cap 1500 mA = the only MT6360 AICR observed
     on stock (conservative; stock's DT allows 3000 for DCP but that number is the dual algorithm's, not proven to be
     chg1's alone). No contract (Type-C default / BC1.2 SDP): 500 mA (stock usb_charger_current).
   - Sink PDOs: 5 V only, as today (PDO_FIXED(5000, 3000)); not stock's 9 V 2 A + PPS. Lower input voltage = less
     heat; the 1.5 A ICHG is reached at 5 V with any >= 1.5 A source. 9 V is a later, separate piece.
   - Expected result: about 1.5 A into the battery (stock 1.6-1.8 A with both chips): close to stock speed.
1b. S2/S3 (SGM active): first make the SGM safe, as its own image: either (i) a GPIO127 hog to the level that the
   i2c read shows disables it (CHRG_STAT -> not charging), or (ii) a minimal SGM41513 driver/regmap init that sets
   CHG_CONFIG 0 (and, if it is ever used, VREG <= 4.35 V, watchdog on). Only then 1a. A real dual-charger setup
   (SGM doing the bulk like stock) needs the stock split + taper logic; not proposed.
2. Thermal: stock has no proven battery-temperature cut beyond the chips' own regulation. Ours: the image-29
   board-thermal zone could get a passive trip bound to a charger cooling device (needs a cooling-device patch in
   mt6360_charger: ICHG 1500/1000/500/0). Threshold UNK from stock (bcct policy obfuscated); conservative proposal:
   45 C board -> 500 mA, 50 C -> charging off (= stock DT JEITA T3/T4 values applied to the board sensor, which runs
   warmer than the battery: errs on the safe side). Separate piece after 1a.

Rejected: building the SGM into a dual-charger setup now (needs the vendor algorithm, highest risk); 9 V PD now;
CHARGER_MT6360=y without considering the busybox recovery stage.

## 4. Verified vs assumed

Verified (OBS from files): SGM41513 present and probed on stock; DualSwitchCharging; stock split ibat2 1.5-1.7 A /
ibat1 0-0.2 A at 5 V 1.5 A PD; MT6360 run-time ICHG/AICR 1500, CV 4350, IEOC 150, MIVR 4200 -> 4600; LK's MT6360
writes (ICHG/AICR 500, CV 4350, MIVR 4500) and no LK SGM access; stock DT charger tables (s1.4); sink/source PDOs;
battery temp fixed 25 C; bcct coolers idle; i2c3 disabled and GPIO127 unconfigured under mainline; mt6360_charger
behaviour (s2); 23u2 sysfs ICHG/AICR 1500000.
Derived: SGM VREG 4400 mV (register code = DT value); stock relies on the algorithm to keep 4.35 V.
Assumed / unknown: SGM field layout beyond the two cross-checked fields; ICHG code 48 in mA; /CE polarity on this
board; SGM state under mainline (S1/S2/S3); LK gauge current unit; MT6360 recharge threshold; stock thermal_manager
charging policy; why 23u2 read ICHG 1500.

## 5. Handheld checks (owner go; all read only)

### 5.1 On image 29 now (no new image)
- Pins: `grep -E '^pin (5|127) ' /sys/kernel/debug/pinctrl/*/pins` (debugfs mounted). Format
  "NNN: mode dir out in drive smt ies pullen pullup" (pinctrl-paris.c:678): note mode, dir, in for GPIO127 and GPIO5.
  in=0 on GPIO127 = /CE low = SGM allowed to charge (if not inverted).
- MT6360 (bus = the one named 11f00000.i2c5 in `i2cdetect -l`, bus 1 on 23u2): `for r in 0x11 0x12 0x13 0x14 0x16
  0x17 0x19 0x1c 0x1d 0x4a; do echo $r $(i2cget -f -y 1 0x34 $r); done`. ICHG = 100 + 100 x (0x17 >> 2) mA,
  AICR = 100 + 50 x (0x13 >> 2) mA, CV = 3900 + 10 x (0x14 >> 1) mV, CHG_STAT = 0x4a bits 7:6.
- Overcharge indicator: leave the cable in until the MT6360 reports done (0x4a bits 7:6 = 2) or rp4pro battery
  says Full, then `cat /sys/class/power_supply/battery/voltage_now` every 10 s for 10 min with the cable still in.
  <= 4.36 V: no sign of the SGM pushing to 4.40. Clearly above (4.38-4.41 V): S2, stop charging unattended.
- Charging current estimate without a meter: BATADC rise rate at 3.7-3.9 V with the screen off; or a USB-C meter on
  the source side (Ibus): MT6360 alone at ICHG 500 shows about 0.6-0.7 A at 5 V; 1.5 A+ means the SGM is charging.

### 5.2 After an i2c3-enabled image (design step 0)
- `i2cget -f -y <i2c3 bus> 0x1a` for 0x00-0x0b, with the cable in and out; compare with s1.3. REG08 bits 4:3
  (CHRG_STAT) != 0 with the cable in = SGM charging. REG04 >> 3 = VREG code (17 = 4.40 V).
