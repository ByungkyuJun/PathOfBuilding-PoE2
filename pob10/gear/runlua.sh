#!/bin/bash
# runlua.sh <script.lua> args...   (POB env selects the PoB tree, default 1.0b)
POB="${POB:-/c/workspace/PathOfBuilding-PoE2-1.0b}"
LJ="${LUAJIT:-/c/workspace/PoB-KR-build/build/vcpkg_installed/x64-windows/include/luajit/luajit.exe}"
HERE="$(cd "$(dirname "$0")" && pwd)"
S="$1"; shift
cd "$POB/src" && PATH="$POB/runtime:$PATH" "$LJ" "$(cygpath -m "$HERE/$S")" "${TOOLS:-C:/workspace/PoB10-work/tools}" "$@"
