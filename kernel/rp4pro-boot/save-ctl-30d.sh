#!/bin/bash
# save-ctl-30d.sh (in the VM, after build32dp.sh 30d and before build32dp.sh 32dp rebuilds obj-32dp): control copies of the
# 30d build (rp4pro-boot30 built in obj-32dp = the same-tree baseline of 32dp), as save-ctl-29.sh, plus every module
# of modules.order (unstripped) and the Image.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-32dp
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-30d.txt)" && test "$(cat rel-30d.txt)" = "$(cat rel-30.txt)" || { echo "obj-32dp is not 30d (= 30's release)"; exit 1; }
test ! -e ctl-30d.sha256 || { echo "ctl-30d.sha256 exists already"; exit 1; }
cp $O/.config ctl-30d.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-30d-board.dtb
cp $O/modules.builtin.modinfo ctl-30d-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-30d-Image
cp $O/vmlinux ctl-30d-vmlinux
cp $O/System.map ctl-30d-System.map
(cd $O && ar t vmlinux.a) > ctl-30d-vmlinux.a.list
cp $O/modules.order ctl-30d-modules.order
rm -rf ctl-30d-builtin ctl-30d-ko; mkdir ctl-30d-builtin ctl-30d-ko
for m in $(cat ctl-30d-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-30d-builtin/$(dirname $m); cp $O/$m ctl-30d-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-30d-modules.order); do
	mkdir -p ctl-30d-ko/$(dirname $m); cp $O/$m ctl-30d-ko/$m
done
chmod -R a-w ctl-30d-builtin ctl-30d-ko ctl-30d.config ctl-30d-board.dtb ctl-30d-modules.builtin.modinfo ctl-30d-Image ctl-30d-vmlinux ctl-30d-System.map ctl-30d-vmlinux.a.list ctl-30d-modules.order
sha256sum ctl-30d.config ctl-30d-board.dtb ctl-30d-modules.builtin.modinfo ctl-30d-Image ctl-30d-vmlinux ctl-30d-System.map ctl-30d-vmlinux.a.list ctl-30d-modules.order > ctl-30d.sha256
(cd ctl-30d-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-30d-builtin.sha256
(cd ctl-30d-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-30d-ko.sha256
echo "ctl-30d saved: $(wc -l < ctl-30d-vmlinux.a.list) members, $(wc -l < ctl-30d-builtin.sha256) builtin files, $(wc -l < ctl-30d-ko.sha256) modules, $(du -sh ctl-30d-builtin ctl-30d-ko | cut -f1 | tr '\n' ' ')"
