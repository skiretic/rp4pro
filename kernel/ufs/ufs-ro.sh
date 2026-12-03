# rp4pro: UFS read-only step for the initramfs /init (busybox sh).
# Source it near the top of /init, after devtmpfs/sysfs are mounted and
# before anything opens /dev/sd*:   . /etc/ufs-ro.sh
#
# The kernel write guard (ufshcd_core.wp_guard, research/ufs-bringup.md)
# already refuses every write at the UFS host.  This step adds the block
# layer flag on top, so a mistake gives EROFS at once instead of I/O errors.
#
# UFS_RW_PARTLABEL (empty = stage 1): the one GPT partition left writable in
# stage 2.  Its disk then stays rw at disk level (a ro disk makes every
# partition ro) and every other partition of that disk is set ro.  All other
# disks (the boot LUs, sda/sdb on stock numbering) are always ro.
UFS_RW_PARTLABEL=${UFS_RW_PARTLABEL:-}

ufs_partname() {
	sed -n 's/^PARTNAME=//p' "/sys/class/block/$1/uevent" 2>/dev/null
}

ufs_setro_all() {
	for d in /sys/block/sd*; do
		[ -e "$d" ] || continue
		disk=${d##*/}
		keep=""
		if [ -n "$UFS_RW_PARTLABEL" ]; then
			for p in "$d"/"$disk"*; do
				[ -e "$p/partition" ] || continue
				[ "$(ufs_partname "${p##*/}")" = "$UFS_RW_PARTLABEL" ] && keep=${p##*/}
			done
		fi
		[ -z "$keep" ] && blockdev --setro "/dev/$disk"
		for p in "$d"/"$disk"*; do
			[ -e "$p/partition" ] || continue
			part=${p##*/}
			[ "$part" = "$keep" ] || blockdev --setro "/dev/$part"
		done
	done
}

# The UFS LUs show up asynchronously, after /init has started: sweep now and
# then every 0.2 s for 30 s, which covers probe + partition scan.
ufs_setro_all
( i=0; while [ $i -lt 150 ]; do usleep 200000; ufs_setro_all; i=$((i + 1)); done ) &
