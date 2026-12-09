#!/bin/bash
# usage: cfg.sh <builddir> <FAST_XSECT ON|OFF> <FAST_POW ON|OFF>
FL="-fno-fast-math -ffp-contract=off -fno-math-errno -fexcess-precision=standard -fvisibility=hidden"
REL="-O2 -flto -fdata-sections -ffunction-sections -fipa-icf"
cmake -S ${OPENSWMM_SRC:?set OPENSWMM_SRC to the openswmm.engine checkout} -B "$1" -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="${DEPS_PREFIX:-/usr/local}" \
 -DCMAKE_C_FLAGS="$FL" -DCMAKE_CXX_FLAGS="$FL" -DCMAKE_C_FLAGS_RELEASE="$REL" -DCMAKE_CXX_FLAGS_RELEASE="$REL" \
 -DCMAKE_EXE_LINKER_FLAGS="-Wl,--gc-sections -flto" -DCMAKE_SHARED_LINKER_FLAGS="-Wl,--gc-sections -flto" -DCMAKE_MODULE_LINKER_FLAGS="-Wl,--gc-sections -flto" \
 -DOPENSWMM_WITH_GEOPACKAGE=OFF -DOPENSWMM_WITH_HDF5=OFF -DOPENSWMM_BUILD_2D=OFF -DOPENSWMM_BUILD_GPU_PLUGIN=OFF -DOPENSWMM_INSTALL=OFF \
 -DOPENSWMM_FAST_XSECT_LOOKUP="$2" -DOPENSWMM_FAST_MANNING_POW="$3"
