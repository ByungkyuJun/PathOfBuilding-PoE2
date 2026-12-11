#!/bin/bash
# run.sh <script.lua> <xml> <outdir> [target=0_5] [dpsShare] [level] [points] [extra args...]
s="$1"; f="$2"; o="$3"; tag=$(basename "$f" .xml); shift 3
tgt="${1:-0_5}"; ds="${2:-0.75}"; lv="${3:-}"; pt="${4:-123}"; shift 4 2>/dev/null
mkdir -p "$o"
cd /c/workspace/PathOfBuilding-PoE2-1.0b/src
PATH="/c/workspace/PathOfBuilding-PoE2-1.0b/runtime:$PATH" timeout 3600 /c/workspace/PoB-KR-build/build/vcpkg_installed/x64-windows/include/luajit/luajit.exe "$s" "C:/workspace/PoB10-work/tools" "$f" "$o" "$tag" "$ds" "$lv" "$pt" "$tgt" "$@" > "$o/$tag.log" 2>&1
