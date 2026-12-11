#!/bin/bash
# balworker.sh : tree-v2 again on tree+starter-gear builds with an EHP floor (minehp=20000, minres=75 incl. gear)
cd /c/workspace/PoB10-work/tree
for t in $(cat /c/workspace/PoB10-work/cand/st9/top14.txt); do t=${t%.xml}
  mkdir /c/workspace/PoB10-work/cand/st9/bal/lock/$t 2>/dev/null || continue
  ./run_c.sh C:/workspace/PoB10-work/tree/rebuild12.lua "C:/workspace/PoB10-work/cand/st9/gt/$t.xml" C:/workspace/PoB10-work/cand/st9/bal 1_0 0.75 - 116 fromempty=1 minres=75 minehp=20000 ws1=24 ws2=24 maxsec=900
done
