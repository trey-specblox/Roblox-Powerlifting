Muscle-body celebrations, walk-outs and reactions: the batch scripts (2026-12-10).

These solve a cartoon-rig clip again for each muscle body, set its hand directions and check it. They work in the
scratch folder D:/ClaudeScratch/animconv (bodies, shape files, solved files, check pictures) and read the muscle
preview bodies in D:/ClaudeScratch/refit; neither is in the repository. Run from Git Bash.

  bodies_all.sh "<bodies>"            fits the singlet and belt on each body's preview file and writes its shape file
                                      (env/<kg>_<0|1>.json), which the solvers read through CELEB_ENVELOPE.
  solve5.sh "<bodies>"                solves the clips per body (v2/<body>), copies them to v3/<body> and runs
                                      art/scripts/muscle_hand_direction.py on each (hand directions, jerks eased).
  qa.sh v3 <tag> "<bodies>" "<clips>" runs art/scripts/anim_qa.py per body and clip (qa_<tag>/...), with the hands
                                      drawn and the limits the user accepted (References/Character Animation
                                      Quality.md 5.0). EXTRA="QA_TIMES=..." overrides the pictured moments.

THE WHOLE BATCH (2026-12-11), in order:
  solve_all.sh  -> batch/raw, batch/v3      every celebration, emote and walk-out solved on every body, hand directions set
  place_all.sh  -> batch/v4                 hands_place.py: hands where the approved move has them, out of the body
  qa_all.py, worst.py                       numbers for every pair; pictures of the worst moment of each failure
  wrongside.py, meet.py                     moves with a hand on the wrong side of the head / hands that should meet and do not
  alternates.py, meet_fix.py                try lighter bodies' solves on a body that failed and keep the cleanest
  share.py, ship.py                         which bodies can share a file; what each body will really play (check THAT)
  pack.py                                   the files to upload, thinned; writes shared.txt and walk_speeds.txt
  solve_other.sh, place_other.sh            the player's other clips (chalk, curtain, Hercules, food, crate, bench shirt, ceremony)
  ceremony_fit.py, make_ceremony_places.py  the referee's distance for each body -> MuscleCeremonyConfig.luau
  pack_other.py                             those clips for upload (run after pack.py)
Then art/scripts/upload_animations.py --ids (with the user's OK) and art/scripts/make_muscle_move_config.py.

A body is <kg>_<0|1>: 0 = untrained (with its fat from 66 kg up), 1 = fully trained.
The sixteen: 53 59 66 74 83 93 105 120, each _0 and _1.
The finished files are in art/animations/MuscleMoves as Muscle_<kg>_<plain|max>_<clip>.rbxmx.
