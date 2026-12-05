#!/bin/sh
# vmargin-ut.sh DRIVER.c [-p] - extract the OPP table and the vmargin functions from the MCUPM cpufreq driver source
# and run vmargin-ut.c on them (Mac or build VM, needs cc + python3; nothing on the handheld).  Exit 0 = pass.
# Example: sh tools/stress/vmargin-ut.sh /Volumes/rp4build/wt-boot23u/drivers/cpufreq/mediatek-cpufreq-mcupm.c -p
set -e
SRC=${1:?usage: vmargin-ut.sh DRIVER.c [-p]}
HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
python3 -I - "$SRC" "$W/vmargin-extract.h" <<'PY'
import sys
src = open(sys.argv[1]).read()
def grab(start, end, keep_end=True):
    i = src.index(start); j = src.index(end, i)
    return src[i:j + (len(end) if keep_end else 0)]
parts = [
    grab('#define VMARGIN_MAX', 'static unsigned int vmargin;\n'),
    grab('static unsigned int vmargin_mask = ', ';\n'),
    '#define NR_FREQ 16\n#define NR_DVFS 4\n',
    grab('static const u16 fy_26g26g[NR_DVFS * NR_FREQ][4] = {', '\n};\n'),
    grab('static const u16 (*dvfs_row(int dvfs, int idx))[4]', '\n}\n'),
    grab('/* vproc of an OPP in PMIC steps', 'static int cpu_to_cluster', False),
]
open(sys.argv[2], 'w').write('\n'.join(parts))
PY
grep -q '^static unsigned int vmargin;$' "$W/vmargin-extract.h" || { echo "vmargin default is not 0 in $SRC"; exit 1; }
cp "$HERE/vmargin-ut.c" "$W/"
${CC:-cc} -Wall -Wextra -O1 -o "$W/ut" "$W/vmargin-ut.c"
"$W/ut" $2
