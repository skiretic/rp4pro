#!/bin/bash
# save-ctl-27z.sh (in the VM, before image 28 rebuilds obj-23z): control copies of the 27z build (ctl-27z-*), as ctl-27-* / ctl-26z-*.
set -e
R=/Volumes/rp4build/out-rp4pro; O=$R/obj-23z
cd $R
test "$(cat $O/include/config/kernel.release)" = "$(cat rel-27z.txt)" || { echo "obj-23z is not 27z"; exit 1; }
gzip -dc Image-27z.gz | cmp - $O/arch/arm64/boot/Image || { echo "obj-23z Image != Image-27z.gz"; exit 1; }
test ! -e ctl-27z.sha256 || { echo "ctl-27z.sha256 exists already"; exit 1; }
cp $O/.config ctl-27z.config
cp $O/arch/arm64/kernel/rp4pro-drm-gpu-audio-board.dtb ctl-27z-board.dtb
cp $O/modules.builtin.modinfo ctl-27z-modules.builtin.modinfo
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_crtc.o ctl-27z-mtk_drm_crtc.o
cp $O/drivers/gpu/drm/mediatek/mediatek_v2/mtk_dsi.o ctl-27z-mtk_dsi.o
cp $O/vmlinux ctl-27z-vmlinux
cp $O/System.map ctl-27z-System.map
(cd $O && ar t vmlinux.a) > ctl-27z-vmlinux.a.list
rm -rf ctl-27z-builtin; mkdir ctl-27z-builtin
for m in $(cat ctl-27z-vmlinux.a.list) init/version-timestamp.o .vmlinux.export.o; do
	mkdir -p ctl-27z-builtin/$(dirname $m); cp $O/$m ctl-27z-builtin/$m
done
chmod -R a-w ctl-27z-builtin ctl-27z.config ctl-27z-board.dtb ctl-27z-modules.builtin.modinfo ctl-27z-mtk_drm_crtc.o ctl-27z-mtk_dsi.o ctl-27z-vmlinux ctl-27z-System.map ctl-27z-vmlinux.a.list
sha256sum ctl-27z.config ctl-27z-board.dtb ctl-27z-modules.builtin.modinfo ctl-27z-mtk_drm_crtc.o ctl-27z-mtk_dsi.o ctl-27z-vmlinux ctl-27z-System.map ctl-27z-vmlinux.a.list > ctl-27z.sha256
(cd ctl-27z-builtin && find . -type f | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum) > ctl-27z-builtin.sha256
echo "ctl-27z saved: $(wc -l < ctl-27z-vmlinux.a.list) members, $(wc -l < ctl-27z-builtin.sha256) builtin files, $(du -sh ctl-27z-builtin | cut -f1)"
