#!/bin/bash
# save-ctl-28.sh (in the VM, before image 29 rebuilds obj-23z): control copies of the 28 build (ctl-28-*), as save-ctl-27z.sh did for 27z.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-23z
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-28.txt)" || { echo "obj-23z is not 28"; exit 1; }
gzip -dc Image-28.gz | cmp - $O/arch/arm64/boot/Image || { echo "obj-23z Image != Image-28.gz"; exit 1; }
test ! -e ctl-28.sha256 || { echo "ctl-28.sha256 exists already"; exit 1; }
cp $O/.config ctl-28.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-28-board.dtb
cp $O/modules.builtin.modinfo ctl-28-modules.builtin.modinfo
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o ctl-28-mtk_drm_crtc.o
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o ctl-28-mtk_dsi.o
cp $O/vmlinux ctl-28-vmlinux
cp $O/System.map ctl-28-System.map
(cd $O && ar t vmlinux.a) > ctl-28-vmlinux.a.list
rm -rf ctl-28-builtin; mkdir ctl-28-builtin
for m in $(cat ctl-28-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-28-builtin/$(dirname $m); cp $O/$m ctl-28-builtin/$m
done
chmod -R a-w ctl-28-builtin ctl-28.config ctl-28-board.dtb ctl-28-modules.builtin.modinfo ctl-28-mtk_drm_crtc.o ctl-28-mtk_dsi.o ctl-28-vmlinux ctl-28-System.map ctl-28-vmlinux.a.list
sha256sum ctl-28.config ctl-28-board.dtb ctl-28-modules.builtin.modinfo ctl-28-mtk_drm_crtc.o ctl-28-mtk_dsi.o ctl-28-vmlinux ctl-28-System.map ctl-28-vmlinux.a.list Image-28.gz initramfs-28.cpio boot-rp4pro-28.img > ctl-28.sha256
(cd ctl-28-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-28-builtin.sha256
echo "ctl-28 saved: $(wc -l < ctl-28-vmlinux.a.list) members, $(wc -l < ctl-28-builtin.sha256) builtin files, $(du -sh ctl-28-builtin | cut -f1)"
