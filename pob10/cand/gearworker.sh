#!/bin/bash
# gearworker.sh <treedir> <outdir> : starter gear on each finished tree xml (lock per tag); loops until treedir/DONE and nothing left
T=$1; O=$2; mkdir -p $O/lock
while true; do
  n=0
  for f in $T/*.xml; do t=$(basename $f .xml)
    [ -f $T/$t.txt ] && grep -q "^DONE" $T/$t.txt || continue
    mkdir $O/lock/$t 2>/dev/null || continue
    n=1
    POB=/c/workspace/PathOfBuilding-PoE2-1.0c /c/workspace/PoB10-work/gear/run.sh "C:/workspace/PoB10-work/cand/st9/tree/$t.xml" C:/workspace/PoB10-work/cand/st9/gt "$t" starter > $O/$t.out 2>&1
  done
  [ $n = 0 ] && [ -f $T/ALLDONE ] && break
  [ $n = 0 ] && sleep 20
done
