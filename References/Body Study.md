# Body Study (2026-11-12)

> Second pass (stages side by side, current-body diagnosis, standards): [[CHARACTER_ART_DIRECTION]].

The user's references for the game's bodies, studied by Claude: 3 Medal clips of a Roblox gym game (frames in
`D:\Powerlifting Roblox Extras\References\BodyClips\`, outside the repo), 12 screenshots of the same game, and the
YouTube video "I Became The BIGGEST PLAYER in Roblox Gym Universe" (q7czzkreS_0, sampled every 1-2 minutes, muted).
User: "pay attention to the details of the body ... Look how well heads fit in with fit/fat bodies ... ALL I WANT
YOU TO DO IS STUDY HOW THE BODY CHANGES". **References only: our bodies are our own, never copies.**

## Proportions (all builds)
- The classic Roblox skeleton: a full-size block head, a long torso, short legs, arms hanging at the torso's sides.
  The head is about half the shoulders' width on a fit body.
- **The head never sits on a visible neck.** The torso's top wraps the bottom of the head: on a big body the traps
  climb up the head's sides; on a fat body the round shoulders meet the head directly.
- Hands are big and chunky (wider than the wrist), with real fingers, knuckles and a thumb. They grip the bar with
  fingers wrapped round it.
- Feet are plain rounded shoes.

## Muscular (the "inflated" look)
- Every muscle is its own smooth, glossy, rounded shape. Where two meet there is a clean crease (pec over abs, delt
  over chest, biceps against forearm). No skin detail, no veins.
- Traps: huge slopes from the shoulder caps up the sides of the head. From behind, a diamond of trap down the
  upper back.
- Delts: big round caps sitting higher and wider than the chest, creased off from the chest and the arm.
- Pecs: two wide rounded slabs with a deep overhanging lower edge and a centre groove.
- Abs: 3 rows of 2 blocky pillows with deep grooves; obliques on the sides.
- Lats: flare out under the arms (a wide V from behind); a groove down the spine.
- Arms: biceps a ball in front, triceps a horseshoe behind; forearms thick at the elbow, tapering to the wrist.
- Hips stay narrow; glutes are round.
- Thighs: very thick, with a teardrop bulge above the inner knee and a sweep on the outside. Calves are a diamond.
- Clothes are tight shells over the muscles. Sleeves and shorts end in thick white cuffs (a fabric band); shorts have a
  doubled white waistband with drawstrings.

## Heavy
- Smooth and round with almost no definition. Round sloped shoulders meet the head.
- Soft chest; the belly sticks out in front and sits low (clear in side view), wider at the sides.
- Arms are smooth tubes, slightly thicker at the top. Legs are thick and short.

## How the body changes (the progression video)
- **Each muscle group grows from its own stat** (chest, back, arms, legs): a player who trains arms has big arms.
- **Growth is steady and continuous**: the silhouette swells a little at a time; the numbers grow much faster than the
  body (thousands to millions), so the body tracks something like the log of the stat. Early gains show fast;
  later ones keep showing, slower.
- At the top the body is far wider than it is tall, but the head stays its normal size.
- A reset ("Ascension") shrinks the body back to small and the climb starts again.

## What it means for our game (Claude's reading, for the user to decide)
- Our three lifts map onto muscle groups: Squat -> thighs and glutes, Bench -> chest, delts and triceps,
  Deadlift -> back, traps, forearms and hamstrings. A lifter's body could show which lift they are best at.
- Continuous growth suits Roblox: each body part can be made thicker in code (part width and depth) without
  touching its length or joints, so the animations still fit. A few base shapes (skinny, heavy, muscular) give the
  character; per-part thickness gives the steady climb.
- Weight classes stay the limit (GAME_DESIGN §38.1): growth fills out the class, it never makes a 59 kg lifter look
  heavier than 59 kg.

## Chest across sizes (2026-12-12, all 107 screenshots in D:/ClaudeScratch/body/refs, by size)

User: "look at all of my chest references, stop using just one". Lean (58, 93, 125, 136, 243, 247), mid (139, 143,
145, 149, 245, 248) and big (127, 131, 166, 222, 224, 229) all agree:

1. The pec starts right at the collarbone: no flat strip under the neck, and no rim or ridge along its top. It flows into
   the collarbone, traps and front delt.
2. It is a wide plate, wider than tall. The outer side sweeps up into the armpit and runs under the front delt.
3. Only the lower edge is a hard line: a curved shelf with a shadow under it, rising toward the armpit, at about armpit
   height. The abs start right under it, with no bare gap.
4. A narrow groove runs down the middle where the two pecs meet.
5. Size changes thickness, not placement. Lean bodies get a defined but thinner plate, mid bodies a thick slab, big
   bodies a massive slab with a deep lower shelf. On every size the top blends in and the pec sits high.

What went wrong before: a dome raised all the way round its edge reads as a "pad" stuck on the chest. A thin version of
it reads as flat. In the builder this is now the pec WEDGE (`PIECES_PEC_WEDGE`): thick low down, thinning away at the top.

## Back across sizes (2026-12-14, all back, side and close-up screenshots)

User: "Back looks terrible ... look at it from the side ... you'll never see muscles just being spiky and poking out the
back, and being so stretched out that there is just a whole area of flat, nothingness." Straight-on: 245 (mid), 142,
146 (big), 250, 93 (lean); side / three-quarter: the user's 4 side shots (2026-12-14), 73, 249, 251, 246, 223, 266, 271,
272; close-ups 183-186, 224, 228, 235, 265, 269, 270.

1. From the side the back is a THICK rounded hump: it bulges out behind the shoulder blades (as deep as the chest on big
   bodies) and curves in toward the waist. Muscles add real depth, never a shallow carving.
2. A FEW BIG plates per side, round and puffy, meeting in clean creases: never long thin strips, never spikes or fins.
3. The layout (245, 142): upper traps rising from the shoulders into the neck; the trap diamond down the spine to about 40%
   up; a big diagonal crease from the spine at ~40% up and out to the armpit; above it the shoulder-blade plate, below it
   the huge lat (2-3 lobes on big bodies) wrapping round the side and bulging out behind the arm; thick columns either
   side of a deep spine groove low down.
4. No bare flat areas on the back OR the sides.
5. Size changes depth, not layout: lean bodies the same plates, shallower (250, 93).

## Front below the pecs (2026-12-14: reference 125 measured; the user's 5 extra front/back shots the same day)

User: the separate ab blocks and side pieces "are literally sinking inside each other ... sticking out ... why would I see
a corner piece, an edge crease for a body part". All front shots agree:

1. The abs are a compact column NARROWER than the pecs: three rows of two rounded blocks (125: 24-35%, 14-23%, 4-14% up
   the torso from the waistband; each block from a deep middle groove out to about half the half-width), the lowest row
   narrowest, tapering to the waist. Deep horizontal creases between rows; no block edge ever stands proud.
2. Beside them, under the pec's outer half: three short side fingers sloping down and in; below them the oblique, a
   smooth low slab down to the hip. All LOW relief, blended into the body.
3. Nothing is a separate piece: every muscle is a rounded rise of the one skin, meeting its neighbours in a crease.
4. Back (the user's two back shots): sharp diagonal trap creases from the neck to mid-back, wide lats, a spine groove,
   the lower back narrower with two column lumps at the bottom; the back reads fairly flat and faceted, not bulgy.

**Corrections the same day (user feedback on what was built):** keep FOUR ab rows, the top one pressed right up under
the pec's lower edge (never delete a row, never leave a flat band under the pec: "structure that clears the gap"); the
side fingers reach up to the pec's edge above them, which rises toward the armpit.

## Whole-torso and leg rules (2026-12-14, learned the hard way)

1. **One outline all round.** Seen from above, the torso is one smooth rounded shape at every height, centred on the
   body's REAL middle (halfway between its front and back), widest at the side. Never let the back half be wider than
   the front, and never leave a hollow ("crater") at the side. Measure the radius all the way round before and after.
2. **Muscles run to the edges.** No plain band round any muscle group (the back's muscles run into the waistband and
   out under the arms).
3. **No seams you can see through.** Where two surfaces meet (the stomach and the back at the sides), they OVERLAP:
   one tucks just under the other. Edge-to-edge seams open into slits.
4. **Nothing sticks out at the waist.** The lower torso's top is tucked inside the upper body down to well under the
   waistband; the glutes are drawn back to the line of the back (a slight curve only, no shelf, no bump).
5. **The chest is wider than tall on every build.** Its height follows its width (the 120 kg proportions), so narrow
   builds get a shorter chest; the abs follow it up.
6. **Thighs are even columns** (references 245, 250, 142, 233, 146 back; 246, 249, 251 side; 125, 139, 247, 248
   front): front and back equally full, two hamstrings with a groove down the back, a modest outer quad sweep, a middle
   line and a teardrop above the inner knee; inside the hip line, never wider than the hips. The standing pose bends
   the hips ~20 degrees: anything added to the top of the back of the thigh swings out as a bump under the shorts.
7. **Light builds are not skinny.** Every class has at least half the big body's muscle shape (MuscleBody.LeanBulk);
   fat still follows the class and training.
8. **Check every change on 59 AND 120 kg** (and one in between), front, sides, back, above, below, close-ups, with the
   shorts on AND off.

## Clothes and gear on the moving body (2026-12-15/16, learned from the user's walking and squatting screenshots)

1. **Check every garment MOVING:** two walk frames, mid squat, squat bottom, bench bottom, deadlift start, from four
   sides, on a light, a mid untrained and a heavy body. Standing pictures alone hid most faults.
2. **Find the source before fixing:** hide one body piece at a time; the piece whose hiding removes the fault is the
   one coming through. (The "thighs through the shorts" at a squat's bottom were the knees in front of the hem;
   the "hole" in a big singlet was the belly; skin over the waistband was the hips' top.)
3. **A garment bends where the joint is.** A long blend smeared along the garment looks bent when straight and lets
   skin through when bent (knee sleeves, round 1-2). Ride each piece exactly and share the bend only across a short
   band at the joint, through quarter-turn steps (a blend between joints far apart shrinks the cloth in).
4. **No bend room built into the resting shape:** room for deep bends made bulges ("a second knee"). Cover deep
   bends with a helper that pushes out only while the joint bends (the knee sleeve's kneecap).
5. **Garments hug the body:** legs follow the thigh's own muscles at 0.008 studs; the hips' outline leaves out the
   hidden parts of other pieces (the thighs' tops inside the hips).
6. **The body under the clothes must be clean too:** the hips' bottom was a square box standing out past the thighs
   (round hips, a sharp point at the seat); it now curves down into the thighs (MuscleBody.tuckLowerBottom).
7. **Two body pieces overlapping under cloth** (2026-12-16, 120 kg untrained walking): a heavy upper body hangs over
   the hips like an apron, and the walk bends the waist about 15 degrees, so the apron moves against cloth that rides
   only the hips. The trunk cloth now rides each piece by how near its skin lies (`MuscleGearFit` `OUTER_SKIN`) and,
   below the waist, stands 0.06 x height off the outer skin where both pieces are under it (`OVERLAP_ROOM`).
8. **Hips skin through a singlet does not show**: `MuscleWear` colours the hips piece like the singlet. Use a colour
   test (hips green, upper body yellow) to tell which piece shows through.
