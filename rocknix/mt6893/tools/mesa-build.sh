#!/bin/bash
# Build-test Mesa 26.2.4 + ROCKNIX patches + MT6893 G77 patch, panfrost only, native aarch64 (OrbStack VM).
set -e
W=/Volumes/rp4build/rocknix-mt6893-work
S=$W/mesa-src/mesa-mesa-26.2.4
B=$W/mesa-build
cd $S
meson setup $B --wipe -Dbuildtype=release -Dprefix=/usr \
  -Dgallium-drivers=panfrost -Dvulkan-drivers= -Dplatforms=wayland \
  -Dglx=disabled -Dopengl=true -Dgles1=disabled -Dgles2=enabled -Degl=enabled -Dgbm=enabled \
  -Dllvm=enabled -Dshared-llvm=enabled -Dgallium-rusticl=false -Dgallium-va=disabled \
  -Dvideo-codecs= -Dvalgrind=disabled -Dlibunwind=disabled -Dlmsensors=disabled \
  -Dbuild-tests=false -Dmicrosoft-clc=disabled -Dshader-cache=enabled \
  -Dmesa-clc=${MESA_CLC:-auto} -Dprecomp-compiler=${PRECOMP:-auto} -Dtools=panfrost $EXTRA
ninja -C $B ${TARGETS}
