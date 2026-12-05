# Retroid Pocket 4 Pro - custom Android / RE project

Findings ledger. Current state: STATUS.md. Actions: LOG.md.

## Conventions
Every finding carries an ID, a tag, and a source.
- **[OBS]** observed directly: command output, file contents. Source = the command or path.
- **[DER]** derived mechanically from observations (decoding, arithmetic).
- **[INF]** inference: plausible, not proven. Say what would confirm it.
- **[UNK]** open question.
- **[EXT]** claim from an outside source (web, README). Source = URL + date read.

When a finding changes, edit it in place and note the change in LOG.md.
Don't delete a superseded finding; mark it ~~struck~~ with the reason.

## Goal
Newer Android (14/15) via GSI with working controls. Long-term option: Linux
on MT6891-Mainline.

## Device

| ID | Tag | Finding | Source |
|---|---|---|---|
| D1 | OBS | Serial JY202403040104241; board `tb8797p1_64_k419` | `adb devices -l` |
| D2 | OBS | Firmware `RP4Pro_V1.0.0.167_20250901_143753_user`, Android 13 TP1A.220624.014, patch 2023-09-05, `user`/release-keys | `getprop ro.build.*` |
| D3 | OBS | Kernel 4.19.191, built 2025-09-01 | `uname -a` |
| D4 | OBS | A/B, slot `a`; partitions include `init_boot_a/b`, `vbmeta*`, `super` | `ls /dev/block/by-name` |
| D5 | OBS | first_api_level 33 | `getprop` |
| D6 | INF | Treble-compliant -> GSI-capable. Confirm: `getprop ro.treble.enabled`, VNDK version | follows from D5 |
| D7 | OBS | 13 vendor modules only (wifi/bt/gps/fm/fpsgo/met); rest built in | `ls /vendor/lib/modules` |
| D8 | OBS | **Bootloader unlocked** 2026-12-02: `oem lks = 0`, verifiedbootstate `orange`, flash.locked 0 | fastboot + getprop |
| D9 | OBS | Unlock confirm = Volume Up within ~3 s; Volume Down cancels but fastboot still prints OKAY | 3 attempts, see LOG |
| D10 | OBS | `init_boot_a` is all zeros (8 MB) -> unused; ramdisk lives in `boot_a` (Magisk must patch boot) | mtkclient dump, `tr -d '\000' \| wc -c` = 0 |
| D11 | OBS | BROM: "Device is unprotected" (no SLA/DAA); UFS SK hynix HN8T05DEHKX073, LU0 0x1dcb000000 | mtkclient log |
| D12 | OBS | mtkclient sessions reset after a short time (~20-180 MB read), buttons held or not | 4 sessions, logs in dumps/fw167 |
| D14 | OBS | Dumped `boot_a` = running firmware: kernel 4.19.191 built Mon Sep 1 14:31:59 HKT 2025 (matches `uname`), header v2 | dumps/fw167/boot_a.bin |
| D15 | INF | USB-C DisplayPort alt mode supported: dt has dp_tx@14800000 (not disabled), typec_mux_switch, fusb304, ptn36241g all okay. Confirm: plug into USB-C monitor on stock | stock-image/dt0.dts:5254,7822 (2024 image) |
| D13 | INF | Reset is a timer from power-on (watchdog/PMIC), not USB. Confirm: time it | D12 |

## Input / controls

| ID | Tag | Finding | Source |
|---|---|---|---|
| C1 | OBS | Input devices: mtk-kpd `0019:2454:6500` (platform/10010000.kp), mtk-tpd (virtual), ACCDET (virtual), **Xbox Wireless Controller `0003:2022:3002` (virtual)**, **Retroid Pocket Virtual Mouse `0003:2022:3001` (virtual)** | `/sys/class/input/input*` |
| C2 | OBS | `/dev/uinput` is `crw-rw-rw- system net_bt_admin`, set in vendor init | `ls -l`, `/vendor/etc/init/hw/init.mt8797.rc:544` |
| C3 | OBS | Gamepad + mouse created by com.rp.mapping (PID 1484), only /dev/uinput holder | device-snapshot/uinput_holders.txt |
| C4 | OBS | `librsinput.so` (in RsMapping.apk) contains one of: "Xbox Wireless Controller", "/dev/uinput", "/dev/ttyS", "hidraw", "Virtual Mouse". Which ones not yet checked | `grep -rla` over unzipped APKs |
| C5 | OBS | Button data source: com.rp.mapping reads /dev/rscom = ttyS1 = UART1 (apuart1 @0x11003000, irq 91, RX GPIO94/TX GPIO95), renamed at boot by /system/bin/pservice | device-snapshot/SUMMARY.md |
| C8 | INF | External MCU on UART1 sends input frames; baud/protocol UNK (controller RE agent) | C5, librsinput termios calls |
| C9 | INF | Panel node mcu-gpios = <&pio 22> controls MCU power/reset | device-snapshot/live.dts:1258 |
| C10 | OBS | MCU link: /dev/rscom 115200 8N1 raw, no flow ctl (librsinput uart_init, c_cflag 0x8b0, VMIN 7, VTIME 20) | research/controller-re.md |
| C11 | OBS | Frame: A5 D3 5A 3D, seq, cmd, len u16LE, payload, XOR(seq..payload); RX rejects len>299 | research/controller-re.md |
| C12 | OBS | cmd 0x02 input: u16BE buttons (bit15..0 B,A,Y,X,Right,Left,Down,Up,Back,Home,R3,L3,Start,Select,R1,L1) + 6x s16LE axes (L2,R2,LX,LY,RX,RY) | research/controller-re.md |
| C13 | OBS | Host->MCU cmd 0x01: 06 version (live V01.05.001.01), 05 01 <u32BE 5><u32BE 4> report config, 07 01/02 screen on/off, E9 fw upgrade. No rumble/LED | research/controller-re.md |
| C14 | OBS | Live capture 10 s: 1227 frames, all cmd 0x02 len 14 (23 B), 0 checksum errors, ~123 Hz (~8 ms, not 4). All 16 buttons decoded; axes LX/LY/RX/RY ~ -1280..+1300, L2/R2 ~ 220..1820 | research/captures/rscom-10s.bin |
| H5 | OBS | Panel: kernel "nt36672a,rt4801" name is reused; kernel and LK send the same init table (LK = fc11339_wuxga_7). Controller unknown (ID 68 52 02, FF 30/52 paging), probably not NT36672A | research/panel-nt36672a.md |
| H6 | OBS | Init: 137 two-byte writes (<=0xAF DCS, above generic), 0x11 +120 ms, 0x29 +20 ms. Off: 0x28 50 ms, 0x10 50 ms | research/panel-nt36672a.md |
| H7 | OBS | DSI: 3 lanes, RGB888, VIDEO|NO_EOT|LPM (no burst), 74927 kHz, h 750/824/827/901, v 1334/1363/1367/1384 (~60.09 Hz) | research/panel-nt36672a.md |
| H8 | OBS | Power on: GPIO22 (MCU) 1, vdd18 GPIO14 1, 20 ms, bias GPIO27+28 1, 20 ms, reset GPIO42 H20/L50/H20 ms. vdd28 GPIO13 untouched by kernel (UNK) | research/panel-nt36672a.md |
| H9 | OBS | LK framebuffer 0x7e3b0000, pitch 3072, BGRA8888 | expdb log via panel agent |
| H10 | OBS | microSD: mmc1 @0x11240000 "mediatek,mt6779-mmc", 4-bit, UHS SDR12-DDR50 (no SDR104), max 200 MHz, cd-gpios GPIO23 active-low, vmmc/vqmmc from MT6360 LDO5 (VMCH)/LDO3 (VMC) (see M10). Card present (SD128, 119 GiB, mmcblk0 p1) | device-snapshot/live.dts:8092-8114, dmesg 5.36 s |
| H11 | DER | mtk-sd mainline driver has mt6779 compat (drivers/mmc/host/mtk-sd.c:718); mt6893.dtsi has no mmc1 node -> add node + MT6359 regulators in our DTS | kernel tree grep |
| P1 | OBS | Perf modes: SystemUI tile -> persist.vendor.debug.mode; root pservice applies via echo. 0 Normal: CPU floors ~1.35 GHz, GPU floor 492 MHz. 1 Performance: CPU fixed 1725/2507/3000, GPU floor 675, dvfsrc OPP0. 2 High: CPU fixed 2000/2600/3000, GPU floor 886 (actually 836 on this MT6891-SKU unit: stock caps idx at 8, gpu-bringup.md G26), dvfsrc OPP0 | research/perf-modes.md |
| P2 | OBS | Prop unset -> pservice defaults to mode 1; snapshot shows PPM fixed 2/1/0 (Performance) | research/perf-modes.md, dmesg.txt:13554 |
| P3 | OBS | Fan tied to mode: High=SPORT, Performance=QUIET unless SMART, Normal=off | FanTile.java:56-89 |
| P4 | DER | Stock CPU DVFS = MCUPM "CPU HVFS": kernel writes OPP table to CSRAM 0x0011bc00 + IPI init over MCUPM mbox 1, then OPP index per cluster; not cpufreq-hw. Stock table FY_26G26G (efuse 0x10, level 0): B max 2600 MHz, not 3000 (live.dts tables are FY_30G26G) -> Performance/High B = 2600 | research/cpufreq-fan.md section 3 |
| P5 | INF | Fan PWM = legacy PWM block @0x11006000 channel PWM_1 (GPIO148 f1), mt8183 layout; stock levels 0..520 (QUIET 30 %, SPORT 50 %, max 80 %, SMART 30 % <65 C then T-35 %) | research/cpufreq-fan.md section 1 |
| P6 | OBS | Preloader loads and starts MCUPM every boot ("[PART] part: mcupm_a img: tinysys-mcupm", "[BLDR] MCUPM part. load & reset finished"); MCUPM-reserved 0x7f500000/1 MiB (reserved in our board tree). CSRAM DVFS table is written by the stock kernel (fs_initcall cpuhvfs_pre_module_init), not LK | dumps/fw167/expdb.bin, UP01-Kernel mtk_cpufreq_hybrid.c (EXT) |
| P7 | OBS | Board PMIC is MT6359P (live.dts "mediatek,mt6359p-regulator"): VSRAM_PROC1/2 ELR = 0x1b44/0x1b46; driver read MT6359 0x1b40/0x1b42 -> bogus vsram 0.5 V in run 12. Rails: vproc1 = MT6315 usid6 vbuck1 (L+B), vproc2 = usid7 vbuck3 (LL+CCI), vsram1/2 = MT6359P ldo_vsram_proc1/2. Fixed in kernel/cpufreq/0005 | live.dts:474/511/713/9137, mt6359p/registers.h |
| P8 | EXT | MCUPM IPI (mt6893): CH_S_PLATFORM = mbox0 pin0, CH_S_CPU_DVFS = mbox1 pin1; send slot 0, answer slot 20; shared doorbell/status regs, bit = 1<<pin; raw words. Alive query cmd 0xDEAD on platform (answer != 0). After DVFS_INIT MCUPM posts log notifications on the DVFS answer pin. Vendor limits vproc 600-1120 mV, vsram 850-1120 mV, vsram-vproc <= 250 mV | UP01-Kernel mcupm_ipi_table.h, mcupm_driver.c, mtk-mbox.c, mtk_rpmsg_mbox.c, mt6893 platform.h |
| P9 | DER | Run 21t "DVFS running but no OPP change": mcupm_fast_switch() looked the driver's ASCENDING cpufreq table up with cpufreq_table_find_index_dl() (helper for descending tables), which returns entry 0 for every target, so every schedutil request wrote OPP index 15 (slowest) and policy->cur never moved (total_trans 0, same 23.3 s sha256 run at "500" and "2000" MHz). ->target_index was right but unused with fast switching. Fix kernel/cpufreq/0010 (cpufreq_table_find_index_l); image 21v. Confirmed on hardware by run 21v (P11, P12) | research/cpufreq-fan.md s7, captures/run21t, include/linux/cpufreq.h |
| P10 | OBS | MCUPM firmware after our start sequence (run 21t CSRAM): clears each cluster on-mark (+0x1224) once it enabled the cluster; log ring +0x3d0 (6 words, time in ns, 1 ms tick; per domain cluster_en/limit/base/opp/sched/wfi index) shows it read the requested index 15, moved L 13->15, B 14->15, CCI 12->15 and stopped logging after 32 ms; +0x32c = its rails in 10 uV (vproc2, vproc1, vsram2, vsram1 = 65000 65000 75000 75000: vproc2 lowered from 1000 mV); +0x11e0 = running kHz of LL, L, B, CCI (500000 437000 659000 520000; not in the vendor header). sched_dis 1 and ppm 0x0000000f (limit 0, base 15) are the stock defaults | captures/run21t/csram.txt, UP01-Kernel mtk_cpufreq_hybrid.c/.h (EXT) |
| P11 | OBS | Run 21v (fix P9, mode=1): the firmware follows every request on all clusters (csram req == cur, fw kHz = asked): LL 500->2000 MHz (sha256 300 MiB 23.35 -> 5.76 s; firmware vproc 962.5 / vsram 1000 mV at 2.0 GHz), L 437->2600 (8.96 -> 1.51 s, 1050/1050 mV), B 659->2600 (5.92 -> 1.55 s, 1050/1050 mV); no NOT FOLLOWED, no rail above 1120 mV | captures/run21v/21v-dmesg.txt:761-792 |
| P12 | DER | schedutil works through ->fast_switch(): after `cft sched` + `cft load 8 30`, dmesg at 432.33 s shows LL asked 2000000 idx 0 (calls fast 170, target 5 unchanged), L 2600000 (fast 12), B 2600000 (fast 9), firmware at the same OPPs; then L/B asked 2507 -> 2200 MHz via fast calls (fast 13 -> 17) as the 82 C trip clamped policy->max. At 433.07 s the helper's own guard (LIMIT 80 C) read 82167 mC, set every policy to userspace at the minimum and killed the load (`killall sha256sum`); the load loop kept printing the minimum for 30 s without saying so. Not a driver fault | captures/run21v/21v-dmesg.txt:793-806, tools/acm/rp4-cpufreq-test, research/cpufreq-fan.md s8 |
| P13 | OBS | 8 busy threads with all clusters at their top OPPs (1.0-1.05 V) drive a cpu-big LVTS zone above 82 C within about a second: first monitor line at the top OPPs 432.33 s, L/B stepped down by the cpu-big alert trip (82 C, step_wise, 100 ms passive polling) from 432.59 s (2600 -> 2507 -> 2200 -> 1985 MHz), guard read 82167 mC at 433.07 s (exact load start not logged). Single-cluster benches stayed <= 60 C. An 80 C userspace guard therefore always fires before the kernel's own throttling on an all-core load | captures/run21v/21v-dmesg.txt:793-803, mt6893.dtsi cpu-big0-thermal |
| P14 | OBS | Image 23 (cd5ae8ad, schedutil default, mode=1) on hardware: LL 4 threads 2000000/2000000 kHz asked/hw; L 1 thread 2600000/2600000 (61 C); B 1 thread 2600000/2600000 (59 C); L/B back at minimum afterwards; bench 0 = 5.76 s with no setspeed; 8 threads trip the helper's 80 C guard within 1 s (cpu-big2 80.7 C). Mario Kart 64 attract demo: B at 2600 MHz in 18/27 5 s samples, hottest zone 41.5 C, fan off, 0 GPU faults. /sys/class/leds empty | captures/run23/, 2026-12-04 |
| P15 | DER | Both glitch symptoms reduce to an EVP SHA-512 call returning 0 without an error: hashlib "no reason supplied" (traceback marks sha512); ssh ed25519 verify hashes with crypto_hash_sha512() = EVP_Digest(EVP_sha512()) and ed25519.c ignores its return. OpenSSL 3.5 returns 0 silently for a provided SHA-2 digest only when context memory is wrong (ctx->digest NULL, md_len not 28/32/48/64 in SHA512_Final): a memory-content or control-flow fault, not arithmetic; no wrong digest in about 2 M bursts | openssl-3.5 sha512.c, digest.c, digestcommon.h; cpython 3.13 _hashopenssl.c; openssh V_10_0_P2 hash.c, ed25519.c (EXT); captures/run23s/12 |
| P16 | OBS | VM with the handheld's package versions (OpenSSL 3.5.9, glibc 2.41): zeroing md_len in a SHA512_CTX copy makes EVP_DigestFinal_ex return 0 with an empty error queue; sizeof(SHA512_CTX) 216, md_len at 212 = last bytes of the malloc chunk (usable size 216) | tools/stress/glitchprobe -T, 2026-12-04 |
| P17 | OBS | No DVFS A/B exists for the glitch: ssh and hashlib tests first ran on image 23. policy4 changed OPP 242/s in the failing cpucheck2 leg and 218/s in the clean leg 3; logins 13 denied of about 480 during the copy, 0 of 500 schedutil logins after it | LOG 2026-12-04, captures/run23s/10, 13 |
| P18 | EXT | Stock CSRAM protocol vs our driver: request word, PPM range, on/off marks, tables, INIT_PTBL / INIT_VOLT x4 / DVFS_INIT, sched_dis identical; request path is one 32-bit word per cluster, no lock, no IPI on both. Stock writes the settle words (+0x33c..0x348) only with DT change_flag != 0 (live.dts:9140: 0), IMAX_ENABLE is off for mt6893, turbo_flag 0. Not replicated by mainline: AP-side EEM (rewrites table voltages, +0x300), cm_mgr CCI mode (+0xf94..0xf9c), SSPM thermal temps (+0x13e0..) | UP01-Kernel mtk_cpufreq_hybrid.c, mach/mt6893/mtk_cpufreq_platform.[ch], eem_v2/mt6893, thermal/mt6893 |
| P19 | EXT | Stock EEM (mt6893) result = min(clamp(eem + offsets, 0.55 V, 1.11875 V), table + volt_clamp); volt_clamp 0 (live.dts eem-clamp-* = 0); offsets 0 between 18 and 85 C for segment 0x10, +3 steps from 85/95 C, +8 steps (50 mV, clamp raised by the same) at <= 18 C. Above 18 C the raw table is the stock upper bound; at <= 18 C stock may run up to 50 mV above it and mainline does not | eem_v2/mt6893/mtk_eem.c:1425-1510, inc/mtk_eem_config.h, live.dts:8634-8652 |
| P20 | OBS | The firmware does not always apply the table voltage: LL at OPP 0 (table 1000 mV) ran with vproc2 962.5 mV (run 21v) and 987.5 mV (run 23, firmware word and MT6315 read-back), 1000 mV with all clusters at OPP 0; all steady L/B samples equal the table. vsram = min(vproc + 100 mV, 1050 mV rail 1 / 1000 mV rail 2). Cause UNK | captures/run21v/21v-dmesg.txt (107.5 s, 432.3 s), run23/01-status.txt |
| P21 | OBS | 21v firmware log ring (125 entries, 6.3 s): opp == wfi in every entry (requests followed within 1-2 ms); CCI OPP follows rows 16-31 of the CCI map (perf mode: LL 0 + L/B 15 -> CCI 2, 1400 MHz) although +0xf9c reads 0 | captures/run21v/21v-fwlog.txt, 21v-csram.txt |
| P22 | OBS | Kernel side of image 23: THP always, compaction, PREEMPT (stock config: THP off); "Broken broadcast TLBI completion" detected on CPU4 (A78 erratum 4193791 via ARM64_ERRATUM_4118414, repeat-TLBI-sync workaround active); ARM64_ERRATUM_2441007 (A55) not set; hardware dirty bit management on CPU4-7 only; all cpuidle states default-off; no capacity-dmips-mhz on any CPU | out-rp4pro/obj-23s/.config, captures/run23/klog.txt:205-236, mt6893-retroid-rp4pro.dts:755-760, stock-kernel-4.19.191.config:745 |
| P23 | UNK | Cause of the compute/crypto glitch. Candidates ranked by the glitch agent (INF, judgment not measurement): DVFS rail event about 40 %, kernel mm with THP 20 %, I/O-path memory corruption 15 %, platform margin independent of DVFS 15 %, FPSIMD 5 %. Missing control = image 22s (mode=0). Plan and tools: research/cpu-glitch.md s5, tools/stress/ | research/cpu-glitch.md s5 |
| P24 | OBS | Glitch T0 on 23u2 (netroot Debian, schedutil, THP always, copy load = ssh -> /mnt/sd in 32 MiB chunks): 22 of 600 logins on the DEBUG3 sshd fail, all 'mm_answer_keyverify: ... unverified: incorrect signature' (no key-lookup or file error): the failure is in the Ed25519 verify computation or its data, as P15 derived. The copy itself needed 4 ssh retries in about 5 min | captures/glitch1/T0a-logins.txt, T0a-sshd2-log.txt |
| P25 | OBS | glitchprobe under the same load (3 runs of up to 240 s, 8 pinned workers): 22 events = sig-fail 9+2 (Ed25519 verify returned 0, err 0x30000ea, second try OK), evp-fail 8 (sha512 DigestFinal_ex returned 0, empty error queue, retry on a new copy OK), ctx-bad 3; 20 on cpu2 (A55) and 2 on cpu5 (A78), 0 on cpu0/1/3/4/6/7 with the same work (about 80 k bursts per CPU per run). Events at any OPP (for example p0 1250, p4 437, p7 659 MHz, and p0 2000 / p4 2600). All hardware IRQs (USB 8.2 M, msdc, display) and NET_RX/NET_TX softirqs are on cpu0. The morning's two python events were on cpu4. So: transient, CPU-clustered but not on the IRQ CPU, on both clusters / both rails | captures/glitch1/T0b-gp-T0.log, T0b-probe.txt |
| P26 | OBS | Glitch T1/T2/T4 on 23u2 (one boot, 13 legs of 110 s probe + 600 logins on sshd2): the fault needs no load (no-load leg 5/600 logins, 4 events) and every load type fails (ssh stream, raw nc receive, page cache reads, NEON, SD writes, full copy: 1-3 login failures, 2-11 events each). Pinned at top on all clusters (performance, no transitions): 4/600 + 2 events; pinned mid (LL 1350, L 1740, B 1632): 3/600 + 20 events; pinned low (LL 500, L 437, B 659): 1/600 + 5 events (fewer probe bursts/s there); stock-like floors: 4/600 + 0 events. THP never (copy load, schedutil): 0/600 + 0 events, the only clean leg; THP always right after: 4/600 + 5 events. One sample per leg | research/captures/glitch1/T12-progress.txt, T12-*-logins.txt, T12-*-probe.txt, tools/stress/t12.sh |
| P27 | OBS | Where the events land (105 events in the T0 + T12 probe logs): cpu1 52, cpu2 36, cpu3 13, cpu5 4, never cpu0/4/6/7 across 15 probe runs (cpu0 does fewer bursts: it takes all IRQs). cpu5 only in legs with L at 437 MHz or under schedutil in T0. Types: sig-fail (Ed25519 verify 0, err 0x30000ea, second try passes), evp-fail, ctx-bad, 2 evp-wrong. A55 MIDR 0x412fd050 (r2p0), A78 0x411fd410 (r1p0) | research/captures/glitch1/T12-all-probe-logs.txt |
| P28 | DER | ARM64_ERRATUM_2441007 (A55, all versions, repeat TLBI) is not set in our config, but ARM64_WORKAROUND_REPEAT_TLBI_SYNC is built (selected by 4118414) and the capability is detected on CPU4 (klog: 'Broken broadcast TLBI completion'); if that capability is system-wide the A55s already get the repeated TLBI and enabling 2441007 changes nothing. UNK until checked in the 7.3.4 source (cpucap scope) | out-rp4pro/obj-23s/.config:431-432,454, wt-boot23/arch/arm64/kernel/cpu_errata.c:342, captures/run23/klog.txt |
| P29 | OBS | THP is not the cause: never/always alternated 3 times with no load on 23u2 (same boot as P26): never 1/600 + 5 events, 4/600 + 3, 1/600 + 1; always 2/600 + 7, 3/600 + 0, 5/600 + 1; thp_fault_alloc did not move during the never legs. The clean T4-thpnever leg of P26 was chance: a single 110 s leg can be clean (also always2: 0 events but 3 login failures), so no leg counts until repeated. Last two legs: the events were on cpu4 (first time) | research/captures/glitch1/T4r-progress.txt, T4r-*-probe.txt, tools/stress/t4rep.sh |
| P30 | OBS | Glitch control on image 22 (mediatek_cpufreq_mcupm.mode=0, no cpufreq, LK clocks: LL 1791 MHz, L/B 730 MHz, CCI 800 MHz), no load: 6 of 6 legs fail (probe events 9, 3, 3, 6, 8, 5; login failures 3, 0, 0, 1, 6, 1 of 600), on cpu2-5. The glitch does not need our CPU DVFS | research/captures/glitch1/T5c-progress.txt, run22c/02-rails-clocks.txt |
| P31 | OBS | glitchprobe ctx-bad events are always one 16-byte chunk reading zero at offsets 32..47 of a 64-byte copy (one q register of glibc memcpy). Direct test tools/stress/fpcheck.c (load v0-v31, spin 1 ms register-only, compare): image 22, 60 s, no load: cpu2 3588 events, all 'v31 = 0', other CPUs 0; 59.8 events/s = panel refresh rate | research/captures/glitch1/T5c-all-probe-logs.txt, run22c/03-fpcheck-60s.txt |
| P32 | DER | ROOT CAUSE of the compute/crypto glitch (P23): drivers/gpu/drm/mediatek/mediatek_v2/Makefile removes -mgeneral-regs-only from mtk_drm_crtc.o (inherited from the mt6891-linux tree, for one float compare with MSYNC_MIN_FPS 46.1), so GCC uses SIMD registers in 26 functions of that file (mtk_crtc_vblank_irq, atomic_begin/flush ...: movi v31.4s,#0 + stp q31) in kernel context; the user task on that CPU gets v31 zeroed 60 times/s. No other SIMD user in vmlinux outside arch crypto, none in the 42 modules. Every image built from this tree so far has it, ROCKNIX boot_a included. Fix e2c3a5ba4 (integer compare, flag restored), image 23f | research/cpu-glitch.md s7, wt-boot23u branch rp4pro-boot23f |
| P33 | OBS | Fix verified on hardware, image 23f (32470d91, 23u2 + e2c3a5ba4), one boot, no load: fpcheck 60 s on all CPUs 0 events (image 22: 3588 on one CPU) with the display IRQs running (irq 311/313 about 60/s); 6 of 6 legs clean: 0 login failures of 3600, 0 glitchprobe events (before: 5-6 of 6 legs with events on 22 and 23u2). Second boot (true cold start, panel working, sway compositor up): fpcheck 120 s = 0 events on 8 CPUs. The first boot had the blank-panel underflow storm (P34) | research/captures/run23f/01-fpcheck-60s.txt, 02-fpcheck-120s-boot3.txt, glitch1/T7f-progress.txt |
| P34 | OBS | Blank lit panel + OVL0 frame underflow / RDMA0 abnormal storm (first message at 1.54 s, about 60/s, never recovers) on 3 of 5 boots tonight: image 22 first boot after the flash, image 23f first boot after the flash and the boot after sysrq-o with USB attached (auto power-on within seconds). Good: image 22 after sysrq-o + auto power-on (cable pulled during that boot), image 23f after poweroff with the cable out + power key (3 underflow lines, then quiet). mt6359-pwrc TOPSTATUS 0x6 on a storm boot, 0x2 on the good cold boot; PONSTS/POFFSTS 0 on both. Not caused by the glitch fix (22 has it too). Warm-reboot count on 23f, cable in (tools/stress/stormcount.sh): the reboot out of netroot Debian (sway + GPU running, sysrq-b) = STORM, the next 5 reboots from the busybox stage = ok, TOPSTATUS 0x6 on all six, so USB power is not the factor. All 3 storm boots that did not start from a storm followed a sysrq-b out of the running Debian desktop. UNK: whether a clean `reboot` (driver shutdown) avoids it | research/captures/run22c/, run23f/klog.txt, klog-boot3.txt, storm1/warm-progress.txt, LOG 12-03 (21a/20g) |
| P35 | OBS | Image 24: capacity-dmips-mhz active (cpu_capacity 174 x4, 876 x3, 1024). PSP game (PPSSPP core, EmuThread + Main about 25 % of a core each), schedutil, 20 s: cpu4-6 at 437-700 MHz 69 % of the time and 2600 MHz 20 %; cpu7 at 659 MHz 99.5 %; LL 675 MHz or lower 15 %, 2000 MHz 19 %; the two threads hop between cpu0/1/3 and cpu5/6/7; GPU (panfrost devfreq simple_ondemand) at its 350 MHz minimum in 38 of 63 samples, up to 836 MHz. Owner: mostly stable but still drops | research/captures/run24/10-game-sample-1.txt, tools/stress/gamesample.sh |
| P36 | OBS | Same game with stock-like CPU floors set live (scaling_min_freq 1350000 / 1335000 / 1370000 = stock Normal mode, P1/P2), GPU untouched: owner 'much better'. Sample: cpu4-6 at 1335 MHz 71 %, cpu7 at 1370 MHz 99.9 %, GPU still mostly 350 MHz. So the frame drops come mainly from the CPU clusters idling at their lowest OPPs under schedutil; the floors need to be the default while the screen is on (kernel default or userspace policy), GPU floor not yet tested | research/captures/run24/11-game-sample-2-cpu-floors.txt |
| B1 | OBS | Battery sysfs: charge_full 5000000 (nominal const), charge_full_design 500000 (bogus, 10x off), cycle_count 50, health "Good", temp 250 | adb /sys/class/power_supply/battery, 2026-12-02 |
| B2 | OBS | MT6359 gauge (fuelgauged, closed daemon): Qmax 5080 mAh x4 (profile), aging 10000 (=100%), ag[0..] all 0 -> aging never learned; bat_cycle 50 | dmesg MTK_BH lines |
| B3 | INF | Battery temp is fixed at 25.0 C in every gauge line (T:[25 V 25 C 25]) -> no NTC wired or fixed-temp config; no real temp-based charge protection | dmesg MTK_BH |
| B4 | DER | Real health not readable from stock; would need own coulomb counting (full discharge->charge via CAR) | B1-B2 |
| M1 | INF | MT6891-Mainline 7.3.4 covers SoC basics, keys, MT6360 charger/Type-C, USB gadget, Wi-Fi/BT, GPU (350 MHz fixed), display engine. Gaps: panel init, fan PWM, fuel gauge/SGM41513, fusb304/DP, USB host, suspend | research/mainline-gap.md |
| M2 | INF | Boot: keep stock dtb section (LK applies dtbo, refuses otherwise); kernel uses built-in DT; gzip Image, bootopt=64S3,32N2,64N2; simple-framebuffer @0x7e3b0000 750x1334 (stride UNK) | research/mainline-gap.md |
| M3 | OBS | Run 1: LK `fastboot boot` panics ("boot image is NULL", "boot image decapsulate fail") for any image; kernels must be flashed to boot_a | expdb-after.txt:103784-103817 |
| M4 | OBS | Run 2 (boot-rp4pro-2.img flashed to boot_a): mainline kernel boots to busybox init; USB ACM gadget "RP4 Pro mainline console" (serial rp4pro-firstboot) enumerates on the Mac as cu.usbmodem1101 with shell prompt. fbcon WORKS on the panel (simplefb 0x7e3b0000, portrait): kernel log + rp4pro-init + gamepad event dump + busybox prompt visible; LK "Orange State" text ghosts through (logstore mirror / LK buffer) | owner photo research/captures/firstboot2/screen-run2.jpg; research/captures/firstboot2/ |
| M5 | DER | ttyGS0 shell respawns ~1/s and input splits between shells: busybox setsid forks when run as pgrp leader, init sees exit and respawns. Fix: getty/cttyhack, or setsid -w | serial capture |
| M6 | OBS | Run 3 (image 3, written via BROM): getty ACM shell works (single reader); LK "Orange State" ghost gone after overlay clear (owner). Kernel 7.3.4-rp4pro; simplefb 0x7e3b0000 750x1334 linelength 3072; gamepad driver binds on serial0 -> input2 "Retroid Pocket Controller"; LVTS thermal loads (no trip points); uart1 no DMA (PIO) | research/captures/firstboot2/dmesg-run3.txt:346,355,391-403 |
| M7 | OBS | Fastboot key combo unknown: Vol-Down+Pwr and Vol-Up+Pwr both boot normally (long vibration sometimes). Reflash path while mainline is on boot_a = BROM (both vol keys) + mtkclient w boot_a; 17 MB write fits one session (first try dropped at 8 MB) | LOG 2026-12-02 |
| M8 | OBS | Mainline input complete: gamepad driver delivers all 16 pad buttons + LX/LY/RX/RY (~+-1300) + L2/R2 (0..1500); Vol+/Vol- (mtk-kpd) and Power (pmic-keys) also work | research/captures/evtest-*.json |
| M9 | OBS | Reboot to fastboot from mainline WORKS: `busybox devmem 0x10007024 32 0x40002003; reboot -f` (TOPRGU nonrst2 @0x10007024, mask 0xf, bootloader=3; recovery=2, meta=7). Was 0x40002000 | stock live.dts:7907-7918; tested 2026-12-02 |
| M10 | OBS | Run 4: fbcon=rotate:1 gives correct landscape (D-pad left). SD not bound: mtk-msdc bind -> EINVAL, "mt6893-pinctrl: Invalid pull argument ... group 52". MT6360 regulators vmc/vmch register (SD supplies are MT6360 LDO3/LDO5 on i2c5, not MT6359 -> H11 corrected) | ACM shell 2026-12-02 |
| M11 | DER | Stock deep sleep = s2idle + PSCI CPU_SUSPEND 0x1010100 (TF-A runs SPM on the last CPU), not PSCI SYSTEM_SUSPEND; mainline could never reach it: only the hrtimer broadcast (owner CPU stuck in WFI) and no ->enter_s2idle on flat cpuidle-psci. Fix on rp4pro-sleep21 | suspend.md s8 S18-S27 |
| M11 | OBS | rp4demo (static fb app) runs on mainline: 54 fps full-frame rotated blit, triggers analog OK. Owner: right stick drifts (known RP4 issue). Stock rest samples RX 10-13, RY 4-18 (inside driver flat=64) -> drift likely intermittent/larger at times; Owner: hard push opposite direction clears it (mechanical, stick not fully re-centering). TODO driver: per-stick runtime deadzone param + slow auto-recenter when still and near center (both switchable) | owner; padtest-20261202-183504.json |
| M12 | OBS | Run 6: simpledrm up (card0, fb0 simpledrmdrmfb, 8 tux, landscape), SD ro at /mnt/sd (104G used), ACM gadget bound+pullup but Mac did NOT enumerate after fastboot->Linux reboot (also run 5); cable replug fixed it (udc state configured). `usbnet ecm` -> Mac en9 gets 10.55.0.2 via udhcpd automatically, ping 10.55.0.1 0.4 ms, ACM stays up | research/captures/run5/screen-run6.jpg; ACM shell |
| M13 | OBS | Debian 13 rootfs (375 MB squashfs) netbooted into RAM over USB ECM at ~37 MB/s; systemd, getty on ttyGS0, sway (transform 90) + RetroArch 1.20 software GL on simpledrm, upright landscape (owner) | ACM session 2026-12-02 |
| M14 | OBS | Run 7: pwm-backlight on disp_pwm works (40/0/255 visibly dim/off/full, owner). SPMI 10027000 up, MT6315 usid 7 = spmi 0-07, 7_vbuck1 reads 750 mV enabled; MFG0-6 PWR_CON 0x1112 (off); CPU rails untouched. USB re-pulse: Mac enumerated without replug (after ~1 drop) | ACM shell 2026-12-02 |
| M15 | OBS | Charging under mainline (no charger driver): MT6360 (Linux i2c-0 = hardware i2c5 bus; i2c0 HW bus is disabled) 0x34 HW defaults CHG_EN=1, AICR 500 mA, ICHG 500 mA, VOREG 4.35 V, MIVR 4.5 V, CHG_STAT=progress. Set AICR 1500 / ICHG 1500 by i2cset (0x13=0x72, 0x17=0x38): held after 60 s (no charger WDT reset). Battery V via MT6359 auxadc iio in_resistance0 "bat_adc" raw*6300/32768 mV (~4270 mV while charging). Mac "power allocation 1.25 W" = gadget bMaxPower (250 mA), not a limit on Type-C current (INF) | ACM shell 2026-12-02 |
| M16 | OBS | GPU ALIVE (run 8c): 7_vbuck1 600 mV + vsram_others 750 mV at boot, kernel stable; modprobe panfrost -> "mali-g77 id 0x9080 major 0x0 minor 0x1", clock 350 MHz, shader_present=0x660067 (9 cores = MC9), l2_present=0x1, [drm] panfrost 1.6.0 on minor 1, /dev/dri/renderD128 | research/captures/gpu-test-8c.txt |
| M17 | OBS | GPU RENDERS: Debian + /opt/mesa-g77 (Mesa 25.0.7 G77 patch): GL_RENDERER "Mali-G77 (Panfrost)", OpenGL ES 3.1; glmark2-es2-drm --off-screen 750x1334 @350 MHz: build 2031, texture 2157, phong 1375 fps, score 1853 | research/captures/glmark2-g77-1.txt |
| M18 | OBS | Reliable no-hands fastboot entry even when normal reboot hangs: `busybox devmem 0x10007024 32 0x40002003; echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger`. Long-press power reset clears the nonrst2 flag (boots normally) | run 8a 2026-12-02 |
| M19 | OBS | Run 9: pwm-fan works (PWM_1 GPIO148 via pwm-mediatek mt8183 data, GPIO18 fan-vdd): fan-test states 1/2/3 = pwm 77/140/255, owner hears speed steps. Thermal trips active 50/60/70, hot 95, critical 110 on CPU zones. MT6360 still on bus after i2c0 enabled (batt OK) | ACM shell |
| M20 | OBS | Run 10 (boot-rp4pro-10 5864d26c): mediatek-drm binds at 1.28 s (aliases fix), DSI-1 connected 750x1334@60.087, fb0 mediatekdrmfb, panel adopted, console OK. panfrost loads alongside: card0=panfrost, card1=mediatek, renderD128. Mesa kmsro mediatek_dri + panfrost: sway WLR_RENDERER=gles2 WLR_DRM_DEVICES=/dev/dri/card1 -> "GL renderer: Mali-G77 (Panfrost)", transform 90 OK; RetroArch gl/wayland context renders on Mali-G77, menu correct orientation. Kiosk must use card1 + gles2 + mesa env; retroarch.cfg must not pin video_context_driver=kms. One dmesg "[DISP][E]mtk_plane_atomic_disable, empty crtc state" on sway exit | ACM shell, photo |
| M21 | OBS | Speakers are driven from MT6359 headphone buffer (HPL->left amp/speaker, HPR->right), not LINEOUT: HP Mux=Audio Playback, ADDA_DL_CH1/CH2 DL1, DAC In Mux=Normal Path, Headset Volume 18 -> owner hears correct stereo. Stock AudioParamOptions MTK_AUDIO_SPEAKER_PATH=int_hp_buf. Fix kernel/audio/0004 | ACM, owner ears |
| M22 | OBS | Run 12 (3d8d6ea9): GPU devfreq 11 OPPs 350-836 MHz (cap = stock limit for MT6891 segment 1, not 886). min_freq pin to 553 and 836 switches cleanly during N64, no visible glitch; 30 s at 836: GPU 44 C. simple_ondemand stays 350 under N64 native res. /dev/uinput present | ACM, owner eyes |
| M23 | OBS | mediatek-drm logs "swiotlb buffer is full (sz 2097152, total 1024 slots)" every ~4 s under sway+GPU; one panfrost "gpu sched timeout js=1 status=0x8" (recovered) | dmesg run 12 |
| M24 | OBS | ADDA_DL_GAIN (AFE linear 0..65535, default 63311) resets on stream start; owner comfortable at 8000-16000 with Headset Volume 18 | run 12 |
| M25 | OBS | MCUPM CSRAM read by mtk-mcupm-cpufreq (mode 0) is garbage ~~: LK leaves DVFS table uninitialized~~ (expected: the stock kernel writes it, P6). Rails: vproc1 650 mV, vproc2 1000 mV; ~~vsram 0.5 V~~ (wrong register, P7) | run 12 dmesg |
| M26 | OBS | Touch on 12 (vtp default-on, i2c0 pins claimed): 0x1a shows in i2cdetect after probe, but register reads (0xD000) NACK; probe fw-info -6 | run 12 |
| M27 | OBS | Games: PS1 GT (PAL) 50 locked; N64 MK64 60 (GlideN64 GLES3); PSP THPS8 ~60 (ppsspp GLES); PS2 GT4 (ARMSX2 GLES 3.1) ~10 fps, glitches, steering unmapped. All at GPU 350, no CPU DVFS; fan never on | owner |
| M28 | OBS | Stock hyn_ts reads registers as two transfers (pointer write + STOP, then read; i2c_transfer_buffer_flags x2), never write + repeated START; mainline used one 2-msg i2c_transfer (WRRD). Fix kernel/touch/0006 | stock Image 0xb70220, research/touch.md S1 |
| C15 | OBS | Triggers inverted: rest ~1780-1810, fully pressed ~376 (R2) / ~538 (L2). Sticks ~ -1310..+1310, rest within ~60 of 0 | research/captures/padtest-20261202-183504.json, rscom-10s.bin |
| C16 | OBS | MCU also sends cmd 0x01 len 1 payload 00 (~1/s while host app paused, 45 in 38 s) and cmd 0x01 len 2 "06 16" once. Input frame gap median 16 ms this run (8 ms earlier) | padtest-20261202-183504.bin |
| H1 | OBS | Panel nt36672a + rt4801 bias, video mode 750x1334@60, DSI0; bias ocp2131 i2c6 0x3e; backlight disp_pwm0 | device-snapshot/SUMMARY.md |
| H2 | OBS | Touch Hynitron CST3xx (hyn_ts) i2c0 0x1a, IRQ GPIO21, reset GPIO20 | device-snapshot/SUMMARY.md |
| H3 | OBS | Fan: vendor mid_custom, enable GPIO18, PWM on GPIO148 (legacy MTK PWM INF) | device-snapshot/SUMMARY.md |
| H4 | OBS | Debug console ttyS0 @ 921600 | device-snapshot/cmdline |
| C6 | ~~INF~~ | ~~`getgameserver` is the controller daemon~~ - **ruled out**: links libpcap, has NET_ADMIN/NET_RAW -> network capture service | `llvm-readelf -d`, `/vendor/etc/init/getgameserver.rc` |
| C7 | OBS | `/dev/ttyGS0-3` exist (USB gadget serial, `system radio`) | `ls -l /dev` |

## Retroid software

| ID | Tag | Finding | Source |
|---|---|---|---|
| S1 | OBS | Packages: rp3settings (`/system/app/RP3Settings`, libnative.so), **com.rp.mapping (`/system/app/RsMapping`, librsinput.so)**, gameassistant, factorytest (libmmkv.so), rp3launcher (libucrop.so), setupwizard (`/system/priv-app`) | `pm list packages -f`, `unzip -l` |
| S2 | OBS | All Retroid apps run as uid `system` | `ps -A` |
| S3 | INF | Therefore platform-signed (`sharedUserId=android.uid.system`). Confirm: manifest + `apksigner verify --print-certs` | S2 |
| S4 | DER | All are in /system -> a GSI removes them; controls need porting or replacing | S1 + how GSIs work |

## Stock firmware image (does NOT match the device)

| ID | Tag | Finding | Source |
|---|---|---|---|
| F1 | OBS | `~/Downloads/RP4Pro_2024-06-28`: full MTK factory image + scatter | `ls` |
| F2 | EXT | From the Drive link in github.com/TheGammaSqueeze/GammaOSNext/issues/32, "officially from Retroid" (read 2026-12-02) | issue #32 |
| F3 | OBS | Kernel 4.19.191 built 2024-06-28, `userdebug`, boot header v2 os_version 12.0.0, no `init_boot.img` | boot.img header, kernel strings |
| F4 | DER | Older layout than the device's 167 firmware (D2, D4) -> not a restore image for it | F3 vs D2/D4 |
| F5 | UNK | Whether MTK anti-rollback blocks flashing its preloader/lk. Until known: don't. | - |
| F6 | OBS | Bootloader `lk` supports `flashing unlock/lock/get_unlock_ability`, `oem lks`, `oem usb2jtag`, mrdump | `strings lk.img` |

## GPU rails / SPMI (details: research/gpu-bringup.md G1-G24)

| ID | Tag | Finding | Source |
|---|---|---|---|
| G2 | OBS | SPMI: MT6315 usid 6 and 7 present (Chip ID 0x15); usid 3 absent ("Failed to read Chip ID"). AP PMIF channel ap_swinf_no 2 | dmesg.txt:3075-3091, live.dts:6828 |
| G6 | DER | 6_vbuck1 = big CPUs (L+B), 7_vbuck3 = LL CPUs + CCI. Never under Linux control | live.dts dvfsp proc1/2-supply + vendor cpufreq (EXT) |
| G7 | OBS | GPU vgpu = MT6315 usid 7 vbuck1, GPU SRAM = MT6359 vsram_others; both off while the GPU idles | live.dts gpufreq, dmesg.txt:4415-4416, regulators.txt |
| G13 | DER | MT6359 vgpu11 (575 mV) is VCORE, not a GPU rail | regulators.txt, live.dts apusys/mmdvfs vcore-supply |
| G15 | OBS | GPU efuse segment 1, preloader GPU freq 349900 kHz; vendor seg-1 350 MHz OPP = vgpu 550 mV / vsram 750 mV (EXT) | dmesg.txt:4417-4418 |

## Audio (details: research/audio.md A1-A18)

| ID | Tag | Finding | Source |
|---|---|---|---|
| A4 | OBS | Speaker amps: 2x Awinic chip id 0x76 (= AW87390, DER) on i2c7 0x58/0x5a, analog input, no GPIOs; tuning vendor/firmware/aw87xxx_acf.bin | live.dts:7150-7185, dmesg.txt:3870-3900 |
| A8 | DER | No smart PA / no I2S amp: speaker_amp@6-0034 is MTK's probe stub, stock reports mtk_spk_type 0 | dmesg.txt:3936 |
| A10 | DER | Speaker = AFE -> MTKAIF ch3 -> MT6359 DAC_3RD -> LINEOUT L (mono) -> both AW87390; headphones = MT6359 HPL/HPR; jack = MT6359 ACCDET EINT0 | vendor audio_device.xml, live.dts:7860 |
| A19 | OBS | Fork reuses the mt8192 AFE for mt6893; mainline mt6359-accdet never bound (name mismatch, fixed on rp4pro-audio); vendor ACF loads in mainline aw87390 after dropping profile 11 (tools/aw87390-acf.py) | research/audio.md section 2-3 |

## External research

| ID | Tag | Finding | Source |
|---|---|---|---|
| E1 | EXT | No RP4 Pro kernel source published, official or community | agent search, 2026-12-02 |
| E2 | EXT | GammaOS Next supports RP4 Pro (Android 13 + Magisk, Windows .bat flasher) | GammaOSNext wiki, 2026-12-02 |
| E3 | EXT | MT6891-Mainline: Linux 7.3 on MT6893-family Redmi; display via ported vendor DRM; Panfrost G77 out of tree | github.com/MT6891-Mainline, 2026-12-02 |
| E4 | EXT | Panfrost G77 not in mainline kernel or Mesa | torvalds master, Mesa main, 2026-12-02 |

## Mainline bring-up results 2026-12-03 (details: LOG.md, research/*.md)
| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| M1 | OBS | LK restores a saved pstore snapshot from expdb over 0x48090000 on every boot after a crash-dump boot; moving ramoops to 0x200000000 (image 18) makes records persist across sysrq-b and panic | watchdog-pstore.md s8, LOG image 18 |
| M2 | OBS | PPSSPP renames RetroArch's main thread to "Main"; pgrep retroarch then misses it (the 16d "silent exits" were this) | LOG run17 |
| M3 | OBS | PSP GPU faults start at the devfreq ramp 350->836 MHz; max_freq=350 gives 0 faults over 11+ min; power/control=on does not help | LOG GPU V1/V3, gpu-bringup.md s11 |
| M4 | OBS | Touch cst3xx works at 100 kHz; sway map_to_output already rotates touch with output transform 90, so no calibration matrix is needed | touch.md s13, LOG |
| M5 | OBS | Vendor Wi-Fi: pre-cal, firmware, scan, WPA2 2.4 GHz connect work; country US effective (ch12/13 disabled), /proc/net/wlan/country reads the wrong variable (always 00) | wifi-bt.md s12-s13 |
| M6 | OBS | 5 GHz AP on ch52 (DFS) visible at -49 dBm but wpa_supplicant never attempts association | LOG, wifi-bt.md |
| M7 | OBS | Power-off without USB stays off; with USB the LK charger boot brings Linux back; PONSTS/POFFSTS read 0 on all boot types | poweroff.md, LOG |
| M8 | OBS | s2idle (WFI depth) works with RTC and power-key wake; WARNING traces around wakeup_source_activate on resume | suspend.md, LOG |
| M9 | OBS | MCUPM CPU DVFS (13b) refused: vsram1 750 mV at boot, check expects 850..1120 | captures/run13b/mcupm.txt |
| M10 | OBS | init v2/v3 prog() clobbered the audio loop variable, so rp4-modules never loaded audio | init.v3 fix 58dc572 |

## SD install (2026-12-04, details: research/sd-install.md, LOG.md)
| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| SD1 | OBS | persist.img must be one extent (rp4-sdmap). On the owner's used 128 GB exFAT card (15 GB free, 128 KiB clusters) a 4 GiB file written by Linux exfat was contiguous for 3719.5 MiB only; after freeing 39 GB on a Mac and rewriting it with macOS dd, for 487 MiB only (macOS does not start at the first or largest free run). macOS exFAT refuses F_LOG2PHYS_EXT, so the Mac cannot check extents without root | captures/run23s/01-status.txt, 05-sdmap.txt |
| SD2 | OBS | On a freshly formatted card (mkfs.exfat -c 128K, exfatprogs 1.2.9, run on the handheld) stage-card.sh --ssh init gives a contiguous persist.img: rp4-sdmap map -> /dev/mmcblk0p1 491520000 4294967296 | captures/run23s/07-stage-apply.txt |
| SD3 | OBS | The initramfs stage's /mnt/sd mount survives netroot's switch_root, hidden under the old rootfs (not in /proc/mounts); it shares the exFAT superblock with Debian's /mnt/sd mount, so `umount /mnt/sd` in Debian leaves the block device busy (mkfs.exfat: 'Device or resource busy'). Workaround: `touch /tmp/hold`, `umount /mnt/sd` in busybox before usbnet/netroot | captures/run23s/06-format.txt, LOG |
| SD4 | OBS | Image 23s (1bd5e2ff): boots, banner 'sdboot: card is staged', 'SD boot in 15 s', `touch /tmp/hold` at ~11 s -> 'hold: SD boot skipped'; a plain sysrq-b reboot comes back by itself (no power hold) | captures/run23s/ |

## USB-C host, image 23u (2026-12-04, details: research/usb-host-dp.md, LOG.md)
| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| U1 | OBS | Image 23u (c35cad54) boots (firstboot23u, 'xHCI platform device register success', 'set role : device (phy_host_mode 1)', gadget console + ECM fine), but 11f00000.i2c5 never probes ('deferred probe pending: (reason unknown)', suppliers infracfg_ao + pinctrl available, waiting_for_supplier 0). No 5-0034 MT6360, so no ldo2/ldo3: msdc (SD card), touch 0-001a and the battery monitor stay deferred; no mmcblk0. On 23 the MT6360 core probes at 1.31 s | captures/run23u/01-boot.txt, klog.txt; run23/klog.txt |
| U2 | DER | Cause of U1: i2c-mt65xx.c:1420 asks for its optional bus regulator devm_regulator_get_optional(dev, "vbus"); the regulator core falls back to of_get_child_regulator() (of_regulator.c:582-628), which searches ALL descendants of the i2c5 node for a "vbus-supply" property and finds the one our usbc.dtsi puts in pmic@34/tcpc (vbus-supply = <&otg_vbus>). That regulator lives in the MT6360 charger behind this very bus (and its driver is a module), so the bus defers forever. Fix: do not name the TCPC's supply "vbus" (our patch 0002 chooses the name): rename property + regulator id. Confirmed from source by the build agent (of_regulator_dev_lookup returns -EPROBE_DEFER, of_regulator.c:680; it was the only vbus-supply in the board dtb; with the charger bound the bus would have switched the 5 V OTG boost around every transfer). 22u and the 19h tree carry the same property: do not flash them. Fixed image 23u2 (cafe73bb, supply renamed otg-vbus) built, not yet verified on hardware | wt-boot23u source, patches-run23/23u/0002 + 0003, patches-run23/23u2 |
| U3 | OBS | Image 23u2 (cafe73bb) fixes U1: i2c5 probes, MT6360 at 1-0034 and TCPC at 1-004e, mmcblk0 back, devices_deferred empty. T1: mt6360_charger loads, regulator usb-otg-vbus 5050 mV disabled, charger online, input limit 1500000. T2 (Mac attached): tcpci_mt6360 loads, PD contract with the Mac (SNK_READY), data role device, power role sink, console + ECM stay up | captures/run23u2/01..03 |
| U4 | OBS | T3 with a USB-C microSD reader (14cd:1212): TCPM sees Rd on CC1, SRC_ATTACHED, 'VBUS source on', role host, reader LED on (owner), xHCI sees a high-speed device, but SRC_ATTACHED -> SRC_UNATTACHED after 480 ms (PD_T_PS_SOURCE_ON) every time: 11 on/off cycles, enumeration never completes ('device not accepting address', 'Cannot enable'), then stuck in SRC_ATTACH_WAIT with VBUS reported on. TCPC registers then: ALERT 0x10 = 0x02 (power status pending), ALERT_MASK 0x12 = 0x007d (bit 1 TCPC_ALERT_POWER_STATUS not enabled), POWER_STATUS_MASK 0x14 = 0x04, POWER_STATUS 0x1e = 0x08 | captures/run23u2/04, 06, 07 |
| U5 | OBS | Live fix of U4: `i2cset -f -y 1 0x4e 0x12 0x7f` (enable the power-status alert). Within seconds: VBUS source on once, role host, 'usb 1-1: new high-speed USB device number 6', usb-storage, sda 119.1 G (ntfs + vfat), TCPM SRC_READY, port0-partner. 300 MiB direct read 17.4 MB/s, same sha256 twice, no re-enumeration in 45 s, MT6360 CHG_CTRL13 = 0x52 (charger watchdog bit 7 off). So USB 2.0 host mode works once TCPM gets the VBUS-present alert; the driver must set that mask bit (cause in the driver UNK) | captures/run23u2/08, 09 |
| U6 | DER | Cause of U4: tcpci_init() wants the power-status alert (controls_vbus always true, tcpci.c:833, 685-703) but only stores its mask (tcpci.c:713); the chopin unmask in tcpci_mt6360.c (23u2 lines 260-265) is a hand copy without TCPC_ALERT_POWER_STATUS = 0x007d. tcpci_irq() handles pending bits only when another alert fires, so VBUS events reached TCPM next to a PD source (a Mac) but not as the source of a plain device | wt-boot23u source, usb-host-dp.md s8.1 |
| U7 | DER/INF | The final "SRC_ATTACH_WAIT with VBUS on" of U4 is a stale TCPM status (sampled before VBUS decayed) with the falling-edge alert pending behind the mask (ALERT 0x02, POWER_STATUS 0x08), not slow decay; the sample time is inferred, no TCPM log of the flap exists | captures/run23u2/07, tcpm.c:5458 |
| U8 | OBS | After a host session on 23u2 the gadget does not come back: role device, TCPM SNK_READY with the Mac, UDC "not attached"; one "pullup D-" and no "pullup D+" in the log | captures/run23u2/10, 06 |
| U9 | DER | Cause of U8: mtu3_dev_on_off() clears softconnect (chopin suspend change, mtu3_core.c:356), so mtu3_stop() drops the gadget's pullup request and mtu3_start() returns without it; any host -> device switch, not the PHY patch or TCPM | wt-boot23u mtu3_core.c, mtu3_dr.c |
| U10 | OBS (build) | Image 23u3 (82ec942d, rel g27f391f8a060) = 23u2 + ALERT_MASK 0x007f (ada800523) + mtu3_stop keeps softconnect (5caea0de0); check23x.sh 23u3 PASS incl. disassembly of both fixes; not verified on hardware | check23u3.log, patches-run23/23u3 |
| U11 | DER | Latent: after a TCPC self-reset tcpci_init() reruns, mt6360_tcpc_init() masks all alerts and nothing unmasks them; needs tcpci.c to own the mask write | tcpci.c:740-750, tcpm.c:8079-8085 |
| U12 | DER | tcpci_mt6360 without mt6360_charger defers (otg-vbus supply) and leaves the port unmanaged as on image 23; it binds once the charger loads | tcpci_mt6360.c:233-237 |
| U13 | OBS | Stock: VBUS valid/invalid from the power-status alert (ps_change=2/1), vSafe0V from a vendor interrupt (mt6360_vsafe0v_irq_handler, Mask INT1 0x0B); mainline has no vSafe0V source for this chip | device-snapshot/dmesg.txt:5467, 10373-10380 |
| U14 | EXT | Upstream master tcpci_mt6360.c has no alert unmask and no set_vbus; tcpci_init() only stores alert_mask | fetched 2026-12-04 by the 23u3 agent |
| U15 | OBS | Image 24 (23u3's two fixes), netroot Debian, no manual register write: tcpci_mt6360 logs 'alert mask 0x007f (power status on)', 0x12=0x007f; Mac attached -> SNK_READY, sink/device, udc configured. Reader attached -> exactly one 'VBUS source on', set role host, usb-storage, sda (2 partitions), SRC_READY, no flapping; 300 MiB direct read 17.7 MB/s, no re-enumeration, charger 0x1d=0x52. U4/U5 fixed | research/captures/run24/01-T0-T2.txt, 02-T3-host-attach.txt, 03-T3-hold-read.txt |
| U16 | OBS | Image 24 detach + Mac again: unplug -> 'USB disconnect', 'VBUS source off', 'set role : device', NEW 'gadget pullup D+', TCPM SNK_UNATTACHED, VBUS off + VSAFE0V within 1 ms, otg-vbus use count 0. After two host sessions the Mac enumerates ACM + ECM again (console works, ping over usb0 works with a link-local address; the Mac's 10.55.0.2 came from the busybox-stage DHCP server, gone after netroot: test setup, not kernel). The 23u2 gadget-loss bug is fixed | research/captures/run24/04-T4-detach.txt, 08-T6-mac-again.txt |
| U17 | OBS | NEW: second host session in one boot does not enumerate. The role switch to device comes 2 ms after 'USB disconnect' (443.246 -> 443.248); 13 s later 'xhci-mtk 11200000.usb: Abort failed to stop command ring: -110', 'xHCI host controller not responding, assume dead', 'HC died', 'Timeout while waiting for configure endpoint command' (456.61), with CMDQ SW-timeout dumps of the display thread just before (456.37-456.58; IRQs held off during the xhci abort handshake? INF). Next attach: VBUS source on, role host, SRC_READY, port01 portsc 0x000202e1 (CCS, Link=Polling) but no device: HC is dead | research/captures/run24/05-T5-reattach.txt, 06-T5-no-enum.txt, 09-dmesg-usb-sessions-filtered.txt |
| U18 | DER | Cause of U17 (source + run24 klog): on detach the hub driver starts tearing the reader down (usb_disable_device -> xhci_check_bandwidth = Configure Endpoint command) and 2 ms later the role work takes port0 from the xHC (IDDIG forced to device, PHY mode device, ssusb_port0_switch: U2 port0 PDN/DIS then HOST_SEL cleared). The command never completes; after 5 s the abort polls CRR with the lock held and IRQs off (about 8.4 s, the CMDQ timeouts), then xhci_hc_died(); nothing revives a dead HCD. Upstream mtu3 has the same sequence; stock (mediatek,clk-mgr) depopulates the xHCI device before the port switch and re-populates it per host session. Which single write stops the command engine: UNK | research/usb-host-dp.md s9.1, agent 12-04 |
| U19 | OBS (build) | Image 25 (832198a4, rel ga1a8f38115a8) = rp4pro-boot24 + 25d6cb8d5: ssusb_host_unregister() (of_platform_depopulate) first in the device case of ssusb_mode_sw_work(), ssusb_host_register() last in the host case; the probe-time HCD is kept through the boot-time switch to device and first removed when host session 1 ends; mtu3.host_unregister=N gives the old behavior. check23x.sh 25 PASS (0 FAIL; dtb and all 42 modules' code equal to 24, .config differs only in CMDLINE/INITRAMFS_SOURCE, device/host branch order confirmed in the vmlinux disassembly). NOT run on hardware: re-registered xHCI enumerating, gadget coming back | out-rp4pro/check25.log, usb-host-dp.md s9.2-9.4 |

## Internal storage (UFS), first mainline run 2026-12-04 (details: research/ufs-bringup.md s7.3, captures/ufs1/)
| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| UFS1 | OBS | Stage 1 (read-only) PASS on image 23u2, busybox stage, `rp4-ufs-ro`: link up, lock OK (wp_guard=Y conservative_pm=Y), three SK hynix LUs sda/sdb (8192 sectors, boot LUs) and sdc (249921536 sectors), all 'Write Protect is on', ro=1, write cache 'write through', runtime_status active, spec 0x0310, VEMC 3000 mV / VUFS 1800 mV. Only guard-refused attribute writes (idn 3 ICC level, idn 15 RTC), 0 'refused opcode'. GPT on sdc: 60 partitions, boot_a 131072 and userdata 234438592 sectors as in the Android dump | captures/ufs1/01, 02 |
| UFS2 | OBS | Read-only hashes on mainline equal the references: boot_a (first 18092032 B) = the flashed 23u2 image cafe73bb; boot_b, dtbo_a, lk_a, lk_b, vbmeta_a, tee_a, scp_a, sspm_a, gz_a and both boot LUs = dumps/fw167-adb values (12 of 12). lk_a re-hash identical; 1 GiB of super read in 0.67 s (may include unmapped blocks) | captures/ufs1/03, 04 |

## Deep sleep, run 23z (2026-12-04; analysis by the sleep agent, details: research/suspend.md s9)
| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| Z1 | OBS | Run 23z: the kernel log ends at the last noirq callback in both pstore and the clean expdb log-store copy; no resume line anywhere | captures/run23z/07, expdb-23z-sleep1.txt |
| Z2 | OBS | Next boot's preloader log: POFFSTS 0x40, PONSTS 0x5 (PWRKEY + CHRIN), 'Long press shutdown', powerkey down 896 ms, boot reason 31, RGU STA 0 | expdb-23z-sleep1.txt |
| Z3 | DER | The final reset was an MT6359 power-key long-press power cycle about 47 s after the freeze; the handheld was back on USB about 85 s after suspend entry. This conflicts with 'no key pressed' (owner to confirm) | suspend.md s9.2 |
| Z4 | OBS | Vendor TF-A (BL31 disassembly) stops TOPRGU itself on SPM entry (clears WDT_MODE bit 0, sets NONRST_REG2 bit 14) and re-enables it on exit, arming the SPM watchdog at PCM timer + 30 s: mtk_wdt.sleep_guard cannot protect states 3-4 | suspend.md s9.1 |
| Z5 | DER | Boot-phase byte 0x31 shows one more preloader start that never reached LK between the test boot and the recorded boot; cause UNK (Z6: first cycle of a long key hold, a guard reset whose preloader died, or a failed wake) | suspend.md s9.2 |
| Z7 | OBS | TF-A does not do the MCUPM handshake; the vendor kernel does (ARMPLL_MODE 2, BUCK_MODE 2, PWR_CTRL_EN 7, AP_READY 1, plus SSPM AP_READY). Mainline never did (mbox3 0/0/0/0/1) | suspend.md s9.1 |
| Z8 | DER | Run 23z was the first PSCI power-down call ever made under mainline on this handheld (all 8 CPUs, deepest id, MCUPM unconfigured, plan step 1 skipped, cable in). INF leading suspect: MCUSYS/SPM entry or wake without a configured MCUPM. UNK whether the CPUs reached TF-A or the SPM slept (Z9: TF-A is silent on suspend) | suspend.md s9 |
| Z10 | OBS | The pstore bit errors are not lost DRAM refresh in sleep: every reboot today ends in LK 'kedump:full pmic reset!' because the stale expdb kedump header is still restored on each boot | suspend.md s9.1 |
| Z12 | OBS | dt_idle_states.c already sets ->enter_s2idle for every DT state, so commit 494766cab (23z) was a no-op and suspend.md 8.5's guard claim does not hold for the SPM path | suspend.md s9.1 |

## Open questions
- C5 - controller data source.
- S3 - signing / privileges of the Retroid apps.
- D6 - Treble/VNDK details for GSI choice.
- F5 - anti-rollback.

## Tools
- Homebrew: android-platform-tools (adb/fastboot), dtc, jadx 1.5.7, libusb,
  Ghidra 12.2 (`/opt/homebrew/Cellar/ghidra/12.2/libexec/support/analyzeHeadless`), JDK 21.
- mtkclient: session scratchpad venv; needed a local patch (libfuse import). Unused so far.
- REA (github.com/morluto/rea): evaluated, not installed.

| M12 | OBS | GPU fault root cause: mfg_sel "park" on clk26m via the clk-mux notifier left the real mux on mfgpll while the clk core gated mfgpll; the PLL was powered down and relocked under the running GPU on every devfreq step. Fix (clk_switch=1, retune mfgpll in place): PSP 20 min uncapped, 1414 transitions to 836 MHz, 0 faults | research/gpu-bringup.md s12, captures/run20g |
| M13 | OBS | 5 GHz: owner AP uses a separate SSID on ch 52 (DFS); a dedicated network entry associates at 600 Mbit/s with the gen4m driver unchanged | research/wifi-bt.md s14, LOG 2026-12-03 |
| M14 | OBS | Image 21/21n boot loop leaves persistent HW state: every later image loops through warm resets and long press until the stock Android kernel boots briefly. Not CPU DVFS (21n), not the expdb restore | LOG 2026-12-03, STATUS |
| M17 | OBS | After the stock Android boot, the RGU flag 0x10007024=0x40002003 + reset no longer enters fastboot (LK boots normally); adb reboot bootloader and mtkclient work | LOG 2026-12-03 |
| M16 | OBS | Left stick X is reversed at the MCU (left +1323, right -1184, up -1276); the vendor driver negates Y only | LOG 2026-12-03 |

## M18 - Image 21 boot loop is a boot image size limit (2026-12-03)
- 21a (21n minus UFS, 27334656 bytes packed) boots; 21a padded with incompressible filler to 27860992 bytes (21g)
  loops, as do 21/21n/21c/21d (27480064). Nothing UFS-related was at fault (21d had the UFS host and PHY disabled and
  still looped). Threshold lies between 27334656 and 27480064 bytes packed; exact mechanism (LK load overlap) pending.
- The failure leaves state that survives warm resets and a full unplugged power cycle; only a stock Android boot
  clears it. Keep boot images well under 27.3 MB until the limit is understood; move optional payloads (UFS stage)
  out of the embedded initramfs.
- Mechanism (agent, from the LK log in expdb-backup-20261203.bin, research/captures/run21-lk-panic.txt): LK itself
  panics, the kernel never runs: "load boot image takes 5031 ms" then ASSERT boot_info.c:617 g_boot_info.hdr_loaded.
  Limit: kernel_size + ramdisk_size <= 0x1A00000 (26 MiB); loopers were 639-1011 bytes over. Safe rule <= 25 MiB.
  The packed ramdisk duplicated the 5.2 MB cpio already embedded in the kernel; fix = pack a 512-byte tiny ramdisk
  (LK asserts ramdisk_size != 0), sum ~21 MB. Persistence: after a panic LK logs "RAM_CONSOLE detect abnormal boot
  exp_type:0x6" and then fails the header load for any size; only a kernel with MTK ram_console/aee (stock) clears it.
