# RP4 Pro stock performance modes (fw 167, Android 13, kernel 4.19)

Date: 2026-12-02. Source: files only (no device access). Interoperability RE of owner's firmware.
Tags: OBS = seen in a file (cited), DER = derived from OBS by reasoning, INF = inference /
outside knowledge (MTK BSP conventions), UNK = unknown.

Artifacts produced for this note:
- super.img LP metadata parsed by hand; vendor_a / system_a / product_a carved and extracted with 7z
  into scratch (.../scratchpad/perf/{vendor,system}) -- not durable.
- MtkSystemUI.apk (from system_ext) decompiled to /Volumes/external2/rp4pro/decompiled/MtkSystemUI/sources/
- /system/bin/pservice copied to /Volumes/external2/rp4pro/decompiled/pservice/pservice
  (sha256 5f2905eb...8d89) and r2 disassembly of its cpu_init thread to
  /Volumes/external2/rp4pro/decompiled/pservice/cpu_init.asm ("asm:N" below = line N of that file).
- rp3launcher.apk decompiled to /Volumes/external2/rp4pro/decompiled/rp3launcher/.
- boot_a.img kernel (gzip, header v2, page 2048) decompressed to scratch kernel.img (27392000 bytes).

## 1. Summary (TL;DR)

- OBS: There are three modes, stored as Settings.System int `performance_mode`:
  0 = NORMAL ("Normal mode"), 1 = STANDARD ("Performance mode"), 2 = HIGH ("High performance mode").
  MoorechipSettingsLib.java:47-50,106.
- OBS: The only writer is the SystemUI quick-settings tile "performancemode"
  (com.android.systemui.qs.tiles.PerformanceTile). On selection it writes the Settings key AND
  `setprop persist.vendor.debug.mode <0|1|2>`. PerformanceTile.java:114-118,140-142.
- OBS: The root daemon /system/bin/pservice (init service, user root, seclabel u:r:pservice:s0,
  started on `property:dev.bootcomplete=1`, device-snapshot/init_rcs.txt:3198-3210) runs a thread
  `cpu_init` that polls `persist.vendor.debug.mode` once per second and applies the mode with
  `popen("echo ... > <node>")` shell writes to MTK vendor-kernel nodes:
  /proc/ppm/policy/ut_fix_freq_idx, /proc/ppm/policy/retro_min_cpu_freq,
  /sys/kernel/ged/hal/custom_boost_gpu_freq, /sys/devices/platform/10012000.dvfsrc/helio-dvfsrc/
  dvfsrc_force_vcore_dvfs_opp, /proc/gpufreq/gpufreq_opp_freq.
- OBS: No init `on property:` trigger, no PowerHAL/perfservice table, and no thermal-config switch is
  involved. grep of all vendor/system rc files found no trigger on performance_mode/debug.mode;
  the only binaries in system/vendor holding the string persist.vendor.debug.mode is pservice.
- OBS: The fan is coupled to the mode in SystemUI FanTile (see section 5).

## 2. Mode -> knob -> value table

CPU clusters (OBS dmesg.txt:196-199, live.dts cluster*_opp): cluster0 = cpu0-3 (4x A55, "LL"),
cluster1 = cpu4-6 (3x A78, "L"), cluster2 = cpu7 (1x A78, "B"). PPM index 0 = fastest OPP,
15 = slowest (OBS: idle PPM state prints min_idx 15 / max_idx 0, dmesg.txt:2276). Index->MHz from
section 4 tables (DER).

| Mode (performance_mode / persist.vendor.debug.mode) | Knob | Value written | Meaning | Tag / cite |
|---|---|---|---|---|
| 0 Normal | /proc/ppm/policy/retro_min_cpu_freq | `6 10 11` | per-cluster min-freq idx: LL idx6=1350, L idx10=1335, B idx11=1370 MHz floor | OBS asm:208; meaning INF (Retroid-added node, name only) |
| 0 Normal | /proc/ppm/policy/ut_fix_freq_idx | `-1 -1 -1` | release any fixed CPU freq | OBS asm:214; INF -1 = unfix |
| 0 Normal | /sys/kernel/ged/hal/custom_boost_gpu_freq | `33` | GPU floor at OPP33 = 492 MHz | OBS asm:221; floor semantics INF |
| 0 Normal | dvfsrc_force_vcore_dvfs_opp | `-1` | release vcore/DRAM force | OBS asm:220; INF |
| 1 Performance | retro_min_cpu_freq | `6 6 0` | floor LL 1350, L 1740, B 3000 MHz | OBS asm:227 |
| 1 Performance | ut_fix_freq_idx | `2 1 0` | FIX (min=max) LL idx2=1725, L idx1=2507, B idx0=3000 MHz | OBS asm:233; effect OBS dmesg.txt:13554 shows PPM LL (2)(2) L (1)(1) B (0)(0) written by `sh` |
| 1 Performance | custom_boost_gpu_freq | `24` | GPU floor at OPP24 = 675 MHz | OBS asm:240; INF floor |
| 1 Performance | dvfsrc_force_vcore_dvfs_opp | `0` | force DVFSRC OPP0 = highest vcore (0.75 V) + DRAM | OBS asm:239; INF meaning; vcore list OBS dmesg.txt:1474 |
| 2 High | retro_min_cpu_freq | `6 6 0` | same as mode 1 | OBS asm:162 |
| 2 High | ut_fix_freq_idx | `0 0 0` | FIX all clusters at max: LL 2000, L 2600, B 3000 MHz | OBS asm:168 |
| 2 High | custom_boost_gpu_freq | `0` | GPU floor at OPP0 = 886 MHz (GPU pinned at max) | OBS asm:175; INF floor |
| 2 High | dvfsrc_force_vcore_dvfs_opp | `0` | force highest vcore/DRAM OPP | OBS asm:174 |
| any, screen off (debug.tracing.screen_state==1) | ut_fix_freq_idx | `-1 -1 -1` | unfix | OBS asm:133,181 |
| screen off | retro_min_cpu_freq | `15 15 15` | floors to lowest OPP (500/437/659 MHz) | OBS asm:187 |
| screen off | custom_boost_gpu_freq | `33` | GPU floor 492 MHz | OBS asm:192 |
| screen off | /proc/gpufreq/gpufreq_opp_freq | `0` | release fixed GPU freq (MTK: 0 = disable fix) | OBS asm:201; INF meaning |
| screen off | dvfsrc_force_vcore_dvfs_opp | `-1` | release | OBS asm:200 |
| any, cpu temp >= 110000 mC (/sys/class/thermal/thermal_zone4 = mtktscpu) | ut_fix_freq_idx | `10 -1 -1` then immediately `-1 -1 -1` | net effect: release CPU fix; mode re-applied later | OBS asm:85-86,127; zone4 type OBS thermal.txt:152; net effect DER |
| (not touched in any mode) | cpufreq governor, core count, thermal policy, PowerHAL | -- | unchanged | OBS (no such strings in pservice) |

Notes:
- DER: in modes 1 and 2 the ut_fix values override the retro_min floor (fix sets min=max).
- OBS: other values of the property (not 0/1/2) do nothing (asm:153-158 falls back to the loop).
- DER: cpu_init loop (asm): reads `persist.vendor.debug.mode` with default **1** (asm:67-70,
  `property_get_int32(..., 1)`), compares with last applied mode, re-applies on change and also
  periodically (a counter of ~10 one-second ticks). It sleeps `persist.sys.performance` seconds
  (default 20) after sys.boot_completed before starting (asm:40-46).
- OBS: pservice main() sets `debug.tracing.screen_state 2`, `setenforce 0`, then starts two
  threads: 0x3851 = cpu_init and 0x3c15 = do_sdcard_shell (r2 disasm of main, pthread_create @0x37a0/0x37ae).
- OBS: `persist.vendor.debug.mode` is absent from device-snapshot/getprop.txt (74 other
  persist.vendor.* props are present), so on this unit pservice was running mode 1 (Performance)
  while Settings `performance_mode` defaults to 0 / QS shows Normal. DER: confirmed by PPM state
  dmesg.txt:13554 and 23637 (UT policy bit 0x2 set, LL/L/B fixed at idx 2/1/0). INF: stock default
  behaviour until the user touches the tile is therefore "Performance".
- OBS: MTK PowerHAL still applies its own boosts independently (e.g. mtkPowerMsgHdl raising min idx
  to 2/2/4, dmesg.txt:12384); power_app_cfg.xml has 65 per-package entries (Tencent/NetEase games,
  none Retroid-specific). Not tied to the Retroid modes (OBS: pservice has no PowerHAL calls).

## 3. Code path with citations

1. UI: SystemUI QS tile, spec "performancemode".
   - OBS QSFactoryImpl.java:175-176 (`case "performancemode": return mPerformanceTileProvider.get()`).
   - OBS PerformanceTile.java:122-128 builds 3 entries (labels quick_settings_normal_mode /
     quick_settings_performance_mode / quick_settings_high_performance_mode) -> values 0/1/2.
   - OBS PerformanceTile.onItemSelect (114-118): `MoorechipSettingsLib.performanceMode.set(v)`
     (Settings.System "performance_mode") then `setPerformanceMode(v)`.
   - OBS PerformanceTile.setPerformanceMode (140-142):
     `SystemProperties.set("persist.vendor.debug.mode", String.valueOf(i))`.
   - OBS ContentObserver on Settings.System performance_mode (42-48, 54-56) re-runs setPerformanceMode,
     so any other app writing the Settings key also reaches the property (DER).
   - Paths: /Volumes/external2/rp4pro/decompiled/MtkSystemUI/sources/com/android/systemui/qs/tiles/PerformanceTile.java,
     .../com/android/settingslib/MoorechipSettingsLib.java, .../qs/tileimpl/QSFactoryImpl.java.
2. Retroid apps (no applier there):
   - OBS RP3Settings: SettingsController binder registers "PreformanceProvider" (sic) as an empty
     stub `p035l1.h extends p017f1.d` (interface com.ro.settings.IPerformanceControlProvider)
     -- decompiled/RP3Settings/sources/p026i1/a.java:87-89, p035l1/h.java, p017f1/d.java.
     T0/a.java:248 declares key "performance_mode" but nothing else references it.
   - OBS GameAssistant: v0/a.java:249 reads Settings "performance_mode"; per-app SQLite column
     application_config.performance_mode (D0/a.java:84,215) is only read; its only use is fan logic
     in receiver/ScreenStateReceiver.java:44-57 (custom fan speed when fan_mode==6 and perf==2).
     The strings performance_mode_*_text exist but are unreferenced in code. No writer of the mode
     found in GameAssistant (dex string scan). INF: overlay per-game performance is vestigial in fw 167.
   - OBS rp3launcher: only constants in com/retroidpocket/common/settings/CommonSettings.java:29-32,127.
   - OBS dex string scan of every .apk/.jar in system+vendor: "performance_mode" appears only in
     RP3Settings, rp3launcher, FactoryTest, GameAssistant, MtkSystemUI.
3. Applier: /system/bin/pservice (32-bit ARM, 16504 bytes, stripped but with symbols cpu_init,
   device_manager, do_sdcard_shell, BinderServiceP::onTransact).
   - OBS strings + disassembly: decompiled/pservice/cpu_init.asm (whole function, 250 lines).
   - OBS init: device-snapshot/init_rcs.txt:3198-3210; running as PID 813 (ps.txt:414).
   - OBS SELinux denials for pservice writing these nodes, all permissive=1:
     dmesg.txt:13922-13923 (retro_min_cpu_freq), 21518-21519 (ut_fix_freq_idx), custom_boost_gpu_freq
     dmesg.txt:14048, dvfsrc_force_vcore_dvfs_opp dmesg.txt:14050, gpufreq_opp_freq dmesg.txt:19697.
4. Kernel side (vendor 4.19, from boot_a kernel strings):
   - OBS function names `ppm_ut_fix_freq_idx_proc_write`, `ppm_retro_min_cpu_freq_proc_write`,
     node names `ut_fix_freq_idx`, `retro_min_cpu_freq`, message "@%s: Invalid input! fix_freq[%d] = %d",
     `ged_dvfs_custom_boost_gpu_freq`, `gpufreq_opp_freq`.
   - INF: retro_min_cpu_freq is a Retroid addition to MTK's PPM UT policy (mtk_ppm_policy_ut.c);
     exact semantics UNK (name says per-cluster min-freq idx). OBS: after its writes the PPM summary
     lines still print min_idx 15 for every cluster (e.g. dmesg.txt:18671), so it does not show up
     as a PPM policy limit -- UNK how/if it acts.
   - INF (MTK GED source knowledge): custom_boost_gpu_freq = GPU OPP index used as a floor
     (freq id never goes above this index, i.e. lower index = higher min freq).

## 4. OPP tables

CPU (OBS live.dts cluster0_opp line 6575, cluster1_opp line 6104, cluster2_opp line 197; 16 OPPs
each; PPM idx = sorted by descending freq, DER). INF: DT tables match the MTK cpufreq_v2 runtime
table for efuse segment 0x10 (dmesg.txt:1402); not cross-checked against /proc/ppm/dump_cluster_*.

| idx | LL A55 MHz/mV | L A78 MHz/mV | B A78 MHz/mV |
|---|---|---|---|
| 0 | 2000/1000 | 2600/1050 | 3000/1050 |
| 1 | 1800/950 | 2507/1031 | 2892/1031 |
| 2 | 1725/931 | 2354/1000 | 2713/1000 |
| 3 | 1625/906 | 2200/968 | 2600/981 |
| 4 | 1525/881 | 1985/918 | 2463/956 |
| 5 | 1450/862 | 1855/893 | 2284/925 |
| 6 | 1350/837 | 1740/868 | 2141/900 |
| 7 | 1250/812 | 1624/843 | 1998/875 |
| 8 | 1075/768 | 1537/831 | 1820/843 |
| 9 | 1000/750 | 1451/812 | 1632/812 |
| 10 | 925/731 | 1335/787 | 1482/787 |
| 11 | 850/712 | 1162/750 | 1370/768 |
| 12 | 750/687 | 1046/725 | 1258/750 |
| 13 | 675/668 | 902/693 | 1108/725 |
| 14 | 600/650 | 700/650 | 921/693 |
| 15 | 500/650 | 437/650 | 659/650 |

GPU (Mali-G77 MC9; OBS: GPU segment_id 1 from efuse 0x10, dmesg.txt:4417). OBS: two 41-entry
tables in the kernel image (struct of 5 u32: kHz, vgpu 10uV, vsram 10uV, postdiv, aging) at
kernel.img offsets 0x18682b0 and 0x18685e4; same freqs, slightly different low-end voltages.
UNK which table / whether segment 1 caps the top OPP; INF: working index == this table index.
Correction 2026-12-02 (gpu-bringup.md G26-G28, stock kernel disasm): segment_id 1 = MT6891 SKU and
caps the GPU at idx 8 = 836 MHz (request idx + 8), so High mode runs 836 MHz on this unit, not 886;
the table is chosen by efuse FAB_INFO4 (UNK here).

| GPU idx | MHz | | GPU idx | MHz |
|---|---|---|---|---|
| 0 | 886 | | 21 | 705 |
| 1 | 879 | | 22 | 695 |
| 2 | 873 | | 23 | 685 |
| 3 | 867 | | 24 | 675 (Performance floor) |
| 4 | 861 | | 25 | 654 |
| 5 | 854 | | 26 | 634 |
| 6 | 848 | | 27 | 614 |
| 7 | 842 | | 28 | 593 |
| 8 | 836 | | 29 | 573 |
| 9 | 825 | | 30 | 553 |
| 10 | 815 | | 31 | 532 |
| 11-20 | 805..715 (10 MHz steps) | | 32 | 512 |
| | | | 33 | 492 (Normal / screen-off floor) |
| | | | 34-40 | 471, 451, 431, 410, 390, 370, 350 |

Vcore (DVFSRC): OBS dmesg.txt:1474 "FINAL vcore_opp_uv: 750000, 725000, 650000, 600000, 575000".
INF: DVFSRC OPP0 = 0.75 V with the top DRAM rate; DRAM rate table UNK from these files.

## 5. Fan coupling (SystemUI FanTile)

OBS FanTile.java:56-89 (decompiled/MtkSystemUI/.../qs/tiles/FanTile.java) observes performance_mode:
- Normal (0), on a real change: fan_mode := DISABLED (0).
- Performance (1): if fan_mode != SMART(4) -> fan_mode := QUIET (1).
- High (2): if fan_mode is DISABLED(0) or QUIET(1) -> fan_mode := SPORT (5).
Fan modes enum OBS MoorechipSettingsLib.java:63-70. Actual PWM curves live in RP3Settings
FanProvider (decompiled/RP3Settings/sources/p029j1/b.java; mid_custom fan_pwm with
ro.config.fan.pwm.max.value default 520, b.java:323) -- not analysed here (UNK curve per mode).

## 6. Thermal

- OBS: pservice's only thermal action is the 110 C check on thermal_zone4 (mtktscpu), see table.
- OBS: MTK thermal_manager configs in vendor/etc/.tp/ (thermal.conf, thermal.off.conf,
  .ht120.mtc, .thermal_policy_08) are obfuscated; nothing in the mode path switches them.
  UNK: their trip points (need deobfuscation).

## 7. How to reproduce under mainline

Policy numbering assumes mainline cpufreq policies policy0 (cpu0-3), policy4 (cpu4-6), policy7 (cpu7).
UNK: whether mainline has a working MT6893 cpufreq (MCUPM/CSRAM "cpufreq-hw") and Mali devfreq
driver; values below are what to write once they exist. All kHz.

| Mode | policy0 min/max | policy4 min/max | policy7 min/max | GPU devfreq min_freq | DRAM/vcore |
|---|---|---|---|---|---|
| Normal (0) | 1350000 / 2000000 | 1335000 / 2600000 | 1370000 / 3000000 | 492000000 Hz | no request |
| Performance (1) | 1725000 / 1725000 | 2507000 / 2507000 | 3000000 / 3000000 | 675000000 Hz | max (pin) |
| High (2) | 2000000 / 2000000 | 2600000 / 2600000 | 3000000 / 3000000 | 836000000 Hz (SKU cap, G26) | max (pin) |
| Screen off | 500000 / max | 437000 / max | 659000 / max | 492000000 Hz | no request |

- DER: Normal-mode floors come from retro_min "6 10 11"; its real effect is UNK (sec. 3.4), so
  treating it as scaling_min_freq is a best guess (INF). Performance/High use ut_fix (min=max),
  which is OBS-confirmed in PPM logs.
- Mechanism: write /sys/devices/system/cpu/cpufreq/policyN/scaling_{min,max}_freq (or use
  freq_qos/PM QoS from a small daemon or a sysfs "profile" helper); governor stays schedutil (stock
  never changes it). GPU: /sys/class/devfreq/<mali>/min_freq. DRAM/vcore: on mainline MediaTek this
  is the dvfsrc driver (soc/mediatek/mtk-dvfsrc + interconnect provider + dvfsrc regulator); pin by
  requesting peak bandwidth through interconnect, or via a devfreq userspace governor if exposed. UNK:
  MT6893 dvfsrc support upstream.
- Thermal: replicate the 110 C safety via a thermal-zone trip on the CPU sensor (LVTS/thermal_zone)
  bound to cpufreq cooling instead of a userspace poll; stock simply drops the CPU fix at >= 110 C.
- Fan: map modes to fan profiles per section 5 (High -> SPORT, Performance -> QUIET unless SMART,
  Normal -> off) using a pwm-fan / hwmon node with a thermal trip table.
- Re-apply cadence: stock re-writes every ~10 s (DER), which hides overrides by other agents; on
  mainline a single write with no competing writer is enough (INF).
