#!/bin/bash
# magusworker.sh <dir> : Demon Magus rows again: group 1 (Magus + spell) out of Full DPS so tree-v2 optimises the minion
# (FullDPS would count the player's copy of the socketed spell, which the player never casts). gear kept from <dir>/gt.
D=$1; mkdir -p $D/mg/xml $D/mg/bal $D/mg/lock
for f in $D/gt/*DemonMagus*.xml; do t=$(basename $f .xml)
  mkdir $D/mg/lock/$t 2>/dev/null || continue
  python -c "import sys,re;s=open(sys.argv[1],encoding='utf-8').read();s=s.replace('includeInFullDPS=\"true\"','includeInFullDPS=\"false\"',1);open(sys.argv[2],'w',encoding='utf-8').write(s)" "$f" "$D/mg/xml/$t.xml"
  ( cd /c/workspace/PoB10-work/tree && ./run_c.sh C:/workspace/PoB10-work/tree/rebuild13.lua "$D/mg/xml/$t.xml" $D/mg/bal 1_0 0.75 - 116 fromempty=1 minres=75 minehp=20000 ws1=24 ws2=24 maxsec=900 < /dev/null )
done
