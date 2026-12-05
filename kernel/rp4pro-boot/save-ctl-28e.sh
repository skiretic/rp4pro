#!/bin/bash
# save-ctl-28e.sh (28a agent, 2026-12-05; = save-ctl-28s.sh with 28s -> 28e): control copies of the 28e build in obj-svs
# (image 28e, boot-rp4pro-28e.img 721b2d38) before build28a.sh rebuilds obj-svs in place for 28a; also the EEM object.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-svs
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-28e.txt)" && gzip -dc Image-28e.gz | cmp - $O/arch/arm64/boot/Image || { echo "obj-svs is not 28e (release or Image differ)"; exit 1; }
test ! -e ctl-28e.sha256 || { echo "ctl-28e.sha256 exists already"; exit 1; }
cp $O/.config ctl-28e.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-28e-board.dtb
cp $O/modules.builtin.modinfo ctl-28e-modules.builtin.modinfo
cp $O/arch/arm64/boot/Image ctl-28e-Image
cp $O/vmlinux ctl-28e-vmlinux
cp $O/System.map ctl-28e-System.map
cp $O/drivers/cpufreq/mediatek-cpufreq-mcupm.o ctl-28e-mediatek-cpufreq-mcupm.o
cp $O/drivers/cpufreq/mediatek-cpufreq-mcupm-eem.o ctl-28e-mediatek-cpufreq-mcupm-eem.o
(cd $O && ar t vmlinux.a) > ctl-28e-vmlinux.a.list
cp $O/modules.order ctl-28e-modules.order
rm -rf ctl-28e-builtin ctl-28e-ko; mkdir ctl-28e-builtin ctl-28e-ko
for m in $(cat ctl-28e-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-28e-builtin/$(dirname $m); cp $O/$m ctl-28e-builtin/$m
done
for m in $(sed 's/\.o$/.ko/' ctl-28e-modules.order); do
	mkdir -p ctl-28e-ko/$(dirname $m); cp $O/$m ctl-28e-ko/$m
done
chmod -R a-w ctl-28e-builtin ctl-28e-ko ctl-28e.config ctl-28e-board.dtb ctl-28e-modules.builtin.modinfo ctl-28e-Image ctl-28e-vmlinux ctl-28e-System.map ctl-28e-mediatek-cpufreq-mcupm.o ctl-28e-mediatek-cpufreq-mcupm-eem.o ctl-28e-vmlinux.a.list ctl-28e-modules.order
sha256sum ctl-28e.config ctl-28e-board.dtb ctl-28e-modules.builtin.modinfo ctl-28e-Image ctl-28e-vmlinux ctl-28e-System.map ctl-28e-mediatek-cpufreq-mcupm.o ctl-28e-mediatek-cpufreq-mcupm-eem.o ctl-28e-vmlinux.a.list ctl-28e-modules.order > ctl-28e.sha256
(cd ctl-28e-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28e-builtin.sha256
(cd ctl-28e-ko && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28e-ko.sha256
echo "ctl-28e saved: $(wc -l < ctl-28e-vmlinux.a.list) members, $(wc -l < ctl-28e-builtin.sha256) builtin files, $(wc -l < ctl-28e-ko.sha256) modules, $(du -sh ctl-28e-builtin ctl-28e-ko | cut -f1 | tr '\n' ' ')"
