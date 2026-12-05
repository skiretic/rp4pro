#!/bin/sh
# flash-boot.sh IMAGE SHA8 LOGFILE [REBOOT_CMD]
# Writes IMAGE to boot_a with mtkclient in ONE session and then sends the DA reset, so the handheld reboots
# out of download mode without a power hold. Refuses if the image's sha256 does not start with SHA8.
# REBOOT_CMD (run 4 s after mtkclient starts, to send the handheld through the preloader):
#   acm  = sysrq-b over the rp4pro console (default), adb = adb reboot, none = owner reboots it.
# Every flash still needs the owner's go at that moment (CLAUDE.md / TESTING s3).
set -e
IMG=$1; SHA8=$2; LOG=$3; RB=${4:-acm}
[ -f "$IMG" ] || { echo "no image $IMG"; exit 1; }
h=$(shasum -a 256 "$IMG" | cut -c1-8)
[ "$h" = "$SHA8" ] || { echo "sha256 $h != $SHA8: refusing"; exit 1; }
. /Volumes/rp4build/mtkvenv/bin/activate
mtk multi "w boot_a $IMG;reset" > "$LOG" 2>&1 &
MP=$!
sleep 4
case $RB in
	acm) cd /Volumes/external2/rp4pro && timeout 8 python3 tools/acm/acm2.py 'sync; echo b > /proc/sysrq-trigger' 2 >/dev/null 2>&1 || true ;;
	adb) adb reboot || true ;;
	none) ;;
esac
wait $MP || true
grep -E "Wrote|rror|eset" "$LOG" | tail -4
