#!/bin/bash
# =====================================================================
#  build.sh  --  translate + compile cache_simulator.sitar
#
#  usage:  ./build.sh                 -> build/sim        (logging on)
#          ./build.sh --no-logging    -> build_nolog/sim  (logs compiled out)
#
#  It only runs the two Sitar commands:
#      sitar translate cache_simulator.sitar   (.sitar -> C++ in Output/)
#      sitar compile                           (C++ -> executable)
#  The generated C++ is never edited by hand.
# =====================================================================
set -e
LOGFLAG=${1:---logging}

# Sitar tools (installed by ../setup/install_sitar.sh)
export PATH=$HOME/bin:$HOME/sitar/scripts:$PATH
export LD_LIBRARY_PATH=$HOME/sitar/translator/antlr3Cruntime/build/lib:$LD_LIBRARY_PATH

ROOT=$(cd "$(dirname "$0")" && pwd)
BUILD=$ROOT/build
[ "$LOGFLAG" = "--no-logging" ] && BUILD=$ROOT/build_nolog
mkdir -p "$BUILD"
cd "$BUILD"

sitar translate "$ROOT/cache_simulator.sitar"
# -b obj: private object folder, so logging / no-logging builds never mix
sitar compile -o sim -b obj --cflags="-O2" $LOGFLAG

echo "Built: $BUILD/sim"
