#!/bin/bash
# wifi15 check build: image 14 config (rp4pro_defconfig + rp4pro_drm_gpu_audio.config)
# + rp4pro_wifi.config (connectivity stack as modules).  Image + modules + dtb.
# Run: orb -m debian bash /Volumes/rp4build/out-wifi15/build.sh
set -e
K=/Volumes/rp4build/wt-wifi15; L=/Volumes/rp4build/out-wifi15; O=$L/obj
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config > $L/cfg.log 2>&1
# the audio fragment pins initramfs-11.cpio: reuse image 14's cpio (check build only)
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE /Volumes/rp4build/out-rp4pro/initramfs-14.cpio
make O=$O ARCH=arm64 olddefconfig >> $L/cfg.log 2>&1
grep -E "^(# )?CONFIG_(MTK_COMBO|MTK_COMBO_CHIP_CONSYS_6893|MTK_COMBO_WIFI|MTK_COMBO_BT|MTK_BTIF|BT|BT_HIDP|UHID|CFG80211|RFKILL|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO)[= ]" $O/.config
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $L/build.log 2>&1
echo "BUILD-OK rel $(cat $O/include/config/kernel.release)"
T=$L/modfull; rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $L/modinst.log 2>&1
REL=$(cat $O/include/config/kernel.release)
/sbin/depmod -e -b $T -F $O/System.map $REL 2>&1 | tee $L/depmod.log
for m in connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893; do
	f=$(find $T -name "$m.ko")
	echo "$m: $(stat -c %s $f) B depends=$(/sbin/modinfo -F depends $f) alias=$(/sbin/modinfo -F alias $f | tr '\n' ' ')"
done
