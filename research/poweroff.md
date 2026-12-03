# Power-off that stays off (MT6359 PWRHOLD)

Written 2026-12-03 by the poweroff agent. No device commands were run for this doc. Kernel branch
`rp4pro-poweroff` (worktree /Volumes/rp4build/wt-poweroff) on rp4pro-boot14 8fcddddac; patches in
kernel/poweroff/; check build in /Volumes/rp4build/out-poweroff.

Sources: K = stock kernel (vmlinux-to-elf of dumps/fw167/boot_a.bin, base 0xffffff8008080000, as
panel-nt36672a.md); A = ATF BL31 in dumps/fw167-adb/tee_a.img (code at file offset 0x440, load address
0x48c01000, found by string/pointer scoring); LK = dumps/fw167-adb/lk_a.img; X = LK/preloader logs in
dumps/fw167-adb/expdb.img (`strings -a`, line numbers of that output).

Tags: OBS = seen in code, dump or log; DER = follows from OBS; INF = likely, not shown; UNK = open.

## 1. Findings

| # | tag | finding | source |
|---|---|---|---|
| P1 | OBS | Stock pm_power_off is set in two places only: mt6358_probe stores mt6358_power_off unconditionally; mt6358_misc_probe stores mt_power_off only if its node has `apply-lpsd-solution`. PSCI's psci_sys_poweroff is set earlier (init) and overridden | K: all stores to pm_power_off (0xffffff8009aa30f0) at ..a5c914 and ..a5e700; property string "apply-lpsd-solution" ..94c195b |
| P2 | OBS | Stock DT mt6359_misc (compatible mediatek,mt6359p-misc, base 0x580) has NO apply-lpsd-solution | device-snapshot/live.dts:840-843 |
| P3 | DER | So stock powers off with mt6358_power_off: printk, then `regmap_update_bits(pmic_regmap, 0xa08, 0x1, 0)` = clear RG_PWRHOLD (PPCCTL0 bit 0) through pwrap, return. No RTC/BBPU write, no charger check, no loop | K mt6358_power_off ..a5ca3c-..a5ca88; P1, P2 |
| P4 | OBS | (not used on RP4) mt_power_off = RTC "lpsd" path: RTC base 0x580 (BBPU at 0x588): optional lpsd bit, BBPU=0x4303 (KEY+bits 1,0), AL_MASK=0x10, wait BBPU bit1 clear (500 ms), BBPU |= KEY+RELOAD, WRTGR=1 each time; then TOP_TMA_KEY 0x3a8=0x9ca7, 0xa56 bit 8=0, 0x3a8=0, then the same PWRHOLD clear | K mt_power_off ..a5e010, rtc_write_trigger ..a5e394; strings "clear lpsd solution", "spar/alarm clear time out" |
| P5 | OBS | ATF implements PSCI SYSTEM_OFF: plat_psci_ops.system_off (pointer at A 0x364e8 -> 0x48c0f358) prints "MTK System Off", calls the PMIC routine ("[PMIC] power hold off"): 0xa12 bit 10 = 0 (enable_pmic_smart_reset(0)), 0xa12 bit 9 = 0 (enable_pmic_smart_reset_shutdown(0)), 0xa08 bit 0 = 0 (PWRHOLD), then wfi; panics "MTK System Off: operation not handled." if it returns | A 0xe358, 0xc4d0, 0xc448, 0xc48c (VA = offset - 0x440 + 0x48c01000) |
| P6 | OBS | Our tree: /psci "arm,psci-1.0" method smc; psci.c sets pm_power_off = psci_sys_poweroff; no other power-off handler is registered (no mt6359 one in mainline; mt6323-poweroff is MT6323 only) | mt6893.dtsi:281-284; drivers/firmware/psci/psci.c:684 |
| P7 | DER | So mainline already powers off the same way as stock (PWRHOLD clear), via ATF, plus the two smart-reset bits. A "never off at all" failure is not explained by a missing handler | P3, P5, P6 |
| P8 | OBS | Stock power-off with USB attached does NOT stay off either: the PMIC powers back on, LK logs `[upmu_is_chr_det] 1`, "[kernel_charging_boot] Kernel Power Off Charging with Charger/Usb", cmdline `androidboot.bootreason=usb`, "lk boot reason = 1", and Android runs kpoc_charger (charging screen) | X 1991-1993, 4955-4958, 5515; X kpoc_charger lines |
| P9 | OBS | The preloader logs MT6359 PONSTS (0x0c) and POFFSTS (0x0e) each boot: PONSTS 0x4 with a BR_USB (1) boot, 0x5 with a key boot, 0x0 with watchdog-bypass boots (4); POFFSTS 0x2000, 0x400, 0x40, 0x80 seen | X 2869-3206, 12059, 20534 |
| P10 | INF | PONSTS bit 2 = charger-in power-on, bit 0 = PWRKEY power-on (pairs in P9; bit names not in any source here) | P9 |
| P11 | DER | Our kernel cannot see LK's KPOC decision: CONFIG_CMDLINE_FORCE drops `androidboot.bootreason=usb`, and the embedded DTB drops LK's /chosen (only atag,devinfo is copied). With USB attached, LK boots boot_a in charger mode and mainline does a full Linux boot, which looks like "did not power off" | mainline-gap.md (embedded DTB, forced cmdline); P8 |
| P12 | OBS | rp4-powerkey runs `systemctl poweroff` at 3 s while the key is STILL held | rootfs.md section "Power key" |
| P13 | INF | If PWRKEY is still pressed when PWRHOLD drops, the PMIC treats it as a power-on press and comes straight back (key boot, PONSTS bit 0). Stock Android never powers off with the key held (menu tap) | P12; MTK PMIC power-on logic (not shown) |
| P14 | OBS | LOG 19:28 (image 3, busybox `poweroff -f`, USB to the Mac): the owner then tried key combos "from poweroff" and they booted Linux, so that power-off was at least off long enough to try combos | LOG.md:79-80 |
| P15 | UNK | Whether the owner's failing case had USB attached, used the 3-s key path (P12) or `systemctl poweroff`; whether shutdown even reached kernel_power_off (v7 RebootWatchdogSec=2min resets a hung shutdown after 2 min, watchdog-pstore W17) | owner report |
| P16 | UNK | Whether PONSTS/POFFSTS still hold the reason when the kernel reads them (the preloader may clear them); exact bit names; whether 0xa12 on MT6359 is a STRUP register (mt6357 headers put PORFLAG there) | |
| P17 | OBS | mt6315-regulator .shutdown writes TOP2_ELR7 (power-off sequence enable) on usid 7 (gpu-bringup R5). Stock LK also calls mt6360_pmic_enable_poweroff_seq. Neither is shown to restart the device | gpu-bringup.md R5; LK strings |

Ranking of causes for "does not stay off" (DER from the above): 1) USB/charger attached -> LK charger
boot -> Linux (P8, P11), which is expected hardware behaviour and stock does the same (it just shows a
charging screen instead); 2) power key still held at PWRHOLD drop (P12, P13); 3) shutdown hung and the
2-min reboot watchdog reset it (P15). A missing kernel handler is ruled out (P7).

## 2. What rp4pro-poweroff changes (kernel/poweroff/)

1. **power: reset: add MT6359 PWRHOLD power-off driver** (drivers/power/reset/mt6359-poweroff.c, Kconfig
   POWER_RESET_MT6359, rp4pro_defconfig =y). Node `mediatek,mt6359-pwrc` with
   `mediatek,pwrap-pmic = <&main_pmic>` (same lookup as the MCUPM cpufreq driver: pwrap regmap of the
   PMIC's parent). Standalone node, so chopin and the mt8192/8195 boards are untouched.
   - Probe: logs `PONSTS POFFSTS PPCCTL0 [0xa12] TOPSTATUS` (read-only) -> the next boot tells why the
     PMIC came back (P9, P10).
   - sys-off handler, SYS_OFF_PRIO_DEFAULT, registered at probe, so it runs BEFORE the legacy
     pm_power_off (PSCI SYSTEM_OFF) that do_kernel_power_off() adds at the same priority; PSCI stays the
     fallback.
   - Handler: if TOPSTATUS bit 1 says PWRKEY is pressed (same polarity as mtk-pmic-keys), wait up to 8 s
     for release (logged); then clear PPCCTL0 bit 0 exactly as stock mt6358_power_off (P3); if still alive
     after 1 s, log PPCCTL0 + key state and return so PSCI runs. The key wait is the one deviation from
     stock (P13). It does NOT touch the smart-reset bits (stock kernel does not; ATF does, P5).
2. **arm64: dts: mt6893: rp4pro: MT6359 power-off node** in the base mt6893-retroid-rp4pro.dts (reaches
   every board tree through the include).

Not done (needs an owner decision): a Linux "charger boot" mode. With P10 confirmed, the initramfs could
read the probe line (PONSTS charger bit without the key bit) and, like stock kpoc_charger, keep the screen
off and power off when USB is unplugged, or boot fully on a key press. Rootfs side: rp4-powerkey should
wait for the key release before `systemctl poweroff` (the kernel wait above covers it either way). DONE in rootfs v8 (powers off on
release, 15 s fallback; handoff-rootfs.md powerkey note). The driver is in image 16.

## 3. Check build

/Volumes/rp4build/out-poweroff/build.sh in the OrbStack VM (rp4pro_defconfig + rp4pro_drm_gpu_audio.config,
Image + drm-gpu-audio dtb, then W=1 on mt6359-poweroff.o). Result 2026-12-03: main build exit 0, W=1 on
mt6359-poweroff.o clean, embedded rp4pro-drm-gpu-audio-board.dtb has `pmic-poweroff` (mediatek,mt6359-pwrc,
mediatek,pwrap-pmic = <0x108>), System.map has the mt6359_pwrc symbols. Not boot-tested.

## 4. Test plan (owner present; ACM console; nothing here writes the PMIC except the power-off itself)

Image = 14 + these 2 commits (or any later integrated image). Before each test: `dmesg | grep mt6359-pwrc`.

1. Boot check: the line `mt6359-pwrc pmic-poweroff: PONSTS=0x.. POFFSTS=0x.. PPCCTL0=0x.. [0xa12]=0x..
   TOPSTATUS=0x..` appears. Expect PPCCTL0 bit 0 = 1 (PWRHOLD set by the preloader). Record PONSTS for
   this boot type (key boot -> expect bit 0, P10).
2. USB attached, from the ACM shell: `poweroff -f` (busybox) or `systemctl poweroff` (Debian), hands off
   the keys. Watch the ACM console for: "power key held" (must NOT appear), "clearing RG_PWRHOLD", then the
   ACM device disappearing on the Mac. Expected (P8): the device comes back within seconds (LK charger
   boot). On that boot read the probe line: PONSTS bit 2 set = charger power-on (confirms P10/P11). If
   instead "still powered 1 s after PWRHOLD clear" prints, report PPCCTL0 and whether PSCI then worked.
3. USB unplugged: needs a way to start power-off without the console: hold power 3 s (rp4-powerkey) and
   release at once when the screen comes back. Expected: stays off. Then a short power press boots; its
   probe line should show PONSTS bit 0 (key). If it came back on its own, read PONSTS on that boot:
   bit 0 = key still held (P13), bit 2 = charger (unexpected without USB).
4. Key-held case (USB unplugged): hold power and KEEP holding through the shutdown. Expected with this
   driver: device stays on until release (the 8 s wait), then off. Without the driver (image 14), the
   same test shows whether P13 is real (comes back = yes).
5. Plug USB into the switched-off device (after 3): expected per stock: LK charger boot -> Linux boots
   (P8). Probe line PONSTS bit 2.
6. Pass: test 3 stays off; tests 2/5 come back with the charger bit (expected, stock-equivalent).
   Stop: any hang during shutdown (no "clearing RG_PWRHOLD" within ~30 s) -> hold power to cut, report
   the last ACM lines; the 2-min RebootWatchdogSec of rootfs v7 also resets it.

## 5. Status

See handoff-integrator.md queue note (poweroff agent).
