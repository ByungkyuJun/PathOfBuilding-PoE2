#!/bin/bash
# stage 1: run gen.lua over all rows of <dir>/cands.tsv in P parallel chunks (default 8). POB=... selects the PoB tree.
DIR=${1:-C:/workspace/PoB10-work/cand/s1run}; P=${2:-8}
N=$(wc -l < "$DIR/cands.tsv")
CH=$(( (N + P - 1) / P ))
for i in $(seq 0 $((P-1))); do
  FROM=$(( i*CH + 1 )); TO=$(( (i+1)*CH ))
  [ $FROM -gt $N ] && break
  ( cd /c/workspace/PoB10-work/cand && ./run.sh gen.lua run "$DIR" $FROM $TO c$i > "$DIR/run_c$i.out" 2>&1 ) &
done
wait
echo "ALL DONE $(date)"
