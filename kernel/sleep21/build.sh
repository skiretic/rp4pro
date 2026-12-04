#!/bin/bash
# sleep21 check build: image 19 config (rp4pro_defconfig + rp4pro_drm_gpu_audio + rp4pro_wifi) on branch
# rp4pro-sleep21 (worktree /Volumes/rp4build/wt-sleep21), own obj dir.  No initramfs (check build only;
# the integrator packs images).  Run: orb -m debian bash /Volumes/external2/rp4pro/kernel/sleep21/build.sh
set -e
K=/Volumes/rp4build/wt-sleep21; L=/Volumes/rp4build/out-sleep21; O=$L/obj
cd $K
test -z "$(git status --porcelain --untracked-files=no)" || { echo "tree dirty"; exit 1; }
make O=$O ARCH=arm64 rp4pro_defconfig rp4pro_drm_gpu_audio.config rp4pro_wifi.config > $L/cfg.log 2>&1
$K/scripts/config --file $O/.config --set-str INITRAMFS_SOURCE ""
make O=$O ARCH=arm64 olddefconfig >> $L/cfg.log 2>&1
grep -E "^(# )?CONFIG_(SUSPEND|PM_SLEEP|PM_DEBUG|CPU_IDLE|ARM_PSCI_CPUIDLE|ARM_PSCI_CPUIDLE_DOMAIN|DT_IDLE_STATES|MTK_TIMER|TIMER_OF|MEDIATEK_WATCHDOG|MT6893_EMBEDDED_DTB_RP4PRO_DRM_GPU_AUDIO)[= ]" $O/.config
grep -q 'mem_sleep_default=s2idle ' $O/.config || { echo "cmdline lacks mem_sleep_default=s2idle"; exit 1; }
make O=$O ARCH=arm64 -j11 Image modules mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb > $L/build.log 2>&1
echo "main build exit 0, rel $(cat $O/include/config/kernel.release)"
make O=$O ARCH=arm64 -j11 W=1 drivers/cpuidle/cpuidle-psci.o drivers/watchdog/mtk_wdt.o > $L/w1.log 2>&1
echo "W=1 exit 0"; grep -c "warning:" $L/w1.log || true
D=$O/arch/arm64/boot/dts/mediatek/mt6893-retroid-rp4pro-drm-gpu-audio.dtb
dtc -I dtb -O dts $D 2>/dev/null > $L/board.dts
echo "s2idle-state props: $(grep -c 'linux,s2idle-state' $L/board.dts) (want 6)"
echo "default-off props: $(grep -c 'linux,cpuidle-default-off' $L/board.dts) (want 6)"
grep -A6 'sys_timer@10017000' $L/board.dts
grep -B1 -A4 'rp4-clk13m' $L/board.dts
grep -a -c 'linux,s2idle-state' $O/vmlinux >/dev/null && echo "vmlinux has the s2idle-state string"
grep -a -o 'sleep guard: watchdog stays on' $O/vmlinux | head -1
grep -a -o 'rp4pro-drm-gpu-audio' $O/arch/arm64/boot/Image | head -1 || true
