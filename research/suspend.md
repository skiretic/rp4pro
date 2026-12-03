# Suspend on the RP4 Pro (mainline 7.3.4): what exists, plan, stage-1 kernel

Written 2026-12-03 (suspend agent). Nothing here touched the device. Kernel branch `rp4pro-suspend`
(worktree /Volumes/rp4build/wt-suspend, local only; the kernel origin is PUBLIC, never push).

Sources: device-snapshot/dmesg.txt + live.dts (stock Android), research/captures/run8a-dmesg.txt (our
kernel), research/captures/firstboot1/expdb-after.txt (TF-A log + strings left in expdb),
dumps/fw167-adb/tee_a.img (TF-A BL31 binary), dumps/fw167-adb/spmfw_a.img, the 7.3.4 tree, TALIH
vendor 4.19 (mt6359-gauge.c via gh), chopin docs (MT6891-Mainline/docs chopin/linux/04-power.md,
archive/SUSPEND-ANALYSIS.md, SUSPEND-NOTES.md, read 2026-12-03).

## 1. Findings

| ID | Tag | Finding | Source |
|---|---|---|---|
| S1 | OBS | Firmware is PSCI v1.1, SMC conduit; stock DT node `arm,psci-1.0`. No "OSI mode supported" line, so platform-coordinated mode | dmesg.txt:25-29; run8a-dmesg.txt:78-82; live.dts:8614 |
| S2 | OBS | Stock Android suspends with s2idle, not deep: `mtk_lpm suspend-method:s2idle`; the `s2idle` idle state (psci param 0x1010100) is what the vendor cpuidle enters on suspend | live.dts:4379-4383, 7435-7495; dmesg.txt:2160 |
| S3 | DER | Stock TF-A implements PSCI SYSTEM_SUSPEND: its `plat_psci_ops` (BL31 0x48c374a0) has `get_sys_suspend_power_state` = 0x48c0f30c (non-NULL), and TF-A sets the SYSTEM_SUSPEND bit of PSCI_FEATURES exactly when that hook exists. So mainline will list `deep` in /sys/power/mem_sleep. The hook requests OFF at cpu/cluster/system and records power_state 0x01000101 (MTK state id 0x101) | disassembly of tee_a.img BL31 (strip 0x440 header, load base 0x48c01000, found from a string-pointer table); TF-A psci_setup.c (EXT, generic TF-A) |
| S4 | DER | TF-A CPU_SUSPEND (`validate_power_state` 0x48c0f264): original power_state format; level (bits 25:24) must be <= 1; bit 16 = power-down; calls a registered MTK cpu_pm hook first and returns INVALID_PARAMS if the hook is missing or says -ENODEV; records the param per CPU | same disassembly |
| S5 | DER | `pwr_domain_suspend` (0x48c0f9c4) passes (cpu, state id & 0xffff, deepest level) to the MTK cpu_pm hook (registered by mt_cpu_pm.c at BL31 init), so s2idle id 0x100 and SYSTEM_SUSPEND id 0x101 both land in the MTK low-power/SPM code | same |
| S6 | OBS | TF-A loads the SPM firmware itself at boot from the `spmfw` partition: strings `spm_load_pcm_firmware`, `use spmfw partition for %s`, `spm_firmware.bin`; boot log `[spm_boot_init:936] - spm finished`. spmfw_a.img holds `spm_firmware.bin`, `pcm_suspend_v1.14_20200519` = live.dts `sleep@10006000 spmfw_version`. The kernel loads no pcm_*.bin / SPM firmware | expdb-after.txt:70509, 70587, 71866-71898; spmfw_a.img strings |
| S7 | OBS | TF-A has the MTK lp stack: `mt_spm_internal.c`, `spm_update_rc_{bus26m,syspll,dram}`, `mt_lp_resource_user_register`, "Irqs remain push/control", "CPU_PM_CTRL", mcdi/mt_cpu_pm.c, spmc/mtspmc.c. The stock kernel feeds it through MTK SIP calls (mtk_lpm DT: constraints rc_bus26m/rc_syspll/rc_dram, irq-remain keypad edge + md wdt, lpm_sysram 0x11b500). Mainline sends none of these | expdb-after.txt:71856-71898; live.dts:4379-4530 |
| S8 | OBS | Our mt6893.dtsi carries the stock idle states (cpuoff_l/b 0x10001, clusteroff_l/b 0x1010001, mcusysoff 0x1010002, s2idle 0x1010100) but only as `mediatek,idle-state`; cpuidle-psci matches `arm,idle-state` only, so no state is registered and the CPUs idle in WFI. Order per CPU: cpuoff, clusteroff, mcusysoff, s2idle | mt6893.dtsi:24-152, 211-277; cpuidle-psci.c:226 |
| S9 | OBS | Image 14 config: SUSPEND, PM_SLEEP, FREEZER, CPU_IDLE, ARM_PSCI_CPUIDLE(_DOMAIN), DT_IDLE_STATES = y; PM_DEBUG off (no pm_test) | out-rp4pro/obj-14/.config |
| S10 | OBS | No SoC broadcast timer: `sys_timer@10017000` is `mediatek,sys_timer`, timer-mediatek matches `mediatek,mt6765-timer`. arm64 registers the hrtimer broadcast, so `local-timer-stop` states still work (one CPU keeps the broadcast) | mt6893.dtsi:2418; timer-mediatek.c:341; arch/arm64/kernel/time.c:62 |
| S11 | OBS | MT6359 IRQ is on EINT GPIO222 (chopin v166 fix in our base); mt6358-irq arms the parent EINT as wake unconditionally, child chip IRQCHIP_SKIP_SET_WAKE. power-key has `wakeup-source`; mtk-pmic-keys arms the press IRQ only (chopin v170). DER: every enabled PMIC IRQ wakes (power key press, RTC alarm, home key, charger...) | mt6893.dtsi:1866-1870, 2313-2318; mt6358-irq.c:133, 292; mtk-pmic-keys.c:265-310 |
| S12 | OBS | mtk_wdt suspend stopped the watchdog only if user space had it open; image 14 leaves a bootloader-started watchdog running and kernel-fed (busybox stage has no opener). DER: that would reset the device ~timeout into sleep. Fixed on the branch | mtk_wdt.c:298, 481-500 |
| S13 | EXT | chopin (same SoC, our base tree): `PM: suspend entry (deep)` printed (mainline offers deep there too); USB gadget -EBUSY, CMDQ/display wakelocks, Wi-Fi/BT IRQs aborted most tries; one "sleeps dead" when power key could not wake (PMIC IRQ then wired to GIC, before v166); 3 hangs and 3 garbled AMOLED screens; suspend abandoned, backlight toggle instead. Their fixes are in our base: mtu3 ip_awake_during_suspend, crtc wakelock skip, wakeup.c CHOPIN-ABORT/CHOPIN-WAKEUP prints, and wakeup.c ignores active wakeup sources (inpr) | chopin docs; wakeup.c:568-974; mtu3_plat.c:546-585; mtk_drm_crtc.c:6195 |
| S14 | OBS | No fuel gauge / current_now in mainline: MT6359 gauge has no driver, MT6360 charger/ADC cells are off; /sys/class/power_supply has no battery current. Stock: MT6359 gauge, R_FG_VALUE 5 (mOhm), CAR_TUNE_VALUE 100 | obj-14/.config; rp4pro.dts:380-390; live.dts:8547, 8584; FINDINGS B2 |
| S15 | EXT | MT6359 gauge registers (vendor): FG_CURRENT_OUT 0xd8a (s16, 610.352 uA/LSB at R_FG 50 mOhm), FG_CAR 0xd16 (15:0) + 0xd18 (31:16, bit 15 sign), 0.085 uAh/LSB at 50 mOhm; latch: 0xd0a bit0 FG_SW_READ_PRE, bit3 FG_SW_CLEAR, bit15 LATCHDATA_ST; values scale by 50/R_FG and car_tune | TALIH drivers/power/supply/mt6359-gauge.c:35-61, 345-347, 452-506, 1821-1890 |
| S16 | UNK | Deep (SYSTEM_SUSPEND id 0x101) and SPM-s2idle (id 0x100) without the vendor kernel's SIP setup: SPM wake mask default (EINT for the power key?), modem handshake (ATF `[SPM] error: md_sleep`, modem never booted under mainline), DRAM/26M constraints with no resource requests | S7 |
| S17 | UNK | Whether TF-A or SPM touches TOPRGU in suspend (RGU-ATF strings exist) | expdb-after.txt:70793 |

## 2. Driver readiness (stage 1 = s2idle)

| Driver | System sleep ops | Status / action |
|---|---|---|
| mediatek-drm v2 + DSI + panel-retroid-rp4pro | mtk_drm_pm_ops (mtk_drm_drv.c:5989); panel has none (DRM disables it through atomic suspend) | DER OK to try. chopin fixes present (v128 save state even when blanked, v129 re-init after resume). Our panel is LCD, no burn-in risk. Risk: resume garbage like chopin -> recovery = sway output off/on. Display MTCMOS is never powered down by us (display-bringup R1) |
| backlight pwm_bl + pwm-mtk-disp | pwm_bl has PM ops; pwm-mtk-disp none (follows backlight) | OK |
| panfrost | SYSTEM_SLEEP_PM_OPS (panfrost_device.c:895-897) | OK; no MFG power domain (G39), rail stays as is |
| AFE mt8192 (mt6893) + MT6359 codec + rp4pro card | AFE runtime PM only; card had no snd_soc_pm_ops | FIXED on branch (card .pm = snd_soc_pm_ops). RetroArch is SIGSTOPped anyway |
| gamepad (serdev MCU, retroid-pocket-gamepad.c) | none; UART 8250_mtk has PM ops | DER OK (driver re-syncs on frames). Later: send MCU sleep (stock cmd 07 01/02, UNK meaning) to save its power |
| fan (pwm-fan) | has PM ops (pwm-fan.c) | OK, fan stops in suspend |
| touch hynitron_cstxxx | none | OK (not a wake source; IRQ disabled in suspend). Later: reset low / VTP off for power |
| USB mtu3 gadget (ACM + ECM) | yes, chopin ip_awake_during_suspend | OK; host side sees the gadget stay up or drop. ACM console unusable while asleep |
| MT6359 keys | yes; power-key wakeup-source in dtsi | OK (S11) |
| mtk-kpd (vol keys) | none, not a wake source | OK |
| RTC rtc-mt6397 (MT6359) | yes, device_init_wakeup | OK: `rtcwake -m freeze -s N` = auto wake for unattended tests |
| watchdog mtk_wdt | only when user space holds it | FIXED on branch (S12) |
| MCUPM cpufreq (ours, mode=0) | none | OK (read-only). With DVFS later: needs resume re-check of CSRAM |
| msdc1 SD, i2c, LVTS, pinctrl/EINT, 8250 | yes | OK |
| UFS (13u modules, ro) | ufs-mediatek has PM ops | Untested; keep unloaded for suspend tests |
| Wi-Fi/BT | not built | n/a (chopin's main abort sources) |

## 3. Plan

### Stage 0 - read-only, any image (no new kernel)
`cat /sys/power/mem_sleep /sys/power/state`; expect `s2idle [deep]` (proves S3; image 14 has no
mem_sleep_default yet, so `mem` = deep there: do NOT write it). `ls /sys/devices/system/cpu/cpu0/cpuidle`
(expect state0 only, S8). `cat /sys/kernel/debug/wakeup_sources`, `/proc/interrupts`.

### Stage 1 - s2idle, display off, wake on power key (branch rp4pro-suspend)
Kernel (5 commits, section 4) registers the idle states disabled and makes `mem` = s2idle.
Order, one step per boot session, owner present for 1c onward:
1. 1a CPU idle at runtime, under load and idle, each for minutes (watchdog image recovers a hang):
   `for c in /sys/devices/system/cpu/cpu*/cpuidle; do echo 0 > $c/state1/disable; done` (cpuoff), check
   `state1/usage` grows; then state2 (clusteroff), then state3 (mcusysoff). Stop on hang, SError,
   panic, USB loss.
2. 1b s2idle framework with WFI-depth CPUs (state4 still disabled), auto wake by RTC, staged with
   pm_test (each needs PM_DEBUG):
   ```
   swaymsg output '*' power off          # or rp4-powerkey screen-off; DRM blanks
   echo freezer > /sys/power/pm_test; echo freeze > /sys/power/state
   echo devices > /sys/power/pm_test;  echo freeze > /sys/power/state
   echo none    > /sys/power/pm_test
   echo 1 > /sys/power/pm_print_times
   rtcwake -m freeze -s 20; dmesg | grep -E "PM:|CHOPIN|suspend|resume"
   ```
   Run from a script with output to /root (ACM is down while asleep), e.g.
   `nohup sh -c 'rtcwake -m freeze -s 20; dmesg > /root/s2idle1.txt' &`.
   Pass: "PM: suspend exit", display back after `output on`, gamepad/keys/audio/GPU work.
3. 1c same, then power-key wake (no RTC): `echo freeze > /sys/power/state`, press power.
4. 1d SPM-backed s2idle: enable state4 (`s2idle`, MTK id 0x100, the stock path) on all CPUs, repeat 1b/1c.
   Proof it went deep: `cat /sys/devices/system/cpu/cpu*/cpuidle/state4/usage` grows across the sleep
   (the menu governor never picks state4, min-residency 0xffffffff us; `s2idle_usage` stays 0 because
   plain cpuidle-psci has no ->enter_s2idle, cpuidle-psci.c:269 sets it only for the PSCI-domain
   variant, so s2idle enters the deepest enabled state through the normal path, sched/idle.c:213-230).
   This is where SPM/SIP gaps (S16) show up first; RTC wake is the safe probe.

### Stage 2 - deep (PSCI SYSTEM_SUSPEND, MTK id 0x101)
Only after 1d. `echo deep > /sys/power/mem_sleep; rtcwake -m mem -s 20`, then power key. Expected
risks: no wake (SPM wake mask), modem handshake abort, DRAM. Recovery from "sleeps dead": hold power
(PMIC long-press reset, works without the SoC). If deep only adds a little over 1d, stay on s2idle.

### Stage 3 - SPM / lpm work (only if 1d or 2 fails)
- Read why: SPM wake status after resume (SPM regs 0x10006xxx, the expdb dump at
  expdb-after.txt:70447-70508 lists the ones TF-A prints) and pstore.
- Port the vendor kernel's TF-A setup: mtk_lpm SIP calls (irq-remain push for the keypad edge, rc
  constraints bus26m/syspll/dram, CPU_PM_CTRL), from TALIH drivers/misc/mediatek/lpm (not yet read;
  get the SIP function IDs there). Upstream mt8192/mt8195 need none of this because their TF-A
  is open; ours is the vendor build.
- Power down what s2idle leaves on: touch VTP, gamepad MCU sleep command, panel rails, USB PHY
  (needs the gadget disconnected), display MTCMOS (no driver owns it, display-bringup R1).

### Stop rules
Any hang -> wait for the watchdog (image 14 base: panic=10, hard reset), read pstore before the next
test. Garbled panel after resume -> `swaymsg output '*' power off; ... on`; if it persists, reboot.
Do not loop suspend tests unattended until 1c passes 10 times.

## 4. Kernel branch rp4pro-suspend (on rp4pro-boot14 8fcddddac, local only)

| commit | what |
|---|---|
| 72520be9a | cpuidle: dt_idle_states honours `linux,cpuidle-default-off` -> CPUIDLE_FLAG_OFF (local, not upstream) |
| 5df7c2752 | dts rp4pro: the six stock idle states get `arm,idle-state` + default-off (base board dts, every tree) |
| 03e35ead4 | watchdog: mtk_wdt stops/restarts a kernel-fed running watchdog across sleep (S12) |
| 60368d105 | ASoC rp4pro card: `.pm = &snd_soc_pm_ops` |
| 406a6027a | rp4pro_defconfig: CMDLINE `mem_sleep_default=s2idle`; PM_DEBUG, PM_SLEEP_DEBUG |

Copies: kernel/suspend/0001-0005 + build.sh. Check build PASSED 2026-12-03: /Volumes/rp4build/out-suspend/build.sh (image 14 config,
Image + modules + drm-gpu-audio dtb, W=1 on the three touched .o). Boot behaviour unchanged with no
user action: states registered but disabled, `mem` = s2idle, nothing suspends by itself.

## 5. Power measurement

No `current_now` exists (S14). Methods, best first:
1. MT6359 coulomb counter (S15), averages over the whole sleep: read FG_CAR before and after.
   Registers sit behind PWRAP; `/sys/kernel/debug/regmap/<mt6359>/registers` can read 0xd16/0xd18.
   Vendor reads latch first (write 0xd0a bit0, a PMIC write: owner go) - UNK whether unlatched reads
   are coherent (read twice). mAh = signed CAR x 0.085 uAh x (50/5) / 1000, then calibrate (car_tune)
   against method 3 once. A small read-only helper (kernel or python over regmap) is the next tool.
2. FG_CURRENT_OUT 0xd8a for awake/screen-off baselines (0.61 mA x 10 per LSB at 5 mOhm, UNK scale).
3. Battery voltage drop over a fixed time (initramfs `batt`, MT6359 AUXADC): coarse, no setup.
4. External USB-C meter, battery near full and charging done (MT6360 CHG_STAT done): IBUS ~ system draw.
Compare: awake screen-on idle, screen-off (today's rp4-powerkey), stage 1b, 1d, 2; and stock Android
suspend drain with method 3 over the same time.

## 6. Rootfs change (rp4-powerkey, after stage 1c passes)

tools/rootfs-overlay/usr/local/sbin/rp4-powerkey: keep the screen-off path, add a suspend mode gated by
a flag file (e.g. /etc/rp4pro/suspend = "s2idle"), default off:
- short press: backlight 0, SIGSTOP retroarch + sway (as now), `swaymsg output * power off`, then
  `open("/sys/power/state","w").write("mem")` (= s2idle via mem_sleep_default; blocks until wake).
  `systemctl suspend` also works (logind SuspendState default "mem standby freeze") and runs
  system-sleep hooks, but adds logind/inhibitor moving parts; direct write is simpler for v1.
- after the write returns: drain the input device and ignore KEY_POWER for ~1 s (the waking press
  and its release arrive after resume and would toggle again), then output on, SIGCONT, restore
  backlight.
- trigger on release (already so), so the suspending press's release is not left pending (chopin's
  re-wake bug).
- on write error (EBUSY, abort) log `dmesg | grep CHOPIN-ABORT` lines and fall back to screen-off.
- logind stays HandlePowerKey=ignore; leave HandleSuspendKey/IdleAction off (no idle auto-suspend yet).
- add a oneshot rp4-cpuidle.service that enables the validated idle states (stage 1a/1d result).

## 7. Image 18 s2idle: the ~10 "WARNING / call trace" lines per suspend (analysis 2026-12-03, source only)

Observed (owner run, image 18 busybox, RTC 20 s and power-key wakes both PASS, captures not saved): about
10 lines with a call trace around `wakeup_source_activate` on every suspend, plus a display line from
`mi_dsi_display_wakeup_pending_doze_work`.

Most likely source: NOT a WARN_ON, but the chopin diagnostic our base carries in
drivers/base/power/wakeup.c (merged with MT6891-Mainline PR #9, see S13):
- wakeup.c:568-576 `wakeup_source_activate()`: if `pm_suspend_target_state != PM_SUSPEND_ON`, print
  `CHOPIN-WAKEUP: '<name>' activated during suspend` and `dump_stack()`. dump_stack prints
  "CPU: n UID: 0 PID: ... Hardware name ... Call trace:" + ~10 frames (looks like a WARNING but has no
  "WARNING:" / "cut here" line and does not taint).
- kernel/power/suspend.c sets pm_suspend_target_state at line 512 and resets it only at `Close:` (546),
  AFTER dpm_resume_end(). So every wakeup source that turns active from suspend entry to the end of
  device resume prints one stack: the wake itself (RTC alarm: rtc/interface.c `pm_stay_awake(rtc->dev.parent)`
  in rtc_update_irq / timer work; power key via the MT6359 IRQ), and resume-time stay_awake calls
  (mtk_dsi.c:3118 `prim_panel_wakelock` in the display early resume; the CRTC wakelock once
  mtk_drm_suspend_in_progress is cleared). The same applies to pm_system_wakeup() (CHOPIN-ABORT +
  dump_stack, line 932) if any hard wakeup event fires. Wi-Fi/BT (conninfra osal wake locks, btif
  `plock->ws`, btmtk eint/woble) print the same way once those modules are loaded (Debian/v9+), not in a
  busybox run.
- The only real WARN in that function is `WARN_ONCE(wakeup_source_not_usable(ws), "unusable wakeup
  source")` (wakeup.c:558): it fires at most once per boot, so it cannot be the per-suspend trace.
- `mi_dsi_display_wakeup_pending_doze_work` (mi_disp/mi_dsi_display.c:352, called from the DSI enable
  path mtk_dsi.c:2952 on resume) only logs `pending_doze_cnt = 0` at info level; harmless.

Does it matter: no. Informational, by design (chopin used it to name suspend blockers); suspend and both
wake paths passed. Cost: console spam (loglevel=8 -> panel + UART, slows resume a little) and noise in
pstore. Confirm on the next sleep run: `dmesg | grep -a -E 'CHOPIN-(WAKEUP|ABORT)|unusable wakeup|WARNING:'`
- expect one CHOPIN-WAKEUP per source (names: rtc / power key / prim_panel_wakelock ...) and no
"WARNING:". If a real `WARNING:` line appears, save it (it would be a different site). Optional for a
later image: gate the two dump_stack() calls behind `pm_debug_messages` (keep the one-line names), or
drop the stacks once suspend is in the rootfs.
