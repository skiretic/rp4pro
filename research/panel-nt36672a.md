# RP4 Pro display panel: stock DSI init sequence (RE of stock kernel + LK)

Date: 2026-12-02. Sources:
- K = stock kernel Image from dumps/fw167/boot_a.bin (gunzip of kernel at page 2048, size 11691309),
  symbols via vmlinux-to-elf/kallsyms (base 0xffffff8008080000). Addresses below are kernel VAs.
- LK = dumps/fw167-adb/lk_a.img (file offsets).
- LOG = LK log in dumps/fw167-adb/expdb.img (byte offsets).
- Method: llvm-objdump + unicorn emulation of the driver functions with all external calls
  hooked (scratchpad panel-re/tools/emu.py; traces init_id30.txt / init_id68.txt).
Tags: OBS (seen in code/data/log), DER (computed from OBS), INF (inference), UNK.

## 0. Which driver / table is real (reconciles "nt36672a" vs "fc11339")
- OBS: kernel driver functions (static, file-local): lcm_probe 0xffffff800869756c, lcm_disable ..7898,
  lcm_unprepare ..790c, lcm_prepare ..7cf4, lcm_enable ..7dd4, lcm_get_modes ..7e48, lcm_dcs_write ..7ed8,
  mcu_power_control ..7f54, lcm_panel_init ..7fe8, lcm_setbacklight_cmdq ..a348, panel_ext_reset ..a3b8,
  panel_ata_check ..a438, set_mcu_power ..74e8, ocp2131_* ..6fe4-..721c. Driver name string
  "panel-nt36672a-rt4801-vdo", compatible "nt36672a,rt4801,vdo".
- OBS: lcm_panel_init reads DCS 0x04 (3 bytes) at 0xffffff8008698600, maps ID[0]: 0x30 -> screen_ID 0,
  0x68 -> 1, else -1 (cmp at ..8678/..8680) and passes it to mipi_read_back_screen_ID_set. The command
  table that follows does NOT depend on the ID (emulated with ID 0x30 and 0x68: identical writes).
- OBS (LOG @132176652 area): LK reads ID "68 52 2", rejects fc11339_wuxga_6 and uses fc11339_wuxga_7.
- OBS: LK holds two LCM_setting_table arrays (72-byte entries {u32 cmd; u8 count; u8 para[64]}):
  T1 at LK file 0xc2f44-0xc56ec and T2 at 0xc57e4-0xc7f8c. Both are byte-identical in content and order to
  the kernel's 137 register writes + 0x11/0x29 (compare script, diff = only that LK sends 11/29 with a
  0x00 parameter byte, count 1).
- DER: the kernel "nt36672a,rt4801" driver is a renamed copy of the fc11339 init; the name is a reused
  template, the table is the one LK uses for the boot logo. The running kernel sends exactly the table below.
- INF: the controller is NOT a Novatek NT36672A. Page select is "FF 30 / FF 52 / FF 0x" (pages 00..03),
  gamma in pages 02 (B0-C1 / D0-E1). NT36672A uses FF 10/20/24/.. + FB 01. ID 68 52 02. Exact vendor IC = UNK.

## 1. Power-on sequence (lcm_prepare -> lcm_panel_init), OBS from emulation trace
All GPIOs are re-requested each time with devm_gpiod_get(..., flags 7 = GPIOD_OUT_HIGH), set, then put.
DT (live.dts:1251-1262, all GPIO_ACTIVE_HIGH): reset = GPIO42, bias = GPIO27 (idx0), GPIO28 (idx1),
mcu = GPIO22, lcm-vdd18 = GPIO14, lcm-vdd28 = GPIO13.
Delays are mdelay() unrolled into __const_udelay(0x418958) x N (DER: 0x418958 = 1000 us * 4295).

    0xffffff8008698018  clear mcu-off flag (bss 0xffffff800a703db8 = 0)
    0xffffff8008698054  mcu   (GPIO22)    = 1
    0xffffff80086980a0  vdd18 (GPIO14)    = 1
                        mdelay(20)
    0xffffff80086981e0  bias[0] (GPIO27)  = 1
    0xffffff8008698230  bias[1] (GPIO28)  = 1
                        mdelay(20)
    0xffffff8008698340  reset (GPIO42) requested OUT_HIGH -> 1, then set 1 at ..83a0
                        mdelay(20)
    0xffffff80086984a8  reset = 0
                        mdelay(50)   (loop x20 = -50 at ..84ac)
    0xffffff80086984d0  reset = 1
                        mdelay(20)
    0xffffff80086985ec  set_maximum_return_packet_size(3); DCS read 0x04 x3 (panel ID)
    0xffffff80086986a8 .. 0xffffff800869a150  137 register writes (section 3)
    0xffffff800869a19c  DCS 0x11 (exit sleep), mdelay(120)
    0xffffff800869a1fc  DCS 0x29 (display on), mdelay(20)
    lcm_prepare then: mtk_panel_tch_rst (touch reset), audio_state_change("...",1). (OBS ..7da0-..7dbc)

- OBS: lcm-vdd28 (GPIO13) is never touched by the kernel driver (no "lcm-vdd28" string in K).
  INF: it is set by LK / left on; a mainline driver should still enable it before vdd18 (order UNK).
- OBS: ocp2131 (i2c6 0x3e) driver only READS regs 0x00-0x03 (ocp2131_dump_register 0xffffff800869715c,
  called from ocp2131_i2c_probe); no caller of ocp2131_write in K (xref scan of K text: 0 calls).
  OBS dmesg: reg00=0x0F reg01=0x0F reg02=0x00 reg03=0x13.
  INF: with TPS65132/SM5109-style coding (4.0 V + n*0.1 V) 0x0F = +5.5 V / -5.5 V. Whether LK programs
  them (LK has "mediatek,i2c_lcd_bias" strings) or they are chip defaults = UNK. The kernel bias
  "regulators" are just the two enable GPIOs 27/28.
- OBS: lcm_dcs_write (0xffffff8008697ed8): payload[0] <= 0xAF -> mipi_dsi_dcs_write_buffer, else
  mipi_dsi_generic_write. The inlined table uses the same split (GEN/DCS column below).

## 2. Power-off (lcm_disable is a no-op for DSI; lcm_unprepare 0xffffff800869790c), OBS
    ..7940 DCS 0x28 (display off), msleep(50)
    ..7990 DCS 0x10 (enter sleep), msleep(50)
    ..7a18 reset (GPIO42) = 0   (requested OUT_HIGH first -> brief high glitch)
           mdelay(20)
    ..7b68 bias[1] (GPIO28) = 0
    ..7bc8 bias[0] (GPIO27) = 0
    ..7c24 vdd18  (GPIO14) = 0
    ..7cbc queue_delayed_work(mcu_power_control, 125 jiffies); set mcu-off flag; audio_state_change(0)
    mcu_power_control (0xffffff8008697f54): if flag still set -> mcu (GPIO22) = 0.
- INF: GPIO22 "mcu" powers the gamepad/controller MCU, not the panel: it is held on while the screen is on
  and dropped ~125 jiffies after screen off; set_mcu_power() is also called from 0xffffff8008a5b50c/..b54c
  (outside the panel driver). For mainline keep it out of the panel driver (or a regulator-fixed).

## 3. Init table (137 writes before 0x11/0x29), mainline style
```c
static int rp4pro_panel_on(struct mipi_dsi_device *dsi)
{
	struct mipi_dsi_multi_context dsi_ctx = { .dsi = dsi };

	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x30);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x52);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x01);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xe3, 0x00);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x20, 0xa0);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x25, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x28, 0x4f);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x29, 0xc5);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x2a, 0x35);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x37, 0x9c);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x38, 0xa7);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x39, 0x2c);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x44, 0x00);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x49, 0x7c);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x59, 0xfe);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x5c, 0x00);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x80, 0x20);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x91, 0x67);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x92, 0x67);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa0, 0x55);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa1, 0x50);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa3, 0x58);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa4, 0x9c);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa7, 0x02);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa8, 0x01);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xa9, 0x61);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xaa, 0xfc);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xab, 0x28);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xac, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xad, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xae, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xaf, 0x03);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb0, 0x08);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb1, 0x26);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb2, 0x28);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb3, 0x28);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb4, 0x03);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb5, 0x08);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb6, 0x26);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb7, 0x08);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb8, 0x26);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x30);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x52);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x02);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb0, 0x02);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb1, 0x0a);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb2, 0x0a);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb3, 0x1c);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb4, 0x1f);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb5, 0x37);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb6, 0x12);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb7, 0x29);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb8, 0x0c);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb9, 0x03);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xba, 0x11);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xbb, 0x10);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xbc, 0x12);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xbd, 0x14);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xbe, 0x17);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xbf, 0x0e);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xc0, 0x16);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xc1, 0x05);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd0, 0x05);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd1, 0x0a);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd2, 0x0a);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd3, 0x20);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd4, 0x23);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd5, 0x32);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd6, 0x16);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd7, 0x2d);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd8, 0x0e);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xd9, 0x03);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xda, 0x11);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xdb, 0x10);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xdc, 0x12);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xdd, 0x14);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xde, 0x17);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xdf, 0x0e);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xe0, 0x16);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xe1, 0x07);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x30);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x52);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x03);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x04, 0xa1);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x05, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x06, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x07, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x08, 0x86);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x09, 0x87);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x24, 0xa1);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x25, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x26, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x2a, 0x36);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x2b, 0x36);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x34, 0xa1);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x35, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x36, 0x60);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x40, 0x82);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x41, 0x83);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x42, 0x80);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x43, 0x81);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x45, 0x32);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x46, 0x33);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x48, 0x34);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x49, 0x35);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x50, 0x02);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x51, 0x01);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x52, 0x04);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x53, 0x03);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x55, 0x36);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x56, 0x37);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x58, 0x38);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x59, 0x39);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x80, 0x0e);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x81, 0x02);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x82, 0x0f);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x83, 0x0f);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x84, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x85, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x86, 0x05);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x87, 0x04);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x88, 0x00);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x96, 0x0e);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x97, 0x02);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x98, 0x0f);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x99, 0x0f);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x9a, 0x07);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x9b, 0x06);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x9c, 0x05);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x9d, 0x04);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x9e, 0x00);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xe0, 0x02);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xe1, 0x52);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x30);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x52);
	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xff, 0x00);
	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0x36, 0x02);

	mipi_dsi_dcs_exit_sleep_mode_multi(&dsi_ctx);	/* 0x11 */
	mipi_dsi_msleep(&dsi_ctx, 120);
	mipi_dsi_dcs_set_display_on_multi(&dsi_ctx);	/* 0x29 */
	mipi_dsi_msleep(&dsi_ctx, 20);			/* LK uses 100 ms */
	return dsi_ctx.accum_err;
}
```
Notes:
- OBS: the stock code sends "FF 30", "FF 52", "FF 0x" as three separate 2-byte generic writes (also in LK
  tables). INF: likely meant as one "FF 30 52 0x"; replicate the stock form first since it works.
- OBS: every write is 2 bytes (cmd + 1 param) except the final 0x11/0x29 (1 byte).
- 0x36 0x02 (MADCTL) is the last write before sleep-out (OBS).

### Raw listing (call site VA, type, source bytes in K rodata, bytes)
GEN = mipi_dsi_generic_write, DCS = mipi_dsi_dcs_write_buffer.
```
ffffff80086986a8  GEN  rodata ffffff80091f1152  FF 30
ffffff80086986f4  GEN  rodata ffffff80091f1154  FF 52
ffffff8008698740  GEN  rodata ffffff80091f1156  FF 01
ffffff800869878c  GEN  rodata ffffff80091f1158  E3 00
ffffff80086987d8  DCS  rodata ffffff80091f115a  20 A0
ffffff8008698824  DCS  rodata ffffff80091f115c  25 07
ffffff8008698870  DCS  rodata ffffff80091f115e  28 4F
ffffff80086988bc  DCS  rodata ffffff80091f1160  29 C5
ffffff8008698908  DCS  rodata ffffff80091f1162  2A 35
ffffff8008698954  DCS  rodata ffffff80091f1164  37 9C
ffffff80086989a0  DCS  rodata ffffff80091f1166  38 A7
ffffff80086989ec  DCS  rodata ffffff80091f1168  39 2C
ffffff8008698a38  DCS  rodata ffffff80091f116a  44 00
ffffff8008698a84  DCS  rodata ffffff80091f116c  49 7C
ffffff8008698ad0  DCS  rodata ffffff80091f116e  59 FE
ffffff8008698b1c  DCS  rodata ffffff80091f1170  5C 00
ffffff8008698b6c  DCS  rodata ffffff80091f1172  80 20
ffffff8008698bb8  DCS  rodata ffffff80091f1174  91 67
ffffff8008698c04  DCS  rodata ffffff80091f1176  92 67
ffffff8008698c50  DCS  rodata ffffff80091f1178  A0 55
ffffff8008698c9c  DCS  rodata ffffff80091f117a  A1 50
ffffff8008698ce8  DCS  rodata ffffff80091f117c  A3 58
ffffff8008698d34  DCS  rodata ffffff80091f117e  A4 9C
ffffff8008698d80  DCS  rodata ffffff80091f1180  A7 02
ffffff8008698dcc  DCS  rodata ffffff80091f1182  A8 01
ffffff8008698e18  DCS  rodata ffffff80091f1184  A9 61
ffffff8008698e64  DCS  rodata ffffff80091f1186  AA FC
ffffff8008698eb0  DCS  rodata ffffff80091f1188  AB 28
ffffff8008698efc  DCS  rodata ffffff80091f118a  AC 06
ffffff8008698f48  DCS  rodata ffffff80091f118c  AD 06
ffffff8008698f94  DCS  rodata ffffff80091f118e  AE 06
ffffff8008698fe0  DCS  rodata ffffff80091f1190  AF 03
ffffff800869902c  GEN  rodata ffffff80091f1192  B0 08
ffffff8008699078  GEN  rodata ffffff80091f1194  B1 26
ffffff80086990c4  GEN  rodata ffffff80091f1196  B2 28
ffffff8008699110  GEN  rodata ffffff80091f1198  B3 28
ffffff800869915c  GEN  rodata ffffff80091f119a  B4 03
ffffff80086991a8  GEN  rodata ffffff80091f119c  B5 08
ffffff80086991f4  GEN  rodata ffffff80091f119e  B6 26
ffffff8008699240  GEN  rodata ffffff80091f11a0  B7 08
ffffff800869928c  GEN  rodata ffffff80091f11a2  B8 26
ffffff80086992d8  GEN  rodata ffffff80091f11a4  FF 30
ffffff8008699324  GEN  rodata ffffff80091f11a6  FF 52
ffffff8008699370  GEN  rodata ffffff80091f11a8  FF 02
ffffff80086993bc  GEN  rodata ffffff80091f11aa  B0 02
ffffff8008699408  GEN  rodata ffffff80091f11ac  B1 0A
ffffff8008699454  GEN  rodata ffffff80091f11ae  B2 0A
ffffff80086994a0  GEN  rodata ffffff80091f11b0  B3 1C
ffffff80086994ec  GEN  rodata ffffff80091f11b2  B4 1F
ffffff8008699538  GEN  rodata ffffff80091f11b4  B5 37
ffffff8008699584  GEN  rodata ffffff80091f11b6  B6 12
ffffff80086995a8  GEN  rodata ffffff80091f11b8  B7 29
ffffff80086995f4  GEN  rodata ffffff80091f11ba  B8 0C
ffffff8008699640  GEN  rodata ffffff80091f11bc  B9 03
ffffff800869968c  GEN  rodata ffffff80091f11be  BA 11
ffffff80086996d8  GEN  rodata ffffff80091f11c0  BB 10
ffffff8008699724  GEN  rodata ffffff80091f11c2  BC 12
ffffff8008699770  GEN  rodata ffffff80091f11c4  BD 14
ffffff80086997bc  GEN  rodata ffffff80091f11c6  BE 17
ffffff8008699808  GEN  rodata ffffff80091f11c8  BF 0E
ffffff8008699854  GEN  rodata ffffff80091f11ca  C0 16
ffffff80086998a0  GEN  rodata ffffff80091f11cc  C1 05
ffffff80086998ec  GEN  rodata ffffff80091f11ce  D0 05
ffffff8008699938  GEN  rodata ffffff80091f11d0  D1 0A
ffffff8008699984  GEN  rodata ffffff80091f11d2  D2 0A
ffffff80086999d0  GEN  rodata ffffff80091f11d4  D3 20
ffffff8008699a1c  GEN  rodata ffffff80091f11d6  D4 23
ffffff8008699a68  GEN  rodata ffffff80091f11d8  D5 32
ffffff8008699ab4  GEN  rodata ffffff80091f11da  D6 16
ffffff8008699b00  GEN  rodata ffffff80091f11dc  D7 2D
ffffff8008699b4c  GEN  rodata ffffff80091f11de  D8 0E
ffffff8008699b98  GEN  rodata ffffff80091f11e0  D9 03
ffffff8008697f1c  GEN  rodata ffffff80091f11e2  DA 11
ffffff8008697f1c  GEN  rodata ffffff80091f11e4  DB 10
ffffff8008697f1c  GEN  rodata ffffff80091f11e6  DC 12
ffffff8008697f1c  GEN  rodata ffffff80091f11e8  DD 14
ffffff8008697f1c  GEN  rodata ffffff80091f11ea  DE 17
ffffff8008697f1c  GEN  rodata ffffff80091f11ec  DF 0E
ffffff8008697f1c  GEN  rodata ffffff80091f11ee  E0 16
ffffff8008697f1c  GEN  rodata ffffff80091f11f0  E1 07
ffffff8008697f1c  GEN  rodata ffffff80091f11f2  FF 30
ffffff8008697f1c  GEN  rodata ffffff80091f11f4  FF 52
ffffff8008697f1c  GEN  rodata ffffff80091f11f6  FF 03
ffffff8008697f0c  DCS  rodata ffffff80091f11f8  04 A1
ffffff8008697f0c  DCS  rodata ffffff80091f11fa  05 07
ffffff8008697f0c  DCS  rodata ffffff80091f11fc  06 07
ffffff8008697f0c  DCS  rodata ffffff80091f11fe  07 06
ffffff8008697f0c  DCS  rodata ffffff80091f1200  08 86
ffffff8008697f0c  DCS  rodata ffffff80091f1202  09 87
ffffff8008697f0c  DCS  rodata ffffff80091f1204  24 A1
ffffff8008697f0c  DCS  rodata ffffff80091f1206  25 07
ffffff8008697f0c  DCS  rodata ffffff80091f1208  26 07
ffffff8008697f0c  DCS  rodata ffffff80091f120a  2A 36
ffffff8008697f0c  DCS  rodata ffffff80091f120c  2B 36
ffffff8008697f0c  DCS  rodata ffffff80091f120e  34 A1
ffffff8008697f0c  DCS  rodata ffffff80091f1210  35 07
ffffff8008697f0c  DCS  rodata ffffff80091f1212  36 60
ffffff8008697f0c  DCS  rodata ffffff80091f1214  40 82
ffffff8008697f0c  DCS  rodata ffffff80091f1216  41 83
ffffff8008697f0c  DCS  rodata ffffff80091f1218  42 80
ffffff8008697f0c  DCS  rodata ffffff80091f121a  43 81
ffffff8008697f0c  DCS  rodata ffffff80091f121c  45 32
ffffff8008697f0c  DCS  rodata ffffff80091f121e  46 33
ffffff8008697f0c  DCS  rodata ffffff80091f1220  48 34
ffffff8008697f0c  DCS  rodata ffffff80091f1222  49 35
ffffff8008697f0c  DCS  rodata ffffff80091f1224  50 02
ffffff8008697f0c  DCS  rodata ffffff80091f1226  51 01
ffffff8008697f0c  DCS  rodata ffffff80091f1228  52 04
ffffff8008697f0c  DCS  rodata ffffff80091f122a  53 03
ffffff8008697f0c  DCS  rodata ffffff80091f122c  55 36
ffffff8008697f0c  DCS  rodata ffffff80091f122e  56 37
ffffff8008697f0c  DCS  rodata ffffff80091f1230  58 38
ffffff8008697f0c  DCS  rodata ffffff80091f1232  59 39
ffffff8008697f0c  DCS  rodata ffffff80091f1234  80 0E
ffffff8008697f0c  DCS  rodata ffffff80091f1236  81 02
ffffff8008697f0c  DCS  rodata ffffff80091f1238  82 0F
ffffff8008697f0c  DCS  rodata ffffff80091f123a  83 0F
ffffff8008697f0c  DCS  rodata ffffff80091f123c  84 07
ffffff8008697f0c  DCS  rodata ffffff80091f123e  85 06
ffffff8008697f0c  DCS  rodata ffffff80091f1240  86 05
ffffff8008697f0c  DCS  rodata ffffff80091f1242  87 04
ffffff8008697f0c  DCS  rodata ffffff80091f1244  88 00
ffffff8008697f0c  DCS  rodata ffffff80091f1246  96 0E
ffffff8008697f0c  DCS  rodata ffffff80091f1248  97 02
ffffff8008697f0c  DCS  rodata ffffff80091f124a  98 0F
ffffff8008697f0c  DCS  rodata ffffff80091f124c  99 0F
ffffff8008697f0c  DCS  rodata ffffff80091f124e  9A 07
ffffff8008697f0c  DCS  rodata ffffff80091f1250  9B 06
ffffff8008697f0c  DCS  rodata ffffff80091f1252  9C 05
ffffff8008697f0c  DCS  rodata ffffff80091f1254  9D 04
ffffff8008697f0c  DCS  rodata ffffff80091f1256  9E 00
ffffff8008697f1c  GEN  rodata ffffff80091f1258  E0 02
ffffff8008697f1c  GEN  rodata ffffff80091f125a  E1 52
ffffff8008697f1c  GEN  rodata ffffff80091f125c  FF 30
ffffff800869a0b8  GEN  rodata ffffff80091f125e  FF 52
ffffff800869a104  GEN  rodata ffffff80091f1260  FF 00
ffffff800869a150  DCS  rodata ffffff80091f1262  36 02
ffffff800869a19c  DCS  rodata ffffff80091f1264  11
ffffff800869a1fc  DCS  rodata ffffff80091f1265  29
```
LK copy: T1 entries at LK file offsets 0xc2f44 + 72*i (i=0..136), then 0x11 @0xc55cc, delay 120 @0xc5614,
0x29 @0xc565c, delay 100 @0xc56a4 (REGFLAG_DELAY = 0xFFFC). T2 identical at 0xc57e4.. (end 0xc7f44).

## 4. Mode, DSI config
- OBS lcm_get_modes (0xffffff8008697e48) duplicates drm_display_mode at K 0xffffff80091f1268:
  clock 74927 kHz; h 750 / 824 / 827 / 901; v 1334 / 1363 / 1367 / 1384.
  DER: hfp 74, hsync 3, hbp 74; vfp 29, vsync 4, vbp 17; refresh = 74927000/(901*1384) = 60.09 Hz.
- OBS: same function sets connector display_info width_mm = 64, height_mm = 129 (0x40/0x81 at ..7e8c/..7e9c).
  INF: these are vendor placeholders (64x129 mm = 5.7"; the RP4 Pro screen is about 4.7", ~58x104 mm). UNK real size.
- OBS lcm_probe (..75f8-..7610): dsi->lanes = 3, dsi->format = 0 (MIPI_DSI_FMT_RGB888),
  dsi->mode_flags = 0xa01. Offsets 0x3d8/0x3dc/0x3e0 confirmed as lanes/format/mode_flags by
  mtk_dsi_host_attach (0xffffff800866c604-..c61c).
  DER: 0xa01 (4.19 bit numbering) = MIPI_DSI_MODE_VIDEO | MIPI_DSI_MODE_EOT_PACKET (= mainline
  MIPI_DSI_MODE_NO_EOT_PACKET) | MIPI_DSI_MODE_LPM. No BURST, no SYNC_PULSE -> MTK runs sync-event video mode.
- OBS mtk_panel_params at K 0xffffff80098e78a0: only pll_clk = 312 (MHz) is nonzero (no data_rate, no
  physical_width_um, no esd/dyn-fps). DER: MTK data rate = 2*pll_clk = 624 Mbps/lane; needed
  74.927 MHz*24/3 = 599 Mbps/lane.
- OBS lane count: 3, from both K (above) and LOG "[LCM] LANE_NUM: 3,data_format:(0,3,0,0)".
- OBS LOG (LK fc11339_wuxga_7 params): "DSI Mode: BURST_VDO_MODE", PLL_CLOCK 312, ssc_disable 1,
  cont_clock 1, vsync 4 ("vact"), vbp 17, vfp 23, hsync 3 ("hact"), hbp 72, hfp 74, physical size 0 x 0.
  DER: LK and kernel differ slightly (LK burst + vfp 23 + hbp 72; kernel non-burst + vfp 29 + hbp 74).
  INF: either works; use the kernel values (they are what runs after handoff) and mode_flags
  VIDEO | NO_EOT_PACKET | LPM; try adding VIDEO_BURST if the mainline mtk_dsi needs it.
- OBS: lcm_setbacklight_cmdq (0xffffff800869a348) would send DCS 0x51 <level> (1 byte) via cmdq.
  UNK which path is active; the DT backlight is disp_pwm0 (PWM on GPIO40), so treat 0x51 as optional.
- Framebuffer handoff (for simple-framebuffer, from LOG): "FB base = 0x7e3b0000, FB size = 0xc4e000"
  (@132170144) and the ovl1 layer 0 that scans 0x7e3b0000 uses pitch=3072, fmt eBGRA8888, 750x1334
  (@132194631, @132936693). OBS: stride at 0x7e3b0000 = 3072 bytes. (pitch 3000 lines are for other
  buffers: 0x7e7a0000 etc.)

## 5. Mainline driver judgement
- INF: do not add this as a variant of drivers/gpu/drm/panel/panel-novatek-nt36672a.c. That driver is
  written around the Novatek NT36672A command set (FF 10/20/.. pages, FB 01 reload), a fixed regulator
  bulk (vddi/vddpos/vddneg) and a 4-lane 1080p-class panel; this panel uses a different controller command
  set (FF 30 52 xx paging, ID 68 52 02), 3 lanes, GPIO-switched rails and nothing NT36672A-specific.
  A separate small driver in the panel-*-generated style (one init function, mode, reset GPIO,
  regulators vdd18/vdd28 + enp/enn as regulator-fixed or gpios) is simpler and reviewable.
  (Judgement from the known upstream file structure; upstream not re-read in this session.)

## 6. Open / uncertain
- UNK: real controller vendor/part; real physical size; who programs ocp2131 (likely LK or defaults);
  vdd28 (GPIO13) ordering; whether DCS 0x51 backlight is used; burst vs non-burst preference on mainline.
- OBS caveat: delays were recovered from unrolled __const_udelay counts (exact), msleep args (exact).
