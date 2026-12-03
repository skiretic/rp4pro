#!/bin/sh
# PSP GTA VCS 2x soak: launch in kiosk sway, drive into gameplay, log every 30 s -> /root/pspsoak.log
export XDG_RUNTIME_DIR=/run/rp4-kiosk SWAYSOCK=/run/rp4-kiosk/$(ls /run/rp4-kiosk | grep sway-ipc)
mount /dev/mmcblk0p1 /mnt/sd -o ro 2>/dev/null
printf 'ppsspp_internal_resolution = "960x544"\n' > /tmp/psp.opt
printf 'core_options_path = "/tmp/psp.opt"\nglobal_core_options = "true"\n' > /tmp/psp.cfg
L=/root/pspsoak.log; echo "start $(date) l2_slow_pwr=$(cat /sys/module/panfrost/parameters/l2_slow_pwr) legacy=$(cat /sys/module/panfrost/parameters/legacy_pgtable) ptw_uncached=$(cat /sys/module/panfrost/parameters/ptw_uncached 2>/dev/null) rpm=$(cat /sys/bus/platform/devices/13000000.mali/power/control)" > $L
# image 17 / gpu-bringup s10: keep RetroArch's stderr (Mesa messages) and its exit status (128+N = signal N),
# and have the kernel print fatal signals; both reach dmesg / the live klog port.
echo 1 > /proc/sys/kernel/print-fatal-signals
cat > /tmp/ra-psp.sh <<'RA'
#!/bin/sh
retroarch --verbose --log-file=/run/ra-psp.log --appendconfig '/etc/rp4pro/retroarch-wayland.cfg|/tmp/psp.cfg' -L /usr/lib/aarch64-linux-gnu/libretro/ppsspp_libretro.so '/mnt/sd/Roms/PSP/0712 - Grand Theft Auto - Vice City Stories (USA) (v1.03).iso' > /run/ra-psp.stderr 2>&1
echo "rp4pro-test: retroarch (psp) exit $? at $(cut -d' ' -f1 /proc/uptime); stderr in /run/ra-psp.stderr" > /dev/kmsg
RA
chmod 755 /tmp/ra-psp.sh
swaymsg exec /tmp/ra-psp.sh
sleep 20
# PPSSPP renames RetroArch's main thread to "Main", so match on the command line, not the name.
K=$(pgrep -of 'log-file=/run/rp4-retroarch.log'); P=$(pgrep -nf 'log-file=/run/ra-psp.log')
echo "kiosk pid $K psp pid $P" >> $L
swaymsg "[pid=$K] move to workspace 9" >/dev/null; swaymsg workspace 1 >/dev/null
swaymsg "[pid=$P] focus" >/dev/null; swaymsg "[pid=$P] fullscreen enable" >/dev/null
python3 /usr/local/bin/rp4-keys.py enter sleep:4000 enter sleep:4000 enter sleep:3000 x sleep:3000 enter sleep:12000 x sleep:2000 enter
end=$(( $(date +%s) + ${1:-600} ))
while [ $(date +%s) -lt $end ]; do
  t=$(for z in /sys/class/thermal/thermal_zone*; do cat $z/temp; done | sort -n | tail -1)
  echo "$(date +%T) maxT=$t pwm=$(cat /sys/class/hwmon/*/pwm1 2>/dev/null | head -1) gpu=$(cat /sys/class/devfreq/13000000.mali/cur_freq) faults=$(dmesg | grep -cE 'js fault|sched timeout|AS_ACTIVE|Page fault') ra=$(pgrep -cf 'retroarch --verbose') psp=$(pgrep -cf 'log-file=/run/ra-psp.log')" >> $L
  sleep 30
done
echo "done $(date)" >> $L
