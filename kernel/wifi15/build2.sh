#!/bin/bash
# incremental rebuild in the same O= (after build.sh configured it)
set -e
K=/Volumes/rp4build/wt-wifi15; L=/Volumes/rp4build/out-wifi15; O=$L/obj
cd $K
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $L/build2.log 2>&1 || { echo BUILD-FAIL; grep -E "error|ERROR" $L/build2.log | head -30; exit 1; }
echo "BUILD-OK rel $(cat $O/include/config/kernel.release)"
T=$L/modfull; rm -rf $T
make O=$O ARCH=arm64 INSTALL_MOD_PATH=$T INSTALL_MOD_STRIP=1 DEPMOD=/bin/true modules_install > $L/modinst.log 2>&1
REL=$(cat $O/include/config/kernel.release)
/sbin/depmod -e -b $T -F $O/System.map $REL 2>&1 | tee $L/depmod.log
for m in connadp conninfra connfem wmt_chrdev_wifi wlan_drv_gen4m_6893 btif_drv bt_drv_6893; do
	f=$(find $T -name "$m.ko")
	echo "$m: $(stat -c %s $f) B depends=$(/sbin/modinfo -F depends $f) alias=[$(/sbin/modinfo -F alias $f | tr '\n' ' ')] parm=[$(/sbin/modinfo -F parm $f | tr '\n' ';')]"
done
