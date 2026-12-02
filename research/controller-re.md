# RP4 Pro built-in controller: how input reaches Android (RE report)

Date: 2026-12-02. Device fw V1.0.0.167. Sources analysed offline only (no adb used).

Tags: OBS = seen directly in code/file (cited). DER = derived mechanically from OBS.
INF = inference (with the check that would confirm it). UNK = open.

Artifacts:
- Java: /Volumes/external2/rp4pro/decompiled/{RsMapping,RP3Settings,FactoryTest,GameAssistant}/ (jadx 1.5.7)
- Native: /Volumes/external2/rp4pro/decompiled/librsinput/librsinput.so (from RsMapping.apk lib/arm64-v8a),
  full Ghidra 12.2 decompile: /Volumes/external2/rp4pro/decompiled/librsinput/librsinput_decomp.c
  (addresses below are Ghidra addresses, image base 0x100000; file vaddr = addr - 0x100000).
- librsinput.so is NOT stripped: all function names below are real symbols (OBS, `nm -D`).

## TL;DR

- The controller is a separate MCU on MediaTek UART1 (/dev/ttyS1, renamed /dev/rscom),
  115200 8N1, raw mode, no flow control. (OBS code + coordinator live facts)
- Framing (both directions): `A5 D3 5A 3D | seq | cmd | len(u16 LE) | payload[len] | xor`,
  xor = XOR of bytes seq..payload end. Total = len + 9. (OBS uart_poll_frame, getCheckSum, writeDataToMcu)
- MCU->host cmd 0x02 = input report: u16 BE button bitmap + 6 x s16 LE axes
  (L2, R2, LX, LY, RX, RY). cmd 0x01 = control/response. (OBS FUN_00120630 "read_uart_data")
- Userspace creator of the uinput gamepad + mouse: librsinput.so inside the persistent
  system app com.rp.mapping (RsMapping.apk), started from System.loadLibrary -> JNI_OnLoad. (OBS)

## 1. Who creates the uinput devices

| ID | Tag | Finding | Source |
|---|---|---|---|
| U1 | OBS | com.rp.mapping manifest: `sharedUserId=android.uid.system`, `android:persistent="true"`, `directBootAware`, Application class `com.ro.mapping.application.MappingApplication`; one exported service `com.ro.mapping.service.ApiService` (action `com.ro.mapping.action.MAPPING_SERVICE`, no permission); activity `MCUActivity` (MCU upgrade UI). No receivers, no uses-permission. versionName `3.0(20250830_110847)` | decompiled/RsMapping/resources/AndroidManifest.xml |
| U2 | DER | Start path: persistent app is launched by system_server at boot -> `MappingApplication.onCreate` -> `AppMapping.init` -> class `com.ro.mapping.core.Mapping` static init `System.loadLibrary("rsinput")` -> `JNI_OnLoad` (0x113cec) | MappingApplication.java, Mapping.java:37, decomp |
| U3 | OBS | `JNI_OnLoad` calls: create_log, device_driver_init, eventhub_create, manager_create, trigger_init, status_init, init_event_thread | decomp 0x113cec |
| U4 | OBS | `manager_create` (0x116670) -> `rsdev_init` (0x122bbc) -> model switch -> `rsdev_init_u3` (0x11e9d0) -> `uart_init("/dev/rscom",0x1c200)` then `protocol_init()` then `gp_create(get_gamepad_name(), ...)` | decomp |
| U5 | OBS | `gp_create` (0x125a2c): `open("/dev/uinput", O_WRONLY)`, UI_SET_EVBIT(EV_KEY=1, EV_ABS=3, EV_SYN=0), UI_SET_KEYBIT for a table of codes, UI_SET_ABSBIT 0,1,2,5 (X,Y,Z,RZ: min -32767 max 32767), 10,9 (BRAKE,GAS: 0..32767), 0x10,0x11 (HAT0X/Y: -1..1); writes legacy `struct uinput_user_dev` (0x45c bytes, bustype 3), then UI_DEV_CREATE (0x5501) | decomp |
| U6 | OBS | Name/IDs: gamepad "type" 1 = "X-Box Controller" -> uinput name **"Xbox Wireless Controller"**, vid 0x2022, pid 0x3002; type 0 = "Retroid Pocket Controller" (name kept), vid 0x2022 pid 0x3001; type 2 = "None Controller" (no key/abs bits). On "Q4"/type-7 models vid 0x2020 pid 0x111/0x112 | gp_create, get_gamepad_name/vendor/product 0x125fac.. |
| U7 | OBS | Type comes from JNI callback `Mapping.getGamepadType()`; AppMapping overrides it: 2 if `noCreateGamepadButtonLayout`, 1 if `flipButtonLayout`, else 0. Native fallback reads `persist.sys.gamepad.type` ('1'->1, '2'->2) | AppMapping.java:145, getGamepadType 0x113aac |
| U8 | INF | Live device shows "Xbox Wireless Controller" 0x2022:0x3002 while getprop has `persist.sys.gamepad.type=0` -> the Java setting (flipButtonLayout / "Xbox layout") is on, which selects type 1. Confirm: read RsMapping shared prefs (CommonSettings) on device | U6, U7, device-snapshot/getprop.txt |
| U9 | OBS | Mouse: `rsinput_init` (0x1267c4) -> `virtual_ms_create("Retroid Pocket Virtual Mouse")`; also `ts_create` (virtual touchscreen) and, on model type 3 only, "Retro Station Virtual Keyboard" | decomp |
| U10 | OBS | Coordinator live facts: PID 1484 (com.rp.mapping) is the only holder of /dev/uinput and holds /dev/rscom | device-snapshot (coordinator message) |
| U11 | OBS | JNI classes: `com.ro.mapping.core.Mapping` (MCUInit, getMCUVersion, mcuPowerCtl, updateMCU, sendDataToMCU, setFanSpeed, setFanEnabled, setActivated, set/getJoystickCalibrationData, set/getJoystickSensitivity, set/getJoystickDeadZoneRadius, set/getAnalogTriggerDeadzoneTravel, setTriggerAnalogEnabled/DigitalEnabled, updateCalibrationSetting, currentRawEvent, setGamepadConfigToNative, setGamepadName, setCombCode, setM1M2Custom, setRationChange, sendKey, clearAllInputs, refreshSubscribedInputIds/Fds) and `com.ro.mapping.core.impl.device.Native{Gamepad,Mouse,Keyboard,Touchscreen}Device` (open/close/native*) | `nm -D`, Mapping.java |
| U12 | OBS | `Mapping.start()` only calls `MCUInit()`, which merely caches JNIEnv/`postEvent` method; the UART/uinput work already happened in JNI_OnLoad | Mapping.java:251, decomp 0x113db0 |
| U13 | OBS | `setActivated(bool)` (screen on/off from AppMapping's SCREEN_ON/OFF receiver) -> `rsdev_power_manage` -> u3 vtable -> `rsdev_screen_status` -> `setScreenStatus` (sends MCU cmd 07, see P8) | AppMapping.java:37-45, decomp 0x11f9f8, 0x11a348 |
| U14 | OBS | Privileged helper: native `device_cmd_ctl` writes shell command strings (0x1000-byte blocks) to AF_UNIX stream socket **/dev/rsinput** (e.g. `setprop persist.sys.mcu.checkerrs N`, `chmod 0777 /dev/adckey`, `am start ...`). Java uses Binder service "PServerBinder" (p0.e: transact code 0, string array [cmd, flag]) for `setprop persist.sys.gamepad.type N`. Server side for both = /system/bin/pservice (coordinator: strings "/dev/rsinput", "PServerBinder", "rsinput manager ...") | device_driver_init 0x1108ac, device_cmd_ctl 0x11098c, p0/e.java, device-snapshot/extra/pservice.txt |
| U15 | OBS | pservice also contains `chown system system /dev/ttyS1`, `chmod 0644 /dev/ttyS1`, "/dev/rscom"; coordinator observed it renames ttyS1 -> rscom at boot | strings super.img, pservice.txt |

Event pipeline inside the process (OBS): reader thread `FUN_00120630` ("read_uart_data")
polls frames, converts them to `struct input_event` (24 B) and writes them into a pipe
(`rsdev_init_u3`: `pipe()`, write end DAT_001b0ae8, guarded by mutex_wpipe); the read end is
added to an epoll "eventhub" (`eventhub_append`) and `deal_event`/`dispatch_default_output`
run the mapping modes (gamepad_mode, gamepad_to_mouse, map_mode, key_to_tp, ...) and finally
`gp_send_events` / `ms_send_events` / `ts_send_events` write to the uinput fds.

## 2. Data source: device node and settings

| ID | Tag | Finding | Source |
|---|---|---|---|
| D1 | OBS | Path string "/dev/rscom" (only UART path in the lib; no ttyS/hidraw/i2c/spidev used for the pad) | uart_init callers 0x11e9d0, 0x11f600, 0x11f7b4, 0x120630 |
| D2 | OBS | `uart_init` (0x122d28): `open(path, 0x102)` = O_RDWR\|O_NOCTTY (arm64: O_NOCTTY=0x100), blocking (no O_NONBLOCK). `tcgetattr`, then builds a fresh termios: c_iflag=0, c_oflag=0, c_lflag=0, **c_cflag=0x8b0 = CS8\|CREAD\|CLOCAL** (no PARENB, no CSTOPB, no CRTSCTS), c_line=0, **VTIME=20 (2.0 s), VMIN=7**; `cfsetispeed/cfsetospeed(0x1002)` = **B115200**; `tcflush(TCIFLUSH)`; `tcsetattr(TCSANOW)` | decomp; termios byte offsets 0x30..0x3f of the local struct |
| D3 | DER | => 115200 baud, 8N1, raw, no flow control. The 2nd arg 0x1c200 (=115200) is ignored; the speed constant is hard-coded | D2 |
| D4 | OBS | (coordinator, live) /dev/rscom is char 4,65 = ttyS1 = MTK apuart1 (mt6577-uart @0x11003000, irq 91), RX GPIO94 / TX GPIO95 | device-snapshot |
| D5 | OBS | dtbo fragment@35 enables `apuart1` with pinctrl uart1 RX=GPIO94 (pinmux 0x5e01), TX=GPIO95 (0x5f01) | stock-image/dtbo/dtbo_a_0.dts:1058-1115 |
| D6 | OBS | Model detection `rsdev_pid_detect` (0x122358): `ro.vendor.retro.name` "4.0P" -> type 0x10 ("4.0" -> 9); device has `ro.vendor.retro.name=[4.0P]` -> type 0x10 -> u3 driver (bitmask 0x3702da) | decomp, data 0x1324fc = "4.0P", device-snapshot/getprop.txt |
| D7 | OBS | Write path: `usart_send_data` = single `write()` of the whole frame; `usart_send_buf` (model type 1 only) writes byte-by-byte with usleep(100) | 0x123a20, 0x123970 |
| D8 | OBS | MCU power: `mcu_power_ctl` writes "mcupower 0"/"mcupower 1" to the first openable of /sys/hdmi/driver_ctl, /sys/devices/platform/rsgpio/driver_ctl, /sys/devices/virtual/hdmi/backlight/driver_ctl. Kernel has drivers/misc/retrostation/{hdmi.c,gpio.c}, "mcupower ", "cannot get mcu-gpios"; panel@0 DT node has `mcu-gpios = <&pio 0x16 0>` (GPIO22) | 0x119574, strings stock-image/Image, dtbo_a_0.dts:900 |
| D9 | INF | GPIO22 is the MCU power/enable line toggled by "mcupower". Confirm: read /sys/kernel/debug/gpio for GPIO22 level, and its value after `echo mcupower 0 > /sys/hdmi/driver_ctl` (only when owner agrees - kills the pad) | D8 |
| D10 | OBS | Other nodes seen in lib for other models (not RP4 Pro path): /dev/adckey, /dev/aynkey, /sys/class/hwmon/hwmon1/device/gpio*_adc* (console/Q4 models) | strings |
| D11 | OBS | mtk-kpd (/dev/input, platform 10010000.kp) is NOT the pad source; the lib also opens all /dev/input/event* via inotify only to manage external pads | manager_create |

## 3. Wire protocol

### 3.1 Framing (both directions, OBS)

```
off  size  field
0    4     magic  A5 D3 5A 3D                  (sendBuf init @0x13d849; RX check in uart_poll_frame)
4    1     seq    host: 1..255 wrapping (DAT_001b09f0); MCU: checked for gaps (MCU_FRAME_LOSS)
5    1     cmd    (type)
6    2     len    u16 little-endian, payload length (RX rejects len > 299)
8    len   payload
8+len 1    chk    XOR of bytes [4 .. 8+len-1]  (seq ^ cmd ^ len_lo ^ len_hi ^ payload...)
total = len + 9
```

| ID | Tag | Finding | Source |
|---|---|---|---|
| P1 | OBS | RX: read 8 bytes; if first 4 bytes (big-endian u32) != 0xA5D35A3D it scans up to 0x40 bytes for the magic and shifts (MCU_HEADER_ERROR_*); other recognised 4-byte tags 0x47B357E2 and 0x3C3D3E3F set frame types 1/3 (ignored by the reader) | uart_poll_frame 0x122fec |
| P2 | OBS | Bad checksum -> counts, `setprop persist.sys.mcu.checkerrs <n>` via /dev/rsinput, frame type 5 (dropped). Any non-type-2 frame result -> tcflush + close + reopen /dev/rscom | 0x122fec, 0x120630 |
| P3 | DER | Worked check: version request = `A5 D3 5A 3D ss 01 01 00 06 (ss^06)`; xor of ss,01,01,00,06 = ss^06 matches the code's chk | getMcuVersion 0x1193d8 |

### 3.2 MCU -> host

| ID | Tag | Finding | Source |
|---|---|---|---|
| P4 | OBS | Reader dispatch on frame[5]: 0x02 = input report; 0x01 = control (-> `processData(payload,len)`); 0x03/0x04 = ignored; other = tcflush | FUN_00120630 ("read_uart_data") |
| P5 | OBS | Input report payload (cmd 0x02): bytes 0-1 = 16-bit button bitmap, **big-endian** (value = p[0]<<8 \| p[1]); then six 16-bit **little-endian signed** axes at p[2..13], axis i code table @0x132362 = {0x138 (L2), 0x139 (R2), ABS_X, ABS_Y, ABS_Z, ABS_RZ} | 0x120630 loop `while (uVar38 != 6)`, puVar39 += 2 |
| P6 | OBS | Button bit -> Linux code (table @0x13db50, bit15 first): 15 BTN_B/EAST 0x131, 14 BTN_A/SOUTH 0x130, 13 BTN_Y/WEST 0x134, 12 BTN_X/NORTH 0x133, 11 DPAD_RIGHT 0x223, 10 DPAD_LEFT 0x222, 9 DPAD_DOWN 0x221, 8 DPAD_UP 0x220, 7 BTN_BACK 0x116 (remappable), 6 KEY_HOME 0x66, 5 THUMBR 0x13e, 4 THUMBL 0x13d, 3 START 0x13b, 2 SELECT 0x13a, 1 TR/R1 0x137, 0 TL/L1 0x136 | data dump of 0x13db50 |
| P7 | OBS | D-pad: if UP+DOWN (0x300) or LEFT+RIGHT (0xC00) both set the pair is suppressed; dpad also mirrored to HAT0X/HAT0Y (`gamepad_codes_convert` 0x122cb8: 0x220/0x221 -> ABS 0x11, 0x222/0x223 -> ABS 0x10) | 0x120630, 0x122cb8 |
| P8 | OBS | Sticks: raw s16 stored, normalised as (raw - center) * gain / (radius * prop), clamped to +-1, scaled by **-32767** (Y/X inversion) -> ABS_X/Y/Z/RZ. Triggers: digital mode -> ABS_BRAKE(10)/ABS_GAS(9) 0 or 32767 (+ BTN_TL2/TR2), analog mode uses deadzone-adjusted value | 0x120630 (rsdev_update_adc logs) |
| P9 | OBS | Factory calibration file on this device (dumps/fw167/nvcfg.bin, ext4 nvcfg partition): left_x_center=-43 left_y_center=23 left_x_max=1234 left_x_min=-1282 left_y_max=1266 left_y_min=-1272 right_x_center=13 right_y_center=-7 right_x_max=1291 right_x_min=-1271 right_y_max=1302 right_y_min=-1276 l2_min=700 l2_max=1752 r2_min=700 r2_max=1524 | `grep -a` on nvcfg.bin |
| P10 | DER | => MCU sends sticks as signed, roughly centred at 0, range about +-1280; triggers as unsigned ~700 (released) .. ~1500-1750 (full). Matches lib defaults for this model class (max 1200, min -1200, center 0) | P9, rsdev_init_u3 default branch for mask 0x170280 (type 0x10 = bit16) |
| P11 | INF | Exact report length is 14 bytes (frame 23 bytes) or longer with trailing fields not read by this code. Confirm: capture raw bytes from /dev/rscom with the app stopped (e.g. `cat /dev/rscom \| xxd` after `stty -F /dev/rscom 115200 raw`) | P5 |
| P12 | INF | Report rate: `persist.mapping.gamepad.frame` (default "4", @0x132341) is sent to the MCU as a u32 in the config command (P13) -> likely report interval in ms (250 Hz). Lib computes fps every 100 frames (rate_fps, shown in MCUActivity "loss/all/fps"). Confirm: measure frame rate in the raw capture | get_joystick_frame 0x11f068 |
| P12b | OBS | processData sub-commands (cmd 0x01, payload[0]): 0x01 MCU boot/ready -> host sends config (P13) + version request; 0x02 version string (ASCII, <=64, must not start 'B') -> `persist.vendor.app.version`; 0x04 resend upgrade block; 0x05 sets mcu_time_value0; 0x06 app flash size (p[1]*1024) -> host replies 01 02; 0x07 MCU asks screen state -> host sends 07; 0x08 UART test echo; 0xE9 request upgrade; 0xEA in bootloader (+flash size); 0xEB erase done; 0xEC next block; 0xEE upgrade ok; 0xEF upgrade failed | processData 0x11a4ac |

Live: `persist.vendor.app.version=[V01.05.001.01 2024-11-01 17:56:02]` (OBS getprop) = MCU firmware version reported over this link.

### 3.3 Host -> MCU (all cmd byte 0x01, payload[0] = command id)

Commands are queued in a 16-slot ring (0x20 bytes each, @0x1b07ae) and sent by
`send_cmd_thread` (FUN_0011ae34) one per wake-up; the thread sleeps DAT_0013da50 us
(10000 when screen off, 100000 after version received). (OBS)

| ID | Tag | Payload (after the 8-byte header) | Meaning | Source |
|---|---|---|---|---|
| P13 | OBS | `05 01 | u32BE A | u32BE frame` (len 10). For retro.name 4.0P/4.0/etc A = 5; others 10; type 4 = 15 | report config (sent on MCU-ready 0x01) | mcu_init_data 0x11f28c, set_joystick_frame |
| P14 | OBS | `06` (len 1) | get MCU version | getMcuVersion 0x1193d8 |
| P15 | OBS | `07 01` / `07 02` (len 2) | screen on / screen off. While screen is off the reader also re-sends `07 02` every ~165 frames | setScreenStatus 0x11a348, 0x120630 tail |
| P16 | OBS | `02` (len 1) | ack of flash-size message | processData case 6 |
| P17 | OBS | `E9` (len 1) | request upgrade (then MCU bootloader; image /vendor/firmware/mcuapp_firmware.bin, version file /vendor/firmware/versioninfo.txt, md5 check; `persist.sys.mcu.update`) | request_mcu_upgrade 0x11a078, processVersion |
| P18 | OBS | `05 02 | 00 00 00 EF | 00 00 00 0B` | fan PWM init - only sent for model type 4 (3.5Flip?) | fun_pwm_init 0x11f228, mcu_init_data |
| P19 | OBS | `05 03 | u32BE enable | u32BE speed` | fan enable/speed (Java setFanEnabled/setFanSpeed via ApiService) | set_fan_enable 0x11f580 |
| P20 | OBS | `09 01|02 | 00 00 00 0A | u32BE frame` | debug/test from MCUActivity buttons (sendDataToMCU(1,x)); sendDataToMCU(0,..) sends P13 form with bytes from 0x131510 | send_cmd_data_type1/2 0x11aa54, 0x11aba0 |
| P21 | INF | No rumble/LED commands exist in this library (no ff/vibration code, uinput has no EV_FF). Confirm: none of the RP4 Pro hardware vibrates via MCU (vibration motor may be a separate kernel vibrator) | absence in symbol/strings list |
| P22 | INF | Fan on RP4 Pro is probably not MCU-driven (fan commands only in model-4 init path; DT has `mid_custom: fan-gpios`). Confirm: check whether ApiService setFanSpeed is ever called on RP4 Pro, and the fan sysfs under mid_custom | P18, P19, dtbo |
| P23 | INF | The live 131 tx bytes since boot = a handful of these frames: version req 10 B, config 19 B, screen 07 frames 11 B each (several screen on/off cycles + periodic 07 02 while off). Exact mix UNK. Confirm: strace -e write -p 1484 or sniff UART TX | P13-P15 sizes |

## 4. Mouse mode, remapping, calibration storage (brief)

| ID | Tag | Finding | Source |
|---|---|---|---|
| M1 | OBS | Remap/mouse/macros: Java `GamepadConfig` (keyConfigs, joystickConfigs, macroConfigs, mouseConfigs) pushed with `setGamepadConfigToNative`; native mode engines: gamepad_mode, gamepad_to_mouse, mouse_adjust_view, map_mode, key_to_tp, joystick_to_direkey, simple_dirskill, keyboard_direction | decomp, sdk/config/*.java |
| M2 | OBS | Mouse output = uinput "Retroid Pocket Virtual Mouse"; touch-mapping output = vendor misc device /dev/rstouch (10,48; kernel "rstouch_write") opened O_RDWR\|O_NOCTTY by `create_rstouch_fd`, used by ts_send_events_private (virtual touch injection for key-to-touch mapping) | 0x126c0c, kernel strings |
| M3 | OBS | Per-user settings: RsMapping SharedPreferences (sensitivity, deadzone, trigger deadzone, user stick calibration strings) via ApiService; props `persist.sys.gamepad.type`, `persist.sys.gamepad.{select,start,home,back}` (key overrides), `persist.dock.gamepad.type`, `persist.mapping.gamepad.frame` | ApiService.java, strings |
| M4 | OBS | Factory stick calibration: text file `key=value\n` (keys in P9). Path chosen by model: type 0x10/9 -> **/mnt/vendor/nvcfg/retrostation/joys**; others /mnt/vendor/persist/retrostation/joys or /mnt/vendor/retrostation/joys. Read at init by `rsdev_read_factory_settings` (0x118814). FactoryTest `GamepadCalibrationActivity` writes it (paths in b/b/a/c.java) using raw values from `currentRawEvent()` | decomp, FactoryTest sources |
| M5 | OBS | IPC for other apps: Binder interface `com.ro.mapping.sdk.IServerApi` (ApiService) - RP3Settings/GameAssistant bind it (RP3Settings Z0/a.java, p002a1/e.java) | sources |

## 5. Manifests

| ID | Tag | Finding | Source |
|---|---|---|---|
| A1 | OBS | RsMapping: see U1 | manifest |
| A2 | OBS | RP3Settings (`com.retroidpocket.rp3settings`): `sharedUserId=android.uid.system`, `persistent=true`; permissions INTERACT_ACROSS_USERS, VIBRATE, WAKE_LOCK, REBOOT; services: SecondaryPowerTileService, KeepScreenOnTileService, ForceLandscapeTileService (QS tiles, BIND_QUICK_SETTINGS_TILE), CleanProcessService; provider SettingsSwitchesProvider (exported); activities incl. InputControlActivity, MouseModeMappingActivity, CursorModeSettingsActivity, FactorySettingsActivity; no receivers. libnative.so only has VideoOutputPortStatusMonitor (reads sys/class/qpdata_x/qpdata_x) - not input related | decompiled/RP3Settings/resources/AndroidManifest.xml, strings libnative.so |
| A3 | INF | Platform-signed (needed for sharedUserId system). Confirm: `apksigner verify --print-certs` vs framework-res cert | A1, A2 |

## 6. Open / to confirm on device

- U8: which Java setting makes the pad "Xbox Wireless Controller" (prefs dump).
- P11/P12: raw capture of /dev/rscom (stop com.rp.mapping first, or use a second reader carefully) -> report length and rate.
- P23: `strace -f -e trace=write,read -p 1484` (root) to see TX frames.
- D9: GPIO22 = MCU power.
- UNK: meaning of the first u32 (5) in the 05 01 config command; meaning of MCU frame tags 0x47B357E2 / 0x3C3D3E3F.

## Porting notes (DER)

A Linux replacement only needs: open ttyS1 115200 8N1 raw; wait for/handle cmd 0x01 sub 0x01,
send `05 01 00000005 00000004` and `06`, send `07 01` (screen on); parse cmd 0x02 frames
(P5/P6), apply the nvcfg calibration (P9), emit via uinput or a serdev input driver.
MCU power via the retrostation hdmi/gpio driver or GPIO22 directly.
