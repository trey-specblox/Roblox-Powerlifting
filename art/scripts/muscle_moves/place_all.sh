#!/bin/bash
# place_all.sh "<bodies kg_st ...>" [jobs] [only these clips] : batch/v3 (hand directions set) -> batch/v4 (hands placed where the approved move has them).
# Walk-outs keep their own arms: no hand meets anything in them.
A=D:/ClaudeScratch/animconv; cd "D:/Powerlifting Roblox"; JOBS=${2:-10}; n=0
for x in $1; do mkdir -p $A/batch/v4/$x; for f in $A/batch/v3/$x/*.rbxmx; do c=$(basename $f .rbxmx)
  [ -n "$3" ] && ! echo " $3 " | grep -q " $c " && continue
  case $c in Entrance_Walk_*) cp $f $A/batch/v4/$x/; continue;; esac
  python art/scripts/muscle_moves/hands_place.py $f art/animations/$c.rbxmx $x $A/batch/v4/$x/$c.rbxmx > $A/batch/v4/$x/place_$c.txt 2>&1 & n=$((n+1)); [ $((n % JOBS)) = 0 ] && wait
done; done; wait; grep -L PLACED $A/batch/v4/*/place_*.txt; echo PLACEDALL
