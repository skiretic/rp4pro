#!/bin/sh
# apply-ut31.sh [eem.c] [mcupm.c] [raw]: host unit test of the image-31 apply/fallback logic (eem_apply_refusal, mcupm_eem_effective,
# the driver's eem_tbl_check), extracted from the kernel source with extract-apply.py; cases in apply-ut31.c (apply-ut.sh / apply-ut.c = the 28a test, unchanged); [raw] = the 28e raw INIT02 codes.
set -e
E=${1:-/Volumes/rp4build/wt-31/drivers/cpufreq/mediatek-cpufreq-mcupm-eem.c}
M=${2:-/Volumes/rp4build/wt-31/drivers/cpufreq/mediatek-cpufreq-mcupm.c}
RAW=${3:-$(cd "$(dirname "$0")/../../.." && pwd)/research/captures/run28e/raw-boot1.txt}
D=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
python3 -I "$D/extract-apply.py" "$E" "$M" > "$T/extracted.c"
cp "$D/apply-ut31.c" "$D/stub.h" "$T/"
cc -O2 -Wall -Wno-unused-function -o "$T/ut" "$T/apply-ut31.c"
set +e; "$T/ut" "$RAW"; rc=$?; rm -rf "$T"; exit $rc
