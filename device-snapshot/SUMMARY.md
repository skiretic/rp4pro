# Device snapshot summary (2026-12-02, read-only, rooted stock fw 167)

Written by the main session from the snapshot agent's report (agent could not write it).
Tags: OBS = seen in a file here (cited), INF = inference, UNK = unknown.

## Gamepad
- OBS: only process holding /dev/uinput is PID 1484 com.rp.mapping (RsMapping.apk, uid 1000),
  fds 73/78; it also holds /dev/rscom (fds 0/72). uinput_holders.txt:1-2, uinput_proc_1484.txt:17,86
- OBS: /dev/rscom = char 4,65 = ttyS1 = mt6577-uart @0x11003000 (apuart1), irq 91,
  RX GPIO94 / TX GPIO95. extra/rsdev.txt, extra/tty_driver_serial.txt, dmesg.txt:1512, live.dts:8278
- OBS: root daemon /system/bin/pservice renames /dev/ttyS1 -> /dev/rscom at boot
  (SELinux rename audit dmesg.txt:9297-9307). init_rcs.txt:3201-3206
- OBS: counters rx 331874 / tx 131 bytes; rx idle when no input.
- OBS: librsinput.so opens /dev/rscom, cfsetispeed/tcsetattr; also opens /dev/rstouch (misc 10,48).
- INF (high): buttons/sticks come from an external MCU on SoC UART1 -> mainline needs a
  serdev driver on &uart1. UNK: baud, framing.
- OBS: panel node has mcu-gpios = <&pio 22> (live.dts:1258). INF: MCU power/reset line.

## Display
- OBS: DSI0 panel@0 compatible "nt36672a,rt4801,vdo"; driver panel-nt36672a-rt4801-vdo,
  video mode, 750x1334@60. live.dts:1226-1270, dmesg.txt:4402, 23550
- OBS: LCD bias ocp2131 @ i2c6 0x3e; backlight disp_pwm0. UNK: DSI lane count.

## Touch
- OBS: Hynitron CST3xx (chip 0x94, fw 0x1000003), driver hyn_ts, i2c0 (0x11015000) addr 0x1a,
  IRQ GPIO21, reset GPIO20; via MTK tpd as event2. live.dts:9331, dmesg.txt:5488,5551-5555

## Fan
- OBS: vendor driver mid_custom (/odm/mid_custom); enable GPIO18; GPIO148 func 1 = PWM;
  sysfs fan (=1), fan_pwm (=156), world-writable via init. live.dts:3210-3213,5629-5636
- INF: legacy MTK PWM block @11006000; writer probably rp3settings. dmesg.txt:11387,23627

## Misc
- OBS: DT carries leftover AYN Odin FPGA nodes; vendor drivers/misc/retrostation fails GPIOs 37/187/188.
- OBS: SELinux effectively permissive (permissive=1 denials). Debug console ttyS0 @ 921600.
- Not collected: debugfs (not mounted; mounting changes state -> needs owner go).
