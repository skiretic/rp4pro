#!/bin/bash
# save-ctl-30s.sh (in the VM, after build31.sh 30s and before build31.sh 31 rebuilds obj-31): control copies of the 30s
# build (rp4pro-boot30 built in obj-31 = the same-tree baseline of 31), as save-ctl-29is.sh (copy, not edited).
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-31
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-30s.txt)" && test "$(cat rel-30s.txt)" = "$(cat rel-30.txt)" || { echo "obj-31 is not 30s (= 30's release)"; exit 1; }
test ! -e ctl-30s.sha256 || { echo "ctl-30s.sha256 exists already"; exit 1; }
cp $O/.config ctl-30s.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-30s-board.dtb
cp $O/modules.builtin.modinfo ctl-30s-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-30s-Image
cp $O/vmlinux ctl-30s-vmlinux
cp $O/System.map ctl-30s-System.map
(cd $O && ar t vmlinux.a) > ctl-30s-vmlinux.a.list
cp $O/modules.order ctl-30s-modules.order
rm -rf ctl-30s-builtin ctl-30s-ko; mkdir ctl-30s-builtin ctl-30s-ko
for m in $(cat ctl-30s-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-30s-builtin/$(dirname $m); cp $O/$m ctl-30s-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-30s-modules.order); do
	mkdir -p ctl-30s-ko/$(dirname $m); cp $O/$m ctl-30s-ko/$m
done
chmod -R a-w ctl-30s-builtin ctl-30s-ko ctl-30s.config ctl-30s-board.dtb ctl-30s-modules.builtin.modinfo ctl-30s-Image ctl-30s-vmlinux ctl-30s-System.map ctl-30s-vmlinux.a.list ctl-30s-modules.order
sha256sum ctl-30s.config ctl-30s-board.dtb ctl-30s-modules.builtin.modinfo ctl-30s-Image ctl-30s-vmlinux ctl-30s-System.map ctl-30s-vmlinux.a.list ctl-30s-modules.order > ctl-30s.sha256
(cd ctl-30s-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-30s-builtin.sha256
(cd ctl-30s-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-30s-ko.sha256
echo "ctl-30s saved: $(wc -l < ctl-30s-vmlinux.a.list) members, $(wc -l < ctl-30s-builtin.sha256) builtin files, $(wc -l < ctl-30s-ko.sha256) modules, $(du -sh ctl-30s-builtin ctl-30s-ko | cut -f1 | tr '\n' ' ')"
