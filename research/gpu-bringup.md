# GPU bring-up: Panfrost on the Mali-G77 MC9 (RP4 Pro, MT6893)

Written 2026-12-02. No device commands were run. Tags as in FINDINGS.md.
Kernel: MT6891-Mainline 7.3.4 (base 48783d25a), branch `rp4pro-gpu` in worktree
/Volumes/rp4build/wt-gpu, forked from `rp4pro-boot` d14df5bcb. Patches: kernel/gpu/.
Vendor source used for cross-checks (EXT, read 2026-12-02): TALPAD-BOOM-Developers/
TALIH-PD2-Kernel (same 4.19.191 MTK tree, MACH_MT6893, linux-paths.md A8):
drivers/gpu/mediatek/gpufreq/v1/mt6893/*, drivers/gpu/mediatek/gpufreq/v1/include/mt6893/*,
drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6893/mtk_cpufreq_platform.c,
drivers/clk/mediatek/clk-mt6885-pg.c, drivers/spmi/mtk-pmif.c.
Stock kernel config: MACH_MT6893=y, MTK_PLATFORM="mt6885" (research/stock-kernel-4.19.191.config).

## 1. Buses and rails (stock fw 167)

| ID | Tag | Finding | Source |
|---|---|---|---|
| G1 | OBS | SPMI controller: spmi@10027000, compatible "mediatek,mt6885-pmif", regs pmif 0x10027000 / pmifmpu 0x10027f00 / spmimst 0x10029000, irq GIC SPI 0xdd, ap_swinf_no = 2, swinf_ch_start = 4, grpid 0xb | device-snapshot/live.dts:6828-6842 |
| G2 | OBS | MT6315 slaves probed by stock: usid 6 Chip ID 0x15 (6_vbuck3 fails to register: -22), usid 7 Chip ID 0x15, usid 3 "Failed to read Chip ID" -> probe -5 | dmesg.txt:3075-3091 |
| G3 | DER | RP4 has MT6315 at usid 6 and 7 only; the DT's mt6315@3 is a reference-board leftover | G2 |
| G4 | OBS | CPU rails: dvfsp proc1-supply = 6_vbuck1, proc2-supply = 7_vbuck3 | live.dts:9139-9149 |
| G5 | EXT | Vendor mt6893 cpufreq: LL (cpu0-3) and CCI use VPROC2 = "7_vbuck3" + vsram_proc2; L (cpu4-6) and B (cpu7) use VPROC1 = "6_vbuck1" + vsram_proc1 | TALIH mtk_cpufreq_platform.c:74-121, 647-666 |
| G6 | DER | 6_vbuck1 = big CPUs (L+B A78), 7_vbuck3 = LL A55 + CCI. Matches the mainline dtsi cpu/cci proc-supply. Never give Linux control of either | G4, G5, mt6893.dtsi:28-147, 6296 |
| G7 | OBS | GPU supply: gpufreq _vgpu-supply = phandle 0xa5 = 7_vbuck1; _vsram_gpu-supply = 0xa6 = MT6359 ldo_vsram_others. Stock dmesg: "gpufreq: Linked as a consumer to regulator.44" (7_vbuck1) and "regulator.24" (vsram_others) | live.dts:3355-3364, 691, 6900-6906; dmesg.txt:4415-4416; regulators.txt:18,39 |
| G8 | OBS | With Android up and the GPU idle: 7_vbuck1 disabled (uV=-22: vendor driver cannot read a disabled buck), vsram_others disabled 500000 uV | regulators.txt:18,39 |
| G9 | DER | 7_vbuck1 and vsram_others are GPU-only: off at runtime idle, gpufreq is the only DT consumer of each | G7, G8, live.dts grep of 0xa5/0xa6 |
| G10 | OBS | Other MT6315 bucks: 6_vbuck1 618750 uV on, 7_vbuck3 718750 on, 7_vbuck4 750000 on (no DT consumer; vendor driver refuses to disable it) | regulators.txt:38-41, dmesg.txt:13313-13321 |
| G11 | UNK | What 7_vbuck4 feeds (always on, 750 mV). Linux leaves it alone either way | G10 |
| G12 | OBS | MT6359 vgpu11 575000 uV on; consumers apusys_power vcore-supply and mmdvfs_pmqos vcore-supply. MT6359 "vcore" buck is disabled (506250 uV) | regulators.txt:13,45; live.dts:5141, 7792 |
| G13 | DER | vgpu11 is VCORE (575 mV = lowest DVFSRC vcore OPP, dmesg.txt:1474), not a GPU rail. The chopin panfrost path that enables "vgpu11" by name does nothing for the RP4 GPU | G12 |
| G14 | OBS | GPU SRAM rail = vsram_others (G7). No other GPU rail in the stock tree | live.dts:3355-3364 |
| G15 | OBS | gpufreq: "efuse_id: 0x10, segment_id: 1", "Preloader init freq is 349900" | dmesg.txt:4417-4418 |
| G16 | EXT | (Correction 2026-12-02: "segment_id 1" is the MT6891 SKU, not the table; see G26/G28.) Vendor GPU OPP table segment 1, OPP 40 = 350000 kHz, vgpu 55000 (550 mV), vsram 75000 (750 mV), postdiv 8. Segment 2 has 600 mV at 350 MHz. vsram = 750 mV for every vgpu <= 750 mV; rule -100 mV <= vsram - vgpu <= +300 mV. Buck order: on = vgpu then vsram, off = vsram then vgpu | TALIH include/mt6893/mtk_gpufreq_internal_plat.h:32-63, 343-384, 387-428; mt6893/mtk_gpufreq_plat.c:798-822 |
| G17 | OBS | Stock mali: interrupts GPU 0x16a, MMU 0x16b, JOB 0x16c (+ EVENT 0x16d, PWR 0x16e); "GPU identified as 0x0 arch 9.0.8 r0p1" | live.dts mali@13000000; dmesg.txt:4431 |
| G18 | DER | Mainline AP channel = stock: spmi-mtk-pmif mt6893 data has soc_chan 2 -> SWINF2 (ACC 0xc80); vendor driver uses SWINF0 + 0x40 * ap_swinf_no(2) = 0xc80 | drivers/spmi/spmi-mtk-pmif.c:155-175, 806; TALIH mtk-pmif.c:621-972 |
| G19 | EXT | On chopin (same SoC, this 7.3.4 tree) SPMI probes, MT6315@6/@7 bind and report correct voltages (PR #5). Older chopin notes saw SWINF_WFVLDCLR timeouts before that fix | github.com/MT6891-Mainline/linux/pull/5; docs chopin/linux/archive/GPU-HANDOFF.md |
| G20 | EXT | Vendor MFG1 power-on clears infracfg_ao TOPAXI bus protection after the island is up (EN 0x220 bits 21-22, EN_2 0x710 bits 5-7, VDNR 0xbb4 bits 17/19, EN_1 0x250 bits 19-21); the mainline clk-mt6893-pg.c did not | TALIH clk-mt6885-pg.c:207-259, 295-316, 1504-1640 |

## 2. Kernel changes (branch rp4pro-gpu, 4 commits on d14df5bcb)

| # | Commit | What |
|---|---|---|
| 0001 | clk: mediatek: mt6893-pg: log MFG state, release MFG1 bus protection | At probe prints (read-only) SPM PWR_STATUS/2ND, DIS_PWR_CON, MFG0-6_PWR_CON and the 4 bus-protect EN/STA1 pairs. After MFG1 power-on clears the MFG1 protect bits in vendor order, only if one is set |
| 0002 | arm64: dts: rp4pro: SPMI with MT6315 usid 7, CPU rails read-only | spmi_bus okay; mt6315@6 and @3 deleted; @7 keeps only vbuck1 (no always-on, 0.3-1.19375 V, so binding writes nothing); vbuck3 node deleted; proc/sram-supply removed from cpu0-7 and cci. **Stage 1 image** |
| 0003 | drm/panfrost: mt6893: take the GPU rails from DT supplies when described | If the mali node has mali-supply: get mali + optional sram, enable vgpu then vsram, log uV before/after, propagate -EPROBE_DEFER. Chopin (no mali-supply) unchanged |
| 0004 | arm64: dts: rp4pro: enable the Mali-G77 at a fixed 350 MHz | 7_vbuck1 fixed 550 mV, vsram_others fixed 750 mV (stock seg-1 OPP 40), mali okay with mali-supply/sram-supply. No OPP table. **Stage 2 image** |

Why each piece is safe:
- MT6315 usid 6 is not described -> no driver ever addresses it. usid 7 vbuck2/3/4 register without
  init data: regulator core gives them no REGULATOR_CHANGE_* permission, so no consumer can
  change or switch them, and late cleanup skips them. regulator_ignore_unused is on the cmdline.
- mediatek-cpufreq calls regulator_get_optional(cpu, "proc"): without proc-supply it fails with
  -ENODEV (before it was a permanent -EPROBE_DEFER); cpufreq-dt blocklists mt6893. CPUs stay at
  LK's OPP in both cases. cci (mtk-cci-devfreq) is already disabled.
- PMIF probe on SPMI v1 only enables its 3 clocks and registers the controller: no register
  writes (spmi-mtk-pmif.c mtk_spmi_bus_probe). Reads go through SWINF2, the stock AP channel (G18).
- mt6315-regulator's .shutdown writes the "power-off sequence enable" bit (TOP2_ELR7) on usid 7 at
  reboot/poweroff. Upstream behaviour, same on chopin; listed as a risk (R5).

### Display and the SPM power-controller (scpsys)

- The GPU does not use the SPM power-controller (mtk-pm-domains). Its MTCMOS islands are clocks
  of `scpsys@10001000` ("mediatek,mt6893-scpsys-clk", clk-mt6893-pg.c), which is already bound in
  the first-boot image. That driver writes only SPM POWERON_CONFIG_EN (key | bclk enable) and
  MFG0-6_PWR_CON (0x308-0x320). Every other index (DIS = 0x14 etc.) is a no-op stub whose
  enable/disable do nothing and is_enabled returns 1; all clocks carry CLK_IGNORE_UNUSED and
  clk_ignore_unused is on the cmdline. DIS_PWR_CON (0x350) is never written. (OBS, code)
- The SPM power-controller (`syscon@10006000/power-controller`) stays disabled. Analysis if it
  were enabled: the dtsi describes only power-domain@17 (audio); mtk-pm-domains creates genpd
  domains only for described children, so DISP would not be touched. But any domain without
  MTK_SCPD_KEEP_DEFAULT_OFF is powered ON at probe (scpsys_add_one_domain), and DISP lacks that
  flag in mt6893-pm-domains.h; if DISP were ever described, probe would re-run its power-on
  sequence (bus-protect clear, clocks) on the live pipe, and genpd could power it off when
  unused (blocked only by pd_ignore_unused) or on a consumer's runtime suspend. (DER, code)
- Rule if genpd is needed later: never describe DISP/MDP while LK owns the pipe, or add
  MTK_SCPD_ALWAYS_ON to DISP, and keep pd_ignore_unused. Do not move MFG to genpd: chopin
  tried SPM MFG domains with domain-supply and got -110 / hard resets (EXT G19 source).

## 3. Mesa

| ID | Tag | Finding | Source |
|---|---|---|---|
| G21 | EXT | MT6891-Mainline/mesa main: 4aaad1ebbe Mesa 25.0.7 tarball, 522df1ccf1 "panfrost: add the Mali-G77" (one MODEL line, 0x9080 "G77" "TTRx" HAS_ANISO tib 16384), b52e2e3a25 chopin build tooling (VERSION = 25.0.7-2+deb13u1) | gh api, 2026-12-02 |
| G22 | EXT | Mesa main c0a91f4654 (2026-12-03): pan_model.c Valhall v9 has only (9,0,1)/(9,0,3) G57 and (9,2,4) G68; G77 = PAN_PROD_ID(9,0,0) absent | gitlab API raw file |
| G23 | OBS | Our kernel reports GPU_PROD_ID 0x9080 (gpu_id >> 16; GPU_MODEL(g77, 0x9080)) = the fork's MODEL id, no 0x9001 remap | panfrost_gpu.c:246-253, 324; panfrost_drv.c:74 |
| G24 | OBS | Debian trixie Mesa = 25.0.7-2+deb13u1 (same base) | apt-cache policy in the VM |

Build (done, VM "debian", trixie arm64, native): source /Volumes/rp4build/mesa-src (fork, branch
rp4pro-g77 = 522df1ccf1: 25.0.7 + G77 only), build dir /Volumes/rp4build/mesa-build, install
tree /Volumes/rp4build/mesa-out/opt/mesa-g77 (22 MB: libgallium-25.0.7.so with "G77" in its
model table, libEGL_mesa, libGLX_mesa, libgbm, dri/ kmsro aliases, env.sh) and
mesa-g77-25.0.7-rp4pro.tar.gz (sha256 b303bb6d...c2c44e), see mesa-out/README.txt. Untested on
hardware (the VM has no GPU); only linkage was checked.
meson: prefix /opt/mesa-g77, libdir lib/aarch64-linux-gnu, release, gallium-drivers=panfrost,
no Vulkan, platforms x11,wayland (+surfaceless, drm), egl, gbm, glx=dri, glvnd, gles2,
llvm disabled. Patches: kernel/gpu/mesa/ (0001 for 25.0.7, g77-mesa-main.diff for main,
untested; rates copied from G57).

Self-contained tree, Debian's Mesa stays installed as fallback. Drop-in for the trixie rootfs:

```sh
# on the Mac, into the rootfs another agent builds
sudo tar -C /Volumes/rp4build/rootfs -xzf /Volumes/rp4build/mesa-out/mesa-g77-25.0.7-rp4pro.tar.gz
# runtime deps (already in a normal trixie desktop rootfs): see mesa-out/README.txt
# per shell (test first):   . /opt/mesa-g77/env.sh
# system-wide (after it works):
echo /opt/mesa-g77/lib/aarch64-linux-gnu > /etc/ld.so.conf.d/00-mesa-g77.conf && ldconfig
# rollback: rm /etc/ld.so.conf.d/00-mesa-g77.conf && ldconfig
```
Also needed in the rootfs: kernel modules of this branch (out-gpu/modroot, stage 2 below), and
test tools mesa-utils, kmscube, glmark2-es2-drm, glmark2-es2-wayland, weston.

## 4. Risks

| ID | Risk | Mitigation |
|---|---|---|
| R1 | SPMI traffic collides with SSPM/MCUPM, which drive CPU DVFS through other PMIF channels | Same SWINF2 as stock (G18); PMIF probe writes nothing; chopin works on this code (G19). Stage 1 is reads only |
| R2 | A CPU rail gets moved or switched | usid 6 not described; usid 7 vbuck3 has no node (no permissions); cpu/cci supplies removed; regulator_ignore_unused |
| R3 | 7_vbuck1 off at kernel entry and the MFG islands powered with no rail, or LK leaves the GPU in a state the vendor never hands over | Stage 1 reads rail and SPM state first; stage 2 enables the rail before any MTCMOS write |
| R4 | MFG1 bus protection set by LK -> first GPU register/AXI access hangs the bus | Patch 0001 dumps and clears it like the vendor; stage 1 dump says if it is set |
| R5 | mt6315 .shutdown hook writes TOP2_ELR7 on usid 7 at reboot/poweroff; vendor behaviour on RP4 unknown | Watch stage-1 reboot and poweroff; if odd, drop .shutdown for usid 7 |
| R6 | 550 mV too low for this unit at 350 MHz (stock adds PTPOD/aging margins at runtime) or mfgpll not at 350 MHz | Stage 2 checks "clock rate =" first; fallback 600 mV (seg-2 value, still < the 800 mV max) by editing the two vbuck1 lines |
| R7 | vsram_others voltage write at boot affects another SRAM | Only consumer in stock DT is gpufreq and it is off at idle (G9) |
| R8 | G77 r0p1 errata not handled: TTRX_3485 dummy-job WA flagged but not implemented; compiler-side TTRX errata absent from Mesa | Possible rare GPU hangs/misrender; panfrost job timeout recovers; collect dmesg |
| R9 | Reading MFG registers with MFG off hangs the bus: e.g. debugfs clk_summary queries the mfgcfg_bg3d gate (0x13fbf000) | Stage 1: no clk_summary; read only clk_rate of mfg_sel/mfgpll |
| R10 | No KMS driver for the panel yet: simplefb has no DRM; simpledrm is not a Mesa kmsro target, so on-screen GL may fall back to kms_swrast | Stage 3 starts headless (render node); on-screen via simpledrm + MESA_LOADER_DRIVER_OVERRIDE=kmsro is a test, not a claim (UNK) |
| R11 | Mesa tree built against trixie libs; a rootfs from another suite breaks it | Rootfs is trixie (same as the VM) |
| R12 | 350 MHz only (no devfreq/voltage scaling): ~40% of 886 MHz | Done on rp4pro-gpu-dvfs, 350-836 MHz: section 7 |

## 5. Staged test plan (each stage = owner's go-ahead first; flashing per device-safety rules)

### Stage 1: SPMI read-only probe (commit 0002, f10a0596b)
Image: /Volumes/rp4build/out-gpu/artifacts/Image-stage1-f10a0596b.gz (patches 0001+0002, mali
still disabled, release 7.3.4-rp4pro-gf10a0596bb26; embedded DTB rp4pro-board-stage1.dtb).
Package it with the first-boot agent's mkbootimg/initramfs recipe; no modules needed.
Read (all read-only):
```sh
dmesg | grep -iE "spmi|mt6315|pmif|mtcmos|PWR_STATUS|MFG[0-6]_PWR|bus prot"
mount -t debugfs none /sys/kernel/debug 2>/dev/null
cat /sys/kernel/debug/regulator/regulator_summary
for r in /sys/class/regulator/regulator.*; do echo $r $(cat $r/name $r/microvolts $r/state 2>/dev/null); done
ls /sys/bus/spmi/devices/          # expect 0-07 only
cat /sys/kernel/debug/clk/mfg_sel/clk_rate /sys/kernel/debug/clk/mfgpll/clk_rate
# optional, after the above worked: full MT6315 usid-7 register dump (SPMI reads only)
cat /sys/kernel/debug/regmap/0-07/registers > /tmp/mt6315-7.txt
```
Pass: SPMI/MT6315 probe without errors or SError; 7_vbuck1 readable; vbuck3 voltage plausible for
LL (stock 718750 uV under Android load); vbuck4 ~750000; CPUs, console and display unchanged;
reboot and poweroff behave (R5). Record: 7_vbuck1 on/off + uV at kernel entry, MFG0-6 PWR_CON,
PWR_STATUS bits 2-8, bus-protect EN/STA, mfg_sel/mfgpll rate (expect ~350 MHz).
Stop if: any SError/hang during SPMI probe, any CPU instability, display glitch.

### Stage 2: GPU power-on + panfrost probe (HEAD 9b3a3639d)
Image: /Volumes/rp4build/out-gpu/artifacts/Image-stage2-9b3a3639d.gz (release
7.3.4-rp4pro-g9b3a3639d7c0); modules: /Volumes/rp4build/out-gpu/modroot/lib/modules/
7.3.4-rp4pro-g9b3a3639d7c0 (copy into the rootfs/initramfs: panfrost.ko, gpu-sched.ko,
drm_shmem_helper.ko + modules.*). Checksums: artifacts/SHA256SUMS.
Boot (panfrost is a module, nothing GPU-side runs at boot). Check regulator_summary: 7_vbuck1
550000, vsram_others 750000. Then over the console:
```sh
modprobe panfrost
dmesg | grep -iE "panfrost|mali|GPU rails|mtcmos|bus prot|MFG AXI"
ls -l /dev/dri/
```
Expect: "GPU rails before/on: vgpu 550000 uV, vsram 750000 uV", "clock rate = ~350000000",
"chopin MFG AXI/CG configured", "mali-g77 id 0x9080 major 0x0 minor 0x1", "shader_present=0x660067"
(or another 9-core mask), "[drm] Initialized panfrost", /dev/dri/renderD128.
Stop if modprobe hangs: reboot, compare the MFG/bus-prot dump in pstore; retry once with
vbuck1 at 600000 (R6). Display must keep running after modprobe.

### Stage 3: userspace (Mesa tree + rootfs)
```sh
. /opt/mesa-g77/env.sh
eglinfo -B                         # surfaceless/device sections: expect "Mali-G77 (Panfrost)", GLES 3.1
# headless benchmark: Weston headless with the GL renderer on the render node
weston --backend=headless --renderer=gl --width=750 --height=1334 --socket=wl-g77 &
WAYLAND_DISPLAY=wl-g77 glmark2-es2-wayland -s 750x1334
# on-screen, needs simpledrm (other agent's kernel) - experimental (R10)
MESA_LOADER_DRIVER_OVERRIDE=kmsro kmscube -D /dev/dri/card0
MESA_LOADER_DRIVER_OVERRIDE=kmsro glmark2-es2-drm
```
Reference: chopin glmark2-es2-wayland 800x600 = 1919 at 350 MHz (linux-paths.md B5).
Watch dmesg for "job timeout"/MMU faults (R8).

## 6. Build reproduction (VM "debian")
```sh
# kernel
cd /Volumes/rp4build/wt-gpu
make O=/Volumes/rp4build/out-gpu rp4pro_defconfig
make O=/Volumes/rp4build/out-gpu -j11 Image.gz modules mediatek/mt6893-retroid-rp4pro.dtb
make O=/Volumes/rp4build/out-gpu modules_install INSTALL_MOD_PATH=/Volumes/rp4build/out-gpu/modroot
# Mesa: meson setup as in section 3, then
ninja -C /Volumes/rp4build/mesa-build && DESTDIR=/Volumes/rp4build/mesa-out ninja -C /Volumes/rp4build/mesa-build install
```
The boot image itself (mkbootimg, initramfs) is the first-boot agent's recipe
(research/first-boot.md); this branch only changes Image.gz (embedded DTB) and modules.

## 7. DVFS (branch rp4pro-gpu-dvfs, for image 12)

Written 2026-12-02. No device commands. Worktree /Volumes/rp4build/wt-gpu, branch
`rp4pro-gpu-dvfs` from rp4pro-boot bd4a4e5a9 (image 10: panfrost fixed 350 MHz, 7_vbuck1
600 mV, vsram_others 750 mV). Patches: kernel/gpu/0005 (panfrost), 0006 (DT).
Owner decision 2026-12-02: no overclock work; cap at the stock maximum.

### Findings

| ID | Tag | Finding | Source |
|---|---|---|---|
| G25 | OBS | Stock fw 167 kernel holds two 41-entry GPU tables {kHz, vgpu 10 uV, vsram 10 uV, postdiv enum, aging 10 uV} at kernel.img 0x18682b0 and 0x18685e4, identical to the vendor g_opp_table_segment_1 / _2. They differ only at idx 25-40 (654-350 MHz), where table 2 is 6.25-50 mV higher (350 MHz: 550 vs 600 mV). vsram = 750 mV up to 836 MHz, = vgpu above | boot_a.bin kernel, python dump; TALIH mtk_gpufreq_internal_plat.h:343-428 |
| G26 | OBS | "segment_id: 1" (G15) is MT6891_SEGMENT, the SoC SKU from spare efuse 0x10, NOT the OPP table. The stock kernel caps that SKU at OPP 8 = **836 MHz**: __mt_gpufreq_init_table stores (segment_id == 1) and sets g_segment_max_opp_idx = 8 (kernel.img 0x61fa54-0x61fbac: `cmp w8,1` ... `mov w8,8; csel w3,w8,wzr,ne; str w3,[..0x418]`); requests are shifted by it (target = request + 8) | stock kernel disasm (r2); TALIH mtk_gpufreq_plat.c:3111-3118, 616 |
| G27 | DER | So stock High mode ("custom_boost_gpu_freq 0", P1/perf-modes) runs this unit at 836 MHz, not 886 (INF: GED's index goes through mt_gpufreq_target's +8 shift, so the Normal/Performance floors may also sit 8 steps lower; UNK). 886 MHz (idx 0-7) is the MT6893 SKU's range and was never run by stock on this unit | G26 |
| G28 | EXT | Table choice = efuse FAB_INFO4[1:0] (== 2 -> table 2, else table 1); never logged on this unit (UNK) | TALIH mtk_gpufreq_plat.c:1826-1838 |
| G29 | EXT | Aging: with g_aging_enable (1 at vendor init) stock runs vgpu = table - aging (6.25 mV <= 512 MHz, 12.5 mV 532-705, 18.75 mV >= 715), vsram re-derived; then PTPOD/EEM rewrites the table at runtime (mostly down, can raise at low temperature) | TALIH mtk_gpufreq_plat.c:1242-1265, 3698 |
| G30 | EXT | Vendor clock switch: mfg_sel -> sub parent, write MFGPLL_CON1 (bit31 PCW_CHG, [26:24] postdiv, [21:0] pcw), udelay 20, mfg_sel -> mfgpll; postdiv /8 for 350-370, /4 for 390-886. Voltage order: rising vsram then vgpu, falling vgpu then vsram; settle delta/12.5 mV/us (rising) or delta/5 mV/us (falling) + 9 us | TALIH mtk_gpufreq_plat.c:2640-2700, 2719-2760, 2877-2893 |
| G31 | DER | Mainline clk-pll (mfgpll at 0x268, pcw/postdiv at 0x26c, 22-bit pcw, 8 integer bits, fmin 1500 MHz) picks the smallest postdiv with VCO >= 1500: /8 for 350, /4 for 390-715, /2 for 755-836 (VCO 1510-1672 MHz). Vendor uses /4 there; its own POSDIV_4_MIN_FREQ 375 MHz implies VCO >= 1500 MHz is in spec. Rates: 349999847, 390000000, ... 835999816 Hz | clk-mt6893-apmixedsys.c:16-35, 73; clk-pll.c mtk_pll_calc_values |
| G32 | OBS | All needed options are already in the image 10/11 config: PM_DEVFREQ, DEVFREQ_GOV_SIMPLE_ONDEMAND, DEVFREQ_THERMAL, PM_OPP, ENERGY_MODEL, THERMAL_GOV_STEP_WISE (default) | out-rp4pro/obj-drm-gpu/.config |

### OPP table (mt6893-retroid-rp4pro-gpu.dtsi)

Voltage = stock signoff value, the higher of the two tables (G28 unknown). Margin vs stock:
stock asks table - aging (G29) before PTPOD, so these sit +6.25 / +12.5 / +18.75 mV above it; PTPOD
is not run here, so a unit whose PTPOD would RAISE a step (cold) has only that aging margin.
350 MHz keeps image 10's proven 600 mV.

| MHz | stock idx | vgpu mV | vsram mV | postdiv (mainline) | note |
|---|---|---|---|---|---|
| 350 | 40 | 600 | 750 | 8 | boot clock (preloader 349.9) |
| 390 | 38 | 606.25 | 750 | 4 | |
| 451 | 35 | 618.75 | 750 | 4 | |
| 492 | 33 | 625 | 750 | 4 | stock Normal floor |
| 553 | 30 | 631.25 | 750 | 4 | |
| 614 | 27 | 643.75 | 750 | 4 | |
| 675 | 24 | 650 | 750 | 4 | stock Performance floor, signoff |
| 715 | 20 | 675 | 750 | 4 | |
| 755 | 16 | 700 | 750 | 2 | |
| 795 | 12 | 725 | 750 | 2 | |
| 836 | 8 | 750 | 750 | 2 | signoff; stock max for this SKU (G26) |

Rails: 7_vbuck1 regulator range 600-750 mV (floor = boot OPP, so the rail is never under the
350 MHz voltage when panfrost enables it; ceiling = top OPP, nothing can go higher).
vsram_others fixed 750 mV (every OPP has 750), vsram - vgpu = 0..150 mV.

### Driver (0005)

- panfrost_devfreq.c: on MT6893 with mali-supply + sram-supply + operating-points-v2,
  devm_pm_opp_set_config() with both supplies, config_regulators = vendor order/settle (G30) and
  a -100..+300 mV check per OPP, config_clks = chopin park/relock (mfg_sel -> clk26m, set mfgpll,
  mfg_sel -> mfgpll; skipped if mfgpll already within 1 MHz). OPP core order: voltage before the
  clock going up, after it going down. Governor simple_ondemand (panfrost default, 50 ms poll,
  upthreshold 45, downdifferential 5). devfreq cooling device registered as on other SoCs.
- Why not regulator-coupled: the two rails sit on different PMICs (MT6315 SPMI, MT6359 PWRAP);
  the mediatek coupler only matches mt8183/8186/8192/8195, and vsram is constant here anyway.
- panfrost_device.c: chopin_gpu_set_rate -> panfrost_mt6893_set_rate (exported); the
  core_clk_rate knob now returns -EBUSY when mali-supply is in DT or devfreq runs (before, it
  could set up to 900 MHz with the voltage fixed).
- Chopin (no mali-supply) unchanged.

### Thermal (0006)

gpu0-thermal / gpu1-thermal (LVTS AP GPU0/GPU1, empty in mt6893.dtsi): fan active trips
50/60/70 C (same as big-core zones), passive 85 C -> `&mali` devfreq cooling (step_wise, one
OPP per 250 ms poll), hot 95 C, critical 110 C (orderly poweroff). mali has #cooling-cells = 2.

### Risks

| ID | Risk | Mitigation |
|---|---|---|
| R13 | A step is unstable on this unit without PTPOD (only the aging margin) | Per-step pinned soak below; on failure raise that row by 12.5 mV (stay <= 750 at 836, or raise the buck max too) |
| R14 | Park to 26 MHz while jobs run | Same path as vendor (vendor parks on univpll_d3); stall is ~20-50 us per switch |
| R15 | /2 postdiv at 755-836 differs from vendor /4 (G31) | VCO 1510-1672 within vendor's >=1500 MHz; watch the 755+ steps first; fallback: per-PLL fmin in clk-mt6893-apmixedsys |
| R16 | mfgpll relock with mfg_sel unprepared parent -> PLL power-cycle | clk core re-prepares mfgpll on the switch back; same as chopin knob path |
| R17 | Passive cooling never reached in practice (fan holds < 85 C) | Fine; recipe reads both zones and the cdev state |

### On-device test recipe (owner go-ahead first; flashing per device-safety rules)

Focus: stability per step (sustained load) and thermals at the top step. Over the ACM/SSH shell:

```sh
modprobe panfrost                                    # image 11+ /init already does this
dmesg | grep -iE "panfrost|GPU DVFS|GPU rails|OPP|devfreq"
# expect "GPU DVFS: vgpu 600000 uV, vsram 750000 uV", no "OPP not supported" for 350-836
D=/sys/class/devfreq/13000000.mali
cat $D/available_frequencies $D/governor $D/cur_freq     # 11 rates, simple_ondemand, 350000000
cat /sys/kernel/debug/clk/mfgpll/clk_rate /sys/kernel/debug/clk/mfg_sel/clk_rate   # NOT clk_summary (R9)
for z in /sys/class/thermal/thermal_zone*; do echo $z $(cat $z/type); done | grep -E "gpu|cpu-big0"
for c in /sys/class/thermal/cooling_device*; do echo $c $(cat $c/type) $(cat $c/cur_state)/$(cat $c/max_state); done
# GPU cdev type "devfreq-13000000.mali" (0 = no limit, 10 = 350 MHz); fan "pwm-fan" 0..3
```

Logger (run in a second shell, writes /tmp/gpu-soak.log):
```sh
GZ0=$(grep -l gpu0-thermal /sys/class/thermal/thermal_zone*/type | xargs dirname)
GZ1=$(grep -l gpu1-thermal /sys/class/thermal/thermal_zone*/type | xargs dirname)
CD=$(grep -l devfreq-13000000.mali /sys/class/thermal/cooling_device*/type | xargs dirname)
FAN=$(grep -l pwm-fan /sys/class/thermal/cooling_device*/type | xargs dirname)
V=$(grep -l 7_vbuck1 /sys/class/regulator/*/name | xargs dirname)
while :; do echo "$(date +%T) f=$(cat $D/cur_freq) gpu0=$(cat $GZ0/temp) gpu1=$(cat $GZ1/temp) \
cdev=$(cat $CD/cur_state) fan=$(cat $FAN/cur_state) vgpu=$(cat $V/microvolts)"; sleep 5; done | tee /tmp/gpu-soak.log
```

Per step (ascending; pin = min and max equal; going up write max first, going down min first):
```sh
. /opt/mesa-g77/env.sh
for F in 350000000 390000000 451000000 492000000 553000000 614000000 675000000 \
         715000000 755000000 795000000 836000000; do
  echo $F > $D/max_freq; echo $F > $D/min_freq
  sleep 1; echo "== $F cur=$(cat $D/cur_freq) mfgpll=$(cat /sys/kernel/debug/clk/mfgpll/clk_rate) \
vgpu=$(cat $V/microvolts)"
  glmark2-es2-drm --off-screen 2>&1 | grep -E "Score|error"           # full run, score per step
  timeout 600 glmark2-es2-drm --off-screen --run-forever -b terrain >/dev/null 2>&1   # 10 min soak
  dmesg | grep -iE "job timeout|mmu fault|gpu fault|panfrost.*(error|reset)" && break
done
```
Then at 836 MHz: 30 min of the heaviest real load (RetroArch GLES core, e.g. flycast/ppsspp, or
glmark2 terrain), watching the logger. Release: `echo 350000000 > $D/min_freq; echo 836000000 >
$D/max_freq` and check $D/trans_stat moves both ways under a game and idles at 350.

Record per step: glmark2 score, vgpu uV (= table), mfgpll rate, max gpu0/gpu1 temp, fan state.
Pass: no job timeouts/MMU faults/hangs, display alive, scores rising with clock, vgpu matching the
table. At 836: temps settle below the 85 C passive trip with the fan at state 2-3, or the
passive trip engages (cdev > 0, cur_freq drops) and holds the zone near 85 C without reaching
95 C. Stop/back off: any fault at a step -> keep max_freq one step below and note it; a hang ->
reboot, next image raises that row +12.5 mV. Stock-mode mapping on mainline (min_freq): Normal
492 MHz, Performance 675 MHz, High 836 MHz (G26/G27).

### Later: above 836 MHz (parked by owner)

Stock MT6893-SKU rows 848-886 MHz need vgpu 762.5-800 mV and vsram = vgpu: add the rows and
raise 7_vbuck1 and vsram_others regulator-max-microvolt (buck hardware ceiling 1.19375 V, vendor
VGPU_MAX_VOLT; vsram_others 1.29375 V); not done, new ground for this SKU (G26).

## 8. Run 12 job timeout (js=1, status 0x8) - analysis

Written 2026-12-02, no device commands. Branch `rp4pro-dma` (wt-dma) on 67ebb1be5.
Patch: kernel/gpu/0007 (diagnostics only). The full dmesg line of run 12 was not captured
(only js/config/status/js_state were relayed); int_rawstat, fault, addr, jc are needed.

| ID | Tag | Finding | Source |
|---|---|---|---|
| G33 | DER | config 0x7b01 = AS 1, thread pri 8, start+end flush clean/invalidate, flush reduction: a normal userspace job. js 1 = vertex/tiler/compute slot | panfrost_job.c (cfg), panfrost_regs.h |
| G34 | DER | JS_STATUS 0x08 = ACTIVE: the job was still running 500 ms (JOB_TIMEOUT_MS) after it reached the hardware. Not a missed IRQ that synchronize_irq could catch (no "unexpectedly high interrupt latency") | panfrost_job.c:26, 768-790 |
| G35 | OBS | js_state in that line is JOB_INT_JS_STATE, latched at the last JOB_INT_CLEAR (driver comment), not the live slot state; its 0x0 says nothing about the hang | panfrost_job.c:552-566 |
| G36 | DER | "BO has no sgt" = a growable heap BO (tiler heap keeps pages in bo->sgts): consistent with a tiler job on js 1. The devcoredump is still written (registers + other BOs) | panfrost_dump.c:196-240 |
| G37 | DER | Not caused by M23: the mediatek-drm swiotlb failure is a failed wlroots import on another device; it never creates a panfrost job. Implicit fences from mediatek BOs are waited on by drm_sched BEFORE submission, and the 500 ms timer only runs after run_job | display-bringup.md S5/S6; drm_sched |
| G38 | DER | Not the timeout length: an N64 frame is ~16 ms; 500 ms is 30x that at 350 MHz | M27 |
| G39 | OBS | No power domains on mali (num_pm_domains 0, MFG MTCMOS held on by chopin hooks + pd_ignore_unused); runtime suspend after 50 ms idle only powers cores off by GPU register and soft-resets on resume (panfrost_device_reset), like the probe workaround for the "first job never runs" issue | panfrost_drv.c:1145-1150, 1002; panfrost_device.c:603-611, 764-820 |
| G40 | INF | Candidates, unranked: (a) MMU stall on a heap-grow fault (would normally log "Unhandled page fault" or a fault in the line), (b) the first-job-after-reset JM quirk seen at probe recurring after a runtime resume (rare during a game: frames < 50 ms apart), (c) the page-table format: MT6893 uses legacy ARM_MALI_LPAE, while upstream forces AARCH64_4K on the other Valhall MediaTek parts (mt8188/mt8192/mt8370 have GPU_QUIRK_FORCE_AARCH64_PGTABLE, G77 has HW_FEATURE_AARCH64_MMU), (d) a genuine Mesa/G77 shader hang | panfrost_mmu.c:786-795; panfrost_drv.c:1142-1168 |

Diagnostics added (60ea7f209, kernel/gpu/0007): on a timeout a second line
`timeout state: gpu_status shader_ready tiler_ready l2_ready shader_pwrtrans mmu_rawstat as
as_status as_faultstatus clk rpm_usage` (live values). Reading it:
- shader_ready/l2_ready 0 or shader_pwrtrans != 0 -> power (b-like or MFG); as_faultstatus != 0 or
  mmu_rawstat bit for the AS -> MMU (a); everything ready, no fault, clk 350 MHz -> (c)/(d).
- The dump line now names the BO as heap/unpopulated at info level.
- Grab /sys/class/devcoredump/devcd*/data right after (tools/dma-gpu-diag.sh saves it); Mesa
  src/panfrost/tools/panfrostdump decodes it.

Next if it recurs: a test image with GPU_QUIRK_FORCE_AARCH64_PGTABLE in mediatek_mt6893_data
(one line) for (c); `echo -1 > .../13000000.mali/power/autosuspend_delay_ms` at runtime rules
(b) in or out without a new kernel. No fix is claimed for the timeout yet (one event in 12).

## 9. Run 13 PPSSPP GPU faults and wedge - decode, hypotheses, image 15g

Written 2026-12-03, no device commands. Inputs: research/captures/run13/panfrost-fault-first80.txt,
panfrost-fault-psp.txt (run 13a: GTA VCS, 960x544, devfreq up to 836 MHz, first event at 493 s),
hang2-first-faults.txt + hang2-console-ramoops-tail.txt (run 13b: max_freq 553 from boot, pstore tail
560-841 s). Vendor source: kbase r32p1 = the stock driver (stock config MTK_GPU_VERSION="mali valhall
r32p1"), TALPAD-BOOM-Developers/TALIH-PD2-Kernel branch susfs+resukisu,
drivers/gpu/mediatek/gpu_mali/mali_valhall/mali-r32p1/drivers/gpu/arm/midgard/ (fetched 2026-12-03).
Kernel branch `rp4pro-gpu15` (worktree /Volumes/rp4build/wt-gpu15) on rp4pro-boot14 8fcddddac.
Patches kernel/gpu/0008-0011.

### Decode (fields as panfrost reads them: [7:0] exception, [9:8] access 0 atomic/1 exec/2 read/3 write, bit 10 decoder fault, [31:16] source id)

| as_faultstatus | exception | access | source id |
|---|---|---|---|
| 0x660003c2 | 0xC2 TRANSLATION_FAULT level 2 | WRITE | 0x6600 |
| 0x0a6002c2 | 0xC2 level 2 | READ | 0x0a60 |
| 0x0a6002c0 | 0xC0 level 0 | READ | 0x0a60 |
| 0x00a003c3, 0x2aa003c3, 0x0ca003c3 | 0xC3 level 3 | WRITE | 0x00a0, 0x2aa0, 0x0ca0 |
| 0x226002c1 | 0xC1 level 1 | READ | 0x2260 |
| 0x007002c0, 0x046002c0, 0x046002c2 | 0xC0 / 0xC2 | READ | 0x0070, 0x0460 |

| ID | Tag | Finding | Source |
|---|---|---|---|
| G41 | OBS | Every MMU fault is a TRANSLATION_FAULT (0xC0-0xC3); no permission, access-flag, address-size or TRANSTAB_BUS fault; bit 10 clear in all | captures above |
| G42 | DER | Source ids are many different values (0x0070 ... 0x6600): many GPU units/cores fault, not one block. The unit map of the source id is UNK (not public) | G41 |
| G43 | OBS | Job status codes: 0x08 ACTIVE (still running at the 500 ms timeout), 0x48 JOB_BUS_FAULT, 0x51 INSTR_INVALID_ENC, 0x58 DATA_INVALID_FAULT, plus IMPRECISE_FAULT; gpu_rawstat 0x600 = POWER_CHANGED + POWER_CHANGED_ALL (normal); all cores, tiler and L2 ready in every timeout line; clk 835999817 in run 13a | captures |
| G44 | OBS | Faulting VAs include 0x0000FFFFD3807200 (an AArch64 user-space CPU address), 0x900000000 (above panfrost's 32 MB-4 GB VA window) and 0x0: the GPU dereferenced garbage pointers, i.e. it read corrupted descriptors | first80 494.08/495.13, psp 542.04 |
| G45 | OBS | "matching BO is not heap type (GPU VA = 10200000 / 10a00000 / 10600000 / a200000 / 135df000)": translation faults INSIDE non-heap BOs, which panfrost maps completely at open time. The driver believes these VAs are mapped while the GPU's walk found no entry | panfrost_mmu.c map_fault_addr WARN; captures |
| G46 | OBS | At the very first event (493.44 s) the soft reset already timed out ("attempting hard reset"): the GPU could not drain its AXI transactions, before any reset-path problem could exist | first80 493.53 |
| G47 | OBS | Run 13b (553 MHz cap): 560-841 s only "AS_ACTIVE bit stuck" and "gpu soft reset timed out, attempting hard reset" every 100-200 ms until the console died | hang2-console-ramoops-tail.txt |
| G48 | DER | AS_ACTIVE never clearing after hard resets = the MMU (or the L2/AXI below it) has a transaction outstanding on the SoC side that never completes. A Mali hard reset does not reset the MFG async bridge/AXI, so nothing panfrost does can recover; reboot is the only exit (matches "clean reboot recovers") | G46, G47, panfrost_gpu.c soft_reset |
| G49 | DER | Why the console died: wait_ready() busy-waits 100 ms in atomic context under as_lock (readl_relaxed_poll_timeout_atomic) for every MMU command; the reset worker, the scheduler and every map/unmap ioctl each hit it, so CPUs spin in atomic context back to back. Plus possible kernel memory corruption by stray GPU writes (G50) | panfrost_mmu.c wait_ready |
| G50 | INF | A GPU that walks wrong translations reads and writes physical pages it does not own: garbage shaders/descriptors (G43/G44), and writes into pages since reused by the kernel or other processes; an access that lands in a protected region (EMI MPU / secure world) may never be answered, which is the stuck AXI of G46-G48 | G41-G48 |
| G51 | EXT | The stock driver (kbase r32p1) has only the AArch64 MMU mode (mmu/mali_kbase_mmu_mode_aarch64.c, no LPAE mode file); it programs TRANSCFG PTW_MEMATTR write-back + read-allocate, PTW shareability only when coherent | mali_kbase_mmu_hw_direct.c:163-205 |
| G52 | OBS | Our panfrost runs MT6893 in the legacy Mali LPAE format (mediatek_mt6893_data had no GPU_QUIRK_FORCE_AARCH64_PGTABLE); upstream switched MT8188 and MT8192 (Valhall-JM G57) to AARCH64_4K because MT8188 "constantly faults due to the actual Panfrost cache configuration" (Ariel D'Alessandro, v3 cover letter, lkml 2503.2/01342) | panfrost_drv.c, panfrost_mmu.c:786 |
| G53 | EXT | kbase r32p1 tTRx r0p1 issue list: 9435, TSIX_2033, TTRX_1337, TTRX_2968_TTRX_3162, TTRX_3076, TTRX_921, TTRX_3414, GPU2017_1336, TTRX_3083, TTRX_3470, TTRX_3464, TTRX_3485. Panfrost's G77 list has only TTRX_2968_TTRX_3162, TTRX_3076, TTRX_3485 | mali_base_hwconfig_issues.h:357-371; panfrost_issues.h:279-287 |
| G54 | EXT | GPU2017_1336 (erratum 1485982): stock WA1 = L2 always on while the GPU is powered (CONFIG_MALI_HW_ERRATA_1485982_USE_CLOCK_ALTERNATIVE not in the stock config); WA3 = slow the GPU clock around L2 power transitions. TTRX_921 = L2 flush before shader cores power off | mali_kbase_pm_backend.c:203-224; mali_kbase_pm_driver.c:1583 |
| G55 | OBS | Panfrost powers the L2 off at every runtime suspend (autosuspend 50 ms) and on at every resume/reset (soft reset + panfrost_gpu_power_on), at whatever OPP devfreq is on; no clock slow-down, no L2 always-on | panfrost_device.c runtime_suspend/resume, panfrost_gpu.c power_on/off |
| G56 | OBS | Coherency matches stock: neither the stock nor our mali node has dma-coherent, so COHERENCY_NONE and non-coherent io-pgtable walks with cache maintenance. Stock interrupt numbers (GPU 0x16a, MMU 0x16b, JOB 0x16c) match ours | device-snapshot/live.dts:7028-7035; mt6893.dtsi mali |
| G57 | DER | "using only 1st core group (0 cores from 0)" at probe is benign: pm_runtime_get_sync() (moved before panfrost_gpu_init by our tree) runs the resume reset before the features are read, so l2_present is still 0 then; later power-ons use the real masks (shader_ready 0x660067 = all 9 cores) | panfrost_device.c init order, panfrost_gpu.c get_core_mask |
| G58 | UNK | What the wedged run-13a faults after killing PPSSPP belonged to: sway or the kiosk RetroArch (their own BOs corrupted by stray writes, which would persist until they restart) or broken GPU state. 0010 prints the owner | |

### Hypotheses (ranked)

1. **Legacy page table format on Valhall (H1, most likely).** The GPU walks stale or misread page tables:
   translation faults on mapped VAs (G45), garbage pointers (G44), stray accesses that end in a stuck AXI
   (G46-G48). Stock never uses this format (G51); upstream fixed the same symptom on the G57 parts (G52).
   Fix: 0008 (AArch64 4K by default, `panfrost.legacy_pgtable` to compare). Discriminator: 0010's
   "CPU page table MAPS it" on a translation fault.
2. **L2 power transitions at full clock, GPU2017-1336 (H2).** Unhandled erratum on this silicon (G53-G55);
   every 50 ms idle gap cycles the L2 at the current OPP. Explains "GPU state broken" outcomes. Fix: 0011
   (park on 26 MHz around L2 transitions, `panfrost.l2_slow_pwr`); runtime equivalent of stock WA1 on image
   14: `power/control=on` (no runtime suspend, L2 stays on).
3. **Clock switching under load (H3).** devfreq parks mfg_sel on 26 MHz and relocks mfgpll while jobs run
   (R14), /2 postdiv above 715 (R15). The 553 cap still switches 350-553. Test: min=max pinning.
4. **Voltage without PTPOD (H4).** 553 MHz runs at 631.25 mV (G25-G29 margins). 13b at 553 failed too.
   Test: pinned 350 (600 mV, +50 mV over table 1) vs pinned 836 (750 mV signoff).
5. **Mesa G77 gap (H5).** The fork only adds a model line with G57 rates. A compiler/ISA gap would fault
   deterministically from the first frames, not after 8 min, and would not stall the AXI; the lower-left
   block corruption before the faults could still be Mesa (or early stray writes). Test: PAN_MESA_DEBUG=sync.
6. **MFG wrapper config (H6, UNK).** chopin_mfg_axi_config() enables MEM clock gating, stops the AXI
   free-run clocks and enables the Q-channel at probe (vendor order). A Q-channel/CG handshake losing an
   AXI transaction would also give G46-G48. 0009 dumps those registers on the first wedge; if 15g still
   wedges with H1-H4 excluded, next image makes that config switchable.

Why it stays broken after the job is killed: run 13b = AXI stuck (G48), unrecoverable by any Mali reset;
run 13a = GPU still running jobs but faulting, so either corrupted client memory (G58) or GPU state; 0010
and "restart the kiosk" (test T6) separate the two.

### Image 15g (diagnostic + fix candidate)

Branch rp4pro-gpu15 = rp4pro-boot14 + 4 panfrost commits (kernel/gpu/0008-0011); marker stays firstboot14,
release 7.3.4-rp4pro-g95463f31c268. Built: /Volumes/rp4build/out-rp4pro/boot-rp4pro-15g.img sha256 47760a54dea6fcd623db5e4d591083d80a52088d8bb9195e9fa7352cdad628ff (header check pass). Not flashed. Build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build15g.sh`,
pack: `cd /Volumes/rp4build/out-rp4pro && orb -m debian bash -c './pack14.sh 15g obj-15g initramfs-15g.cpio'`.

| # | commit | what | runtime switch (0644) |
|---|---|---|---|
| 0008 | mt6893 AArch64 page tables (H1) | GPU_QUIRK_FORCE_AARCH64_PGTABLE for mt6893; logs "new contexts use ... page tables" | /sys/module/panfrost/parameters/legacy_pgtable (1 = old format for clients started afterwards) |
| 0009 | wedge guard | 1st soft reset timeout and 1st AS_ACTIVE stuck dump GPU/AS/JS/MFG registers ("wedge state"); after 3 soft reset timeouts in a row: "GPU WEDGED", no more resets, MMU waits return -EIO at once, jobs fail -EIO, system stays usable | - |
| 0010 | fault owner + CPU page-table check | "fault ASn VA ... owner comm[pid], CPU page table MAPS it / has no entry, legacy/AArch64 page tables"; timeout line ends owner=comm[pid] | - |
| 0011 | GPU2017-1336 WA3 (H2) | mfg_sel parked on 26 MHz around soft reset + L2 power-on and around the runtime-suspend power-off, under the devfreq lock | /sys/module/panfrost/parameters/l2_slow_pwr (0 = off) |

### Test plan

Common: capture before every test `dmesg -C`; afterwards
`dmesg | grep -aE 'panfrost|mali' > /root/t<N>.txt` and `cp -r /sys/class/devcoredump/devcd*/data /root/ 2>/dev/null`.
D=/sys/class/devfreq/13000000.mali, P=/sys/bus/platform/devices/13000000.mali/power. Load = GTA VCS in-game
(the run-13 save) for 15 min or until the first fault. Stop a test at the first "gpu sched timeout" /
"Unhandled Page fault" and reboot before the next (a wedged GPU poisons the next test). Image 14 has the
watchdog + panic=10, so a hang reboots by itself; read /sys/fs/pstore first after it.

On image 14 (no new kernel, runtime toggles only), one per boot:
- T1 baseline repeat: no toggles (expect the fault in < 10 min; gives the image-14 baseline).
- T2 no runtime PM (H2, stock WA1 equivalent): `echo on > $P/control` (or `echo -1 > $P/autosuspend_delay_ms`) before
  starting the game. Pass = 15 min clean.
- T3 fixed clock (H3): `echo 553000000 > $D/max_freq; echo 553000000 > $D/min_freq` (going down: min first,
  then max). Pass = clean while 13b failed at a 350-553 range.
- T4 voltage (H4): pinned 350 000 000 (both), then on another boot pinned 836 000 000 (both).
- T5 Mesa (H5): `PAN_MESA_DEBUG=sync` in the game's environment (the kiosk launcher env or `. /opt/mesa-g77/env.sh`
  shell); a fault then aborts with the failing job named. Optional `PAN_MESA_DEBUG=sync,nocrc,noafbc`.
  `PAN_MESA_DEBUG=nocache` is a provocation test for H1 (more BO free/re-map, faults sooner if H1).
- T6 after a wedge that still runs jobs (run 13a style): `systemctl restart rp4-kiosk` and count faults for 10 s
  (`dmesg | grep -c 'Unhandled Page fault'`): 0 = corrupted client memory, still faulting = GPU state.
- PPSSPP side (any image): rendering resolution 1x (native 480x272) lowers bandwidth; if the fault rate scales with
  it, that supports H1/H3 over H5.

On image 15g (flash only after the owner's go-ahead; fallback 14):
- T7 defaults (AArch64 + l2_slow_pwr=1): GTA VCS 30 min, then N64 regression (Mario Kart 64, 5 min) and
  glmark2-es2-wayland in sway. Check `dmesg | grep 'page tables'` says "AArch64 4K". Pass = 0 faults.
- T8 if T7 passes, A/B each change: `echo 0 > /sys/module/panfrost/parameters/l2_slow_pwr` (then GTA 15 min);
  next boot `echo 1 > /sys/module/panfrost/parameters/legacy_pgtable` and `systemctl restart rp4-kiosk`
  (new contexts only) - expect the faults back with legacy, and 0010 lines saying "CPU page table MAPS it".
- T9 if T7 still faults: read the 0010 lines (owner, MAPS/no entry) and the 0009 "wedge state" block (AS status,
  MFG regs), then combine with T2/T3 toggles on 15g to find the remaining factor (H3/H4/H6).

Commands to read the switches: `grep . /sys/module/panfrost/parameters/*`.

## 10. Image 16d: PPSSPP exits silently with AArch64 page tables; image 17 and the A/B plan

Written 2026-12-03, no device commands. Inputs: LOG 16d entries, captures/run16d-*, watchdog-pstore.md s7,
panfrost in rp4pro-boot16/17 (drivers/gpu/drm/panfrost), drivers/iommu/io-pgtable-arm.c.

### What is established and what is not

| ID | Tag | Finding | Source |
|---|---|---|---|
| G59 | OBS | gpu15 37ce05892 (l2_slow_pwr=1) freezes the SoC at probe; l2_slow_pwr=0 probes and runs sway + RetroArch menu with 0 faults, "new contexts use AArch64 4K page tables" | LOG 16d |
| G60 | OBS | GTA VCS (PPSSPP core, 960x544) exits twice during the intro FMV with no kernel line (no panfrost, segfault, OOM); the RetroArch log just stops. Image 13 (legacy format, otherwise older tree) played the same intro and reached gameplay at 53 fps | LOG 16d, LOG image 13 |
| G61 | DER | The "Panic#1" record read after the third run is the stale image-14 `sysrq c` record (watchdog-pstore.md W21-W23); no 16d boot ever reached pstore. So the third run's reset cause (panic, lockup/hung-task panic, or hard freeze + hardware watchdog) is UNKNOWN, and nothing so far shows the kernel or the GPU misbehaving in 16d | watchdog-pstore.md s7 |
| G62 | OBS | The AArch64 setup matches upstream MT8188/MT8192 and the stock kbase choices: ARM_64_LPAE_S1, ias = va_bits 48 (MMU_FEATURES 0x2830), oas = pa_bits 40, pgsize 4K/2M, TRANSCFG = ADRMODE_AARCH64_4K + INA_BITS(7) + PTW_MEMATTR_WB + PTW_RA (no PTW shareability, non-coherent), MEMATTR from the io-pgtable MAIR via mair_to_memattr(). Every BO is mapped with IOMMU_CACHE (panfrost_mmu.c:489, 711), so data uses the MAIR "cache" index -> INNER_OUTER_WB + explicit R/W allocate + SH_MIDGARD_INNER; PTEs carry SH_IS, AF, nG, AP_UNPRIV. No obvious value differs from what stock programs (G51) | panfrost_mmu.c:39-78, 242-263, 838-850 |
| G63 | DER | IO_PGTABLE_QUIRK_ARM_MTK_EXT/ARM_MTK_TTBR_EXT do not apply: they are for the MediaTek M4U (v7s / 35-bit TTBR), not for the Mali MMU, which takes a standard 40-bit TTBR. DRAM tops out below 2^34 | io-pgtable-arm.c, mt6893 memory map |
| G64 | OBS | Both formats share io-pgtable-arm: unmap frees a fully cleared table page at once (tlb_flush_walk is a no-op in panfrost), the GPU-side FLUSH_PT comes after the whole unmap, and is skipped when the GPU is runtime-suspended (resume does a soft reset, which drops TLBs and L2) | panfrost_mmu.c:400-436, 515-570; panfrost_device.c:857-883 |
| G65 | DER | The format changes how a STALE or GARBAGE walk ends: in the legacy Mali format most random words are not valid entries -> translation fault (run 13: faults "inside mapped BOs", G45); in AArch64 every word with bits[1:0]=0b11 is a valid table/page -> the GPU silently reads/writes the wrong physical page, no MMU fault. A silent process crash and later kernel corruption is exactly what that would look like. So "0 faults" in 16d is not proof that the run-13 problem is gone | G41-G50, ARM VMSAv8 descriptor format |
| G66 | INF | GPU2017-1336 is unmitigated again with l2_slow_pwr=0 (L2 powered off/on at every 50 ms autosuspend, at full clock). In AArch64 mode the page-table walker reads PTEs through the GPU L2 (PTW_MEMATTR_WB + RA), so an L2 corrupted by a bad power transition can now feed the walker as well as the data path | G54, G55, panfrost_mmu.c:256 |

### Hypotheses for the silent exit (ranked)

1. **Userspace exit we have not looked at (H10a).** RetroArch was started via sway/kiosk: Mesa writes errors to
   stderr (BO allocation failure, "panfrost_batch_submit failed", an abort()), PPSSPP installs its own SIGSEGV handler
   (fastmem) and a crash inside it can end without the kernel's "unhandled signal" line; abort() never prints in the
   kernel; v8 has no core dumps (Debian coredump conf, no systemd-coredump) and no oomd/earlyoom. Cheapest to settle:
   print-fatal-signals + stderr + exit status (T10.1).
2. **Silent stray GPU accesses with AArch64 tables (H10b, G65).** Same root cause as run 13 (the GPU walking
   stale or garbage translations), now invisible. Discriminator: legacy_pgtable=1 on the same image brings back
   translation faults and gameplay at ~53 fps (run-13 behaviour) instead of silent exits.
3. **GPU2017-1336 without a workaround (H10c, G66).** Discriminator: runtime PM off (`power/control=on`, stock WA1:
   L2 never powers down) with AArch64 tables.
4. **PTW through the L2 (H10d).** Image 17 adds `panfrost.ptw_uncached` (new contexts walk tables Non-cacheable,
   no read-allocate): if exits stop with it, the walker was reading stale/corrupt L2 lines.
5. **DVFS/voltage (H3/H4 of s9)** unchanged; pin the clock as in s9 T3/T4 only after 1-4.
6. **Lockup detectors turning a GPU stall into a panic (H10e).** 14+ panic on hung task (120 s), soft lockup (20 s)
   and hard lockup. A stuck panfrost wait or wait_ready() spin (G49) would now reboot instead of hanging; relax them
   during the A/B so the warning text reaches the live log.

### Image 17 (rp4pro-boot17, see handoff-integrator.md queue note)

Image `/Volumes/rp4build/out-rp4pro/boot-rp4pro-17.img` sha256 ed57c67f57b90bf8ddd7bffd4dd1c89ea7d317dd94a7b109a83e6bd89bb435ca (rel 7.3.4-rp4pro-g47f34af16111). 5c8305558 l2_slow_pwr default 0 (param kept, 0644); 47f34af16 ptw_uncached switch; f54c50af8 + ed6593b80 pstore
(plain-text 64 KiB crash records, attach log); /init v3 (v2 shell first + pstore tools + `usbnet ecmlog` live log).
Switches, all 0644, all apply to DRM files opened afterwards except l2_slow_pwr (next power transition):
`/sys/module/panfrost/parameters/{legacy_pgtable,ptw_uncached,l2_slow_pwr}`. Do NOT set l2_slow_pwr=1.

### Test plan (main session; one variant per boot; GTA VCS intro FMV is the trigger, 2 tries each)

Setup each boot (busybox console): `touch /tmp/hold` inside 15 s; `rp4-pstore-check mark` (watchdog-pstore.md s7);
`usbnet ecmlog`, start `python3 tools/acm/acmklog.py research/captures/run17/klog-<variant>.txt` on the Mac, then
`rp4-modules`, set the variant's switches, `netroot`. In Debian (acmlogin.py), before the kiosk starts RetroArch:
- restart the log pump: `setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' </dev/null >/dev/null 2>&1 &`
- `echo 1 > /proc/sys/kernel/print-fatal-signals` (fatal signals with registers in dmesg -> live log)
- `echo 0 > /proc/sys/kernel/hung_task_panic; echo 0 > /proc/sys/kernel/softlockup_panic` (warnings instead of a
  reboot; hard lockups still panic, the HW watchdog still resets a dead kernel)
- start the game with tools/acm/pspsoak.sh (pushed to the device; now launches RetroArch through /tmp/ra-psp.sh,
  which keeps stderr in /run/ra-psp.stderr and writes "rp4pro-test: retroarch (psp) exit N" to kmsg, N = 128+signal;
  it also sets print-fatal-signals and logs the panfrost switches in /root/pspsoak.log)
- after an exit: `journalctl -b -p warning --no-pager | tail -50`, `journalctl -b -u rp4-kiosk --no-pager | tail -50`,
  `tail -50 /run/ra-psp.stderr /run/ra-psp.log`, `dmesg | grep -aE 'panfrost|potentially unexpected fatal signal|rp4pro-test'`.

| T | switches (Debian, before RetroArch starts) | expect if... |
|---|---|---|
| T10.1 | none (AArch64, PTW WB, runtime PM on) = 16d repro | exit code / fatal-signal line / Mesa stderr names the failing layer (H10a). Exit 0 or a Mesa message = userspace path; SIGSEGV/SIGBUS with a PC in ppsspp_libretro.so or libgallium = memory corruption candidate |
| T10.2 | `echo 1 > /sys/module/panfrost/parameters/legacy_pgtable`, then `systemctl restart rp4-kiosk` | H10b: intro plays and game reaches gameplay, faults return after minutes as in run 13 |
| T10.3 | `echo on > /sys/bus/platform/devices/13000000.mali/power/control` (AArch64) | H10c: clean = L2 power cycling matters; then also try T10.3 + legacy_pgtable=1 for 15 min in-game (run-13 fault test with WA1) |
| T10.4 | `echo 1 > /sys/module/panfrost/parameters/ptw_uncached`, restart the kiosk (AArch64) | H10d: clean = walker/L2 path; expect lower GPU performance |
| T10.5 | if T10.2-T10.4 all still exit: `PAN_MESA_DEBUG=sync` in RetroArch's environment | a GPU fault then aborts with the job named (s9 T5) |

Stop rule: after any panfrost fault, wedge line or device reset, reboot before the next variant and read the
next boot's /tmp/pstore-summary.txt (now plain text) plus the klog file. Record per run: variant, time to exit,
exit status, last 20 klog lines.

## 11. Image 17 clean PSP run: permission fault at the DVFS ramp, fault storm; image 17g

Written 2026-12-03, no device commands. Inputs: research/captures/run17/klog-T10.1d-clean.txt (live kmsg from
seq 866 = 289 s), T10.1d-soak.txt (30 s samples), T10.1d-b.png; kernel rp4pro-boot17 (panfrost, io-pgtable-arm.c);
stock kbase r32p1 (TALIH-PD2-Kernel `susfs+resukisu`, .../mali-r32p1/drivers/gpu/arm/midgard: mmu/mali_kbase_mmu.c,
mmu/mali_kbase_mmu_hw_direct.c, mmu/backend/mali_kbase_mmu_jm.c, mmu/mali_kbase_mmu_mode_aarch64.c,
include/uapi/.../gpu/backend/mali_kbase_gpu_regmap_jm.h); Mesa tree /Volumes/rp4build/mesa-src 522df1c.
Kernel branch `rp4pro-gpu18` (worktree /Volumes/rp4build/wt-gpu18) on rp4pro-boot17 47f34af16; patches kernel/gpu/0012-0016.

### Timeline (klog seq/time, soak samples)

| time | event |
|---|---|
| 289 s | "T10.1d clean start" (19:41:51); soak samples 19:42:44-19:43:44: GPU 350 MHz, 0 faults |
| 403.6 s | rp4-test-keyboard input6 created (key presses: intro -> gameplay) |
| 414.326 | `fault AS2 VA 0xa7c3200 status 0x1cb: owner Main[866], CPU page table MAPS it (pa 0x18ac2f200)` |
| 414.431 | `AS_ACTIVE bit stuck (AS2 status 0x1)` = exactly the 100 ms wait_ready() timeout of panfrost_mmu_disable() (LOCK + FLUSH_MEM) issued by the fault handler while the faulting job was still active (JS0 status 0x08 in the wedge dump); wedge dump: core clk 835999817 Hz |
| 414.441 | soft reset timed out -> hard reset |
| 414.44-420 s+ | every ~0.5 s: translation faults (several on VAs the CPU table MAPS, incl. sway's AS), JOB_BUS_FAULT / DATA_INVALID_FAULT, sched timeouts; faults 120 at 19:44:14, 301, 484 |
| 19:44:14 sample | GPU 836 MHz (it ramped between the 19:43:44 sample, ~402 s, and the fault; the wedge dump proves 836 at 414.3 s) |

### Decode

`AS_FAULTSTATUS` = [7:0] exception, [9:8] access (0 atomic, 1 execute, 2 read, 3 write), bit 10 decoder fault
(panfrost prints "SLAVE FAULT" when clear), [31:16] source id. Exception 0xC0-0xC3 translation L0-L3, 0xC8-0xCB
permission L0-L3, 0xD8-0xDB access flag, 0xE0-0xE7 address size (in/out).

| status | exception | access | src | VA | CPU table |
|---|---|---|---|---|---|
| 0x000001cb | 0xCB PERMISSION_FAULT, level 3 (leaf page descriptor) | EXECUTE (instruction fetch) | 0x0000 | 0xa7c3200 | MAPS (pa 0x18ac2f200) |
| 0x224002c2 | 0xC2 translation L2 | READ | 0x2240 | 0x139f46a0 | MAPS |
| 0x00f002c3 | 0xC3 translation L3 | READ | 0x00f0 | 0xb866900 (sway) | MAPS |
| 0x2ca003e6 | 0xE6 ADDRESS_SIZE_FAULT_OUT level 2 | WRITE | 0x2ca0 | 0x1181e900 | MAPS: the walker got a descriptor whose output address exceeds 40 bits = garbage descriptor |
| 0x000001c0 | 0xC0 translation L0 | EXECUTE | 0 | 0x116bff141100 | none (garbage PC) |
| 0x226002c0 etc. | 0xC0 | READ | various | 0xffffd380ad00, 0xffff92ea0b80 | none (AArch64 user CPU pointers = garbage descriptors, as G44) |

`transcfg 0x420001c6` (low word): [3:0]=6 ADRMODE_AARCH64_4K; [10:6]=7 INA_BITS (55-48: 48-bit VA); [21:14]=0
OUTA_BITS; bit 22 SL_CONCAT 0; [25:24]=2 PTW_MEMATTR write-back; [29:28]=0 PTW_SH non-shareable; bit 30 PTW_RA
(read-allocate). High word 0 (no DISABLE_HIER_AP, DISABLE_AF_FAULT, WXN, XREADABLE). This is exactly what kbase
r32p1 programs on a non-coherent system (kbase_mmu_hw_configure: PTW_MEMATTR_WRITE_BACK + R_ALLOCATE, PTW_SH only
when coherent). AS0/AS1 `faultstatus 0x661003c2` (translation L2, WRITE, src 0x6610, VAs 0x21f5a00/0x21f5500) are
older faults: AS_FAULTSTATUS keeps the last value and nothing in the capture (from seq 866) printed them (UNK: earlier
in this boot before the pump started, check `dmesg` from boot next time).

### Findings

| ID | Tag | Finding | Source |
|---|---|---|---|
| G67 | OBS | First event = level-3 permission fault on an instruction fetch at a VA that the CPU-side table maps; then the wedge; the storm only after the hard reset | klog 414.33-414.44 |
| G68 | EXT | PTE encoding: io-pgtable ARM_64_LPAE_S1 for panfrost's prot (always IOMMU_READ\|WRITE\|CACHE, +NOEXEC per BO): nG, AP[7:6]=01 (AP_UNPRIV, read-write), AttrIndx 1 (MAIR cache slot -> AS_MEMATTR byte 1 = 0x8f), SH=3, AF=1, XN = bits 53+54 when NOEXEC. kbase AArch64 mode: RW = bit 6 (same), RO = bits 6+7, AF bit 10, NX = bit 54 only, AttrIndx per allocation (default index 0 = 0x88 IMPL_DEF). Panfrost never maps read-only. The legacy format (ARM_MALI_LPAE) also sets bits 53/54 for NOEXEC (HAP_READ/HAP_WRITE at 6/7, no AF), so XN is not new with AArch64 | io-pgtable-arm.c:513-580; panfrost_mmu.c:495-516; kbase mmu_mode_aarch64.c:33-44 |
| G69 | DER | A permission fault can therefore only mean "execute from a NOEXEC page" (or a garbage descriptor with bits 53/54 set). Mesa allocates every shader binary from PAN_BO_EXECUTE pools (pan_screen.c:973 bin pool, pan_context.c:1100 ctx->shaders, :210) and everything else NOEXEC (panfrost_kmod.c:230); the same Mesa runs upstream on MT8192/MT8188 G57 with AArch64 tables (XN honoured). So the GPU fetched instructions through a wrong shader pointer or a wrong translation: the same corruption class as run 13's INSTR_INVALID_ENC/garbage pointers (G43/G44), now caught by XN | Mesa src, G43-G45 |
| G70 | OBS | The MMU setup is identical to kbase and to upstream MT8188/MT8192 (TRANSCFG above; MEMATTR via mair_to_memattr). Remaining differences to kbase: (a) cached-memory attribute 0x8f vs kbase's default 0x88; (b) unmap flushes with FLUSH_PT, kbase tears down with FLUSH_MEM (sync=true) and frees PGD pages only after the flush, while io-pgtable frees a cleared table page inside unmap_pages() before panfrost's flush (tlb_flush_walk is a no-op); (c) on an unhandled fault panfrost disables the AS with the job still running, kbase hard-stops the context's jobs first (kbase_mmu_report_fault_and_kill) | kbase mali_kbase_mmu.c:1690-1790, 1990-2045; mali_kbase_mmu_jm.c:107-195 |
| G71 | DER | The wedge is panfrost's own fault handling: the AS disable (LOCK + FLUSH_MEM) waits for an access that is stalled on the fault, wait_ready() times out at exactly +100 ms, the soft reset cannot drain, and the hard reset powers the L2 up again at 836 MHz. That turns one fault into a storm (not the root cause) | G67, panfrost_mmu.c irq thread, panfrost_mmu_disable |
| G72 | OBS | The clean single-instance run was fault-free for ~2 min at 350 MHz; the first fault came at 836 MHz, seconds after the gameplay start pushed simple_ondemand to the top OPP (it jumps straight to max above the up-threshold). Run 13a (legacy) also faulted at clk 835999817; 13b (cap 553) failed too, later. The DVFS log in 17g will time-stamp the switch | soak, wedge dump, s9 |
| G73 | DER | After the hard reset sway's context also faults (translation L3 at a mapped VA): the corruption is not confined to the client that faulted first, i.e. GPU-side state (L2/walker) or DRAM page tables, not one client's descriptors | klog 416.07 |
| G74 | INF | 836 MHz runs at 750 mV = signoff, rail ceiling 750 mV, no PTPOD: only the aging margin (s7). Every 50 ms idle gap still power-cycles the L2 at the current OPP (l2_slow_pwr=0), which is what GPU2017-1336 forbids; stock avoids it with WA1 (L2 kept on) | s7, s9 G54/G55 |
| G75 | UNK | Whether the GPU's view of the page tables differs from the CPU's at the faulting VA (17g audit prints both, DRAM via a Normal-NC alias), whether the faulting VA's BO is NOEXEC (audit prints it), whether the VA was unmapped/remapped shortly before (audit history) | |

### Hypotheses (ranked)

1. **H11a: GPU2017-1336, L2 power transitions at high clock (most likely).** Clean at 350, fault within seconds at 836
   (G72); every runtime resume and every reset powers the L2 up at 836 (G74); the storm keeps going exactly while
   resets keep re-powering the L2 at 836 (G71, G73). Stock never does this (WA1). Discriminators: `power/control=on`
   (no idle L2 cycling), new `l2_pwr_max_mhz=350`, pin 350.
2. **H11b: 836 MHz at 750 mV without PTPOD is marginal.** Same timing evidence; separated from H11a by pinning 836 with
   `power/control=on` (no L2 cycling): faults there = voltage/timing, clean = H11a.
3. **H11c: the switch itself** (mfg_sel parked on 26 MHz + mfgpll relock while jobs run, R14/R15). 17g logs each
   retune; a fault right after a "dvfs ... up" line and none with a pinned rate points here.
4. **H11d: stale/garbage table walks** (G65/G70b: table pages freed before the GPU flush, FLUSH_PT vs FLUSH_MEM,
   walks through the L2). Audit "DIFFERS" lines or a history hit (VA unmapped/remapped within ms) point here;
   A/B `mmu_kbase_flush=1`, `ptw_uncached=1`.
5. **H11e: memory attribute difference** (0x8f vs kbase 0x88, G70a): A/B `memattr_impl=1`. Low.
6. **H11f: Mesa/compiler gap**: would not depend on the clock and would fault from the first frames. Low.

Independent of the root cause, G71 is a panfrost bug that turns one fault into a wedge; 17g fixes it by default.

### Image 17g (branch rp4pro-gpu18, kernel/gpu/0012-0016)

| # | commit | what | switch (all 0644 unless noted) |
|---|---|---|---|
| 0012 | 8dfd925c4 | fault audit: walk L0-L3 for the faulting VA, each descriptor via the CPU map and via a Normal-NC vmap alias ("DIFFERS"), leaf decode (AttrIndx/AP/SH/AF/nG/PXN/UXN), BO at the VA (range, size, noexec, heap, active, gpu_usecount), last map/unmap events of that client near the VA (256-entry ring) | `fault_audit` = faults left to audit (default 8) |
| 0013 | 8b75fda28 | kbase order on an unhandled fault: hard-stop the slot whose current job runs on the AS, then disable the AS (G71); log "hard-stopped slots 0x.. before AS disable" | `fault_stop_first` (default 1) |
| 0014 | c3f1a43c2 | GPU2017-1336 WA3 without the 26 MHz park: retune mfgpll to `l2_pwr_max_mhz` around soft reset + L2 power-on and around the runtime-suspend power-off when it runs faster, under the devfreq lock, then back. No-op at 350 MHz (probe safe) | `l2_pwr_max_mhz` (default 0 = off), `l2_pwr_count` (0444) |
| 0015 | 017a6886a | kbase-parity MMU maintenance: unmap with FLUSH_MEM, real flush in tlb_flush_walk before io-pgtable frees a table page; cached memattr 0x88 for new AArch64 contexts | `mmu_kbase_flush` (default 0), `memattr_impl` (default 0, new contexts) |
| 0016 | b9db7ed6b | log each real GPU clock change "dvfs A -> B MHz (up/down)" | `dvfs_log` = lines left (default 200) |

Built: /Volumes/rp4build/out-rp4pro/boot-rp4pro-17g.img sha256 a56bb682c12176e7cb8aa31332702e0e5b376c3bc5aecd8a2634091dd23765dd,
rel 7.3.4-rp4pro-gb9db7ed6b191 (marker stays firstboot17; `uname -r` tells 17 and 17g apart), obj-17g (copy of obj-17,
which is untouched), build: `orb -m debian bash -c /Volumes/rp4build/out-rp4pro/build17g.sh` (copy in kernel/gpu/),
pack: `./pack16.sh 17g obj-17g initramfs-17g.cpio`. Checks: build exit 0 (no new panfrost warnings), modinfo lists
the new params, all staged modules vermagic gb9db7ed6b191, depmod -e clean, embedded cpio matches, dtb = stock-boot/dtb.
Not a module drop-in (different release string): flash the whole image. Not flashed, nothing pushed.

Defaults = image 17 behaviour + audit + kbase fault order + DVFS log. Earlier switches unchanged (`legacy_pgtable`,
`ptw_uncached`, `l2_slow_pwr` - never set l2_slow_pwr=1). The DVFS cap needs no new code:
D=/sys/class/devfreq/13000000.mali, `$D/min_freq` / `$D/max_freq` (Hz; lowering: min first, then max; raising: max
first, then min).

### Test plan for 17g (main session; one variant per boot; owner go-ahead for the flash; fallback image 17)

Flash boot-rp4pro-17g.img like image 17. Each boot (busybox console, s10 setup): `touch /tmp/hold` inside 15 s;
`rp4-pstore-check mark`; `usbnet ecmlog`; on the Mac `python3 tools/acm/acmklog.py research/captures/run17g/klog-<V>.txt`;
then `rp4-modules`, `netroot`. In Debian (acmlogin.py), before RetroArch starts:

```
setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' </dev/null >/dev/null 2>&1 &
echo 1 > /proc/sys/kernel/print-fatal-signals
echo 0 > /proc/sys/kernel/hung_task_panic; echo 0 > /proc/sys/kernel/softlockup_panic
P=/sys/module/panfrost/parameters; D=/sys/class/devfreq/13000000.mali
R=/sys/bus/platform/devices/13000000.mali/power
uname -r; grep . $P/*                       # expect the 17g rel and fault_audit=8 fault_stop_first=Y
# <variant switches here>
grep . $P/* $D/cur_freq $D/min_freq $D/max_freq $R/control | tee /root/v-<V>.txt
```

then tools/acm/pspsoak.sh (GTA VCS, 2x), into gameplay with the same key sequence as T10.1d, soak 15 min in-game or
until the first fault. After the run (or the first fault): `cat $D/trans_stat; cat $P/l2_pwr_count`,
`dmesg | grep -aE 'panfrost|rp4pro-test' > /root/v-<V>-dmesg.txt`. Stop rule as s10: after any fault/wedge/reset,
reboot before the next variant. Read per variant: time of first fault vs the last "dvfs ... up" line, the audit block
(DIFFERS? BO noexec? history hit?), and whether "AS_ACTIVE bit stuck" still appears.

| V | switches (Debian, before RetroArch) | reading |
|---|---|---|
| V0 | none (17g defaults) | repro + diagnostics. Expect the fault after the 836 ramp; with fault_stop_first the fault should end in "hard-stopped slots" + a cancelled job, without AS_ACTIVE stuck / hard reset / storm. Audit answers G75 |
| V1 | `echo on > $R/control` | H11a via WA1 (L2 stays on, devfreq still ramps to 836). Clean 15 min = L2 power cycling is the trigger |
| V2 | `echo 350 > $P/l2_pwr_max_mhz` | H11a via WA3-lite (keeps runtime PM). `l2_pwr_count` must grow once at 836. Clean = fix candidate for the default |
| V3 | `echo 350000000 > $D/min_freq; echo 350000000 > $D/max_freq` | no ramp: clean = clock-related (H11a-c); faults at 350 = H11d/H11f |
| V4 | `echo 836000000 > $D/max_freq; echo 836000000 > $D/min_freq; echo on > $R/control` | 836 without switches and without L2 cycling: faults = H11b (voltage/timing at 836); clean + V1 clean = H11a |
| V5 | `echo 836000000 > $D/max_freq; echo 836000000 > $D/min_freq` (runtime PM on) | 836 without switches, with L2 cycling: faults here but not in V4 = H11a; compare with V0 for H11c |
| V6 | `echo 1 > $P/mmu_kbase_flush` | H11d (only if V0 audit shows DIFFERS or a history hit, or V3 faults) |
| V7 | `echo 1 > $P/ptw_uncached; echo 1 > $P/memattr_impl; systemctl restart rp4-kiosk` | H11d/H11e (new contexts only, hence the kiosk restart) |

Order: V0, V1, V2, then V3-V5 to split clock/voltage/switching, V6/V7 only as the audit suggests. If V1 or V2 is
clean for 15 min, repeat it once (30 min) and run the N64 regression (Mario Kart 64, 5 min) before proposing it as the
default for the next image (V2 -> `l2_pwr_max_mhz=350` default; V1 -> runtime PM off or autosuspend_delay -1 from
a udev rule).

## 12. GPU DVFS path vs stock gpufreq: the 26 MHz park never parked; image 20g

Written 2026-12-03, no device commands, nothing pushed. Inputs: kernel rp4pro-boot18 (panfrost_devfreq.c,
panfrost_device.c, clk-mt6893-topckgen.c, clk-mt6893-apmixedsys.c, clk-mux.c, clk-pll.c, clk.c, opp/core.c,
mt6893-retroid-rp4pro-gpu.dtsi); vendor gpufreq v1 mt6893 (TALIH mtk_gpufreq_plat.c, mtk_gpufreq_internal_plat.h;
scratchpad copies gpu/); stock gpufreq DT node (device-snapshot/dt/base/gpufreq); stock config
(research/stock-kernel-4.19.191.config). Device evidence: s11 + LOG (V1 power/control=on faults ~125 s after
start at 836 MHz; V3 max_freq=350 = 0 faults 11+ min; MK64 30 min clean up to 836 on image 14).
Branch `rp4pro-gpu20` (worktree /Volumes/rp4build/wt-gpu20) = rp4pro-boot18 + the five rp4pro-gpu18 commits
(0012-0016, same cherry-picks as rp4pro-boot19) + 0017-0021 below.

### Stock path (what the vendor does)

| ID | Tag | Finding | Source |
|---|---|---|---|
| G76 | EXT | Order: rising = voltage (vsram then vgpu, settle max(vgpu, vsram) delta/12.5 mV/us + 9/8 us) before the clock; falling = clock first, then vgpu then vsram (delta/5 mV/us). vsram stepping table (BUCK_DIFF_MAX 300 mV) is a no-op up to 836 MHz because vsram is a constant 750 mV there | mtk_gpufreq_plat.c:2473-2550, 2719-2760, 2870-2925; internal_plat.h:35-60 |
| G77 | EXT | Clock: `__mt_gpufreq_clock_switch` writes MFGPLL_CON1 (bit 31 PCW_CHG, [26:24] postdiv, [21:0] dds) with the PLL running. With CONFIG_MTK_FREQ_HOPPING=y (stock config line 2014) and MT_GPUFREQ_DVFS_HOPPING_ENABLE 1 it parks only when the post divider changes (350/370 /8 <-> 390+ /4): mux -> clk_sub_parent (univpll, 416 MHz), CON1 write, udelay(20), mux -> mfgpll. Same-divider steps use FHCTL DFS (`mt_dfs_general_pll`): the GPU stays on mfgpll and the frequency slews, no park | mtk_gpufreq_plat.c:2585-2697; internal_plat.h:66-70, 114; stock gpufreq node clocks: clk_mux = topckgen 0xd2, clk_main_parent 6, clk_sub_parent 0xf |
| G78 | EXT | Post divider: /4 for 390-886 MHz, /8 for 350/370 (VCO 1560-3544 MHz; 3020-3344 MHz at 755-836) | internal_plat.h:344-385, 389-430 |
| G79 | EXT | No job hold, no idle requirement: GED's timer calls mt_gpufreq_target under mt_gpufreq_lock; the only skip conditions are DVFS off / PTPOD pause / fixed freq / same OPP. Switches happen with jobs in flight; the park is the only protection | mtk_gpufreq_plat.c:436-468, 607-639 |
| G80 | EXT | Voltage: table minus aging (18.75 mV at >= 715 MHz) when g_aging_enable, then PTPOD/EEM; VGPU buck in NORMAL (auto) mode except during PTPOD init (FAST/PWM) | mtk_gpufreq_plat.c:1057-1099, 1242-1300 |

### Our path

| ID | Tag | Finding | Source |
|---|---|---|---|
| G81 | EXT | panfrost_mt6893_set_rate (images 12-19): clk_set_parent(mfg_sel, clk26m); clk_set_rate(mfgpll); clk_set_parent(mfg_sel, mfgpll). Used by devfreq (config_clks) and by l2_pwr_max_mhz / l2_slow_pwr | boot18 panfrost_device.c:78-97, 814-840 |
| G82 | EXT | The mainline topckgen registers the upstream MediaTek mux notifier on mfg_sel (bypass_index 0 = clk26m): PRE_RATE_CHANGE records the hardware parent and writes clk26m, POST/ABORT_RATE_CHANGE writes the recorded parent back | clk-mt6893-topckgen.c:825-859 (boot18); clk-mux.c:411-431 |
| G83 | EXT | The clock core sends PRE (`__clk_speculate_rates`) and POST (`__clk_recalc_rates`) for clk_set_parent too, and the reparent drops the old parent's prepare/enable count | clk.c:2983-2996, 2196-2221, 2276-2301 |
| G84 | DER | **So the park never parked.** clk_set_parent(mfg_sel, clk26m): PRE writes the mux to clk26m and records "mfgpll"; the core selects clk26m and unprepares mfgpll, whose only consumer was mfg_sel -> mtk_pll_unprepare clears the enable bit, sets ISO, drops PWR_ON (mfgpll flags 0, not PLL_AO); POST writes the mux back to mfgpll. The GPU, jobs in flight, is clocked from a powered-off PLL while CON1 is rewritten; the return clk_set_parent first bypasses to clk26m (PRE), powers the PLL up (mtk_pll_prepare, 20 us), then selects it. The core's view (parent clk26m) and the hardware (mfgpll, off) disagree for the whole window. A glitch-free mux asked to leave or join a dead clock can emit runt pulses or stall | G81-G83; clk-pll.c:226-286; apmixedsys.c:74 |
| G85 | DER | This explains the l2_slow_pwr=1 freeze (15g/16, LOG 16d): it called clk_set_parent(mfg_sel, clk26m) and then powered the L2 through GPU registers: the GPU sat on the dead PLL, the register access never completed, the SoC froze at probe | G84; s9/s10 |
| G86 | DER | Fits the PSP evidence: no faults while devfreq is pinned (350 MHz: no retune at all); faults within seconds of the first ramp under heavy load (jobs always in flight at the retune); MK64's light load leaves the GPU mostly idle when simple_ondemand retunes. power/control=on (V1) does not touch this path, consistent with V1 failing | s11 G72, LOG run18 |
| G87 | EXT | Post divider: mainline takes the smallest divider with VCO >= fmin 1500 MHz: /2 at 755-836 MHz (VCO 1510-1672), a setting stock never runs (G78) | clk-pll.c:146-186; apmixedsys.c:18, 32 |
| G88 | OBS | Voltages match or exceed stock: DT = signoff (table 2 where the tables differ), 750 mV at 836 = 18.75 mV above stock pre-PTPOD; vsram 750 = stock; order, settle formula and -100..+300 mV window = vendor (G76); OPP core raises the voltage before config_clks going up and lowers it after going down. MT6315 regmap is uncached, so `regulator_get_voltage` (and the 0020 log) reads the PMIC | panfrost_devfreq.c config_regulators; opp/core.c:1323-1370; mt6315-regulator.c:200-205; captures "GPU rails" lines |
| G89 | OBS | No FHCTL for mfgpll in mainline (apmixedsys registers plain PLLs, COMMON_CLK_MTK_FREQ_HOPPING not used): every step parks, at 26 MHz, so the return to mfgpll is a 26 -> 836 MHz load step (32x) where stock steps from 416 MHz or slews | apmixedsys.c:95-120 |
| G90 | INF | Job hold: neither stock nor we hold jobs; not a mismatch (G79) | |

### Mismatches ranked

1. **H12a (high): the fake park (G84).** Every retune stops the GPU clock with jobs in flight and lets it see a
   PLL that is being powered off and on. Stock never powers mfgpll down under the GPU (it parks on a running
   416 MHz clock, or slews with FHCTL). Fix 0017 `clk_switch=1` (default in 20g): clk_set_rate(mfgpll) only;
   mfg_sel stays its child, the PLL stays powered, the notifier bypasses to 26 MHz for the 20 us relock. This is
   the upstream MT8183/MT8192/MT8195 panfrost path. Proof on device: `clk_trace` lines (below).
2. **H12b (medium): /2 post divider at 755-836 MHz (G87)**, VCO at the bottom of its range, never run by stock.
   A/B 0019 `clk_mt6893_apmixedsys.mfgpll_vendor_postdiv=1` (vendor /4 375-950, /8 below).
3. **H12c (low-medium): 26 MHz park and no FHCTL (G89)**: 32x load step on the VGPU buck at the return. A/B 0018
   `clk_mt6893_topckgen.mfg_park_parent=2` (univpll_d6 416 MHz, held enabled). FHCTL hopping not implemented
   (no MT6893 FHCTL data in mainline; follow-up if H12c shows an effect).
4. **H12d (low): voltage margin (G88)**: already at signoff, above stock pre-PTPOD; PTPOD could only raise it
   for a slow/cold unit. A/B 0020 `panfrost.vgpu_boost_uv` (DT ceilings 800 mV in 0021, vsram follows vgpu).
5. Not mismatches: voltage/clock order, settle, vsram rule up to 836, no job hold (G76, G79, G90).

### Image 20g patches (branch rp4pro-gpu20, kernel/gpu/0017-0021)

| # | commit | what | switch |
|---|---|---|---|
| 0017 | fd99f7235 | retune through the mfg_sel notifier; `clk_trace` logs mfg_sel hw parent/gate and mfgpll en/pwr/iso/postdiv/pcw (topckgen 0x060, apmixed 0x268/0x26c/0x274, read-only; via a POST notifier on mfgpll that runs before mfg_sel's restore, and after the legacy park); l2_slow_pwr now refuses with a warning | `panfrost.clk_switch` 1 (default) / 0 legacy; `panfrost.clk_trace` (default 6 lines) |
| 0018 | 43a68d5b5 | mfg_sel park parent; non-26 MHz parent held prepared+enabled while selected | `clk_mt6893_topckgen.mfg_park_parent` 0 (default) / 2 univpll_d6 / 3 mainpll_d5_d2 |
| 0019 | d60781e38 | vendor post-divider rule for mfgpll (div_table) | `clk_mt6893_apmixedsys.mfgpll_vendor_postdiv` 0 (default) / 1 |
| 0020 | fde8a39bb | VGPU margin at OPPs >= min; vsram = max(table, vgpu); "dvfs volt for N MHz: vgpu A -> B uV, vsram C -> D uV" PMIC read-back (counts against dvfs_log) | `panfrost.vgpu_boost_uv` 0 (default) .. 50000; `panfrost.vgpu_boost_min_mhz` 0 |
| 0021 | 936c8018f | 7_vbuck1 and vsram_others max 600/750 -> 800 mV (OPPs unchanged) | |

All 0644 under /sys/module/<name>/parameters/ (clk ones are built in: clk_mt6893_topckgen, clk_mt6893_apmixedsys).
clk switches act at the next retune; vgpu_boost at the next OPP change. Set them before the game starts (GPU
idle), then force one transition (e.g. write max_freq down and up) so the new setting is in effect.

Expected klog with 20g defaults, first retune: `clk trace (mfgpll relocked, before mux return, clk_switch=1):
mfg_sel hw parent 0 ... mfgpll en 1 pwr_on 1` (parked on 26 MHz, PLL alive). With `clk_switch=0` the legacy
lines should read `legacy park ... hw parent 1 ... (clk core: clk26m); mfgpll en 0 pwr_on 0` = G84 proven
on hardware.

Build: see LOG (build20g.sh in kernel/gpu/, obj-20g, pack16.sh 20g).

### Test plan (main session; one variant per boot; owner go-ahead for the flash; fallback image 18)

Flash boot-rp4pro-20g.img (fastboot, as 18). Each boot: busybox `touch /tmp/hold` within 15 s;
`rp4-pstore-check mark`; `usbnet ecmlog`; Mac: `python3 tools/acm/acmklog.py research/captures/run20g/klog-<V>.txt`;
`rp4-modules`; `netroot`. Debian (acmlogin.py), before RetroArch:

```
setsid sh -c 'while :; do cat /dev/kmsg > /dev/ttyGS1; sleep 2; done' </dev/null >/dev/null 2>&1 &
echo 1 > /proc/sys/kernel/print-fatal-signals
echo 0 > /proc/sys/kernel/hung_task_panic; echo 0 > /proc/sys/kernel/softlockup_panic
P=/sys/module/panfrost/parameters; D=/sys/class/devfreq/13000000.mali
TP=/sys/module/clk_mt6893_topckgen/parameters; AP=/sys/module/clk_mt6893_apmixedsys/parameters
uname -r                                   # expect 7.3.4-rp4pro-g936c8018f... (20g)
# <variant switches>  (devfreq defaults: min 350 MHz, max 836 MHz)
grep . $P/clk_switch $P/clk_trace $P/vgpu_boost_uv $P/dvfs_log $TP/* $AP/* $D/min_freq $D/max_freq | tee /root/v-<V>.txt
```

then `tools/acm/pspsoak.sh 900` (GTA VCS 2x, same key sequence), 15 min in game or until the first fault. After:
`cat $D/trans_stat; dmesg | grep -aE 'panfrost|rp4pro-test|mt6893 mfg' > /root/v-<V>-dmesg.txt`. Read: the
`clk trace` lines, `dvfs A -> B MHz` vs first fault time, `dvfs volt` read-backs. Stop rule: after any fault,
wedge or reset, reboot before the next variant.

| V | switches | reading |
|---|---|---|
| W1 | none (20g defaults: clk_switch=1) | H12a fix. Clean 15 min -> repeat 30 min, then MK64 5 min regression. trace must show `hw parent 0 ... en 1 pwr_on 1` |
| W2 | `echo 0 > $P/clk_switch` | control: legacy path on 20g must reproduce the fault; trace must show `hw parent 1 ... en 0 pwr_on 0` (G84 on hardware) |
| W3 | `echo 553000000 > $D/max_freq` (clk_switch=1) | intermediate cap (553, /4 on both rules). Run only if W1 faults |
| W4 | `echo 675000000 > $D/max_freq` | cap 675 (/4) |
| W5 | `echo 755000000 > $D/max_freq` | cap 755 (first /2 OPP on the mainline rule): faults at 755 but not 675 -> H12b |
| W6 | `echo 1 > $AP/mfgpll_vendor_postdiv` | H12b: 836 at /4 (VCO 3344). trace shows postdiv /4 at 755+ |
| W7 | `echo 2 > $TP/mfg_park_parent` | H12c: park on 416 MHz (dmesg "park parent univpll_d6 (416000000 Hz)") |
| W8 | `echo 25000 > $P/vgpu_boost_uv` | H12d: 836 at 775 mV / vsram 775 (dvfs volt line); if clean, try 12500 |
| W9 | `echo 836000000 > $D/max_freq; echo 836000000 > $D/min_freq` with `clk_switch=0` | pinned 836, one retune at start, then none: clean = switching (H12a) is the trigger, not 836 operation |

Order: W1, W2 (control), then W9 if W2 faults; caps W3-W5 under clk_switch=1 if W1 still faults (to find the
failing OPP with the fixed switch), else under clk_switch=0 (does the legacy glitch need a high target?); then
W6-W8 on top of W1, one per boot. If W1 is clean twice (15 + 30 min) and W2 faults,
H12a is confirmed: keep clk_switch=1 as the default for image 21 and drop clk_switch=0 later.
Cap writes: lowering = min first then max; raising = max first then min (s7).
