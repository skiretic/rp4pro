#!/bin/sh
# Read-only diagnostics for M23 (mediatek-drm swiotlb) and the panfrost js=1 timeout.
# Run as root in the Debian rootfs (or initramfs) on image 12 or 13. Writes nothing
# to hardware; only reads sysfs/debugfs/procfs and dmesg. Output to stdout.
#   sh dma-gpu-diag.sh > /tmp/dma-gpu-diag.txt
mount -t debugfs none /sys/kernel/debug 2>/dev/null
echo "== uname / cmdline"; uname -r; cat /proc/cmdline
echo "== swiotlb"
dmesg | grep -iE "swiotlb|software IO TLB" | head -5
for f in io_tlb_nslabs io_tlb_used io_tlb_used_hiwater; do
	[ -r /sys/kernel/debug/swiotlb/$f ] && echo "$f=$(cat /sys/kernel/debug/swiotlb/$f)"
done
echo "swiotlb-full lines: $(dmesg | grep -c 'swiotlb buffer is full')"
dmesg | grep 'swiotlb buffer is full' | tail -3
echo "== PRIME import refusals (image 13+)"
dmesg | grep -E "PRIME import refused|64-bit PRIME mapping" | head
echo "== DRAM above 4 GiB (System RAM ranges)"
grep -i "System RAM" /proc/iomem
echo "== CMA"
grep -iE "Cma(Total|Free)" /proc/meminfo; dmesg | grep -iE "cma: Reserved|CMA" | head -3
echo "== who uses swiotlb (devices with 32-bit masks, non-DRM)"
dmesg | grep -iE "DMA addr .* overflow|swiotlb" | grep -v mediatek-drm | head
echo "== panfrost timeouts / faults (full lines)"
dmesg | grep -iE "panfrost|13000000.mali" | grep -iE "timeout|timeout state|fault|reset|latency|Dump|soft-stop|error" | head -40
echo "== GPU interrupts"
grep -iE "mali|13000000|panfrost" /proc/interrupts
D=/sys/class/devfreq/13000000.mali
echo "== devfreq"
[ -d $D ] && { echo "cur=$(cat $D/cur_freq) min=$(cat $D/min_freq) max=$(cat $D/max_freq) gov=$(cat $D/governor)"; cat $D/trans_stat 2>/dev/null | tail -3; }
echo "== runtime PM"
for f in runtime_status runtime_usage runtime_active_time runtime_suspended_time autosuspend_delay_ms; do
	P=/sys/devices/platform/soc/13000000.mali/power/$f
	[ -r $P ] || P=$(ls -d /sys/devices/platform/*13000000.mali/power/$f 2>/dev/null | head -1)
	[ -n "$P" ] && [ -r "$P" ] && echo "$f=$(cat $P)"
done
echo "== devcoredump (after a timeout; read once, it is freed on read)"
for c in /sys/class/devcoredump/devcd*; do
	[ -e "$c/data" ] || continue
	echo "$c failing_device=$(readlink $c/failing_device)"
	cp $c/data /tmp/panfrost-coredump-$(basename $c).bin && echo "saved /tmp/panfrost-coredump-$(basename $c).bin"
done
echo "== clocks"
for c in mfgpll mfg_sel; do
	[ -r /sys/kernel/debug/clk/$c/clk_rate ] && echo "$c=$(cat /sys/kernel/debug/clk/$c/clk_rate) en=$(cat /sys/kernel/debug/clk/$c/clk_enable_count)"
done
echo "== thermal gpu zones"
for z in /sys/class/thermal/thermal_zone*; do
	case "$(cat $z/type)" in gpu*) echo "$(cat $z/type)=$(cat $z/temp)";; esac
done
echo "== end"
