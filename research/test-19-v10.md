# Test checklist: image 19 + rootfs v10 (2026-12-03, built offline, not run)

Image `/Volumes/rp4build/out-rp4pro/boot-rp4pro-19.img` (rp4pro-boot19 = 18 + panfrost 0012-0016 + wlan wifi19
0001-0002 + marker firstboot19, init v5). Rootfs `/Volumes/rp4build/rootfs/v10/rootfs.squashfs` (= v9 + touch fixes
verified on 18 + rp4-wireless country() + GPU devfreq cap). sha256 image 658a48ac40ef0bf9401e7086ef43b9c7a02194f34b8ab57bd07f44c53ec0c8bc (rel 7.3.4-rp4pro-ge676afe66d59),
rootfs 377c35b78820c00d11af855db2f00fefc74285d140f2970385bb265394ec7df3 (details: handoff-integrator.md "Image 19", handoff-rootfs.md v10).
Fallback: image 18 + v9 (both untouched).

1. Boot: flash as image 18 (busybox: RGU 0x10007024 = 0x40002003, sysrq b; `fastboot flash boot_a boot-rp4pro-19.img;
   fastboot reboot`). `grep -o rp4pro=firstboot19 /proc/cmdline`; `uname -r` = 7.3.4-rp4pro-ge676afe66d59; `/tmp/firstboot.txt`
   says "init v5 start ... variant 19". The panel must NOT scroll "rp4pro-init: hb N" any more (hb goes to /dev/pmsg0;
   next boot: `/tmp/pstore-summary.txt` "pmsg-ramoops-0: last heartbeat lines"). After 15 s: panfrost + audio up.
   Serve v10: `cd /Volumes/rp4build/rootfs/v10 && python3 -m http.server 8000 --bind 10.55.0.2` (stop the v9 server first,
   `lsof -iTCP:8000 -sTCP:LISTEN`); `usbnet ecm` (or `ecmlog`), `netroot`. `systemctl --failed` = none.
2. Touch in the RetroArch menu: taps land under the finger in all 4 corners (RA_INPUT=wayland, no matrix,
   menu pointer on). `udevadm info /dev/input/event* | grep -i CALIBRATION` = nothing.
3. Wi-Fi auto-connect: SD `/mnt/sd/rp4pro/wifi.conf` (network block, owner-written) OR
   `wpa_passphrase '<SSID>' >> /etc/wpa_supplicant/wpa_supplicant-wlan0.conf` (passphrase on stdin, delete the
   `#psk=` line; overlay is tmpfs, so it is lost at reboot unless on SD). `systemctl restart wpa_supplicant@wlan0`;
   `iw dev wlan0 link`; `networkctl status wlan0` (DHCP lease); `ping -c3 1.1.1.1`. Country:
   `cat /proc/net/wlan/country` now reports the real u2CountryCode (21333 = US) + mode line;
   `dmesg | grep RP4-REG` (wifi.cfg/OID country). 5 GHz: `iw dev wlan0 scan | grep -E 'freq|SSID'` (ch52 is DFS,
   passive: may need 2-3 scans). Never run `iw reg set` anyway.
4. BT: `rp4-wireless status`; `bluetoothctl show` (hci0 powered), `bluetoothctl --timeout 15 scan on` finds devices.
5. GPU cap active: `systemctl status rp4-gpu-cap` (active, exited);
   `journalctl -b -u rp4-gpu-cap` / `dmesg | grep rp4-gpu-cap` = "max_freq 350000000 (asked 350000000)";
   `cat /sys/class/devfreq/13000000.mali/{min_freq,max_freq,cur_freq}` = 350000000 x3.
   panfrost params: `grep . /sys/module/panfrost/parameters/*` (fault_audit=8, fault_stop_first=Y, dvfs_log=200,
   l2_pwr_max_mhz=0, mmu_kbase_flush/memattr_impl=0).
6. PSP 15 min: tools/acm/pspsoak.sh (GTA VCS 2x) into gameplay, live klog (`tools/acm/acmklog.py
   research/captures/run19/klog.txt`). PASS = 0 panfrost faults, no "dvfs ... up" line, ~54 fps. Then the next
   step from gpu.conf: edit `GPU_MAX_FREQ=553000000`, `systemctl restart rp4-gpu-cap`, 15 min; then 675000000.
   Any fault -> the 0012 audit block + "hard-stopped slots" line are the data (gpu-bringup.md s11).
7. N64 regression: Mario Kart 64, 5 min at the 350 MHz cap: still ~59.9 fps, 0 faults.
8. Suspend s2idle (busybox or Debian, display on as in run 18): `rtcwake -m freeze -s 20` -> wakes after 20 s,
   "PM: suspend exit"; then `echo mem > /sys/power/state` + power-key tap -> wakes. Save
   `dmesg | grep -a -E 'CHOPIN-(WAKEUP|ABORT)|unusable wakeup|WARNING:'` to research/captures/run19/ (suspend.md s7:
   expect CHOPIN-WAKEUP stacks, no "WARNING:"). With Wi-Fi/BT loaded (Debian) note any new CHOPIN-ABORT.
9. Power-off unplugged: unplug USB, `poweroff -f` (or power-key menu) -> stays off > 1 min; power key boots it.
