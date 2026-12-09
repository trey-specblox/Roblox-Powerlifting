# Combo rack and bench study (2026-12-08)

The user's references for a NEW rack and bench ("i just like how well the bar was made, so i wanted a updated Bench and
rack as well"). Eight product photos of a competition combo rack / bench were pasted in the chat (front three-quarter
from both sides, rack alone without the bench, two top views, a side view, a head-end view, a rear three-quarter) plus
one close-up of the upright's top. Only the close-up was saved: `References/Visual Style/Images/Rack_Upright_Telescoping_Ref.png`
(the older `Rack_ERCombo_Bench.webp` / `Rack_ERSquatStands.webp` are the same family). The photos are used ONLY for the
kind of detail: the build is an original CENTRAL design, the real brand is never copied (labels say CENTRAL).

What the photos show, written down while they could be seen:

- **Base (black, satin):** a welded frame of flat rectangular tube lying on the floor. Seen from above it is a wide
  shallow U: one long cross rail at the HEAD end joining the two uprights' feet, a short rail running back from each
  upright, and from each upright's foot a long foot splaying OUTWARD and forward at about 35-45 degrees (the two
  diagonal feet make the stance much wider than the uprights). Feet ends are cut square. A small silver plate with
  bolt heads sits on the head-end cross rail.
- **Uprights (two):** a short black lower box (about knee to mid-thigh high) with a label strip on its outer face and a
  long black lever handle with a round knob angled up from its side (the jack that lifts the inner post). Out of it
  rises a SILVER square post (brushed / zinc), with a column of round height holes on its face and a narrow black
  number strip beside them.
- **Top of the upright (the user's close-up, circled):** a second, slimmer silver post slides INSIDE the first and
  comes out of its top; the outer post's top has a row of 5-6 holes and a pop pin. The inner post ends in a tall flat
  fork: two silver plates with rounded tops, a black ROLLER between them at the bottom of the fork for the bar to sit
  on. The user: "this part of the bench can extend taller ... the racks get taller, so if a player is taller they
  need a taller rack". -> the inner post + fork is a separate moving part.
- **Bar hooks / spotter side:** on the outside of each upright, a small folding hook arm and a thin vertical silver
  rod going down to the lever mechanism at the base.
- **Safety arms ("face savers"):** one each side of the bench, a long silver flat-bottomed channel angled slightly
  down toward the feet end, sides folded up, on its own short black adjustable post with a pop pin and a few holes.
  They run parallel to the bench pad from the upright toward the lifter's hips.
- **Bench:** a long, fairly narrow black pad (textured vinyl), rounded at the foot end, square at the head end, a
  thick pad with a stitched edge; a small round silver badge on the pad's front end and a moulded word on the pad
  near the foot end (ours: CENTRAL). Under it: a black centre post near the head end standing on a CURVED cross
  beam (a round tube bowed toward the feet end) whose ends rest on short round feet; on the beam, either side of the
  bench, a rectangular black FOOT BLOCK with a ribbed rubber top. At the foot end one black leg angled forward to a
  round foot disc.
- **Colours:** black frame, silver uprights / arms / forks, black rollers and pads, tiny blue round badges on the
  knobs.

Game facts to keep (from StationLayout / build_combo_rack_01.py): uprights' centre lines 2.85 either side, the bar's
squat rest 3.695 high and 0.28 in front of the posts, bench pad top 1.2, bench head under the bar, bench hidden for
squat and deadlift (Bench_Pad / Bench_Frame are separate parts), the bar hooks move between heights, 30 racks in the
gym (one mesh reused, mind the triangle budget).

## Size against the lifter (user 2026-12-08, second round)

The first preview was "too short and wide": its uprights ended only 0.5 above the bar. The user sent six more photos
(saved: `References/Visual Style/Images/Rack_Size_Ref_1_product_front.png`, a front view of the rack with its posts
raised, and `Rack_Size_Ref_2..6_lifter.png`, five lifters of very different size squatting in a combo rack) and the
rule: **"the tip of the rack can just be the lifters height, and the barbell alined with their upper chest but lower
than neck"** (GAME_DESIGN decision 15).

- In every photo the bar is racked at the lifter's shoulders / upper chest and the fork's tall rear plate rises on
  to about the top of the head (a little under it for the tallest lifter, a little over it for the shortest), so
  the rack reads as "the lifter's height" whatever their size. The posts are slim and tall, the plates hang just
  outside the uprights.
- The game already racks the bar at each lifter's upper chest: `station_animations.BAR_REST_SQUAT_Y` (muscle body:
  4.25 x class height - 0.11 = 3.71 at 53 kg, 4.14 at 59 kg, 4.65 at 120 kg) and `BAR_REST_BENCH_Y`
  (1.7 + 1.09 x class height = 2.68 .. 2.92). Head top minus racked bar: 1.50 (53 kg), 1.66 (59 kg), 1.85 (120 kg).
- So `build_combo_rack_02.py` gives the fork a rear plate 1.65 above the bar (`PLATE_RISE`) and a sliding range from
  the lowest bench rest (2.68) to the highest squat rest (4.65): tip 5.36 against a 5.21 lifter, 6.30 against a 6.50
  lifter.
- NOT changed, and said to the user: the WIDTH between the uprights (2.85 each side) is set by the bar, whose
  sleeves start 3.08 from its middle, exactly as on the photos (plates just outside the uprights). The game's bar is
  9.9 long against lifters 5.2 to 6.5 tall (a real bar: 2.2 m against 1.6 to 1.9 m), so next to the smallest lifter
  the rack still looks wide. Only a shorter bar would change that: a separate decision.

## Third round: the eight photos again, closely (user 2026-12-08)

The user on the first version in the game: "the bottom looks pretty poorly made ... make basically a exact replica of
the reference photos they are all the same rack". The eight photos were recovered and are now saved as
`References/Visual Style/Images/Rack_Combo_Ref_1..8.png` (1, 2, 5, 7 three-quarter views; 3 the rack alone; 4 and 8
from above; 6 from the head end). CORRECTIONS to the notes above, from looking at them enlarged:

- **Base:** box rails (about 0.44 wide, 0.30 high in game units), not thin flat strips. The side rails run from the
  cross rail PAST the uprights on toward the feet end, to about the end of the safety arms: each safety arm's post
  stands on its side rail. The cross rail carries a grey cover plate with four bolts on its outer face and a silver
  plate lies on the floor beyond it. The splayed feet are heavier than the rails, about 2.5 long, start at the
  upright's foot and point outward and toward the FEET end at about 50 degrees; a curved gusset joins box and foot.
- **Uprights:** the black lower box ends where the safety arm joins the silver post (about pad height). A grey
  nameplate with dark letters on the box's faces, a big blue-badged knob low on it, a black handle at its top. The
  thin silver rod stands about one post-depth behind the upright (toward the head end) on the side rail, with a
  small black foot; a diagonal silver link runs from the box's top down to the rod's foot; the rod's top meets a
  silver hook arm hinged at the outer post's top, ending in a black hook block. The fork's plates are lined in
  black on the bar's side (from the front the tall plate reads as a black strip).
- **Safety arms:** deep channels (walls about as high as the post is wide), LEVEL, at the pad's height, running from
  the upright toward the feet end, a triangular brace up the upright, an upturned black plate at the feet end; the
  post (black, silver stem, pin) stands under the arm's middle.
- **Bench:** the cross beam is ARCHED UPWARD, straight seen from above (not bowed toward the feet end as first
  noted): its middle carries the short stout centre post, its ends come down onto round feet beside the side rails.
  The two foot blocks are flat ribbed plates on the beam right beside the pad. A round spine tube runs under the
  pad, with a silver cap and blue badge on each end (the badge is on the tube, not on the pad). One round leg at
  the foot end, raked forward onto a round disc that shows beyond the pad's end from above.
- **Not copied:** the real maker's name (labels say CENTRAL). **Not the photos' proportions:** the game's bar sets
  the uprights' spacing, the pad is the game's (shorter against the frame than the real one), and the posts follow
  the rack-height rule.
