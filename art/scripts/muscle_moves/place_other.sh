#!/bin/bash
# place_other.sh "<bodies>" [jobs] : batch/oraw (solve_other.sh) -> batch/other: the approved hand directions on every clip; the claps, the curtain and
# the chalk bowl also get their hands placed where the approved move has them (hands_place.py).
A=D:/ClaudeScratch/animconv; cd "D:/Powerlifting Roblox"; JOBS=${2:-8}; export PYTHONIOENCODING=utf8
one() { x=$1; c=$2; o=$A/batch/other/$x; mkdir -p $o; cp $A/batch/oraw/$x/$c.rbxmx $o/$c.rbxmx
  [ $c = BenchShirt_ArmsForward ] && return
  python art/scripts/muscle_hand_direction.py $o/$c.rbxmx art/animations/$c.rbxmx > $o/hands_$c.txt 2>&1
  case $c in Chalk_Lifter|Nationals_CurtainPart) python art/scripts/muscle_moves/hands_place.py $o/$c.rbxmx art/animations/$c.rbxmx $x $o/$c.rbxmx > $o/place_$c.txt 2>&1;; esac; }
n=0; for x in $1; do for c in Chalk_Lifter Nationals_FlowState Nationals_CurtainPart Hold_Hercules Hold_HerculesDrop Carry_FoodTray Crate_Open BenchShirt_ArmsForward; do one $x $c & n=$((n+1)); [ $((n % JOBS)) = 0 ] && wait; done; done; wait; echo OTHERPLACED
