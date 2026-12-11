#!/bin/bash
# treeworker.sh <xmldir> <outdir> : run tree-v2 on every xml in reverse order, mkdir lock per tag
X=$1; O=$2
cd /c/workspace/PoB10-work/tree
for f in $(ls -r $X/*.xml); do t=$(basename $f .xml)
  [ -f $O/$t.xml ] && continue
  mkdir $O/lock/$t 2>/dev/null || continue
  ./run_c.sh C:/workspace/PoB10-work/tree/rebuild12.lua "$f" "$O" 1_0 0.75 - 116 fromempty=1 minres=0 minehp=0 ws1=24 ws2=24 maxsec=900
done
