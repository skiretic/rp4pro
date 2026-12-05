#!/bin/bash
# save-ctl-28r.sh (in the VM, after build23w.sh 28r and before build23w.sh 28w rebuilds obj-23u): control copies of the
# 28r build (rp4pro-boot28 rebuilt in obj-23u = the same-tree baseline of 28w), as save-ctl-27z.sh, plus every module
# of modules.order (unstripped), the UFS core objects and the Image.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-23u
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-28r.txt)" && test "$(cat rel-28r.txt)" = "$(cat rel-28.txt)" || { echo "obj-23u is not 28r (= 28's release)"; exit 1; }
test ! -e ctl-28r.sha256 || { echo "ctl-28r.sha256 exists already"; exit 1; }
cp $O/.config ctl-28r.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-28r-board.dtb
cp $O/modules.builtin.modinfo ctl-28r-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-28r-Image
cp $O/vmlinux ctl-28r-vmlinux
cp $O/System.map ctl-28r-System.map
cp $O/drivers/ufs/core/ufshcd.o ctl-28r-ufshcd.o
(cd $O && ar t vmlinux.a) > ctl-28r-vmlinux.a.list
cp $O/modules.order ctl-28r-modules.order
rm -rf ctl-28r-builtin ctl-28r-ko; mkdir ctl-28r-builtin ctl-28r-ko
for m in $(cat ctl-28r-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-28r-builtin/$(dirname $m); cp $O/$m ctl-28r-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-28r-modules.order); do
	mkdir -p ctl-28r-ko/$(dirname $m); cp $O/$m ctl-28r-ko/$m
done
chmod -R a-w ctl-28r-builtin ctl-28r-ko ctl-28r.config ctl-28r-board.dtb ctl-28r-modules.builtin.modinfo ctl-28r-Image ctl-28r-vmlinux ctl-28r-System.map ctl-28r-ufshcd.o ctl-28r-vmlinux.a.list ctl-28r-modules.order
sha256sum ctl-28r.config ctl-28r-board.dtb ctl-28r-modules.builtin.modinfo ctl-28r-Image ctl-28r-vmlinux ctl-28r-System.map ctl-28r-ufshcd.o ctl-28r-vmlinux.a.list ctl-28r-modules.order > ctl-28r.sha256
(cd ctl-28r-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28r-builtin.sha256
(cd ctl-28r-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28r-ko.sha256
echo "ctl-28r saved: $(wc -l < ctl-28r-vmlinux.a.list) members, $(wc -l < ctl-28r-builtin.sha256) builtin files, $(wc -l < ctl-28r-ko.sha256) modules, $(du -sh ctl-28r-builtin ctl-28r-ko | cut -f1 | tr '\n' ' ')"
