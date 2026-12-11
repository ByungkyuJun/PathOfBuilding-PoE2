#!/bin/bash
# pipeworker.sh <dir> : per skeleton xml: gear-gen starter -> tree-v2 rebuild13 (EHP 20000, elemental res 75 incl. gear). mkdir lock per tag.
D=$1; mkdir -p $D/gt $D/bal $D/lock
for f in $D/xml/*.xml; do t=$(basename $f .xml)
  mkdir $D/lock/$t 2>/dev/null || continue
  POB=/c/workspace/PathOfBuilding-PoE2-1.0c /c/workspace/PoB10-work/gear/run.sh "$f" $D/gt "$t" starter > $D/gt/$t.out 2>&1 < /dev/null
  [ -f $D/gt/$t.xml ] || { echo "NOGEAR $t" >> $D/pipe.err; continue; }
  ( cd /c/workspace/PoB10-work/tree && ./run_c.sh C:/workspace/PoB10-work/tree/rebuild13.lua "$D/gt/$t.xml" $D/bal 1_0 0.75 - 116 fromempty=1 minres=75 minehp=20000 ws1=24 ws2=24 maxsec=900 < /dev/null )
done
