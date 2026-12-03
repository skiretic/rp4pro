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

NETROOT_URL=http://10.55.0.2:8000/rootfs.squashfs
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
dmesg | grep -E '\[mtk-fb\]|simple-framebuffer|simplefb|simpledrm|\[drm\]|ramoops|gamepad|retroid|mtu3|udc|msdc|mmc|mt6360' \
	| tail -n 30 > /tmp/dmesg-key.txt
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
	# Image-4 gadget, unchanged: ACM only (image 5's ACM+NCM composite
	# never showed up on the Mac).  Network is an opt-in extra: usbnet.
	mkdir -p $G/configs/c.1/strings/0x409
	echo "ACM" > $G/configs/c.1/strings/0x409/configuration
	echo 250 > $G/configs/c.1/MaxPower
	mkdir -p $G/functions/acm.usb0
	ln -s $G/functions/acm.usb0 $G/configs/c.1/
	if echo "$UDC" > $G/UDC; then
		say "usb: ACM gadget bound to $UDC (host: /dev/ttyACM0 or cu.usbmodem*)"
		# runs 5/6: after LK fastboot -> Linux the Mac sometimes never
		# enumerates until a replug.  Re-pulse D+ (soft_connect) while the
		# UDC is not "configured": 8 s, then 8/16/32/64 s backoff.  In the
		# background so boot is not held up; each try goes to dmesg.
		(
			W=8; n=0
			while [ $n -lt 5 ]; do
				sleep $W
				st=$(cat /sys/class/udc/$UDC/state 2>/dev/null)
				[ "$st" = configured ] && { [ $n -gt 0 ] && echo "rp4pro-init: usb: configured after $n re-pulse(s)" > /dev/kmsg; exit 0; }
				n=$((n + 1))
				echo "rp4pro-init: usb: state '$st' after ${W} s, soft_connect re-pulse $n/5" > /dev/kmsg
				echo disconnect > /sys/class/udc/$UDC/soft_connect
				sleep 1
				echo connect > /sys/class/udc/$UDC/soft_connect
				[ $n -gt 1 ] && W=$((W * 2))
			done
			echo "rp4pro-init: usb: still '$(cat /sys/class/udc/$UDC/state)' after 5 re-pulses; replug the cable" > /dev/kmsg
		) < /dev/null > /dev/null 2>&1 &
	else
		say "usb: binding gadget to $UDC failed"
	fi
else
	say "usb: no UDC after 10 s (ls /sys/class/udc: '$(ls /sys/class/udc 2>/dev/null)')"
fi

say "shell: tty1 (no keyboard on the device) and ttyGS0 over USB"
say "back to Android: 'reboot' in a shell, or hold power ~10 s"
say "=================================================="

# --- microSD: mount partition 1 READ-ONLY at /mnt/sd (never written)
mkdir -p /mnt/sd
SD=""
i=0
while [ $i -lt 10 ]; do
	for b in /sys/block/mmcblk*; do
		[ -e "$b" ] && [ -e "$b/${b##*/}p1" ] && SD=/dev/${b##*/}p1
	done
	[ -n "$SD" ] && break
	sleep 1
	i=$((i + 1))
done
if [ -n "$SD" ]; then
	if mount -t exfat -o ro "$SD" /mnt/sd 2>/dev/null || \
	   mount -t vfat -o ro "$SD" /mnt/sd 2>/dev/null || \
	   mount -o ro "$SD" /mnt/sd 2>/dev/null; then
		say "sd: $SD mounted read-only on /mnt/sd ($(df -h /mnt/sd | tail -n 1))"
	else
		say "sd: $SD present but mount failed"
	fi
else
	say "sd: no mmcblk*p1 after 10 s"
fi

say "reboot to LK fastboot: reboot-bootloader   recovery: reboot-recovery"
say "USB network (opt-in, auto-reverts to ACM-only): usbnet [ecm|ncm]"
say "rootfs over USB: netroot [url]  (default $NETROOT_URL; runs usbnet first)"
say "console rotation: echo N > /sys/class/graphics/fbcon/rotate_all (0-3)"

# --- diagnostics that survive a warm reboot (stock Android:
#     /sys/fs/pstore/pmsg-ramoops-0).  pmsg is a 64 KiB ring: write one
#     report now and a fresh one 20 s later (the later one wins).
cat > /bin/rp4-diag <<'DIAG'
#!/bin/sh
# usage: rp4-diag TAG  -> writes /tmp/diag-TAG.txt and copies it to /dev/pmsg0
T=/tmp/diag-$1.txt
{
	echo "=== rp4pro diag $1 uptime $(cut -d' ' -f1 /proc/uptime)"
	cat /tmp/firstboot.txt 2>/dev/null
	echo "--- cmdline"; cat /proc/cmdline
	echo "--- fb"; cat /proc/fb; ls /sys/class/graphics 2>/dev/null | tr '\n' ' '; echo
	for f in name virtual_size stride; do echo "fb0 $f: $(cat /sys/class/graphics/fb0/$f 2>/dev/null)"; done
	echo "--- dmesg tail"
	dmesg | tail -c 40000
} > $T 2>&1
cat $T > /dev/pmsg0 2>/dev/null
DIAG
chmod 755 /bin/rp4-diag
/bin/rp4-diag init
( sleep 20; /bin/rp4-diag t20 ) &

cat > /etc/inittab <<'TAB'
::sysinit:/bin/true
::restart:/bin/netroot-switch
tty1::respawn:-/bin/sh
TAB
# only when the ACM port exists: busybox init does not throttle respawns
[ -c /dev/ttyGS0 ] && \
	echo '::respawn:/sbin/getty -n -l /bin/gs-login -L 0 ttyGS0 vt100' >> /etc/inittab
# getty opens ttyGS0, makes it the controlling tty (one reader only) and
# execs gs-login, which ignores getty's arguments and starts a login shell.
cat > /bin/gs-login <<'GS'
#!/bin/sh
exec /bin/sh -l
GS
chmod 755 /bin/gs-login
echo 'export PS1="rp4pro# "; export PATH=/bin:/sbin:/usr/bin:/usr/sbin' > /etc/profile

# --- netroot auto-run: kernel cmdline rp4pro.netroot=1, or a flag file on
#     the SD card (/mnt/sd/rp4pro/netroot; a URL inside overrides the
#     default).  Default off; any failure falls through to busybox init.
# usbnet auto: SD flag file /mnt/sd/rp4pro/usbnet (first line: ecm or ncm).
if [ -f /mnt/sd/rp4pro/usbnet ] && [ ! -f /mnt/sd/rp4pro/netroot ]; then
	say "usbnet: auto (sdcard)"
	/bin/usbnet --worker "$(head -n 1 /mnt/sd/rp4pro/usbnet)"
fi
AUTO=""
grep -q 'rp4pro.netroot=1' /proc/cmdline && AUTO=cmdline
[ -f /mnt/sd/rp4pro/netroot ] && AUTO=sdcard
if [ -n "$AUTO" ]; then
	U=$(head -n 1 /mnt/sd/rp4pro/netroot 2>/dev/null)
	[ -n "$U" ] || U=$NETROOT_URL
	say "netroot: auto ($AUTO), usbnet then fetch $U (retry 60 s)"
	/bin/usbnet --worker "$(head -n 1 /mnt/sd/rp4pro/usbnet 2>/dev/null)"
	i=0
	while [ $i -lt 12 ]; do
		/bin/netroot --prepare "$U" && break
		sleep 5
		i=$((i + 1))
	done
	if [ -f /tmp/netroot-ready ]; then
		/bin/rp4-diag netroot
		exec /bin/netroot-switch
	fi
	say "netroot: auto failed, staying in the initramfs"
fi

exec /bin/busybox init

# not reached unless exec failed: PID 1 must never exit
say "exec busybox init failed; looping"
while :; do /bin/sh < $OUT > $OUT 2>&1; sleep 1; done
