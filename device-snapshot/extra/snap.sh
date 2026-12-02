#!/system/bin/sh
O=/data/local/tmp/snap
rm -rf $O; mkdir -p $O
cd /
tar -cf $O/devicetree.tar -C /sys/firmware/devicetree base 2>$O/dt_tar.err
dmesg > $O/dmesg.txt 2>&1
for f in cmdline interrupts iomem modules version cpuinfo; do cat /proc/$f > $O/proc_$f.txt 2>&1; done
cat /proc/bus/input/devices > $O/input_devices.txt
getevent -lp > $O/getevent_lp.txt 2>&1
mount | grep -q debugfs || echo "debugfs not mounted" > $O/debugfs_note.txt
ls /sys/kernel/debug > $O/debugfs_ls.txt 2>&1
cat /sys/kernel/debug/gpio > $O/debug_gpio.txt 2>&1
ls -R /sys/kernel/debug/pinctrl > $O/debug_pinctrl_ls.txt 2>&1
for d in /sys/kernel/debug/pinctrl/*/; do n=$(basename $d); for f in pinmux-pins pins gpio-ranges pingroups; do [ -f $d$f ] && { echo "== $d$f"; cat $d$f; } ; done; done > $O/debug_pinctrl.txt 2>&1
cat /sys/kernel/debug/clk/clk_summary > $O/clk_summary.txt 2>&1
cat /sys/kernel/debug/regulator/regulator_summary > $O/regulator_summary.txt 2>&1
ls -la /sys/kernel/debug/ | grep -i -E 'mtk|disp|dsi|lcm|ddp|mml|mdp' > $O/debug_mtk_dirs.txt 2>&1
for d in /sys/kernel/debug/mtk* /sys/kernel/debug/*disp* /sys/kernel/debug/*dsi* /sys/kernel/debug/*lcm*; do [ -e $d ] && { echo "== $d"; ls -la $d; }; done >> $O/debug_mtk_dirs.txt 2>&1
ls -l /sys/class/i2c-dev > $O/i2c_dev.txt 2>&1
for f in /sys/bus/i2c/devices/*; do n=$(cat $f/name 2>/dev/null); dr=$(readlink $f/driver 2>/dev/null); of=$(cat $f/of_node/compatible 2>/dev/null | tr '\0' ' '); echo "$(basename $f) name=$n driver=${dr##*/} compat=$of path=$(readlink -f $f)"; done > $O/i2c_devices.txt 2>&1
for f in /sys/bus/spi/devices/*; do dr=$(readlink $f/driver 2>/dev/null); echo "$(basename $f) modalias=$(cat $f/modalias 2>/dev/null) driver=${dr##*/} path=$(readlink -f $f)"; done > $O/spi_devices.txt 2>&1
for f in /sys/class/tty/*; do dr=$(readlink $f/device/driver 2>/dev/null); dv=$(readlink -f $f/device 2>/dev/null); echo "$(basename $f) driver=${dr##*/} dev=$dv"; done > $O/tty.txt 2>&1
cat /proc/tty/drivers > $O/proc_tty_drivers.txt 2>&1
for f in /sys/class/pwm/*; do echo "$(basename $f) npwm=$(cat $f/npwm 2>/dev/null) dev=$(readlink -f $f/device)"; done > $O/pwm.txt 2>&1
for f in /sys/class/thermal/*; do echo "$(basename $f) type=$(cat $f/type 2>/dev/null) temp=$(cat $f/temp 2>/dev/null) cur=$(cat $f/cur_state 2>/dev/null) max=$(cat $f/max_state 2>/dev/null)"; done > $O/thermal.txt 2>&1
for f in /sys/class/backlight/* /sys/class/leds/*; do echo "$f max=$(cat $f/max_brightness 2>/dev/null) cur=$(cat $f/brightness 2>/dev/null) dev=$(readlink -f $f/device)"; done > $O/backlight_leds.txt 2>&1
for f in /sys/class/power_supply/*; do echo "$(basename $f) type=$(cat $f/type 2>/dev/null) dev=$(readlink -f $f/device)"; done > $O/power_supply.txt 2>&1
for f in /sys/class/regulator/*; do echo "$(basename $f) name=$(cat $f/name 2>/dev/null) uV=$(cat $f/microvolts 2>/dev/null) state=$(cat $f/state 2>/dev/null) dev=$(readlink -f $f/device)"; done > $O/regulators.txt 2>&1
for f in /sys/class/hwmon/*; do echo "$(basename $f) name=$(cat $f/name 2>/dev/null) $(ls $f | tr '\n' ' ')"; done > $O/hwmon.txt 2>&1
ls -l /dev > $O/dev_ls.txt 2>&1
ls -lR /dev/input /dev/block/by-name > $O/dev_input_byname.txt 2>&1
ls /sys/class > $O/sys_class.txt
for c in misc input hidraw drm graphics; do echo "== $c"; ls -l /sys/class/$c 2>&1; done > $O/sys_class_misc_input_drm.txt
# fd scan
for p in /proc/[0-9]*; do pid=${p#/proc/}; for fd in $p/fd/*; do t=$(readlink $fd 2>/dev/null); case "$t" in /dev/*) echo "$pid $(tr '\0' ' ' < $p/cmdline | head -c 120) :: ${fd##*/} -> $t";; esac; done; done > $O/proc_dev_fds.txt 2>/dev/null
grep -E 'uinput' $O/proc_dev_fds.txt > $O/uinput_holders.txt
grep -E '/dev/(tty|i2c-|spidev|hidraw|input/event|uhid|ttyS|ttyGS|ttyACM|ttyUSB)' $O/proc_dev_fds.txt > $O/interesting_dev_holders.txt
for pid in $(awk '{print $1}' $O/uinput_holders.txt | sort -u); do
  { echo "### PID $pid cmdline: $(tr '\0' ' ' < /proc/$pid/cmdline)"; cat /proc/$pid/status | head -12; echo "--- exe: $(readlink /proc/$pid/exe)"; echo "--- fds"; ls -l /proc/$pid/fd; echo "--- tasks"; for t in /proc/$pid/task/*; do echo "$(basename $t) $(cat $t/comm)"; done; echo "--- so maps"; grep -E '\.(so|apk|jar|odex|vdex|oat|dex)' /proc/$pid/maps | awk '{print $6}' | sort -u; echo "--- unix sockets"; cat /proc/$pid/net/unix | head -0; } > $O/uinput_proc_$pid.txt 2>&1
done
cat /proc/net/unix > $O/proc_net_unix.txt 2>&1
ps -A -o PID,PPID,USER,NAME,ARGS > $O/ps.txt 2>&1
# vendor sysfs names
find /sys/devices -maxdepth 6 2>/dev/null | grep -i -E 'joystick|gamepad|joy|mcu|rp_|retroid|fan|gpio-keys|keypad|kpd' > $O/sysfs_gamepad_names.txt
find /sys/class/input/ -maxdepth 1 | while read f; do echo "$f -> $(readlink -f $f)"; done > $O/sys_class_input.txt
getprop > $O/getprop.txt
ls /vendor/bin /vendor/bin/hw /system/bin /vendor/lib64 /system/lib64 /vendor/etc/init /system/etc/init /odm 2>&1 > $O/ls_bins.txt
cat /vendor/etc/init/*.rc /system/etc/init/*.rc /odm/etc/init/*.rc 2>/dev/null > $O/init_rcs.txt
ls /vendor/usr/keylayout /system/usr/keylayout /vendor/usr/idc /system/usr/idc > $O/keylayout_ls.txt 2>&1
for f in /sys/class/drm/*; do echo "$f $(cat $f/status 2>/dev/null) $(head -3 $f/modes 2>/dev/null | tr '\n' ' ')"; done > $O/drm.txt 2>&1
cd $O && tar -cf /data/local/tmp/snap.tar . 
chmod 644 /data/local/tmp/snap.tar
echo DONE
