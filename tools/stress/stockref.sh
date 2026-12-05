#!/system/bin/sh
# stockref.sh - read-only reference snapshot of stock Android (run as root): backlight curve, charger/gauge,
# thermal policy, display. Output to stdout. Writes nothing.
#   adb push stockref.sh /data/local/tmp/; adb shell su -c 'sh /data/local/tmp/stockref.sh' > stockref.txt
sec() { echo; echo "===== $1"; }
sec backlight
for d in /sys/class/leds/lcd-backlight /sys/class/backlight/*; do [ -d $d ] || continue
	echo "-- $d"; for f in $d/*; do [ -f $f ] && [ -r $f ] && echo "$(basename $f)=$(head -c 200 $f 2>/dev/null | tr '\n' ' ')"; done; done
settings get system screen_brightness; settings get system screen_brightness_mode; settings get system screen_brightness_float
sec "dumpsys display (brightness config)"
dumpsys display | grep -iE "brightness|nits|backlight|mBrightnessRange|mScreenBrightness|config_screenBrightness|spline|mDisplayDeviceConfig" | head -120
sec "dumpsys power"
dumpsys power | grep -iE "brightness|screen" | head -40
sec "overlay/framework brightness config"
for f in $(find /vendor /product /system/etc -maxdepth 4 \( -name "display_*config*.xml" -o -name "displayconfig*.xml" -o -iname "*brightness*" \) 2>/dev/null | head -20); do echo "-- $f"; head -c 4000 $f; echo; done
sec "charger / gauge"
for p in /sys/class/power_supply/*; do echo "-- $p"; for f in $p/*; do [ -f $f ] && [ -r $f ] && echo "$(basename $f)=$(head -c 120 $f 2>/dev/null | tr '\n' ' ')"; done; done
dumpsys battery
for f in /proc/mtk_battery_cmd/* /sys/devices/platform/charger/* /sys/devices/platform/battery/*; do [ -f $f ] && [ -r $f ] && echo "$f=$(head -c 300 $f 2>/dev/null | tr '\n' ' ')"; done 2>/dev/null | head -150
sec "charger kernel log lines"
dmesg | grep -iE "chg2|secondary_chg|sgm41|dual|ieoc|mtk_charger|charger_routine|cv=|vbat|ichg|aicr|pe20|pe40|pdc|jeita" | tail -300
sec "thermal policy files"
ls -la /vendor/etc/thermal* /vendor/etc/*thermal* 2>/dev/null
for f in $(ls /vendor/etc/*thermal*.conf /vendor/etc/thermal*/*.conf /vendor/etc/.tp/* 2>/dev/null | head -10); do echo "-- $f"; head -c 3000 $f; echo; done
sec "thermal zones + trips"
for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type) $(cat $z/temp) $(for i in 0 1 2 3 4 5; do [ -r $z/trip_point_${i}_temp ] && echo -n "[$(cat $z/trip_point_${i}_type) $(cat $z/trip_point_${i}_temp)] "; done)"; done
sec "display modes"
dumpsys SurfaceFlinger --display-id 2>/dev/null | head -20
dumpsys display | grep -iE "mode|density|DisplayDeviceInfo" | head -30
echo; echo "== stockref done"
