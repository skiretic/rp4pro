#!/bin/bash
# save-ctl-31b.sh (in the VM, after build33.sh 31b and before build33.sh 33 rebuilds obj-33): control copies of the 31b
# build (rp4pro-boot31 built in obj-33 = the same-tree baseline of 33), as save-ctl-30s.sh (copy, not edited).
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-33
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-31b.txt)" && test "$(cat rel-31b.txt)" = "$(cat rel-31.txt)" || { echo "obj-33 is not 31b (= image 31 release)"; exit 1; }
test ! -e ctl-31b.sha256 || { echo "ctl-31b.sha256 exists already"; exit 1; }
cp $O/.config ctl-31b.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-31b-board.dtb
cp $O/modules.builtin.modinfo ctl-31b-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-31b-Image
cp $O/vmlinux ctl-31b-vmlinux
cp $O/System.map ctl-31b-System.map
(cd $O && ar t vmlinux.a) > ctl-31b-vmlinux.a.list
cp $O/modules.order ctl-31b-modules.order
rm -rf ctl-31b-builtin ctl-31b-ko; mkdir ctl-31b-builtin ctl-31b-ko
for m in $(cat ctl-31b-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-31b-builtin/$(dirname $m); cp $O/$m ctl-31b-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-31b-modules.order); do
	mkdir -p ctl-31b-ko/$(dirname $m); cp $O/$m ctl-31b-ko/$m
done
chmod -R a-w ctl-31b-builtin ctl-31b-ko ctl-31b.config ctl-31b-board.dtb ctl-31b-modules.builtin.modinfo ctl-31b-Image ctl-31b-vmlinux ctl-31b-System.map ctl-31b-vmlinux.a.list ctl-31b-modules.order
sha256sum ctl-31b.config ctl-31b-board.dtb ctl-31b-modules.builtin.modinfo ctl-31b-Image ctl-31b-vmlinux ctl-31b-System.map ctl-31b-vmlinux.a.list ctl-31b-modules.order > ctl-31b.sha256
(cd ctl-31b-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-31b-builtin.sha256
(cd ctl-31b-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-31b-ko.sha256
echo "ctl-31b saved: $(wc -l < ctl-31b-vmlinux.a.list) members, $(wc -l < ctl-31b-builtin.sha256) builtin files, $(wc -l < ctl-31b-ko.sha256) modules, $(du -sh ctl-31b-builtin ctl-31b-ko | cut -f1 | tr '\n' ' ')"
