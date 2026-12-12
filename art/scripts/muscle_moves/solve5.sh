#!/bin/bash
# solve5.sh "<bodies kg_st ...>" : the five proof clips per muscle body -> v2/<body> (solved) and v3/<body> (hand directions set)
export TEMP="D:\ClaudeScratch\tmp" TMP="D:\ClaudeScratch\tmp"
B="D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
A=D:/ClaudeScratch/animconv; cd "D:/Powerlifting Roblox"
one() { x=$1; kg=${x%_*}; st=${x#*_}; d=$A/v2/$x; w=$A/walk/$x; mkdir -p $d $w $A/v3/$x
  env CELEB_ENVELOPE=$A/env/$x.json LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st ANIM_OUT_DIR=$d "$B" -b --factory-startup --python art/scripts/celebration_animations.py -- "" FistSalute ChalkClapPump OneKneeFistPumps MissHandsOnHead > $d/log.txt 2>&1
  env LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st ANIM_OUT_DIR=$w "$B" -b --factory-startup --python art/scripts/entrance_animations.py > $w/log.txt 2>&1
  cp $w/Entrance_Walk_Swagger.rbxmx $d/
  for c in Celebrate_FistSalute Celebrate_ChalkClapPump Celebrate_OneKneeFistPumps Celebrate_MissHandsOnHead Entrance_Walk_Swagger; do
    cp $d/$c.rbxmx $A/v3/$x/ && MUSCLE_HAND_VARIANT=$(grep -h "^VARIANT " $d/log.txt | head -1 | cut -d" " -f2) python art/scripts/muscle_hand_direction.py $A/v3/$x/$c.rbxmx art/animations/$c.rbxmx > $A/v3/$x/hands_$c.txt 2>&1
  done
  echo "== $x"; grep -h "CHECK" $d/log.txt | cut -c1-200; grep -h "HELD\|Traceback" $A/v3/$x/hands_*.txt $d/log.txt | cut -c1-220
}
for x in $1; do one $x & done; wait; echo SOLVED
