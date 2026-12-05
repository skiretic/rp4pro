#!/bin/bash
# save-ctl-29is.sh (in the VM, after build30.sh 29is and before build30.sh 30 rebuilds obj-chg): control copies of the
# 29is build (rp4pro-boot29i built in obj-chg = the same-tree baseline of 30), as save-ctl-29.sh, plus every module
# of modules.order (unstripped) and the Image.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-chg
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-29is.txt)" && test "$(cat rel-29is.txt)" = "$(cat rel-29i.txt)" || { echo "obj-chg is not 29is (= 29i's release)"; exit 1; }
test ! -e ctl-29is.sha256 || { echo "ctl-29is.sha256 exists already"; exit 1; }
cp $O/.config ctl-29is.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-29is-board.dtb
cp $O/modules.builtin.modinfo ctl-29is-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-29is-Image
cp $O/vmlinux ctl-29is-vmlinux
cp $O/System.map ctl-29is-System.map
(cd $O && ar t vmlinux.a) > ctl-29is-vmlinux.a.list
cp $O/modules.order ctl-29is-modules.order
rm -rf ctl-29is-builtin ctl-29is-ko; mkdir ctl-29is-builtin ctl-29is-ko
for m in $(cat ctl-29is-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-29is-builtin/$(dirname $m); cp $O/$m ctl-29is-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-29is-modules.order); do
	mkdir -p ctl-29is-ko/$(dirname $m); cp $O/$m ctl-29is-ko/$m
done
chmod -R a-w ctl-29is-builtin ctl-29is-ko ctl-29is.config ctl-29is-board.dtb ctl-29is-modules.builtin.modinfo ctl-29is-Image ctl-29is-vmlinux ctl-29is-System.map ctl-29is-vmlinux.a.list ctl-29is-modules.order
sha256sum ctl-29is.config ctl-29is-board.dtb ctl-29is-modules.builtin.modinfo ctl-29is-Image ctl-29is-vmlinux ctl-29is-System.map ctl-29is-vmlinux.a.list ctl-29is-modules.order > ctl-29is.sha256
(cd ctl-29is-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-29is-builtin.sha256
(cd ctl-29is-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-29is-ko.sha256
echo "ctl-29is saved: $(wc -l < ctl-29is-vmlinux.a.list) members, $(wc -l < ctl-29is-builtin.sha256) builtin files, $(wc -l < ctl-29is-ko.sha256) modules, $(du -sh ctl-29is-builtin ctl-29is-ko | cut -f1 | tr '\n' ' ')"
