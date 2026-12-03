# Touchscreen (Hynitron CST3xx) on mainline 7.3.4

Branch `rp4pro-touch` (worktree /Volumes/rp4build/wt-touch, based on rp4pro-boot 11f83dfe5),
patches in kernel/touch/. Build: OrbStack VM debian, O=/Volumes/rp4build/out-touch.
No device was touched for this report.

## 1. Hardware (stock fw 167)

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| T1 | OBS | Controller on i2c0 @0x11015000, addr 0x1a, node `hynitron@1a` "mediatek,cap_touch", 5 touches, display-coords 750x1334 | live.dts:9331-9342 |
| T2 | OBS | IRQ GPIO21 = EINT21, `interrupts = <21 IRQ_TYPE_EDGE_FALLING>`; reset GPIO20 | live.dts:9331-9342, 3799 |
| T3 | OBS | Supply vtouch-supply = MT6360 LDO2 "vtp" (i2c5 0x64), 2.8 V enabled at runtime | live.dts:1663-1671, regulators.txt:48 |
| T4 | OBS | Stock pin states: GPIO21 mode 0, input, bias-disable (state_eint_as_int); GPIO20 mode 0 output, low = reset, high = run | live.dts /touch pinctrl-0..5 (phandles 0x211-0x216) |
| T5 | OBS | Preloader gpio_init: GPIO20 out/low/pull-down, GPIO21 in/pull-up, GPIO204/205 (SCL0/SDA0) mode 1 pull-up | dtbo_a_0.dts:2170 |
| T6 | OBS | dmesg: config_chip_type 0x94, main_addr 0x1a, x_overturn=1, y_overturn=0, xy_exchange=0; chip_ic_type 0x94, project 0x4c57, fw 0x1000003, checksum 0x5045c560, module 0x0 | dmesg.txt:5488-5491, 5551-5555 |
| T7 | OBS | Stock input device "mtk-tpd" (event2): ABS_MT_POSITION_X 0..750, Y 0..1334, INPUT_PROP_DIRECT | getevent_lp.txt:35-49 |
| T8 | OBS | hyn_ts is built into the stock Image (strings and code), not a vendor module | strings stock-image/Image |
| T9 | UNK | Exact part number behind chip type 0x94. Protocol is the CST3xx one (section 2); "CST3xx" is the family, the binding uses the protocol compatible "hynitron,cst340" | - |

Correction (DER): our current kernel has i2c0 DISABLED (mt6893-retroid-rp4pro-disabled.dtsi:74).
The bus with 0x34 plus 0x1a/0x4e/0x64 is i2c5 = MT6360 (PMU 0x34, PMIC 0x1a, TCPC 0x4e,
LDO 0x64; research/mainline-gap.md 1.3). Its 0x1a is the MT6360 PMIC, NOT the touch IC.
The touch IC is 0x1a on i2c0 (stock sysfs path 11015000.i2c0/i2c-0/0-001a, i2c_devices.txt:1).

## 2. Stock hyn_ts protocol vs mainline hynitron_cstxxx.c

Method: code xrefs to [HYN] strings in stock-image/Image (ADRP+ADD scan), then objdump of
the functions (raw Image offsets below). Mainline driver = drivers/input/touchscreen/hynitron_cstxxx.c,
itself a cleanup of the vendor hynitron_core driver.

| ID | Tag | Step | Stock (Image offset) | Mainline | Match |
|----|-----|------|----------------------|----------|-------|
| P1 | OBS | Info mode enter: write D1 01 | 0xb73424 | CST3XX_FIRMWARE_INFO_START_CMD 0x01d1 | yes |
| P2 | OBS | Check code: read 0xD1FC x4, high 16 bits == 0xCACA | 0xb734b8, cmp 0xcaca @0xb7351c | CST3XX_FIRMWARE_CHK_CODE_REG, ic_chkcode 0xcaca0000 | yes |
| P3 | OBS | Chip type / project: read 0xD204 x4 | 0xb735a4 | not read | n/a (info only) |
| P4 | OBS | FW version + checksum: read 0xD208 x8, version != 0xA5A5A5A5 | 0xb735f0, 0xb7362c | 0xD208 x4, same invalid value | yes |
| P5 | OBS | Module id: read 0xD047 x1 | 0xb73640 | not read | n/a |
| P6 | OBS | Info mode exit: write D1 09 | 0xb73674 | CST3XX_FIRMWARE_INFO_END_CMD 0x09d1 | yes |
| P7 | OBS | Touch frame: read 0xD000 x7; invalid if buf[6] != 0xAB or buf[0] == 0xAB | 0xb6e1cc-0xb6e1fc | same checks on a 28-byte read of 0xD000 | yes |
| P8 | OBS | Count = buf[5] & 0x7f, max 5; for n > 1 read 0xD007 x(5(n-1)+1) into &buf[5], last byte must be 0xAB | 0xb6e290-0xb6e2e0 | one 28-byte read, skips the 2 bytes after point 1, checks buf[5n+2] | yes (same bytes, other split) |
| P9 | OBS | Point: id = b0>>4, state = (b0>>1)&7 (3 = down), x = b1<<4 \| b3>>4, y = b2<<4 \| b3&0xf, w = b4>>3 | 0xb6e498-0xb6e51c | identical | yes |
| P10 | OBS | Ack: write D0 00 AB after each frame | 0xb6e210-0xb6e230, 0xb6e3ec | CST3XX_TOUCH_DATA_STOP_CMD | yes |
| P11 | OBS | Stock also acks INVALID frames (error paths fall through to the ack at 0xb6e358) | 0xb6e340-0xb6e378 | mainline returned without ack | patched (0001) |
| P12 | OBS | buf[5] == 0x80 = key frame; no touch keys used here (use-tpd-button 0) | 0xb6e200 | count 0 -> release all | fine |
| P13 | OBS | Orientation applied after decode: xy_exchange, then x = max_x - x (x_overturn), y = max_y - y (y_overturn) | 0xb6e4c0-0xb6e504 | touchscreen_report_pos + DT props | see 3 |
| P14 | OBS | Probe-time boot-mode detect: write A0 01 AA, read A0 02, 0xAC = cst3xx | 0xb74468-0xb7452c | cst3xx_bootloader_enter (same values), then reset | yes; no flash write |

Result (DER): register map and report format are the same. The mainline driver needs no
protocol change. Patch 0001 adds what the board needs:
- optional `vdd-supply` (devm_regulator_get_enable_optional); this gives probe ordering
  behind the MT6360 LDO2 instead of depending on LK leaving VTP on;
- ack invalid frames as stock does (P11), with a ratelimited error.
Firmware update: the mainline driver has no firmware upload code; nothing here writes flash.
The stock blob path (hyn_boot_update_fw) is not ported.

Not ported (fine for a first test): suspend/resume (sleep cmd), gesture, proc/sysfs debug.

## 3. Coordinates and orientation

- OBS: stock reports 0..750 x 0..1334 to Android, which maps it to the panel's natural
  (portrait) orientation; stock flips raw X (x_overturn=1, T6).
- DT: `touchscreen-size-x = <750>`, `touchscreen-size-y = <1334>`, `touchscreen-inverted-x`,
  no swap. The input device then reports raw portrait panel coordinates. (Mainline flips as
  749 - x, stock as 750 - x: 1 px difference.)
- Landscape is done in userspace, like the display (fbcon rotate:1, sway transform 90).
  INF: wlroots maps absolute touch to the output's layout box but does not apply the
  output transform, so sway needs a calibration matrix. With the display rotated 90 deg
  clockwise (D-pad left), logical u = panel y, logical v = 1 - panel x:

      input type:touch map_to_output DSI-1        # use the name from `swaymsg -t get_outputs`
      input type:touch calibration_matrix 0 1 0 -1 0 1

  or system-wide via udev: `ENV{LIBINPUT_CALIBRATION_MATRIX}="0 1 0 -1 0 1"`.
  If the test (step 6) shows the image mirrored along one axis, use `0 -1 1 1 0 0`.
- If the raw X flip turns out wrong on the device (test step 5), drop `touchscreen-inverted-x`
  (DT only, no rebuild of the driver).

## 4. Patches (kernel/touch/)

1. Input: hynitron_cstxxx - optional vdd supply, ack invalid frames
2. dt-bindings: input: touchscreen: hynitron,cst340: own schema with vdd-supply
3. arm64: dts: mt6893: rp4pro: Hynitron touchscreen on i2c0 (+ MT6360 LDO2 vtp, pins, defconfig)

## 5. Test plan (owner runs; device commands are not run by Claude)

Read-only first. The driver is built in, so the first boot keeps it from probing.

1. Boot the new Image/dtb with `initcall_blacklist=hynitron_i2c_driver_init` added to the
   cmdline. Find the bus: `ls -l /sys/bus/i2c/devices/ | grep 11015000` -> i2c-N.
   Check VTP: `grep -r . /sys/class/regulator/*/name | grep vtp`, then the matching `state`
   (it is "disabled" here if nothing claimed it: then skip to step 3).
2. Presence, read only: `i2cdetect -y -r N 0x1a 0x1a` (read-byte probe, expect `1a`).
   Then one touch frame, register-pointer write + read only:
   `i2ctransfer -y N w2@0x1a 0xd0 0x00 r7` -> expect byte 6 = `0xab` when a frame is
   pending, otherwise junk; no ack is sent, so the IRQ may stay low after it (harmless; reset
   at the next probe clears it). The chip ID registers (0xD1FC/0xD204/0xD208) need the
   D1 01 mode command, which is a write: leave that to the driver (step 3).
3. Boot without the blacklist. Expect in dmesg no "ic mismatch" / "firmware missing" /
   "unable to enter bootloader"; `cat /proc/interrupts | grep -i hynitron` counts up when
   touched (about every 1.5 s idle per the driver comment).
4. `evtest` -> pick "Hynitron cst3xx Touchscreen". One finger: ABS_MT_SLOT, TRACKING_ID,
   POSITION_X 0..749, POSITION_Y 0..1333, TOUCH_MAJOR. Up to 5 slots.
5. Orientation check in evtest, device held in portrait (panel scan-out top up): touch near
   the top-left -> X and Y both small; top-right -> X large; bottom-left -> Y large.
   If X is reversed: remove `touchscreen-inverted-x`. If X/Y are swapped: stock xy_exchange=0
   says this should not happen; report it.
6. sway: apply section 3, then touch the corner nearest the D-pad top in landscape; the
   pointer/tap should land at logical top-left.
7. Unhappy path: if probe fails with -ENODEV, read `dmesg | grep -i -E 'hynitron|cst3xx|i2c'`
   and VTP state; do not retry writes by hand.

## 6. Open

- UNK: whether LK leaves VTP on (step 1 shows it).
- UNK: exact CST part for chip type 0x94.
- UNK (INF above): whether the running sway build applies the output transform to touch.

## 7. Build check

OrbStack VM debian, gcc 14.2.0, `make O=/Volumes/rp4build/out-touch rp4pro_defconfig` then
`Image.gz modules mediatek/mt6893-retroid-rp4pro.dtb mediatek/mt6893-retroid-rp4pro-drm.dtb W=1`:
exit 0, hynitron_cstxxx.o has no W=1 warnings, and the decompiled dtb has `touchscreen@1a` under i2c0
as intended. dtc warnings in the log are pre-existing (gic/audio, dts lines 231-243).
dt_binding_check was NOT run (no dtschema in the VM); YAML syntax only.

## 8. Run 9 analysis + fix

Run 9 (image 9, hynitron_cstxxx =m): i2c-0 = 11015000.i2c, client 0-001a present; boot log
"vtp: Bringing 1800000uV into 2800000-2800000uV" at 0.88 s; `modprobe hynitron_cstxxx` ->
"cst3xx_bootloader_enter unable to enter bootloader mode", no input device.

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| R1 | OBS | Stock probe sets vtouch to 2.8 V itself: regulator_get "vtouch", regulator_set_voltage(2800000, 2800000), regulator_enable. So 2.8 V is right; the 1.8 V seen at boot is what LK/the LDO default leaves, the regulator core raising it at boot is correct | Image 0xb6f640-0xb6f690 (movk 0x2a:0xb980 = 2800000) |
| R2 | OBS | Stock reset: GPIO20 out high, out low, mdelay x20 (20 ms), out high, mdelay x60 (60 ms), then hyn_firmware_info. Mainline hyn_reset_proc(60) is the same timing | Image 0xb6f74c-0xb6f95c |
| R3 | OBS | Stock calls the bootloader detect (0xb74008) ONLY when hyn_firmware_info fails ("hyn_firmware_info failed,start check boot."). Stock dmesg has "hyn_firmware_info success" and no bootloader line: stock never enters the bootloader on this board | Image 0xb6f958-0xb6f998; dmesg.txt:5528-5560 |
| R4 | OBS | Stock bootloader detect: reset with 7..16 ms delay (10 tries), write A0 01 AA, 2 ms, read A0 02; expects 0xAC only when the config field at +406 == 0x12c, else 0x55. Mainline: 5 tries, 0xAC only | Image 0xb741a8-0xb74278 |
| R5 | DER | Mainline probe order is the cause: it runs the bootloader handshake first and fails probe if it does not answer 0xAC, before ever reading the firmware info that stock reads successfully (check code 0xcaca000f, fw 0x1000003, both accepted by mainline firmware_info) | R3, R4, T6 |
| R6 | UNK | Why the handshake failed (NACK in the bootloader window vs a 0x55 answer vs something else). The old code dropped the I2C error; the fix logs "last err %d, val 0x%02x" if the fallback path runs | - |
| R7 | UNK | Whether the chip answers at all on mainline i2c-0 (bus/pins/power). The diagnostic below settles it before the next image |

Fix (rp4pro-touch 491ab0124, kernel/touch/0004): probe does reset (20 ms + 60 ms) ->
firmware_info first (as stock); only if that fails: bootloader_enter (accepts 0xAC or 0x55,
logs last error/value) -> firmware_info again. Logs "cst3xx firmware version 0x%08x"
(expect 0x01000003). init_input after the chip check. 0001-0003 unchanged (regenerated).
DT unchanged (vdd 2.8 V, reset active-low, EINT21 falling are all as stock).
Build: `Image.gz modules` + both rp4pro dtbs, W=1, exit 0, no hynitron warnings
(log /Volumes/rp4build/out-touch/build-run9fix.log).

### Read-only diagnostic (run on image 9 before image 10; no writes to the chip)

The chip registers are 16-bit (sent low byte first: 0xD000 -> `0xd0 0x00`), so i2cget cannot
address them; use i2ctransfer (rootfs i2c-tools, or busybox if it has i2ctransfer).
Run after the failed modprobe (driver not bound, so no -f is needed):

    ls /sys/bus/i2c/devices/0-001a/driver 2>&1          # expect: No such file (unbound)
    for r in /sys/class/regulator/regulator.*; do [ "$(cat $r/name)" = vtp ] && echo $r $(cat $r/state) $(cat $r/microvolts); done
                                                        # expect: enabled 2800000
    mount -t debugfs none /sys/kernel/debug 2>/dev/null
    grep -E 'gpio-(20|21) ' /sys/kernel/debug/gpio      # 20 out hi (reset released), 21 in
    i2ctransfer -y 0 r1@0x1a                            # pure read: ACK test
    i2ctransfer -y 0 w2@0x1a 0xd0 0x00 r7               # pointer + read of touch frame head
    i2ctransfer -y 0 w2@0x1a 0xd0 0x00 r7               # again, while touching the screen

Read:
- r1 fails (Remote I/O error / No such device or address): chip not answering -> not the probe
  order; check vtp state, GPIO20 level, i2c0 pinmux GPIO204/205 (debugfs pinctrl), and say so
  before image 10.
- r1 ACKs: the firmware is running; patch 0004 is expected to probe. A frame with byte 6 = 0xab
  (touching) confirms the report path; untouched it may be junk or the previous frame
  (no ack 0xD0 0x00 0xAB is sent by the recipe, that is a write).
- The ID registers (0xD1FC/0xD204/0xD208) need the D1 01 mode command (a write): left to the driver.

Expected dmesg with image 10 (modprobe): "cst3xx firmware version 0x01000003", no
"checking bootloader" line, input device "Hynitron cst3xx Touchscreen"; then section 5 steps 3-6.
If "firmware info failed (...)" appears, report the error code and the bootloader line after it.

## 9. Run 10: NACK at 0x1a - root-cause analysis + fix 0005

Run 10 (image 10, bd4a4e5a9 incl. 491ab0124): `modprobe hynitron_cstxxx` -> "firmware info failed
(-6), checking bootloader" -> "cst3xx_bootloader_enter unable to enter bootloader mode (last err -6,
val 0x00)". -6 = ENXIO = i2c-mt65xx ACKERR: the controller ran the transfer and saw no ACK on the
address byte. A controller without clock would give -ETIMEDOUT, not -ENXIO.

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| N1 | OBS | Bus/address right: stock touch is 11015000.i2c0 addr 0x1a (dmesg main_addr 0x1a; chip has one addr for app + bootloader in the stock code, R4 uses the same client) | live.dts:9309-9342, dmesg.txt:5488 |
| N2 | OBS | Controller config = the working i2c5 bus: compat mt8192-i2c, clock-div 5, main clock an infra_ao gate with parent i2c_sel, open drain, 400 kHz. i2c5 runs the MT6360 fine this way | img10 dtb (decompiled), mt6893.dtsi:5601/5726 |
| N3 | OBS | Stock i2c0 clocks are imp_iic_wrap_c index 0 + infra apdma; mainline uses infra_ao_i2c0 (stock gates that one as unused: "disable_unused - ifrao_i2c0"). clk_ignore_unused is on our cmdline, so the real gate keeps the LK state; -ENXIO says the engine runs. Not changed | dmesg.txt:5413, live.dts:9309, run8a cmdline |
| N4 | OBS | Stock i2c driver only READS eh_cfg/pu_cfg/rsel_cfg (IOCFG_LT +0x20/+0x80/+0xd0) for an error dump; it does not program the I2C pads. Pad state in stock = preloader state | Image 0xb8d61c-0xb8d6a4 (parse), 0xb89608-0xb896c0 (dump only) |
| N5 | OBS | Mainline never touches GPIO204/205: i2c0 had no pinctrl, no other node claims them (chopin xmusb350 states unreferenced) | mt6893.dtsi:1463-1500, grep |
| N6 | OBS | Stock power: vtp node has regulator-default-on; vtp enabled 2.8 V at runtime. Touch probe: regulator_get/set 2.8 V/enable at ~6.68 s, reset ~6.80 s (high, low 20 ms, high, 60 ms), firmware_info 6.86 s ok. The chip is powered (at the LK voltage) long before its reset | live.dts mt6360_ldo_dts ldo2, dmesg.txt:5356-5560, Image 0xb6f640-0xb6f95c |
| N7 | OBS | Mainline: vtp only enabled by the probe (devm), reset immediately after; on probe failure devm disables it again (run 9 diag: vtp disabled, num_users 0) | driver, LOG.md run 9 diag |
| N8 | OBS | Stock tpd: "Cannot find pinctrl default -19", so stock never applies a touch pin state; EINT21 keeps the preloader input + pull-up. Ours set bias-disable | dmesg.txt:5342 |
| N9 | OBS | Stock reset/IRQ GPIO = DT pins 20/21 (stock global numbers 49/50 via of_get_named_gpio, same pins); reset raw low = reset, as our GPIO_ACTIVE_LOW | Image 0xb6f148-0xb6f20c |
| N10 | OBS | Embedded img10 tree: touch node, vdd-supply ldo2 2.8 V, reset <&pio 20 ACTIVE_LOW>, EINT21 falling, pins as the dts | rp4pro-drm-gpu-board.dtb |
| N11 | INF | Most likely cause: chip side power/pin state, not protocol. Ranked: (a) vtp not on at boot as stock (N6/N7), chip powered and reset back to back; (b) GPIO204/205 not in SCL0/SDA0 + pull-up at kernel time (N5); (c) a second supply (panel lcm-vdd28 GPIO13 / vdd18 GPIO14, research/panel-nt36672a.md) | - |
| N12 | UNK | Which of (a)-(c). The diagnostic below separates them on image 10 without a new image | - |

Fix (rp4pro-touch 9b783d787, kernel/touch/0005, DT only, no driver change):
- MT6360 LDO2 vtp: regulator-boot-on + regulator-always-on (stock default-on). The chip is powered
  from 0.88 s, and a failed probe no longer cuts the rail (bus scans after a failure now mean something).
- i2c0: pinctrl GPIO204/205 function 1 (SCL0/SDA0), bias-pull-up (keeps the boot RSEL; the
  RSEL-type pins fall back to plain PU/PD when no RSEL value is given).
- EINT21: bias-pull-up instead of bias-disable (N8).
Build: both rp4pro dtbs, W=1, exit 0, no new warnings (log /Volumes/rp4build/out-touch/build-nack.log).
Applies cleanly on rp4pro-boot (merge-tree check). Reaches the image 10/11 trees via the base dts include.
Not done (fallbacks if 0005 does not help): i2c0 clocks to <&imp_iic_wrap_c CLK_IMP_IIC_WRAP_C_AP_I2C0>
as stock (N3); clock-frequency 100000.

### Read-only diagnostic (image 10, main session; reads only)

Fresh boot, BEFORE modprobe, then the same again AFTER the failed modprobe:

    mount -t debugfs none /sys/kernel/debug 2>/dev/null
    ls /sys/kernel/debug/pinctrl/
    grep -E '^pin (20|21|204|205) ' /sys/kernel/debug/pinctrl/*/pins
      # after "NNN: ": mode dir out in drv(2 digits) smt ies pullen pullup [(r1 r0) or (rsel)]
    for r in /sys/class/regulator/regulator.*; do [ "$(cat $r/name)" = vtp ] && \
      echo $r state=$(cat $r/state) status=$(cat $r/status 2>/dev/null) uV=$(cat $r/microvolts) users=$(cat $r/num_users); done
    cat /sys/kernel/debug/gpio | grep -iE 'reset|irq|hyn|-001a'   # claimed lines only (global numbers)
    grep -iE 'i2c0|iic_wrap_c|i2c_sel' /sys/kernel/debug/clk/clk_summary
    i2cdetect -y -r 0          # read-probe scan of the whole i2c-0 (touch is the only device)
    dmesg | grep -iE 'i2c-0|11015000|hynitron|cst3|vtp'

Read:
- 204/205 mode != 1, or pullen 0: pin state is the cause (b) -> 0005 fixes it.
- vtp state disabled / status off before modprobe: (a) confirmed in part -> 0005 fixes it.
- Before modprobe GPIO20 is still the preloader output low (chip held in reset), so a NACK at 0x1a
  in the BEFORE scan is expected; it is not evidence on its own.
- 204/205 mode 1 + pull-up and vtp on and still NACK after probe: (c) or reset. Next step needs a
  pin write (owner go): with vtp on, `gpioset` GPIO20 high, wait 100 ms, `i2cdetect -y -r 0 0x1a 0x1a`.
  If that still NACKs, compare the panel rails GPIO13/GPIO14 (`grep -E '^pin (13|14) '` in pins).

Expected with an image containing 0005 (touch =m): boot log vtp enabled 2.8 V, no regulator
disable on probe failure; `modprobe hynitron_cstxxx` -> "cst3xx firmware version 0x01000003" and
"Hynitron cst3xx Touchscreen"; then section 5 steps 3-6. If it still fails with -6: run the
diagnostic above (AFTER scan is now valid, vtp stays on) and report it.

## 10. Run 12: chip ACKs a plain read, NACKs the combined read - fix 0006

Run 12 (image 12, vtp always-on + i2c0/EINT pins, 0005 in): `modprobe hynitron_cstxxx` -> "firmware
info failed (-6), checking bootloader" -> "unable to enter bootloader mode (last err -6, val 0x00)".
Afterwards `i2cdetect -y -r 0` shows 0x1a (plain read ACKed), but `i2ctransfer -y 0 w2@0x1a 0xd0 0x00 r7`
(one transfer: write + repeated START + read) NACKs (-6).

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| S1 | OBS | Stock register read helper (0xb70220): i2c_transfer_buffer_flags(client, buf, 2, 0) = pointer write with STOP, retried once; then i2c_transfer_buffer_flags(client, buf, len, I2C_M_RD) = separate read, retried once. Never a combined write + repeated-START read | Image 0xb70220-0xb702a0; 0xb821e4 = i2c_transfer_buffer_flags (builds one msg: addr, flags = client TEN bit \| rw, len, buf) |
| S2 | OBS | Same helper for the check code (0xD1FC), the ID/version regs and the touch frame read (0xD000 x7). Writes (D1 01, D0 00 AB) go through 0xb701d0 = one write msg, retried once | Image 0xb734cc, 0xb6e1e0, 0xb73438 |
| S3 | OBS | Stock timing = mainline: regulator get/enable 6.68 s; gpio_configure 6.782-6.804 s (reset low 20 ms); firmware_info starts 6.864 s (60 ms after release); D1 01, 10 ms, read 0xD1FC at 6.880 s. No wake/INT-pin sequence, no dummy write, no extra mode command before the first access | dmesg.txt:5458-5538, R2 |
| S4 | OBS | Stock i2c0 400 kHz (clock-frequency 0x61a80), same as ours | live.dts:9334 |
| S5 | OBS | Mainline cst3xx_i2c_read_register: ONE i2c_transfer with 2 msgs -> i2c-mt65xx WRRD (repeated START) | driver |
| S6 | DER | Every failing access in runs 10/12 was or included a combined read (fw-info read 0xD1FC, bootloader read 0xA002, the manual w2+r7); the only ACKed access was a plain read. The chip (or this bus) does not take the repeated START the way the mainline driver issues it; stock never issues one | S1, S5, run 12 |
| S7 | UNK | Whether the plain writes (D1 01, A0 01 AA) were ACKed in run 12 (the log line "Error reading N bytes from 0x...." before "firmware info failed" would say so; not in the report). The diagnostic below answers it | - |

The "~2 s after vtp" idea does not hold: in image 12 vtp is on from 0.88 s and the chip is reset just
like stock (S3). Clock (S4), INT wake and an "enter normal mode" write before the first read (S3) are
not used by stock either.

Fix (rp4pro-fix13 094bd82eb, kernel/touch/0006, driver only): cst3xx_i2c_read_register sends the
pointer as its own write transfer and then reads in a separate transfer (two tries each, as stock),
under i2c_lock_bus so nothing else moves the pointer between them. The error line now says which half
failed ("register pointer" or "data"). No DT change.
Build: rp4pro_defconfig + rp4pro_drm_gpu_audio.config, Image + modules + drm-gpu-audio dtb, exit 0;
W=1 on hynitron_cstxxx.o clean (log /Volumes/rp4build/out-fix13/).

### Diagnostic for the main session (image 12, no new image; no register is written)

After the failed modprobe (driver unbound, no -f needed). The pointer write only selects which register the
next read returns (the frame head 0xD000); it changes no chip state. No ack (D0 00 AB) is sent.

    dmesg | grep -iE 'hynitron|cst3|Error reading'      # was it the pointer write or the read?
    i2ctransfer -y 0 r7@0x1a                    # A: plain read (expect ACK, 7 bytes)
    i2ctransfer -y 0 w2@0x1a 0xd0 0x00          # B: pointer write alone
    i2ctransfer -y 0 r7@0x1a                    # C: separate read = stock sequence
    i2ctransfer -y 0 w2@0x1a 0xd0 0x00 r7       # D: combined (repeated START) = old mainline sequence

Read:
- B ACK, C returns data, D NACK: S6 confirmed; 0006 fixes the probe. C while touching: byte 6 = 0xab and
  byte 5 = touch count (an untouched read may be junk or a stale frame).
- B NACK (A ACK): the chip ACKs reads but NACKs any write, so it is not (only) the repeated START.
  Report it with the dmesg lines; 0006 still matches stock and is worth having, but the probe would then
  fail at the D1 01 write and the next step is chip state after reset (no fix guessed here).
- Everything NACKs: the chip went back to reset/sleep; rerun after `modprobe -r hynitron_cstxxx; modprobe
  hynitron_cstxxx` and report the dmesg.

Expected with image 13 (0006, touch =m): `modprobe hynitron_cstxxx` -> "cst3xx firmware version
0x01000003", input "Hynitron cst3xx Touchscreen", no "checking bootloader"; then section 5 steps 3-6.

## 11. Image 12: every write NACKed - I2C pad state (EH cleared by 0005), fix 0007

Image 12 diagnostic (section 10, after the failed probe): A `r7@0x1a` -> `1f ff ff ff ff ff ff` (ACK);
B `w2@0x1a d0 00` -> NACK; C `r7` -> `3f ff ff ...`; D combined -> NACK. dmesg: "firmware info failed (-6)"
-> "unable to enter bootloader mode (last err -6, val 0x00)". So the first write after a clean reset (D1 01)
already fails; probe order (0004) and repeated START (0006) are not the cause.

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| U1 | OBS | pinctrl-paris `mtk_pconf_group_set` writes DRV_ADV = 0 on every pin of a pinconf state that has neither drive-strength-microamp nor mediatek,drive-strength-adv | wt-fix13 drivers/pinctrl/mediatek/pinctrl-paris.c:809-816 |
| U2 | OBS | On MT6893 only I2C pads have a DRV_ADV field (24/25, 89/90, 118-125, 139-142, 160/161, 200-205); GPIO204/205 = IOCFG_LT 0x11f20000 +0x20 bits 0-2 / 3-5. Stock i2c0 node names the same register as its "eh_cfg" (gpio_start 0x11f20000, eh_cfg 0x20; pu_cfg 0x80, rsel_cfg 0xd0 = mainline PU/RSEL fields of 204/205) | pinctrl-mt6893.c:644-669, 325, 692-693; live.dts:9309-9327 |
| U3 | OBS | Touch 0005 (first in image 12) claims 204/205 with plain `bias-pull-up`: PU 1, PD 0, RSEL left as booted (raw RSEL path rejects arg 1, falls back to PU/PD), and EH forced to 0. Before 0005 nothing in mainline touched these pads | pinctrl-mtk-common-v2.c:733-790; mt6893-retroid-rp4pro.dts i2c0_pins; N5 |
| U4 | OBS | Stock runtime pad values of the other I2C pads in IOCFG_TM 0x11f30000 (stock i2c_dump_info "EH_CFG=0x39e7f, PU_CFG=0xd83a000, RSEL_CFG=0xffa", decoded with the mainline field table): i2c6 (400 kHz, GPIO200/201) EH 7, RSEL 3, PU 1; i2c5 (3.4 MHz PMIC bus, 202/203) EH 1, RSEL 3, PU 1; 24/25 EH 7, RSEL 2. Stock i2c0's own values are not in the log (it never errored) | dmesg.txt:5085, 5539; live.dts:1483-1490, 7222-7230 |
| U5 | EXT | MediaTek/ChromeOS reference for the same pads (MT8192 has the identical 204/205 layout): SCL0/SDA0 `bias-pull-up = <MTK_PULL_SET_RSEL_011>; drive-strength-microamp = <1000>` (= RSEL 3, EH 7) | mt8192-asurada.dtsi:1005-1011 |
| U6 | INF | The read data is a bus waveform, not chip data: after the ACK the byte reads 3 (A) then 2 (C) leading zeros and then all ones. A slave sending 0xff releases SDA at once; a run of zeros that changes length between identical reads is SDA rising over 2-3 bit times (5-7.5 us at 400 kHz) = weak pull-up / missing I2C pad assist. A chip in normal mode with a valid pointer would return a frame head, not 0xff | run 12 A/C |
| U7 | DER | Most likely cause: i2c0 pad state since 0005: EH 0 (stock pattern 7, U4/U5) and RSEL as booted, giving edges too slow for 400 kHz. Fix 0007 sets RSEL 3 + EH 7 as stock/reference | U1-U6 |
| U8 | UNK | Why slow edges NACK writes but let a read address "ACK" (a false ACK from SDA still low after bit 1 of 0x35 fits reads, but the same model also predicts false ACKs on writes). The on-device test below answers whether the pad values matter at all | - |
| U9 | OBS | Ruled out against stock: reset = GPIO20 active low, 20 ms + 60 ms (R2, N9, S3); INT GPIO21 input pull-up during reset, stock requests the IRQ only after firmware_info (dmesg.txt:5560-5573), so INT is no wake/strap in the stock flow; one supply only (vtouch-supply, live.dts:9331-9342, no vddio); one address 0x1a for app and bootloader (main_addr 0x1a, R4, N1); clock 400 kHz (S4) | as cited |
| U10 | DER | The bootloader path is not what breaks the chip: in 0004 the very first access after a clean reset is the D1 01 write (firmware_info), and it already fails | driver probe order, run 10/12 dmesg |
| U11 | UNK | Run 10 (pre-0005, EH as booted) also failed, but vtp had been cut by the late regulator cleanup and probe powered + reset the chip back to back (N6/N7); not comparable. If 0007 does not fix it, the next candidates are the real SCL rate (stock source 24.96 MHz on every bus, dmesg.txt:3274; check i2c_sel in clk_summary) and `clock-frequency = <100000>` | - |

Fix (rp4pro-touch14 1fa807463 on rp4pro-fix13, kernel/touch/0007, DT only): i2c0_pins
`bias-pull-up = <MTK_PULL_SET_RSEL_011>; drive-strength-microamp = <1000>;` (RSEL 3, EH 7). No driver change.
Check build: /Volumes/rp4build/out-touch14/build.sh (rp4pro_defconfig + rp4pro_drm_gpu_audio.config,
Image + drm-gpu-audio dtb + base dtb): exit 0; embedded drm-gpu-audio tree has `bias-pull-up = <0xcb>;
drive-strength-microamp = <0x3e8>;` in i2c0-pins; dtc warnings in build.log are the pre-existing ones (not in i2c0/touch).

### Test on image 12 without a new image (SoC pad registers only; reversible)

tools/touch-pad.py reads/writes only IOCFG_LT pad words for GPIO204/205 (and reads the GPIO mode/DI words);
it never addresses the touch chip. Copy it to the device (Debian, root). The `eh`/`rsel` steps change SoC pad
state: owner go first. Undo = `touch-pad.py restore`, or any reboot (pinctrl reapplies image 12's state).

    python3 /tmp/touch-pad.py read      # 1. expect on image 12: mode 1/1, di 1/1, pu 1, eh 0/0 (U3), rsel ?
    dmesg | grep -iE 'rsel|pinctrl'     #    any "Not support rsel value" line
    grep -iE 'i2c_sel|infra_ao_i2c0|iic_wrap_c' /sys/kernel/debug/clk/clk_summary   # rates (U11)
    python3 /tmp/touch-pad.py eh 7      # 2. stock/reference EH
    python3 /tmp/touch-pad.py rsel 3    #    only if step 1 showed rsel != 3
    python3 /tmp/touch-pad.py read
    i2ctransfer -y 0 r7@0x1a            # 3. A
    i2ctransfer -y 0 w2@0x1a 0xd0 0x00  #    B (pointer write only, as stock before every read)
    i2ctransfer -y 0 r7@0x1a            #    C
    modprobe -r hynitron_cstxxx; modprobe hynitron_cstxxx; dmesg | tail -5   # 4. only if B ACKed
    python3 /tmp/touch-pad.py restore   # 5. if nothing changed

Step 4's probe writes only what stock writes (D1 01, D1 09; A0 01 AA only on fallback).

Read:
- step 1 EH 0/0 confirms U3. di 0 on SDA/SCL at idle = a line held low (report it; that is not a pad-strength problem).
- After step 2, A/C return `ff ...` or real data (no 0x1f/0x3f lead-in) and B ACKs: U7 confirmed. Step 4 should
  print "cst3xx firmware version 0x01000003" and register "Hynitron cst3xx Touchscreen" (then section 5 steps 3-6).
  Image 13 + 0007 makes it permanent.
- A/C unchanged and B still NACKs with EH 7 and RSEL 3: pads are not the cause; restore, report step 1 and the
  clk_summary lines (U11). 0007 is still the stock/reference pad state and harmless.

## 12. Image 13: writes ACK, reads return no data - fix 0008/0009, tools/touch-i2c.py

Image 13 (0006 split read + 0007 pads RSEL 3 / EH 7): `modprobe hynitron_cstxxx` -> "cst3xx_firmware_info ic
mismatch, chkcode is 4294967047" (0xffffff07) -> "firmware info failed (-19), checking bootloader" -> "unable to
enter bootloader mode (last err -6, val 0x00)". After that, raw i2ctransfer on bus 0 is erratic: r7 = ff ff.., then
NACK, then 00 00..; pointer writes mostly NACK; one r8 after `w2 d2 08` = 7f ff ff ...

| ID | Tag | Finding | Source |
|----|-----|---------|--------|
| V1 | OBS | Progress vs image 12: the D1 01 write and the D1 FC pointer write ACKed (else -6 with "register pointer"); the probe died on the DATA of the read | driver 0006 error path, run 13 dmesg |
| V2 | DER | 0xffffff07 = bytes 07 ff ff ff (LE). Stock = 0f 00 ca ca (0xcaca000f, dmesg.txt:5536). Not lost leading bytes (would be 00 ca ca ..), not a 1-bit shift (would be 07 80 65 65). It is the image 12 signature again (1f ff.., 3f ff..; post-probe 7f ff..): a run of 1-5 zero bits after the address ACK, then SDA released for good. No chip data reaches the master; ACKs do | run 12/13 values |
| V3 | OBS | After the failed probe the chip is NOT held in reset: reset-gpios = GPIO20 ACTIVE_LOW, requested GPIOD_OUT_LOW (raw high), hyn_reset_proc ends at logical 0 (raw high), devm release leaves the level (pinctrl-paris has no gpio_disable_free), pinctrl default of the pin is output-high. vtp is always-on (0005) | driver, pinctrl-paris.c:774, rp4pro dts |
| V4 | OBS | But the last thing probe sent was the bootloader handshake: 5 x (reset, 7-11 ms, A0 01 AA, 2 ms, read A0 02), with no reset after the failure. If any A0 01 AA was taken, the chip sits in program mode. Post-probe raw transfers on 13 therefore probe an unknown chip mode and are not comparable to the probe's first read (fixed in 0008: reset after a failed handshake) | driver |
| V5 | OBS | SCL rate. Stock i2c0: "clock src frequency 24960000", id 0 freq 400000 div 5 (124.8 MHz univpll_d5_d4 / 5). Stock i2c6 at 400 kHz from the same source (register dump): TIMING 0x405, LTIMING 0x23, EXT_CONF 0x1801, HS 0x8000, IO_CONFIG 3 (open drain), CONTROL 0x3e (CLK_EXT_EN set = clock stretching) | dmesg.txt:3264, 3274, 5069 |
| V6 | DER | Mainline i2c-mt65xx (mt8192_compat: timing_adjust + ltiming_adjust) at 400 kHz from 24.96 MHz computes HTIMING 0x1b, LTIMING 0x23, EXT 0x1201, CLOCK_DIV 0: high 28 + low 36 cycles = 390 kHz. Stock: low identical (0x23), high 5x6 = 30, START setup 24 vs 18 cycles = 378 kHz. So the bus timing equals stock IF the mainline clk tree reports i2c_sel = 124.8 MHz (mux parents clk26m / mainpll_d4_d8 / univpll_d5_d4, read from hardware). Never captured on mainline (UNK). i2c5 working proves nothing here: the MT6360 takes up to 3.4 MHz. At 100 kHz mainline gives high 2x60, low 2x64 cycles (100.6 kHz) | simulation of mtk_i2c_set_speed/check_ac_timing (scratch), i2c-mt65xx.c:700-940 |
| V7 | OBS | Other controller settings equal stock: open drain, clock stretching enabled, no push-pull in stock DT, clock-div 5. DELAY_LEN 2 vs stock 0xa only matters between messages of one transfer, which the split read (0006) no longer uses | i2c-mt65xx.c mtk_i2c_init_hw, live.dts:9309-9330 |
| V8 | OBS | Read sequence/length equal stock: D1 01, 10 ms, pointer D1 FC with STOP, separate 4-byte read (S1-S3). Stock waits no longer after D1 01 | section 10 |
| V9 | INF | Most likely: signal/timing margin on i2c0 at 400 kHz. 0007 (pad strength) turned NACKed writes into ACKed ones, so the pads matter and the bus is marginal; reads, where the chip must drive SDA and may stretch SCL, still fail. Ranked: (a) margin at 400 kHz -> 100 kHz (0009); (b) real SCL not 390 kHz (clk_summary, below); (c) chip mode leftovers, only for post-probe transfers (V4) |  - |
| V10 | UNK | Physical cause (pull-up rail/strength of the touch FPC, chip IO voltage vs 1.8 V pads); not measurable without a scope. The pad sweep (touch-pad.py, owner go) + touch-i2c.py is the remote substitute | - |

Fix (rp4pro-touch15 on rp4pro-boot14 8fcddddac, worktree /Volumes/rp4build/wt-touch15):
- 0008 Input: hynitron_cstxxx: firmware info tried 3 times, each after a fresh reset, before the bootloader
  handshake; chkcode mismatch logs hex + raw bytes; after a failed handshake the chip is reset again so it runs
  its firmware (bus checks after a failure then see the probe's state). Writes only what stock writes.
- 0009 arm64: dts: rp4pro: i2c0 clock-frequency 100 kHz (dtsi default; stock 400 kHz). 28-byte frame ~3 ms.
Check build: /Volumes/rp4build/out-touch15/build.sh (see 12.2).

### 12.1 Diagnostic on image 13/14 (owner-free; no new image)

tools/touch-i2c.py (copy to /tmp on the device; Debian v5+ has python3 + i2c-tools). It sends only what stock
sends: GPIO20 reset pulse (via /dev/mem DOUT set/clr, as the driver's reset), D1 01, pointer writes D1 FC/D2 04/
D2 08, reads, D1 09; each as its own transfer with STOP. Never A0 01 AA, D0 00 AB or a program command.

    modprobe -r hynitron_cstxxx 2>/dev/null
    python3 /tmp/touch-i2c.py state        # GPIO20/21, vtp, clk_summary i2c lines, binding
    python3 /tmp/touch-pad.py read         # 0007 applied? expect mode 1/1 di 1/1 pu 1 rsel 3/3 eh 7/7
    python3 /tmp/touch-i2c.py info 5       # 5 x (reset + stock info sequence), 10 ms after D1 01
    python3 /tmp/touch-i2c.py info 5 50    # same, 50 ms after D1 01
    python3 /tmp/touch-i2c.py plain 20     # reset, 20 plain 4-byte reads, no write at all
    dmesg | tail -20

Read:
- `state` clk line i2c_sel != 124800000: the real SCL is not 390 kHz (V6); report the rate. A lower rate makes
  the 400 kHz setting slower than stock (harmless); a higher one (or a wrong mux index) is a cause by itself.
- `info` d1fc = `0f 00 ca ca` every round: the chip answers after a clean reset; the remaining difference to the
  driver is the bootloader leftover / timing; 0008 handles it. Report d204/d208.
- `info` d1fc = varying `0x 0.. then ff`: reads fail even after a clean reset (V2), with or without 50 ms -> bus
  margin; image 15 (100 kHz) is the next test. If the owner gives a go for SoC pad writes, repeat `info 3` after
  `touch-pad.py rsel 0..3` / `eh 0..7` steps (reversible, `touch-pad.py restore`) and note which values give
  `0f 00 ca ca`.
- `plain` all `ff ff ff ff` (no zero lead-in) while `info` fails: the zero runs come with addressed reads after a
  write; report it.
- Errors E6 (NACK) on d101 again: pads not as 0007 (check touch-pad read).

Expected with image 15 (0008 + 0009, touch =m): `modprobe hynitron_cstxxx` -> "cst3xx firmware version
0x01000003" and "Hynitron cst3xx Touchscreen", then section 5 steps 3-6. If it still fails: dmesg shows the
chkcode bytes for each of the 3 tries; run 12.1 (`info` now runs at 100 kHz) and report both.

### 12.2 Build check
/Volumes/rp4build/out-touch15/build.sh in the OrbStack VM: exit 0; W=1 hynitron_cstxxx.o has no warnings; the embedded
drm-gpu-audio tree has `clock-frequency = <0x186a0>` in i2c0 (log run.log, i2c0.txt there). Commits ab33926c5 (0008),
5859c4af7 (0009) on rp4pro-touch15. Not pushed (kernel origin is PUBLIC).

## 13. Image 17: touch works; orientation mapping for sway (rootfs v9, 2026-12-03)

Image 17 (100 kHz + retry): cst3xx probes at boot, fw 0x01000003, input "Hynitron cst3xx Touchscreen" (event3).
Raw corners with the kiosk in landscape (sway `output * transform 90`): screen top-left -> (734,56), bottom-right
-> (15,1319). Range x 0..749, y 0..1333 = panel-native portrait pixels (DSI 750x1334), i.e. raw = native.

Math: libinput's calibration matrix [a b c; d e f] maps normalized device coords (u,v) = (x/749, y/1333) to
normalized screen coords: u' = a u + b v + c, v' = d u + e v + f. Under transform 90 the landscape screen's x runs
along native +y and its y along native -x: top-left (u,v) = (0.98,0.04) must give (0,0), bottom-right (0.02,0.99)
must give (1,1) -> u' = v, v' = 1 - u -> `0 1 0 -1 0 1` (check: (0.98,0.04) -> (0.04,0.02); (0.02,0.99) ->
(0.99,0.98)). Other transforms: 270 = 90 + 180 flip -> `0 -1 1 1 0 0`; 180 -> `-1 0 1 0 -1 1`; normal = identity.
wlroots does not rotate touch with the output transform, so the matrix is needed with map_to_output.
v9: sway.config `input type:touch map_to_output DSI-1` + `calibration_matrix` from rp4-kiosk touch_matrix()
(per SWAY_TRANSFORM), udev LIBINPUT_CALIBRATION_MATRIX for the default 90 (63-rp4-touch.rules; sway's setting
overrides it), hynitron_cstxxx in modules-load.d. Before v9 sway ran with WLR_BACKENDS=drm only (no input devices
at all); v9 adds libinput (kiosk.conf SWAY_LIBINPUT). RetroArch uses its own udev input (raw, unrotated touch)
unless kiosk.conf RA_INPUT=wayland. Unverified on device: all of v9's touch path (research/test-18-v9.md B10-B11).
