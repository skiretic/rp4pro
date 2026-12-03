#!/bin/bash
# Extract the RP4 Pro Wi-Fi/BT firmware (connsys soc3_0) from our own dumps into a
# rootfs-overlay-shaped tree OUTSIDE this repo.  The blobs are vendor files: never
# commit them, never publish them.
#
#   tools/wifi-firmware.sh                  -> $OUT/lib/firmware/...
#   OUT=/some/dir tools/wifi-firmware.sh
#
# Inputs (read only, debugfs from e2fsprogs, no mounting):
#   VENDOR=/Volumes/rp4build/audio-vendor/vendor_a.img      ext4 vendor_a (fw 1.0.0.167), /firmware/*
#   NVDATA=/Volumes/external2/rp4pro/dumps/fw167-adb/nvdata.img  ext4 nvdata, /APCFG/APRDEB/{WIFI,BT_Addr}
# Output layout (what wlan_drv_gen4m_6893 / conninfra / bt_drv_6893 request):
#   lib/firmware/WIFI_RAM_CODE_soc3_0_1a_1.bin
#   lib/firmware/soc3_0_{patch_wmmcu,ram_wmmcu,ram_wifi}_1a_1_hdr.bin
#   lib/firmware/soc3_0_ram_mcu_1a_1_hdr.bin           (Wi-Fi and BT)
#   lib/firmware/soc3_0_ram_bt_1a_1_hdr.bin, soc3_0_ram_bt_1_1_hdr.bin (BT)
#   lib/firmware/BT_FW.cfg + bt.cfg (same file; the driver opens bt.cfg)
#   lib/firmware/mediatek/mt6893/WIFI     = nvdata APCFG/APRDEB/WIFI (6146 B NVRAM)
#   lib/firmware/mediatek/mt6893/BT_Addr  = first 6 bytes of nvdata BT_Addr, REVERSED
# Left out on purpose: conninfra.cfg (co_clock_flag=1: COTMS without a modem is
# unverified, research/wifi-bt.md), WMT_SOC.cfg (old WMT stack, not built),
# FM/GPS files, soc3_0_ram_mcu_e1_hdr.bin (E1 ECO, unused).
#
# Use: rootfs - EXTRA_OVERLAY=$OUT BASE=... IMG_DIR=... tools/rootfs-reoverlay.sh,
#      or copy $OUT/lib/firmware/* to /lib/firmware on the running device (as root).
# Runs inside the OrbStack VM "debian"; on macOS it re-execs itself there.
set -euo pipefail
if [ "$(uname -s)" != Linux ]; then
	exec orb -m debian env OUT="${OUT:-}" VENDOR="${VENDOR:-}" NVDATA="${NVDATA:-}" \
		bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi

VENDOR=${VENDOR:-/Volumes/rp4build/audio-vendor/vendor_a.img}
NVDATA=${NVDATA:-/Volumes/external2/rp4pro/dumps/fw167-adb/nvdata.img}
OUT=${OUT:-/Volumes/rp4build/wifi-fw}
DEBUGFS=$(command -v debugfs || echo /sbin/debugfs)
case "$OUT" in /Volumes/external2/rp4pro|/Volumes/external2/rp4pro/*)
	echo "OUT must be outside the project repo (vendor blobs)"; exit 1 ;; esac
for f in "$VENDOR" "$NVDATA"; do [ -r "$f" ] || { echo "missing $f"; exit 1; }; done

FW=$OUT/lib/firmware
rm -rf "$OUT"
mkdir -p "$FW/mediatek/mt6893"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

dump() {	# image src dst expected_size
	"$DEBUGFS" -R "dump $2 $3" "$1" > /dev/null 2>"$TMP/err" || true
	[ -s "$3" ] || { echo "FAIL: $2 not extracted from $1"; cat "$TMP/err"; exit 1; }
	local sz; sz=$(stat -c %s "$3")
	[ "$sz" = "$4" ] || { echo "FAIL: $2 is $sz B, expected $4 (different firmware build?)"; exit 1; }
}

# name size (fw 1.0.0.167, research/wifi-bt.md section 3)
while read -r n s; do
	dump "$VENDOR" "/firmware/$n" "$FW/$n" "$s"
done <<'EOF'
WIFI_RAM_CODE_soc3_0_1a_1.bin 958040
soc3_0_patch_wmmcu_1a_1_hdr.bin 5726
soc3_0_ram_wifi_1a_1_hdr.bin 296916
soc3_0_ram_wmmcu_1a_1_hdr.bin 49868
soc3_0_ram_mcu_1a_1_hdr.bin 165376
soc3_0_ram_bt_1a_1_hdr.bin 671816
soc3_0_ram_bt_1_1_hdr.bin 671624
BT_FW.cfg 443
EOF
cp "$FW/BT_FW.cfg" "$FW/bt.cfg"

dump "$NVDATA" /APCFG/APRDEB/WIFI "$FW/mediatek/mt6893/WIFI" 6146
dump "$NVDATA" /APCFG/APRDEB/BT_Addr "$TMP/BT_Addr.nv" 440
# NV item: first 6 bytes = BD address in display order; the driver wants them reversed.
python3 -I - "$TMP/BT_Addr.nv" "$FW/mediatek/mt6893/BT_Addr" <<'PY'
import sys
a = open(sys.argv[1], 'rb').read()[:6]
if a in (b'\0' * 6, b'\xff' * 6):
    sys.exit("FAIL: BT_Addr NV item is blank")
if a[0] & 1:
    sys.exit("FAIL: BT_Addr first byte is multicast (%02x): not display order?" % a[0])
open(sys.argv[2], 'wb').write(a[::-1])
print("BD address %s (file bytes %s)" % (':'.join('%02X' % b for b in a), a[::-1].hex()))
PY

chmod 0644 "$FW"/*.bin "$FW"/*.cfg "$FW/mediatek/mt6893/"*
(cd "$OUT" && find lib -type f | sort | xargs sha256sum) > "$OUT/SHA256SUMS"
echo "== $OUT (vendor blobs: keep out of git)"
cat "$OUT/SHA256SUMS"
