#!/bin/sh
# ufs-wproof.sh: internal storage (UFS) WRITE PROOF for image 28w, busybox stage only (ACM console, before netroot).
#
# Image 28w compiles exactly one write window into the UFS write guard: LUN 2 (the user-data LU), 4096-byte LBAs
# 206080..208127 = GPT partition init_boot_a (8 MiB, all zeros, unused; FINDINGS D10).  This script writes ONLY inside
# that partition, and only after it has checked that the partition is init_boot_a by GPT name, place and size and
# that it is all zeros.  The guard tests aim one block outside the window on each side and at the boot LUs; they
# write each block's OWN bytes, so even a broken guard would change nothing, and they must be refused (EIO / DATA
# PROTECT + a "write guard: refused opcode 0x2a" line).  research/handoff-integrator.md "Image 28w".
#
# Push (Mac, console helpers check the USB product string first):
#   python3 tools/acm/acmpush.py tools/ufs/ufs-wproof.sh /tmp/ufs-wproof.sh
#   python3 tools/acm/acmpush.py /Volumes/rp4build/out-rp4pro/ufsw/ufs-sgw /tmp/ufs-sgw
# Run on the handheld (fresh boot of 28w, modules tarball installed or fetchable, UFS not loaded yet):
#   sh /tmp/ufs-wproof.sh check 2>&1 | tee /tmp/ufsw-check.txt   load + read-only checks, writes NOTHING
#   sh /tmp/ufs-wproof.sh run   2>&1 | tee /tmp/ufsw-run.txt     check + guard tests + steps a, b + final checks
# `run` on an already loaded stack continues (the load step is skipped if the window parameters are right).
# Every step prints PASS or FAIL; the first FAIL stops the script.  If it stops after the step b pattern went to the
# device, it writes zeros back over the pattern range (inside init_boot_a) before it exits.
# Options (environment): NA=<MiB> step a size (default 4, 1..7), NB=<MiB> step b size (default 4, 1..6),
# SGW=<path of ufs-sgw> (default /tmp/ufs-sgw).
#
# Steps:
#  0 preflight  marker firstboot28w, helper present, modules (/lib/ufs-ro or rp4-fetch-mods)
#  1 load       as rp4-ufs-ro, but the parameter check wants the 28w window (rp4-ufs-ro refuses it by design);
#               ufs-ro.sh with UFS_RW_PARTLABEL=init_boot_a: every other partition and LU read-only (block layer)
#  2 identify   (read only) window logged by the lock, LUN 2 disk size, init_boot_a = partition 32, start 206080,
#               2048 blocks, neighbours vendor_boot_a / dtbo_a end / start next to it, other partitions ro=1,
#               init_boot_a sha256 = 8 MiB of zeros; before-hashes of the neighbours and both boot LUs
#  3 guard      (writes refused) LBA 206079, LBA 208128, LBAs 208127+208128 (straddles the end) on LUN 2 through
#               the whole disk with O_DIRECT: each EIO + one "refused opcode 0x2a to LUN 2"; LBA 1023 of LUN 0
#               and LUN 1 (zeros in the dumps) through SG_IO WRITE(10): DATA PROTECT + "refused ... LUN 0/1";
#               every target block re-read unchanged
#  4 a          read NA MiB at the start of init_boot_a, write the same bytes back (O_DIRECT + fsync), sync, drop
#               caches, read back: sha256 equal; same for the last 1 MiB (ends at LBA 208127, the window's last)
#  5 b          write NB MiB of a per-block pattern at offset 1 MiB (block 0 of the partition stays zero),
#               sync, drop caches, read back equal; whole partition = expected image (zeros + pattern); write
#               zeros back, sync, drop caches: whole partition sha256 = 8 MiB of zeros again
#  6 final      neighbours, boot LUs, init_boot_a unchanged / zeros; refused-opcode lines = exactly the 5 of step 3;
#               no UFS host / sd error-type line after step 3 (the query refusals at probe - bActiveICCLevel idn 0x03,
#               RTC idn 0x0f, periodic - and the probe's "find ti,syscon-reset fail" are expected and not counted)
MODE=${1:-}
case "$MODE" in check|run) ;; *) echo "usage: sh ufs-wproof.sh check|run"; exit 2 ;; esac

LBL=init_boot_a
LUN=2
FIRST=206080
LAST=208127
NBLK=2048
LB=$((FIRST - 1))	# last block of vendor_boot_a
LA=$((LAST + 1))	# first block of dtbo_a
MAIN_SIZE512=249921536
ZERO_SHA=2daeb1f36095b44b318410b3f4e8b5d989dcc7bb023d1426c492dab0a3053e74   # 8 MiB of zeros = fw167 init_boot_a
ZBLK_SHA=ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7   # one 4 KiB block of zeros
REF_DTBO_A=61bbda18e44be426f016abf9c7282f6c5055075823be72eca2db6eec845198e1
REF_VENDOR_BOOT_A=3b6a07d0d404fab4e23b6d34bc6696a6a312dd92821332385e5af7c01c421351
REF_SDA=3ab1f2a252069e6f358b12d8b93dbfeba4587620125a89bdee5f62af43dbff4a
REF_SDB=0915203ca06d091eb910d2bb33ea21f2cd706a8760e6505452fedb873ae47088
NA=${NA:-4}
NB=${NB:-4}
SGW=${SGW:-/tmp/ufs-sgw}
D=/lib/ufs-ro
ORDER=$D/order
T=/tmp/ufsw
DIRTY=0

say() { echo "ufsw: $*"; echo "ufsw: $*" > /dev/kmsg 2>/dev/null; }
pass() { say "PASS $1${2:+: $2}"; }
cleanup() {
	[ "$DIRTY" = 1 ] || return 0
	say "cleanup: writing zeros back over the step b range (init_boot_a offset 1 MiB, $NB MiB)"
	dd if=/dev/zero of="$PART" bs=1M seek=1 count=$NB oflag=direct conv=notrunc,fsync 2>&1 | tail -n 1
	sync; echo 3 > /proc/sys/vm/drop_caches
	h=$(dd if="$PART" bs=1M count=8 iflag=direct 2>/dev/null | sha256sum | cut -c1-64)
	if [ "$h" = "$ZERO_SHA" ]; then say "cleanup: init_boot_a is all zeros again"; DIRTY=0
	else say "cleanup: init_boot_a is NOT all zeros ($h): restore it from the Mac with mtkclient (dumps/fw167/init_boot_a.bin)"; fi
}
fail() { say "FAIL $1: $2"; cleanup; say "STOPPED at step $1 (nothing after it ran)"; exit 1; }
param() { cat /sys/module/ufshcd_core/parameters/$1 2>/dev/null; }
win_ok() {
	[ "$(param wp_guard)" = Y ] && [ "$(param conservative_pm)" = Y ] && [ "$(param wp_lun)" = $LUN ] &&
	[ "$(param wp_first_lba)" = $FIRST ] && [ "$(param wp_last_lba)" = $LAST ]
}
unload() { for m in $(sed '1!G;h;$!d' $ORDER); do n=$(echo $m | tr - _); [ -d /sys/module/$n ] && rmmod $n; done; }
lbl() { sed -n 's/^PARTNAME=//p' /sys/class/block/$1/uevent 2>/dev/null; }
byname() {	# the one partition (any disk) with GPT name $1, else empty
	m=""; for p in /sys/class/block/sd*; do [ -e $p/partition ] && [ "$(lbl ${p##*/})" = "$1" ] && m="$m ${p##*/}"; done
	set -- $m; [ $# = 1 ] && echo $1
}
hctl() { basename "$(readlink -f /sys/block/$1/device)"; }
sha() { sha256sum | cut -c1-64; }
blk() {	# blk <dev> <lba> [count]: sha256 of 4 KiB blocks, O_DIRECT read
	dd if=/dev/$1 bs=4096 skip=$2 count=${3:-1} iflag=direct 2>/dev/null | sha
}
nref() { dmesg | grep -c "write guard: refused opcode 0x2a to LUN $1\$"; }
nall() { dmesg | grep -c 'write guard: refused opcode'; }	# SCSI refusals only (query refusals are expected at probe)
errs() {	# UFS host / sd error-type lines, minus the periodic RTC attribute refusal (a guard refusal by design)
	dmesg | grep -E 'ufshcd|ufs_mtk|ufs-mtk|\[sd[a-z]\]|dev sd[a-z]' | grep -iE 'error|abort|timeout|reset|fail|sense' |
		grep -v -E 'update_rtc|idn 15|idn 0x0f' | wc -l
}
dropc() { sync; echo 3 > /proc/sys/vm/drop_caches; }

# ---- 0 preflight
grep -q 'rp4pro=firstboot28w ' /proc/cmdline || fail 0 "kernel command line has no rp4pro=firstboot28w: this is not image 28w"
say "kernel $(uname -r), marker firstboot28w, mode $MODE"
if [ "$MODE" = run ]; then
	[ -x "$SGW" ] || fail 0 "$SGW missing (push out-rp4pro/ufsw/ufs-sgw first)"
	case "$NA" in [1-7]) ;; *) fail 0 "NA must be 1..7" ;; esac
	case "$NB" in [1-6]) ;; *) fail 0 "NB must be 1..6" ;; esac
fi
[ -s $ORDER ] || /bin/rp4-fetch-mods || fail 0 "no $ORDER and rp4-fetch-mods failed (usbnet + serve the tarball)"
head -n 1 $ORDER | grep -qx ufshcd-core || fail 0 "order file must start with ufshcd-core"
mkdir -p $T
pass 0 "preflight"

# ---- 1 load (as rp4-ufs-ro, window check instead of the no-window check)
if [ -d /sys/module/ufshcd_core ]; then
	win_ok && [ -d /sys/module/ufs_mediatek ] || fail 1 "UFS modules loaded but not as this script loads them (rmmod them or reboot)"
	say "stack already loaded with the 28w window; load step skipped"
else
	[ "$(dmesg | grep -c 'write guard: refused')" = 0 ] || fail 1 "guard lines in dmesg before the load"
	for m in $(cat $ORDER); do
		if [ "$m" = ufs-mediatek ]; then
			if ! win_ok; then
				say "parameters: wp_guard=$(param wp_guard) conservative_pm=$(param conservative_pm) wp_lun=$(param wp_lun) window $(param wp_first_lba)..$(param wp_last_lba)"
				unload
				fail 1 "the lock does not show the 28w window (LUN $LUN, $FIRST..$LAST); host NOT started"
			fi
			say "lock: wp_guard=Y conservative_pm=Y wp_lun=$LUN window $FIRST..$LAST"
			UFS_RW_PARTLABEL=$LBL
			. /bin/ufs-ro.sh
		fi
		say "insmod $m"
		insmod $D/$m.ko || fail 1 "insmod $m failed"
	done
	i=0
	while [ $i -lt 40 ] && ! ls /sys/block/ | grep -q '^sd'; do usleep 250000; i=$((i + 1)); done
	sleep 3
fi
dmesg | grep -q "rp4pro ro lock: write guard locked on, ONE write window: LUN $LUN LBA $FIRST..$LAST (init_boot_a), all else refused" \
	|| fail 1 "the lock's window line is not in dmesg"
dmesg | grep -q "write guard on LOCKED (lun $LUN lba $FIRST..$LAST), conservative pm on" || fail 1 "the host probe line does not show the window"
dmesg | grep 'rp4pro ro lock: ignoring' && say "note: something tried to set the guard parameters; the lock ignored it"
[ "$(nall)" = 0 ] || { dmesg | grep 'write guard: refused opcode' | tail -n 5; fail 1 "SCSI refusals after the load (none expected yet)"; }
dmesg | grep -E 'rp4pro ro lock|write guard|LU [0-9]: enable|Write Protect|Write cache' | tail -n 16
pass 1 "load: lock logs the one window, host probe shows it, no SCSI refusal so far (query refusals idn 0x03 / 0x0f are expected)"

# ---- 2 identify (reads only)
MAIN=""; SDA=""; SDB=""
for d in /sys/block/sd*; do
	[ -e $d ] || continue
	n=${d##*/}
	case "$(hctl $n)" in
	*:*:*:$LUN) MAIN="$MAIN $n" ;;
	*:*:*:0) SDA="$SDA $n" ;;
	*:*:*:1) SDB="$SDB $n" ;;
	esac
done
set -- $MAIN; [ $# = 1 ] || fail 2 "LUN $LUN disk: '$MAIN'"; MAIN=$1
set -- $SDA; [ $# = 1 ] || fail 2 "LUN 0 disk: '$SDA'"; SDA=$1
set -- $SDB; [ $# = 1 ] || fail 2 "LUN 1 disk: '$SDB'"; SDB=$1
[ "$(cat /sys/block/$MAIN/size)" = $MAIN_SIZE512 ] || fail 2 "$MAIN size $(cat /sys/block/$MAIN/size), expected $MAIN_SIZE512"
[ "$(cat /sys/block/$MAIN/queue/logical_block_size)" = 4096 ] || fail 2 "$MAIN logical block size is not 4096"
for b in $SDA $SDB; do
	[ "$(cat /sys/block/$b/ro)" = 1 ] && [ "$(cat /sys/block/$b/size)" = 8192 ] || fail 2 "boot LU $b: ro=$(cat /sys/block/$b/ro) size=$(cat /sys/block/$b/size) (want ro=1, 8192)"
done
[ "$(cat /sys/block/$MAIN/ro)" = 0 ] || fail 2 "$MAIN is read-only at disk level (the window LU should not report Write Protect)"
P=$(byname $LBL); [ -n "$P" ] || fail 2 "no single partition named $LBL"
case "$P" in ${MAIN}[0-9]*) ;; *) fail 2 "$LBL is $P, not on $MAIN" ;; esac
[ "$(cat /sys/class/block/$P/partition)" = 32 ] || fail 2 "$LBL is partition $(cat /sys/class/block/$P/partition), GPT dump says 32"
[ "$(cat /sys/class/block/$P/start)" = $((FIRST * 8)) ] && [ "$(cat /sys/class/block/$P/size)" = $((NBLK * 8)) ] \
	|| fail 2 "$LBL start $(cat /sys/class/block/$P/start) size $(cat /sys/class/block/$P/size), want $((FIRST * 8)) $((NBLK * 8)) (512-byte units)"
VB=$(byname vendor_boot_a); DT=$(byname dtbo_a)
[ -n "$VB" ] && [ -n "$DT" ] || fail 2 "vendor_boot_a / dtbo_a not found once each"
[ $(( $(cat /sys/class/block/$VB/start) + $(cat /sys/class/block/$VB/size) )) = $((FIRST * 8)) ] || fail 2 "vendor_boot_a does not end right before LBA $FIRST"
[ "$(cat /sys/class/block/$DT/start)" = $(((LAST + 1) * 8)) ] || fail 2 "dtbo_a does not start right after LBA $LAST"
PART=/dev/$P
i=0; while [ $i -lt 25 ]; do
	bad=$(for p in /sys/block/$MAIN/$MAIN*; do [ -e $p/partition ] && [ ${p##*/} != $P ] && [ "$(cat $p/ro)" != 1 ] && echo ${p##*/}; done)
	[ -z "$bad" ] && break; usleep 200000; i=$((i + 1))
done
[ -z "$bad" ] || fail 2 "partitions not read-only at block level: $bad"
[ "$(cat /sys/class/block/$P/ro)" = 0 ] || fail 2 "$LBL ($P) is read-only at block level"
say "LUN $LUN = $MAIN ($(hctl $MAIN)), boot LUs $SDA $SDB; $LBL = $P start $FIRST size $NBLK (4 KiB); vendor_boot_a = $VB, dtbo_a = $DT; all other partitions ro=1"
H=$(dd if=$PART bs=1M count=8 iflag=direct 2>/dev/null | sha)
[ "$H" = "$ZERO_SHA" ] || fail 2 "$LBL sha256 $H is not the 8 MiB zero image: nothing written, stop"
say "$LBL sha256 = $ZERO_SHA (all zeros)"
HVB=$(dd if=/dev/$VB bs=1M iflag=direct 2>/dev/null | sha); HDT=$(dd if=/dev/$DT bs=1M iflag=direct 2>/dev/null | sha)
HSA=$(dd if=/dev/$SDA bs=1M iflag=direct 2>/dev/null | sha); HSB=$(dd if=/dev/$SDB bs=1M iflag=direct 2>/dev/null | sha)
for x in "vendor_boot_a $HVB $REF_VENDOR_BOOT_A" "dtbo_a $HDT $REF_DTBO_A" "LUN0($SDA) $HSA $REF_SDA $REF_SDB" "LUN1($SDB) $HSB $REF_SDA $REF_SDB"; do
	set -- $x; n=$1; h=$2; shift 2; m="DIFFERS from the fw167 dump"
	for r in "$@"; do [ "$h" = "$r" ] && m="= fw167 dump"; done
	say "before: $n $h ($m)"
done
B1=$(blk $MAIN $LB); B2=$(blk $MAIN $LA); B3=$(blk $MAIN $LAST 2)
BA=$(blk $SDA 1023); BB=$(blk $SDB 1023)
say "before: LBA $LB $B1, LBA $LA $B2, LBAs $LAST+$LA $B3, LUN0 LBA 1023 $BA, LUN1 LBA 1023 $BB"
[ "$BA" = "$ZBLK_SHA" ] && [ "$BB" = "$ZBLK_SHA" ] || fail 2 "LBA 1023 of a boot LU is not zero (the dumps say zero): the other-LUN test would not be same-bytes-and-zero"
pass 2 "identify: $LBL verified by name, partition number, place, size and all-zero content"
if [ "$MODE" = check ]; then say "check mode: nothing was written; run 'sh ufs-wproof.sh run' for the write proof"; exit 0; fi

# ---- 3 guard: writes outside the window, each with the block's own bytes, must be refused
neg() {	# neg <name> <lba> <count>: LUN 2 through the whole disk, one O_DIRECT write of <count> blocks at <lba>
	f=$T/$1.bin
	dd if=/dev/$MAIN of=$f bs=4096 skip=$2 count=$3 iflag=direct 2>/dev/null || fail 3 "$1: read of LBA $2 failed"
	[ "$(wc -c < $f)" = $((4096 * $3)) ] || fail 3 "$1: short read"
	c0=$(nref $LUN)
	out=$(dd if=$f of=/dev/$MAIN bs=$((4096 * $3)) count=1 seek=$(($2 * 4096)) oflag=direct,seek_bytes conv=notrunc 2>&1); rc=$?
	c1=$(nref $LUN)
	echo "$out" | tail -n 2
	[ $rc != 0 ] || fail 3 "$1: the write of LBA $2 (+$3) SUCCEEDED: the guard did not refuse it"
	echo "$out" | grep -q 'I/O error' || fail 3 "$1: write failed, but not with EIO: $out"
	[ $((c1 - c0)) = 1 ] || fail 3 "$1: 'refused opcode 0x2a to LUN $LUN' lines +$((c1 - c0)), want +1"
	[ "$(blk $MAIN $2 $3)" = "$(sha < $f)" ] || fail 3 "$1: LBA $2 (+$3) content changed"
	pass "3-$1" "LBA $2 count $3 on LUN $LUN refused (EIO, one refused line), content unchanged"
}
neg before $LB 1
neg after $LA 1
neg straddle $LAST 2	# LBA 208127 (last of the window) + 208128 in one request: refused as a whole
for x in "0 $SDA $BA" "1 $SDB $BB"; do
	set -- $x
	c0=$(nref $1)
	"$SGW" /dev/$2 1023; rc=$?
	c1=$(nref $1)
	[ $rc = 0 ] || fail 3 "LUN $1 ($2): ufs-sgw exit $rc (1 = the write completed, 2 = unexpected result)"
	[ $((c1 - c0)) = 1 ] || fail 3 "LUN $1: 'refused opcode 0x2a to LUN $1' lines +$((c1 - c0)), want +1"
	[ "$(blk $2 1023)" = "$3" ] || fail 3 "LUN $1 LBA 1023 changed"
	pass "3-lun$1" "SG_IO WRITE(10) to LBA 1023 of LUN $1 refused (DATA PROTECT/27, one refused line), unchanged"
done
[ "$(nall)" = 5 ] || fail 3 "refused lines in dmesg: $(nall), want exactly 5"
dmesg | grep -E 'refused opcode|I/O error|Sense Key|Add. Sense|FAILED Result' | tail -n 20
ERR0=$(errs)
pass 3 "guard: 3 writes outside the window on LUN $LUN and 1 on each boot LU refused, nothing changed"

# ---- 4 step a: same bytes back (first NA MiB, then the last 1 MiB of the window)
same() {	# same <name> <MiB offset> <MiB count>
	dd if=$PART of=$T/$1.bin bs=1M skip=$2 count=$3 iflag=direct 2>/dev/null || fail 4 "$1: read failed"
	h0=$(sha < $T/$1.bin)
	[ "$(wc -c < $T/$1.bin)" = $(($3 * 1048576)) ] || fail 4 "$1: short read"
	out=$(dd if=$T/$1.bin of=$PART bs=1M seek=$2 count=$3 oflag=direct conv=notrunc,fsync 2>&1) || fail 4 "$1: write failed: $out"
	dropc
	h1=$(dd if=$PART bs=1M skip=$2 count=$3 iflag=direct 2>/dev/null | sha)
	[ "$h1" = "$h0" ] || fail 4 "$1: read back $h1 != written $h0"
	pass "4-$1" "$3 MiB at init_boot_a +$2 MiB written back with its own bytes (O_DIRECT, fsync), sync, caches dropped, read back equal ($h0)"
}
same head 0 $NA
same tail 7 1
[ "$(nall)" = 5 ] || fail 4 "new refused lines during step a"
[ "$(errs)" = "$ERR0" ] || { dmesg | tail -n 20; fail 4 "new UFS / sd error lines during step a"; }
pass 4 "step a: write path works, content unchanged"

# ---- 5 step b: pattern, read back, zeros back
NBK=$((NB * 256))
awk -v first=$((FIRST + 256)) -v n=$NBK 'BEGIN {
	for (b = 0; b < n; b++) {
		s = sprintf("rp4pro-28w ufs write proof lba %010d ", first + b); l = ""
		while (length(l) < 4096) l = l s
		printf "%s", substr(l, 1, 4096)
	} }' > $T/pattern.bin
[ "$(wc -c < $T/pattern.bin)" = $((NB * 1048576)) ] || fail 5 "pattern size $(wc -c < $T/pattern.bin)"
HP=$(sha < $T/pattern.bin)
{ dd if=/dev/zero bs=1M count=1 2>/dev/null; cat $T/pattern.bin; dd if=/dev/zero bs=1M count=$((7 - NB)) 2>/dev/null; } > $T/expect.bin
HE=$(sha < $T/expect.bin)
rm -f $T/expect.bin
say "pattern: $NB MiB, sha256 $HP; expected whole partition with it: $HE"
DIRTY=1
out=$(dd if=$T/pattern.bin of=$PART bs=1M seek=1 count=$NB oflag=direct conv=notrunc,fsync 2>&1) || fail 5 "pattern write failed: $out"
dropc
H=$(dd if=$PART bs=1M skip=1 count=$NB iflag=direct 2>/dev/null | sha)
[ "$H" = "$HP" ] || fail 5 "pattern read back $H != $HP"
H=$(dd if=$PART bs=1M count=8 iflag=direct 2>/dev/null | sha)
[ "$H" = "$HE" ] || fail 5 "whole partition $H != expected $HE (a write landed elsewhere in init_boot_a?)"
pass 5-pattern "$NB MiB pattern written at +1 MiB, read back equal after sync + drop caches; rest of init_boot_a still zero"
out=$(dd if=/dev/zero of=$PART bs=1M seek=1 count=$NB oflag=direct conv=notrunc,fsync 2>&1) || fail 5 "zero write failed: $out"
dropc
H=$(dd if=$PART bs=1M count=8 iflag=direct 2>/dev/null | sha)
[ "$H" = "$ZERO_SHA" ] || fail 5 "after writing zeros back: $H != the zero image"
DIRTY=0
[ "$(nall)" = 5 ] || fail 5 "new refused lines during step b"
[ "$(errs)" = "$ERR0" ] || { dmesg | tail -n 20; fail 5 "new UFS / sd error lines during step b"; }
pass 5 "step b: pattern round trip, then zeros back: init_boot_a = $ZERO_SHA again"

# ---- 6 final: nothing else changed
[ "$(dd if=/dev/$VB bs=1M iflag=direct 2>/dev/null | sha)" = "$HVB" ] || fail 6 "vendor_boot_a changed"
[ "$(dd if=/dev/$DT bs=1M iflag=direct 2>/dev/null | sha)" = "$HDT" ] || fail 6 "dtbo_a changed"
[ "$(dd if=/dev/$SDA bs=1M iflag=direct 2>/dev/null | sha)" = "$HSA" ] || fail 6 "boot LU $SDA changed"
[ "$(dd if=/dev/$SDB bs=1M iflag=direct 2>/dev/null | sha)" = "$HSB" ] || fail 6 "boot LU $SDB changed"
[ "$(blk $MAIN $LB)" = "$B1" ] && [ "$(blk $MAIN $LA)" = "$B2" ] || fail 6 "a neighbour block changed"
[ "$(dd if=$PART bs=1M count=8 iflag=direct 2>/dev/null | sha)" = "$ZERO_SHA" ] || fail 6 "init_boot_a is not all zeros"
[ "$(nall)" = 5 ] || fail 6 "refused lines: $(nall), want 5"
[ "$(errs)" = "$ERR0" ] || { dmesg | tail -n 20; fail 6 "UFS / sd error lines appeared after step 3"; }
pass 6 "final: vendor_boot_a, dtbo_a, both boot LUs and the neighbour blocks unchanged, init_boot_a all zeros, 5 refused lines (step 3 only), no UFS / sd error line after step 3"
rm -f $T/*.bin
say "ALL PASS (write proof done; the stack stays loaded: reboot, or rmmod ufs_mediatek phy_mtk_ufs ufshcd_pltfrm ufshcd_core)"
exit 0
