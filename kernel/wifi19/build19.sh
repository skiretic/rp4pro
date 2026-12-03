#!/bin/bash
# rp4pro-wifi19: rebuild only wlan_drv_gen4m_6893.ko against image 18's config + symbols,
# with image 18's exact kernel release so it loads on image 18 (vermagic) without a new boot image.
set -e
K=/Volumes/rp4build/wt-wifi19
R=/Volumes/rp4build/out-wifi19
O=$R/obj
S=/Volumes/rp4build/out-rp4pro/obj-18
REL18=$(cat $S/include/config/kernel.release)
mkdir -p $O
cp $S/.config $O/.config
cd $K
scripts/config --file $O/.config --set-str LOCALVERSION "-rp4pro-g8730b00ab852" --disable LOCALVERSION_AUTO
make O=$O ARCH=arm64 LOCALVERSION= olddefconfig > $R/cfg.log 2>&1
make O=$O ARCH=arm64 LOCALVERSION= -j11 modules_prepare > $R/prep.log 2>&1
REL=$(cat $O/include/config/kernel.release)
echo "rel $REL (image 18: $REL18)"
[ "$REL" = "$REL18" ] || { echo "release mismatch"; exit 1; }
cp $S/Module.symvers $O/Module.symvers
make O=$O ARCH=arm64 LOCALVERSION= -j11 M=drivers/misc/mediatek/connectivity modules > $R/mod.log 2>&1 || { tail -40 $R/mod.log; exit 1; }
find $O/drivers/misc/mediatek/connectivity -name '*.ko'
