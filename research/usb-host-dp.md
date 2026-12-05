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

## 8. Image 23u3: the host flap, the lost gadget, test steps (2026-12-04, build agent)

Offline work (no device access). Tree wt-boot23u, branch rp4pro-boot23u3 = rp4pro-boot23u2 + 3 commits (local only).
Captures: research/captures/run23u2/ (04, 06-10). Tags as in the header. tcpci.c / tcpm.c line numbers are the tree's.

### 8.1 Cause of the 480 ms flap (FINDINGS U4/U5)

- DER tcpci.c:833 tcpci_parse_config() always sets controls_vbus. So tcpci_init() writes POWER_STATUS_MASK =
  VBUS_PRES (tcpci.c:685-689: the 0x14 = 0x04 seen) and puts TCPC_ALERT_POWER_STATUS in its mask (tcpci.c:699-703),
  but it only stores that mask in the private tcpci->alert_mask (tcpci.c:713). Only the generic I2C tcpci_probe()
  writes ALERT_MASK (tcpci.c:973). struct tcpci is opaque to glue drivers (include/linux/usb/tcpci.h:176).
- DER mt6360_tcpc_init() masks every alert (tcpci_mt6360.c:79). The chopin block in the probe unmasks them after
  request_irq with a hand copy of tcpci_init()'s list, without the conditional power-status bit: 0x40|0x20|0x10|0x08|
  0x04|0x01 = 0x007d (23u2 tcpci_mt6360.c:260-265). Hence ALERT_MASK 0x007d next to POWER_STATUS_MASK 0x04.
- EXT upstream master (fetched 2026-12-04): tcpci_mt6360.c has no unmask at all and no set_vbus; tcpci_init() only
  stores alert_mask. So the unmask and its missing bit are chopin's, the VBUS supply is ours (patch 0002).
- DER tcpci_irq() handles every bit set in ALERT, masked or not, and loops on tcpci->alert_mask (tcpci.c:725-750,
  808-811). A VBUS event therefore reaches TCPM only together with some other alert. Next to a PD source (Mac) CC
  and RX alerts keep coming, so the sink role worked (U3). As the source of a non-PD device nothing interrupts after
  the boost is on: no tcpm_vbus_change(), SRC_ATTACHED never moves to SRC_STARTUP (tcpm.c:6842) and falls back
  after PD_T_PS_SOURCE_ON (tcpm.c:5519-5522). OBS: on 480.6 ms, off 302 ms, 11 cycles (06-t3-dmesg.txt).
- DER/INF the final "SRC_ATTACH_WAIT with VBUS on": SRC_ATTACH_WAIT needs vbus_vsafe0v (tcpm.c:5458). TCPM sampled
  POWER_STATUS when a CC alert happened to carry the pending VBUS bit, in the 11th cycle just after the boost went
  off and before VBUS decayed ("VBUS on", vsafe0v false). The falling edge then stayed pending behind the mask:
  OBS ALERT 0x02 pending, POWER_STATUS 0x08 (no VBUS), ROLE_CTRL 0x45 (toggling started from SRC_UNATTACHED). So a
  stale status plus the missing alert, not a slow decay. The timing of that sample is INF (no TCPM log of the flap
  was saved: 05-tcpm-log.txt is empty).
- Other glue drivers: tcpci_rt1711h writes its own mask with POWER_STATUS after request_irq (tcpci_rt1711h.c:303-306,
  356) and switches a "vbus" regulator in set_vbus like ours; tcpci_mt6370 never touches ALERT_MASK (reset default =
  all alerts on) and sets auto_discharge_disconnect; tcpci_maxim writes a full mask incl. POWER_STATUS,
  EXTENDED_STATUS and VBUS_DISCNCT and sets vbus_vsafe0v (tcpci_maxim_core.c:84-103, 520-521).
- Stock: OBS the vendor driver has mt6360_init_alert_mask and logs "ps_change=2/1/0" (dmesg.txt:5467, 10373-10380):
  VBUS valid and invalid come from the power-status alert, vSafe0V from a vendor interrupt ("Vend INT1:0x22", "Mask
  INT1:0x0B", mt6360_vsafe0v_irq_handler). Strings: mt6360_enable_discharge, mt6360_vsafe0v_irq_handler
  (Image167.strings). The mainline driver has no vSafe0V source for this chip (no vbus_vsafe0v), so TCPM takes
  "VBUS not present" for vSafe0V (tcpm.c:7116-7118).

Fix (ada800523): tcpci_mt6360.c MT6360_ALERT_MASK = the old list + TCPC_ALERT_POWER_STATUS = 0x007f, written where
the old mask was; one log line at probe "alert mask 0x007f (power status on)". Module only.

### 8.2 Cause of the lost gadget after a host session (run23u2/10-back-to-mac.txt)

- OBS after reader unplug: "set role : device", TCPM later SNK_READY with the Mac, role device, gadget still bound,
  UDC state "not attached". The whole log has one "gadget (high-speed) pullup D-" (first switch to host, 369.42 s)
  and no "pullup D+" after any switch back.
- DER mtu3_stop() (host switch, mtu3_dr.c:189) soft-disconnects through mtu3_dev_on_off(mtu, 0); mtu3_start()
  (device switch, mtu3_dr.c:207) reconnects only if mtu->softconnect is still set (mtu3_core.c:377). The chopin
  suspend change made mtu3_dev_on_off() write the flag (mtu3_core.c:356), so the host switch cleared the gadget's
  request and the way back had no pullup. The UDC core already counts the gadget connected (udc/core.c:717), so nothing
  retries. Not our PHY patch, not TCPM: any host -> device switch does it, also on 19h/22u/23u.
- Fix (5caea0de0): mtu3_stop() sets softconnect again after the soft disconnect (mainline meaning: while inactive
  the flag is the request for mtu3_start()). Probe and mtu3_gadget_stop() reach mtu3_stop() with the flag 0; the
  suspend path is untouched (it does not run in the host role; ip_sleep_check also tests is_active). Built in.
- INF not provable offline: that the gadget enumerates with the PHY forced back to device mode by our patch 0001
  (DTM1 FORCE_IDDIG | RG_IDDIG, not the boot value). Quick check possible on 23u2 today, no flash: after a host
  session, with the Mac attached, `echo "" > /sys/kernel/config/usb_gadget/rp4/UDC; sleep 1; echo 11201000.usb >
  /sys/kernel/config/usb_gadget/rp4/UDC` (rebind = a fresh pullup). Expect "pullup D+" and the Mac enumerating.

### 8.3 Cycles on paper with 23u3 (DER from source unless marked)

- Source attach: Rd -> SRC_ATTACH_WAIT (needs vSafe0V) -> Try.SNK (SNK_TRY, SNK_TRY_WAIT, SRC_TRYWAIT,
  SRC_TRYWAIT_DEBOUNCE) -> SRC_ATTACHED: boost on, role host -> VBUS rises -> alert -> "VBUS on" -> SRC_STARTUP ->
  33 x Source_Capabilities at 150 ms (no GoodCRC from a plain device) -> SRC_READY about 5.1 s later. OBS from "VBUS
  source on" onward with the hand-set mask (08-mask-experiment.txt). UNK: 23u2's off -> on gap was 302 ms, shorter
  than this Try.SNK path (about 500 ms); the saved captures cannot settle which states ran.
- Source detach: CC open -> SNK_UNATTACHED at once (no auto-discharge wait: the driver does not set
  auto_discharge_disconnect) -> boost off, role none -> mtu3 device + pullup D+ -> toggling. VBUS falls -> alert ->
  "VBUS off" + "VBUS VSAFE0V". If a device is replugged before that, SRC_ATTACH_WAIT waits and then goes on by
  itself (tcpm.c:7021-7025). UNK: how fast VBUS falls on an empty port (POWER_CONTROL 0x70 has the TCPC
  auto-discharge bit set by chopin; whether the MT6360 acts on it is not known). The test records it.
- Sink (Mac, charger): VBUS detection is the TCPC's own POWER_STATUS, independent of the charger and the boost. The
  events that arrived by luck now arrive at once; states and timeouts are unchanged. INF: same result as 23u2 T2
  (PD contract, device role, console + ECM); real VBUS loss or a source hard reset is now followed promptly.
- Modules: tcpci_mt6360 without mt6360_charger does not bind: otg-vbus-supply names a regulator that is not
  registered yet, the lookup returns -EPROBE_DEFER (tcpci_mt6360.c:233-237). The port then stays unmanaged as on
  image 23 (hardware default, sink, gadget works); it binds by itself once the charger module loads. Unchanged from
  23u2. A TCPM-managed sink without the charger module needs a lazy supply lookup: not in this image.
  rmmod tcpci_mt6360 switches the boost off (tcpm_unregister_port -> tcpm_reset_port); rmmod mt6360_charger is
  refused while the TCPC holds the regulator (regulator core takes a module reference).
- Left as found (DER): after a TCPC self-reset (POWER_STATUS_MASK reads 0xff) tcpci_irq() calls tcpm_tcpc_reset(),
  tcpci_init() runs again, mt6360_tcpc_init() masks all alerts and nothing unmasks them (dead port until the module
  is reloaded). A clean fix needs tcpci.c to own the mask write. Also chopin's EN_LK4CONN_ALRT bit is overwritten by
  tcpci_set_polarity() (tcpci.c:308; OBS 0x19 = 0x00): harmless so far.

### 8.4 Autoload

Keep both modules manual in 23u3 (unchanged: no modalias, not in rp4-modules). Propose autoload in Debian only
(modules-load.d or the rp4-modules list; order does not matter, the TCPC defers) after 23u3 passes 8.5 on two boots,
and the modalias revert (patch 0005) only after an s2idle test with the TCPC loaded and after the self-reset mask
gap is closed. The busybox stage stays manual: it is the recovery path and must not depend on TCPM.

### 8.5 Device test, image 23u3 (netroot Debian, Wi-Fi ssh; owner go needed to flash)

Image boot-rp4pro-23u3.img 82ec942d..., modules tarball rp4pro-mods-7.3.4-rp4pro-g27f391f8a060.tar.gz (rootfs/v11
and out-rp4pro/mods). Nothing autoloads: a reboot undoes everything. Fallback 23u2 (cafe73bb) or 23.
Helpers (paste once; the TCPM log is consumed by reading, so always append it to a file):
```
L=$(ls -d /sys/kernel/debug/usb/tcpm-*)/log; T=/root/tcpm-23u3.log
snap() { echo "== $1 $(cut -d' ' -f1 /proc/uptime)" >> $T; cat $L >> $T; tail -n 25 $T; }
regs() { for r in 0x10 0x12; do printf '%s=%s ' $r $(i2cget -f -y 1 0x4e $r w); done
         for r in 0x14 0x1a 0x1c 0x1d 0x1e; do printf '%s=%s ' $r $(i2cget -f -y 1 0x4e $r); done; echo; }
st() { ls /sys/class/typec | tr '\n' ' '; cat /sys/class/typec/port0/power_role /sys/class/typec/port0/data_role \
       /sys/class/usb_role/*/role /sys/class/udc/*/state | tr '\n' ' '; echo
       grep -i otg /sys/kernel/debug/regulator/regulator_summary; }
```
T0 boot (Mac attached): `uname -r` = 7.3.4-rp4pro-g27f391f8a060; /proc/cmdline has rp4pro=firstboot23u3; mmcblk0,
  1-0034 and 1-004e present, /sys/kernel/debug/devices_deferred empty; console + ECM as on 23u2.
T1 `modprobe mt6360_charger`: usb-otg-vbus 5050mV, use count 0; charger online 1, input_current_limit 1500000.
T2 sink, Mac attached: `modprobe tcpci_mt6360; sleep 5; dmesg | grep -E 'alert mask|mt6360-tcpc'; snap T2; regs; st`
  PASS: "alert mask 0x007f (power status on)"; 0x12=0x007f, 0x14=0x04, 0x1e bit 2 set (0x0c or 0x0d), 0x10 & 0x7f
  = 0; power_role [sink], data_role [device], usb_role device, udc configured; log reaches SNK_READY; console and
  ECM alive 2 min later. `grep mt6360-tcpc /proc/interrupts` counts.
T2b Mac replug (no host role in between): unplug 5 s: `snap unplug; regs; st` -> log has "VBUS off" and "VBUS
  VSAFE0V", no port0-partner, 0x1e=0x08. Replug: "VBUS on", SNK_READY, udc configured, ACM + ECM back.
T3 host attach: `dmesg -w` in a second ssh. Unplug the Mac, wait for "VBUS off" (`snap`). Plug the USB-C reader.
  After 10 s: `snap T3; regs; st; lsusb -t; lsblk; dmesg | grep -c 'VBUS source on'`
  PASS: exactly one new "VBUS source on" and one "set role : host"; "usb 1-1: new high-speed USB device",
  usb-storage, sda; log: SRC_ATTACHED, "VBUS on" well inside 480 ms of "vbus:=1" (note the time: boost rise),
  SRC_STARTUP, SRC_READY about 5 s later; NO "SRC_ATTACHED -> SRC_UNATTACHED"; port0-partner; power [source], data
  [host]; 0x12=0x007f, 0x1e=0x0c, 0x10 & 0x7f = 0; usb-otg-vbus use count 1.
  Hold 2 min, then read only: `dd if=/dev/sda of=/dev/null bs=1M count=300 iflag=direct` (about 17 MB/s on 23u2);
  no re-enumeration, the "VBUS source on" count unchanged; `i2cget -f -y 1 0x34 0x1d` = 0x52 (watchdog bit 7 off).
T4 detach: unplug the reader. `sleep 3; snap T4; regs; st; dmesg | tail -n 8`
  PASS: "USB disconnect", "VBUS source off", "set role : device", then NEW "gadget (high-speed) pullup D+"; log:
  SRC_READY -> SNK_UNATTACHED, "VBUS off", "VBUS VSAFE0V" (note the delay after "VBUS source off" = VBUS decay);
  no port0-partner; usb_role device (or none); usb-otg-vbus use count 0; 0x1e=0x08; 0x10 & 0x7f = 0.
T5 reattach: plug the reader again after 5 s (PASS as T3, one "VBUS source on"), unplug, then replug within 1 s.
  PASS: attaches by itself, at most after waiting for "VBUS off"; never more than 3 s in SRC_ATTACH_WAIT. If it
  hangs: `snap; regs` and report 0x1e (bit 2 set = VBUS still up, slow decay; clear with 0x10 bit 1 set = alert).
T6 Mac again (the 23u2 failure): unplug the reader, wait for "pullup D+", plug the Mac. `sleep 8; snap T6; st`
  PASS: power [sink], data [device], SNK_READY, udc state configured, the Mac enumerates ACM + ECM (console usable,
  usb0 10.55.0.1 answers) with no rebind and no reboot. If the pullup line is there but the Mac does not
  enumerate: `echo 0 > /sys/module/mtu3/parameters/phy_host_mode`, one more host session, compare (PHY mode A/B).
T7 optional, own boot each: (a) `modprobe tcpci_mt6360` WITHOUT the charger: expect no port0, the TCPC listed in
  devices_deferred, console + ECM unchanged; then `modprobe mt6360_charger`: port0 and "alert mask" appear by
  themselves. (b) Mac attached, `rmmod tcpci_mt6360`: usb-otg-vbus use count 0, console alive; modprobe again.
Not pass/fail, please record: time "vbus:=1" -> "VBUS on"; time "VBUS source off" -> "VBUS off" on an empty port.

## 9. Image 25: the dead host controller after the first detach (2026-12-04, build agent)

Offline work (no device access). Tree wt-boot23u, branch rp4pro-boot25 = rp4pro-boot24 + 2 commits (local only):
25d6cb8d5 (the fix, drivers/usb/mtu3 only), a1a8f3811 (marker). Captures: research/captures/run24/ (04-09, klog.txt).
Line numbers: "24:" = rp4pro-boot24, otherwise rp4pro-boot25. FINDINGS U17.

### 9.1 What killed the HC on image 24

- OBS (09-dmesg-usb-sessions-filtered.txt): 443.246159 "usb 1-1: USB disconnect", 443.247175 TCPM "CC2: 2 -> 0 ...
  disconnected", 443.247740 "VBUS source off", 443.248348 "set role : device", 443.248411 "pullup D+"; CMDQ "SW timeout"
  dumps from 448.686 (packet submitted at 448.479) to 456.58; 456.612515 "Abort failed to stop command ring: -110",
  "assume dead", "HC died", 456.613283 "Timeout while waiting for configure endpoint command". Second attach 464.44:
  role host, VBUS on, PORTSC 0x000202e1 (CCS, PP, CSC, link Polling), no enumeration (06-T5-no-enum.txt).
- DER which command: "Timeout while waiting for configure endpoint command" is xhci_configure_endpoint_result()
  (xhci.c:2126). In a disconnect it comes from usb_disconnect() (hub.c:2325) -> usb_disable_device() (hub.c:2355) ->
  usb_hcd_alloc_bandwidth(dev, NULL, NULL, NULL) (message.c:1438) -> xhci_check_bandwidth() (xhci.c:3078): the command
  that drops the reader's endpoints, issued after usb-storage is unbound. Disable Slot would follow (hub_free_dev(),
  hub.c:2401 -> xhci_free_dev(), xhci.c:4105).
- DER the times: a command gets 5 s (XHCI_CMD_DEFAULT_TIMEOUT, xhci.h:1323). xhci_handle_command_timeout()
  (xhci-ring.c:1725) takes xhci->lock with interrupts off (1736), finds CRR still set and calls xhci_abort_cmd_ring()
  (1782), which writes CMD_RING_ABORT and polls CRR with xhci_handshake(..., 5 * 1000 * 1000) (xhci-ring.c:524). That
  poll counts 5,000,000 reads with udelay(1), not wall time (iopoll.h:85-117), under the lock, interrupts off. So:
  command queued at about 443.25-443.48, timeout work at 448.25-448.48, poll until 456.61 = 8.1-8.4 s for 5,000,000
  reads. INF: the CMDQ timeouts are that CPU not taking interrupts for those 8 s (they start and stop with the poll).
- DER the command engine was stopped, not just an event lost: the handshake polls the CRR bit itself; it never
  cleared after the abort, and the register did not read all-ones (that returns -ENODEV, xhci.c:95; the log has
  -110). Afterwards the registers still answer: PORTSC shows the second attach.
- DER what the role work did in those 2 ms (24: mtu3_dr.c:198-208, work queued by TCPM's tcpm_reset_port() ->
  tcpm_mux_set(USB_ROLE_NONE), tcpm.c:5190, 1229; role none = device, 24: mtu3_dr.c:171-176):
  1. 24:199 ssusb_set_force_mode(DEVICE): IPPC U2_CTRL(0) |= FORCE_IDDIG | RG_IDDIG (24: mtu3_dr.c:287).
  2. 24:203 phy_set_mode(DEVICE), our patch: tphy DTM1 |= FORCE_IDDIG | RG_IDDIG (phy-mtk-tphy.c:980-981).
  3. 24:206 switch_port_to_device() -> ssusb_port0_switch(): U2_CTRL(0) |= PORT_PDN | PORT_DIS (mtu3_dr.c:73-75), then
     PDN/DIS cleared with HOST_SEL (= VBUSVALID | HOST, mtu3_hw_regs.h:535) cleared (78-82).
  4. 24:207 mtu3_start(): device IP powered, device MAC reset and started, pullup.
  No clock, regulator or PHY power is switched: runtime PM is forbidden for both devices (mtu3_plat.c:437,
  xhci-mtk.c:674), mtu3 only gates clocks and PHY power in mtu3_suspend_common(). So the cause is among these IPPC /
  PHY writes: port0 is the only port of this xHC (OBS klog "hub 1-0:1.0: 1 port detected", "USB0 root hub has no
  ports"), and after step 3 the xHC has no port at all.
- INF which write stops it (step 3's PDN/DIS pulse, HOST_SEL going away, or step 1/2's IDDIG) and why (the U2 MAC
  and its clocks moving to the device controller). Not provable offline, and the fix does not depend on it.
  T10 below (host_unregister=0) reproduces it on purpose if anyone wants to narrow it down.
- DER why nothing recovered: xhci_hc_died() sets XHCI_STATE_DYING (xhci-ring.c:1400) and usb_hc_died() marks the HCD
  dead; nothing in the kernel resets and restarts a dead xHCI. The later switch to host gives the port back to a
  controller whose driver no longer talks to it. The gadget is a different controller: unaffected (08-T6-mac-again).
- DER why the first session's start and the boot do not hit it: on the way INTO host the port is switched first and a
  device is seen afterwards, so no command is pending during the switch. At boot (OBS klog.txt: "set role : device"
  0.7098 s, xhci-mtk probe 0.7119-0.718 s) the xHCI was even probed after port0 had gone to device: halt, reset and
  run work, and no command is issued while there is no device. Only a detach issues commands while the port leaves.
- EXT mainline (torvalds master 2076c0591c1f, fetched 2026-12-04): mtu3_dr.c is image 23's file except one line in
  ssusb_otg_switch_exit(); mtu3_host.c is identical to 24's. So the sequence is mainline's, not ours or chopin's
  (ours only adds step 2 and the log line): mainline registers the xHCI once at probe (ssusb_host_init()) and switches
  port0 under it. Boards whose role event comes with the unplug have the same race.
- EXT stock (werunplugged/UP01-Kernel kernel-4.19 drivers/usb/mtu3/mtu3_dr.c ssusb_role_sw_set(), mtu3_host.c): with
  "mediatek,clk-mgr" (OBS stock DT: device-snapshot/live.dts:7131) leaving host is mdelay(200) ("add delay 200ms for
  plugout"), force mode device, of_platform_depopulate(dev) = the xHCI device unregistered, and only then
  ssusb_set_mailbox(MTU3_ID_FLOAT) = VBUS off + switch_port_to_device(); then IP sleep, PHY off, clocks off. Entering
  host: clocks, PHY mode host, PHY on, ssusb_ip_sw_reset(), ssusb_host_enable(), of_platform_populate(), then the
  port switch. OBS stock dmesg.txt:3164-3166: "xHCI platform device register success" 4.2116 s, "mailbox ID_FLOAT"
  4.2133 s, no xhci-hcd line at boot. The vendor never switches port0 under a registered xHCI.

### 9.2 Fix (25d6cb8d5, built in: mtu3 = y)

The xHCI host no longer outlives a host session (the stock order, without the vendor's clock/PHY/IP-reset handling):
- Leaving host (mtu3_dr.c:212-213): ssusb_host_unregister() (mtu3_host.c:422, of_platform_depopulate()) is the first
  statement of the device case, before any IPPC or PHY write (214-222). xhci_mtk_remove() (xhci-mtk.c:706) ->
  usb_remove_hcd() (hcd.c:3028): usb_disconnect() of the root hub (hcd.c:3059) takes the root hub's device lock,
  which hub_event() holds for a teardown in progress (hub.c:5917), so it waits for that; then it disconnects whatever
  is still attached, and xhci_stop() (xhci.c:690) halts and resets the controller. All of it with port0 in host mode.
- Entering host (mtu3_dr.c:202-203): ssusb_host_register() (mtu3_host.c:399, of_platform_populate()) is the last
  statement, after switch_port_to_host() has seen the clocks stable (ssusb_check_clocks()). A new xhci-mtk probe:
  halt, reset, run, root hub, enumeration of the device that is already attached. A controller that died for any
  reason is replaced by this, so a dead HC is gone after the next detach and attach.
- Boot is unchanged on purpose: the host registered at probe stays through the boot-time switch to the resting
  device role (otg_sx->host_session, mtu3_dr.c:378, false only for a role switch with role-switch-default-mode =
  "peripheral"). No device can have been on the bus then, and this keeps boot, the gadget bring-up and the FIRST host
  session exactly as on 24 (hardware-proven). The flag is set when host is entered (202) or asked for (181); the
  first detach unregisters, every later session runs on a fresh registration.
- mtu3.host_unregister (/sys/module/mtu3/parameters/host_unregister, 0644, default Y): N = never unregister = image
  24's behavior, for an A/B.
- Gadget path: after the unregister the device case is 24's sequence (force mode, PHY mode, port switch,
  mtu3_start() with the 23u3 pullup request). TCPC module, tcpci.c, tcpm.c, xhci, USB core, PHY: not touched.

### 9.3 Sequences on paper with 25 (DER from source unless marked)

- Detach: hub work and role work race as before, but the role work now blocks in usb_remove_hcd() until the hub work
  has finished (root hub lock), with port0 still host, so the Configure Endpoint / Disable Slot of the teardown
  complete. If the role work wins the race it disconnects the device itself (xhci_check_bandwidth() skips the
  command once XHCI_STATE_REMOVING is set, xhci.c:3093; Disable Slot still runs). Only then steps 1-4 of 9.1.
  The failing order of 24 (port switched while a command of a registered xHCI is pending) cannot occur: in the
  device case nothing precedes the unregister (check25.log shows the same from the vmlinux disassembly), and nothing
  else takes port0 from the host in the host role: the other writers of U2_CTRL(0) / HOST_PDN / the PHY mode are
  probe and remove, system suspend (ssusb_host_suspend(), after the xHCI child is suspended), mtu3_stop() on the way
  INTO host (mtu3_core.c:401, before the port switch; in the first session the HCD of the boot is running then, with
  no device, as on 24) and the gadget start/stop and suspend paths, which return early in dual-role mode / while the
  device controller is inactive (mtu3_gadget.c:537, 592; mtu3_core.c:406).
- Reattach: role host -> mtu3_stop() (pullup D-), PHY host, port to host, clocks stable, xHCI registered, hub
  activated, the attached device enumerates as device number 2 on a new bus 1.
- Role requests that change nothing (replug faster than TCPM's detach, or none -> host coalesced in the work):
  current == desired, the work returns, the xHCI stays and the hub driver handles the replug with port0 host all along.
- Host -> device -> host with the device still attached (role sysfs, rmmod tcpci_mt6360): the unregister disconnects
  the device first; the next host role registers and enumerates it again.
- host_unregister=N and back to Y: the dead HCD of the N phase is unregistered by the next switch to device (one
  attach without enumeration, then detach), the attach after that is fresh.
- Cost: the gadget pullup now waits for the teardown (INF tens to hundreds of ms; an unplug under I/O waits for
  usb-storage / SCSI to give up first).

### 9.4 Not verified (needs the handheld), risks

- UNK whether a re-registered xHCI enumerates: sessions 2+ run on a probe done with port0 in host mode after a
  controller reset that follows a finished session. Stock does this for every session (EXT 9.1); mainline on this
  board has only ever probed it once, at boot, with port0 in device mode. T5 is the test.
- UNK the xhci-mtk remove path on this board (first time it runs): usb_remove_hcd(), xhci_stop(), clock and
  regulator release (shared with mtu3: counted), platform device destroyed and created again from the same DT node.
- INF the gadget works with the xHCI unregistered (controller halted and reset): on 24 it worked with the dead,
  halted HC (08-T6), and stock runs the device role with no xHCI at all. T8 is the test.
- UNK s2idle: after the first host session there is no xhci-mtk device to suspend in the device role (before it: as
  24). Not looked at here.
- INF the cause of the frozen command engine (9.1). If the HC still dies with 25, the captures of 9.5 say whether
  the unregister ran before it.
- Not changed: one failed xHCI command still means 5 s + 8 s with interrupts off on one CPU (xhci core).

### 9.5 Device test, image 25 (netroot Debian, Wi-Fi ssh; owner go needed to flash)

Image boot-rp4pro-25.img 832198a4..., rel 7.3.4-rp4pro-ga1a8f38115a8, modules tarball
rp4pro-mods-7.3.4-rp4pro-ga1a8f38115a8.tar.gz (rootfs/v11 and out-rp4pro/mods). Nothing autoloads. Fallback 24 (46bcc167).
Helpers: L/T/snap, regs and st from 8.5 (use T=/root/tcpm-25.log), plus:
```
hc() { echo "HC died $(dmesg | grep -c 'HC died') / cmd errors $(dmesg | grep -c -E 'Abort failed|not responding|Timeout while waiting')" \
            "/ CMDQ timeouts $(dmesg | grep -c 'SW timeout Pre-dump')" \
            "/ registered $(dmesg | grep -c 'xHCI host registered') unregistered $(dmesg | grep -c 'xHCI host unregistered')"
       ls /sys/bus/platform/devices | grep 11200000.usb || echo "no xhci device"; lsusb -t; }
ippc() { cat /sys/kernel/debug/usb/11201000.usb/regs/reg-ippc; }
RS=$(ls -d /sys/class/usb_role/*)/role
```
T0 boot (Mac attached): `uname -r` = 7.3.4-rp4pro-ga1a8f38115a8; /proc/cmdline has rp4pro=firstboot25;
  `cat /sys/module/mtu3/parameters/host_unregister` = Y; `dmesg | grep -E 'mtu3|xhci-mtk|hub 1-0'` = as image 24
  (register success, "set role : device", xhci-mtk probe, 1 port), no "xHCI host unregistered"; console + ECM as on 24.
T1, T2 as 8.5 (modprobe mt6360_charger, modprobe tcpci_mt6360, sink with the Mac, "alert mask 0x007f"). `hc; ippc`.
T3 first attach: `dmesg -w` in a second ssh. Unplug the Mac, wait for "VBUS off", plug the USB-C reader. After 10 s:
  `snap T3; st; hc; ippc; lsblk`. PASS as 8.5 T3 (one "VBUS source on", "set role : host", "usb 1-1: new high-speed
  USB device number 2", sda); NO "xHCI host registered" line (this session still uses the HCD of the boot).
  `dd if=/dev/sda of=/dev/null bs=1M count=300 iflag=direct`.
T4 detach (the image 24 failure): unplug the reader. `sleep 3; snap T4; st; dmesg | tail -n 14`, then `sleep 20; hc`.
  PASS: "USB disconnect, device number 2", "VBUS source off", "set role : device", then NEW "xhci-mtk 11200000.usb:
  remove, state N", "usb usb1: USB disconnect, device number 1", "USB bus 1 deregistered", "mtu3 11201000.usb: xHCI
  host unregistered", then "gadget (high-speed) pullup D+". After 20 s: `dmesg | grep -c "HC died"` = 0, cmd errors 0,
  CMDQ timeouts 0 (run24's boot had none before the detach), "no xhci device", lsusb shows no bus. Note the time
  "set role : device" -> "pullup D+".
T5 second and third attach: plug the reader, after 10 s `snap T5; st; hc; lsblk`. PASS: "VBUS source on", "set role :
  host", "pullup D-", "xhci-mtk 11200000.usb: xHCI Host Controller", "new USB bus registered, assigned bus number 1",
  "hub 1-0:1.0: 1 port detected", "mtu3 11201000.usb: xHCI host registered", "usb 1-1: new high-speed USB device
  number 2", usb-storage, sda; `dd ... count=50`. Unplug: lines as T4. Wait 5 s. Plug again (third attach), `hc`:
  registered 2, unregistered 2, HC died 0, sda back. Leave the reader in for T6.
T6 quick replug: with the reader enumerated, unplug and replug within 1 s; 3 times, `hc` after each. PASS either way:
  (a) TCPM saw the detach: an unregistered / registered pair and "new high-speed USB device number 2", or (b) no role
  change: "USB disconnect" and "new high-speed USB device number 3" on the same bus. sda back within 10 s, HC died 0.
T7 detach under I/O: `dd if=/dev/sda of=/dev/null bs=1M count=4000 iflag=direct &`, unplug after 3 s. PASS: I/O errors,
  "xHCI host unregistered" and "pullup D+" within a few seconds (note the time), HC died 0; plug again: enumerates.
T8 Mac again (8.5 T6): unplug the reader, wait for "pullup D+", plug the Mac. `sleep 8; snap T8; st; hc`. PASS: power
  [sink], data [device], SNK_READY, udc configured, ACM + ECM back with no rebind and no reboot; "no xhci device".
T9 host -> device -> host without unplugging (reader attached and enumerated, Mac unplugged):
  `echo device > $RS; sleep 3; st; hc; echo host > $RS; sleep 8; hc; lsblk`. PASS: first "set role : device", "USB
  disconnect", "xHCI host unregistered", "pullup D+" (TCPM is not told: VBUS stays on, typec still says host); then
  "set role : host", "xHCI host registered", the reader enumerates again, HC died 0. Then unplug: as T4.
T10 optional, last, ends with a reboot (A/B, kills the HC on purpose; the screen may stall for 8 s as on 24):
  `echo N > /sys/module/mtu3/parameters/host_unregister`; plug the reader (enumerates), unplug, `sleep 20; hc`.
  EXPECTED = image 24: no "xHCI host unregistered", after about 14 s "Abort failed", "HC died". Then
  `echo Y > /sys/module/mtu3/parameters/host_unregister`; plug (role host, no enumeration: the dead HCD is still
  registered), unplug (now "xHCI host unregistered"), plug: "xHCI host registered", the reader enumerates. That is the
  recovery of a dead HC without a reboot. `ippc` once in the dead state.
Not pass/fail, please record: `ippc` in device role (T2), host role (T3) and device role without the xHCI (T4):
  IP_PW_STS1 bit 11 (xHCI reset released) and IP_PW_STS2 bit 0 (U2 MAC clock) per role narrow down 9.1's INF.
If it fails, capture before anything else: the whole `dmesg` since the attach (not filtered), `snap`, `regs`, `st`,
  `hc`, `ippc`, `cat /sys/kernel/debug/usb/xhci/11200000.usb/ports/port01/portsc` (exists only while registered).
  - HC died again: is "xHCI host unregistered" before or after "USB disconnect"? is there a "remove, state" line?
  - second attach does not enumerate but HC died = 0: the lines from "set role : host" on ("xHCI host register failed",
    "can't setup", "Host halt failed", "Host not halted", a reset timeout), portsc, `ippc`. No run-time way back
    then: the HCD of the boot only returns with a reboot (host_unregister=N written before the first host session
    keeps it = image 24's behavior, dead HC after the first detach included), or fall back to 24.
  - "pullup D+" does not come (role work stuck in the unregister): `echo w > /proc/sysrq-trigger; dmesg | tail -n 120`
    (blocked tasks: the kworker in ssusb_mode_sw_work and what it waits for), again 30 s later.
  - the Mac does not enumerate in T8: `st`, udc state, then 8.5 T6's PHY A/B.
