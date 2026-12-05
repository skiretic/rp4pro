#!/bin/bash
# save-ctl-28s.sh (in the VM, after build28e.sh 28s and before build28e.sh 28e rebuilds obj-svs): control copies of the
# 28s build (rp4pro-boot28 built in obj-svs = the same-tree baseline of 28e), as save-ctl-27z.sh, plus every module
# of modules.order (unstripped), the MCUPM cpufreq object and the Image.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-svs
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-28s.txt)" && test "$(cat rel-28s.txt)" = "$(cat rel-28.txt)" || { echo "obj-svs is not 28s (= 28's release)"; exit 1; }
test ! -e ctl-28s.sha256 || { echo "ctl-28s.sha256 exists already"; exit 1; }
cp $O/.config ctl-28s.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-28s-board.dtb
cp $O/modules.builtin.modinfo ctl-28s-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-28s-Image
cp $O/vmlinux ctl-28s-vmlinux
cp $O/System.map ctl-28s-System.map
cp $O/drivers/cpufreq/mediatek-cpufreq-mcupm.o ctl-28s-mediatek-cpufreq-mcupm.o
(cd $O && ar t vmlinux.a) > ctl-28s-vmlinux.a.list
cp $O/modules.order ctl-28s-modules.order
rm -rf ctl-28s-builtin ctl-28s-ko; mkdir ctl-28s-builtin ctl-28s-ko
for m in $(cat ctl-28s-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-28s-builtin/$(dirname $m); cp $O/$m ctl-28s-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-28s-modules.order); do
	mkdir -p ctl-28s-ko/$(dirname $m); cp $O/$m ctl-28s-ko/$m
done
chmod -R a-w ctl-28s-builtin ctl-28s-ko ctl-28s.config ctl-28s-board.dtb ctl-28s-modules.builtin.modinfo ctl-28s-Image ctl-28s-vmlinux ctl-28s-System.map ctl-28s-mediatek-cpufreq-mcupm.o ctl-28s-vmlinux.a.list ctl-28s-modules.order
sha256sum ctl-28s.config ctl-28s-board.dtb ctl-28s-modules.builtin.modinfo ctl-28s-Image ctl-28s-vmlinux ctl-28s-System.map ctl-28s-mediatek-cpufreq-mcupm.o ctl-28s-vmlinux.a.list ctl-28s-modules.order > ctl-28s.sha256
(cd ctl-28s-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28s-builtin.sha256
(cd ctl-28s-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28s-ko.sha256
echo "ctl-28s saved: $(wc -l < ctl-28s-vmlinux.a.list) members, $(wc -l < ctl-28s-builtin.sha256) builtin files, $(wc -l < ctl-28s-ko.sha256) modules, $(du -sh ctl-28s-builtin ctl-28s-ko | cut -f1 | tr '\n' ' ')"
