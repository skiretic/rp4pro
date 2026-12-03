#!/bin/bash
# build16x.sh <tag>...  (tags 16d 16n 16g): image-16 kernel (wt-boot16 05323335b, obj-16) with a bisect
# initramfs (list-<tag>.txt = list-16 + /init v2 + /etc/rp4-bisect).  Only usr/ + vmlinux relink;
# obj-16's INITRAMFS_SOURCE is restored to initramfs-16.cpio and Image rebuilt at the end.
# Run: orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build16x.sh 16d 16n 16g'; then pack16.sh <tag> obj-16x-<tag> ...
set -e
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot16
O=$R/obj-16
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
test "$(git rev-parse --short=9 HEAD)" = 05323335b || { echo "wt-boot16 not at 05323335b"; exit 1; }
$R/initramfs-src/busybox sh -n $R/initramfs-src/init.v2 && echo "init.v2 syntax ok"
for t in "$@"; do
	C=$R/initramfs-$t.cpio
	cd $R
	./gen_init_cpio initramfs-src/list-$t.txt > $C
	cd $K
	$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $C
	make O=$O ARCH=arm64 olddefconfig > $R/cfg$t.log 2>&1
	make O=$O ARCH=arm64 -j11 Image > $R/build$t.log 2>&1
	echo "$t rel $(cat $O/include/config/kernel.release)"
	gzip -dc $O/usr/initramfs_inc_data | cmp - $C && echo "$t embedded cpio matches"
	mkdir -p $R/img-$t
	cp $O/arch/arm64/boot/Image $R/img-$t/Image
done
cd $K
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $R/initramfs-16.cpio
make O=$O ARCH=arm64 olddefconfig > $R/cfg16-restore.log 2>&1
make O=$O ARCH=arm64 -j11 Image > $R/build16-restore.log 2>&1
gzip -dc $O/usr/initramfs_inc_data | cmp - $R/initramfs-16.cpio && echo "obj-16 restored to initramfs-16.cpio"
