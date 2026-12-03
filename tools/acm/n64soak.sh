#!/bin/sh
# 30 min N64 soak in the kiosk sway: temps, fan, GPU freq, faults every 30 s -> /root/n64soak.log
export XDG_RUNTIME_DIR=/run/rp4-kiosk SWAYSOCK=/run/rp4-kiosk/$(ls /run/rp4-kiosk | grep sway-ipc)
mount /dev/mmcblk0p1 /mnt/sd -o ro 2>/dev/null
L=/root/n64soak.log; echo "start $(date)" > $L
swaymsg exec "retroarch --verbose --log-file=/run/ra-n64.log --appendconfig /etc/rp4pro/retroarch-wayland.cfg -L /usr/lib/aarch64-linux-gnu/libretro/mupen64plus_next_libretro.so '/mnt/sd/Roms/N64/Mario Kart 64 (U) [!].z64'"
sleep 15
K=$(pgrep -o retroarch); P=$(pgrep -n retroarch)
swaymsg "[pid=$K] move scratchpad" >/dev/null; swaymsg "[pid=$K] scratchpad show" >/dev/null; swaymsg "[pid=$P] focus" >/dev/null; swaymsg "[pid=$P] fullscreen enable" >/dev/null
end=$(( $(date +%s) + 1800 ))
while [ $(date +%s) -lt $end ]; do
  t=$(for z in /sys/class/thermal/thermal_zone*; do cat $z/temp; done | sort -n | tail -1)
  echo "$(date +%T) maxT=$t pwm=$(cat /sys/class/hwmon/*/pwm1 2>/dev/null | head -1) gpu=$(cat /sys/class/devfreq/13000000.mali/cur_freq) faults=$(dmesg | grep -cE 'js fault|sched timeout|AS_ACTIVE') ra=$(pgrep -c retroarch)" >> $L
  sleep 30
done
echo "done $(date)" >> $L
