#!/bin/bash
# run-mock.sh <case> (in the OrbStack VM, needs sudo): dry run of tools/ufs/ufs-wproof.sh against a mock handheld:
# fake /sys (UFS LUs 0/1/2, partitions 30-33 + 52 of the GPT dump), /dev backing files (boot LUs = the fw167 dumps
# sda.img/sdb.img, LUN 2 = a sparse file with vendor_boot_a.img and dtbo_a.img at their GPT places, init_boot_a
# zero), /proc/cmdline with firstboot28w (run by dash: busybox sh would run its own applets, not the mocks; the
# commands are the busybox applets through PATH), mock insmod/rmmod/dmesg/blockdev/dd (mockdd.py: the 28w guard), mock
# ufs-sgw.  Everything runs in a private mount namespace; nothing touches a real disk.  Cases:
#   pass       check, then run: must end "ALL PASS"
#   broken     the mock guard lets writes outside the window through: must FAIL at step 3
#   flip       the write path corrupts one byte of the pattern: must FAIL at step 5, cleanup must restore zeros
#   nonzero    init_boot_a holds one non-zero byte: must FAIL at step 2 (nothing written)
#   nowin      the module parameters show no window (image 28): must FAIL at step 1, host not started
#   wrongstart init_boot_a's sysfs start is one block off: must FAIL at step 2
#   errline    the first in-window write logs a UFS abort line: must FAIL at step 4
set -e
C=${1:-pass}
P=/Volumes/external2/rp4pro
D=$P/dumps/fw167-adb
BB=/Volumes/rp4build/out-rp4pro/initramfs-src/busybox
M=/var/tmp/ufswmock
sudo rm -rf $M; sudo mkdir -p $M; sudo chown $(id -u) $M
mkdir -p $M/bb $M/bin $M/sys $M/dev $M/libufs $M/tmpl
$BB --install -s $M/bb 2>/dev/null || for a in $($BB --list); do ln -sf $BB $M/bb/$a; done
cat > $M/bin/dd <<W
#!/bin/sh
exec /usr/bin/python3 -I $P/tools/ufs/mock/mockdd.py "\$@"
W
cat > $M/bin/dmesg <<W
#!/bin/sh
cat $M/dmesg.log
W
cat > $M/bin/blockdev <<'W'
#!/bin/sh
[ "$1" = --setro ] || exit 1
echo 1 > /sys/class/block/${2##*/}/ro
W
cat > $M/bin/rmmod <<'W'
#!/bin/sh
rm -rf /sys/module/$1
W
cat > $M/bin/insmod <<W
#!/bin/sh
L=$M/dmesg.log
case "\${1##*/}" in
ufshcd-core.ko)
	mkdir -p /sys/module/ufshcd_core/parameters; cd /sys/module/ufshcd_core/parameters
	echo Y > wp_guard; echo Y > conservative_pm
	if [ "\$MOCK_NOWIN" = 1 ]; then echo -1 > wp_lun; echo 0 > wp_first_lba; echo 0 > wp_last_lba
		echo "ufshcd_core: rp4pro ro lock: write guard locked on, no write window" >> \$L
	else echo 2 > wp_lun; echo 206080 > wp_first_lba; echo 208127 > wp_last_lba
		echo "ufshcd_core: rp4pro ro lock: write guard locked on, ONE write window: LUN 2 LBA 206080..208127 (init_boot_a), all else refused" >> \$L
	fi ;;
ufshcd-pltfrm.ko) mkdir -p /sys/module/ufshcd_pltfrm ;;
phy-mtk-ufs.ko) mkdir -p /sys/module/phy_mtk_ufs ;;
ufs-mediatek.ko)
	mkdir -p /sys/module/ufs_mediatek
	echo "ufshcd-mtk 11270000.ufshci: write guard on LOCKED (lun \$(cat /sys/module/ufshcd_core/parameters/wp_lun) lba \$(cat /sys/module/ufshcd_core/parameters/wp_first_lba)..\$(cat /sys/module/ufshcd_core/parameters/wp_last_lba)), conservative pm on, caps 0x0" >> \$L
	echo "ufshcd-mtk 11270000.ufshci: find ti,syscon-reset fail" >> \$L
	echo "ufshcd-mtk 11270000.ufshci: device reset done" >> \$L
	for n in 1 2 3; do echo "ufshcd-mtk 11270000.ufshci: write guard: refused query opcode 0x04 idn 0x03" >> \$L
		echo "ufshcd-mtk 11270000.ufshci: ufshcd_query_attr: opcode 0x04 for idn 3 failed, index 0, err = -1" >> \$L; done
	echo "ufshcd-mtk 11270000.ufshci: ufshcd_set_active_icc_lvl: Failed configuring bActiveICCLevel = 0 ret = -1" >> \$L
	echo "ufshcd-mtk 11270000.ufshci: write guard: refused query opcode 0x04 idn 0x0f" >> \$L
	echo "ufshcd-mtk 11270000.ufshci: ufshcd_update_rtc: Failed to update rtc -1" >> \$L
	for n in 0 1 2; do echo "ufshcd-mtk 11270000.ufshci: LU \$n: enable 1 boot_lun_id 0 write_protect 0" >> \$L; done
	cp -a $M/tmpl/. /sys/ ;;
*) exit 1 ;;
esac
W
cat > $M/bin/sgw <<W
#!/bin/sh
# mock ufs-sgw: the 28w guard refuses every write on LUN 0/1
case "\$1" in /dev/sda) l=0 ;; /dev/sdb) l=1 ;; *) echo "mock sgw: \$1"; exit 2 ;; esac
echo "ufshcd-mtk 11270000.ufshci: write guard: refused opcode 0x2a to LUN \$l" >> $M/dmesg.log
echo "ufs-sgw \$1 LBA \$2 (4096 B, own content): status 0x02 host 0x0 driver 0x0 sense key 0x7 asc 0x27 ascq 0x00"
echo "ufs-sgw: refused with DATA PROTECT / write protected (expected)"
W
chmod +x $M/bin/*
: > $M/dmesg.log
# --- sysfs template (appears at "insmod ufs-mediatek")
T=$M/tmpl
for n in 0 1 2; do mkdir -p $T/devices/platform/11270000.ufshci/host0/target0:0:0/0:0:0:$n; done
mkdir -p $T/block $T/class/block
disk() {	# disk <name> <lun> <size512> <ro>
	mkdir -p $T/block/$1/queue; echo $4 > $T/block/$1/ro; echo $3 > $T/block/$1/size; echo 4096 > $T/block/$1/queue/logical_block_size
	ln -s ../../devices/platform/11270000.ufshci/host0/target0:0:0/0:0:0:$2 $T/block/$1/device
	ln -s ../../block/$1 $T/class/block/$1
}
part() {	# part <disk> <n> <label> <start512> <size512>
	mkdir -p $T/block/$1/$1$2; cd $T/block/$1/$1$2
	echo $2 > partition; echo $4 > start; echo $5 > size; echo 0 > ro
	printf 'MAJOR=8\nMINOR=%s\nDEVNAME=%s\nDEVTYPE=partition\nPARTN=%s\nPARTNAME=%s\n' $2 $1$2 $2 $3 > uevent
	ln -s ../../block/$1/$1$2 $T/class/block/$1$2; cd - > /dev/null
}
disk sda 0 8192 1; disk sdb 1 8192 1; disk sdc 2 249921536 0
part sdc 30 boot_a 1386496 131072; part sdc 31 vendor_boot_a 1517568 131072
IS=1648640; [ $C = wrongstart ] && IS=1648648
part sdc 32 init_boot_a $IS 16384; part sdc 33 dtbo_a 1665024 16384; part sdc 52 boot_b 2516992 131072
# --- backing devices
cp $D/sda.img $M/dev/sda; cp $D/sdb.img $M/dev/sdb
truncate -s $((1100 * 1048576)) $M/dev/sdc
dd if=$D/vendor_boot_a.img of=$M/dev/sdc bs=512 seek=1517568 conv=notrunc status=none
dd if=$D/dtbo_a.img of=$M/dev/sdc bs=512 seek=1665024 conv=notrunc status=none
[ $C = nonzero ] && printf '\001' | dd of=$M/dev/sdc bs=1 seek=$((1648640 * 512 + 5000000)) conv=notrunc status=none
: > $M/dev/kmsg
sudo mknod $M/dev/null c 1 3; sudo mknod $M/dev/zero c 1 5; sudo chmod 666 $M/dev/null $M/dev/zero
mkdir -p $M/sysroot/module
echo "console=ttyS0 rp4pro=firstboot28w mediatek_cpufreq_mcupm.mode=1 rp4pro.netroot=0" > $M/cmdline
printf 'ufshcd-core\nufshcd-pltfrm\nphy-mtk-ufs\nufs-mediatek\n' > $M/libufs/order
for m in ufshcd-core ufshcd-pltfrm phy-mtk-ufs ufs-mediatek; do : > $M/libufs/$m.ko; done
cp $P/kernel/ufs/ufs-ro.sh $M/ufs-ro.sh
sudo mkdir -p /lib/ufs-ro; sudo touch /usr/bin/ufs-ro.sh
EXTRA=""; case $C in broken) EXTRA="MOCK_BROKEN=1" ;; flip) EXTRA="MOCK_FLIP=1" ;; nowin) EXTRA="MOCK_NOWIN=1" ;; errline) EXTRA="MOCK_ERRLINE=1" ;; esac
sudo unshare -m --propagation private sh -c "
mount --bind $M/sysroot /sys && mount --bind $M/dev /dev && mount --bind $M/cmdline /proc/cmdline &&
mount --bind $M/libufs /lib/ufs-ro && mount --bind $M/ufs-ro.sh /usr/bin/ufs-ro.sh || exit 9
export PATH=$M/bin:$M/bb MOCK=$M SGW=$M/bin/sgw $EXTRA
if [ $C = pass ]; then
	/usr/bin/dash $P/tools/ufs/ufs-wproof.sh check > $M/out-check.txt 2>&1; echo \"check rc=\$?\" >> $M/out-check.txt
	/usr/bin/dash $P/tools/ufs/ufs-wproof.sh run > $M/out.txt 2>&1; echo \"run rc=\$?\" >> $M/out.txt
else
	/usr/bin/dash $P/tools/ufs/ufs-wproof.sh run > $M/out.txt 2>&1; echo \"run rc=\$?\" >> $M/out.txt
fi
"
sudo rmdir /lib/ufs-ro 2>/dev/null || true; sudo rm -f /usr/bin/ufs-ro.sh
[ $C = pass ] && { echo "--- check"; cat $M/out-check.txt; }
echo "--- run ($C)"; cat $M/out.txt
echo "--- init_boot_a after: $(dd if=$M/dev/sdc bs=4096 skip=206080 count=2048 status=none | sha256sum | cut -c1-64)"
echo "--- dtbo_a after: $(dd if=$M/dev/sdc bs=4096 skip=208128 count=2048 status=none | sha256sum | cut -c1-64)"
echo "--- vendor_boot_a after: $(dd if=$M/dev/sdc bs=4096 skip=189696 count=16384 status=none | sha256sum | cut -c1-64)"
