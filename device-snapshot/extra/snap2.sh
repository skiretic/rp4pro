O=/data/local/tmp/snap2; rm -rf $O; mkdir -p $O
{ grep -r -n -i 'rscom\|rstouch\|ttyS1\|uinput' /system/etc/ueventd.rc /vendor/etc/ueventd.rc /vendor/ueventd.rc /odm/ueventd.rc /ueventd.rc 2>&1; } > $O/ueventd_grep.txt
ls -laR /system/app/RsMapping > $O/rsmapping_ls.txt 2>&1
ls -la /dev/rstouch /dev/rscom /dev/ttyS* > $O/rsdev.txt 2>&1
ls -la /sys/devices/platform/odm/ /sys/devices/platform/odm/odm:mid_custom/ > $O/mid_custom_ls.txt 2>&1
for f in /sys/devices/platform/odm/odm:mid_custom/*; do [ -f "$f" ] && [ -r "$f" ] && echo "$f = $(cat $f 2>&1 | head -c 200)"; done >> $O/mid_custom_vals.txt 2>&1
cat /sys/devices/platform/odm/odm:mid_custom/of_node/compatible >> $O/mid_custom_vals.txt 2>&1
cat /proc/tty/driver/serial > $O/tty_driver_serial.txt 2>&1
stty -F /dev/ttyS1 -a > $O/stty_ttyS1.txt 2>&1
cat /proc/1484/stat > $O/p1484_stat.txt
for p in /proc/[0-9]*; do pid=${p#/proc/}; c=$(tr '\0' ' ' < $p/cmdline 2>/dev/null|head -c 100); case "$c" in *pservice*|*rp.*|*retro*|*rs*map*) echo "$pid $c"; ls -l $p/fd 2>/dev/null | grep -v -E '\.jar|\.apk|null'; grep -E '\.so' $p/maps | awk '{print $6}' | sort -u | grep -v -E '^/apex|/system/lib64/(android|lib(android|media|hwui|gui|audio|camera|codec|EGL|GLES))';; esac; done > $O/rp_procs.txt 2>&1
ls -la /system/bin/pservice > $O/pservice.txt 2>&1; strings /system/bin/pservice 2>/dev/null | head -300 >> $O/pservice.txt || toybox strings /system/bin/pservice | head -300 >> $O/pservice.txt
pm path com.rp.mapping > $O/pm.txt 2>&1; dumpsys package com.rp.mapping | head -60 >> $O/pm.txt 2>&1
cat /sys/class/input/input3/id/* /sys/class/input/input3/name > $O/input3.txt 2>&1
cd $O && tar -cf /data/local/tmp/snap2.tar . && chmod 644 /data/local/tmp/snap2.tar; echo OK
