# Test checklist: image 18 + rootfs v9 (2026-12-03, built offline, not run)

Image `/Volumes/rp4build/out-rp4pro/boot-rp4pro-18.img` (rp4pro-boot18 = 17p + marker firstboot18, init v4).
Rootfs `/Volumes/rp4build/rootfs/v9/rootfs.squashfs` (= v8 + Wi-Fi/BT autoload, country, networkd wlan0,
touch in sway). Hashes: handoff-integrator.md "Image 18", handoff-rootfs.md v9.
Fallback: image 17 (+ v8), 16d, 14. v8 stays served unchanged until step B1.

## A. Image 18 in busybox (hold the module stage if wanted: `touch /tmp/hold` within 15 s)
1. Flash: from busybox `sync; echo 1 > /proc/sys/kernel/sysrq; busybox devmem 0x10007024 32 0x40002003;
   echo b > /proc/sysrq-trigger`, then `fastboot flash boot_a boot-rp4pro-18.img; fastboot reboot`.
2. Banner/marks: `grep -o 'rp4pro=firstboot18' /proc/cmdline`; `cat /tmp/firstboot.txt | head` shows
   "init v4 start ... variant 18"; after 15 s "gpu: modprobe panfrost rc=0" and "audio: card up".
3. pstore on the new region: `dmesg | grep -a ramoops` -> attach at 0x200000000 (console 0x20008f000,
   pmsg 0x2000cf000). `rp4-pstore-check` prints dmesg0/console/pmsg headers AND lk-dmesg0/lk-console
   (LK window 0x48090000; console "size 54592" there = the expdb restore is still armed, expected while
   expdb is dirty, and now harmless).
4. Marker test (watchdog-pstore.md s8 plan C step 5): `rp4-pstore-check mark` (note the marker), then
   `echo 1 > /proc/sys/kernel/sysrq; echo b > /proc/sysrq-trigger`. Next boot: `grep -r <marker> /tmp/pstore-prev/`
   must hit (console-ramoops-0 and/or pmsg-ramoops-0). Repeat with `echo c > /proc/sysrq-trigger` (panic ->
   self-reboot ~10 s): dmesg-ramoops-0 "sysrq triggered crash" + the marker. Optional: `echo 1 > /dev/watchdog`
   (hardware watchdog, exception path) -> does the log survive the full PMIC reset? (W35, UNK).
   PASS = marker and panic records persist across sysrq b/c with expdb left dirty.

## B. Rootfs v9 (netroot)
1. Mac: stop the v8 server ONLY when switching (`lsof -iTCP:8000 -sTCP:LISTEN`), then
   `cd /Volumes/rp4build/rootfs/v9 && python3 -m http.server 8000 --bind 10.55.0.2`; busybox `usbnet ecm`, `netroot`.
   Check the served file: `shasum -a 256 rootfs.squashfs` = the v9 hash.
2. Boot checks: `systemctl --failed` (expect none; rp4-wireless never fails by design),
   `journalctl -b -u rp4-wireless` shows: regulatory.db reloaded, modprobe x4, "power on", "wlan0 up:
   ... wlan0 wlan1 p2p0 ap0", "country US already set by the driver (wifi.cfg)" (or the fallback write),
   "wlan0 power_save off", btif/bt modprobes, "hci0 present". `rp4-wireless status`.
3. Country: `cat /proc/net/wlan/country` = 21333 (US). `dmesg | grep -iE 'wifi.cfg|country|regd'`: wifi.cfg
   no longer "failed with error -2"; look for "u2CountryCode"/"g_mtk_regd_control.alpha2 = 0x5355".
   `iw reg get` (global stays 00 or shows the world db now that regulatory.db loads; phy0 has no
   self-managed entry: not the check). `iw phy phy0 channels` (or `iw list`): 5 GHz 5745-5825 (ch 149-165)
   present and not disabled. Do NOT run `iw reg set` (driver WARN, see README.wireless).
4. 5 GHz scan: `iw dev wlan0 scan | grep -E 'freq|SSID'` twice -> more 5 GHz BSSs than 5220, owner's 5 GHz AP.
5. Connect (owner types the passphrase; never into a file in git):
   `wpa_passphrase '<SSID>' >> /etc/wpa_supplicant/wpa_supplicant-wlan0.conf` (passphrase on stdin; delete the
   '#psk=' line), `systemctl restart wpa_supplicant@wlan0`; or wpa_cli add_network (README.wireless).
   `wpa_cli -i wlan0 status` (freq 5xxx for the 5 GHz AP).
6. networkd: `networkctl` -> wlan0 "routable/configured" with 30-wlan0.network; `ip route`: default via
   <wlan gw> dev wlan0 metric 600 AND default via 10.55.0.2 dev usb0 metric 2048; 10.55.0.0/24 dev usb0.
   ACM/ssh over usb0 still works; `ping -c3 1.1.1.1` goes out over wlan0 (`ip route get 1.1.1.1`).
   If wlan0 is still "unmanaged": capture `networkctl status wlan0`, `udevadm info /sys/class/net/wlan0`
   (ID_NET_MANAGED_BY, DEVTYPE, ID_NET_LINK_FILE) and a debug trace:
   `systemctl service-log-level systemd-networkd debug; networkctl reconfigure wlan0;
   journalctl -b -u systemd-networkd | tail -60` (look for "Found matching .network file", "No matching
   .network found", "requested to be managed by"); then fall back to `rp4-wireless dhcp`.
7. SD networks (optional): put a wpa_passphrase-style network block in /mnt/sd/rp4pro/wifi.conf on the card,
   reboot (or `systemctl restart wpa_supplicant@wlan0`): journal "adding networks from /mnt/sd/rp4pro/wifi.conf".
8. Kill switch: `touch /etc/rp4pro/no-wireless` is RAM-only on netroot; test with `/mnt/sd/rp4pro/no-wireless`
   on the card + reboot: journal "kill switch present", no conninfra in lsmod.
9. BT: `systemctl status bluetooth` active; `bluetoothctl show` (controller 98:FC:84:C9:89:A0 powered),
   `bluetoothctl scan on` finds devices.
10. Touch in sway: `swaymsg -t get_inputs | grep -A3 -i hynitron` (type touch, the device must be listed: sway now
    runs with WLR_BACKENDS=drm,libinput; journal of rp4-kiosk: "backends drm,libinput";
    `grep calibration /run/rp4-kiosk/sway.config` = 0 1 0 -1 0 1). Calibration check: with RA_INPUT=wayland
    (step 11) tap the four corners of the RetroArch menu: each tap must land under the finger.
    udev: `udevadm info /dev/input/event3 | grep LIBINPUT_CALIBRATION_MATRIX` = 0 1 0 -1 0 1.
11. Touch in RetroArch: default RA_INPUT=udev (unchanged input; RetroArch reads evdev itself, touch axes NOT
    rotated). To test calibrated touch: set `RA_INPUT=wayland` in /etc/rp4pro/kiosk.conf, `systemctl restart
    rp4-kiosk`, tap menu entries (pointer lands under the finger), check the gamepad still works and
    tools/acm/rp4-keys.py still drives RetroArch (keys now go through sway to the focused window only).
12. Regressions: kiosk comes up (sway gles2), audio, gamepad, power key short/long, volume keys, rp4-pstore-save,
    watchdog (`systemctl show -p RuntimeWatchdogUSec`), N64 attract 60 fps.
