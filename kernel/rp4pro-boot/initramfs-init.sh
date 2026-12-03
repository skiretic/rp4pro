#!/bin/busybox sh
# Retroid Pocket 4 Pro - first-boot initramfs /init (busybox, static).
# Mounts the pseudo filesystems, prints a banner and some checks to the panel
# (tty1 = what fbcon shows), starts a USB ACM gadget with a shell on ttyGS0 if
# a UDC exists, then hands PID 1 to busybox init (respawns the shells and never
# exits: init exiting panics the kernel).

/bin/busybox mkdir -p /bin /sbin /usr/bin /usr/sbin /proc /sys /dev /tmp /run /etc
/bin/busybox --install -s

mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev 2>/dev/null
mkdir -p /dev/pts /sys/kernel/config /sys/fs/pstore /sys/kernel/debug
mount -t devpts devpts /dev/pts
mount -t configfs configfs /sys/kernel/config 2>/dev/null
mount -t pstore pstore /sys/fs/pstore 2>/dev/null
mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null
mount -t tmpfs tmpfs /tmp

OUT=/dev/tty1
[ -c $OUT ] || OUT=/dev/console
LOG=/tmp/firstboot.txt

say() {
	echo "$*" >> $LOG
	echo "$*" > $OUT
	echo "rp4pro-init: $*" > /dev/kmsg 2>/dev/null
}

# keep the kernel from blanking the console
echo -ne '\033[9;0]\033[14;0]' > $OUT 2>/dev/null

say "=================================================="
say " Retroid Pocket 4 Pro - mainline first boot"
say "=================================================="
say "$(uname -a)"
say "cmdline: $(cat /proc/cmdline)"
say "fb: $(cat /proc/fb 2>/dev/null | tr '\n' ' ')"
say "mem: $(grep MemTotal /proc/meminfo)"
say "cpus online: $(cat /sys/devices/system/cpu/online)"
say "pstore (previous boot): $(ls /sys/fs/pstore 2>/dev/null | tr '\n' ' ')"
dmesg | grep -E '\[mtk-fb\]|simple-framebuffer|simplefb|ramoops|gamepad|retroid|mtu3|udc' \
	| tail -n 20 > /tmp/dmesg-key.txt
say "--- key dmesg lines ---"
while read -r l; do say "$l"; done < /tmp/dmesg-key.txt

say "--- /proc/bus/input/devices ---"
cat /proc/bus/input/devices > /tmp/input.txt
grep -E '^N:|^H:' /tmp/input.txt > /tmp/input-short.txt
while read -r l; do say "$l"; done < /tmp/input-short.txt

# gamepad: find its event node and show 5 s of raw events
EV=$(awk '/^N: Name="Retroid Pocket Controller"/{f=1} f&&/^H:/{for(i=1;i<=NF;i++) if($i ~ /^event/) {print $i; exit}}' /tmp/input.txt)
if [ -n "$EV" ]; then
	say "gamepad on /dev/input/$EV - press buttons / move sticks (5 s)"
	timeout 5 cat /dev/input/$EV > /tmp/pad.bin 2>/dev/null
	N=$(wc -c < /tmp/pad.bin)
	say "gamepad: $N bytes of events ($((N / 24)) input_event records)"
	hexdump -C /tmp/pad.bin | head -n 8 > /tmp/pad.txt
	while read -r l; do say "$l"; done < /tmp/pad.txt
else
	say "gamepad: no 'Retroid Pocket Controller' input device"
fi

# USB ACM gadget with a shell on ttyGS0
UDC=""
i=0
while [ $i -lt 10 ]; do
	UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
	[ -n "$UDC" ] && break
	sleep 1
	i=$((i + 1))
done
if [ -n "$UDC" ] && [ -d /sys/kernel/config/usb_gadget ]; then
	G=/sys/kernel/config/usb_gadget/rp4
	mkdir -p $G
	echo 0x1d6b > $G/idVendor	# Linux Foundation
	echo 0x0104 > $G/idProduct	# Multifunction Composite Gadget
	echo 0x0100 > $G/bcdDevice
	echo 0x0200 > $G/bcdUSB
	mkdir -p $G/strings/0x409
	echo "rp4pro-firstboot" > $G/strings/0x409/serialnumber
	echo "Retroid" > $G/strings/0x409/manufacturer
	echo "RP4 Pro mainline console" > $G/strings/0x409/product
	mkdir -p $G/configs/c.1/strings/0x409
	echo "ACM" > $G/configs/c.1/strings/0x409/configuration
	echo 250 > $G/configs/c.1/MaxPower
	mkdir -p $G/functions/acm.usb0
	ln -s $G/functions/acm.usb0 $G/configs/c.1/
	if echo "$UDC" > $G/UDC; then
		say "usb: ACM gadget bound to $UDC (host: /dev/ttyACM0 or cu.usbmodem*)"
	else
		say "usb: binding gadget to $UDC failed"
	fi
else
	say "usb: no UDC after 10 s (ls /sys/class/udc: '$(ls /sys/class/udc 2>/dev/null)')"
fi

say "shell: tty1 (no keyboard on the device) and ttyGS0 over USB"
say "back to Android: 'reboot' in a shell, or hold power ~10 s"
say "=================================================="

cp $LOG /dev/pmsg0 2>/dev/null

cat > /etc/inittab <<'TAB'
::sysinit:/bin/true
tty1::respawn:-/bin/sh
::respawn:/bin/gs-shell
TAB
cat > /bin/gs-shell <<'GS'
#!/bin/sh
# shell on the USB ACM port; wait until the node exists
while [ ! -c /dev/ttyGS0 ]; do sleep 2; done
exec setsid -c /bin/sh -l </dev/ttyGS0 >/dev/ttyGS0 2>&1
GS
chmod 755 /bin/gs-shell
echo 'export PS1="rp4pro# "; export PATH=/bin:/sbin:/usr/bin:/usr/sbin' > /etc/profile

exec /bin/busybox init

# not reached unless exec failed: PID 1 must never exit
say "exec busybox init failed; looping"
while :; do /bin/sh < $OUT > $OUT 2>&1; sleep 1; done
