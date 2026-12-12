#!/bin/bash
# qa.sh <solve folder under animconv> <tag> "<bodies kg_st ...>" "<clips>" : anim_qa numbers + tiles for celebrations on muscle bodies
export TEMP="D:\ClaudeScratch\tmp" TMP="D:\ClaudeScratch\tmp"
B="D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
A=D:/ClaudeScratch/animconv; R=D:/ClaudeScratch/refit; ROW=$1; TAG=$2; BODIES="$3"; CLIPS="$4"
cd "D:/Powerlifting Roblox"
one() { x=$1; clip=$2; kg=${x%_*}; st=${x#*_}; b=plain; [ $st = 1 ] && b=max
  blend=$R/bodies/c${kg}_$b.blend; for k in bodies_mid bodies_fat; do [ -f $R/$k/c${kg}_$b.blend ] && blend=$R/$k/c${kg}_$b.blend; done
  o=$A/qa_$TAG/${x}_$clip; mkdir -p $o
  case $clip in
    Celebrate_FistSalute) L="QA_TIMES=0.4:fist_up,1.45:held QA_SHAPES=Left:Open:0:9;Right:Open:0:0.2;Right:Fist:0.2:1.9;Right:Open:1.9:9";;
    Celebrate_ChalkClapPump) L="QA_TIMES=0.42:clap,0.85:coming_down,1.75:pump_up,2.0:pump_down QA_SHAPES=Left:Open:0:9;Right:Open:0:1.6;Right:Fist:1.6:2.45;Right:Open:2.45:9";;
    Celebrate_OneKneeFistPumps) L="QA_TIMES=0.45:bent_over,1.5:pump_down,3.5:arms_up,4.8:standing_up QA_SHAPES=Left:Open:0:0.3;Right:Open:0:0.3;Right:Fist:0.3:5.0;Left:Fist:0.3:5.0;Left:Open:5.0:9;Right:Open:5.0:9";;
    Celebrate_MissHandsOnHead) L="QA_TIMES=0.6:hands_going_up,1.6:on_head,2.55:lifting_off,3.0:arms_out QA_SHAPES=Left:Open:0:9;Right:Open:0:9";;
    Entrance_Walk_Swagger) L="QA_TIMES=0.1:a,0.3:b,0.5:c,0.7:d QA_SHAPES=Left:Open:0:9;Right:Open:0:9";;
    *) L="";;
  esac
  # THE ACCEPTED LOOKS (user, from pictures, 2026-12-10: "All but the last", then "heavier bodies are fine"): a big
  # body's own bulk touching itself. Each was accepted on one body for one clip; a LIGHTER body of the same kind
  # (trained / untrained) may read up to the nearest heavier accepted body's value for that clip. Rules doc 5.0.
  if [ $st = 1 ]; then
    case $clip in
      Celebrate_MissHandsOnHead) [ $kg -le 83 ] && L="$L QA_FAIL_LIMITS=arm_in_body=0.28;upper_in_head=0.24";;
      Celebrate_OneKneeFistPumps) if [ $kg -le 83 ]; then L="$L QA_FAIL_LIMITS=upper_in_head=0.16"; else L="$L QA_FAIL_LIMITS=upper_in_head=0.40"; fi;;
      Celebrate_ChalkClapPump) L="$L QA_FAIL_LIMITS=upper_in_head=0.42";;
    esac
  else
    case $clip in
      Celebrate_ChalkClapPump) L="$L QA_FAIL_LIMITS=arm_in_body=0.26";;
    esac
  fi
  sc=7.2; [ $kg = 120 ] && sc=8.6; [ $kg = 83 ] && sc=7.8; [ $kg = 53 ] && sc=6.6; [ $kg = 66 ] && sc=7.4; [ $kg = 74 ] && sc=7.6; [ $kg = 93 ] && sc=8.0; [ $kg = 105 ] && sc=8.3
  env $L $EXTRA QA_ANIM=$clip QA_CLASS=$kg QA_ARMS=$st QA_MUSCLE=1 QA_BUILDS=Skinny QA_OUTFIT=none QA_FOLDERS="$ROW=$A/$ROW/$x" QA_VIEWS="front,side,threequarter,back" QA_TILE=380,520 QA_VIEW_SCALE=$sc "$B" -b --gpu-backend opengl "$blend" --python art/scripts/anim_qa.py -- $o > $o/log.txt 2>&1
  echo "$x $clip: $(grep -E '^\[AnimQA\] (PASS|FAIL)' $o/log.txt | head -1 | cut -c1-260)"
}
n=0
for x in $BODIES; do for c in $CLIPS; do one $x $c & n=$((n+1)); [ $((n%6)) = 0 ] && wait; done; done; wait
echo QADONE
