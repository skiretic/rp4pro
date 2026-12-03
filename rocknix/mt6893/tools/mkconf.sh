#!/bin/bash
# Build linux.aarch64.conf for ROCKNIX MT6893: image 19 .config + rocknix.fragment, olddefconfig on wt-rocknix.
set -e
W=/Volumes/rp4build/rocknix-mt6893-work
K=/Volumes/rp4build/wt-rocknix
O=$W/kobj
mkdir -p $O
cp /Volumes/rp4build/out-rp4pro/obj-19/.config $O/.config
cd $K
KCONFIG_CONFIG=$O/.config scripts/kconfig/merge_config.sh -m -O $O $O/.config $W/rocknix.fragment > $W/merge.log 2>&1
make -s O=$O ARCH=arm64 olddefconfig > $W/olddef.log 2>&1
# verify every fragment line survived
bad=0
while read -r l; do
  case "$l" in ''|'#'*) case "$l" in '# CONFIG_'*' is not set') ;; *) continue;; esac;; esac
  if ! grep -qxF -- "$l" $O/.config; then
    k=$(echo "$l" | sed -E 's/^# (CONFIG_[A-Z0-9_]+) is not set/\1/; s/=.*//')
    echo "NOT APPLIED: $l  -> $(grep -E "^$k=|^# $k is not set" $O/.config || echo undef)"; bad=1
  fi
done < $W/rocknix.fragment
echo "verify done bad=$bad"
