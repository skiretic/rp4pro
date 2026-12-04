# RP4 Pro: fan, thermal trips, CPU DVFS under mainline 7.3.4

Date: 2026-12-02. Kernel worktree /Volumes/rp4build/wt-cpufreq, branch `rp4pro-cpufreq`
(from `rp4pro-boot` 11f83dfe5), build dir /Volumes/rp4build/out-cpufreq. Patches:
/Volumes/external2/rp4pro/kernel/cpufreq/. No device commands were run for this note.
Tags: OBS seen in a file/command output (cited), DER derived from OBS, INF inference,
UNK unknown.

## 1. Fan (done first, owner priority)

### Stock facts
- OBS: fan power enable = GPIO18 (`odm/mid_custom fan-gpios = <&pio 0x12 0>`),
  device-snapshot/live.dts:5635.
- OBS: fan PWM pin = pinmux 0x9401 = GPIO148 function 1 (live.dts:3209-3214, pinctrl state
  "fan_pwm" of mid_custom). GPIO148 func1 = "PWM_1" (pinctrl-mtk-mt6893.h:1565).
- OBS: PWM block = vendor "mediatek,pwm" @0x11006000, clocks PWM1..4 + HCLK + main
  (live.dts:4169-4175). Stock driver: drivers/misc/mediatek/mid/mid_custom.c (stock kernel
  strings, "fan_pwm level set error.").
- OBS: RP3Settings fan class for model "Retroid Pocket 4 Pro" (S0/f.java:60) = class `f` in
  decompiled/RP3Settings/sources/p029j1/b.java:320-390: writes 0/1 to
  /sys/devices/platform/odm/odm:mid_custom/fan and a level to .../fan_pwm on a 0..520 scale
  (ro.config.fan.pwm.max.value, default 520). Levels: off 0; QUIET 30 %; SPORT 50 %; custom
  (mode 6); max() 80 %; SMART: 30 % below 65 C, then (T - 35) % up to 75 % at >= 110 C.
  Temperature source: first readable of thermal_zone1 ... (T0/d.java:19).
- OBS: live mid_custom fan = 1, fan_pwm = 156 = 30 % of 520 (QUIET)
  (device-snapshot/extra/mid_custom_vals.txt), consistent with P2/P3 (mode 1 -> QUIET).
- UNK: PWM frequency and duty polarity of the stock driver. INF: 25 kHz (13 MHz / 520) and
  normal polarity (higher value = faster).

### Mainline mapping
- DER: mainline pwm-mediatek has no mt6893/mt6885 entry; the legacy block matches the
  "mediatek,mt8183-pwm" data (4 channels, channel base 0x10, stride 0x40, CK_26M_SEL 0x210)
  [INF: vendor mt6885 PWM layout is the same IP]. PWM_1 = hw channel 1 [INF: pins PWM_0..PWM_3
  exist, 0-based].
- OBS: mt6893.dtsi's pwm@11006000 clocks use vendor clock numbers (infracfg_ao 0x11..0x16) that
  do not match this fork's binding (CLK_INFRA_AO_PWM_HCLK=9, PWM1..4=10..13, PWM=14,
  include/dt-bindings/clock/mediatek,mt6893-clk.h:196-201); the board file overrides them.

### What the patch does (mt6893-retroid-rp4pro-fan-pwm.dtsi, default)
- GPIO18 -> regulator-fixed "fan-vdd" -> `fan-supply` of a `pwm-fan` on PWM_1, period 40 us.
- cooling-levels <0 77 140 255> = off / 30 % (stock QUIET) / 55 % / 100 %.
- Active trips on LVTS zones cpu-big0..3 (the hottest sensors): 50 C -> level 1, 60 C -> level 2,
  70 C -> level 3, hysteresis 5 C. Fixed-level maps (`<&fan n n>`), step_wise governor; the fan
  state is the max over the four zones.
- defconfig: PWM_MEDIATEK, SENSORS_PWM_FAN, SENSORS_GPIO_FAN built in (were =m).
- Caveat (pwm-fan default `pwm1_enable` = 1): at level 0 the PWM is disabled but fan-vdd stays
  on. To also cut GPIO18 at level 0: `echo 3 > /sys/class/hwmon/hwmonN/pwm1_enable`
  (3 = PWM and regulator off when idle). UNK what the fan does with power on and PWM low.

### Fallback (mt6893-retroid-rp4pro-fan-gpio.dtsi)
- `gpio-fan` on GPIO18 only (states 0 off, 1 on); GPIO148 hogged as a GPIO driven high so the
  fan sees 100 % duty [INF]. Active trip 60 C, hysteresis 10 C (off below 50 C), same zones.
- Switch: in mt6893-retroid-rp4pro.dts replace the `-fan-pwm.dtsi` include with `-fan-gpio.dtsi`.
  Both variants were compiled (dtc) on 2026-12-02.

### Emulating stock fan modes from sysfs
pwm-fan exposes hwmon `pwm1` (0..255) and the thermal cooling device `pwm-fan`.
- Automatic (thermal trips): default.
- Fixed level (stock QUIET/SPORT): `echo user_space > /sys/class/thermal/thermal_zoneX/policy`
  for the four cpu-big zones (stops the trips driving the fan), then `echo V > .../pwm1`:
  QUIET 77, SPORT 128, max 204 (80 %). Off: `echo 0 > pwm1` (+ pwm1_enable 3, see caveat).
- SMART (stock curve 30 % below 65 C, then (T-35) %): needs a small userspace loop or more
  active trips; the trip set above is the "owner" curve (50/60/70 C).

## 2. Thermal trips (mt6893-retroid-rp4pro-thermal.dtsi)
- OBS: before this patch the eight CPU LVTS zones carried only the chopin passive trips on
  cpu-big0..3 (82/90/96 C, cpufreq cooling on &cpu4) and nothing on cpu-little0..3
  (mt6893.dtsi:6604-6838); M6 run 3 log shows LVTS loading.
- Added on all eight CPU zones: `hot` 95 C (hyst 5 C; notification only, LVTS has no ->hot op)
  and `critical` 110 C (thermal core orderly poweroff). 110 C mirrors stock: pservice releases
  the CPU pin at >= 110 C on mtktscpu (research/perf-modes.md section 2).
- The chopin passive trips stay; they only act once a cpufreq driver registers cpufreq
  cooling devices (section 3). INF: they point at &cpu4 (L cluster) only.

## 3. CPU DVFS (driver built, untested on device)

### What runs today
- OBS: rp4pro has no CPU DVFS: proc/sram supplies are deleted from the cpu nodes (M14), cci is
  disabled, mediatek-cpufreq fails with "cpu0: failed to get cci device"
  (research/captures/*/dmesg). CPUs stay at LK's operating point.
- OBS: the chopin fork's CPU DVFS is mediatek-cpufreq (direct ARMPLL via mcusys mux + direct
  MT6315 regulator control, drivers/cpufreq/mediatek-cpufreq.c:700 mt6893_platform_data,
  mtk-cci-devfreq). That is what M14 forbids on this board.
- OBS: the fork also carries the mainline mediatek-cpufreq-hw driver (compatibles
  "mediatek,cpufreq-hw", "mediatek,mt8196-cpufreq-hw"), unused on mt6893.

### Stock interface (fw 167, kernel 4.19)
- OBS: stock dmesg: "[Power/cpufreq] ... cpuhvfs_pre_module_init", "0, 0, Settle time(1250,
  500) efuse_val = 0x10", "cpuhvfs_pvt_tbl_create" (dmesg.txt:1401-1404); MCUPM IPI device
  with 5 mailboxes (dmesg.txt:879-886). Stock DT: `dvfsp@0011bc00` "mediatek,mt6885-dvfsp",
  reg 0x11bc00 size 0x1400, proc1/proc2-supply (live.dts:9137-9150); mcupm@10300000 mailbox
  regs (live.dts:4295-4301).
- EXT (MTK 4.14/4.19 alps source, OnePlusOSS/android_kernel_oneplus_mt6893
  oneplus/MT6893_R_11.0 and werunplugged/UP01-Kernel kernel-4.19, read 2026-12-02,
  cpufreq_v1 "hybrid" driver mtk_cpufreq_hybrid.c + mach/mt6893): this is NOT the cpufreq-hw
  protocol. The kernel itself
  1. writes the OPP table (per cluster 16 x {freq MHz | vproc steps << 16} + {postdiv | clkdiv
     << 16}, 0xffffffff terminator; LL @+0x10, L @+0xa0, B @+0x130, CCI @+0x1c0) into CSRAM
     0x0011bc00, plus a 32x16 CCI map at +0xfa0;
  2. sends IPI_DVFS_INIT_PTBL (0), IPI_INIT_VOLT_SETTING (10 with CONFIG_MTK_CPU_MSSV=y, which the stock config has:
     research/stock-kernel-4.19.191.config:1550; current vproc/vsram per cluster, 10 uV units)
     and IPI_DVFS_INIT (1, arg0 = cpu level) to MCUPM over mailbox 1 (CH_S_CPU_DVFS, pin 1:
     4 words at 0x1031fd80, ack 4 words at +0x50; set 0x10300154, clr 0x10300074, send status
     0x10300150, recv status 0x10300078);
  3. requests a frequency by writing the OPP index to CSRAM +0x37c + 4*cluster
     ("OFFS_WFI_S", cpuhvfs_set_dvfs), clamps with +0x320 + 4*cluster = (max_idx << 16 |
     min_idx), marks clusters on at +0x1224 + 4*cluster = 0x43434f4e, reads the current index at
     +0x354 + 4*cluster.
  MCUPM firmware then sets PLL and voltages itself (no Linux regulator access).
- DER: the mainline mediatek-cpufreq-hw driver cannot drive this firmware: its LUT/enable
  registers (domain + 0x0/0x84/0x88) would land inside the table the kernel is expected to
  write, and nothing would ever send the init IPIs.

### OPP table (correction to perf-modes.md section 4)
- OBS: the stock kernel image holds the three MTK tables FY_26G26G, FY_30G26G, FY_30G28G
  byte-identical to the source (scratch kernel.img offsets 0x1889ea8, 0x188a2a8, 0x188a6a8;
  rows {MHz, vproc step, postdiv, clkdiv}).
- OBS: stock prints cpu level 0 for efuse 0x10 (dmesg.txt:1402). EXT: level 0 -> FY_26G26G.
  DER: the running stock table is FY_26G26G: LL 2000..500, L 2600..437, **B 2600..659**
  (not 3000), CCI 1700..520 MHz. The live.dts cluster tables (B up to 3000) are the
  FY_30G26G values and are not what the stock kernel programs (change_flag = 0, no DOE).
  So stock Performance = LL 1725 / L 2507 / B 2600, High = 2000 / 2600 / 2600 [DER].
- Vproc unit: 6.25 mV steps (160 = 1.000 V, 168 = 1.050 V) [DER from table vs DT volts].
- OBS: the 4.19 source (werunplugged/UP01-Kernel) prints "yeet %s:%d" in
  cpuhvfs_pre_module_init, the exact line in stock dmesg.txt:1401 -> the stock kernel is built
  from this code base [DER]. The CCI map CCI_26G26G is also byte-identical in the stock image
  (scratch kernel.img 0x188aac0).

### Driver: drivers/cpufreq/mediatek-cpufreq-mcupm.c ("mediatek,mt6893-cpufreq-mcupm")
Rework 2026-12-03 (stage C, branch rp4pro-cpufreq-c, kernel/cpufreq/0005-0006) after run 12 (M25):
- OBS (expdb preloader log, all boots): "[PART] part: mcupm_a img: tinysys-mcupm", "[BLDR] MCUPM part.
  load & reset finished"; mblock MCUPM-reserved 0x7f500000/1 MiB. The PRELOADER loads and starts the
  MCUPM firmware; the board tree reserves 0x7f500000 (mt6893-retroid-rp4pro.dts). So the firmware should
  be running under mainline; CSRAM garbage (M25) is expected: the stock KERNEL writes it
  (cpuhvfs_pre_module_init, fs_initcall), not LK.
- EXT (UP01-Kernel kernel-4.19, read 2026-12-03): mcupm/mt6893/mcupm_ipi_table.h: 5 mailboxes x 40
  slots, CH_S_PLATFORM = mbox 0 pin 0, CH_S_CPU_DVFS = mbox 1 pin 1, send slot 0, answer slot 20
  (+0x50); doorbell/status registers shared (mcupm_driver.c probes mbox 1-4 with mbox 0's
  set/clr/send/recv registers), bit = 1 << pin (mtk_rpmsg_mbox.c mtk_mbox_send, mtk-mbox.c
  mtk_mbox_polling). Messages are raw words, no header (mtk_mbox_write). CPU DVFS answer pin is a
  MESSAGE pin: after DVFS_INIT MCUPM also posts log notifications on it (stock Ripi_cpu_dvfs_thread).
  Stock ignores the ack payload (ack_data never filled). Stock order: fs_initcall debug repo + table +
  INIT_PTBL(0); late_initcall probe: INIT_VOLT x4 (j = LL, L, B, CCI; regulator_get_voltage / 10),
  DVFS_INIT(level), SCHED_DIS = 1; cluster on-mark (CCON 0x43434f4e) at cpufreq policy init, off-mark
  (CCOF 0x43434f46) when the last CPU of a cluster goes down. Alive query: platform cmd 0xDEAD, answer
  word != 0 (mcupm_alive_show). Table FY_26G26G and CCI_26G26G in the driver compared value by value
  with mach/mt6893/mtk_cpufreq_opp_pv_table.h: identical (256 / 512 values).
- OBS/DER (vsram ~0.5 V in run 12): BUG. The board PMIC is MT6359P (live.dts "mediatek,mt6359p-regulator").
  MT6359P moved VSRAM_PROC1/2 ELR to 0x1b44/0x1b46 (mainline mt6359p/registers.h); 0x1b40/0x1b42 are
  MT6359 (non-P) addresses, so the driver read another register. Mapping (stock live.dts dvfsp
  proc1/proc2-supply + vendor mt_cpufreq_regulator_map): vproc1 = MT6315 usid 6 vbuck1 (L+B), vproc2 =
  MT6315 usid 7 vbuck3 (LL+CCI), vsram1 = MT6359P ldo_vsram_proc1, vsram2 = ldo_vsram_proc2 (both
  500-1293.75 mV, 6.25 mV steps). The vproc mapping was right.
- DT: reg csram (0x11bc00, 0x1400), mbox0 (0x1031fce0, 0xa0), mbox (0x1031fd80, 0xa0), mbox-regs
  (0x10300000, 0x200); interrupt mbox1 = GIC SPI 179 level (live.dts mcupm interrupts 0xb3); MT6315
  usid 7 (SPMI) and MT6359P (PWRAP) phandles; mediatek,cpu-level = <0>; cpufreq cooling maps (cpu7 on
  the cpu-big passive trips, 90 C passive trip with cpu0 on the little zones), bound only when the
  driver registers.
- Probe, always: map, log CSRAM header, per-cluster cur/req idx and the mailbox send/recv status;
  debugfs mtk-mcupm-cpufreq/csram (5 KiB) and /notify; read the rails READ-ONLY: MT6315 ELR0/ELR4 over
  raw SPMI; MT6359P HWCID (0x8, >= 0x5930 -> P layout), VSRAM RG (ELR) and DA (selector the LDO runs
  at, VOSEL1 bits 14:8) over the PWRAP regmap. No regulator device, no PMIC write.
- mode=0 (default): stops there.
- mode=1, in order, each step aborts with "MCUPM DVFS not started; CPUs stay at the boot loader's
  clocks" (nothing sent to the DVFS channel yet or the firmware not yet started):
  1. limits (vendor platform.h): vproc 600..1120 mV, vsram (DA and RG) 850..1120 mV, vproc <= vsram <=
     vproc + 250 mV per rail; every OPP of the table 600..1120 mV and descending.
  2. liveness: stale answer bits cleared; platform alive query 0xDEAD on mbox 0, 2 s, answer != 0.
  3. CSRAM as stock (guards, clear data area, PPM full range, table + CCI map) plus one deviation:
     requested OPP (+0x37c) = 15 (slowest) per cluster, because the cleared area would request OPP 0
     (fastest) the moment a cluster is marked on. Read back the guards + table.
  4. IPI 0 INIT_PTBL, IPI 10 INIT_VOLT x4 (vproc / vsram DA per rail, 10 uV), table re-checked.
  5. IPI 1 DVFS_INIT (level 0) = point of no return; SCHED_DIS = 1; table re-checked. A failure from
     here marks the clusters off (CCOF) and registers no cpufreq ("state of the firmware unknown").
  6. request mbox1 IRQ (consumes the MCUPM log notifications: read 4 words, clear; /notify count).
  7. clusters marked on; each must report current OPP (+0x354) = 15 within 500 ms (proves the
     firmware obeys a request); else marked off, no cpufreq.
  8. cpufreq "mtk-mcupm": policy0 = cpu0-3 (LL), policy4 = cpu4-6 (L), policy7 = cpu7 (B), 16 OPPs,
     fast switch (OPP index -> +0x37c + 4*cluster), get = +0x354, online/offline = on/off marks,
     CPUFREQ_IS_COOLING_DEV.
  Every IPI: send pin must be free (2 s), answer bit within 2 s, answer words logged.
- mode=2: as 1 without step 2 (if the firmware only answers 0xDEAD after the stock PLT_INIT
  handshake, which we do not send; PLT_INIT needs the mcupm_share DRAM block).
- defconfig: ARM_MEDIATEK_CPUFREQ (direct PLL/regulator driver) off, ARM_MEDIATEK_CPUFREQ_MCUPM on.
  Image 13b adds arch/arm64/configs/rp4pro_mcupm_dvfs.config (forced cmdline + mode=1, marker
  firstboot13b).

### Risks / UNK
- DER: the preloader starts MCUPM; no stock kernel ran before us, so INIT_PTBL is the first one
  this firmware instance sees (as on stock).
- UNK: whether the firmware needs the stock PLT_INIT (platform channel, mcupm_share DRAM address)
  before it serves the DVFS channel. If the alive query or INIT_PTBL is unanswered: mode=2 test,
  then PLT_INIT as a next step.
- UNK: whether the mbox1 IRQ line follows the shared recv status bit 1 only (assumed; the handler
  returns IRQ_NONE otherwise).
- UNK: semantics of the ack payload; the driver only requires the ack bit.
- UNK: IPI_INIT_VOLT_SETTING number assumes the firmware matches the stock MSSV=y build (OBS
  config). If the firmware numbering differs, command 10 could be another command (MSSV set: 3
  SET_VOLT / 4 SET_FREQ are the dangerous ones, not 10). INF low risk.
- INF: the table is only valid for efuse segment 0x10 (this unit, stock dmesg). Other units
  should check stock dmesg "efuse_val" before mode=1.
- DER: the MCUPM firmware owns CPU voltage; Linux never holds the CPU rails, consistent with M14.

### Stock performance modes on mainline (sysfs)
kHz, policy0 = LL (cpu0-3), policy4 = L (cpu4-6), policy7 = B (cpu7). B max is 2600000 (DER above).
| Mode | policy0 min / max | policy4 min / max | policy7 min / max |
|---|---|---|---|
| Normal (0) | 1350000 / 2000000 | 1335000 / 2600000 | 1370000 / 2600000 |
| Performance (1, stock default) | 1725000 / 1725000 | 2507000 / 2507000 | 2600000 / 2600000 |
| High (2) | 2000000 / 2000000 | 2600000 / 2600000 | 2600000 / 2600000 |
| Screen off | 500000 / max | 437000 / max | 659000 / max |
```sh
# set_mode MIN0 MAX0 MIN4 MAX4 MIN7 MAX7 ; write max first when raising, min first when lowering
set_mode() { for p in "0 $1 $2" "4 $3 $4" "7 $5 $6"; do set -- $p
  d=/sys/devices/system/cpu/cpufreq/policy$1
  echo 3000000 > $d/scaling_max_freq; echo $2 > $d/scaling_min_freq; echo $3 > $d/scaling_max_freq; done; }
set_mode 1350000 2000000 1335000 2600000 1370000 2600000   # Normal
set_mode 1725000 1725000 2507000 2507000 2600000 2600000   # Performance
set_mode 2000000 2000000 2600000 2600000 2600000 2600000   # High
```
(writing a scaling_max above cpuinfo_max is clamped by the core; governor stays schedutil.)
Fan per stock coupling (perf-modes.md section 5): Normal -> trips only, Performance -> at least
QUIET (pwm 77), High -> SPORT (pwm 128), see section 1.
Thermal cooling still caps these: a passive trip lowers the effective max under the user's min.

## 4. Staged test plan (owner runs; read-only first)
Stage A, fan + thermal kernel (mode=0 default, cpufreq not started):
1. `cat /sys/class/thermal/thermal_zone*/type` and `.../temp` for cpu-big*/cpu-little*: values
   20-60 C at idle (sanity of LVTS before trusting trips). `cat .../trip_point_*_{type,temp}`.
2. `ls /sys/class/hwmon/*/name` -> "pwmfan"; `cat /sys/kernel/debug/pwm` -> pwm-1 requested by
   pwm-fan, period 40000. dmesg: no pwm-mediatek / pwm-fan errors.
3. `cat /sys/class/thermal/cooling_device*/type` -> "pwm-fan", cur_state 0 at idle.
4. Fan test (writes: the fan only): `echo user_space > .../thermal_zoneN/policy` for the
   cpu-big zones, then `echo 77 > pwm1`, `128`, `255`, `0`; listen. If it does not stop at 0,
   `echo 3 > pwm1_enable`. If it never spins: check GPIO18 (`cat /sys/kernel/debug/gpio`),
   PWM pin mux (`/sys/kernel/debug/pinctrl/*/pinmux-pins`, pin 148 -> PWM_1); then try channel
   0/2/3 in the dts or the gpio-fan fallback.
5. Restore `step_wise`; load (e.g. `stress-ng --cpu 8`) and watch the fan levels follow 50/60/70 C.
Stage B, cpufreq read-only (same kernel, mode=0): dmesg "mtk-mcupm-cpufreq": rail readings
   (expect vproc 0.6-1.05 V, vsram 0.85-1.12 V), CSRAM guard/cur idx lines; save
   `cat /sys/kernel/debug/mtk-mcupm-cpufreq/csram`. Stop if rails read 0 or garbage.
Stage B result (run 12): CSRAM garbage (expected, M25); vsram read wrong register (fixed, 0005).
Stage C, image 13b (= 12 + kernel/cpufreq 0005-0007, mode=1 forced; owner present, fallback 12):
1. Boot; first thing over ACM: `dmesg | grep -i mcupm`. Expect in order: "pmic hwcid 0x59xx
   (MT6359P)", rails with vsram1/2 0.85-1.12 V and vsram >= vproc, "mbox before start", "MCUPM
   alive query: answer <nonzero>", "ipi 0 ...", 4x "ipi 10 ...", "ipi 1 ...", three "cluster N:
   firmware at OPP 15", "MCUPM CPU DVFS running".
   - "outside vendor limits" or "alive query" failure -> nothing was started, CPUs as LK left them:
     save the dmesg lines, `cat /sys/kernel/debug/mtk-mcupm-cpufreq/csram > /tmp/csram.txt`, report.
     If only the alive query failed: next image with mode=2.
   - "after DVFS_INIT" / "not running; clusters marked off" -> firmware state unknown: save dmesg +
     csram, watch temps (`fan-status`), reboot to 12.
2. `cat /sys/devices/system/cpu/cpufreq/policy{0,4,7}/scaling_cur_freq` and
   `/sys/kernel/debug/mtk-mcupm-cpufreq/notify` (count rises = IRQ path works).
3. Speed check per cluster: pin min=max low (policy0 500000) then high (2000000), time
   `taskset -c 0 sh -c 'dd if=/dev/zero bs=1M count=2000 | sha256sum'`; expect ~4x faster at the
   high OPP; csram +0x354 (cur idx) follows. Same for policy4 (437000 / 2600000, taskset -c 4) and
   policy7 (659000 / 2600000, taskset -c 7).
4. Stock modes via set_mode (section 3); Normal first, then High under `stress-ng --cpu 8` or a
   PS2 game for 5 min watching cpu-big/little temps and fan (passive trips 82/90/96 C).
5. Hotplug: `echo 0 > /sys/devices/system/cpu/cpu7/online`, then 1: no errors, policy7 back.

## 5. Branch state
rp4pro-cpufreq-c (worktree /Volumes/rp4build/wt-cpufreqc) on rp4pro-boot 67ebb1be5 (image 12):
587979db8 driver rework, 717132b20 dtsi (mbox0, mbox1 IRQ, cooling maps), 44369bc8c
rp4pro_mcupm_dvfs.config. Copies kernel/cpufreq/0005-0007; build script
kernel/rp4pro-boot/build13b.sh (= /Volumes/rp4build/out-rp4pro/build13b.sh, O=obj-13b).
Built 2026-12-03: /Volumes/rp4build/out-rp4pro/boot-rp4pro-13b.img sha256
a7e2914cf837803c634648c2825945dd52a738774a32908b855a32f23055b3a9, release 7.3.4-rp4pro-g44369bc8c1d8;
compare_hdr: only sizes/id differ, dtb section IDENTICAL, gzip FLG 0; embedded cpio matches;
depmod -e clean; embedded tree has cpufreq@11bc00 (mbox0, irq 179) + cooling maps; Image cmdline
carries firstboot13b mediatek_cpufreq_mcupm.mode=1. Untested on device.
For a mode=0 image (any later integrated image) take 0005 + 0006 only; 0007 is the mode=1 fragment.
Older: rp4pro-cpufreq on rp4pro-boot 11f83dfe5: 3b39f08ef thermal trips, 341905951 fan, 3b60485a6 MCUPM
cpufreq driver, 45c5783eb cpufreq DT + defconfig (0001-0004).

## 6. Run 13b refusal: vsram1 750 mV, the real stock invariant (2026-12-03, cpufreq20 agent)

No device commands for this section. Run 13b (mode=1) read vproc1 650 / vsram1 750 (rg 750),
vproc2 1000 / vsram2 1000 mV and refused ("vsram1 750000 uV outside 850000..1120000"), nothing sent;
the CSRAM words are random because no kernel wrote CSRAM (as in run 12, M25).
Capture research/captures/run13b/mcupm.txt. EXT below = werunplugged/UP01-Kernel kernel-4.19
(the stock code base, section 3), read 2026-12-03.

### Which rail feeds what
- EXT mach/mt6893/mtk_cpufreq_platform.c cpu_dvfs[]: LL -> VPROC2/VSRAM2, L -> VPROC1/VSRAM1,
  B -> VPROC1/VSRAM1, CCI -> VPROC2/VSRAM2. With the DT supplies (section 3): vproc1 = MT6315 usid 6
  vbuck1, vsram1 = MT6359P vsram_proc1 (L + B, cpu4-7); vproc2 = MT6315 usid 7 vbuck3, vsram2 =
  MT6359P vsram_proc2 (LL + CCI, cpu0-3). The driver's rail[] = {1, 0, 0, 1} matches.

### What the boot chain leaves (OBS, expdb preloader log, every boot in dumps/fw167-adb/expdb.img and
dumps/fw167/expdb.bin)
- "vproc/vsram run as hw default", then "vsram_proc1 = 750000 uV", "vsram_proc2 = 812500 uV",
  "vproc1 = 650000 uV", "vproc2 = 712500 uV".
- Later "[perf] vproc2 = 1000000 uV,vsram_proc2 = 1000000 uV" + "ARMPLL_LL switch to OPP 2": the
  preloader raises only the LL/CCI rail for its own LL clock; proc1 stays at 650/750.
- DER: run 13b's readings (650/750, 1000/1000) are exactly these values, so the driver's MT6315 and
  MT6359P (0x1b44/0x1e90) reads are right and LK changes neither rail. 650 mV is the table's
  OPP 15 voltage for L and B (FY_26G26G rows 15: 437 / 659 MHz at 104 steps).

### What stock does with those values
- EXT mtk_cpufreq_platform.h: MIN_VSRAM_VOLT 85000, MAX 112000, MAX_DIFF 25000, NORMAL_DIFF 10000,
  VBOOT_VOLT 75000. The ONLY user of MIN_VSRAM_VOLT is mtk_cpufreq_main.c set_cur_volt_wrapper
  (AP-side vsram/vproc stepping, `cur_vsram = MAX(next_vsram, MIN_VSRAM_VOLT)`), inside the #else of
  `#ifdef CONFIG_HYBRID_CPU_DVFS` (lines 108/162-813). platform.h defines CONFIG_HYBRID_CPU_DVFS when
  CONFIG_MTK_TINYSYS_MCUPM_SUPPORT=y, which the stock config has (stock-kernel-4.19.191.config:1995).
  DER: the 850 mV floor is compiled out of the stock kernel; it is an AP-side regulator rule, not a
  firmware precondition.
- EXT mtk_cpufreq_hybrid.c cpuhvfs_set_init_volt: IPI_INIT_VOLT_SETTING sends
  regulator_get_voltage(vproc/vsram)/10 per DVFS domain, unchecked. DER: on this board the stock
  kernel hands MCUPM vsram1 = 75000 for L and B, the same values our driver would send.
- OBS stock Android with MCUPM DVFS running (device-snapshot/regulators.txt): 6_vbuck1 (vproc1)
  618750 uV with vsram_proc1 750000 uV; 7_vbuck3 (vproc2) 718750 uV with vsram_proc2 781250 uV.
  DER: the firmware itself keeps vsram at 750-800 mV at low OPPs (floor ~750 mV = VBOOT_VOLT, eem
  VBOOT_PMIC_VAL 75000), and runs vproc1 below the table minimum (EEM, vendor EEM VMIN 0.55 V).
  Preloader "latch VSRAM_PROC1 1012500 uV / vproc1 912500 uV" (an earlier power-off) shows the
  high end: vsram = vproc + 100 mV. So MCUPM raises vsram itself when it raises vproc; nothing has
  to be raised before DVFS_INIT.
- UNK: the firmware's exact vsram rule (the DVFS code in mcupm_a.img past 0x9000 is
  encrypted/compressed, entropy 7.95; no 75000/85000 literals in the plain part).

### PLT_INIT / alive query (resolves a section 3 UNK)
- EXT mcupm/mt6893/mcupm_driver.h: MCUPM_ACCESS_DRAM_SUPPORT 0, MCUPM_ALIVE_THREAD 0. With DRAM
  access off, mcupm_plt_init (v1/mcupm_driver.c) only initializes spinlocks: stock NEVER sends
  PLT_INIT on mt6893 ("MCUPM platform service is ready" at dmesg 2.816 s is that, no "plt IPI"
  line in stock dmesg). 0xDEAD is sent only from the mcupm_alive sysfs file (manual). So the firmware
  serves CPU DVFS without PLT_INIT; our boot-time alive query is an extra (supported) command, and
  mode=2 (no query) is the exact stock message sequence.

### Decision: (a) relax the check to the stock invariant
- Not (b): mode=2 only skips the alive query; it would have refused identically.
- Not (c): stock raises nothing before DVFS_INIT (vsram1 750 mV is the preloader hw default that the
  stock kernel reports to MCUPM); raising vsram from Linux would itself be a non-stock write.
- New check (kernel/cpufreq/0008, branch rp4pro-cpufreq20 e9593511e), per rail, in 10 uV units:
  vproc 60000..112000 (vendor); vsram DA and RG 75000..112000 (floor = VBOOT/preloader/stock-observed);
  DA == RG (LDO settled); vproc <= vsram <= vproc + 25000. Run-13b values pass (650/750: +100 mV;
  1000/1000: +0). The driver still writes no regulator and no PMIC register; the only voltages the
  firmware is given are the stock table (byte-identical) and the rails as read (what stock sends).

### Image 18c (build check and test image)
Branch rp4pro-cpufreq20 (worktree /Volumes/rp4build/wt-cpufreq20) = rp4pro-boot18 8730b00ab +
e9593511e (check) + aa8423a80 (rp4pro_mcupm_dvfs.config: image-18 cmdline + rp4pro=firstboot18c +
mediatek_cpufreq_mcupm.mode=1). Copies kernel/cpufreq/0008-0009. Build kernel/rp4pro-boot/build18c.sh
(obj-18c, own initramfs copies; initramfs content = image 18) + pack16.sh 18c obj-18c initramfs-18c.cpio:
/Volumes/rp4build/out-rp4pro/boot-rp4pro-18c.img sha256
dc8e3dd660d38fae2df3db8789fbdc82bc3f617ba624f8bc2b56bbea5f8df81e, release 7.3.4-rp4pro-gaa8423a80ab0
(built 2026-12-03). Checks: driver compiles without warnings; compare_hdr vs 18: only sizes differ,
dtb section IDENTICAL, gzip FLG 0; embedded cpio matches; cpio file list = image 18's modulo the
release dir; depmod -e clean, 28 modules vermagic = release; 7 Wi-Fi/BT modules, no aliases;
Image carries "firstboot18c mediatek_cpufreq_mcupm.mode=1" and the new "not settled" string.
Note: pack16.sh needs the VM (mkbootimg): `orb -m debian bash -c "cd /Volumes/rp4build/out-rp4pro &&
./pack16.sh 18c obj-18c initramfs-18c.cpio"`. For a mode=0 integrated image take 0008 only.

### Device test plan (owner present; fallback image 18 = boot-rp4pro-18.img 9b9f18c6...)
0. Before: on image 18 note idle temps (`cat /sys/class/thermal/thermal_zone*/temp`).
1. Flash: from busybox `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024 32 0x40002003;
   echo b > /proc/sysrq-trigger`, then `fastboot flash boot_a boot-rp4pro-18c.img; fastboot reboot`.
   Wait for the ACM console (product "RP4 Pro mainline console"); `cat /proc/cmdline` has firstboot18c.
2. Immediately: `dmesg | grep -a -iE "mcupm|cpufreq" > /tmp/dvfs.txt; cat /tmp/dvfs.txt`.
   Expected in order: "pmic hwcid 0x5930 (MT6359P)"; "rails (read-only): vproc1 650000 uV vsram1
   750000 uV (rg 750000), vproc2 1000000 uV vsram2 1000000 uV (rg 1000000)"; NO "outside"; "mbox before
   start"; alive answer; "ipi 0 ..."; 4x "ipi 10 ..."; "ipi 1 ..."; three "cluster N: firmware at
   OPP 15"; "MCUPM CPU DVFS running"; cpufreq "mtk-mcupm" registered.
   Branches:
   - refused again ("outside" / "not settled") -> nothing was sent; save /tmp/dvfs.txt + csram
     (`cat /sys/kernel/debug/mtk-mcupm-cpufreq/csram > /tmp/csram.txt`), report. Back to 18.
   - alive query fails ("does not answer the alive query") -> nothing was sent to the DVFS channel;
     save logs; next image = 18c with mode=2 (stock never sends 0xDEAD at boot, see above).
   - an "ipi 0/10" failure -> -EAGAIN before DVFS_INIT, CPUs untouched; save logs, back to 18.
   - "after DVFS_INIT" / "clusters marked off" -> firmware state unknown: save logs + csram, watch
     temps for 1 min (`cat .../thermal_zone*/temp`), reboot to 18.
   - hang / no console within ~60 s -> panic=10 + watchdog should reboot; if it loops, owner
     power-cycles and we flash 18 (pstore: `rp4-pstore-check` on 18 shows the 18c console).
3. If running: `cat /sys/devices/system/cpu/cpufreq/policy{0,4,7}/{scaling_driver,scaling_cur_freq,
   cpuinfo_min_freq,cpuinfo_max_freq}`; expect mtk-mcupm, 500000-2000000 / 437000-2600000 /
   659000-2600000. `cat /sys/kernel/debug/mtk-mcupm-cpufreq/notify` twice (count rising = IRQ path).
   Save `dmesg > /tmp/dvfs-full.txt` and csram.
4. Per-cluster speed check (section 4 stage C step 3): pin policy0 min=max 500000, time
   `taskset -c 0 sh -c 'dd if=/dev/zero bs=1M count=2000 | sha256sum'`; then 2000000 (expect ~4x faster;
   csram cur idx follows). policy4 437000 / 2600000 (taskset -c 4), policy7 659000 / 2600000
   (taskset -c 7). Watch temps between steps; stop above 80 C.
5. Stock modes via set_mode (section 3): Normal, then High for 5 min under load
   (`stress-ng --cpu 8` if present, else 8x `sha256sum /dev/zero &`), watching cpu-big/little temps and
   the fan; passive trips 82/90/96 C must cap policy7/4.
6. Hotplug cpu7 off/on: no errors, policy7 back. Then reboot (sysrq b) to check a clean second boot
   with the firmware already started (the preloader reloads MCUPM each boot, expect the same log).
7. Return to image 18 unless the owner keeps 18c.

## 7. Run 21t: DVFS "running" but no OPP change; root cause and image 21v (2026-12-03, cpufreq21v agent)

No device commands for this section. Hardware result (image 21t = image 21 kernel, mode=1, tiny ramdisk):
research/captures/run21t/dvfs.txt, csram.txt. EXT = werunplugged/UP01-Kernel (branch main, directory kernel-4.19,
drivers/misc/mediatek/base/power/cpufreq_v1), read 2026-12-03.

### What run 21t showed
- OBS: start sequence complete ("MCUPM CPU DVFS running"), policies 0/4/7 = mtk-mcupm + schedutil.
  scaling_cur_freq stays 500000 / 437000 / 659000, stats/total_trans 0, under 8 busy threads and with policy0
  pinned min = max = 2000000. `taskset -c 0 sh -c "dd if=/dev/zero bs=1M count=300 | sha256sum"` 23.36 s
  at "500 MHz", 23.34 s at "2000 MHz". debugfs notify count 3, unchanged.
- OBS (csram.txt, decoded with the vendor struct cpu_dvfs_log: bits 3:2 cluster_en, 7:4 limit, 11:8 base, 15:12
  opp index, 20:16 sched index, 24:21 wfi index; ring at +0x3d0, 6 words per entry, time in ns):
  ```
  +0.000 ms | LL en 1 opp 15 wfi 15 | L en 0 opp 13 wfi 15 | B en 0 opp 14 wfi 15 | CCI opp 12
  +1.000 ms | LL en 1 opp 15 wfi 15 | L en 1 opp 15 wfi 15 | B en 0 opp 14 wfi 15 | CCI opp 14
  +2.000 ms | LL en 1 opp 15 wfi 15 | L en 1 opp 15 wfi 15 | B en 1 opp 15 wfi 15 | CCI opp 15
  +4 / +18 / +26 / +32 ms: unchanged (limit 0, base 15 everywhere), then no entry at all
  ```
  +0x354 (current index) 15 15 15 15; +0x37c (requested) 15 15 15; +0x32c (firmware's rails, 10 uV: vproc2,
  vproc1, vsram2, vsram1) 65000 65000 75000 75000; +0x11e0 (not in the vendor header) 500000 437000 659000
  520000 = the OPP 15 frequencies in kHz of LL, L, B, CCI.
- DER: the firmware works. It enabled each cluster when it saw the on-mark (and cleared the mark, hence "onoff
  00000000" in dmesg), read the requested index the driver wrote (wfi 15), moved L 13 -> 15, B 14 -> 15, CCI
  12 -> 15, and lowered vproc2 from the 1000 mV it was told at IPI_INIT_VOLT_SETTING to 650 mV (vsram2 750 mV).
  After that nobody asked for anything else: the log ring stops 32 ms after the start and the notify count stays 3
  (the three notifications cover those entries; last = entries +0x460..+0x478).
- DER: the hypotheses on the firmware side are ruled out by the vendor source and the dump:
  - sched_dis = 1 is the stock default (EXT mtk_cpufreq_main.c probe: cpuhvfs_set_sched_dvfs_disable(1), "Default
    disable schedule assist DVFS"); with it the firmware takes requests from OFFS_WFI_S 0x37c (cpuhvfs_set_dvfs),
    not OFFS_SCHED_S 0x3a4.
  - request offset: EXT `csram_write(OFFS_WFI_S + cluster_id * 4, freq_idx)`, OFFS_WFI_S 0x037c; current index
    OFFS_CUR_FREQ_S 0x0354. Same as the driver.
  - ppm 0x0000000f = (limit 0 << 16) | base 15 = the full range (EXT init_cpuhvfs_debug_repo, cpuhvfs_set_min_max
    `limit << 16 | base`); the log shows limit 0 base 15.
  - on-marks: EXT ENABLE_CLUSTER_ONOFF_SRAM is set for mt6893 (CCON/CCOF at +0x1224, no IPI); the log shows
    cluster_en 1 for LL, L, B.
  - no doorbell: a request is only the CSRAM write (EXT cpuhvfs_set_dvfs has no IPI); the firmware polls on a
    1 ms tick (log time stamps).

### Root cause: mcupm_fast_switch() used the lookup for descending tables on an ascending table
- OBS (driver, image 21): mcupm_build_tables() fills the cpufreq tables in ASCENDING order (entry 0 = slowest OPP,
  driver_data 15). mcupm_fast_switch() did `index = cpufreq_table_find_index_dl(policy, target_freq, false)`.
- OBS (include/linux/cpufreq.h, 7.3.4): "_dl" = "lowest freq at or above target in a table in DESCENDING order".
  Its loop returns the first entry that is below the target when nothing above was seen yet ("No freq found above
  target_freq"). On an ascending table that is entry 0 for every target >= the minimum.
- OBS (host copy of the two helpers on the driver's LL table, scratch idxproof.c): target 600000 / 1000000 /
  1725000 / 2000000 kHz -> find_index_dl = table[0] 500000 kHz, firmware index 15, every time; find_index_al =
  the right entry.
- DER: with schedutil (fast switching enabled, so the core never calls ->target_index) every request wrote index
  15 and returned 500000: cpufreq_driver_fast_switch() set policy->cur to the minimum again, the stats saw old
  index == new index (total_trans 0), and CSRAM never held anything but 15. That is every symptom of run 21t.
  mcupm_target_index() was right (the core hands it a table index) but was never reached. The helper was copied
  from mediatek-cpufreq-hw.c, whose table is descending.
- Fix (kernel/cpufreq/0010, a20b8aad7): `cpufreq_table_find_index_l()`, which picks _al or _dl from
  policy->freq_table_sorted; index < 0 returns 0 (no change).
- UNK until run 21v: that the firmware follows a request other than 15, and what it does with vsram at the high
  OPPs. INF likely: it followed the one request it got and scaled voltage itself.
- UNK: the CPU clocks of the mode=0 images. They are what the preloader/LK left (the firmware is not started);
  the firmware's first log entry reads L 13 (902 MHz), B 14 (921 MHz), CCI 12, LL 15 before it applied the
  driver's request, which may be its view of that state [INF]. Image 21t therefore ran L and B slower than the
  mode=0 images did.
- Quick check on an image that has the bug (21t, 21): the userspace and performance governors go through
  ->target_index and should already work: `echo userspace > policy0/scaling_governor; echo 600000 >
  policy0/scaling_setspeed`, then csram +0x37c / +0x354 = 0xe.

### Diagnostics added (kernel/cpufreq/0011, e0c242841)
- debugfs mtk-mcupm-cpufreq/state: per cluster "asked <kHz> idx <n>" (last request and the index written),
  "csram req <n> cur <n> (<MHz>, fw <kHz>)" (read back now), the firmware's vproc/vsram, ppm limit/base, on/off
  mark, calls of fast_switch / target_index; the policy (governor, fast_switch, cur/min/max); notify count,
  mailbox status; "pmic (read-only)" = MT6315/MT6359P read as at probe; "RAIL n ABOVE THE VENDOR MAXIMUM" when
  vproc or vsram reads above 1120 mV.
- debugfs mtk-mcupm-cpufreq/fwlog: the firmware log ring decoded (en, lim, base, opp, sch, wfi per domain).
- mediatek_cpufreq_mcupm.trace=N (/sys/module/mediatek_cpufreq_mcupm/parameters/trace, writable): dmesg lines
  "target policyN: A -> B kHz, idx I" before each ->target_index write; every 250 ms "trace LL|L|B: ..." for a
  cluster whose requested or current index changed; "NOT FOLLOWED ..." when req != cur for more than 1 s. N lines,
  then "trace budget used up". 0 (default) = silent, no monitor.
- No new write to the firmware or to any PMIC. Rail guards, settled check, liveness query, table checks, cooling
  maps unchanged.

### Image 21v
Branch rp4pro-boot21v (worktree /Volumes/rp4build/wt-boot21v, LOCAL ONLY) = rp4pro-boot21 c83f90cee + a20b8aad7
(fix) + e0c242841 (diagnostics) + 7f519649c (rp4pro_21v.config). Copies kernel/cpufreq/0010-0012. Cmdline = image
21's with `cpufreq.default_governor=userspace mediatek_cpufreq_mcupm.trace=240 rp4pro=firstboot21v
mediatek_cpufreq_mcupm.mode=1`. The userspace default is deliberate for this one image: the first real voltage
changes are made one step at a time from the console instead of by schedutil at 1.6 s into the boot, before any
console exists. For an integrated image take 0010 (and 0011) only; schedutil stays the default there.
Build: kernel/rp4pro-boot/build21v.sh (= build21.sh with the tree, fragment and extra checks), obj-21v, embedded
initramfs = image 21's; pack with the tiny ramdisk (M18).
Built 2026-12-03 (native in the OrbStack VM): `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build21v.sh'`,
`orb -m debian bash -c 'cd /Volumes/rp4build/out-rp4pro && ./pack16.sh 21v obj-21v initramfs-tiny.cpio &&
./check21v.sh'` (repo copies kernel/rp4pro-boot/build21v.sh, check21v.sh).
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-21v.img, 22116352 B, sha256
  8fb27c232d2654d35edd6ea196b4fc9f66cc8639f50adb5cb4f361a13b372f0c, release 7.3.4-rp4pro-g7f519649c05e.
- kernel_size 0x14e29c8 (21899720) + ramdisk_size 0x5a (90) = 21899810 B = 20.885 MiB: 4314590 B under the 25 MiB
  rule, 5363166 B under the 26 MiB LK limit.
- Checks: build exit 0, driver compiles without warnings (also W=1; checkpatch --strict: only the old long comment
  line); header vs dumps/fw167/boot_a.bin: only kernel_size/ramdisk_size/id differ, dtb section IDENTICAL, gzip FLG
  0; packed ramdisk = initramfs-tiny.cpio; packed kernel = obj-21v Image; embedded cpio = initramfs-21v.cpio
  (15469568 B raw, 5364392 B gz), file list = image 21's modulo the release dir (148 entries, 40 modules); .config =
  obj-21's apart from CMDLINE and INITRAMFS_SOURCE; dtb = obj-21's byte for byte; depmod -e clean (and with UFS);
  Image carries the cmdline above, the 'not settled' check and the three diagnostics strings.
Untested on device. NOT flashed, nothing pushed.

### Device test plan for 21v (owner present; fallback = the image running now, 21dt/21t)
Helper: tools/acm/rp4-cpufreq-test (busybox sh; writes only scaling_governor / scaling_setspeed; `LIMIT` in mC,
default 80000). Commands below are run on the Mac from the repo root; N after a command = seconds to wait.
Stop rule for every step: max temperature above 80 C, a "STOP:" line from the helper, "NOT FOLLOWED" or "RAIL n
ABOVE THE VENDOR MAXIMUM" -> `sh /tmp/cft down`, then `sh /tmp/cft save`, pull the files, report. A hang or reset
-> after the reboot `rp4-pstore-check` (the last "target policyN: A -> B kHz" line names the step).
0. Flash boot-rp4pro-21v.img to boot_a by the usual route (STATUS "How to drive it"); wait for the ACM console.
   `python3 tools/acm/acmpush.py tools/acm/rp4-cpufreq-test /tmp/cft`
1. Read-only first look:
   `python3 tools/acm/acm2.py 'sh /tmp/cft status' 6` and `python3 tools/acm/acm2.py 'dmesg | grep -a mcupm' 6`
   Expect: firstboot21v, mode=1, default_governor=userspace; dmesg as run 21t up to "MCUPM CPU DVFS running", then
   three "trace LL|L|B: asked 0 kHz idx 0; csram req 15 cur 15 (500|437|659 MHz, fw ... kHz) vproc 650000 vsram
   750000 uV; calls fast 0 target 0"; policies userspace, cur 500000 / 437000 / 659000; state "pmic (read-only):
   vproc1 650000 vsram1 750000, vproc2 650000 vsram2 750000" (about); max temp well under 60 C.
   `python3 tools/acm/acm2.py 'sh /tmp/cft temps' 5`: note which zones exist and that the values are sane.
   If "MCUPM DVFS not started" / "not running": as section 6 (nothing or only the start was sent); save, report.
2. Guard on, baseline: `python3 tools/acm/acm2.py 'sh /tmp/cft guard' 4`, then
   `python3 tools/acm/acm2.py 'sh /tmp/cft bench 0' 40` -> about 23 s (run 21t: 23.36 s at 500 MHz).
3. LL, frequency only (OPP 14 has the OPP 15 voltage): `python3 tools/acm/acm2.py 'sh /tmp/cft set 0 600000' 6`
   Expect dmesg "target policy0: 500000 -> 600000 kHz, idx 14" and "trace LL: asked 600000 kHz idx 14; csram req
   14 cur 14 (600 MHz, fw 600000 kHz) ... calls fast 0 target 1"; policy0 cur 600000 hw 600000, trans 1.
   This is the proof that a request other than 15 reaches the firmware and is followed.
   - csram req 14 but cur 15 ("NOT FOLLOWED" after 1 s): the firmware ignores requests; `cat fwlog` shows whether
     it saw wfi 14 (then limit/base/en tell why). Save and stop.
   - csram req still 15: the write did not happen; state "calls" tells whether the driver was called.
4. LL with a voltage step: `... 'sh /tmp/cft set 0 1000000' 6` (idx 9, table 750 mV): expect cur 9, fw 1000000
   kHz, firmware vproc for LL >= 750000 uV, vsram >= vproc, pmic vproc2/vsram2 the same. `sh /tmp/cft bench 0`
   -> about 11.7 s. Then `set 0 1450000` (idx 5, 862.5 mV), `set 0 2000000` (idx 0, 1000 mV), bench -> about 5.9 s
   (4x the baseline). Note temperature after each.
5. L cluster (cpu4-6, vproc1 shared with B): `bench 4` at 437000, then `set 4 700000` (idx 14, 650 mV),
   `set 4 1162000` (idx 11, 750 mV), `set 4 1855000` (idx 5, 893.75 mV), `set 4 2354000` (idx 2, 1000 mV),
   `set 4 2600000` (idx 0, 1050 mV), `bench 4` -> about 6x faster than at 437000. Watch vsram1 on the last two
   steps: stock was seen with vsram = vproc + 100 mV; above 1120 mV the helper prints STOP (report; do not stay).
6. B core (cpu7): `sh /tmp/cft set 4 437000` first, then `bench 7` at 659000, `set 7 921000` (idx 14),
   `set 7 1258000` (idx 12, 750 mV), `set 7 1938000` (idx 6, 900 mV), `set 7 2600000` (idx 0, 1050 mV), `bench 7`
   -> about 4x.
7. Back down: `python3 tools/acm/acm2.py 'sh /tmp/cft down' 6`: all at minimum, rails back near 650 / 750 mV
   (`sh /tmp/cft status`).
8. schedutil (the fixed fast-switch path): `python3 tools/acm/acm2.py 'sh /tmp/cft sched' 6` -> state shows
   "governor schedutil fast_switch 1"; idle: low frequencies. Then `python3 tools/acm/acm2.py 'sh /tmp/cft load 8
   30' 40`: each 5 s line should show the policies at or near 2000000/2600000/2600000 (asked/hw equal), temperature
   rising; state "calls fast" in the thousands, stats/total_trans > 0, notify count rising. `bench 0` -> about 5.9 s
   without pinning anything. The thermal trips (fan 50/60/70 C; passive 82/90/96 C on the big zones, 90 C little)
   are below/around the 80 C stop rule: the guard ends the run before the passive trips act.
9. Longer load only if 8 stayed under 70 C: `sh /tmp/cft load 8 300` (acm2 timeout 320), fan audible, stop rule
   as above.
10. Hotplug: `echo 0 > /sys/devices/system/cpu/cpu7/online; sleep 1; sh /tmp/cft status; echo 1 >
    /sys/devices/system/cpu/cpu7/online; sleep 1; sh /tmp/cft status`: policy7 gone and back, B follows again.
11. `python3 tools/acm/acm2.py 'sh /tmp/cft unguard; sh /tmp/cft save' 8`; pull /tmp/21v-*.txt to
    research/captures/run21v/ (cat over acm2 or the ECM link). More trace lines: `echo 240 >
    /sys/module/mediatek_cpufreq_mcupm/parameters/trace`.

## 8. Run 21v analysis: schedutil works; the load test was cut by the helper's guard (2026-12-03 night, no device commands)

Inputs: research/captures/run21v/ (dmesg, state, fwlog, csram, policies, temps), tools/acm/rp4-cpufreq-test as run.
Question: after `cft sched` policy0 had moved (1.35 GHz, trans 32, fast calls 170), but `cft load 8 30` printed
asked/hw at the minimum for all policies for 30 s and the governor read userspace afterwards.

### Timeline from 21v-dmesg.txt (trace monitor = one line per cluster whose req/cur index changed, every 250 ms)
- 79.7-416.9 s: the userspace steps (target_index; "calls fast 0 target N"), all followed (P11). Last: B -> 659 MHz.
- No monitor line between 416.9 and 432.33 s: no index changed in that window, so `sched` ran shortly before the load.
- 432.33 s: LL asked 2000000 idx 0, csram req 0 cur 0, calls fast 170 target 5; L asked 2600000 req 0 cur 1
  (the firmware one 1 ms tick behind), fast 12 target 6; B asked 2600000 req 0 cur 0, fast 9 target 5. The
  target counts equal those of the last userspace steps: these requests came through ->fast_switch(), i.e.
  schedutil, and the firmware followed them (vproc 1000-1050 mV).
- 432.59 / 432.88 s: L asked 2507000 then 2200000, B 2529000 then 2292000, through fast calls (L fast 13 -> 17, B
  10 -> 14). LL stays at 2000000. This is the cpu-big alert trip (82 C, mt6893.dtsi, maps cpu4 + cpu7 in
  mt6893-retroid-rp4pro-cpufreq.dtsi, step_wise, polling-delay-passive 100 ms) lowering policy->max one or two
  OPPs per step; schedutil clamps to it. The little zones (cpu0-3) trip only at 90 C, hence LL unchanged.
- 433.07 s: "cft guard: 82167 mC > 80000, all policies to minimum". The guard's down(): `echo userspace >
  scaling_governor`, setspeed = cpuinfo_min_freq, `killall sha256sum`. 433.10-433.15 s: three "target policyN"
  lines (target_index, the userspace governor) to 500000 / 437000 / 659000.
- The load loop then sampled every 5 s: governor userspace, minimum, threads gone. Its `hot` check saw < 80 C
  again, so it printed nothing about the trip; the guard wrote only to kmsg (its stdout went to /dev/null).

### Verdict
(a)+(c): not the driver. Schedutil asked for the top OPP of every cluster under load, through the fast-switch path
fixed in a20b8aad7, the firmware followed within its 1 ms poll, and the thermal clamp worked through the same path
(downward requests followed too). The run ended after about a second because the helper's guard (80 C) is below
the kernel's own 82 C passive trip, and an 8-thread load at 1.0-1.05 V heats a cpu-big zone past 82 C that fast
(P13). The guard then switched every policy to userspace and killed the load silently.
Driver items checked and found fine: fast_switch returns the table frequency (policy->cur follows; stats counted
trans 176/26/22); index < 0 returns 0 (no change); rate limit = transition_latency 1 ms * 1.5 = 1.5 ms (>= the
firmware's 1 ms poll); dvfs_possible_from_any_cpu unset (only CPUs of the policy update it: correct, slightly
less responsive to remote wakeups; not needed); util estimation is the scheduler's. No driver change.
Not yet seen on hardware: schedutil dropping back at idle after a load (the guard took over first), sustained
schedutil under the thermal trips.

### Helper fix (tools/acm/rp4-cpufreq-test)
- guard: logs the zone and temperature ("cft guard: <zone> <mC> mC > LIMIT ...") to kmsg and appends it, with
  the governors it found, to /tmp/cft.guard.trip (cleared when the guard starts).
- load N SECONDS [CPUS]: optional CPU list (taskset), samples every second for the first 5 s and every 5 s after,
  each line with the governors, the thread count and the hottest zone; stops with "GUARD TRIPPED: ..." when the
  guard fired; prints the fast/target call counts before and after. `load 0 S` watches an idle system.
- save: /tmp/<marker>-*.txt (TAG from rp4pro=firstbootXX), plus the trip log.
- Tested under the handheld's busybox in the VM with a fake sysfs/thermal tree (a trip at 82167 mC was detected,
  reported, the loop stopped, the governors were userspace).

### Decision for image 23
Schedutil stays the default (CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL, no cmdline override), mode=1, trace 0.
Protection without the helper: the cpu-big passive trips 82/90/96 C (L + B), little 90 C (LL), "critical" 110 C
orderly poweroff (mt6893-retroid-rp4pro-thermal.dtsi), fan trips 50/60/70 C. Run 21v showed the 82 C trip act.
Fallback at runtime (no reflash): `sh /tmp/cft down` (all policies userspace at minimum) or
`for p in /sys/devices/system/cpu/cpufreq/policy*; do echo userspace > $p/scaling_governor; done`.

### Device test plan for 23 (owner present; fallback 22 8e7f44b2 or 21v 8fb27c23)
Commands run on the Mac from the repo root; N after an acm2 command = seconds to wait. Stop rule as s7 (helper
"STOP:", "NOT FOLLOWED", "RAIL n ABOVE THE VENDOR MAXIMUM", any zone above the guard limit -> `sh /tmp/cft down`,
`sh /tmp/cft save`, report).
0. Flash: handheld off (as left), `mtk w boot_a /Volumes/rp4build/out-rp4pro/boot-rp4pro-23.img --preloader
   ~/Downloads/RP4Pro_2024-06-28/preloader_ufs.img` (venv /Volumes/rp4build/mtkvenv), owner holds power 10-15 s.
   Retry once on "unpack requires a buffer of 12 bytes". Wait for the ACM console.
1. `python3 tools/acm/acmpush.py tools/acm/rp4-cpufreq-test /tmp/cft`, then
   `python3 tools/acm/acm2.py 'sh /tmp/cft status' 6`: firstboot23, mode=1, no default_governor; "mode 1 cpufreq
   registered trace 0"; three policies "governor schedutil fast_switch 1"; max temp well under 60 C.
2. `... 'sh /tmp/cft guard' 4` (80 C).
3. Idle: `... 'sh /tmp/cft load 0 10' 15`: mostly minimum or near it (the shell itself may lift LL briefly).
4. Per cluster (proves up AND back down): `... 'sh /tmp/cft load 4 20 0-3' 25` -> policy0 2000000/2000000, the
   others low; `... 'sh /tmp/cft load 0 10' 15` -> back down. Then `load 1 20 4` (policy4 near 2600000), `load 0
   10`, `load 1 20 7` (policy7 near 2600000), `load 0 10`. "after" call counts: fast rising, target unchanged.
5. `... 'sh /tmp/cft bench 0' 40`: about 5.8 s without any setspeed (21v: 5.76 s pinned at 2 GHz).
6. All cores: `... 'sh /tmp/cft load 8 30' 40`: expect "GUARD TRIPPED: cpu-big... 8xxxx mC" within a few seconds
   (as 21v; now reported). Optional, owner's call: let the kernel trips govern instead:
   `... 'sh /tmp/cft unguard; LIMIT=95000 sh /tmp/cft guard' 4`, `... 'sh /tmp/cft load 8 60' 70`: expect L/B
   stepping down at 82/90 C, LL at 90 C, fan audible, temperatures leveling below 95 C.
7. `... 'sh /tmp/cft unguard; sh /tmp/cft save' 8`, pull /tmp/23-*.txt (and 23-guard-trips.txt) to
   research/captures/run23/.
8. Modules + rootfs: copy /Volumes/rp4build/out-rp4pro/mods/rp4pro-mods-7.3.4-rp4pro-g585117b2665c.tar.gz and its
   .sha256 into /Volumes/rp4build/rootfs/v11/ (served on 10.55.0.2:8000); on the handheld `usbnet ecmlog`, then
   `rp4-modules` ("sha256 ok", "installed ..."), then `netroot`. In Debian: RetroArch, a game, `ls /sys/class/leds`
   (no *:indicator entries), `cat /sys/devices/system/cpu/cpufreq/policy*/scaling_cur_freq` while playing.
23u: the same with boot-rp4pro-23u.img and rp4pro-mods-7.3.4-rp4pro-ge8d071250667.tar.gz, then research/usb-host-dp.md s6.
