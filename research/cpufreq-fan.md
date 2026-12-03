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
