#!/bin/bash
# bodies_all.sh "<bodies kg_st ...>" : singlet + belt fitted on the class's preview body, then its shape file (env/<kg>_<st>.json)
export TEMP="D:\ClaudeScratch\tmp" TMP="D:\ClaudeScratch\tmp"
B="D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
A=D:/ClaudeScratch/animconv; R=D:/ClaudeScratch/refit; cd "D:/Powerlifting Roblox"; mkdir -p $A/sg2 $A/env
one() { x=$1; kg=${x%_*}; st=${x#*_}; b=plain; [ $st = 1 ] && b=max
  body=$R/bodies/c${kg}_$b.blend; for k in bodies_mid bodies_fat bodies_game; do [ -f $R/$k/c${kg}_$b.blend ] && body=$R/$k/c${kg}_$b.blend; done
  "$B" -b $body --python art/scripts/muscle_singlet_fit_01.py -- $A/sg2/${x}_s.blend > $A/sg2/$x.log 2>&1
  BELT_CLEAR=0.045 "$B" -b $A/sg2/${x}_s.blend --python art/scripts/muscle_belt_fit_01.py -- $A/sg2/$x.blend >> $A/sg2/$x.log 2>&1
  LIFTER_RIG=v2 LIFTER_CLASS=$kg LIFTER_STATS=$st "$B" -b $A/sg2/$x.blend --python art/scripts/celebration_rig.py -- envelope $A/env/$x.json muscle >> $A/sg2/$x.log 2>&1
  echo "$x: $(basename $(dirname $body)) | $(grep -h 'SINGLET BUILT\|Envelope\] Skinny\|Traceback' $A/sg2/$x.log | cut -c1-90 | tr '\n' '|')"
}
n=0; for x in $1; do one $x & n=$((n+1)); [ $((n%4)) = 0 ] && wait; done; wait; echo BODIESDONE
