# RP4 Pro -> mainline Linux: hardware inventory and gap analysis

Date: 2026-12-02. Device: Retroid Pocket 4 Pro, board tb8797p1_64_k419, fw V1.0.0.167.
No device was touched for this report; everything comes from files on disk
and from public repos.

Tags: OBS = seen in a file (path:line, byte offset or URL). INF = inference,
with what would confirm it. UNK = unknown.

## 0. Sources used

| Short name | What | Notes |
|---|---|---|
| dt0 | /Volumes/external2/rp4pro/stock-image/dt0.dts | 2024 stock base DTB, decompiled |
| fw167-dtb | /Volumes/external2/rp4pro/stock-image/dtbo/fw167_dt0.dts | base DTB taken from dumps/fw167-adb/boot_a.img (dtb section) |
| dtbo | /Volumes/external2/rp4pro/stock-image/dtbo/dtbo_a_0.dts | dtbo_a.img, entry 0, decompiled |
| expdb | /Volumes/external2/rp4pro/dumps/fw167-adb/expdb.img | holds LK, GZ and kernel logs from earlier boots (cited by byte offset) |
| lk | /Volumes/external2/rp4pro/dumps/fw167-adb/lk_a.img | strings only |
| Image | /Volumes/external2/rp4pro/stock-image/Image | 2024 stock kernel, strings only |
| librsinput | RsMapping.apk lib/arm64-v8a/librsinput.so (/Volumes/external2/rp4pro/pulled/apk/) | strings only |
| M6891 | https://github.com/MT6891-Mainline/linux, branch 7.3.4-mt6893-xiaomi-chopin @ 48783d25aae2 (2026-11-30) | sparse shallow clone in the session scratchpad (mt6891-linux) |
| M6891-docs | https://github.com/MT6891-Mainline/docs @ 5b0a40282f94 (2026-11-15) | chopin/linux/*.md |
| upstream | torvalds/linux master @ 0810bd27d7bb (v7.4-rc5, 2026-12-02), via GitHub API | |
| collabora | gitlab.collabora.com kholk11/linux dimensity-next @ 819f78aa (2025-03-20) | via GitLab API |

### 0.1 Extracting the dtbo and fw167 DTB (done)

- OBS: dtbo_a.img is complete. Header magic 0xd7b7ab1e, total_size 59357,
  header 32, entry 32, 1 entry, page 2048. Entry 0 holds an FDT of 59293 bytes at offset 0x40.
  It decompiles cleanly to dtbo/dtbo_a_0.dts (2742 lines).
- OBS: the dtb section of the fw167 boot_a.img is itself an Android DT-table container
  (magic 0xd7b7ab1e, 1 entry of 210208 bytes at offset 0x40, total 210272).
  Header v2 fields: kernel_addr 0x40080000, ramdisk_addr 0x51100000, tags/dtb_addr 0x47c80000,
  page 2048, header_size 1660, cmdline "bootopt=64S3,32N2,64N2 buildvariant=userdebug",
  kernel = gzip (1f 8b 08 00, FLG=0). Source: parsing dumps/fw167-adb/boot_a.img.
- OBS: the fw167 base DTB is byte-identical to the 2024 dt0 once decompiled
  (diff stock-image/dt0.dts dtbo/fw167_dt0.dts = 0 lines). So dt0 line numbers below hold for fw167.
- OBS: LK confirms it uses this pair: "load_lk_dtb(): load lk_main_dtb dtb_img_size=210208"
  (expdb @132155064), "PCB_ID: EVB (MTK0754), dtb idx = 0" (@132155375),
  "dtbo_size : 59293" (@132155498), "dtb_overlay takes 20 ms" (@132155966).

The base DTB is mostly MTK reference (MT8797/MT6893). The board-specific part is the dtbo,
plus a few Retroid nodes in the base (mid_docking, ocp2131, aw87xxx).

## 1. Hardware inventory (stock DT + logs)

### 1.1 SoC, memory, boot chain
- OBS: model "MT6893", compatible "mediatek,MT6893" (dt0:4-5). The SoC family matches chopin
  (MT6891Z, same die). INF; confirm with the chipid in /proc/device-tree on the device.
- OBS: DRAM is 2 ranks of 4 GiB: 0x40000000+0x100000000 and 0x140000000+0x100000000
  ("orig_dram num: 0x2" expdb @132136495 and the lines after it).
  The base DT /memory is a placeholder that LK patches (dt0:823-826).
- OBS: LK reserves memory (mblock_reserve-R list, expdb @~132225000): gz 0x7f600000+0x800000,
  gz-log 0x7f400000, log_store 0x7ffbf000, atf 0x48c00000+0x200000,
  atf-ramdump 0xbff80000, atf-log 0xbfe00000, tee-secmem 0x7f000000+0x400000,
  SSPM 0x7feb0000, MCUPM 0x7f500000, PICACHU 0x5ff00000, aee_debug_kinfo 0x48080000,
  pstore 0x48090000+0xe0000, minirdump 0x48170000, pl-drambuf 0x48f00000, pl-boottag 0x49000000,
  framebuffer 0x7e3b0000+0xc4e000, DPM 0xffe60000+0x190000, lk 0x48200000+0x900000,
  dtb 0x47c80000+0x80000.
- OBS: boot path is LK (AArch32) -> GenieZone EL2 -> kernel at EL1:
  "booting linux @ 0x40080000, ramdisk @ 0x51100000" (expdb @132222628),
  "jump to linux kernel 64Bit" (@132227264),
  "boot linux-64 via EL2, pc=0x40080000, x0=0x47c80000, mode=0x3c5" (@132274335).
  This is the same chain chopin documents (M6891-docs chopin/uefi/archive/UEFI-PORT.md:119-121).
- OBS: the stock LK cmdline includes console=ttyS0,921600n1 and bootopt=64S3,32N2,64N2
  (dt0:11; expdb @132226565).

### 1.2 Storage
- OBS: UFS ufshci@11270000 "mediatek,mt8183-ufshci", vcc-supply = MT6359 VEMC LDO (phandle 0x76, dt0:2119-2125)
  (dt0:3307-3320). UFS part SK hynix HN8T05DEHKX073 (FINDINGS.md D11).
- OBS: microSD on mmc1 (mmc@11240000, "mediatek,mt6779-mmc", 4-bit, UHS up to DDR50,
  cd-gpios GPIO23 active-low, vmmc = MT6360 LDO5 VMCH, vqmmc = MT6360 LDO3 VMC) (dt0:3278-3305).
  The dtbo sets sdcard_det_en/hlact on mt6360_ldo (dtbo:188-191).
- OBS: mmc0 (eMMC, 8-bit) is "okay" in the base DT (dt0:3250-3276). It is not used on a UFS board (INF).

### 1.3 PMICs / regulators
- OBS: MT6359P main PMIC on pwrap@10026000 ("mediatek,mt6885-pwrap" + "mediatek,mt6359-pmic",
  "mediatek,mt6359p-regulator") (dt0:1772-1883). It provides RTC (dt0:2218), keys (pwrkey/homekey irqs),
  ACCDET, AUXADC, the fuel gauge and the VIBR LDO.
- OBS: 3x MT6315 on SPMI (slave ids 6, 7, 3) for the CPU/GPU/VCORE bucks (dt0:6993, 7034, 7075).
- OBS: MT6360 on i2c5 (0x34 PMU/charger, 0x1a PMIC bucks, 0x64 LDOs, 0x4e TCPC).
  Bucks VMDLA/VDRAM1, LDO6 VMDDR, LDO7 VDRAM2, LDO1 VFP, LDO2 VTP (touch), LDO3 VMC, LDO5 VMCH
  (dt0:6528-6711; dtbo:2002-2040). IRQ GPIO24 (dtbo:635), TCPC IRQ GPIO25 (dtbo:652).
- OBS: external bucks on i2c6: ext_buck_vmddr@51 and ext_buck_vufs12@56 (dt0:6731-6750).

### 1.4 Charger / fuel gauge / battery
- OBS: primary charger MT6360 (dt0:6562-6600). Secondary charger "sgm,sgm4151x" on i2c3@0x1a,
  IRQ GPIO5, chg-en GPIO127, named "secondary_chg" (dtbo:338-365). The algorithm is "DualSwitchCharging" (dtbo:332).
- OBS: the populated chip is SGM41513. The kernel log has "[sgm41513]zqb charge enable state" (expdb @133083772).
- OBS: fuel gauge is the MT6359 internal gauge ("mediatek,mt6359_gauge", battery profile tables) (dt0:6904-6961).
  No discrete gauge appears in the DT.
- 2026-12-03 misc20 (research/misc-hw.md): capacity on mainline = rp4pro-adc-battery (MT6359 BATADC +
  stock OCV table from bat_gm30, MT6360 CHG_STAT/FOD_STAT read only), image 18m, untested on device.

### 1.5 Display path, panel, backlight
- OBS (from the LK log): the panel is LK driver "fc11339_wuxga_7", 750x1334, DSI video mode
  BURST_VDO_MODE, 3 lanes, RGB888, PLL_CLOCK 312 MHz, vsync 4 / vbp 17 / vfp 23,
  hsync 3 / hbp 72 / hfp 74 (expdb @132168922, @132168975, @132169226, @132161167, @132161397).
  LK reads ID bytes "68 52 2" ("moorechip lcm_init read display id: 68 52 2", expdb @132176652),
  so the controller vendor is probably Moorechip. INF; confirm by reading the panel ID registers.
- OBS: LK probes fc11339_wuxga_6 first. Its compare_id reads 68 52 02 and the driver is rejected. LK then probes
  fc11339_wuxga_7, which accepts the same ID (LK log window starting near expdb @132160000).
  INF: at least two panel variants exist, told apart by ID. A mainline driver should check the ID or support both.
- OBS: kernel side, dsi0 has panel@0 compatible "nt36672a,rt4801,vdo" (dtbo:894-925).
  The stock kernel contains that compatible (strings Image). The DT name is a reused reference name.
  The real init sequence lives in the stock kernel code or the LK code, not in the DT.
  Panel GPIOs: lcm-vdd18 GPIO14, lcm-vdd28 GPIO13, reset GPIO42, mcu-gpios GPIO22, bias GPIO27/28 (dtbo:897-901).
  TE on GPIO41 (dtbo fragment@6, gpio_init pin41 = DSI_TE).
- OBS: LCD bias is "mid,ocp2131" on i2c6@0x3e (dt0:6760). The dtbo adds "mediatek,i2c_lcd_bias"@0x3e (dtbo:2050).
- OBS: the LK framebuffer is at 0x7e3b0000, size 0xc4e000 ("FB base = 0x7e3b0000", expdb @132170144).
  OVL layers use 750x1334 BGRA8888 with pitch 3000 (ovl0) and pitch 3072 (ovl1 / logo) (expdb @132178250).
  UNK: which stride the live scanout buffer has at kernel handoff. Confirm by trying a simple-framebuffer at 3000 and at 3072.
- OBS: backlight is disp_pwm0@1100e000 ("mediatek,mt6885-disp-pwm") (dt0:4737) driven by
  "mediatek,disp-pwm-leds" (dt0:2240-2248), pin GPIO40 DISP_PWM (gpio_init). Kernel log:
  "leds_mtk_pwm ... Set lcd-backlight", "mediatek-disp-pwm 1100e000.disp_pwm0" (expdb @133439705).
- OBS: dsi1@1410e000 exists (dt0:5068). The dtbo only enables dsi0 + mipi_tx_config0 (dtbo:886-933).

### 1.6 Touch
- OBS: Hynitron CST-series touch on i2c0@0x1a ("mediatek,cap_touch"), IRQ GPIO21 (EINT21, falling),
  reset GPIO20, vtouch-supply MT6360 LDO2 VTP, display-coords 750x1334, 5 touches (dtbo:1119-1138).
- OBS: the driver runs ("[HYN]hyn_resume: Enter", expdb @133438884). The stock kernel carries
  cst1xx/cst3xx/cst6xx/cst8xx/cst92xx/cst644K code paths (strings Image).
  UNK: the exact IC. Confirm from the [HYN] probe lines in dmesg or by reading the chip ID over i2c.
- OBS: the dtbo also has a "novatek,NVT-ts-spi" node on spi0 with the same GPIO20/21 (dtbo:466-485).
  INF: this is a reference leftover; only the Hynitron driver shows up in the logs.

### 1.7 Keys
- OBS: the MTK keypad kp@10010000 "mediatek,kp" (dt0:2266) has hw map <0x73 0x72 ...> (VOLUMEUP, VOLUMEDOWN)
  on KPCOL0/KPCOL1 = GPIO154/155 (dtbo:2292-2308; gpio_init). sw-pwrkey 0x74 = power via MT6359 PWRKEY.
  This is the same keypad config as chopin (M6891-docs chopin/uefi/archive/UEFI-PORT.md:98).
- OBS: no gpio-keys node exists. The gamepad buttons are not in the DT (see 1.17).

### 1.8 Fan
- OBS: Retroid "mid_custom" node: fan-gpios GPIO18, pinctrl fan_pwm = GPIO148 mode 1 (dtbo:136-143, 197-207).
  GPIO148 mode 1 = PWM_1 (M6891 drivers/pinctrl/mediatek/pinctrl-mtk-mt6893.h:1561).
  So the fan runs from general PWM channel 1 of pwm@11006000 ("mediatek,pwm", dt0:3903).
  The driver is drivers/misc/mediatek/mid/mid_custom.c, with strings "fan_pwm", "pinctrl_fan" (strings Image).
- OBS: GPIO18 is also listed as gpio_docking_det / EINT18 of "mid_docking" (dt0:7721-7728).
  UNK: what GPIO18 does on the board (fan enable or dock detect). Confirm with a schematic or a GPIO dump during fan on/off.

### 1.9 Audio
- OBS: MT6359 codec + AFE mt6885-afe-pcm@11210000 (dt0:7432). Machine "mediatek,mt6885-mt6359-sound"
  with speaker-codec = speaker_amp (dt0:7481-7492).
- OBS: 2x Awinic "awinic,aw87xxx_pa" on i2c7 @0x58 and @0x5a (dt0:6785-6798). Both probe ("[Awinic] [7-0058]",
  "[7-005a]", expdb @133442063). UNK: exact part (aw87390 / aw87519 / aw87559...). Confirm from the chip ID register 0x00.
- OBS: "mediatek,speaker_amp"@0x34 on i2c6 (dt0:6752). It probes ("speaker_amp 6-0034: mtk_spk_i2c_shutdown",
  expdb @133442350). smart_pa EINT is GPIO31 (dtbo:2216-2224). The stock kernel has aw883xx_smartpa and tfa98xx drivers (strings Image).
  UNK: which chip sits at 6-0034. INF: an I2S smart PA on I2S3 (pins 32-35 set to I2S3/I2S0 in gpio_init).
- OBS: headset jack via MT6359 ACCDET (dtbo:313-326).
- OBS: the Retroid audio/screen GPIO driver is drivers/misc/retrostation/hdmi.c (expdb @133437629). It names
  speaker_en, speaker_pa_power, boost_en and SCREEN_EN GPIOs (strings Image).

### 1.10 Wi-Fi / BT / GPS
- OBS: CONNAC2 inside the SoC: consys@18000000 "mediatek,mt6893-consys", wifi@18000000, bt@18000000, fm, gps
  (dt0:6191-6230). Calibration comes from nvdata (dumps/fw167 has nvdata/nvram).

### 1.11 USB / Type-C / DP alt mode
- OBS: ssusb mtu3 usb0@11201000 (dt0:3170). extcon_usb carries "not_support_u3" and bypss-typec-sink (dt0:3240-3247).
- OBS: the TCPC is MT6360 ("type_c_port0", RichtekTCPC, DP alt mode DFP_D pins C/D/E) (dt0:7833-7900).
- OBS: mux and redriver are GPIO-driven only:
  - fusb304 (USB3 2:1 switch): sel GPIO111, enable GPIO110 (dtbo:986-1048).
  - ptn36241g (redriver): c1 GPIO113, c2 GPIO112 (dtbo:949-1035).
  - usb_c_pinctrl: sel 0x6f, c1 0x71, c2 0x70 (dtbo:106-134).
  - extcon dp-en GPIO112 (dtbo:1054).
- OBS: i2c6@0x50 has "mediatek,usb_dp" / "mediatek,dp_switch" (dtbo:417, 2057). UNK whether a real device answers at 0x50.
- OBS: DP controller dp_tx@14800000 "mediatek,mt6885-dp_tx" (dt0:5254-5261).
- OBS: odin_fpga / odin_fpga_irq nodes: 5V en GPIO15, 1V2 en GPIO158, 3V3 en GPIO159, fpga_rstn GPIO8,
  audio channel GPIO11, hdmi_hpd GPIO7 (dtbo:159-183). INF: these come from a sibling design with an FPGA HDMI path.
  Confirm whether anything is populated on the RP4 Pro (it has no HDMI port).

### 1.12 Thermal
- OBS: SoC thermal therm_ctrl@1100b000 (LVTS) (dt0:4046). Board NTCs tboard_thermistor1..3 on AUXADC ch0-2
  (dt0:4054-4072). MT6315 thermal interrupts (dt0:4075). AUXADC "mediatek,mt6768-auxadc" (dt0:4081).

### 1.13 GPU
- OBS: Mali (Valhall, G77) mali@13000000 "mediatek,mali", "arm,mali-valhall" (dt0:4098-4104).

### 1.14 Vibration motor
- OBS: "regulator-vibrator", vib-supply = MT6359 VIBR LDO (phandle 0x13, 1.2-3.3 V) (dt0:602-609, 1976-1982).
  The dtbo also has the legacy "mediatek,vibrator" in odm (dtbo:97-103).
- 2026-12-03 misc20: mainline regulator-haptic on VIBR, 1.2-3.3 V (stock strength range), image 18m
  (research/misc-hw.md s4), untested.

### 1.15 LEDs
- OBS: MT6360 rgbled with 4 channels (dt0:6615-6619). The odm led@0..5 are placeholders (led_mode 0).
  led@6 lcd-backlight has led_mode 5 (dtbo:41-95). UNK: whether an RGB/charge LED is wired.
- 2026-12-03 misc20: the stock kernel does not build its MT6360 RGB LED driver (CONFIG_MT6360_PMU_RGBLED
  not set; stock /sys/class/leds = lcd-backlight + vibrator), so stock Android never drives the sinks;
  ISINK1 stays in hardware charge-indicator mode. Mainline node: ISINK2/3 software LEDs, ISINK1
  disabled until the device shows where an LED is (misc-hw.md s5, tests L0-L3).

### 1.16 Other
- OBS: IR TX PWM GPIO127 (dtbo:426-463; GPIO127 is also the SGM chg-en, dtbo:351). Cameras, NFC and fingerprint
  are reference leftovers (dtbo fragments 30-59; goodix_fp). INF: the RP4 Pro has no camera, NFC or FP. Not needed.

### 1.17 Buses with child devices, and gamepad candidates

All AP i2c nodes use the vendor "mediatek,i2c" compatible and carry no status property (dt0:6429-6890).
Pin mode comes from LK gpio_init_default (dtbo:2170). It was decoded against the M6891 pinctrl table.

| Bus | Pins (mode) | Children (stock DT + dtbo) | Notes |
|---|---|---|---|
| uart0 serial@11002000 | GPIO92/93 URXD0/UTXD0 | console ttyS0 921600 | console (dt0:11, 3150) |
| uart1 serial@11003000 | GPIO94/95 URXD1/UTXD1 | none; dtbo enables it with uart1 pinctrl states | dtbo:1058-1117 |
| i2c0 @11015000 | GPIO204/205 | hynitron touch @0x1a | dtbo:1119-1138 |
| i2c1 @11d00000 | GPIO118/119 muxed to SCP_SCL0/SCP_SDA0 (mode 2) | none | the bus belongs to the SCP, not the AP |
| i2c2 @11d01000 | GPIO141/142 | camera placeholders only | |
| i2c3 @11cb0000 | GPIO160/161 | SGM41513 @0x1a; "mediatek,nfc" @0x08 placeholder | |
| i2c4 @11d02000 | GPIO139/140 | camera placeholders | |
| i2c5 @11f00000 | GPIO202/203 | MT6360 (0x34/0x1a/0x64/0x4e) | 3.4 MHz push-pull |
| i2c6 @11f01000 | GPIO200/201 | ext_buck 0x51, 0x56; speaker_amp 0x34; ocp2131 0x3e; usb_dp/dp_switch 0x50 | |
| i2c7 @11d03000 | GPIO124/125 | aw87xxx 0x58, 0x5a | |
| i2c8 / i2c9 | GPIO122/123, 120/121 | camera placeholders | |
| i2c10/11 | - | none (fifo_only) | |
| i2c12 / i2c13 | GPIO168/169, 170/171 (mode 6) | none in the DT | pins are muxed as I2C but nothing is declared |
| spi0 @1100a000 | GPIO103-106 SPI0_A | novatek ts placeholder | |
| spi1 | GPIO156/157 SPI1_A_CLK/CSB only | none | GPIO158/159 are odin power enables |
| SCP SPI2 | GPIO114-117 SCP_SPI2 (mode 2) | n/a (SCP side) | something sits on the SCP SPI |

Gamepad source, evidence:
- OBS: RsMapping librsinput.so has uart_init / read_uart_data / uart_poll_frame and cfsetispeed/cfsetospeed.
  It opens /dev/rscom, plus /dev/rsinput, /dev/rstouch, /dev/uinput. It also reads
  /sys/class/hwmon/hwmon1/device/gpio{8..12}_adc0 and gpio21_adc1, and /sys/devices/platform/rsgpio/driver_ctl
  (strings librsinput). It mentions /dev/adckey and /dev/aynkey too (AYN code base heritage, INF).
- OBS: the only general UART enabled beyond the console is uart1 (GPIO94/95). LK pre-muxes those pins to UART1.
- INF: the controls MCU most likely talks to the AP over UART1 (ttyS1), with /dev/rscom a
  ueventd symlink or a node made by the Retroid kernel driver. Confirm with
  `ls -l /dev/rscom /dev/ttyS*`, `cat /proc/tty/driver/*`, or the vendor ueventd.rc / init.mt8797.rc
  (needs the vendor partition or root), then sniff ttyS1 at its baud rate.
- INF, second candidates: an MCU on the SCP buses (SCP_I2C0 on GPIO118/119, SCP_SPI2 on GPIO114-117).
  The SCP would then forward the data, and that path is hard on mainline. Third: i2c12/i2c13, whose pins are
  muxed as I2C with no DT child, which suggests userspace i2c-dev access.
- UNK: the "gpioN_adcM" hwmon files may be analog stick or trigger readings exposed by a Retroid driver.
  Confirm on the device with `ls /sys/class/hwmon/*/device/`.

## 2. Status per block: MT6891-Mainline tree vs upstream

Legend: "M6891" = supported in MT6891-Mainline branch 7.3.4-mt6893-xiaomi-chopin @48783d25aae2.
"upstream" = torvalds master @0810bd27d7bb. Paths are relative to the kernel tree.
URL form: https://github.com/MT6891-Mainline/linux/blob/48783d25aae2/<path>.

| Block | RP4 Pro part | M6891 | Upstream | Gap / RP4 work |
|---|---|---|---|---|
| Clocks | MT6893 | OBS: drivers/clk/mediatek/clk-mt6893-*.c (topckgen, infra_ao, apmixed, mm, mfg, pg...) | OBS: no clk-mt6893 upstream | none if M6891 is used |
| Pinctrl | MT6893 | OBS: drivers/pinctrl/mediatek/pinctrl-mt6893.c, mt6893.dtsi:383 | OBS: pinctrl-mt6893.c present | none |
| Power domains | scpsys | OBS: "mediatek,mt6893-power-controller" mt6893.dtsi:6193 | OBS: mtk-pm-domains.c has mt6893 | none |
| PMIC MT6359P | pwrap | OBS: mtk-pmic-wrap.c:2464 "mediatek,mt6893-pwrap" (mt6873 data); mfd mt6397-core (mt6359); CONFIG_REGULATOR_MT6359=y | OBS: mt6873-pwrap + mt6359 MFD/keys/accdet/auxadc upstream; no mt6893-pwrap | none |
| MT6315 x3 | SPMI | OBS: spmi-mtk-pmif.c:874 "mediatek,mt6893-spmi"; mt6315-regulator.c | OBS: mt6873-spmi + mt6315-regulator upstream | check slave ids 3/6/7 against chopin |
| MT6360 | i2c5 | OBS: chopin dts:2928-2980 (mfd, charger, adc, tcpc); CONFIG_REGULATOR_MT6360=y; IRQs GPIO24/25 match the RP4 dtbo | OBS: upstream | node can be copied nearly verbatim |
| Secondary charger SGM41513 | i2c3@0x1a | MISSING (no sgm4151x/41513 match) | MISSING. Upstream has sgm41542_charger.c ("sgmicro,sgm41542") and bq256xx (bq25600/25601). INF: SGM41513 is register-similar to bq25601; confirm against the datasheet | can be left off for first boot (MT6360 charges alone) |
| Fuel gauge | MT6359 gauge | MISSING (chopin uses BQ27Z561 + chopin_adc_battery.c) | MISSING | done as a voltage estimate: rp4pro-adc-battery (MT6359 BATADC + stock OCV table, MT6360 status read only), branch rp4pro-misc20, untested (misc-hw.md) |
| UFS | ufshci@11270000 | OBS: mt6893.dtsi:3136 "mediatek,mt6893-ufshci","mediatek,mt8183-ufshci" + ufsphy; rootfs on UFS LUN2 works (M6891-docs 01-boot.md:30-32) | OBS: ufs-mediatek (mt8183/mt8195) | same SoC; check the vcc regulator (RP4 vcc-supply differs from chopin ufs_fixed_vcc) |
| microSD | mmc1 | PARTIAL: mtk-sd.c in tree; chopin has no SD node; mt6893.dtsi mmc0 uses "mediatek,mt6885-mmc" (no driver match) | OBS: mtk-sd "mediatek,mt6779-mmc" | new node: mmc1 + MT6360 LDO3/LDO5 + cd GPIO23 (INF works) |
| UART | uart0/1 | OBS: 8250_mtk "mediatek,mt6577-uart", mt6893.dtsi:3034-3050 | OBS: upstream | none |
| I2C | i2c0-13 | OBS: i2c-mt65xx "mediatek,mt8192-i2c", mt6893.dtsi:5602+ | OBS: upstream | none |
| SPI | spi0-7 | OBS: spi-mt65xx "mediatek,mt6765-spi" | OBS: upstream | none |
| Keys (vol) | kpd | OBS: drivers/input/keyboard/mtk-kpd.c:229 "mediatek,kp" (vendor), mt6893.dtsi:2344-2349 (same map 0x73/0x72) | INF: upstream mt6779-keypad likely compatible | none |
| Power key | MT6359 | OBS: mtk-pmic-keys "mediatek,mt6359-keys"; chopin power key works (04-power.md:38-40) | OBS: upstream | none |
| Display engine | mmsys/ovl/dsi0 | OBS: vendor mediatek_v2 DRM (drivers/gpu/drm/mediatek/mediatek_v2/, 73 files); mt6873-dsi mt6893.dtsi:4370 | MISSING: upstream mtk_dsi has no mt6873/mt6885/mt6893 | reuse the M6891 vendor stack |
| Panel fc11339 750x1334 3-lane video | dsi0 | MISSING: chopin has only panel-k10a-bringup.c (DSC, 1080x2400) | MISSING | BLOCKER for native display. Needs a new panel driver; init sequence must be pulled from the stock kernel ("nt36672a,rt4801,vdo") or LK (fc11339_wuxga_6/7) |
| LCD bias OCP2131 | i2c6@0x3e | MISSING | INF: tps65132-regulator (CONFIG_REGULATOR_TPS65132=m in chopin_defconfig:883) may fit; OCP2131 is commonly a TPS65132 pin/reg clone; confirm with the datasheet | needed for the panel; LK leaves it on, so simplefb works without it |
| Backlight | disp_pwm0 | OBS: mediatek_v2 "mediatek,mt6885-disp-pwm" | OBS: pwm-mtk-disp (mt8183...), not mt6893 | INF: mt8183-disp-pwm data likely fits |
| Boot framebuffer | 0x7e3b0000 | OBS: chopin uses simple-framebuffer (chopin dts:245-253); CONFIG_FB_SIMPLE is off (chopin_defconfig:1054) | OBS: simplefb/simpledrm upstream | first-boot display path |
| Touch Hynitron CST | i2c0@0x1a | MISSING (chopin: Novatek SPI; hynitron_cstxxx.c is in tree but not configured) | OBS: hynitron_cstxxx.c "hynitron,cst340" only (cst3xx protocol), M6891 hynitron_cstxxx.c:485 | INF: works if the IC is cst3xx-family; else port the stock driver |
| Fan | PWM_1 + GPIO18 | MISSING: no "mediatek,pwm" driver; pwm-fan built as =m (chopin_defconfig:752) | PARTIAL: pwm-mediatek has no mt6893 (has mt8183, mt6795, mt6991); pwm-fan OBS | add mt6893 data to pwm-mediatek (INF: mt8183-like) + pwm-fan node. Important for a handheld that throttles |
| Thermal | LVTS + NTC | OBS: lvts_thermal.c:2635 "mediatek,mt6893-lvts-ap" (+mcu) | MISSING mt6893 in upstream lvts | NTCs: INF generic-adc-thermal over mt6577_auxadc (mt6765 compatible upstream) |
| GPU Mali-G77 | mali@13000000 | OBS: panfrost_drv.c:1194 "mediatek,mt6893-mali"; locked at 350 MHz, no DVFS (03-gpu.md) | MISSING mt6893/G77 upstream (FINDINGS E4) | reuse as is |
| Audio codec MT6359 + AFE | | OBS: sound/soc/mediatek/mt8192/mt6893-mt6359.c, codecs/mt6359.c, mt6359-accdet.c | PARTIAL: mt6359 codec + accdet upstream; no mt6893 AFE upstream | machine driver needs RP4 amp topology |
| Speaker PA aw87xxx x2 | i2c7 | MISSING as "awinic,aw87xxx_pa" | PARTIAL: aw87390.c upstream (and in tree) | INF: fits if the parts are AW87390; confirm the chip ID |
| speaker_amp @6-0034 | i2c6 | MISSING | UNK until the chip is identified (aw883xx -> aw88395/aw88399/aw88166 family upstream) | identify the chip first |
| Headset ACCDET | MT6359 | OBS: mt6359-accdet in tree | OBS: upstream | wired (audio patch 0001/0002): binds, "rp4pro Headset Jack" created; plug/unplug switching not yet observed on device (misc-hw.md J0-J4) |
| Wi-Fi/BT CONNAC2 | consys | OBS: drivers/misc/mediatek/connectivity/{conninfra,wlan_drv_gen4m,bt/mt66xx}, conninfra/platform/mt6893; works (06-wireless.md) | MISSING upstream | reuse; needs RP4 nvdata WIFI/BT files |
| USB device | mtu3 + tphy | OBS: gadget works (12-usb.md:3-6); chopin dts:2334 tphy | OBS: mtu3 + tphy upstream | reuse; host mode broken on chopin too |
| USB host/OTG | | BROKEN: "port enable fails" (12-usb.md:20-27) | - | shared gap |
| Type-C TCPC | MT6360 | OBS: tcpci_mt6360, /sys/class/typec/port0 works | OBS | reuse |
| SS mux fusb304 / redriver ptn36241g | GPIO only | MISSING | MISSING (ptn36502 is a different, I2C part; gpio-sbu-mux is SBU only) | needs a small GPIO typec-mux/retimer driver for flip + DP |
| DP alt mode / dp_tx | dp_tx@14800000 | PARTIAL: mediatek_v2/mtk_dp.c in tree, mt6893.dtsi:4754; chopin has no DP, so untested | MISSING | later-stage work |
| Vibration | MT6359 VIBR LDO | not used by chopin (it has aw8697 haptics) | OBS: regulator-haptic.c ("regulator-haptic") | node added (rp4pro-misc20, 1.2-3.3 V), untested |
| LEDs | MT6360 rgbled | OBS: leds-mt6360 in tree | OBS: upstream | node added (ISINK2/3; ISINK1 disabled to keep the hw charge light), UNK which sink is wired |
| SCP | scp@10700000 | PARTIAL: chopin loads SCP firmware; sensor channel not working (07-sensors.md) | PARTIAL: mtk_scp for mt8183/8192/8195 only | matters only if the gamepad sits behind the SCP |
| Gamepad MCU | INF uart1 | MISSING (no RP4-specific code) | MISSING | BLOCKER for usable controls: reverse the protocol (librsinput) and write a serdev/serio input driver or a userspace daemon |
| Retroid GPIO/audio glue (rsgpio, retrostation/hdmi.c, mid_custom) | | MISSING | MISSING | reimplement as gpio-hog / regulator-fixed / proper drivers as needed |
| Suspend | | BROKEN (forbidden on chopin, OLED burn-in) (04-power.md:15-24) | - | shared gap; RP4 is LCD, so the burn-in risk does not carry over (INF) |

Collabora dimensity-next: OBS: the tip is 819f78aa from 2025-03-20 (GitLab API). It has
arch/arm64/boot/dts/mediatek/mt6893.dtsi + mt6893-pinfunc.h and no MT6893 board DTS.
INF: it is older than the M6891 tree and lacks the vendor display/Wi-Fi ports, so it is not the better base for RP4 bring-up.

## 3. How chopin boots from stock LK (and what it means for RP4)

- OBS: boot.img is mkbootimg header v2; LK reads it, applies the dtbo partition, then jumps
  (M6891-docs chopin/linux/01-boot.md:11; chopin/linux/archive/BOOT-CHAIN.md:44-62).
- OBS: **the boot.img dtb section must stay the STOCK DTB.** A self-built DTB fails in two ways.
  A raw DTB is refused by LK ("ufdt_overlay_do_fixups(): No node __symbols__ in main dtb ... ufdt_apply_overlay() failed! /
  boot image dtb_overlay fail"). A DTB wrapped in a DT-table container passes LK but dies in early kernel
  (01-boot.md:27-28; BOOT-CHAIN.md:56-62; UEFI-PORT.md:155-160). The dtbo __fixups__ need about 60 symbols from the base tree.
  - RP4 equivalent: OBS. The RP4 dtbo __fixups__ references 49 base labels (reserved_memory, chosen, charger, odm, pio,
    mt6360_*, mtkfb, dsi0, i2c0..9, apuart1, keypad, touch, ...) (dtbo:2467+). The base has __symbols__ (dt0:7954).
    The LK strings include "boot image dtb_overlay fail", "dt_table_header magic is not correct",
    "failed to perform fixups in overlay" (strings lk). So the RP4 LK has the same constraint.
- OBS: **the kernel discards LK's FDT and uses an embedded one.** In setup_arch(), right after setup_machine_fdt(),
  M6891 swaps in arch/arm64/kernel/chopin-board.dtb, which is linked into the Image via chopin-dtb.S
  (.incbin). It calls early_init_dt_verify() + early_init_dt_scan_chosen() again, and copies LK's
  /chosen/atag,devinfo across (arch/arm64/kernel/setup.c:284-520, comment at 474-496; arch/arm64/kernel/chopin-dtb.S;
  arch/arm64/kernel/Makefile:94-99; chopin-board.dts just #includes boot/dts/mediatek/mt6893-xiaomi-chopin.dts).
  - Consequence: LK's runtime patches (/memory, mblock reserved-memory, framebuffer, atags) are lost. The board DTS must
    hardcode a memory map that matches LK. The tree dumps LK's tree as "CHOPIN-LKDT" lines for that purpose (setup.c:284-336).
    For RP4, use the LK mblock list in section 1.1 (from expdb) and re-check with that dump on first boot.
- OBS: cmdline: CONFIG_CMDLINE_FORCE=y with the cmdline in chopin_defconfig:90-91. LK's cmdline is ignored
  (BOOT-CHAIN.md:64-74). LK itself still parses "bootopt=" from the boot.img header to choose a 32- or 64-bit kernel
  (UEFI-PORT.md:123-131). OBS: the RP4 header carries "bootopt=64S3,32N2,64N2"; LK string "bootopt=" (strings lk).
- OBS: the kernel payload is gzip with FLG=0 (no FNAME), or LK prints "decompress kernel image fail!!!" (UEFI-PORT.md:131).
  The RP4 stock kernel is gzip FLG=0 (boot_a.img offset 2048: 1f 8b 08 00). The RP4 LK has the same error string (strings lk).
- OBS: load addresses: kernel 0x40080000, ramdisk 0x51100000, tags/dtb 0x47c80000, page 2048. These are identical on chopin
  (UEFI-PORT.md:92-93) and RP4 (boot_a.img header). GZ enters the kernel at EL1 (mode 0x3c5), so no KVM
  (04-power.md KVM table; expdb @132274335).
- OBS: the chopin initramfs mounts the rootfs from a UFS partition and copies nvdata/vendor firmware before switch_root
  (BOOT-CHAIN.md:113-143).
- LK-side requirements for RP4: OBS the bootloader is unlocked (FINDINGS D8). Keep the dtbo_a partition as is.
  Keep the stock DT-table-wrapped dtb section (210272 bytes) in the custom boot.img. Keep header v2 + bootopt. INF: there is
  then no need to touch lk, dtbo or vbmeta beyond what an unlocked orange boot already allows.
  Confirm by booting a repacked stock kernel first (no device write is implied by this report).

## 4. Can the chopin DTS be the template?

- INF: yes for the SoC layer. M6891 mt6893.dtsi (6945 lines, derived from the chopin stock DTB but rewritten to
  mainline compatibles) covers the same MT6893 die. The RP4 base DT uses the same SoC block addresses
  (UFS 0x11270000, uart 0x11002000/0x11003000, i2c bases, dsi0 0x1400e000, mali 0x13000000, consys 0x18000000).
  Confirm by diffing reg properties of dt0 against mt6893.dtsi.
- The board file mt6893-xiaomi-chopin.dts (3562 lines) is mostly decompiled vendor nodes. For RP4, start a new
  mt6893-retroid-rp4pro.dts from mt6893.dtsi and copy over only what applies. RP4-specific values:
  - memory: 2 x 4 GiB (section 1.1); reserved-memory from the RP4 LK mblock list, including framebuffer 0x7e3b0000+0xc4e000,
    pstore 0x48090000 (same as chopin), DPM 0xffe60000 (chopin dts:494-819 is the pattern).
  - chosen: simple-framebuffer reg 0x7e3b0000, 750x1334, a8r8g8b8, stride 3000 or 3072 (UNK, see 1.5); cmdline via CONFIG_CMDLINE.
  - i2c0: hynitron touch @0x1a (IRQ GPIO21, reset GPIO20, VTP supply), replacing chopin's bq27z561/bq2597x/xmusb350 (chopin dts:2804).
  - i2c3: SGM41513 @0x1a (IRQ GPIO5, en GPIO127).
  - i2c5: the MT6360 node can be copied (same IRQ GPIO24/25); add the LDO regulators for SD (LDO3/LDO5) and touch (LDO2).
  - i2c6: ocp2131 @0x3e, speaker_amp @0x34, ext bucks 0x51/0x56. Drop chopin's cs35l41 x2 / ext_buck@61 (chopin dts:3002-3083).
  - i2c7: aw87xxx @0x58/0x5a. Drop chopin's NFC/wl2866d (chopin dts:3084).
  - i2c9 / spi0 / spi1 / spi5: drop chopin's aw8697, bq2597x, Novatek, Goodix and st54 (chopin dts:3211, 3502+).
  - dsi0: new panel node (fc11339-class, 3 lanes, reset GPIO42, vdd18 GPIO14, vdd28 GPIO13, bias GPIO27/28, TE GPIO41,
    mcu GPIO22), replacing k10a/l16 DSC panels (chopin dts:3434-3500).
  - mmc1 (SD), fan (pwm-fan on PWM_1 + GPIO18), uart1 (gamepad), regulator-haptic, MT6359 ACCDET jack: all new.
  - sound: replace the cs35l41 speaker-codecs with the RP4 amps.

## 5. Suggested first-boot approach

1. Fork M6891 7.3.4-mt6893-xiaomi-chopin. Keep the embedded-DTB swap in setup.c, pointing chopin-board.dts at a new
   rp4pro DTS. Keep CONFIG_CMDLINE_FORCE with console=tty0, earlycon=mtk8250,mmio32,0x11002000
   (UART0 pads on RP4 are UNK), clk_ignore_unused, pd_ignore_unused, regulator_ignore_unused, and ramoops at 0x48090000
   (same pstore address as RP4 LK, section 1.1).
2. Minimal DTS: mt6893.dtsi + memory + reserved-memory + simple-framebuffer (enable CONFIG_FB_SIMPLE or CONFIG_DRM_SIMPLEDRM)
   + UFS + MT6359/MT6315/MT6360 + keypad/pmic-keys + mtu3/tphy gadget serial (the chopin debug channel, 12-usb.md).
   Leave vendor DRM, panel, Wi-Fi and GPU disabled.
3. Pack boot.img v2: gzip(FLG=0) Image, initramfs, the stock RP4 dtb section copied byte-for-byte from boot_a.img
   (DT table container, 210272 bytes), header cmdline starting with "bootopt=64S3,32N2,64N2", the same addresses and page
   size as stock. Flash only with the owner's go-ahead (device write).
4. Read pstore/ramoops or the USB serial console. Then add, in order: touch, SD, MT6360 charging, Wi-Fi/BT (vendor stack),
   panel driver (from the extracted init sequence), fan, audio, gamepad.

## 6. Blocking gaps (summary)

1. Gamepad: unknown protocol on (INF) UART1 / /dev/rscom. Without it the device has volume and power keys plus touch only.
2. Panel driver for fc11339_wuxga_6/7 (750x1334, 3 lanes, video). The init sequence is not in the DT. It has to be
   pulled from the stock kernel or LK. Until then, the LK framebuffer through simplefb is the only display.
3. Fan control: pwm-mediatek lacks MT6893 and the Retroid mid_custom logic. Without it there is a thermal risk under load (INF).
4. Fuel gauge (MT6359 internal) and the SGM41513 secondary charger have no driver.
5. Type-C SS mux/redriver (fusb304, ptn36241g) and DP alt mode: no drivers.
6. Shared M6891 gaps: GPU at 350 MHz without DVFS, USB host broken, suspend unsupported, sensors behind the SCP.

## 7. Open items to confirm (no device access was used)
- /dev/rscom target and baud rate; contents of the vendor ueventd.rc / init.mt8797.rc (vendor partition not yet dumped).
- Exact Hynitron IC, the aw87xxx part, the chip at 6-0034, and the OCP2131 register map.
- Which panel IDs fc11339_wuxga_6 expects (it rejected 68 52 02), and whether other RP4 Pro units ship that variant.
- Framebuffer stride at handoff (3000 vs 3072).
- GPIO18: fan enable or dock detect.
- UART0 test points on the RP4 board.
