#!/bin/bash
# Image 22s: image 22 + the microSD install (research/sd-install.md): init.v7, /bin/rp4-sdboot, /bin/rp4-sdmap
# (static helper) in the embedded cpio; cmdline marker rp4pro=firstboot22s.  Everything else is image 22:
# same tree (wt-boot22 @ 10ac23bdb85b), same .config except CONFIG_CMDLINE (marker) and CONFIG_INITRAMFS_SOURCE,
# so the kernel release (7.3.4-rp4pro-g10ac23bdb85b) and therefore the modules tarball are image 22's.
# obj-22s is an APFS clone of obj-22 (run22s.sh does `cp -cpR obj-22 obj-22s` on the Mac); `make Image` is
# incremental (only CONFIG_CMDLINE users + the initramfs + the link).  obj-22, wt-boot22 and the 22 files are
# only read.  Packed with the 512-byte tiny ramdisk (FINDINGS M18).
# Run (VM): orb -m debian bash -c '/Volumes/rp4build/out-rp4pro/build22s.sh'   (or run22s.sh from the Mac)
set -e
V=22s
R=/Volumes/rp4build/out-rp4pro
K=/Volumes/rp4build/wt-boot22
P=/Volumes/external2/rp4pro
I=$P/kernel/rp4pro-boot/initramfs
O=$R/obj-$V
CPIO=$R/initramfs-$V.cpio
L=$R/initramfs-src/list-$V.txt
BB=$R/initramfs-src/busybox
test -d $O || { echo "no $O: clone obj-22 first (Mac: cd $R && cp -cpR obj-22 obj-22s)"; exit 1; }
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "wt-boot22 dirty"; exit 1; }
test "$(git rev-parse --short=12 HEAD)" = 10ac23bdb85b || { echo "wt-boot22 HEAD is not 10ac23bdb85b"; exit 1; }
cd $R
# --- initramfs sources (own .22s copies)
sed -e "s/^VARIANT=19\$/VARIANT=$V/" -e "s/^VARIANT=19; /VARIANT=$V; /" $I/init.v7 > initramfs-src/init.v7.$V
D=$(diff $I/init.v7 initramfs-src/init.v7.$V | grep '^[<>]' || true)
test "$(echo "$D" | grep -c '^>')" = 2 && ! echo "$D" | grep '^>' | grep -v "VARIANT=$V" && echo "init.v7.$V = init.v7 with VARIANT=$V (2 lines)" || { echo "init.v7.$V diff unexpected:"; echo "$D"; exit 1; }
cmp $I/usbnet.v17 initramfs-src/usbnet.v17 || { echo "usbnet.v17 differs from the repo"; exit 1; }
cmp $I/netroot-switch initramfs-src/netroot-switch || { echo "netroot-switch differs from the repo"; exit 1; }
cp $I/netroot.v6 initramfs-src/netroot.v6.$V
cp $I/rp4-fetch-mods initramfs-src/rp4-fetch-mods.$V
cp $I/rp4-ufs-ro.v6 initramfs-src/rp4-ufs-ro.v6.$V
cp $I/rp4-pstore-check initramfs-src/rp4-pstore-check.$V
cp $I/rp4-sdboot initramfs-src/rp4-sdboot.$V
cp $P/kernel/ufs/ufs-ro.sh initramfs-src/ufs-ro.sh.$V
for f in init.v7.$V usbnet.v17 netroot.v6.$V netroot-switch rp4-fetch-mods.$V rp4-ufs-ro.v6.$V rp4-pstore-check.$V ufs-ro.sh.$V rp4-sdboot.$V; do
	$BB sh -n initramfs-src/$f || { echo "syntax error in $f"; exit 1; }
done
echo "v7 scripts syntax ok"
gcc -static -Os -Wall -Wextra -Werror -o initramfs-src/rp4-sdmap.$V $I/rp4-sdmap.c
strip initramfs-src/rp4-sdmap.$V
ls -l initramfs-src/rp4-sdmap.$V
chmod 0755 initramfs-src/init.v7.$V initramfs-src/netroot.v6.$V initramfs-src/rp4-fetch-mods.$V initramfs-src/rp4-ufs-ro.v6.$V initramfs-src/rp4-sdboot.$V initramfs-src/rp4-sdmap.$V
sed -e "s#^file /init .*#file /init $R/initramfs-src/init.v7.$V 0755 0 0#" \
    -e "s#^file /bin/usbnet .*#file /bin/usbnet $R/initramfs-src/usbnet.v17 0755 0 0#" \
    -e "s#^file /bin/netroot .*#file /bin/netroot $R/initramfs-src/netroot.v6.$V 0755 0 0#" \
    initramfs-src/list.txt > $L
cat >> $L <<LIST
file /bin/rp4-pstore-check $R/initramfs-src/rp4-pstore-check.$V 0755 0 0
file /bin/rp4-fetch-mods $R/initramfs-src/rp4-fetch-mods.$V 0755 0 0
file /bin/rp4-ufs-ro $R/initramfs-src/rp4-ufs-ro.v6.$V 0755 0 0
file /bin/ufs-ro.sh $R/initramfs-src/ufs-ro.sh.$V 0755 0 0
file /bin/rp4-sdboot $R/initramfs-src/rp4-sdboot.$V 0755 0 0
file /bin/rp4-sdmap $R/initramfs-src/rp4-sdmap.$V 0755 0 0
dir /lib 0755 0 0
dir /sdroot 0755 0 0
LIST
grep -q "init.v7.$V" $L && grep -q 'usbnet.v17' $L && grep -q "netroot.v6.$V" $L || { echo "list-$V substitution failed"; exit 1; }
grep -E '/lib/(modules|firmware|ufs-ro)|\.ko ' $L && { echo "list-$V carries modules/firmware"; exit 1; }
./gen_init_cpio $L > $CPIO
ls -l $CPIO
# --- config: obj-22's .config (cloned) with the marker and the cpio changed, nothing else
cd $K
sed -i 's/rp4pro=firstboot22 mediatek_cpufreq_mcupm/rp4pro=firstboot22s mediatek_cpufreq_mcupm/' $O/.config
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE $CPIO
make O=$O ARCH=arm64 olddefconfig > $R/cfg$V.log 2>&1
DIFF=$(diff $R/obj-22/.config $O/.config | grep '^[<>]' | sed 's/=.*//' | sort -u)
test "$DIFF" = "$(printf '< CONFIG_CMDLINE\n< CONFIG_INITRAMFS_SOURCE\n> CONFIG_CMDLINE\n> CONFIG_INITRAMFS_SOURCE\n' | sort -u)" \
	&& echo ".config = obj-22's except CONFIG_CMDLINE + CONFIG_INITRAMFS_SOURCE" || { echo "unexpected .config diff: $DIFF"; exit 1; }
grep -q "rp4pro=firstboot$V mediatek_cpufreq_mcupm.mode=0 " $O/.config || { echo "cmdline lacks firstboot$V"; exit 1; }
# --- build (incremental)
make O=$O ARCH=arm64 -j11 Image > $R/build$V.log 2>&1
REL=$(cat $O/include/config/kernel.release)
test "$REL" = "$(cat $R/rel-22.txt)" || { echo "release $REL != image 22's $(cat $R/rel-22.txt): the 22 tarball would not match"; exit 1; }
gzip -dc $O/usr/initramfs_inc_data | cmp - $CPIO && echo "embedded cpio matches initramfs-$V.cpio"
echo "$REL" > $R/rel-$V.txt
echo "$V built: rel $REL (modules tarball = image 22's: $R/mods/rp4pro-mods-$REL.tar.gz)"
