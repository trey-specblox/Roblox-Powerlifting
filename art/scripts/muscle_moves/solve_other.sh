#!/bin/bash
# solve_other.sh "<bodies kg_st ...>" [jobs] ["chalk nationals hercules carry crate shirt ceremony"] : the player's other clips (chalking up, the Nationals
# flow state and curtain, the Hercules hold, the food tray, the crate, the bench shirt's arms, the medal ceremony) on each muscle body -> batch/oraw/<body>.
export TEMP="D:\ClaudeScratch\tmp" TMP="D:\ClaudeScratch\tmp"
B="D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
A=D:/ClaudeScratch/animconv; cd "D:/Powerlifting Roblox"
JOBS=${2:-4}; KINDS=${3:-"chalk nationals hercules carry crate shirt"}
one() { x=$1; k=$2; kg=${x%_*}; st=${x#*_}; d=$A/batch/oraw/$x; mkdir -p $d
  case $k in nationals) s=nationals_flow_animation;; hercules|carry|crate|shirt|chalk|ceremony) s=${k}_animations;; esac
  [ $k = ceremony ] && export CER_MEDAL_D=$(python -c "import json;print(json.load(open('$A/ceremony_fit.json'))['$x'])")
  env CELEB_ENVELOPE=$A/env/$x.json LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st ANIM_OUT_DIR=$d "$B" -b --factory-startup --python art/scripts/$s.py > $d/$k.txt 2>&1
  echo "== $x $k: $(grep -c Traceback $d/$k.txt) errors"; }
n=0; for x in $1; do for k in $KINDS; do one $x $k & n=$((n+1)); [ $((n % JOBS)) = 0 ] && wait; done; done; wait; echo OTHERALL
