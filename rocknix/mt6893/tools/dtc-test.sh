#!/bin/bash
# dtc build-test of a board tree: cpp + dtc, as the kernel's dtc rule does (no kernel build).
# Usage: dtc-test.sh <kernel tree> <dts relative to tree> <out.dtb>
set -e
K=$1; D=$2; O=$3
cd $K
cpp -nostdinc -I include -I arch/arm64/boot/dts -I arch/arm64/boot/dts/mediatek -I scripts/dtc/include-prefixes \
    -undef -D__DTS__ -x assembler-with-cpp -o $O.pre.dts $D
dtc -@ -I dts -O dtb -o $O -Wno-unit_address_vs_reg -Wno-avoid_unnecessary_addr_size -Wno-unique_unit_address $O.pre.dts 2> $O.warn || { cat $O.warn; exit 1; }
echo "dtc OK: $O ($(stat -c %s $O) bytes), warnings: $(grep -c Warning $O.warn || true)"
