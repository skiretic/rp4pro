#!/bin/bash
# save-ctl-29.sh (in the VM, before image 29i rebuilds obj-23z): control copies of the 29 build (ctl-29-*), as save-ctl-28.sh did for 28.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-23z
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-29.txt)" || { echo "obj-23z is not 29"; exit 1; }
gzip -dc Image-29.gz | cmp - $O/arch/arm64/boot/Image || { echo "obj-23z Image != Image-29.gz"; exit 1; }
test ! -e ctl-29.sha256 || { echo "ctl-29.sha256 exists already"; exit 1; }
cp $O/.config ctl-29.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-29-board.dtb
cp $O/modules.builtin.modinfo ctl-29-modules.builtin.modinfo
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o ctl-29-mtk_drm_crtc.o
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o ctl-29-mtk_dsi.o
cp $O/vmlinux ctl-29-vmlinux
cp $O/System.map ctl-29-System.map
(cd $O && ar t vmlinux.a) > ctl-29-vmlinux.a.list
rm -rf ctl-29-builtin; mkdir ctl-29-builtin
for m in $(cat ctl-29-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-29-builtin/$(dirname $m); cp $O/$m ctl-29-builtin/$m
done
chmod -R a-w ctl-29-builtin ctl-29.config ctl-29-board.dtb ctl-29-modules.builtin.modinfo ctl-29-mtk_drm_crtc.o ctl-29-mtk_dsi.o ctl-29-vmlinux ctl-29-System.map ctl-29-vmlinux.a.list
sha256sum ctl-29.config ctl-29-board.dtb ctl-29-modules.builtin.modinfo ctl-29-mtk_drm_crtc.o ctl-29-mtk_dsi.o ctl-29-vmlinux ctl-29-System.map ctl-29-vmlinux.a.list Image-29.gz initramfs-29.cpio boot-rp4pro-29.img > ctl-29.sha256
(cd ctl-29-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-29-builtin.sha256
echo "ctl-29 saved: $(wc -l < ctl-29-vmlinux.a.list) members, $(wc -l < ctl-29-builtin.sha256) builtin files, $(du -sh ctl-29-builtin | cut -f1)"
