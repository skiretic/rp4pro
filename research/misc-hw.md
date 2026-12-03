# Battery %, headphone jack, vibrator, LEDs (misc20, image 18m)

Branch rp4pro-misc20 (worktree /Volumes/rp4build/wt-misc20) on rp4pro-boot18 8730b00ab. Patches:
kernel/misc20/. Build: kernel/misc20/build18m.sh (obj-misc20) + kernel/rp4pro-boot/pack16.sh 18m
-> /Volumes/rp4build/out-rp4pro/boot-rp4pro-18m.img (marker firstboot18m), built 2026-12-03:
sha256 8e12c0ef262e20fb5a1583ba4723c0bb0ca3321ad735e9405db6628cf9a764a0, rel 7.3.4-rp4pro-g9db95970b631
(commits 173804f44 battery, fa9577cb9 ACCDET, 629e67dce vibrator, 10bdde26a LEDs, 9db95970b marker).
Checks pass: header vs stock only sizes/id differ, dtb section identical, gzip FLG 0, marker in Image,
embedded cpio = initramfs-18m.cpio, depmod -e clean, all modules vermagic = rel, dtb has the battery /
vibrator / mt6360-led nodes and eint-detect-mode 4, OF aliases present for the three new modules,
CHARGER_MT6360 still off. Userspace staging (not yet
in tools/rootfs-overlay, so the v10 build is untouched): tools/misc20/. Nothing here has run on the
device: every "works" below is INF until the tests in section 6.

## 1. Findings

| ID | Tag | Finding | Source |
|---|---|---|---|
| MH1 | OBS | Stock battery = MT6359 gauge ("mediatek,mt6359_gauge", gauge 3.0 + closed fuelgauged); profile bat_gm30 battery0_profile_t0..t4 = 100 rows (DOD 0.1 mAh, OCV 0.1 mV, R 0.1 mOhm), all five temperature tables identical; Qmax 5080 mAh; OCV 4.333 V at 0 % DOD .. 3.556 V at 100 % DOD; R about 105 mOhm | device-snapshot/live.dts:1141, 8546-8640 |
| MH2 | OBS | Stock limits: charger cv 4.35 V (0x426030), SHUTDOWN_GAUGE0_VOLTAGE 3.40 V, PMIC_MIN_VOL 3.35 V, R_FG 5 mOhm, CAR_TUNE 100 | live.dts bat_gm30, charger node |
| MH3 | OBS | Stock sysfs power_supply: ac, battery, charger, usb (mt_charger); charge_full 5000000 | device-snapshot/power_supply.txt, FINDINGS B1 |
| MH4 | OBS | Mainline image 18: MT6359 AUXADC (mt6359-auxadc, built in) is bound; BATADC = iio in_resistance0 "bat_adc", mV = raw * 6300 / 32768 (driver "scale" is full-scale mV, not per LSB). No power_supply for the battery; MT6360 adc/chg/led/tcpc cells log "Failed to locate of_node" (no DT child) and stay unbound | FINDINGS M15, captures/run18/klog.txt |
| MH5 | OBS | MT6360 status registers readable through the MFD regmap: CHG_STAT 0x34a bits 7:6 (0 ready, 1 charging, 2 done, 3 fault), FOD_STAT 0x3e7 bit 4 CHRDET_EXT (VBUS present). Mainline mt6360_charger probe WRITES vinovp, disables BC1.2 (USBCHGEN), switches IINLMTSEL to AICR, disables ILIM, sets OTG OC -> not "harmless" | drivers/power/supply/mt6360_charger.c:157-220, 743-776 |
| MH6 | OBS | Under mainline the MT6360 charges at its hardware defaults: AICR 500 mA, ICHG 500 mA, CV 4.35 V (no Linux charger driver) | FINDINGS M15 |
| MH7 | DER | Stock gauge vs voltage while charging: "vbat:4101 soc:63" (stock gauge, charging) -> OCV table gives 85 % at 4.10 V: the charging IR rise was about 0.2 V at stock charge current. At the mainline 500 mA it should be about 0.05-0.1 V | dmesg battery_thread lines, MH1 |
| MH8 | OBS | Stock vibrator: "regulator-vibrator", vib-supply = MT6359 VIBR, probe "vibr_conf = 15, 15000, 2300000-3200000"; Android LED-class /sys/class/leds/vibrator; RP3Settings strength writes .../leds/vibrator/volt 1200 / 1800 / 2800 / 3300 mV | live.dts:10315-10322, dmesg.txt:3851-3857, decompiled VibrateStrengthTrigger.java:53 |
| MH9 | OBS | MT6359 VIBR selectable voltages: 1.2 1.3 1.5 1.8 2.0 2.7 2.8 3.0 3.3 V | drivers/regulator/mt6359-regulator.c:187 |
| MH10 | OBS | Stock LEDs: MT6360 "rgbled" node (4 sinks, triggers cc_mode x3 + none) but CONFIG_MT6360_PMU_RGBLED is not set; /sys/class/leds = lcd-backlight + vibrator only; odm led@0..5 are MTK placeholders (led_mode 0) | live.dts:1624-1628, 5660-5760; stock config; backlight_leds.txt |
| MH11 | OBS | RP3Settings has a "Charging LED indicator" brightness setting (charging_led_brightness, 0 / 0.1 / 0.25 / 0.5 / 1.0); the consumer is not in the decompiled apps (no sysfs path found). Same app also has "Ambient/side/joystick LED" strings for other Retroid models | decompiled RP3Settings strings.xml:49, rp3launcher CommonSettings.java:11-15 |
| MH12 | UNK | Whether the RP4 Pro has a charge/notification LED, and on which MT6360 sink (or on the gamepad MCU). Confirm: section 6 L1-L3 | MH10, MH11 |
| MH13 | OBS | leds-mt6360: registering ISINK1 sets RGBEN CHRINDSEL (bit 3), i.e. takes ISINK1 away from the charger's hardware charge indication; ISINK2/3 do not touch it. Disabled DT children are skipped (available-children iteration) | drivers/leds/flash/leds-mt6360.c:528-545, 785-860 |
| MH14 | OBS | Jack: ACCDET binds ("accdet caps=125" = 0x7d), card creates input "rp4pro Headset Jack"; jack pins: "Headphones" on / "Speakers" off on plug (machine driver). Stock ACCDET log: e_det_m=0x4, mdet_en=0, e_e_res=0 | captures/run17-18 klog, mt6893-rp4pro.c:54-66, dmesg.txt:1681-1698 |
| MH15 | DER | rp4-audio-defaults sets 'Speakers Switch' on unconditionally: with a headset already plugged at boot, both speakers and headphones play until the next plug event. rp4-jack (tools/misc20) re-asserts the pin switches from 'Headphones Jack' at start | tools/rootfs-overlay/usr/local/sbin/rp4-audio-defaults, MH14 |
| MH16 | INF | The jack also creates a "Speakers Jack" kcontrol (one kctl per jack pin, invert not reflected); harmless for UCM (JackControl names "Headphones Jack") but PulseAudio may list it | sound/core/jack.c, snd_soc_card_jack_new_pins |

## 2. Battery: what was done

Options weighed: (a) port the MT6359 gauge (coulomb counter; large, closed userspace algorithm on
stock) - no; (b) MT6360 charger + ADC cells - probe writes charger registers (MH5); (c) generic
adc-battery - no capacity; (d) chopin_adc_battery - hard-wired MT6360 vbat + its own curve. Chosen:
a small RP4 driver, voltage-based, stock OCV table from DT, charger status read only.

- drivers/power/supply/rp4pro_battery.c, CONFIG_BATTERY_RP4PRO_ADC=m, compatible
  "retroid,rp4pro-adc-battery" (kernel/misc20/0001).
- Supplies: `battery` (status, present, technology, scope, capacity, capacity_level, voltage_now,
  voltage_avg, charge_full_design 5000000, voltage_min/max_design 3.40/4.35 V) and `rp4pro-usb`
  (online = MT6360 CHRDET_EXT).
- Capacity: BATADC every 10 s (`poll_ms`), average of the last 6; OCV = average - charge offset
  (charging) or + discharge offset (discharging); `power_supply_batinfo_ocv2cap()` on the stock
  table (21 points, every 5 %). Filter: at most 1 % per poll; only down while discharging, only
  up while charging; FULL walks up to 100; on a status change the average restarts.
- Offsets: DT 100 mV charging / 50 mV discharging (first guesses, MH7); module parameters
  `charge_offset_uv`, `discharge_offset_uv` (-1 = DT) override at run time for calibration.
- Power-supply LED triggers come for free: battery-charging, battery-full,
  battery-charging-or-full, battery-charging-blink-full-solid, rp4pro-usb-online.
- Not done: current (MT6359 IMP/FGADC needs gauge setup; the auxadc IBAT read is undocumented in
  units), temperature (BAT_TEMP needs the NTC table), charger current limits (MH6: charging stays
  at 500 mA; raising AICR/ICHG is a separate charger task: i2cset 0x13/0x17 held in M15).
- Userspace: upower reads `battery`; low-battery action = upower/systemd policy (none set).

## 3. Headphone jack: status and switching plan

Kernel side was already complete (audio stage 1): ACCDET binding fix, card jack with pins,
buttons (KEY_PLAYPAUSE / VOLUMEDOWN / VOLUMEUP / VOICECOMMAND by ACCDET 3-key thresholds 80/220/400).
misc20 adds only `mediatek,eint-detect-mode = <4>` (stock value, = driver default) so the
stock EINT mode is pinned (kernel/misc20/0002).

Switching: the DAPM jack pins do it in the kernel for every ALSA client (RetroArch uses ALSA
directly): plug -> HP on, amps off; unplug -> amps on. Userspace pieces (tools/misc20/overlay,
to be merged into tools/rootfs-overlay for the next rootfs):
- usr/local/sbin/rp4-jack + etc/systemd/system/rp4-jack.service (python3-evdev, amixer): keeps
  separate (Headset Volume, ADDA_DL_GAIN) for speaker and headphones in /var/lib/rp4pro/volume-*;
  first-time headphone default 18/2828 (about 9 dB below the speaker rung 18/8000); re-asserts
  Speakers/Headphones Switch from 'Headphones Jack' at start (fixes MH15).
- usr/share/alsa/ucm2/conf.d/rp4pro/rp4pro.conf + Retroid/rp4pro/HiFi.conf: HiFi verb, devices
  Speaker / Headphones (JackControl "Headphones Jack"), only needed with PipeWire/PulseAudio.
  Card driver id assumed "rp4pro" (check /proc/asound/cards).
- rp4-volkeys already handles the headset volume keys if the jack input exists when it starts
  (it scans devices once at start).
Recommended overlay edit (not made here, v10 is being built): rp4-audio-defaults should set
'Speakers Switch' from 'Headphones Jack' instead of always on.

## 4. Vibrator

`regulator-haptic` node: haptic-supply = MT6359 VIBR (`&mt_pmic_vibr_ldo_reg`), min 1.2 V, max
3.3 V (stock range MH8; 3.3 V is a VIBR step MH9, so full magnitude resolves). The driver takes
the LDO exclusively, off until an effect plays; input device "regulator-haptic" with FF_RUMBLE
(SDL / RetroArch rumble, fftest). CONFIG_INPUT_REGULATOR_HAPTIC=m (kernel/misc20/0003).
Caveat: if VIBR were already on at probe, the exclusive get counts that enable and the motor would
not stop after an effect (check V0 first).

## 5. LEDs

MT6360 `led-controller` (mainline leds-mt6360): ISINK2 = green:indicator, ISINK3 = blue:indicator
(software, off at probe, 6 mA cap); ISINK1 (red:charging, trigger battery-charging-or-full) is in
the DT but `status = "disabled"` so the hardware charge indication stays untouched (MH13) until
L1-L3 show what is wired (kernel/misc20/0004). Config: LEDS_MT6360=m + flash/multicolor classes +
pattern/transient triggers. If the LED turns out to be on ISINK1: set its status to okay (one DT
line) and the battery trigger reproduces the hardware behaviour. If it is driven by the gamepad
MCU instead: controller-re.md work, not this node.

## 6. Device test plan (image 18m; owner go-ahead needed for the flash)

Flash: fastboot boot_a boot-rp4pro-18m.img (fallback image 18 / 14). The new modules sit in the
initramfs module stage and are copied to the rootfs by netroot; in busybox nothing autoloads them,
in Debian udev autoloads all three by OF alias.

Safe abort, any test: `rmmod rp4pro_battery`, `rmmod regulator_haptic`, `rmmod leds_mt6360`
(none of them leaves a register changed: battery only reads; haptic disables VIBR on close;
LEDs: write 0 to brightness first). To keep Debian from autoloading one: in busybox BEFORE
`netroot`, `rm /lib/modules/$(uname -r)/kernel/<path>/<mod>.ko; depmod` (netroot copies this tree).
Worst cases and their stop: motor stuck on -> `rmmod regulator_haptic`; if it keeps running,
power off (`poweroff -f`, works since image 18; VIBR is off after a cold boot). LED stuck on ->
`rp4-led-probe.sh status`, write the saved RGBEN back with i2cset.

Battery (busybox first, then Debian):
- B0: `batt` (initramfs helper) -> note mV and CHG_STAT. `modprobe rp4pro_battery`; dmesg:
  "rp4pro-adc-battery battery-monitor: NNNN mV avg, estimate X%, ..., charger MT6360 (read only)".
  `cat /sys/class/power_supply/battery/uevent /sys/class/power_supply/rp4pro-usb/uevent`.
  Expect VOLTAGE_NOW within 10 mV of `batt`, STATUS Charging with USB in (CHG_STAT progress).
  Probe deferral loop ("MT6360 not registered yet") = DT phandle problem -> rmmod, report.
- B1: unplug USB (busybox console is on USB: do this in Debian over Wi-Fi/ssh, or watch the panel):
  status -> Discharging, rp4pro-usb online 0 within 10 s; replug -> Charging. `udevadm monitor -k
  -s power_supply` shows change events.
- B2: rest test: 10 min idle on battery, read voltage_avg; compare capacity with the table
  (misc-hw section 2). Then start a game: watch voltage_avg drop = discharge IR drop under load;
  set `echo <uV> > /sys/module/rp4pro_battery/parameters/discharge_offset_uv` so the estimate
  under load roughly matches the rest value.
- B3: plug in after rest: the voltage step at plug-in = charging IR rise -> charge_offset_uv.
- B4: soak log for calibration (Debian): `while :; do echo "$(date +%T) $(cat
  /sys/class/power_supply/battery/{status,capacity,voltage_avg})"; sleep 60; done >
  /root/batt.log` through a full discharge (stop above 3.45 V); expect a monotonic capacity that
  reaches ~0-5 % near 3.5-3.55 V average. Put the fitted offsets into the DT.

Headphone jack (Debian, card loaded):
- J0: `evtest` (or tools/evtest-acm.py) on "rp4pro Headset Jack"; plug a headphone: SW_HEADPHONE_INSERT 1
  (headset: also SW_MICROPHONE_INSERT 1); unplug -> 0. `amixer -c rp4pro cget name='Headphones
  Jack'` follows.
- J1: play audio, plug: speakers go silent, headphones play; unplug: speakers back. Check
  `amixer -c rp4pro cget name='Speakers Switch'` flips (DAPM pin).
- J2: boot with headphones plugged: after rp4-audio-defaults, Speakers Switch is on (MH15, current
  overlay); start `rp4-jack` by hand -> Speakers Switch off.
- J3: headset buttons: KEY_PLAYPAUSE / VOLUMEUP / VOLUMEDOWN in evtest (3-key headset); if the
  wrong key fires, the thresholds (80/220/400) need the CDD set (stock also has 121/192/600).
- J4: rp4-jack volume memory: set a volume with headphones, unplug, replug: restored.
Abort: `systemctl stop rp4-jack`; amixer 'Speakers Switch' on.

Vibrator:
- V0 (before loading): `grep -i vibr /sys/kernel/debug/regulator/regulator_summary` -> vibr
  disabled, use 0.
- V1: `modprobe regulator-haptic`; dmesg clean; `cat /proc/bus/input/devices` lists
  "regulator-haptic" with EV=200000 (EV_FF), FF bits for rumble.
- V2: `tools/misc20/rp4-rumble.py 300 0xc000` -> one 300 ms buzz; then magnitudes 0x2000 / 0xffff
  (1.5 / 3.3 V steps). Or `fftest /dev/input/eventN` (Debian package joystick) effect "Strong rumble".
- V3: RetroArch rumble in a game with rumble (N64 Rumble Pak in Mupen64Plus-Next) once
  udev gives the kiosk user access to the event node.
Abort: Ctrl-C (the script stops and erases the effect); `rmmod regulator_haptic`.

LEDs:
- L0 (before loading leds-mt6360): `tools/misc20/rp4-led-probe.sh status`; with USB in and
  CHG_STAT progress, look for a lit LED anywhere on the case (CHRINDSEL 0 = hardware charge light
  on ISINK1). Note RGBEN.
- L1: `rp4-led-probe.sh on 1 5`, then `on 2`, `on 3`, `on 4` (each 3-5 s, restored after): note
  which one lights and its color.
- L2: `modprobe leds-mt6360`; /sys/class/leds has green:indicator, blue:indicator;
  `echo 3 > /sys/class/leds/green:indicator/brightness`, `echo timer > .../trigger`;
  `echo battery-charging-or-full > .../trigger` with USB in.
- L3: if L0/L1 show the LED on ISINK1: next image enables led@0 (status okay); then test unplug /
  replug with the battery trigger.
Abort: `echo 0 > .../brightness`, `rmmod leds_mt6360` (ISINK1 untouched while led@0 is disabled).

## 7. Integration notes

- Image 19 / later: cherry-pick the four feature commits from rp4pro-misc20 (not the marker),
  build with rp4pro_misc.config appended, add `rp4pro_battery regulator-haptic leds-mt6360
  ledtrig-pattern ledtrig-transient` to the module WANT list.
- Rootfs: merge tools/misc20/overlay into tools/rootfs-overlay, enable rp4-jack.service, fix
  rp4-audio-defaults (MH15), optional upower + joystick (fftest) packages.
