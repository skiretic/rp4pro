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
- DT: mt6893-retroid-rp4pro-cpufreq.dtsi: node cpufreq@11bc00 with reg csram (0x11bc00, 0x1400),
  mbox (0x1031fd80, 0xa0), mbox-regs (0x10300000, 0x200); phandles to MT6315 usid 7 (SPMI) and
  MT6359 (PWRAP); mediatek,cpu-level = <0>.
- Probe, always: map, log CSRAM header and per-cluster cur/req index, debugfs
  /sys/kernel/debug/mtk-mcupm-cpufreq/csram (whole 5 KiB, read-only), read the four CPU rails
  READ-ONLY: MT6315 usid 6 ELR0 (vproc1, L+B), usid 7 ELR4 (vproc2, LL+CCI) via raw
  spmi_ext_register_readl on an unregistered spmi_device; MT6359 VSRAM_PROC1/2 ELR (0x1b40/0x1b42)
  via the PWRAP regmap. No regulator device is created; no PMIC register is written.
- `mediatek_cpufreq_mcupm.mode=0` (default): stops here.
- `mode=1`: refuses unless rails are inside vendor limits; then repeats the stock order:
  guards + clear CSRAM data area + PPM full range; table FY_26G26G + CCI map; IPI 0
  INIT_PTBL; IPI 10 INIT_VOLT x4 (LL, L, B, CCI with their rail's vproc/vsram); IPI 1 DVFS_INIT
  (level 0); SCHED_DIS = 1; then registers cpufreq driver "mtk-mcupm": policy0 = cpu0-3 (LL), policy4 = cpu4-6
  (L), policy7 = cpu7 (B), 16 OPPs each, fast switch (one MMIO write of the OPP index to
  +0x37c + 4*cluster), `get` = current index at +0x354, cluster marked on at policy init,
  CPUFREQ_IS_COOLING_DEV (cpufreq cooling devices for the thermal maps).
- Each IPI waits up to 2 s for the ack bit; any failure aborts before cpufreq registers. The
  ack words are logged.
- Thermal: the dtsi adds cpu7 to the existing cpu-big0..3 passive trips (82/90/96 C; chopin
  only throttled cpu4) and a 90 C passive trip with cpu0 cooling on the little zones.
- defconfig: ARM_MEDIATEK_CPUFREQ (direct PLL/regulator driver) off,
  ARM_MEDIATEK_CPUFREQ_MCUPM on.

### Risks / UNK
- UNK: whether LK leaves the MCUPM firmware in a state that accepts INIT_PTBL again (stock
  kernel does it once per boot; so do we, so INF fine).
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
Stage C, start DVFS (cmdline `mediatek_cpufreq_mcupm.mode=1`, kernel CMDLINE is forced: rebuild
   with it, or a separate image): dmesg ipi 0/10/1 acks and "MCUPM CPU DVFS running";
   `cpupower frequency-info` / scaling_cur_freq per policy; `cat
   /sys/kernel/debug/mtk-mcupm-cpufreq/csram` cur idx follows requests; set min=max at a low
   OPP then a high one and time a CPU-bound loop (`openssl speed` or `sha256sum` of 1 GB) to
   confirm the clock really changes; then stock modes via set_mode; watch temps.
   If an IPI times out the driver aborts before cpufreq registers (CPUs stay as LK left them).

## 5. Branch state
rp4pro-cpufreq on rp4pro-boot 11f83dfe5: 3b39f08ef thermal trips, 341905951 fan, 3b60485a6 MCUPM
cpufreq driver, 45c5783eb cpufreq DT + defconfig. `make O=/Volumes/rp4build/out-cpufreq
rp4pro_defconfig; make -j11 Image.gz` in VM "debian" (no CROSS_COMPILE): exit 0, no new
warnings (2026-12-02). Patches 0001-0004 in kernel/cpufreq/. The board tree is the one
embedded by CONFIG_MT6893_EMBEDDED_DTB_RP4PRO (arch/arm64/kernel/rp4pro-board.dts).
