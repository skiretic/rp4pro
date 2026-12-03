#!/bin/sh
# usbnet [ecm|ncm]  - add a USB network function next to ACM (default ecm).
# Run from the ACM shell it detaches first: rebinding the gadget drops the
# ACM session (getty respawns on ttyGS0 afterwards).  The worker rebinds as
# ACM+<fn> and waits 30 s for the host to configure the device; if the UDC
# never reaches "configured" it restores the image-4 ACM-only gadget.
# Device 10.55.0.1/24; udhcpd leases the host 10.55.0.2 (no router/dns).
if [ "$1" != "--worker" ]; then
	echo "usbnet: detaching; the ACM link drops now and comes back as ACM+${1:-ecm}"
	echo "usbnet: (or as ACM only after ~30 s if the host does not take it). log: dmesg | grep usbnet"
	setsid /bin/usbnet --worker "${1:-ecm}" < /dev/null > /dev/null 2>&1 &
	exit 0
fi
FN=${2:-ecm}
case "$FN" in ecm|ncm) ;; *) FN=ecm ;; esac
G=/sys/kernel/config/usb_gadget/rp4
UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
log() { echo "usbnet: $*" > /dev/kmsg 2>/dev/null; echo "usbnet: $*" > /dev/tty1 2>/dev/null; }
[ -n "$UDC" ] && [ -d $G ] || { log "no gadget/UDC"; exit 1; }
sleep 1	# let the caller's message reach the host
F=$G/functions/$FN.usb0

acm_only() {
	echo "" > $G/UDC 2>/dev/null
	for l in $G/configs/c.1/ecm.usb0 $G/configs/c.1/ncm.usb0; do
		[ -L $l ] && rm $l
	done
	echo 0x00 > $G/bDeviceClass; echo 0x00 > $G/bDeviceSubClass
	echo 0x00 > $G/bDeviceProtocol
	echo "ACM" > $G/configs/c.1/strings/0x409/configuration
	echo "$UDC" > $G/UDC
}

if ip addr show 2>/dev/null | grep -q 'inet 10.55.0.1/'; then
	log "already up"; exit 0
fi
echo "" > $G/UDC 2>/dev/null
if ! mkdir -p $F 2>/dev/null; then
	log "cannot create $FN function"; acm_only; exit 1
fi
echo 02:52:50:34:00:01 > $F/dev_addr 2>/dev/null
echo 02:52:50:34:00:02 > $F/host_addr 2>/dev/null
[ -L $G/configs/c.1/$FN.usb0 ] || ln -s $F $G/configs/c.1/
# composite with IADs
echo 0xEF > $G/bDeviceClass; echo 0x02 > $G/bDeviceSubClass
echo 0x01 > $G/bDeviceProtocol
echo "ACM+$(echo $FN | tr a-z A-Z)" > $G/configs/c.1/strings/0x409/configuration
if ! echo "$UDC" > $G/UDC; then
	log "bind ACM+$FN failed, back to ACM only"; acm_only; exit 1
fi
i=0
while [ $i -lt 30 ]; do
	[ "$(cat /sys/class/udc/$UDC/state 2>/dev/null)" = configured ] && break
	sleep 1; i=$((i + 1))
done
if [ "$(cat /sys/class/udc/$UDC/state 2>/dev/null)" != configured ]; then
	log "host did not configure ACM+$FN in 30 s (state $(cat /sys/class/udc/$UDC/state)), back to ACM only"
	acm_only; exit 1
fi
NIF=$(cat $F/ifname 2>/dev/null)
ip link set "$NIF" up && ip addr add 10.55.0.1/24 dev "$NIF" || {
	log "configured but $NIF setup failed (link kept)"; exit 1; }
cat > /etc/udhcpd.conf <<DH
start 10.55.0.2
end 10.55.0.2
interface $NIF
max_leases 1
lease_file /tmp/udhcpd.leases
option subnet 255.255.255.0
option lease 864000
DH
touch /tmp/udhcpd.leases
killall udhcpd 2>/dev/null
udhcpd /etc/udhcpd.conf
log "ACM+$FN configured by host; $NIF 10.55.0.1/24, udhcpd -> 10.55.0.2"
exit 0
