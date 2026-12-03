# Linux on RP4 Pro: Halium path vs mainline Panfrost path

Written 2026-12-02. Read-only research, no device commands. Tags as in FINDINGS.md.
Stock config: research/stock-kernel-4.19.191.config (extract-ikconfig on the kernel
in dumps/fw167/boot_a.bin, the ORIGINAL boot; header v2, gzip Image, IKCONFIG present).
Vendor image: vendor_a carved from dumps/fw167-adb/super.img (LP metadata; ext4).

## Verdict
- A (Halium/Droidian/UT): stock kernel CANNOT run a systemd Halium userland (no DEVTMPFS,
  FHANDLE, SYSVIPC, VT). Needs a rebuilt 4.19 kernel. A close source exists (tb8797p1_64_k419
  defconfig, same 4.19.191, Mali r32p1) but lacks RP4 board drivers. Vendor is Android 12
  (API 31) -> Halium 12, which UBports and Droidian support. Medium-high effort, good GPU.
- B (mainline Panfrost): already WORKING on MT6893 out of tree (MT6891-Mainline kernel +
  1-line Mesa patch), GL/GLES 3.1 only, 350 MHz fixed, no Vulkan (PanVK has no v9).
  For RP4 it is mostly DT/rail work on our existing tree. Lower effort, weaker 3D.

## A. Halium-style path

### A1. Stock kernel config vs Halium requirements
Checker: mer-hybris/mer-kernel-check spec (the tool docs.halium.org points to), commit
e6b57641e6, compared by our own parser (version-gated rules for <=4.18 ignored).
| ID | Tag | Finding | Source |
|---|---|---|---|
| A1 | OBS | MISSING hard reqs: SYSVIPC (=> IPC_NS absent), DEVTMPFS(+_MOUNT), FHANDLE, VT, TMPFS_POSIX_ACL, NF_LOG_IPV4/6, IP_NF_MATCH_RPFILTER, L2TP_IP/L2TP_V3, NET_L3_MASTER_DEV. Must-be-off but on: DUMMY, STATIC_USERMODEHELPER | config + checker |
| A2 | OBS | Also off: USER_NS, POSIX_MQUEUE, AUTOFS4/AUTOFS, CGROUP_DEVICE, CGROUP_PIDS, BLK_CGROUP, CHECKPOINT_RESTORE, TMPFS_XATTR, SECURITY_SELINUX_BOOTPARAM, BT_RFCOMM/BNEP/HCIUART, SQUASHFS, EROFS (warn-level) | same |
| A3 | OBS | Present: NAMESPACES with PID/NET/UTS_NS, CGROUPS+MEMCG+CPUSETS+FREEZER+BPF, ANDROID_BINDER_IPC + BINDERFS, BINDER_DEVICES="binder,hwbinder,vndbinder", SELINUX=y + SELINUX_DEVELOP (permissive possible via androidboot/enforce=0), OVERLAY_FS, F2FS, FUSE, LOOP, DM_CRYPT, UINPUT, UHID, HIDRAW, DRM+FBDEV_EMULATION, USB_CONFIGFS(+RNDIS,F_FS), ASHMEM, ION, PSTORE_RAM, IKCONFIG_PROC | config |
| A4 | DER | DEVTMPFS/FHANDLE/SYSVIPC/VT are built-in-only symbols -> cannot be added as modules. systemd hard-requires devtmpfs + fhandle -> stock kernel + modified ramdisk can only run a non-systemd init (busybox/OpenRC, tmpfs /dev + mdev, no SysV IPC). Not Droidian/UT | A1 |
| A5 | OBS | MODULES=y, MODVERSIONS=y, MODULE_SIG off, LTO none | config |

### A2. Kernel layout and rebuild options
| ID | Tag | Finding | Source |
|---|---|---|---|
| A6 | OBS | Not GKI: 4.19 monolithic MTK alps kernel; only 13 vendor modules in /vendor/lib/modules (connectivity, fpsgo, met). super holds only system_a, vendor_a, product_a (+ -cow): no vendor_dlkm. vendor_boot_a is all zeros; ramdisk in boot_a | super LP metadata, vendor_a ls, D7, D10 |
| A7 | OBS | CONFIG_MTK_GPU_VERSION="mali valhall r32p1", kbase built in (no mali .ko) | config |
| A8 | EXT | TALPAD-BOOM-Developers/TALIH-PD2-Kernel (default branch, pushed 2026-11-14): 4.19.191, arch/arm64/configs/tb8797p1_64_k419_defconfig (MTK_PLATFORM mt6885 = MT6893 family), DRM_PANEL_NT36672A_RT4801_VDO=y (our panel compat name, H5), drivers/gpu/mediatek/gpu_mali/mali_valhall/mali-r32p1. A tablet on the same MTK reference board | github.com/TALPAD-BOOM-Developers/TALIH-PD2-Kernel, read 2026-12-02 |
| A9 | EXT | Other 4.19.191 MT6893 trees: OnePlusOSS/android_kernel_oneplus_mt6893 branch oneplus/mt6893_t_13_nord_2_5g; LineageOS-style 4.19.325 trees (exrcz1337/kernel_xiaomi_mt6893 agate, xCaptaiN09 oplus). Most Xiaomi chopin/ares trees are 4.14 | GitHub API, 2026-12-02 |
| A10 | INF | RP4-specific drivers absent from A8 by code search: hyn_ts (CST3xx touch), mid_custom (fan). Gamepad is userspace UART (C5), unaffected. Confirm by cloning A8 | gh search code, 2026-12-02 |
| A11 | EXT | No Retroid GPL source published (E1) | FINDINGS E1 |
| A12 | INF | Rebuild plan: A8 + Halium config fragment + port hyn_ts/fan from another tree or RE; keep stock dtb section (LK). Wrong rebuilt kernel = fastboot boot test only, no flash, so low brick risk | A8, M2 |

### A3. Mali userspace and libhybris
| ID | Tag | Finding | Source |
|---|---|---|---|
| A13 | OBS | vendor: lib64/egl/libGLES_mali.so -> mt6893/libGLES_mali.so (38 MB), strings "1.4 Valhall-\"r32p1-01eac0\"", path .../mali_valhall/r32p1-00bet0/, "OpenGL ES 3.2". lib64/hw/vulkan.mali.so -> mt6893/vulkan.mali.so, vulkan.mt6893.so -> libGLES_mali.so. ro.hardware.egl=meow (MTK wrapper libGLES_meow.so), ro.hardware.vulkan=mali, ro.opengles.version=196610 (3.2) | vendor_a debugfs, vendor build.prop |
| A14 | OBS | Vendor is Android 12: ro.vendor.build.version.sdk=31, ro.vndk.version=31, alps-mp-s0.mp1-V15.85; system is 13 (D2) | vendor build.prop |
| A15 | OBS | Stock kbase: "GPU identified as 0x0 arch 9.0.8 r0p1" | device-snapshot/dmesg.txt 5.70 s |
| A16 | DER | Halium target = halium-12 (vendor API 31), not 13. libhybris must load bionic-12 libGLES_mali/meow + gralloc/mapper 4.0 (android.hardware.graphics.mapper@4.0-impl-mediatek) | A14, A13 |
| A17 | EXT | Droidian: Halium 9-11 supported, "preliminary support for Halium 12" incl. A12 toolchain; no Halium 13 docs. Droidian 101 released 2025-09; project active 2026 | docs.droidian.org/porting-guide, droidian.org/blog (week 25/36 2023), forum.droidian.org; read 2026-12-02 |
| A18 | EXT | Ubuntu Touch 24.04-1.0 reference ports: Halium 12 = Volla Phone X23 (MediaTek Helio G99), Halium 13 = Volla Phone Quintus (MediaTek). FP4 = Halium 11 | gitlab.com/ubports/development/project-management/-/issues/17, 2026-12-02 (SoCs: INF, from vendor specs, not re-checked) |
| A19 | EXT | libhybris: upstream libhybris/libhybris pushed 2026-06; droidian/libhybris branches bookworm/droidian, pushed 2026-10 | GitHub API |
| A20 | INF | Mali r32p1 under libhybris is a known-good combination class (many Halium 11/12 MTK ports ship r2x-r3x Valhall/Bifrost blobs); main risk is the MTK "meow" EGL wrapper and gralloc4/mapper path, not Mali itself | A13, A18 |

### A4. Effort and risks
- Effort (INF): 3-6 weeks: kernel bring-up from A8 (1-2 wk incl. touch/fan ports), halium-12
  system/GSI + Droidian or UT rootfs (1-2 wk), hwcomposer/display, audio, Wi-Fi via vendor HALs.
- R-A1: A8 is a different product; board DT/drivers (PMIC, panel timing, UFS) may not
  match -> panel/touch/fan/charging regressions. LK applies dtbo; keep stock dtb.
- R-A2: halium-12 on an A13 system / A12 vendor mix: vendor HALs expect A12 system services;
  Halium uses its own system image so OK in principle (INF).
- R-A3: UNK whether current systemd (Debian 13/Ubuntu 24.04) still accepts a 4.19 kernel;
  Droidian/UT ship 4.x-compatible builds for halium devices (INF). Check before committing.
- R-A4: Dead end long-term: frozen 4.19, MTK blobs, no upstream security fixes.

## B. Mainline Panfrost / PanVK on Mali-G77

### B1. Userspace (Mesa)
| ID | Tag | Finding | Source |
|---|---|---|---|
| B1 | DER | G77 product id: arch 9.0.8, product_major 0 -> kernel/Mesa-25.0 id 0x9080; Mesa-main form PAN_PROD_ID(9,0,0) | A15, Mesa pan_model.h |
| B2 | OBS | Mesa main (c8f1ce1437, 2026-12-02) src/panfrost/model/pan_model.c Valhall v9 entries: (9,0,1) G57, (9,0,3) G57, (9,2,4) G68. No G77 -> pan_get_model() NULL -> llvmpipe | GitLab API raw file |
| B3 | OBS | PanVK (src/panfrost/vulkan/panvk_physical_device.c) builds PER_ARCH for 6,7,10,11,12,13,14 only: NO v9 at all. v10/v12/v13 enabled, 6/7/11/14 need PAN_I_WANT_A_BROKEN_VULKAN_DRIVER | same commit |
| B4 | EXT | Mesa docs table: G57/G68 (v9) GLES 3.1, GL 3.1, CL 3.0, Vulkan none; conformance footnotes name only G610/G310 (v10). v9 not conformance-submitted | docs.mesa3d.org/drivers/panfrost.html, 2026-12-02 |
| B5 | EXT | MT6891-Mainline/mesa: Mesa 25.0.7 + commit 522df1ccf1 "panfrost: add the Mali-G77": MODEL(0x9080, 0, "G77", "TTRx", HAS_ANISO, 16384). Reported eglinfo GLES 3.1 (Panfrost), glmark2-es2-wayland 800x600 = 1919 at 350 MHz | github.com/MT6891-Mainline/mesa, docs chopin/linux/archive/GPU-HANDOFF.md, GPU-PERF.md (2026-10) |
| B6 | INF | Vulkan on G77 needs PanVK v9 enablement (JM path exists for v6/v7; v9 shares Valhall ISA with v10 but JM not CSF) - real driver work, not a table entry. Upstream has no plan we found | B3 |

### B2. Kernel
| ID | Tag | Finding | Source |
|---|---|---|---|
| B7 | OBS | Upstream panfrost Valhall-JM compatibles: mediatek,mt8192-mali (5 pm domains core0-4, supplies mali+sram, FORCE_AARCH64_PGTABLE), mt8370-mali, mt8188/8186 (G57). MT8192 DT: clocks=MFGPLL, power-domains SPM MFG2-6, OPP table | panfrost_drv.c, mt8192.dtsi in our tree |
| B8 | OBS | Panthor = CSF only; Kconfig: "Mali-G68 and Mali-G78, while Valhall, will be supported with the panfrost driver as they are not CSF". G77 is JM -> panthor irrelevant | drivers/gpu/drm/panthor/Kconfig |
| B9 | OBS | Our tree (MT6891-Mainline 48783d25a): mediatek,mt6893-mali, num_supplies 0, num_pm_domains 0; MTCMOS islands as clocks (mfg_async, mfg, core0, core1_2, core3_4, core5_6, core7_8), rails enabled by name (vsram_others, vgpu11) "same order as vendor gpufreq; SPM domain path hard-resets"; MFG AXI/clock-gating setup in g3d_config@13fbf000 | panfrost_device.c:312-420, panfrost_drv.c:1145-1194 |
| B10 | OBS | G77 model added: GPU_MODEL(g77, 0x9080, r0p0, r0p1), exact-ID match before 0x9000 mask; features = tTRx from DDK r32p1; issues TTRX_2968_3162, TTRX_3076, TTRX_3485 (flag only: dummy-job WA not implemented) | panfrost_gpu.c:246, panfrost_features.h:124, panfrost_issues.h:268 |
| B11 | OBS | "350 MHz fixed" = no operating-points-v2 on the mali node -> panfrost devfreq not registered -> GPU runs at LK-programmed mfgpll 349999848 Hz. Adding OPPs hung boot: clk_set_rate relocks mfgpll while mfg_sel still feeds GPU | M6891 docs 03-gpu.md, archive/GPU-PERF.md |
| B12 | OBS | Newer tree adds a "chopin" core_clk_rate knob: mfg_sel -> clk26m, relock mfgpll, mfg_sel -> mfgpll (vendor method). No voltage scaling | panfrost_device.c:40-151 |
| B13 | OBS | RP4 stock GPU rails: gpufreq node _vgpu-supply = MT6315@7 vbuck1 ("7_vbuck1", disabled when idle), _vsram_gpu-supply = vsram_others (MT6359). vgpu11 (MT6359) is a different rail at 575 mV | device-snapshot/live.dts:3361-3363,6902,691; regulators.txt |
| B14 | OBS | Our RP4 DT: &mali disabled, &spmi_bus disabled (MT6315 slave map unverified) | mt6893-retroid-rp4pro(-disabled).dts(i) |

### B3. G77 vs G57 (driver-relevant)
- DER: same arch v9 Valhall JM, same ISA/Mesa compiler (bifrost/valhall backend); G77 =
  tTRx (product_major 0), G57 = tNAx. Different perf-counter block, 16 KiB tile buffer (B5).
- OBS (B10): r0p1 errata per DDK: TTRX_1337/3414/3083/3470/3464/TSIX_2033 are compiler-side
  (not in Mesa), TTRX_3485 needs a dummy job (not done). INF: possible rare hangs/misrender.
- G77 MC9 shader_present 0x660067 on chopin (9 cores). RP4 identical die, segment_id 1 (P1).

### B4. What RP4 needs on top of our tree
1. Enable &mali; verify MT6315 slave ids (6/7/3 vs chopin) and enable spmi_bus with GPU rail
   7_vbuck1 + vsram_others; replace the hard-coded "vgpu11" in chopin_gpu_rails_on with a
   DT supply (INF: chopin code turns on the wrong rail for RP4; works only if LK left vgpu on).
2. MFG MTCMOS: reuse the clock-style scpsys hack (B9) or proper SPM MFG0-6 power domains.
3. OPP table: 41 entries 350-886 MHz with vgpu/vsram uV from the kernel tables (perf-modes.md
   sec 4); needs devfreq set_rate via the mfg_sel reparent (B12) + regulator ordering.
   Start fixed at 350, then try 492/675 with LK voltage.
4. Mesa: Debian Mesa + MT6891 G77 patch (B5), or forward-port as PAN_PROD_ID(9,0,0) to main.
5. Display is the vendor mediatek_v2 DRM (M1); Panfrost renders, DRM scans out via dma-buf.

### B5. Effort and risks
- Effort (INF): 1-2 weeks to first glmark2 once display works; DVFS another 1-3 weeks.
- R-B1: wrong regulator / MT6315 slave map -> hard reset, or a CPU rail moved instead of GPU.
- R-B2: 350 MHz = ~40% of 886 MHz; GLES 3.1 only, no Vulkan -> no DXVK/Winlator, weaker
  emulators (PS2/Switch need Vulkan or GL 4.x).
- R-B3: Out-of-tree kernel + Mesa patches, not upstream; we carry them.

## Sources (EXT, read 2026-12-02)
- https://gitlab.freedesktop.org/mesa/mesa (API, main c8f1ce1437): src/panfrost/model/pan_model.{c,h}, src/panfrost/vulkan/panvk_physical_device.c
- https://docs.mesa3d.org/drivers/panfrost.html
- https://github.com/MT6891-Mainline/mesa (522df1ccf1), https://github.com/MT6891-Mainline/docs chopin/linux/03-gpu.md, archive/GPU-HANDOFF.md, archive/GPU-PERF.md
- https://github.com/mer-hybris/mer-kernel-check (e6b57641e6); https://docs.halium.org/en/latest/porting/build-sources.html
- https://docs.droidian.org/porting-guide ; https://droidian.org/blog
- https://gitlab.com/ubports/development/project-management/-/issues/17
- https://github.com/TALPAD-BOOM-Developers/TALIH-PD2-Kernel ; https://github.com/OnePlusOSS/android_kernel_oneplus_mt6893
