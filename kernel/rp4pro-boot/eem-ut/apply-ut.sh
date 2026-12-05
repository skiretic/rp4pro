#!/bin/sh
# apply-ut.sh [eem.c] [mcupm.c]: host unit test of the 28a apply/fallback logic (eem_apply_refusal, mcupm_eem_effective,
# the driver's eem_tbl_check), extracted from the kernel source with extract-apply.py; cases in apply-ut.c.
set -e
E=${1:-/Volumes/rp4build/wt-svs/drivers/cpufreq/mediatek-cpufreq-mcupm-eem.c}
M=${2:-/Volumes/rp4build/wt-svs/drivers/cpufreq/mediatek-cpufreq-mcupm.c}
D=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
python3 -I "$D/extract-apply.py" "$E" "$M" > "$T/extracted.c"
cp "$D/apply-ut.c" "$D/stub.h" "$T/"
cc -O2 -Wall -Wno-unused-function -o "$T/ut" "$T/apply-ut.c"
set +e; "$T/ut"; rc=$?; rm -rf "$T"; exit $rc
