#!/bin/bash
# solve_all.sh "<bodies kg_st ...>" [jobs at once] ["celebrate emote entrance"] [only these clips] : every celebration, emote, walk-out and hype on each muscle
# body -> batch/raw/<body> (solved) and batch/v3/<body> (hand directions set). The first five (solve5.sh) are solved again too.
export TEMP="D:\ClaudeScratch\tmp" TMP="D:\ClaudeScratch\tmp"
B="D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
A=D:/ClaudeScratch/animconv; cd "D:/Powerlifting Roblox"
JOBS=${2:-4}; KINDS=${3:-"celebrate emote entrance"}; ONLY=$4
hands() { x=$1; c=$2; d=$A/batch/raw/$x; v=$A/batch/v3/$x
  [ -f $d/$c.rbxmx ] || { echo "MISSING $x $c"; return; }
  cp $d/$c.rbxmx $v/ && MUSCLE_HAND_VARIANT=$(grep -h "^VARIANT " $d/celebrate.txt 2>/dev/null | head -1 | cut -d" " -f2) python art/scripts/muscle_hand_direction.py $v/$c.rbxmx art/animations/$c.rbxmx > $v/hands_$c.txt 2>&1; }
one() { x=$1; k=$2; kg=${x%_*}; st=${x#*_}; d=$A/batch/raw/$x; mkdir -p $d $A/batch/v3/$x
  case $k in celebrate) p=Celebrate_;; emote) p=Emote_;; entrance) p=Entrance_;; esac
  names=$(ls art/animations/$p*.rbxmx | xargs -n1 basename | sed "s/.rbxmx//"); [ -n "$ONLY" ] && names=$(for n in $names; do for o in $ONLY; do [ $n = $o ] && echo $n; done; done)
  [ -z "$names" ] && return
  short=$(echo "$names" | sed "s/^$p//"); t0=$(date +%s)
  if [ $k = entrance ]; then env CELEB_ENVELOPE=$A/env/$x.json LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st ANIM_OUT_DIR=$d "$B" -b --factory-startup --python art/scripts/entrance_animations.py > $d/$k.txt 2>&1
  else s=celebration_animations; [ $k = emote ] && s=emote_animations
    env CELEB_ENVELOPE=$A/env/$x.json LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st ANIM_OUT_DIR=$d "$B" -b --factory-startup --python art/scripts/$s.py -- "" $short > $d/$k.txt 2>&1; fi
  for c in $names; do hands $x $c; done
  echo "== $x $k: $(echo "$names" | wc -w) clips, $(( $(date +%s) - t0 )) s, $(grep -c Traceback $d/$k.txt) errors, held wrists: $(grep -l HELD $(for c in $names; do echo $A/batch/v3/$x/hands_$c.txt; done) 2>/dev/null | wc -l)"; }
n=0; for x in $1; do for k in $KINDS; do one $x $k & n=$((n+1)); [ $((n % JOBS)) = 0 ] && wait; done; done; wait; echo SOLVEDALL
