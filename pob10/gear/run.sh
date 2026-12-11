#!/bin/bash
# run.sh <xml> <outdir> <tag> [tier] [k=v ...]   (PoB tree: $POB, default 1.0b)
POB="${POB:-/c/workspace/PathOfBuilding-PoE2-1.0b}"
LJ="${LUAJIT:-/c/workspace/PoB-KR-build/build/vcpkg_installed/x64-windows/include/luajit/luajit.exe}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLS="${TOOLS:-C:/workspace/PoB10-work/tools}"
cd "$POB/src" && PATH="$POB/runtime:$PATH" "$LJ" "$(cygpath -m "$HERE/fit.lua")" "$TOOLS" "$@"
