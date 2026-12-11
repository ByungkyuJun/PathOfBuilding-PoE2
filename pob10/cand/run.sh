#!/bin/bash
# usage: [POB=/c/workspace/PathOfBuilding-PoE2-1.0b] run.sh script.lua args...   (runs in PoB src with tools dir as arg1)
POB=${POB:-/c/workspace/PathOfBuilding-PoE2-1.0c}
S=$1; shift
cd $POB/src && PATH="$POB/runtime:$PATH" /c/workspace/PoB-KR-build/build/vcpkg_installed/x64-windows/include/luajit/luajit.exe "C:/workspace/PoB10-work/cand/$S" C:/workspace/PoB10-work/tools "$@" 2>&1 | grep -v "^Loading\|^Unicode\|^Processing\|loaded$\|^Startup"
