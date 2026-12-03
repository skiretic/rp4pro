#!/bin/bash
# suspend stage-1 check build: image 14 config (rp4pro_defconfig + rp4pro_drm_gpu_audio) + rp4pro-suspend
set -e
K=/Volumes/rp4build/wt-suspend; O=/Volumes/rp4build/out-suspend/obj; L=/Volumes/rp4build/out-suspend
cd $K
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config > $L/cfg.log 2>&1
grep -E "^(# )?CONFIG_(SUSPEND|PM_SLEEP|PM_DEBUG|PM_SLEEP_DEBUG|CPU_IDLE|ARM_PSCI_CPUIDLE|DT_IDLE_STATES|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO)[= ]" $O/.config
grep "^CONFIG_CMDLINE=" $O/.config
make O=$O ARCH=arm64 -j12 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $L/build.log 2>&1
echo "main build exit 0"
make O=$O ARCH=arm64 -j12 W=1 drivers/cpuidle/dt_idle_states.o drivers/watchdog/mtk_wdt.o sound/soc/mediatek/mt8192/mt6893-rp4pro.o > $L/w1.log 2>&1
echo "W=1 exit 0"
