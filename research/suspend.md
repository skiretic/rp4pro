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

## 8. Deep sleep: what stock really does, what mainline misses, ranked plan (2026-12-03, sleep21 agent)

Offline only: no device access, nothing flashed or pushed. New sources: V = TALIH vendor 4.19
(github TALPAD-BOOM-Developers/TALIH-PD2-Kernel, branch susfs+resukisu, read via gh API, not copied into git):
drivers/misc/mediatek/lpm/{mtk_lpm_module.c, platform/mtk_lpm_irqremain.c, mtk_lpm_rc.c,
mtk_lpm_resource_ctrl.c, inc/mtk_lpm_module.h}, lpm/modules/platform/mt6885/{mt6885.c, mtk_lp_plat_apmcu.c,
mtk_lp_plat_apmcu_mbox.c, idles/mt6885_mcusys.c, suspend/mt6885_suspend.c}, lpm/modules/debug/mt6885/mt6885_logger.c,
lpm/modules/include/mt6885/{mt6885_spm_reg.h, mt6885_pcm_def.h, mtk_lp_plat_apmcu_mbox.h},
drivers/cpuidle/cpuidle-mediatek.c, include/mt-plat/mtk_secure_api.h (mt6893 builds the mt6885 lpm platform).
K = kernel tree rp4pro-boot19 (7.3.4). Plus device-snapshot/{dmesg.txt, live.dts, proc_interrupts.txt},
dumps/fw167-adb/tee_a.img strings, firstboot1/expdb-after.txt.

### 8.1 Findings

| ID | Tag | Finding | Source |
|---|---|---|---|
| S18 | OBS | Stock "mem" IS s2idle. mtk_lpm reads `suspend-method = "s2idle"`, sets NOSYSCORE_CB and forces `mem_sleep_current = PM_SUSPEND_TO_IDLE`; PSCI SYSTEM_SUSPEND is never called on stock. The deep power comes from the cpuidle state named `s2idle` (PSCI CPU_SUSPEND param 0x1010100), entered by every CPU during s2idle | V mtk_lpm_module.c:367-424; live.dts mtk_lpm + idle-states; dmesg.txt:2160 |
| S19 | OBS | The vendor cpuidle driver enters every state with plain `arm_cpuidle_suspend(idx)` = PSCI CPU_SUSPEND with the DT param, the same SMC mainline cpuidle-psci issues. Vendor code only wraps prepare/resume hooks around it | V cpuidle-mediatek.c:30-57, 73-79 |
| S20 | OBS | Those hooks do no hardware work at suspend time. s2idle model: the last CPU runs syscore_suspend, then `__mt6885_suspend_prompt` which only ORs flags into a static variable (`mt6885_do_mcusys_prepare_pdn` = bookkeeping) and reads modem sleep counters; CCCI notifies the modem (no modem under mainline). The SPM hand-off is TF-A's alone, triggered by state id 0x100 on the last CPU (S5) | V mt6885_suspend.c:153-322; mt6885.c:18-48 |
| S21 | DER | So answer to "PSCI SYSTEM_SUSPEND or vendor SMC/SPM path": TF-A implements SYSTEM_SUSPEND (S3: hook present, id 0x101), but the path stock ships and MediaTek tested is s2idle + CPU_SUSPEND 0x1010100 -> TF-A mt_cpu_pm -> SPM `pcm_suspend` firmware. No per-suspend vendor SMC is needed. Mainline already issues the right SMC once state4 is enabled on all CPUs | S18-S20, S3-S5 |
| S22 | OBS | Firmware-facing setup the vendor kernel does ONCE at boot (mainline does none): (a) SIP `MTK_SIP_MTK_LPM_CONTROL` = 0xC2000507, x1 = 0xDA000000 \| user<<16 \| uid: irq-remain list (cpu_pm uid 2/3/4 + cpu_pm_lp 1-5), stock list = keypad edge (wake src 0x4), MD WDT edge (0x2000000), level IRQs of mali/vpu/mdla/edma/i2c0/btif/bt (wake src 0); constraints rc_bus26m/syspll/dram value 1 -> spm_dbg uid 18 (DOE_RC) SET id 0/1/2; resource-ctrl list -> spm_dbg uid 17 SET id,value. (b) mcusysoff prompt only GETs MCUSYS_STATUS (read). TF-A defaults without the DOE calls: UNK | V mtk_lpm_irqremain.c:184-291, mtk_lpm_rc.c, mtk_lpm_resource_ctrl.c, mtk_lpm_module.h:27-180, mtk_secure_api.h:259; live.dts mtk_lpm; dmesg.txt:2194-2232 |
| S23 | OBS | MCUPM handshake at boot (kernel thread): wait MCUPM mbox3 TASK_STA == 1 (INIT), then ARMPLL_MODE = 2 (OFF), BUCK_MODE = 2 (OFF), PWR_CTRL_EN = MCUSYS \| BUCK \| ARMPLL (\| CM), AP_READY = 1. Until MCUPM is ready AND uptime > 60 s the vendor blocks CPU-off states with a 2 us QoS. Stock dmesg matches: "MCUSYSOFF Didn't enter low power scenario" every 5 s until 63 s, then "MCUSYSOFF wake up by R12_SYS_TIMER_EVENT_B / R12_EINT_EVENT_B" | V mtk_lp_plat_apmcu_mbox.c:147-187, mtk_lp_plat_apmcu_mbox.h; mtk_lp_plat_apmcu.c:28-43, 220-248, 321-339; dmesg.txt:9356-16653, 22179 |
| S24 | DER | mbox3 slot addresses (mt6893.dtsi mcupm `mbox3_base` 0x1031fec0, 4-byte slots): AP_READY 0x1031fec0, PWR_CTRL_EN 0x1031fed0, BUCK_MODE 0x1031fed8, ARMPLL_MODE 0x1031fedc, TASK_STA 0x1031fee0. INF: slot n = base + 4n (as our cpufreq driver's mbox0/1 send area at +0). Nothing in mainline writes them | K mt6893.dtsi:5489-5492; V mtk_lp_plat_apmcu_mbox.h:37-89 |
| S25 | OBS | Firmware loaders: SPM `pcm_suspend` by TF-A from spmfw at boot (S6); SSPM and MCUPM by the bootloader ("[PART] part: sspm_a img: tinysys-sspm", "[BLDR] MCUPM part. load & reset finished"), before the kernel, on every boot incl. ours. The kernel loads none | expdb-after.txt:101051-101113, 104899-104961 |
| S26 | OBS | Stock binds `systimer@10017000` ("mediatek,mt6893-timer", "mediatek,mt6765-timer", clk13m 13 MHz) and uses it as the tick broadcast (GIC 265 "systimer@10017000", ~70k IRQs in /proc/interrupts). Our dtsi node is only "mediatek,sys_timer" (no driver) with clocks = CLK_TOP 148 (spmi_mst_sel), so mainline has only the hrtimer broadcast (rating 0, FEAT_HRTIMER) | live.dts:4765-4771; proc_interrupts.txt:1; K mt6893.dtsi:2418-2424, timer-mediatek.c:284-341, tick-broadcast-hrtimer.c:81-82, arm64/kernel/time.c:62 |
| S27 | DER | Consequence (corrects s3 stage 1d): with the hrtimer broadcast, the CPU that owns it gets -EBUSY in tick_broadcast_enter and cpuidle falls back to the deepest non-TIMER_STOP state = WFI. All six MTK states are local-timer-stop. And today's s2idle on flat cpuidle-psci has no ->enter_s2idle (only the OSI variant sets one), so s2idle takes the normal idle path with timekeeping running and needs the broadcast too. So at least one CPU always stays in WFI, its cluster and MCUSYS never power down and TF-A never runs SPM, even with state4 enabled; state4 `usage` would still grow on 7 CPUs (misleading proof) | K tick-broadcast.c:783-801; cpuidle.c:224-239; cpuidle-psci.c:253-269; cpuidle.c find_deepest_state/cpuidle_enter_s2idle; sched/idle.c:213-230 |
| S28 | OBS | Proof-of-SPM readout exists in plain MMIO (the vendor logger reads it after each wake): SPM base 0x10006000 + 0x634 SPM_BK_WAKE_EVENT (r12 wake reason: bit0 PCM timer, 2 KP, 6 EINT, 16 SYS_TIMER, 22 SYS_CIRQ), +0x640 SPM_BK_PCM_TIMER (sleep length, 32 kHz ticks), +0x638 SPM_BK_VTCXO_DUR (26 MHz-off time), +0x17c VTCXO_EVENT_COUNT_STA (low 16 = 26M-off count), +0x110 PCM_REG13, +0x160 SUBSYS_IDLE_STA, +0x114 SRC_REQ_STA_0, +0x84c PCM_WDT_LATCH_SPARE_0 (debug flag). These only change when SPM ran a sleep | V mt6885_logger.c:172, 223-320; mt6885_spm_reg.h:22-474; mt6885_pcm_def.h:80-111 |
| S29 | EXT | Upstream precedent: mt8192.dtsi uses cpuidle-psci flat states with the same MTK encoding (0x00010001 cpu, 0x01010002 cluster/mcusys) plus the SYST systimer as broadcast; mt8192 TF-A is the open-source branch of the same MTK lp framework (mt_cpu_pm / mt_spm / rc constraints) with SPM and MCUPM firmware loaded by the boot firmware, and those Chromebooks suspend with no kernel SPM driver | K mt8192.dtsi:709-715 and idle-states; INF for the Chromebook suspend mode |
| S30 | UNK | (a) MCUPM TASK_STA/PWR_CTRL_EN values under mainline and whether mcusys-off needs the S23 handshake (risk: hang at entry/resume, or just CPU buck/PLL left on). (b) SPM suspend with the modem never booted (TF-A string "[SPM] error: md_sleep = %d"). (c) TF-A rc constraint defaults without the DOE SMCs. (d) Whether TOPRGU counts during SPM suspend (S17). (e) CPU hotplug (PSCI CPU_OFF/ON) never run on this TF-A under mainline: prerequisite for PSCI SYSTEM_SUSPEND | S22-S24; tee_a.img strings |

Wake sources (unchanged from S11, confirmed against stock): power key and RTC alarm are MT6359 IRQs muxed onto EINT
GPIO222 -> EINT controller -> SPM EINT event (stock "wake up by R12_EINT_EVENT_B"); mt6358-irq arms the EINT as wake.
Volume keys (mtk-kpd, GIC 106 edge) are a stock irq-remain entry (KP wake src 0x4): without the S22 irq-remain push an
edge arriving while MCUSYS is off may be lost; not a wake source for us anyway. RTC = `rtcwake`.

Devices for an SPM sleep: UFS unloaded (13u/18u modules stay out). GPU (panfrost PM ops, no MFG domain, rail stays on,
G39), display (mediatek-drm PM ops; display MTCMOS never powered down by us), Wi-Fi/BT (conninfra wakelocks were chopin's
main abort source: `rfkill block all` and unload the modules, or test in busybox where they are not loaded), USB gadget
(mtu3 ip_awake_during_suspend keeps the USB IP and its SPM resource request on: test with the cable unplugged and, for
the best case, the UDC unbound), audio card (snd_soc_pm_ops), fan, touch, gamepad (s2). Anything left on only makes SPM
pick a shallower mode (SRC_REQ_STA / SUBSYS_IDLE_STA show who); it should not prevent the wake.

### 8.2 Kernel branch rp4pro-sleep21 (on rp4pro-boot19 e676afe66, worktree /Volumes/rp4build/wt-sleep21, local only)

| commit | what | effect at boot |
|---|---|---|
| b22e24710 | cpuidle-psci: a flat state with the local DT property `linux,s2idle-state` gets `psci_enter_idle_state` as ->enter_s2idle | none (no property upstream) |
| f99623451 | dts rp4pro: the six stock states carry `linux,s2idle-state` | none: states still default-off |
| 6cea479fd | mtk_wdt: `mtk_wdt.sleep_guard` (bool, 0644, default 0): reload and keep a running watchdog running across sleep, so a hang in SPM resets after 31 s and keeps pstore | none unless set |
| 759a74acb | dts rp4pro: systimer@10017000 gets the SYST compatibles + a 13 MHz fixed clock = broadcast clockevent as stock | registers "mtk-clkevt" as broadcast; only programmed while a CPU sits in a TIMER_STOP state (all disabled). Separate so it can be dropped |

Copies: kernel/sleep21/0001-0004 + build.sh. Check build: see 8.6.

With 0001+0002, s2idle with state4 enabled freezes the tick (tick_freeze, timekeeping suspended), every CPU reaches
CPU_SUSPEND 0x1010100 regardless of the broadcast device, and only real wake IRQs end the sleep. 0004 is only needed for
deep states at RUNTIME (mcusysoff while awake), not for system s2idle.

### 8.3 Ranked plan (each step one boot session, owner present, USB cable unplugged for the sleep itself)

0. Read-only on image 18/19 (no new kernel, no writes):
   `cat /sys/power/mem_sleep /sys/power/state; ls /sys/devices/system/cpu/cpu0/cpuidle/` (expect `[s2idle] deep`:
   "deep" listed proves S3; state0-4 present, state1-4 disabled; note cpu0-3 and cpu4-7 orders are the same);
   MCUPM mbox3: `for a in 0x1031fec0 0x1031fed0 0x1031fed8 0x1031fedc 0x1031fee0; do busybox devmem $a 32; done`
   (S24: AP_READY, PWR_CTRL_EN, BUCK, ARMPLL, TASK_STA; TASK_STA 1 = MCUPM waits for the AP config, 2/3 = ready);
   SPM baseline: `for o in 0x634 0x640 0x638 0x17c 0x110 0x160 0x114 0x84c; do printf "%s " $o; busybox devmem $((0x10006000+o)) 32; done`.
1. Runtime cpuoff/clusteroff (state1/2), image 19, uptime > 60 s (vendor waits 60 s, S23): enable on all CPUs, idle and
   under load for minutes, check `usage` grows. Hrtimer broadcast still keeps one CPU in WFI: expected. This alone is a
   runtime idle-power win and exercises the TF-A CPU/cluster path. Stop on hang (watchdog + panic image).
2. FIRST DEEP EXPERIMENT (sleep21 image, busybox, minimal risk): s2idle into SPM, RTC wake, watchdog armed.
   ```
   echo N > /sys/module/printk/parameters/console_suspend     # pstore console keeps logging in sleep
   echo 1 > /sys/module/mtk_wdt/parameters/sleep_guard        # hang -> reset in <= 31 s, log kept
   echo 1 > /sys/power/pm_print_times
   (SPM baseline as step 0)
   for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle; do echo 0 > $c/state4/disable; done   # s2idle only
   rtcwake -m freeze -s 20; dmesg | tail -60
   (SPM regs again; cat /sys/devices/system/cpu/cpu*/cpuidle/state4/s2idle/usage)
   ```
   PASS = back after ~20 s, `state4/s2idle/usage` = 1 on all 8 CPUs (proves ->enter_s2idle), and SPM_BK_PCM_TIMER /
   BK_WAKE_EVENT changed (BK_WAKE_EVENT bit 6 EINT for the RTC alarm via the PMIC) = SPM ran. BK_VTCXO_DUR > 0 = 26 MHz
   was off (real deep sleep). If the regs did not change: TF-A took a shallower path; read SRC_REQ_STA / SUBSYS_IDLE_STA.
   Then repeat with power-key wake (`echo mem > /sys/power/state`, sleep_guard 1 still: press within 25 s).
3. Same with state1-3 also enabled (deepest wins), then 10x loop with RTC 20 s, then Debian + display + Wi-Fi off.
4. If step 2 hangs or never wakes: read pstore + expdb (TF-A prints SPM regs after a reset, expdb-after.txt:70447-70508),
   then add the MCUPM handshake (S23; small driver or mcupm cpufreq extension, owner go: it makes MCUPM switch CPU bucks
   and ARMPLL off in mcusys-off) and, if wakes are lost, the irq-remain/DOE SMCs (S22).
5. Runtime mcusysoff (state3) with 0004 (systimer broadcast): `cat /sys/devices/system/clockevents/broadcast/current_device`
   = mtk-clkevt; enable state3 after 60 s uptime. Gives screen-on idle savings.
6. PSCI SYSTEM_SUSPEND (`deep`) only if 2-4 fail and step "hotplug" passes first (`echo 0 > cpuN/online` for 1-7, back
   to 1). Same SPM firmware behind it (S3, id 0x101), but untested by MediaTek on this product and adds hotplug.
7. Rootfs: rp4-powerkey suspend mode (s6) + a oneshot that enables the validated states after 60 s uptime.

### 8.4 s2idle power without SPM (if 2-4 stall)

- Runtime: cpuoff/clusteroff (step 1), then mcusysoff with the systimer (step 5). CPU DVFS stays off (cpufreq mode 0,
  13b refused): CPUs run at the bootloader OPP, so idle states are the only CPU lever until cpufreq20 lands.
- s2idle as today (WFI) + 0001/0002 with only state1/2 enabled: all CPUs power off with the tick frozen, no timer
  wakeups; clusters can go off (TF-A cluster level 1), MCUSYS stays on. Low risk, measurable with the S15 coulomb counter.
- Devices: display off through DRM (`swaymsg output * power off`, backlight 0); GPU runtime-suspends L2/cores after 50 ms
  (rail and MFG MTCMOS stay on, G39); Wi-Fi `rfkill block all` + modules out; unbind the UDC when unplugged; touch
  reset/VTP off and gamepad MCU sleep (s3 stage 3); fan stops through pwm-fan PM.

### 8.5 Risks and recovery

- Hang inside TF-A/SPM with the watchdog stopped (default) = dead until PMIC long-press (cold reset, DRAM and pstore lost;
  chopin's "sleeps dead"). Hence `mtk_wdt.sleep_guard=1` for every SPM test: TOPRGU resets after <= 31 s, warm, pstore at
  0x200000000 survives (M1), console-ramoops has the log up to the freeze if console_suspend = N. UNK S30(d): if SPM
  pauses TOPRGU in suspend, the guard cannot fire; fall back to long-press and expdb (kedump keeps SYS_PSTORE_RAW only
  for the old 0x48090000 window, so the TF-A/LK expdb log is the evidence then).
- With the guard on, any sleep longer than 31 s resets: guard only with `rtcwake -s 20` and quick power-key tests.
- No wake (SPM wake mask): RTC alarm and power key are both EINT; if neither wakes, long-press, then S22 irq-remain/DOE.
- Resume garbage on the panel (chopin AMOLED; ours LCD): `swaymsg output '*' power off; ... on`.
- 0004 changes the broadcast device at every boot: if timers misbehave (stalls only while a TIMER_STOP state is used),
  drop it; 0001-0003 alone suffice for system s2idle.
- Enabling states before MCUPM is up / uptime < 60 s: avoid (vendor blocks it, S23).

### 8.6 Check build
PASSED 2026-12-03: kernel/sleep21/build.sh in the Debian VM, obj /Volumes/rp4build/out-sleep21/obj, image 19 config
(rp4pro_defconfig + rp4pro_drm_gpu_audio + rp4pro_wifi, INITRAMFS_SOURCE empty), Image + modules + drm-gpu-audio dtb,
rel 7.3.4-rp4pro-g759a74acbd2b. W=1 on cpuidle-psci.o and mtk_wdt.o: 0 warnings. Built dtb: 6x linux,s2idle-state,
6x linux,cpuidle-default-off, sys_timer@10017000 with the SYST compatibles and the 13 MHz rp4-clk13m (unique phandle);
dtc warnings identical to image 19 (55 duplicate unit-address, pre-existing audio interrupt-cells). Not packed into a
boot image (integrator: rebuild with build19.sh-style initramfs, marker, then test 8.3 step 0-2). Not flashed.

## 9. Run 23z: first SPM s2idle never woke (2026-12-04)

Offline analysis (deep-sleep agent 2): no device access, nothing flashed or pushed. Inputs: captures/run23z/*,
/Volumes/rp4build/expdb-23z-sleep1.{bin,txt} (X below, line numbers of the .txt; not in git), firstboot1/expdb-after.txt
(F), dumps/fw167-adb/{tee_a.img, lk_a.img, sda.img} disassembled with r2 (BL31 = tee_a.img + 0x440 at 0x48c01000;
preloader = sda.img, Thumb, addresses = file offsets; LK = lk_a.img, file offsets), kernel tree wt-boot23z, vendor 4.19
mtk_lp_plat_apmcu_mbox.{c,h} (TALIH, read over the web, not copied). Times are PMIC RTC time of day.

### 9.1 Findings (proposed FINDINGS IDs Z1-Z12)

| ID | Tag | Finding | Source |
|---|---|---|---|
| Z1 | OBS | The kernel printed nothing after the last noirq callback and never printed a resume line. Two independent copies agree: pstore console (bit errors) and the LK log-store copy of the kernel log in expdb (DRAM 0x7ffbf000, clean text), both end at `mt6893-pinctrl 10005000.pinctrl: PM: mtk_paris_pinctrl_suspend returned 0 after 1 usecs`. Silence is expected there even on success (no printk between dpm_suspend_noirq and the wake unless pm_debug_messages) | run23z/07; X:25141-25256 |
| Z2 | OBS | The boot that followed (LK clock 19:40:37) was started by the PMIC, not by a SoC reset: MT6359 POFFSTS 0x40, PONSTS 0x5 (PWRKEY + CHRIN), TOP_RST_STATUS 0x49, STRUP_CON4 0x6; preloader: "[pmic_check_rst] Long press shutdown", "just_rst = 1", "[pwrkey_dbg_status] powerkey:1 count=896(ms)", "[PLFM] pmic: long power key press reboot!", boot reason 31; TOPRGU STA 0x0, MODE 0x4D, NONRST_REG2 0x20000000 (power-on values). The preloader prints "Long press shutdown" only for POFFSTS bit 6 (disassembly 0x389bc); an AP watchdog reset is bit 10 (0x400), and in every such boot of F the RGU STA is kept (0x40000000 / 0xE0000000) | X:29171-29185, 29311-29359, 29669-29670; sda.img 0x38930-0x38a42; F:100465-127522 |
| Z3 | DER | Reset source of the "self-reboot" = MT6359 power-key long-press shutdown (cold power cycle of all rails). Not TOPRGU, not the SPM watchdog, not thermal, not UVLO/OC/PG (those POFFSTS bits are 0). The PMIC saw PWRKEY low for the long-press time (TOP_RST_MISC 0x204: PWRKEY_RST_EN, TD field 0; 8 s per the MT6358/9 register layout, EXT not verified) and still low 0.9 s into the preloader. This CONFLICTS with "the owner did not press anything": either the key was held about 9 s or longer, or something else pulled the PWRKEY line (no such path is known). To be confirmed with the owner | Z2; LOG 2026-12-04 ("whether by itself or after a key press to be confirmed") |
| Z4 | OBS | The vendor TF-A stops TOPRGU itself when it hands the SoC to the SPM: the SPM enter function (BL31 0x48c21f58, ext flag bit 1) calls 0x48c21090 (PCM_WDT_VAL = PCM_TIMER_VAL + 0xF0000 = +30 s, SPM watchdog on) and 0x48c057e4, which sets NONRST_REG2 bit 14 (0x10007024 \|= 0x4000) if WDT_MODE bit 0 was set, writes WDT_MODE with bit 0 cleared and restarts the counter; the SPM leave function (0x48c22068) calls 0x48c05868, which re-enables WDT_MODE bit 0 if bit 14 was set. Answers S17 / S30(d): `mtk_wdt.sleep_guard` cannot fire once TF-A is in the SPM path (state 4, and state 3 when it runs an SPM idle constraint). NONRST_REG2 bit 14 still set after a warm reset = TF-A entered SPM and never left | tee_a.img BL31 0x48c057e4-0x48c058e0, 0x48c21090-0x48c21130, 0x48c22018-0x48c22024, 0x48c220cc-0x48c220d8 |
| Z5 | DER | One more preloader start happened between the test boot and the recorded boot, and it never reached LK. Boot-phase byte (PMIC reg 0xA0E bits 15:8 = last<<4 \| now; the preloader moves now to last and writes now = 1 at 0x2a7d0, LK writes 2 early and 3 just before the kernel jump at lk 0x5153a / 0x29fc4, our kernel writes none) read 0x31 in the recorded boot: previous boot ended in phase 1, the one before in phase 3 (= the test boot). After an ordinary reboot the same line reads 0x32. The byte survives a long-press shutdown (F: 0x44 after a long press out of Android). That preloader left no log and did not overwrite the DRAM log buffer | X:29311-29312, 38971-38972; F:123963, 124535; sda.img 0x2a7d0-0x2a890; lk_a.img 0x512e0, 0x5153a, 0x29fc4 |
| Z6 | UNK | What started the hidden preloader (Z5): (a) the first cycle of one key hold of 17 s or more (two long-press cycles, as F:123824 + 124396), (b) the TOPRGU guard reset at +31 s whose preloader then died, (c) a failed SPM wake or another reset. TOP_RST_STATUS 0x49 matches the FIRST cycle of the double long press in F (0x49 then 0x48), which speaks weakly against (a). (b) requires that TF-A had NOT reached the SPM enter function (Z4) | Z2, Z4, Z5; F:123986, 124558 |
| Z7 | OBS | The vendor TF-A does not do the MCUPM handshake. BL31 touches only BUCK_MODE 0x1031fed8 and ARMPLL_MODE 0x1031fedc (set/get) and PWR_CTRL_EN 0x1031fed0 (get), all through the SMC CPU_PM_CTRL handler (0x48c1ef84-0x48c1f028, 0x48c1f440-0x48c1f4a4); it never writes AP_READY or PWR_CTRL_EN and never reads TASK_STA (the open mt8192 TF-A does all of it itself). The vendor kernel does it once at boot: wait TASK_STA == 1, ARMPLL_MODE = 2, BUCK_MODE = 2, PWR_CTRL_EN = MCUSYS 1 \| BUCK 2 \| ARMPLL 4 (CM 8 only with CM_MGR), then AP_READY = 1 in SSPM mbox3 slot 17 and MCUPM mbox3 slot 0; "ready" = TASK_STA 2 or 3. Confirms S23 from the firmware side. In the suspend path TF-A also writes 0x4D50444E to MCUPM 0x1031ff88 (BL31 0x48c227c4) | BL31 constant scan for 0x1031fxxx; V mtk_lp_plat_apmcu_mbox.c/.h (EXT) |
| Z8 | DER | Run 23z made the FIRST PSCI power-down call ever issued by a mainline kernel on this handheld (state1-3 usage 0 at step 0, 8.3 step 1 skipped), on all 8 CPUs at once, with the deepest id, with MCUPM still waiting for the AP (mbox3 0/0/0/0/1). The vendor kernel blocks every CPU-off state until the handshake is done and uptime > 60 s (S23). Leading suspect for the dead sleep (INF): MCUSYS / SPM entry or wake without a configured MCUPM; not shown by any log | run23z/02-step0.txt; Z7 |
| Z9 | OBS | Nothing in the dumps says whether the CPUs reached TF-A or whether the SPM slept. The previous-boot TF-A log (kedump SYS_ATF_LAST, DRAM 0xbfe14000, clean) ends at "psci: core 7:0 ON" (15.84 s): no line from the sleep, no "SPM ABORT", no "[SPM] error: md_sleep", no wake reason. Not evidence either way: the "psci: core/cluster SUSPEND" strings exist, but the print function (0x48c0c7b0) is called from the ON paths only. SYSRAM (ram console, MCDI/SPM data) lost power; the SPM registers after the reboot and the LK "SPM regs" latch dump (0x828/0x82c = 0xf8040000/0x40000002, stock's normal debug_flag) describe the new boot | kedump entries of X (offset 0xe3e1f); BL31 0x48c0c7b0 callers; X:40-110; device-snapshot/dmesg.txt:26104 |
| Z10 | OBS | The pstore bit errors are not a sign of lost DRAM refresh in sleep. Every reboot today runs LK's exception flow and ends in "kedump:full pmic reset!" because the stale kedump header in expdb is restored on each boot ("kedump: found content in expdb", "ram_console_should_restore", then "RAM_CONSOLE detect abnormal boot exp_type:0x6"; W29-W33 still armed, now re-armed by this event with wdt_status 0x10). A full PMIC reset drops DRAM power briefly; the long press here did the same. The kernel text of the same boot in rank 0 (log store) came through clean. Cleaning the expdb header (W33 procedure) gives real warm resets again | X:32130-32148, 22748-22757, 26306-26315, 30477, 34339, 40149 |
| Z11 | OBS | RTC and host clock agree, so the RTC did not stop in the sleep: capture file birth times give host - RTC = -1:04:50 at the test boot and the same +-2 s at the next boot (01-boot.txt 18:32:45 at uptime 12.40; 04-after-reboot.txt 18:36:20 at uptime 14.13; since_epoch at 57.85 s). The handheld was back on USB about 85 s after suspend entry, not "2 to 4 minutes" | run23z file birth times; X:26290, 30621, 32123; run23z/06 |
| Z12 | OBS | Corrections to section 8: (1) dt_idle_states.c:38 already installs ->enter as ->enter_s2idle for every DT idle state, so S27's second half is wrong and commit 494766cab changed nothing (harmless); (2) 8.5 "TOPRGU resets after <= 31 s" does not hold for the SPM path (Z4); (3) the run deviated from 8.3: step 1 was skipped and the USB cable stayed in | K drivers/cpuidle/dt_idle_states.c:33-38 |

### 9.2 Timeline (DER; kernel t0 of the test boot = 19:37:22.7 +-0.5 from the LK clock print and the TF-A timestamps)

| RTC time | uptime | event | tag |
|---|---|---|---|
| 19:37:14 | - | LK of the test boot (boot reason 31: started by the owner's power hold after the flash) | OBS X:26290-26298 |
| 19:39:40 | 137.26 | "PM: suspend entry (s2idle)"; wakealarm +20 s set just before | OBS |
| 19:39:43 | 140.60-140.82 | guard reload; last noirq line; then all 8 CPUs head for PSCI CPU_SUSPEND 0x1010100 | OBS / DER |
| 19:39:59-19:40:00 | ~157 | RTC alarm due: no wake | OBS (no resume line) |
| 19:40:14 | 171.6 | guard expiry: no boot record with a watchdog status exists; see Z4-Z6 | OBS / UNK |
| 19:39:44-19:40:29 | | a preloader starts and dies before LK (Z5), time unknown | DER |
| 19:40:30 +-1 | | PMIC long-press shutdown and power-on, key still down 0.9 s (47 s after the last console line, 30 s after the alarm, 16 s after guard expiry). Key low since about 19:40:21 for one 8 s cycle, since about 19:40:13 for two | OBS Z2 / DER |
| 19:40:37 | | LK: abnormal boot (wdt_status 0x10 = the preloader's mark for boot reason 31, INF), kedump, "full pmic reset" | OBS X:30472-30477 |
| 19:40:47 | | LK of the normal boot; kernel t0 19:40:54; console on USB about 19:41:02 | OBS X:32123; run23z/06 |

### 9.3 What is and is not established

- Established: clean device suspend; no kernel activity after noirq; no RTC wake; no watchdog-status boot; final recovery by a
  PMIC power-key long-press cycle about 47 s after the freeze; a hidden preloader start before it; TF-A disables TOPRGU on
  SPM entry; the MCUPM handshake is the kernel's job and was never done.
- Not established (UNK): whether the CPUs reached TF-A; whether TF-A reached the SPM; whether the SPM slept; why the RTC
  alarm (PMIC IRQ -> EINT GPIO222) did not wake; what started the hidden preloader; whether anybody held the key.
  Thermal, PMIC UVLO/OC and TOPRGU are excluded as the source of the FINAL reset only.

### 9.4 Decision

Go back to the skipped low-risk steps before touching state 4 again, and do the MCUPM handshake before any state that powers
MCUSYS down. Kernel: no functional change is justified yet. Two default-off test aids are justified because the run left no
information after noirq and the only watchdog is switched off by firmware (image 23z2, 9.6).

### 9.5 Next experiments (ranked; busybox stage, `touch /tmp/hold`, uptime > 60 s, scripts from tools/stress/ in /tmp)

Before the run (owner go, device write): clean the expdb kedump header (W33: tools/expdb-kedump.py --clean, mtk w expdb) so
that reboots are warm and pstore is not damaged (Z10). Log the host wall-clock time of every command. If the handheld goes
dead: hands off for 60 s, note the time, then hold power; say whether a key was touched.

| # | image | command | pass | what a failure means |
|---|---|---|---|---|
| 0 | 23z or 23z2 | `sh /tmp/zmcupm.sh` (read only) | AP_READY 0, PWR_CTRL_EN 0, TASK_STA 1 as in step 0 | other values: MCUPM state differs from run 23z, note them |
| R1a | same | `sh /tmp/zidle.sh 1 7 20` (cpuoff on cpu7 only, runtime) | cpu7 usage and time grow, rejected 0, "5x200ms" about 1.0 s | rejected grows, usage 0: TF-A refuses CPU_SUSPEND (validate hook) -> step M. Hang, reset by TOPRGU within 31 s (warm, pstore marks "zidle: alive"): core power-down needs MCUPM -> step M. Sleeps too long: SYST broadcast not firing -> drop commit 0faa334b0 |
| R1b | same | `sh /tmp/zidle.sh 1 "1 2 3 4 5 6 7" 30`, then `sh /tmp/zidle.sh 1 "0 1 2 3 4 5 6 7" 60` | as R1a on every CPU; syst irq count grows; mbox3 before/after printed | as R1a. mbox3 changed by itself: TF-A or MCUPM reacts to CPU-off, record it |
| R2 | same | `sh /tmp/zidle.sh 2 "4 5 6 7" 30`, then `sh /tmp/zidle.sh 2 "0 1 2 3 4 5 6 7" 60` (clusteroff) | as R1 | cluster level broken without the handshake -> step M, repeat |
| S1 | same | `sh /tmp/ztest.sh 20 1 0; cat /tmp/z-last.txt` (s2idle, cpuoff only, RTC 20 s, guard on; no SPM, cable may stay) | "freeze rc=0", rtc elapsed about 20, s1 usage +1 on 8 CPUs | no wake but reset after 31 s (guard works here): GIC wake of a powered-off core fails; pstore has the log |
| S2 | same | `sh /tmp/ztest.sh 20 "1 2" 0; cat /tmp/z-last.txt` (clusteroff as deepest) | as S1 with s2 usage | cluster-off wake path |
| M | same, owner go | `sh /tmp/zmcupm.sh apply` (vendor handshake by devmem; lets MCUPM switch CPU bucks and ARM PLLs off in MCUSYS-off) | TASK_STA becomes 2 or 3 within 3 s | stays 1: MCUPM also wants the SSPM AP_READY (`apply-sspm`, bus-fault risk) or more; stop and report. Then repeat R1b/R2 for 30 s each |
| R3 | 23z2 preferred, after M | `sh /tmp/zidle.sh 3 "0 1 2 3 4 5 6 7" 30` (runtime mcusysoff = TF-A SPM idle path, stock's "MCUSYSOFF") | usage grows; then SPM `0x634` = 0x00010000 (SYS_TIMER) and `0x640` > 0 in `sh /tmp/ztest.sh`'s "spm before" line or by devmem; rgu NONRST2 bit 14 clear | dead: no TOPRGU here (Z4); the SPM watchdog (timer + 30 s) may reset it, else power key. After a WARM reset read `busybox devmem 0x10007024 32`: bit 14 set = TF-A was inside the SPM path |
| S3 | 23z2, after M, cable out in the delay | `ZSYST=15000 sh /tmp/ztest.sh 20 3 10; cat /tmp/z-last.txt` | back after 15 s with "system timer wake alarm fired" and SPM 0x634 bit 16, or after 20 s by the RTC (bit 6 EINT) | back at 20 s only: SYST is no wake event in this state, EINT is. Dead: next boot's pstore shows "s2idle: cpuN -> state3" per CPU and any "<- ... ret" (ret -1 = firmware refused; missing "->" lines = that CPU never called) |
| S4 | 23z2, after S3 passes | `ZSYST=15000 ZTRACE=64 sh /tmp/ztest.sh 20 4 10; cat /tmp/z-last.txt` (the failed experiment again) | as S3; SPM 0x638 (26M-off time) > 0 = real deep sleep | wake by SYST but not by RTC: EINT wake path (S22 irq-remain, EINT wake config). No wake at all with S3 passing: suspend-only part (0x1010100: PCM timer off, md_sleep, MCUPM 0x1031ff88 hand-off) -> S22 SMCs, a kernel change |

R1-S2 need no new kernel and can run on the flashed 23z now. On 23z the `ZSYST`/`ZTRACE` variables are ignored (the script
says so). Guard rule: `ZGUARD=1` (default) only protects states 1-2 and resets any sleep longer than 31 s; for S3/S4 the
only automatic way back is the SYST alarm or the RTC.

Data every run must bring back: /tmp/zi-last.txt or /tmp/z-last.txt, the pstore summary of the next boot if it died,
`busybox devmem 0x10007024 32` right after any warm reset, host wall-clock times, and the owner's word on the key.

### 9.6 Image 23z2 (built + checked 2026-12-04, NOT flashed, nothing pushed)

Branch rp4pro-boot23z2 (LOCAL ONLY) = rp4pro-boot23z + 3 commits, checked out in the SAME worktree /Volumes/rp4build/wt-boot23z;
obj-23z rebuilt in place (incremental; it no longer matches 23z, whose image and tarball are untouched). Series
kernel/rp4pro-boot/patches-run23/23z2/0001-0003.

| commit | what | default |
|---|---|---|
| 53f34cd98 | cpuidle-psci: `cpuidle_psci.s2idle_trace=N` = budget of N s2idle entries that log "s2idle: cpuN -> stateI 0x..." before the PSCI call and "s2idle: cpuN <- stateI ret R" after it (states marked linux,s2idle-state) | 0: same path as before |
| 1c6d5af52 | timer-mediatek: `timer_mediatek.s2idle_wake_ms=N` arms the SoC system timer for N ms when timekeeping is suspended (last CPU into s2idle) and ends the sleep with pm_system_wakeup() when that interrupt is pending at timekeeping resume ("system timer wake alarm fired"). Independent of PMIC and EINT; max about 330 s | 0: hooks do nothing |
| 65266e09c | rp4pro_23z2.config: marker firstboot23z2, otherwise rp4pro_23z.config | - |

Both parameters are runtime writable in /sys/module/{cpuidle_psci,timer_mediatek}/parameters and are not on the cmdline, so the
image boots like 23z. Limits: the alarm arms only when ALL online CPUs reach s2idle (timekeeping suspend), and every wake by
another interrupt restarts the full N ms; whether SYS_TIMER wakes the SPM suspend state (stock shows it for MCUSYS-off idle)
is what S3/S4 test. No watchdog change: nothing the kernel programs into TOPRGU survives TF-A's SPM entry (Z4).

Build: `orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/run23z2.sh'` = build23z2.sh 23z2 (copy of build23.sh + the 23z2
variant: K=wt-boot23z, O=obj-23z), pack16.sh 23z2 obj-23z initramfs-tiny.cpio, check23z2.sh 23z2 (copy of check23x.sh + the
23z2 variant). 0 compiler warnings in the rebuilt files.
- /Volumes/rp4build/out-rp4pro/boot-rp4pro-23z2.img sha256 c918de660edb9a1c2fc6bf23c0cdc999baf82364135663507b1c02adbf70dba8
  (18092032 B, release 7.3.4-rp4pro-g65266e09c5cc); kernel 0x110c209 + ramdisk 0x5a = 17875555 B = 17.047 MiB
  (8338845 B under 25 MiB, 9387421 B under the 26 MiB LK limit).
- Tarball mods/rp4pro-mods-7.3.4-rp4pro-g65266e09c5cc.tar.gz (4059475 B) sha256
  69606b3693385cf32e84d7b2443e903e5a38a3cf11c726fd716f0c70c1f5f709, also in /Volumes/rp4build/rootfs/v11/ with its .sha256
  (vendor firmware inside: never in git).
- Check PASS (out-rp4pro/check23z2.log): all check23x.sh 23z checks (header vs fw167 boot_a, dtb section identical, FLG 0,
  tiny ramdisk, size rule, minimal cpio with VARIANT=23z2, cmdline, tarball sha256 / vermagic / depmod -e, firmware sums,
  DT idle states + SYST timer, sleep_guard param) plus: release = HEAD 65266e09c5cc, branch = 23z + 3 commits touching only
  cpuidle-psci.c, timer-mediatek.c and rp4pro_23z2.config, both parameters built in and absent from the cmdline, .config =
  23z's except CONFIG_CMDLINE and CONFIG_INITRAMFS_SOURCE.
- Not tested on hardware. Fallback 23z (d53189b6) or 23.

Scripts (tools/stress/): ztest.sh v2 (same arguments; ZGUARD, ZRTC, ZSYST, ZTRACE, ZPT; logs RGU, mbox3, SPM latches, per-state
s2idle usage/rejected), zidle.sh (runtime test of one idle state on chosen CPUs), zmcupm.sh (mailbox dump; `apply` = handshake).
