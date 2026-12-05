#!/bin/sh
# eem-ut31.sh [eem.c] [mcupm.c]: eem-ut.sh (28e, unchanged) for image 31 (ut31.c: 200 mV bound): host unit test of the 28e EEM computation (segment split, vendor interpolation, v1 clamp).
# Extracts eem_interp / eem_segments / eem_clamp and the constants from the kernel source, FY_26G26G from the driver, and
# runs T1 (plausible INIT02 results: invariants eff <= nominal, >= 600 mV, within 100 mV, non-rising), T2 (B 150 mV under
# nominal: must fall back to nominal), T3 (raw above nominal: eff = nominal), T4 (cold guard never lowers eff).
set -e
E=${1:-/Volumes/rp4build/wt-31/drivers/cpufreq/mediatek-cpufreq-mcupm-eem.c}
M=${2:-/Volumes/rp4build/wt-31/drivers/cpufreq/mediatek-cpufreq-mcupm.c}
D=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d)
python3 -I "$D/extract.py" "$E" > "$T/extracted.c"
python3 -I - "$M" "$T/fy.h" <<'PY'
import sys
s = open(sys.argv[1]).read(); a = s.index('static const u16 fy_26g26g'); b = s.index('};', a) + 2
open(sys.argv[2], 'w').write(s[a:b].replace('fy_26g26g[NR_DVFS * NR_FREQ][4]', 'fy[64][4]'))
PY
cp "$D/ut31.c" "$D/stub.h" "$T/"
cc -O2 -Wall -Wno-unused-function -o "$T/ut" "$T/ut31.c"
"$T/ut"; rc=$?; rm -rf "$T"; exit $rc
