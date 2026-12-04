# USB host mode (OTG) and DisplayPort alt mode over USB-C

2026-12-03, usb21 agent. Offline work only: no device access, nothing flashed, nothing pushed.
Kernel branch `rp4pro-usb21` (local, from `rp4pro-boot19` e676afe66), worktree
/Volumes/rp4build/wt-usb21. Build script kernel/rp4pro-boot/build19h.sh -> image 19h.
Tags: OBS = observed in a file/log, DER = derived, INF = inference, UNK = unknown.
"live.dts" = device-snapshot/live.dts (stock Android, running), "dmesg" = device-snapshot/dmesg.txt (stock),
"run19 klog" = research/captures/run19/klog.txt (mainline image 18/19 boot).

## 1. Answer first

- Host mode is a small job on top of what exists: the controller, xHCI, PHY, role switch, TCPM and the
  MT6360 TCPC driver are already in the tree and mostly built in. Missing were VBUS (the TCPC has no
  supply hook), the TCPC/charger DT nodes, and one PHY step the vendor does on a role change. Patches
  written, image 19h built (see 5/6), untested.
- One open risk remains for host mode: the M6891 chopin port (same SoC) got as far as VBUS on and
  device detect, then failed with "device not accepting address -22". The PHY-mode patch is the
  best-supported candidate; the test plan has run-time switches for the other candidates.
- DisplayPort alt mode is a much larger job (4.4): the DP TX driver exists in the tree only as unbuilt
  vendor code, the SuperSpeed mux and redriver are GPIO parts with no mainline driver and an unknown
  control sequence, and the display stack needs a second pipeline. Do it after host mode works, and
  after a stock test shows DP works on this unit at all (FINDINGS D15 is only INF).

## 2. Hardware (stock)

| Block | Stock | Source |
|---|---|---|
| Controller | SSUSB (MTU3 device + xHCI host), usb0@11201000 "mediatek,mtu3", dr_mode otg, usb-role-switch, mediatek,usb3-drd, maximum-speed high-speed, child xhci0@11200000 "mediatek,mtk-xhci" | OBS live.dts:7113-7147 |
| PHY | generic-tphy-v2 @11e40000: u2port0 (eye-vrt 6, eye-term 6, eye-disc 7, eye-rev6 1, and the same values as host-eye-*), u3port0 @11e40700 | OBS live.dts:7302-7333 |
| USB 3 | not used: extcon_usb "not_support_u3" (dmesg "platform does not support U3"), controller limited to high-speed | OBS live.dts:7714-7722; dmesg:5048 |
| Mainline xHCI | only a USB 2 root port: "hub 1-0:1.0: 1 port detected", "USB0 root hub has no ports" (no USB 3 port is reported) | OBS run19 klog:497-506 |
| Type-C port controller | MT6360 TCPC, i2c5 0x4e (usb_type_c@4e + type_c_port0 "RichtekTCPC"), alert GPIO25 (stock "mt6360_init_alert ... gpio = 54" = 29 + 25), PD rev 3.0 | OBS live.dts:1631-1636, 8144-8220; dmesg:4144-4251 |
| Stock port policy | role_def 5 (INF Try.SNK), rp_level 1 (1.5 A); source PDO 5 V 1.5 A; sink PDOs 9 V 2 A + one PPS APDO | OBS live.dts:8150-8151, 8180, 8188 |
| Role switch | mtk-extcon-usb with dev-conn = ssusb; no ID pin ("failed to get id gpio"); stock boots with "role_sw_set role 0" | OBS live.dts:7714-7722; dmesg:5046-5056 |
| VBUS for a sink partner | MT6360 charger boost: mt6360_chg otg_vbus "usb-otg-vbus" 4.425-5.825 V, 0.5-3 A; en_otg_wdt = 1 (the vendor kicks a charger watchdog in OTG mode: strings mt6360_enable_otg_wdt, mt6360_kick_wdt) | OBS live.dts:1553-1590; Image167.strings |
| BC1.2 | MT6360 charger drives the SoC PHY BC1.1 switch (stock "mt6360_set_usbsw_state: state = 1" then "u2_phy_instance_set_mode_ext submode(2)") | OBS dmesg:3456-3460 |
| SS lane switch | "fusb304" 2:1 switch, GPIO only: sel GPIO111 (sel_high/sel_low), enable GPIO110 (sw_enable/sw_disable) | OBS live.dts:10246-10254 (pinctrl 0x224-0x227); mainline-gap.md 1.11 |
| Redriver | "ptn36241g", GPIO only: C1 = GPIO113, C2 = GPIO112 (init/low/highz/high states) | OBS live.dts:1200-1209; usb_c_pinctrl live.dts:5706-5735 |
| DP power pins | usb_dp_pinctrl: dp_pwr_high drives GPIO113 high, dp_ext_pwr_high drives GPIO112 high; extcon dp-en-gpios = GPIO112 | OBS live.dts:5646-5658 (states 0x200/0x201), 7717 |
| i2c6 0x50 | usb_dp@50 + dp_switch@50; the vendor usb_dp probe gets an address NAK at boot and fails (-1) | OBS live.dts:7256-7266; dmesg:5061-5088 |
| DP TX | dp_tx@14800000 "mediatek,mt6885-dp_tx" (irq 0x1ae), dp_intf@14125000 (TVDPLL clocks); vendor DPTX probes and binds into mediatek-drm (comp_id 64) | OBS live.dts:3328-3335, 8240-8249; dmesg:1554, 1602-1608, 4337 |
| DP mode | type_c_port0/displayport: dfp_d, pin assignments C, D, E, DP 1.3 signalling | OBS live.dts:8161-8175 |
| Vendor DP glue | "[USB_DP] TCP_NOTIFY_AMA_DP_STATE signal/pin/polarity", "TCP_NOTIFY_AMA_DP_HPD_STATE", "pin_assignment not support" (vendor TCPC notifier -> usb_dp -> DPTX) | OBS Image167.strings |

DER: the USB 2 D+/D- pair goes straight from the SoC PHY to the connector (no switch in its path is
described). The fusb304 / ptn36241g only carry the SuperSpeed pairs, which on this board are used for DP
only (USB 3 is off). So host mode needs no mux work; DP does.

## 3. Mainline state (tree rp4pro-boot19)

| Piece | State | Source |
|---|---|---|
| mtu3 dual-role + xhci-mtk | built in (USB_MTU3_DUAL_ROLE=y, USB_XHCI_MTK=y); xHCI probes at boot as the mtu3 child, then the role goes to device | OBS obj-19/.config; run19 klog:464-506 |
| DT controller node | mt6893.dtsi usb@11201000: otg, usb-role-switch, role-switch-default-mode peripheral, high-speed, no vbus-supply (chopin comment: a vbus-supply on the flaky charger made mtu3 defer forever) | OBS mt6893.dtsi:6208-6262 |
| PHY | tphy u2port, chopin "mediatek,force-session-valid" (forces VBUSVALID/AVALID/SESSEND, VUSB09 on) | OBS phy-mtk-tphy.c:120-147, 906-919 |
| PHY host mode | tphy implements set_mode (DTM1 FORCE_IDDIG/RG_IDDIG), but mtu3 never calls phy_set_mode | OBS phy-mtk-tphy.c:971-990; no phy_set_mode in drivers/usb/mtu3 |
| Role switch link | tcpm.c has chopin's lazy role-switch lookup (TCPC probes before mtu3) | OBS tcpm.c:1314-1337, 8941-8943 |
| TCPC driver | tcpci_mt6360 with chopin fixes (POWER_CTRL 0x70, LK4CONN alert, alert unmask); no set_vbus, so tcpci only sends TCPC VBUS commands, which do not switch the MT6360 boost | OBS tcpci_mt6360.c:129-151, 197-222; tcpci.c:527-570 |
| TCPC/charger in our DT | absent; MFD logs "mt6360-chg/-tcpc: Failed to locate of_node"; TYPEC_MT6360 and CHARGER_MT6360 off | OBS run19 klog:461-464; obj-19/.config |
| Charger driver | mt6360_charger registers usb-otg-vbus; its probe writes VINOVP, BC1.2 off, IINLMTSEL=AICR, ILIM off, OTG OC 3 A; no charger/OTG watchdog handling | OBS mt6360_charger.c:743-776, 790-799; misc-hw.md MH5 |
| chopin result | VBUS 5043 mV on a manual role switch (when it had vbus-supply), then "device not accepting address N, error -22" / "descriptor read/8, error -110", same error even at t=4.25 s before any role work; candidates listed: missing phy_set_mode, OTG boost current limit, eye/drive tuning | EXT M6891-docs chopin/linux/12-usb.md, archive/OTG.md |
| DP alt mode | TYPEC_DP_ALTMODE=m exists; no mux/switch driver for GPIO parts (gpio-sbu-mux is SBU only); DP TX: mediatek_v2 has mtk_dp.c, mtk_dp_hal.c, mtk_dp_intf.c but its Makefile builds none of them; dp_intf/dp_tx disabled in our DT | OBS obj-19/.config:8099; mediatek_v2/Makefile; rp4pro-disabled.dtsi:51-52 |

## 4. Plan

### 4.1 Wiring (done in rp4pro-usb21)

```
MT6360 TCPC (CC, PD) --TCPM--> usb_role_switch(mtu3 11201000) --> host: xHCI owns port0
       |                                                         device: mtu3 gadget (ACM+ECM)
       +-- set_vbus --> usb-otg-vbus (MT6360 charger boost) --> VBUS 5 V to the partner
```

- PC/Mac attached (Rp): TCPM sink + data role device -> no change for the gadget.
- OTG adapter or C device attached (Rd): TCPM source -> VBUS on -> role host.
- Nothing attached: role none -> mtu3 maps it to the default role (peripheral), so the resting state is
  the gadget, as today.
- Try.SNK: a dual-role partner (Mac USB-C) leaves this port as sink/device.
- No PD data-swap or dual-role flags in the PDOs (chopin's working values); 5 V only.

### 4.2 Patch series (rp4pro-usb21, on rp4pro-boot19)

| # | Commit | What |
|---|---|---|
| 1 | 86bd24cfa usb: mtu3: rp4pro: put the port0 PHY in host mode on the host role | phy_set_mode(HOST) on entering host, (DEVICE) on leaving it; the boot-time host->device switch does not touch the PHY; `mtu3.phy_host_mode` (0644) turns it off at run time; "set role" logged at info |
| 2 | 9f8ccb7d0 usb: typec: tcpci_mt6360: source VBUS from an optional vbus supply | set_vbus hook on a "vbus" supply (tcpci_mt6370 pattern), own enable tracking, defers until the charger registers the regulator |
| 3 | 32df85c22 arm64: dts: mt6893: rp4pro: USB-C port control | new mt6893-retroid-rp4pro-usbc.dtsi: mt6360 charger + otg_vbus, tcpc (GPIO25, vbus-supply, usb-role-switch), usb-c-connector |
| 4 | d24bd3498 arm64: configs: rp4pro: USB-C port control fragment | rp4pro_usb.config: TYPEC_MT6360=m, CHARGER_MT6360=m |
| 5 | dcf846116 ...: no modalias during bring-up | drops MODULE_DEVICE_TABLE in both drivers so Debian's udev does not autoload them; revert once verified |
| 6 | 8898673f7 marker firstboot19h | cmdline marker |

Copies: kernel/usb21/0001-0006 (git format-patch); build script kernel/rp4pro-boot/build19h.sh.

### 4.3 After host mode works

1. Revert patch 5 (autoload), or keep manual loading and add the two modules to rp4-modules.
2. Charger: decide whether mt6360_charger stays loaded all the time (it would also give a proper
   power_supply); coordinate with misc20 (rp4pro-adc-battery reads MT6360 CHG_STAT read-only).
3. If patch 1 is proven needed, drop the switch and the info message. If it is proven not needed, drop it.
4. PHY tuning: stock host and device eye values are vrt 6 / term 6 / disc 7 / rev6 1; ours are chopin's
   4 / 4 / discth 7 / intr 0x1e. Only change after an A/B on the device (gadget must not regress).

### 4.4 DisplayPort alt mode (later, larger)

Test target: the owner's portable USB-C monitor ("PM1562", 1080x1920, two USB-C ports, no brick; one
port takes power from a charger or the Mac). The RP4 Pro connects to it directly by USB-C; the monitor
is powered from its other port, so the RP4 Pro must not have to feed it.
Prerequisite: owner checks on stock Android that the PM1562 shows video from the RP4 Pro (D15 is INF),
and notes which roles stock ends up in (Settings / charging indicator: does the RP4 Pro charge from it).

Role consequence (DER): a monitor with power on its other port is a PD source, so with Try.SNK the RP4 Pro
attaches as sink, and a sink starts as UFP (data role device). DP alt mode needs the RP4 Pro to be DFP
(it sends Discover Identity / SVIDs / Modes and Enter Mode). So the DP path needs a data-role swap to
host while staying power sink: either the monitor asks for it (TCPM accepts DR_Swap, data-role dual),
or the RP4 Pro asks (`echo host > /sys/class/typec/port0/data_role` once a PD contract exists). Item 3
below must also advertise PDO_FIXED_DATA_SWAP for this; that flag is left out of the host-mode image on
purpose (Mac gadget safety, 4.1), so the DP image changes the connector node and needs the T2 Mac check
again. If the monitor is unpowered it is a sink: the RP4 Pro becomes source/DFP and powers the panel from
its battery. The owner ran the PM1562 bus-powered from a Pixel 8a, so it can run that way (draw UNK).
First DP test: power the PM1562 from its second USB-C port (charger or Mac), never from the RP4 Pro.
RP4 Pro VBUS source limits before ever letting it power the monitor:
- OBS stock: usb-otg-vbus regulator 0.5-3.0 A (regulator-min/max-microamp 0x7a120/0x2dc6c0,
  live.dts:1582-1590); stock advertises 1.5 A (source PDO 5 V 1.5 A, rp_level 1, live.dts:8150, 8180).
- OBS mainline: mt6360_charger probe sets the OTG over-current limit to 3 A (mt6360_charger.c:770-774);
  this series advertises 5 V 1 A (default Rp), so a well-behaved sink takes at most about 0.9-1 A.
- UNK: the PM1562 draw at full brightness; measure it with a USB-C meter on the Mac/charger port
  before a bus-powered test, and keep that test at the advertised 1 A until the draw is known.

Then, in order:
1. Reverse the stock mux sequence from the vendor kernel (Image167: fusb304, ptn36241g, usb_c_pinctrl,
   usb_dp_pinctrl, usb_dp drivers): which GPIO111/110/113/112 levels for USB-only vs DP 4-lane vs DP
   2-lane + USB, per orientation, and when dp_pwr/dp_ext_pwr go high. The pinctrl names alone do not say it.
2. A small typec switch + mux driver for these GPIOs (orientation -> GPIO111 sel, mode -> enable and
   redriver C1/C2), registered as the connector's orientation-switch and mode-switch.
3. TCPM DP alt mode: connector `altmodes { displayport { svid = /bits/ 16 <0xff01>; vdo = <...>; }; }`,
   load typec_displayport; pin assignments C/D/E as stock. PD must work against a real dock.
4. DP TX: build the in-tree vendor mediatek_v2 mtk_dp.c / mtk_dp_hal.c / mtk_dp_intf.c (not in the
   Makefile today), enable dp_intf + dp_tx, TVDPLL clocks, the second display path
   (mtk_drm_drv.c already lists DDP_COMPONENT_DP_INTF0 in its ext paths, mtk_drm_drv.c:1749/1821/1898).
5. HPD and lane glue: the vendor DPTX takes HPD through mtk_dp_SWInterruptSet(HPD_CONNECT/DISCONNECT/IRQ)
   and orientation through mtk_dp_aux_swap_enable() (both exported, mtk_dp.c:3707-3766). Call them
   from the mux driver's DP state/HPD callbacks (Status Update / Attention VDOs), or port the DPTX to
   drm_connector_oob_hotplug_event. AUX goes over SBU; no SBU switch is described in stock (INF: the
   DPTX aux swap handles flip).
6. Userspace: sway output config for a second output.
UNK: what i2c6 0x50 is (NAK at boot on stock); the odin_fpga/hdmi_hpd nodes look like a sibling design.

## 5. Build (image 19h)

OBS 2026-12-03: build PASSED, rel 7.3.4-rp4pro-g8898673f76e4, boot-rp4pro-19h.img sha256 d5d2b176...
(d5d2b1760f3b7c60dd3470ce504a6ab2b200601c3826c98fed300353970e4cf4), initramfs-19h.cpio 14893568 bytes; no
new compiler or dtc warnings in the touched files. Not flashed. Inputs: wt-usb21 @ 8898673f7, own obj dir
/Volumes/rp4build/out-rp4pro/obj-19h, initramfs-19h.cpio (19's init.v5 / usbnet.v17 /
rp4-pstore-check copies, 19's module + firmware set + tcpci_mt6360 + mt6360_charger, both checked
alias-free), image boot-rp4pro-19h.img via pack16.sh. Checks in build19h.sh: marker, config symbols,
and the tcpc node present in both the board dtb and the embedded dtb.

## 6. Test plan (image 19h; owner go needed to flash)

### 6.1 Host mode (image 19h)

Pair with rootfs v10 (as 19). Everything new is off until loaded by hand; a reboot undoes all of it.
Keep the Mac on the usual cable for steps T0-T2.

T0 gadget unchanged (busybox stage, Mac attached)
- Console comes up as on 19; `cat /proc/cmdline` has rp4pro=firstboot19h.
- `dmesg | grep -E 'set role|xHCI|hub 1-0'` -> "set role : device (phy_host_mode 1)", 1 USB 2 port.
- `usbnet ecmlog` works as on 19. Then netroot to Debian as usual; bring Wi-Fi up and confirm SSH over
  Wi-Fi works (needed in T3, when the Mac is unplugged).

T1 charger module (Debian, Mac attached, ACM + Wi-Fi SSH open)
- `modprobe mt6360_charger; dmesg | tail`; expect no errors; a regulator "usb-otg-vbus" appears
  (`cat /sys/kernel/debug/regulator/regulator_summary | grep -i otg`), state disabled.
- `grep . /sys/class/power_supply/mt6360-chg*/{online,status,input_current_limit,constant_charge_current}`.
  Write down input_current_limit; if it fell (IINLMTSEL now AICR), set it back with
  `echo 1500000 > .../input_current_limit`.
- Console and ECM must still be alive.

T2 TCPC with the Mac attached (gadget regression check)
- `modprobe tcpci_mt6360`; within a few seconds:
  `cat /sys/class/typec/port0/{data_role,power_role}` -> `host [device]`, `source [sink]`;
  `cat /sys/class/usb_role/*/role` -> device; tcpm log: `cat /sys/kernel/debug/usb/tcpm-*/log`.
- ACM/ECM: a short drop is possible (the TCPC driver soft-resets the chip); it must come back by itself.
  Pass = console and ECM alive 2 min after the load. Fail -> note it, reboot (modules do not autoload).
- Replug the Mac cable once: must come back as device/sink.

T3 host mode (Debian over Wi-Fi SSH; Mac unplugged)
- `dmesg -w` in one SSH session. Unplug the Mac. Plug a USB-C OTG adapter (C plug, A socket) with a
  flash drive or keyboard, or a USB-C flash drive.
- Expect: tcpm log "SRC_ATTACHED", dmesg "VBUS source on", "set role : host (phy_host_mode 1)",
  then "usb 1-1: new high-speed USB device" (or full/low speed for a keyboard) and a /dev/sd* or input
  device. `lsusb -t`.
- Record: the device LED (VBUS present), every dmesg line from attach to 30 s later.
- Leave it attached 2 min: check VBUS stays (no re-enumeration loop). If it re-enumerates every N s,
  read the MT6360 charger watchdog: `i2cget -f -y 0 0x34 0x1d` (CHG_CTRL13, bit 7 = WDT enable) and
  report the value (the vendor kicks this watchdog in OTG mode; mainline does not).

T3b if T3 fails with "device not accepting address" / "descriptor read/8 -110"
- A/B patch 1: `echo 0 > /sys/module/mtu3/parameters/phy_host_mode`, replug, compare; back to 1.
- PHY DTM1 state while in host: `busybox devmem 0x11e4036c 32` (bit 9 FORCE_IDDIG, bit 1 RG_IDDIG:
  host = bit 9 set, bit 1 clear; bits 13/12/10 are chopin's forced session signals).
- Eye tuning at run time (tphy debugfs): `ls /sys/kernel/debug/phy/`, then in the u2 port dir
  `cat vrt term discth`; try the stock values `echo 6 > vrt; echo 6 > term`, replug, compare.
- Try a powered USB hub between adapter and device (isolates boost current).
- Report the tcpm log and `cat /sys/kernel/debug/usb/xhci/*/ports/port01/portsc` if present.

T4 back to device (dual-role)
- Unplug the OTG device: expect "VBUS source off", role none -> "set role : device".
- Plug the Mac back: ACM + ECM enumerate again without a reboot. Pass = console usable.

T5 rollback: `reboot` (or fastboot back to 19/18). Nothing persists.

T6 port not stuck (run after T3/T4, and after every DP test)
- Access is Wi-Fi SSH only while anything but the Mac is on the port.
- After unplugging the OTG device or the monitor: `ls /sys/class/typec/` (no port0-partner),
  `cat /sys/class/typec/port0/{data_role,power_role}` and `cat /sys/class/usb_role/*/role` -> device;
  tcpm log ends in an unattached state; `cat /sys/kernel/debug/regulator/regulator_summary | grep -i otg`
  -> usb-otg-vbus disabled (no boost left on).
- Then plug the Mac: ACM + ECM must enumerate. If not, in this order, over SSH:
  1. `echo device > /sys/class/usb_role/11201000.usb-role-switch/role` (userspace control is allowed);
  2. `rmmod tcpci_mt6360` (gives the port back to the boot default) and replug the Mac;
  3. `reboot` (nothing autoloads, so the next boot is image-19 behavior).
  Record which step was needed; any step beyond 0 is a bug to fix before the modules autoload.

### 6.2 DP test outline (for the later DP image, not 19h)

Setup: RP4 Pro on Wi-Fi with SSH open first (gadget console is unavailable while the monitor is on the
port); PM1562 powered from the Mac or a charger on its other port; RP4 Pro to the PM1562's data port.
- D1 attach: tcpm log shows sink attach + PD contract; note whether the monitor requests DR_Swap.
  If the RP4 Pro stays device: `echo host > /sys/class/typec/port0/data_role`.
- D2 discovery: `ls /sys/class/typec/port0-partner/` shows a DP altmode (svid ff01);
  `cat .../port0-partner.0/displayport/{configuration,pin_assignment}`; mode entered (tcpm log).
- D3 mux/HPD: mux driver log (orientation, pin assignment C or D), HPD from Attention, DPTX link
  training lines; `cat /sys/class/drm/*/status` for the DP connector; swaymsg -t get_outputs.
- D4 flip the cable and repeat D1-D3 (orientation path).
- D5 unplug: DP connector disconnected, mux back to USB/idle, role device, then T6 with the Mac.

## 7. Risks

- Gadget loss once TCPM owns the role (T2): a Mac that asks for a data-role swap, a TCPC soft-reset
  dropping Rd for a moment, or a TCPM state bug. Mitigations: modules load by hand only (patch 5),
  Try.SNK, no data-swap flags, role none -> peripheral, reboot restores 19 behavior. Busybox stage
  never loads them.
- Charger probe writes (MH5): IINLMTSEL=AICR could lower the input current limit to the AICR value;
  BC1.2 detection off; VINOVP 6.5 V (only 5 V is ever requested, so a 9 V source would only appear
  with a PD contract we do not request). Check in T1.
- OTG watchdog: stock enables a charger watchdog in OTG mode and kicks it; if the hardware runs it
  without the kick, VBUS drops periodically (would look like chopin's "blinking" device). T3 checks.
- Root cause of chopin's enumeration failure is not proven; patch 1 is a candidate with an A/B switch,
  not a confirmed fix. Eye tuning differs from stock (4.3 item 4).
- DP needs a data-role swap (RP4 Pro power sink + DFP) with the self-powered PM1562 (4.4); enabling
  data-swap for that reopens the Mac gadget risk above, so the DP image repeats T2 and T6.
- Battery drain in host mode (boost, OTG OC set to 3 A by the charger probe). Source PDO is 5 V 1 A
  (default Rp); stock advertised 1.5 A.
- s2idle with TCPM loaded is untested (the TCPC irq is a wake source).
- misc20 also edits the MT6360 node (LED cell) in mt6893-retroid-rp4pro.dts; this series adds its nodes
  through a separate dtsi via &mt6360, so a merge only meets at the include lines.
