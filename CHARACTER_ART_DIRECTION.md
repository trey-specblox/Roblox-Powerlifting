---
tags: [art-direction, characters, standards]
status: investigation (2026-11-12), waiting for the user's approval
---
# Character Art Direction and Modeling Standards

The one place for how the lifter bodies should look and be built. **GAME_DESIGN.md §38 stays the authority for
approved gameplay decisions**; this file holds art standards, findings and proposals.

**Labels used below:**
- **[APPROVED]** = the user approved it (date and where).
- **[EXPERIMENTAL]** = Claude's proposal or finding, NOT approved. Nothing marked experimental is built.
- **[OPEN]** = a question for the user.

**Muscle body, current rules (2026-12-14, APPROVED by the user piece by piece that day):** read [[References/Body Study]] "Whole-torso and leg rules" before changing the torso, hips, thighs or chest: one outline all round, muscles to the edges, overlapping seams, nothing sticking out at the waist, chest wider than tall, thighs as even columns, LeanBulk for light builds; the body also grows IN PLACE with training (no respawn).

Related: [[References/Body Study]] (first reference pass), GAME_DESIGN.md §29.11, §38, memory
`character-quality-standard`, `gear-fitting-architecture`. Investigation written by session "Character redesign
investigation", 2026-11-12. Pictures of the current bodies: `art/previews/Redesign_Current_*.png`.

---

## 1. What is already approved

- **[APPROVED 2026-12-05, user: "Yes, keep going" on v15]** Muscle body STRUCTURE (Power Lifters style, sculpt prototype
  `art/scripts/build_muscle_pieces_01.py`).
  - **Three stacked sections:** a limb is built as round sections, each one size and getting smaller toward the
    hand: shoulder ball (largest), upper arm (medium), forearm (smaller).
  - **Parts cut in:** each section is split by clean creases into parts of DIFFERENT sizes (deltoid heads; biceps,
    brachialis, triceps heads; brachioradialis, extensors, flexors). Every part bulges like a dome and its top stays
    on the section's ball. Nothing is added on top, nothing sticks out, nothing is pointy.
  - **Same structure at every size:** only bigger, never stretched.
  - **Also required:** left/right exactly even; no spikes, pinches or cracks; "smooth" never means removing the parts.
    Legs (v17: thigh ball > calf ball, front and back equally built) and torso (v18: a smooth full shell from the
    torso's own outline, then pecs, eight-pack, serratus, obliques, lats, traps, back parts cut in) APPROVED
    2026-12-05 ("Legs right, do torso", "Torso looks right").
- **[APPROVED 2026-12-02, GAME_DESIGN §44]** New direction: characters a little more realistic than the cartoon style,
  one body per powerlifting weight class (about 8-10) plus small scale steps in between, so the body follows
  bodyweight like a slider. Replaces the cartoon bodies only after its own design pass is approved from pictures; until
  then the entries below stay in force. The world (map, props) goes clean and realistic with Poly Haven / ambientCG
  materials. Hero pieces may use 10,000-20,000 triangles; bodies stay careful (40 players).

- **[APPROVED 2026-11-12, §38.7]** Chunky cartoon style on the game's own R15 skeleton; the player's own full-size
  Roblox head, hair, face and skin colour stay; hand-shape swaps; one smooth body, no gaps.
- **[CHANGED BY THE USER 2026-11-20, GAME_DESIGN §38.7]** The neck SHOWS (was "no visible neck"): "they have no neck,
  and their shirts are covering almost to their chin fix that". The tee has a round crew neck at the neck's base
  (art/scripts/tee_neck_fix.py, clothes v13); the bodies are unchanged. Clothes, gear and accessories never cover the
  neck or float off the body; check every worn item close up, front, side, back.
- **[APPROVED 2026-11-12, §38.1]** Size from bodyweight (a lifter always looks like their weight class); muscle from
  closeness to the class's Progression Reference table (PP); technique never changes the body; looks only, never
  strength.
- **[APPROVED 2026-11-12, §38.2]** Five builds to start (skinny, skinny-fat, average, muscular, big and buff), more
  later. Bodies change in steps.
- **[APPROVED 2026-11-12, §38.3]** Bulk / Maintain / Cut setting later (no food system).
- **[APPROVED 2026-11-12, memory gear-fitting-architecture]** Clothes and gear are separate assets: one master mesh
  per item + an automatic per-build fitter; rigid belt; no Roblox layered clothing for now.
- **[APPROVED 2026-11-12]** Bodies made ~13% taller (legs x1.23, torso and arms x1.15, ~5.9 studs) after the user's
  play test ("everyone too short/stubby"); all 84 animations re-made for it, NOT uploaded yet.
- **[USER'S STANDARD 2026-11-12]** The current bodies are below standard: inflated, disconnected blobs. Wanted:
  intentional, exaggerated, rounded anatomy that still reads as Roblox; distinct silhouettes, not uniform scaling;
  heads that fit every physique; clothes that follow shapes without being fused. "THE GOAL IS NOT SIMPLY TO MAKE
  CHARACTERS BIGGER."

---

## 2. Reference observations (what Claude actually saw)

References are for looks only: our bodies are our own, never copies.

**Footage accessed:**
- **3 Medal clips** (downloaded earlier with the user's OK): frames and contact sheets in
  `D:\Powerlifting Roblox Extras\References\BodyClips\` (clip1: 33 frames, mostly bench close-ups and face shots;
  clip2: 18 frames, one gym scene with three players at very different stages side by side; clip3: 34 frames, one
  top-stage player from front, side and back). Enlarged crops: `...\BodyClips\study_2026-11-12\`.
- **The YouTube video** "I Became The BIGGEST PLAYER in Roblox Gym Universe" (37 min): opened in the built-in browser
  and sampled about 20 frames between 0:05 and 36:30 (every ~1.5 min, plus close-ups at 2:00, 13:30 and 36:00).
  Saved samples: `...\BodyClips\study_2026-11-12\youtube_q7cz_sample_*.jpg`. **Limits:** the video streams at 480p,
  several frames were menus, black transitions or the face-cam, and from ~20 min on the player wears a bulky hoodie,
  so late-stage muscle detail on the player was mostly hidden. No earlier session had saved frames of it.
- Not re-seen in this pass: the user's 12-14 screenshots (studied in the first pass, Body Study.md).

### 2.1 Observations (seen in the frames)

**Three stages side by side (clip2, one scene; the number under each name looks like the game's muscle stat):**
- *Beginner ("31")*: an almost default Roblox body. Shoulders about 1.6x the head's width, thin arms hanging close,
  slim legs. A plain tee and shorts.
- *Intermediate ("3.3K")*: shoulders about 2.5x the head. The growth is almost all upper body: big round delts (two
  or three stacked rounded masses per shoulder), thick upper arms, a forearm that flares at the elbow, a chest block.
  The waist stays narrow with a belt; the legs are short and thick but clearly smaller than the upper body. The tee is
  a tight shell that shows the delt and chest masses, not the abs.
- *Advanced ("7.9K-8.1K", clip3 and right side of clip2)*: shoulders about 3x the head. Traps rise to the bottom of
  the ears and climb the head's sides; the head sits INTO the body with no neck. Pecs are wide slabs, abs are visible
  as shallow pillows inside one torso shape (not separate balls). From behind: a big trap/upper-back mass, a deep spine
  groove, wide lats, round glutes. Arms hang far out from the torso and are nearly as thick as the legs. The legs are
  much less exaggerated than the torso. A glowing aura effect marks the top stage.
- *Heavy beginner (clip1, the "UnPure" hoodie lifter)*: a round soft torso under a hoodie, small arms, the head
  looks big; the body widens at the belly, the head stays the same size.

**Across the YouTube video (seen):**
- At 0:30-2:00 the player already has a boxy, chunky white upper body on slim black-trousered legs; an NPC ("Big
  Benny") seen from behind is round and soft, wide at the waist, smooth shoulders.
- At 5:00-7:00 visible six-pack and bigger arms/delts; shirtless; the legs stay slim.
- At 13:30 and 36:00 a "flex off": an orange NPC with a huge V-shaped upper body (traps into the head, very wide
  delts and chest) on ordinary-looking legs in trousers; the player in a hoodie is wide and round on top. The heads
  are the same size on every body.
- Stage cues the game shows: "BACK MAXED", "LEGS MAXED" banners; separate stats per muscle group (back, legs, arms...).
- The head never changes size in any frame; hands are chunky (wider than the wrist) on every stage.

### 2.2 Interpretations (Claude's reading, not facts)

- **Growth order:** shoulders/delts and arms grow first and most, then chest and traps, then back; legs grow least.
  The waist stays narrow on lean builds, so the V-taper grows faster than the overall size.
- **Size vs definition are separate:** the intermediate is big but smooth; definition (ab pillows, spine groove)
  shows mainly at the top stage. Heavy bodies have size with no definition.
- **Continuous growth with a few shape changes:** the silhouette swells gradually (the video shows small changes
  between samples), and the top stage adds new details (traps over the shoulder line, ab pillows, the aura).
- **Head readability comes from integration, not from head size:** the head looks right on huge bodies because the
  traps and shoulders wrap its lower part and the shoulder line rises toward the ears. It looks small only where a
  flat ledge or visible neck sits under it.
- **Roblox silhouette kept:** long torso, short legs, big hands, plain rounded feet. Big physiques get wider, never
  taller; the legs never dominate.
- **Clothes:** tight shells that follow the big masses (delts, chest, belly) but not small grooves; thick white
  cuffs and waistbands make the edges read.
- **Art style is consistent across stages:** same smooth plastic-like shading, the same head, the same hands; only
  volume and a few details change.
- No exact formulas can be read from footage; any numbers below are our own proposals.

---

## 3. What is wrong with the current bodies (CartoonBodies_02.blend, measured 2026-11-12)

Inspected headlessly (front, back, side, three-quarter, silhouettes, with a stand-in 1.2-stud Roblox head and
backface culling): `art/previews/Redesign_Current_front.png`, `_back.png`, `_side_spread.png`, `_threequarter.png`,
`_silhouettes.png`.

**Root cause:** `art/scripts/build_cartoon_body_02.py` builds every muscle as its own ellipsoid and fuses them with a
voxel remesh, then smooths and decimates. Ellipsoids added onto ellipsoids can only read as balls stuck onto a body;
the smoothing then blurs the joins on skinny/heavy (SOFTEN 12) and leaves hard rings on muscular (SOFTEN 4). The
result is also a triangle soup with no edge loops at elbows and knees, so it bends less cleanly.

**Specific weaknesses (seen in the renders):**
- **Abs:** Muscular has six small separate balls stuck on the stomach (the worst read in the set).
- **Chest:** two round pads on a flat torso (Muscular) or two small breast-like bumps (Heavy, Skinny); no flow from
  pec into the front delt or up to the collarbone.
- **Shoulders:** Skinny and Heavy show a small round "doll joint" knob where arm meets torso. Muscular delts are
  stacked balls; delt-to-upper-arm has a crease ring instead of the delt wrapping over the arm.
- **Traps/neck:** Muscular traps are two bumpy lumps beside the head. Skinny and Heavy have a FLAT LEDGE under the head
  (the torso top is a table), which makes the head look stuck on and small.
- **Back:** Muscular lats are two big separate ovals stuck on the back, not flowing from the armpit to the waist.
- **Glutes:** on all three, two balls hanging below a flat back with a hard crease.
- **Belly/waist:** Heavy's belly is a near-perfect sphere attached to the front; no love handles, no flow into the
  chest or the hips; from the side it is the only thing that differs from the other builds.
- **Side view:** all three bodies are almost the same depth; Skinny's torso is thinner front-to-back than the head
  (a lollipop look). Builds only differ in width, which reads as "the same body scaled".
- **Legs:** sausage segments; Muscular's thigh "teardrop" is a lump at the inside of the knee; knees and ankles pinch
  to thin sticks; calves are balls.
- **Wrists/hands:** the forearm pinches at the wrist; the open hands are thin and pale and read tiny, especially on
  Muscular (hand ~0.36 wide against a ~0.7 forearm, even with HandShapeConfig.HandSize 1.28).
- **Feet:** flat pancake ovals.
- **Silhouettes:** front silhouettes are three boxes of different widths; Muscular pinches hard at the waist and
  bulges at the knees. Side silhouettes are nearly identical.
- **Head relationship:** head 1.2 studs on a 5.9-stud body (about 1/4.9 of the height); the references sit nearer
  1/4.3. The taller pass made legs longer, which moves away from the Roblox silhouette (long torso, short legs).
- **Budget:** bodies 5,100-6,000 triangles plus 1,400 per hand (hands are ~1/3 of the body's budget); forearms only
  ~230-320 triangles.

---

## 4. Proposed anatomy standard [EXPERIMENTAL]

**Principle: big readable masses first, details second.** Each build is designed as a silhouette (front, side, back)
before any muscle detail. Muscles are shallow shapes carved INTO one continuous form, never balls added onto it.

- **Torso:** one continuous form per build (a rib cage block tapering into the waist), with real depth differences
  between builds (skinny shallow, heavy deep at the belly, muscular deep at the chest and upper back).
- **Neck/traps:** no flat ledge ever. The torso's top slopes up into the head's lower third on every build (small on
  Skinny, high on Muscular); the head's bottom edge is hidden by the slope. Clearance kept for the head's turn.
- **Shoulders:** the delt is a cap that WRAPS over the top of the upper arm and flows into the pec at the front and
  the trap at the back; no knob, no ring.
- **Chest:** wide slabs from the sternum to the delts, lower edge overhanging only on muscular builds; soft and low
  on heavy builds; flat on skinny.
- **Abs:** pillows pressed into one stomach surface (shallow grooves), visible only on lean, muscular builds; never on
  heavy or skinny-fat.
- **Back:** lats flow from under the armpit to the waist (V-taper); spine groove; trap diamond on muscular builds.
- **Belly/waist (heavy builds):** the belly is part of the torso: wide at the sides (love handles), low, pushing the
  waistline forward and down; it blends up into the chest and down into the hips.
- **Hips/glutes:** glutes are one rounded mass with the back of the thigh, a soft crease only at the bottom.
- **Legs:** quads sweep outward, hamstrings round the back, calves a diamond; knees and ankles keep a minimum
  thickness (no pinching). Legs grow less than the upper body (the reference look).
- **Arms:** biceps/triceps flow into a forearm that is thickest just below the elbow and tapers to a wrist that is
  still thick enough to meet the hand cleanly.
- **Hands:** chunky, at least as wide as the wrist, scaled per build so they never look small on big arms (target:
  hand width about 0.9-1.0x the forearm's widest point). Lower triangle count, better shape.
- **Feet:** rounded shoes with a little height at the toe and heel, not flat discs.
- **Exaggeration:** welcome, but every bulge must have a reason (a muscle or fat mass) and connect to its neighbours.

**Quality checklist for every body (before showing the user):** front, back, side, three-quarter and silhouette
renders at the same camera and light; no balls/lumps without flow; no flat ledge under the head; no pinched joints;
hands read at game distance; side silhouette differs from the other builds; check_models.py CHECK PASSED; posed
checks (squat bottom, bench, deadlift start, arms overhead) without tearing.

---

## 5. Physique progression [EXPERIMENTAL proposal on the EXISTING systems]

Nothing here changes how strength is earned. It only maps numbers the game already has to looks.

### 5.1 What the code does today
`src/shared/Economy/LifterBuild.luau`: PP = average of (CN / class reference) over the three lifts, clamped 0..2.
Muscular at PP >= 0.40, else Heavy above 83 kg, else Skinny. Three steps.

### 5.2 What the numbers do over time (from GAME_DESIGN)
- A new lifter starts at 53 kg with 25 kg in each lift: measured against the 59 kg references, PP is about 0.10.
- §34.11's projection (candidate BaseProgressRate, not live): a 59 kg lifter reaches about PP 0.94 by day 90, and PP
  keeps climbing past 1.0 very slowly (the Hill curve). The live rate is about 2.3x slower.
- **So with today's 0.40 threshold, a player jumps from Skinny to fully Muscular within a few weeks, then never changes
  again.** That is both too fast at the top and too abrupt.
- **Bodyweight today only changes through the admin panel** (Bulk/Maintain/Cut is approved but not built). So every
  real player is 53 kg for now: the fat axis below only matters for computer lifters until §38.3 exists.

### 5.3 Two separate axes
- **Muscle (from PP, looks only):** Low below 0.35, Mid 0.35-0.70, High 0.70 and up. Within each level, small steps
  (see 5.5). The top looks are held back for the long tail: "highly muscular" from PP ~0.95, "elite" from PP ~1.10
  (months of training, consistent with §29.13's curve). Thresholds are proposals to tune.
- **Body fat (from bodyweight against what the muscle "fills"):** each muscle level fills a lean weight (proposal: Low
  66 kg, Mid 83 kg, High 105 kg). Bodyweight at or under it = Lean; up to 20 kg over = Soft; more = Heavy.
- **Size (from bodyweight, §38.1):** the frame is resized to the class (width/depth only).
- Why this fits the approved rules: heavy and weak looks fat, heavy and strong looks big and buff, light and strong
  looks lean and muscular on a small frame, light and weak looks skinny. A lifter always looks like their class.
  Moving up a class keeps the kilos, so PP drops a little: the body softens a little, it never jumps.

**Worked examples:**

| Lifter | PP | Muscle | Fat | Look |
|---|---|---|---|---|
| New player, 53 kg | 0.10 | Low | Lean | Skinny |
| 83 kg, weak | 0.20 | Low | Soft (+17) | Skinny-fat |
| 120 kg, half the 59 kg numbers (§38.1 example) | ~0.34 | Low | Heavy (+54) | Fat |
| 66 kg, moved up from 59 kg | 0.56 | Mid | Lean | Fit |
| 93 kg | 0.50 | Mid | Soft (+10) | Big and buff (small end) |
| 59 kg, near the top | 1.0 | High | Lean | Highly muscular, small frame |
| 120 kg, strong | 0.90 | High | Soft (+15) | Big and buff (super-heavy powerlifter) |

### 5.4 The user's eight categories on six sculpted bodies
| Muscle \ Fat | Lean | Soft | Heavy |
|---|---|---|---|
| **Low** | Skinny | Skinny-fat | Fat |
| **Mid** | Fit ("average" at its smallest step) | Big and buff, small end | Fat, with thicker arms |
| **High** | Muscular -> Highly muscular -> Elite (steps) | Big and buff | Big and buff, heaviest step |

Six bodies: **Skinny, Skinny-fat, Fat, Fit, Muscular, Big and buff.** Average, highly muscular and elite are steps
within those bodies. This covers the approved five (§38.2) plus Fat and Fit. **[OPEN]** see §9.

### 5.5 Small steps between bodies (no ugly jumps)
- Each body has 3-5 continuous steps: per-part width/depth scaling (never length, so animations still fit), e.g. up to
  +12% on arms, chest and back.
- Neighbouring bodies are designed to OVERLAP: the top step of one is as big as the bottom step of the next, so a swap
  changes the shape language more than the size.
- Swaps happen at calm moments (respawn, after a training session or a meet result, with a small "you grew" moment),
  never mid-lift, with a small buffer so a lifter near a threshold doesn't flicker.
- **[OPEN] Per-lift emphasis** (§38.7 idea, not decided): the per-part steps could follow each lift's own PP (squat:
  thighs/glutes; bench: chest/delts/triceps; deadlift: back/traps/forearms). Cheap with per-part scaling; needs the
  user's yes.
- Definition (ab pillows, grooves) can't grow continuously in a mesh. It belongs to the Muscular body's sculpt; a
  texture/normal-map layer for extra definition is a later idea to test (it must keep the player's skin colour).

---

## 6. Roblox technical strategy [EXPERIMENTAL]

### 6.1 What Roblox supports for changing a body (checked 2026-11-12)
- **Swapping whole bodies:** fully supported (what LifterBodyService already does with ReplaceBodyPartR15).
- **Resizing body parts** (part Size / Humanoid body scales): supported on skinned bodies; uniform per part, so it
  inflates rather than reshapes: good for small steps, bad as the main tool.
- **Morph targets / blend shapes on bodies:** NOT available as a normal feature. Skinned meshes have no shape keys
  (Roblox staff, skinned-mesh beta thread); FACS shapes are for dynamic heads. EditableMesh gained skinning in a Studio
  beta, but it doesn't replicate (each client would rebuild every body), has size limits, and is still beta. Bones can
  only move/rotate, not scale. WrapDeformer/cages are the layered-clothing pipeline, not a body morph tool.
- **Conclusion:** **hybrid** = a few sculpted bodies (swaps) + small per-part scaling steps. Revisit EditableMesh if it
  leaves beta and replicates.

| Option | Looks | Cost | Risk |
|---|---|---|---|
| Swaps only | steps feel abrupt | each body = its own clothes/gear fits and uploads | jumps |
| Continuous morphing | smooth | not supported in live games today | beta APIs, per-client cost |
| **Hybrid (recommended)** | smooth enough | 6 bodies + code steps | seams if a step is too big (test) |

### 6.2 How to build the new bodies
- **One shared control cage for every build:** a low-poly body cage with the same vertices on all builds, subdivided
  into the smooth surface (clean flowing forms by construction, edge loops at elbows/knees/shoulders). Each build is
  the same cage with its vertices moved.
- Why: same topology and UVs on every build (clean bending, consistent shading); the gear fitter can map one body to
  another; any blend of two builds is a new build for free (so "more builds later" from §38.2 becomes cheap); ready for
  real morphs if Roblox ever supports them.
- Muscles: shallow sculpted detail on top of the cage forms (or cage creases), never added ellipsoids.
- Still built by a script in Blender (repeatable, Git-tracked), checked by check_models.py, previewed with backface
  culling.

### 6.3 Rig and alignment
- Keep the same R15 skeleton and joint table for every build (all 84 animations shared).
- Part splits at the same places on every build; neck mark, hip height and arm pivots per build as today
  (ClothesConfig.Bodies already holds neckMark, squatBarRest, benchBarClear).
- Arms: each build's arm must hang outside its own lats and belly so arm swings don't clip (wider builds = arms
  further out; the shoulder pivot stays fixed by the skeleton).

### 6.4 Budgets (about 30 players per server)
- **Proposal:** body 5,000-6,000 triangles including hands (hands ~600-800 each, not 1,400), clothes outfit ~2,000,
  full gear ~3,200 (gear session's budget): about 10,000-11,000 per fully dressed lifter, ~330k for 30 on screen
  (Roblox's automatic mesh LOD reduces distant ones). Six bodies share one topology, so memory is small; the real cost
  is authoring and checking.
- The hidden hand-shape swaps: rigid, low-poly, one set shared by all builds (scaled per build).

### 6.5 Clothes and gear (coordination, not ownership)
- The gear session owns gear (master mesh + fitter). The bodies must give it: smooth outlines without grooves, one
  shared topology, and stable part names. **Each new body means one more fitted clothes model and gear model to
  check and upload**, which is why the body count matters (§9).
- Tight clothes follow the big masses (delts, pecs, belly) but not the abs grooves; cuffs and waistbands make edges.
- [WORKING PRACTICE 2026-12-15/16, from the user's walking and squatting screenshots; not a design decision] Clothes on the moving muscle
  body: checked moving (walk, squat, bench, deadlift) on light, mid and heavy bodies, trained and untrained, from all
  sides; a garment bends only in a short band at the joint (knee sleeves: kneecap helper that pushes out only while
  the knee bends); where two body pieces overlap under cloth (a heavy body's belly "apron" over the hips) the cloth
  shares both pieces' movement by how near each skin is and keeps a little room below the waist. Full rules:
  `References/Body Study.md`, "Clothes and gear on the moving body".
- [WORKING PRACTICE 2026-12-16, from the user's screenshots: "ALOT of holes, and STUFF STICKING OUT ... REMEMBER THIS IS
  SKIN"; not a design decision] Skin is one closed surface: no holes, no slivers past the outline, from any side,
  standing or moving. The back and stomach muscle sleeves go only on bodies trained enough to show them
  (`MuscleBody.Back.minDefinition` 0.4: definition = training x leanness); untrained and fat bodies keep their own
  smooth torso (the sleeves folded over themselves at the sides there). Check every body change with
  `tools/studio/SkinHoleCheck.luau` (rays at the real meshes, read-only) on light, mid and heavy bodies, untrained,
  half-trained and maxed, in the walk and the three lifts; a pale skin under bright light hides faults in pictures.
- [WORKING PRACTICE 2026-12-16, from the user's screenshots of the untrained 120 and 53 kg bodies: "there should be a round
  belly ... there should not be a noticible compression on any part of the body"; built, waiting for the user's look]
  Untrained and fat bodies show no muscle edges: no pec slab (`Pec.minDefinition` 0.4), no press under the chest; the
  stomach runs from under the chest into the belly as one forward curve (no dip in the side outline); the torso's top
  never stands above the arm's top (one slope from the neck onto the delt); the hips' top and glutes sit inside the torso
  so the shorts' band never stands out as a ring. Every one of these fades in with lost definition (1 - firm), so the
  approved trained shapes stay. Check with ray outlines (front / side maps, the front depth profile) before pictures.
  2026-12-17: the round belly and fuller back are made in the FAT SOURCE DATA (art/scripts/reshape_fat_torso_01.py,
  designed at the 120 kg size the user sees), not by moving the sparse game mesh at runtime (that made folds and lumps);
  the two lobes under the abs are folded away on every body (MuscleBody.LowerLobes).

### 6.6 Heads
- Keep the player's own head at its normal size by default; make it read by integration (traps/shoulders wrap the lower
  third, no ledge, no visible neck).
- **[OPEN]** test a slightly bigger head (HeadScale 1.1) on the big builds in the comparison prototype; Roblox scales
  hats and hair with it.

---

## 7. Comparison prototype plan [EXPERIMENTAL; round 1 built 2026-11-13, results in §10]

**Goal:** decide the direction with pictures before any body is replaced.

- **New files only:** `art/scripts/build_cartoon_body_04.py` (shared cage), `art/blender/CartoonBodies_04_Proto.blend`,
  previews `art/previews/Redesign_Proto_*.png`. `CartoonBodies_02.blend` and its scripts stay untouched.
- **Builds in the first round:** Lean (Skinny), Heavier (Fat), Muscular, each as CURRENT vs NEW, side by side.
- **Views:** front, back, side, three-quarter, flat-black silhouettes, plus a head close-up (head/shoulder join) for each.
- **Same for every picture:** orthographic cameras at fixed positions, studio light, backface culling on, the same
  stand-in Roblox head (and one test with HeadScale 1.1), a scale bar and the 5.2 vs 5.9 stud height lines.
- **Also shown:** the height question (current taller legs vs a version with the extra height in the torso only),
  hands at game size, triangle counts per build, check_models.py result.
- **Clothing fit:** only where the gear session has a fitter ready; otherwise the tee/shorts preview colours.
- **Posed check:** squat bottom, bench lockout, deadlift start, arms overhead, a chest slap, using the existing
  animation scripts' poses, in Blender only.
- **Then STOP** for the user's pick. No uploads, no Studio, no replacing bodies until approved.

**Directed tests after the pick (each with a written pass/fail before it runs; replaces the dropped "stretch" test):**
1. Blender: each new body through the five check poses; pass = no tearing, no arm through torso/belly, hands meet the
   bar positions within 0.05 studs.
2. Blender: gear fitter on each new body (when the gear session's fitter is ready); pass = its clearance checker clean
   at rest and in the poses.
3. Studio (after an approved upload): spawn as each build; Roblox walk/run/idle; one training rep of each lift; one
   celebration with a hand swap; pass = feet on the floor, bar in the hands, no clipping seen, no errors.
4. Studio: computer lifters at a meet across classes; pass = the two-axis mapping gives the expected looks (table §5.3).

---

## 8. Animations

See section 8 detail below (inventory). Strategy [EXPERIMENTAL]:
- **One shared rig and one shared set** for every build (the 84 animations and their timing, triggers, lift mechanics,
  minigame timing and success/fail logic stay exactly as they are).
- **Per-build corrections in code, not per-build animation copies:** bar contact already uses per-build numbers
  (squatBarRest, benchBarClear, StationPoseAnimator following the hands). Bodies are designed with arm clearance.
- **Per-build variants only where a Studio test shows bad clipping** (e.g. hands-on-body moves on the widest builds),
  generated by the same scripts with an arm-offset setting, and only after asking the user.

### 8.1 Inventory (2026-11-12; full raw table with keyframes, ids and code lines in the session notes
`side-session-notes\local_10230866-...\animation-inventory-raw.md`)

**Facts that apply to all of them:**
- **84 animations** in `art/animations/` (+ `R15_BlockRig.rbxmx`, Roblox's stock R15 block rig, the source of the joint
  table: not an animation). Station 3, Setup 3, Fail 6 + Bailout 6 + Grinder 6 + Dramatic 6, Celebration 22, Emote 8,
  Entrance walk 9 + hype 10 + touch 1, Chalk 3, Bench shirt 1.
- **All generated by scripts** from ONE shared joint table (`art/scripts/station_animations.py`); every other generator
  loads it. `LIFTER_RIG=block` rebuilds the original block-rig versions.
- **Live vs new:** every id in the configs is the ORIGINAL upload (block rig, hip height 2.0) and works in the live game
  on block bodies. The 83 changed files + `Celebrate_Shhh` are the TALLER versions (hip height 2.4): **not uploaded,
  not tested in Studio**. Keyframe timing is identical to the originals (checked on all 83).
- **No per-build animation variants exist.** The only per-build correction is in code and moves the BAR, not the arms
  (`ClothesConfig` squatBarRest / benchBarClear, `StationPoseAnimator.barSpot`). Hand targets on the body assume the
  block body's width (`celebration_animations.py:33`: "the body is no wider").
- **Tested on the current cartoon bodies in Studio:** Station Squat/Bench/Deadlift (with the bar offsets) and Setup
  (meet lift) on all three builds; idle/run. Everything else: not seen on the cartoon bodies yet.
- **Found during the inventory:** `Celebrate_Shhh` has no id and is missing from `CelebrationConfig`, so its Point
  hand timeline can never play; `Chalk_Coach_Back` puts the coach's hands at a fixed spot on the lifter's back made for
  the block body (likely inside the Heavy build); `Entrance_Touch_GameFace` is now rarely or never reached (every meet
  level has hype moves since 2026-11-12); celebration/emote files end up to 0.017 s short of their config length
  (1/24 s sampling, harmless).

**Reading the tables:** Risk = how close the pose brings hands/arms to the body (clipping risk on wider bodies).
Reuse = can it play on the redesigned bodies unedited? **Yes** = expected fine; **Check** = test in the directed
Studio test, probably fine; **Fix likely** = expect a per-build adjustment (code offset or a script variant, with
the user's OK). Visual issues on current models: hands read small in every hand pose; arms close to the body clip
most on Heavy/Muscular.

**Lifts and setups** (StationPoseAnimator in training, MeetLiftAnimation at meets; hands grip via code)

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| Station_Squat / _Bench / _Deadlift | the rep loop (6 s) | High: bar on back / chest / along thighs | Check: per-build bar numbers needed for each new body; squat keeps block arm angles (`SQUAT_ARM_RESOLVE = False`) |
| Setup_Squat / _Bench / _Deadlift | meet walk-up, unrack | High (squat, deadlift), Med (bench) | Check, same bar numbers |

**Fails** (StationAnimationConfig.failFor from LocalMeetService / warm-up; style chosen per player)

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| Fail_Squat_1/2, Fail_Bench_1/2, Fail_Deadlift_1/2 | default fails | High (bar on body, sitting, hands on hips) | Check; hands-on-hips likely sinks into Fat / Big and buff -> Fix likely |
| Fail_Bailout_* (6) | push the bar away, shake out | Med | Check |
| Fail_Grinder_* (6) | long grind, then drop | High | Check (bar numbers) |
| Fail_Dramatic_* (6) | floor slaps, hands on head, arm over face | High | Fix likely on the big builds (hands on head/face pass close to traps) |

**Celebrations** (CelebrationService / CelebrationCinema; hand swaps from HandShapeConfig)

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| WingspanHold, ArmsUpBounce, SkyPoint, CrowdPleaser, FistSalute | arms out / up | Low | Yes |
| ChalkClapPump, ExitFistPump, MilitarySalute, LightsArmsUp, PointAndPrance, ThankYouWave | clap, salute, pump, wave | Med | Check |
| WingspanBiceps | crouch + double biceps | Med-High | Check |
| Shhh | finger to lips | Med-High | Needs an id + config entry first (missing) |
| ReliefRoar, SitAndLaugh, RackSideRoar, CrouchRoarJump, WingspanCrunch, DisbeliefPrayer, LeapAndBow, BowAndRise, RecordJumpRoar | crouches, kneels, bows, fists at chest/belly, prayer, sitting | High | Fix likely on Fat / Big and buff (fists at the belly, knees to the belly, forehead to the floor) |

**Emotes** (EmoteService from the emote wheel)

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| Wave | wave | Low | Yes |
| ChalkClap, DoubleBiceps | clap at chest, flex | Med | Check |
| BeltTighten, TrapSlap, PointLaugh, SitBreath, MostMuscular | hands on belt/shoulders/belly, sitting, crab pose | High | Fix likely (these touch the body on purpose: the hand target must follow each body's surface) |

**Entrances** (MeetEntrance; walks also on computer lifters)

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| Walk_Swagger, Stomp, Airplane, RaiseRoof, CrowdLift, SuperHeavy, ArmUp | walk-out strides | Low | Yes (new walk speeds go live WITH the new ids) |
| Walk_Hype, Walk_WarCry | arms close to the sides / swung behind the hips | Med | Check |
| Hype_OverheadClap, WingsV, CrowdLift | open moves | Low | Yes |
| Hype_Flex, NeckRoll, WarCrouch | flex, claps, crouch | Med | Check |
| Hype_Belt, ChestSlap, TrapSlap, ChalkRitual | slaps and tugs on the body | High | Fix likely |
| Touch_GameFace | chest clap + belt tap | High | Fix likely, but rarely reached now |

**Chalk and gear**

| Animation | Purpose | Risk | Reuse |
|---|---|---|---|
| Chalk_Lifter | chalking at the bowl | Med | Check |
| Chalk_Coach_Back | coach's hands on the lifter's back | High (other body) | Fix likely: the coach's distance must follow the lifter's build |
| Chalk_Coach_Talk | coach with clipboard | Med | Check (on the coach's own build) |
| BenchShirt_ArmsForward | arms forward while a bench shirt is worn | Low | Yes |

**Summary:** about 17 play unedited, about 35 need only a check, and about 26-32 (the deliberate self-contact moves,
the crouch/kneel celebrations, the dramatic fails and possibly the default fails' hands-on-hips) will probably need a
per-build adjustment on the heaviest builds. Shhh first needs its id and config entry.
The best fix is a body-surface target per build (the scripts already place hands with targets like `B(v)`), so one
script setting regenerates the affected clips per build; whether that means per-build uploads is a decision for after
the directed Studio test.

---

## 9. Contradictions and decisions for the user

**User's answers to the first three (relayed by the coordinating session, 2026-11-12):**
- The eight body types were only a test of what Claude could make; the set should be redesigned to fit the quality
  standard, not bound to eight. Muscularity and body fat as separate parameters is still wanted.
- Heads vs taller bodies: fine; the redesign settles head size and height together.
- Animations: the 84 were re-made for the taller rig (not uploaded); the originals are kept (live ids, and
  `LIFTER_RIG=block` in the scripts rebuilds them).
- The "stretch" test is dropped; future body tests must be new and clearly directed (the prototype plan in §7 is that).

1. **Body count [OPEN, recommendation updated]:** **six sculpted bodies** (Skinny, Skinny-fat, Fat, Fit, Muscular, Big
   and buff) on one shared cage, two axes (muscle from PP, fat from bodyweight), small steps inside each body. That is
   one more than GAME_DESIGN §38.2's approved "five builds to start" (it adds Fat and Fit, folds "average" into Fit's
   smallest step), so §38.2 needs the user's OK to change. **Cost per body:** one fitted clothes model + one fitted gear
   model to check in every lift pose and upload, a hand size, bar-contact numbers (squatBarRest, benchBarClear) and a
   neck mark. Six is the most Claude recommends for now; the shared cage makes adding more later cheap.
   Start the comparison with three (lean, heavy, muscular).
2. **Height and head [settled together in the prototype]:** the ~13% taller pass (legs x1.23) makes the head a smaller
   share of the body and moves away from the long-torso/short-legs Roblox look. The prototype shows the current height
   vs the extra height moved into the torso, with the head at 1.0 and 1.1, before the 84 re-made animations are
   uploaded (they aren't yet, so changing course is still cheap). Heads read mainly through trap/shoulder integration.
3. **Animations [context confirmed]:** the re-made set has IDENTICAL keyframe timing to the committed originals (all
   83 changed files checked; only poses and AuthoredHipHeight 2 -> 2.4 differ), so timing, triggers, lift mechanics,
   minigame timing and success/fail logic are preserved. No new animation changes without asking.
4. **Muscle and fat as separate parameters** need bodyweight to move; today only the admin panel moves it. The fat axis
   only shows on computer lifters until Bulk/Maintain/Cut (§38.3) is built.
5. **Muscle from PP grows fast early** (Skinny to Muscular in weeks today). Recommendation: hold the top looks for PP
   0.95-1.10+, as in §5.3.
6. **Per-lift muscle emphasis** (squat legs, bench chest, deadlift back): yes or no?
7. **Style consistency:** the gym follows a "realistic, bright and clean" style (References/Visual Style) while the
   bodies are cartoon. Already accepted in §38.7; worth checking in the prototype that the bodies sit well in the gym.

---

## 10. Comparison results

### 10.1 Prototype round 1 (2026-11-13) [EXPERIMENTAL, waiting for the user's pick]

User: "Yes, build prototype". Built headlessly in Blender; nothing uploaded, no game file or existing model changed.

**Files (all new):**
- `art/scripts/build_cartoon_body_04.py` -> `art/blender/CartoonBodies_04_Proto.blend` (Skinny, Heavy, Muscular on the
  current taller heights, plus the same three with the extra height in the torso; stand-in heads in "Preview").
- `art/scripts/check_proto_04_poses.py` (rigs the bodies with build_cartoon_rig_02.py's joints and automatic weights,
  poses them with the real animation files through gear_fit_03.py's pose_rig; saves nothing back).
- Pictures: `art/previews/Redesign_Proto_Compare_{Front,Back,Threequarter,Side,Silhouettes}.png` (current vs new, same
  cameras, light, stand-in head, backface culling), `Redesign_Proto_Height.png`, `Redesign_Proto_HeadSize.png`,
  `Redesign_Proto_PoseCheck.png`.

**How the new bodies are made:** each body is one smooth distance field. Forms melt into each other with a chosen
softness (pec into delt, delt over the arm, traps up the head's sides, belly into chest and hips); definition is
CARVED in as shallow grooves (sternum, pec edge, ab lines, glute fold) on the muscular build only; left and right
limbs stay separate surfaces; arms join the torso only at the shoulder, legs only at the hips. Every position follows
the skeleton's joint heights. Meshed with OpenVDB, thinned to 4,800 triangles, fold-checked.

**What changed (seen in the pictures):**
- No balls: the abs are grooves in one stomach, the glutes one mass with the thigh, the heavy belly part of the torso
  with love handles, the lats flow from the armpit to the waist.
- No flat ledge under the head on any build; the muscular traps climb the head's sides; the heavy build's round
  collar meets the head.
- Side views now differ by build (shallow lean torso, forward belly, deep muscular chest and upper back).
- No doll-joint shoulder knobs; no pinched knees or ankles; rounded shoe-like feet.

**Checks:** check_models.py **CHECK PASSED** (18 meshes, 45,600 triangles in the file); 0 folded edges on all six bodies
after the fold fix; posed in 9 moments (rest, squat bottom, bench at the chest, deadlift bottom, arms up, double
biceps, chest slap, belt tighten, crouch roar) without tearing.

**Budget:** body 4,800 + hands 2,800 (still the 1,400-triangle hands_03) = 7,600 per body (current: ~7,900-8,000).

**Height (Redesign_Proto_Height.png):** with the extra height in the torso and block-length legs, the bodies read
more like Roblox characters (long torso, short legs) and the head becomes a bigger share of the body. Choosing it
means re-making the animations again for that joint table (the scripts do it automatically, as for the taller pass)
before any upload; the taller-legs animations aren't uploaded yet.

**Head size (Redesign_Proto_HeadSize.png):** 1.1 changes little now that the shoulders wrap the head; 1.0 (the
player's normal head) is Claude's recommendation.

**Known issues found by this round (for the production step):**
1. **Shoulder stretch in raised-arm poses** (squat bar hold, arms up, double biceps): the trap and delt skin stretches
   into a sheet. Cause: automatic weights; needs tuned weight zones (traps on the torso, delts split between torso
   and arm), as any production body would.
2. **Self-contact moves clip on the wide builds:** in Chest Slap the hands sink into the heavy and muscular chests
   (as §8.1 predicted). Needs per-build hand targets (see §8).
3. A small dark notch where the muscular delt/pec groove meets the armpit.
4. Hands are still the 1,400-triangle set; a lighter, chunkier hand is a separate step.
5. **The prototype is NOT on a shared topology** (§6.2): it was built as distance fields to iterate the look fast.
   If the direction is approved, the production step either puts every build on one shared cage (best for the gear
   fitter and future builds) or keeps one mesh per build; that choice comes with the production plan.
6. Torso-tall variant can't be pose-checked until animations exist for its joint table.

**Decisions for the user:** keep this direction or change it; taller legs (now) or the extra height in the torso;
head 1.0 or 1.1; then the production plan (six bodies, shared topology, tuned weights, hands) before anything goes
into the game.

**[APPROVED 2026-11-13] Height goes in the torso** (user: "Height in the torso", after the round-1 pictures). The
new bodies use the TORSO_TALL joint table (build_cartoon_body_04.py): block-length legs (ankle 0.252, knee 1.178,
hips 2.0, HipHeight 2.0), waist 2.54, shoulder joint 4.38, elbow 3.51, wrist 2.59, neck 4.70 (torso about x1.35,
arms x1.2, legs x1.0). **Arms shortened [APPROVED 2026-11-13, user: "Yes fix the arms, legs are good"]:** x1.2 of
the block arm instead of x1.35 (elbow 3.40 -> 3.51, wrist 2.37 -> 2.59), so the hands no longer hang to mid-thigh on
the big-handed builds; prototype rebuilt (CHECK PASSED, 0 folds; long-arm version kept only as a scratch copy).
Consequences, none done yet:
- The 84 re-made taller-LEG animations (uncommitted, AuthoredHipHeight 2.4) no longer fit the chosen bodies; do not
  upload them. Because the legs are block length again, the committed originals (AuthoredHipHeight 2) already fit the
  legs and root moves; only arm/hand targets (bar, belt, chalk, chest) need re-making for the longer arms and torso.
- lifter_heights.py, the rig scripts, ClothesConfig (HipHeight, squatBarRest, benchBarClear, neck marks) and the gear
  fitter all follow the taller-leg table today; they move to this table in the production step.
- Head size and the direction itself are still open (Claude recommends head 1.0).

**Torso-tall pose check (2026-11-13, `art/previews/Redesign_Proto_PoseCheck_TorsoTall.png`):** the three torso-tall
bodies rigged on the TORSO_TALL joints and posed with the COMMITTED original animations (git HEAD copies in the
session scratchpad, AuthoredHipHeight 2; the repo's animation files were not touched). Same 9 moments as round 1.
- Legs and root moves fit as authored: feet stay on the floor in the squat, deadlift and crouch; no tearing.
- Same shoulder stretch as round 1 when the arms go up or back (squat bar hold, arms up): an automatic-weights issue,
  not a height one.
- Hand targets land wrong because the arms are longer: chest-slap hands reach the collar/face instead of the chest,
  belt-tighten hands sit below the belly instead of at the belt. Expected; these are the arm/hand re-makes listed above.
- At rest the hands hang to the upper thigh (longer arms); reads Roblox-like, worth a look in the gym.

**Dressed preview (2026-11-13, user: "the pure body is throwing me off"):** the torso-tall bodies dressed with
build_cartoon_clothes_02.py's own garment code (heights moved to the torso-tall table, quick automatic cut, no
hand fixing), stand-in block heads: `art/previews/Redesign_Proto_Dressed_{DefaultOutfit,Variety,PoseCheck}.png`.
Quick-cut flaws that production fitting fixes (not body problems): small holes in the skinny shorts, a tear at the
muscular tee's armpit, the tank top cut too narrow on the muscular build, a gap at the heavy tee's back hem.

**Gear on the new bodies (2026-11-13, shorter arms; user: "show me a example but with gear on"):** the gear session's
build_cartoon_gear_03.py run UNCHANGED (in memory, EXPORT = False, its pose checks reading the committed block
animations) on a scratch copy of the torso-tall bodies laid out like CartoonBodies_02.blend. No gear file, export or
.blend of the gear session was written. Pictures: `art/previews/Redesign_Proto_ShortArms_{Gear,GearPoses,Clothes,
Body}.png` (Clothes = the quick cut above, re-run on the shorter arms).
- Singlet, lever belt (CENTRAL on the back), knee sleeves and wrist wraps fit all three builds with no hand tuning
  and follow every pose: the fitter's "a redesigned body is a re-run" works.
- The v3 TEE does not yet fit the new shoulders: its sleeves stand off the shoulders like pads, skin shows between
  sleeve and body, and the tee pokes through the singlet's chest in jagged patches (muscular worst). The new bodies'
  traps/delts melt into one slope, where the old ones had a clear shoulder knob the fitter keys on. Production fix:
  tune the fitter's shoulder/yoke landmarks (gear session's tools; coordinate, don't edit from here).
- Pose relief hit its 0.05 cap on every item and build (the raised-arm shoulder stretch, issue 1 above).

### 10.2 Gear remade from the user's photos (2026-11-13) [EXPERIMENTAL, waiting for the user]

User: "Fix the gear, here are prime examples of how singlets, belts, knee sleeves, and wrist wraps are supposed to be
fitted. Study the photo closely and remake it closely", with 17 photos (a brand's catalogue shots of a singlet over a
tee and a lever belt; national-team lifters squatting and posing in singlets, belts, knee sleeves, wrist wraps). Our
gear keeps its own brand (CENTRAL, memory gear-brand-central); only the fit and construction were copied.

**What the photos show (observations):**
- Singlet over a fitted short-sleeve tee; the tee's crew neck shows above the singlet's front scoop. Front scoop deep
  (well below the collarbones), back a shallower U, both piped in the accent colour. Wide straps sitting ON TOP of
  the shoulders, the shoulder tops in the accent colour. Deep armholes. A narrow accent side panel from the armhole
  down to the hip. Short legs, about a third down the thigh, plain hem, skin-tight (on the heavy lifters it stretches
  over the belly). A logo on the chest under the scoop and one across the middle of the back.
- Belt: about 4 inches tall, thick, stiff: it stays a straight band and does NOT follow the body's curves; worn round
  the navel, OVER the singlet, pressing the fabric (and on big lifters the belly) in above and below it. Double
  stitched edges, a steel lever on the front (a little off centre in some shots), holes on the tongue.
- Knee sleeves: thick tubes centred on the knee, from the lower third of the thigh to just below the top of the calf;
  they round the knee into a near-cylinder. Bare skin between the singlet's hem and the sleeve.
- Wrist wraps: a thick wound band right over the wrist joint, from the base of the palm up the forearm, a logo and a
  thumb loop; far wider than the wrist.

**Built:** `art/scripts/build_cartoon_rig_04.py` -> `art/blender/CartoonBodies_04_Rigged.blend` (the new bodies rigged and
split into R15 parts, the layout the gear tools read) and `art/scripts/build_cartoon_gear_04.py` ->
`art/blender/CartoonGear_04_Proto.blend`: tee and singlet as smooth shells over the groove-free body field (singlet 0.04
outside the tee from the same field, so it cannot cut into it; tight on the legs), clean curved neck/strap/armhole
lines, accent panels on clean straight lines, piping from the rolled hems; v03's belt at the navel (a third of the way
hip -> shoulder) pressing the fabric in; v03's knee sleeve as a thicker, rounder tube on the knee; v03's wrist wrap moved
down over the joint. v03 (the gear session's) is used as a library and unchanged. Prototype only: no export, no upload.

**Hands (user: "for squat, the palms are open, deadlifts palm are open ... clapping the hands are phasing through each
other"):** the game already shows FISTS while gripping the bar and in belt tighten, double biceps, the roars
(HandShapeConfig); the earlier prototype pictures drew open hands everywhere, which was wrong. `art/scripts/
check_gear_04_poses.py` now draws the game's hand shapes, and prototypes a CONTACT FIX: in moves where the hands meet
something (claps, praying hands, fists together, palms on the chest, fists on the belt) each arm is bent by two-bone IK
so the hand ends on its contact point for that build (touching, not passing through). In the game that would be an
IKControl per arm driven by a per-move contact table: a game-code change, not built, needs a Studio test.

**Results (pictures `art/previews/Redesign_Gear04_{MeetGear,Clothes,LiftPoses,HandContacts}.png`):**
- Singlet over a black tee with the crew neck showing, deep front scoop and back U piped red, red straps over the
  shoulders, red side panels armhole -> hip, short plain legs; belt round the navel pressing the fabric in; knee sleeves
  on the knee with bare skin above; wraps over the wrist joint; new sneakers that cover the flat-topped feet.
- check_models.py CHECK PASSED on CartoonGear_04_Proto.blend (232 meshes) and CartoonBodies_04_Rigged.blend (45).
- Hands: fists in the lifts, belt tighten, biceps, roars. Contact fix (preview only): fists land on the belt either side
  of the lever; roar fists press together; clap and overhead-clap palms meet; chest-slap palms land on the chest;
  prayer hands meet (the animation's crossed forearms stay crossed).
- **PERFORMANCE WARNING:** full meet gear is ~10,400 triangles per lifter (tee ~2,700, singlet ~3,300, belt 1,036,
  sleeves 1,224, wraps 880, sneakers ~1,270) + the body 7,600 = ~18,000, over the §6.4 target (~10-11k dressed) and the
  approved 3,200 for gear. Production must thin it (tee ~1,200, singlet ~1,600, sleeves ~800) before any upload.
- Still rough: small crinkles at the tee's sleeve cuffs and where the straps meet the head; the knee-sleeve gap is
  narrow on the muscular build.

### 10.3 Gear v4 round 2 (2026-11-13): straps, fabric thickness, slimming [EXPERIMENTAL]

User: "slim it down and fix these ... the straps of the singlets are being flipped inside out and mixed around, and i
can see bodies are still phasing through the singlet ... the straps are morphing while keeping a thin layer causing a
crease look".
- **Cause 1, inside-out/creased straps:** the singlet was a paper-thin sheet with its edges folded inward; from most
  angles the back of the sheet showed. **Fix:** real fabric thickness (0.018, Solidify inward, the inside copy kept only
  along the openings) and a separate raised red binding strip along the neck and armholes (the photos' piping).
- **Cause 2, twisting straps / body through the singlet:** the straps followed the upper-arm bones; the body's own
  trap skin did too (automatic weights). **Fix:** the singlet follows only the torso and thigh bones; the body's skin
  (build_cartoon_rig_04.shoulder_weights) and the tee (hold_shoulder) are held by the torso inside the shoulder joint,
  fading to the arm at the joint. The straps' inside is smoothed where they climb the traps.
- **Slimmer:** the tee worn under the singlet is cut to what shows (sleeves, collar, round the straps) as its own piece
  ("TeeUnder"; the everyday tee stays whole); fewer points along every edge; belt 22 segments, knee sleeves 16x6, wraps
  12 round. Full meet gear ~6,600 triangles (was ~10,400): under-tee ~1,100, singlet ~2,600, belt 868, sleeves 648,
  wraps 672, sneakers ~750. With the body (7,600, of which hands 2,800) ~14,200: still over the ~10-11k target; the
  lighter hands (planned) and a thinner singlet are the next savings.
- check_models CHECK PASSED (CartoonGear_04_Proto.blend 242 meshes, CartoonBodies_04_Rigged.blend).
- **Left:** at the very top of a raise (arms straight overhead, double biceps) the tee sleeve still tears at the
  armpit: the one-joint R15 shoulder's limit; needs hand-tuned shoulder weights in production. The hand contact fix is
  still preview-only (game code + Studio test needed).

**Round 3, knee sleeves (2026-11-13; user: the sleeves "look compressed and small ... cant be floating with spaces
inbetween the knee and the sleeve. It needs to be a accessory, that morphs with the shape of the leg"):** each sleeve
is now a thick neoprene shell over the leg's own smoothed shape (thigh, kneecap, calf), outside 0.065 off the skin and
0.055 thick, so its inside hugs the skin (0.01) and its ends show the full thickness; from the lower thigh (knee +0.36)
to mid-shin (knee -0.42), smooth weights across the knee. Singlet legs shortened (crotch -0.06). ~1,150 triangles a
pair (was 648): full meet gear ~7,100. Picture `art/previews/Redesign_Gear04_KneeSleeves.png`. CHECK PASSED. The bare
strip between singlet and sleeve is narrow on the heavy and muscular builds (their crotch sits low).

**Round 4, knee sleeves (user: "they seem to thick, they need to be thinner and morph off the leg more", 4 close-up
photos):** outside 0.030 off the skin over the knee, 0.020 at the ends (they grip there), 0.020 thick; squat room cut to
0.012 (the full 0.05 had puffed the whole sleeve up at rest). The kneecap and calf now show through. Markings as the
photos: the logo low on the front in the accent colour, two short accent stripes angled toward the back under the top
edge and over the bottom edge. CHECK PASSED; picture `Redesign_Gear04_KneeSleeves.png` (replaced).

**[APPROVED 2026-11-13] Gear v4 look** (user: singlet round 2 "Look about right", knee sleeves round 4 "Yes looks
right"): singlet over a black tee with piped edges and torso-held straps; belt at the navel; knee sleeves thin and snug
from the lower thigh to mid-shin. Still open before production: the armpit tear at extreme arm raises, the in-game hand
contact fix, the triangle budget (~7,100 full gear + body), uploads.

---

## 11. Production plan: new bodies and gear into the game [PLAN, 2026-11-13, each phase waits for the user's OK]

What is approved so far: cartoon direction, height in the torso (TORSO_TALL, arms x1.2), the gear v4 look. Everything
below moves the prototype into the game in phases. Each phase ends with pictures/checks and a stop for the user's OK.
Nothing is uploaded without the user's explicit OK. Nothing is committed without being asked.

### Phase 0: decisions and a safe checkpoint (user)
**Answered 2026-11-13 [APPROVED]:** six bodies; two axes; one shared base mesh; v03 gear/clothes NOT uploaded
(kept as reference); head 1.0 (recommended, not objected to). GAME_DESIGN §38.2 updated. Still open: the checkpoint
commit (item 6).
1. **Body count:** six sculpted bodies (Skinny, Skinny-fat, Fat, Fit, Muscular, Big and buff) vs GAME_DESIGN §38.2's
   approved five (adds Fat and Fit, folds "average" into Fit). Claude recommends six; §38.2 changes only on the OK.
2. **Two physique axes** (§5: muscle level from PP, fat from bodyweight over a per-level lean weight; top looks held
   for PP 0.95-1.10+; per-lift emphasis yes/no). Needs the OK before LifterBuild changes.
3. **Head size 1.0** (the player's own head unchanged; Claude's recommendation).
4. **One shared base mesh for all six bodies** (one topology, each build a reshaped copy: the gear fitter, clothes and
   future builds stay cheap) vs one separate mesh per build (simpler now, every new build costs a full refit).
   Recommended: shared base.
5. **The gear session's v03 gear/clothes (fitted to the CURRENT bodies, 11 uploads waiting):** don't upload them if
   the new bodies go ahead (they'd be thrown away); keep them as reference.
6. **Checkpoint commit** of today's work before production starts (CLAUDE.md: commit a working version before a major
   change). Many files are uncommitted, including the gear session's; the user decides what goes in.

### Phase 1: skeleton and animations
- `lifter_heights.py`: a third table, TORSO (legs x1.0, torso x1.35, arms x1.2, HipHeight 2.0), chosen like
  `LIFTER_RIG` today; arms get their own factor (today ARM = TORSO).
- Re-make all animations from their scripts for that table (`station_animations.py` and the celebration, emote,
  entrance scripts). AuthoredHipHeight becomes 2.0; keyframe timing stays identical (as in the taller pass). Bar,
  belt, chalk and chest hand targets follow the new arm reach.
- The uncommitted taller-leg set (AuthoredHipHeight 2.4) is replaced. Keep a copy outside the game folders first.
- **Check:** Blender pose check of every station rep and the hardest moment of each animation on all bodies; the
  keyframe-time diff against the originals must stay identical.

**Phase 1 results (2026-11-13) [DONE, waiting for the user's look].** Headless Blender only; nothing uploaded, nothing
committed, no game code changed.
- `lifter_heights.py`: three tables chosen with `LIFTER_RIG`: **torso** (default: hips/HipHeight 2.0, torso x1.35,
  arms x1.2 with their own `ARM` factor), **taller** (2.4, x1.15) and **block**. The old v02 body/rig/clothes scripts read
  this file too: rebuild those only with `LIFTER_RIG=taller`. (`build_cartoon_rig_04.py` and `check_gear_04_poses.py`
  only borrow rig_02 helpers that don't use the table: unaffected.)
- All 84 animations re-made into `art/animations/` from their own scripts: **keyframe times identical to the committed
  set in all 84 files**; AuthoredHipHeight 2.4 -> 2; names, priorities, loops, markers unchanged. The taller-leg set is
  in commit 1481684. The scripts were proven unchanged for the old rigs: `LIFTER_RIG=taller` rebuilds the committed
  taller set (83 files byte-identical, Setup_Squat within 0.000002) and `block` rebuilds the original block fails exactly.
- Script changes (all keep taller/block output as it was):
  - `within_arm` / `hand_on_body` (station_animations.py): a hand ON the body is moved with the torso, but if the
    shorter arms can't reach it, it rises just enough to keep the block rig's arm bend. Used by the entrance, chalk,
    fail and celebration/emote (`B()`) hand targets. Without it the hips/belt/fists-low moves locked the arms straight.
  - **Belt hands go to the new bodies' navel belt** (`on_belt`, `BELT_B`: 2.79 up, a third of hips -> shoulder): the
    block rig's belt keys were at its waist (2.25-2.45). Emote_BeltTighten miss 0.17 -> 0.002.
  - **Squat J-cups for the torso bodies: 4.19 (3 holes up, +0.525)**, not the taller rig's 4.365: this rig's bar on
    the back stands at 4.31, so 4.365 would sit above it. The squat walk-in's duck dips go 0.175 deeper to match.
    Bench cups stay 3.315 (lockout now 3.47). **Phase 4: StationLayout `tallSquatJCupRaise` 0.70 -> 0.525.**
  - The hype moves' arm solver retries from fresh starts when a solve misses by > 0.25 (Hype_CrowdLift had stuck for
    two frames: miss 1.25 -> 0.15).
  - Entrance walk speeds drop back to the block-leg numbers (Swagger 4.48 studs/s etc.): they already match
    EntranceConfig's `walkSpeed` values, so nothing changes in the game.
- Hand misses (the scripts' own checks) are at the taller set's level; small increases left in WingspanBiceps,
  PointLaugh, MostMuscular, Hype_Flex, Hype_WarCrouch, Setup_Bench (each <= 0.1 more). SitAndLaugh, LeapAndBow and
  BowAndRise keep their old large misses (as before).
- **Pose check** (`art/scripts/check_torso_anim_poses.py`, read-only on CartoonBodies_04_Rigged.blend, the game's fists,
  bar and bench drawn): `art/previews/TorsoAnim_{Stations,Celebrations,Emotes_Chalk_Shirt,Entrances,Fails}.png`,
  97 moments x 3 builds. No foot below the floor anywhere. Hands cross into the torso only in: TrapSlap (hand on its
  own shoulder), SitAndLaugh, and on the **Heavy** belly in BeltTighten, MostMuscular, Coach_Talk, WingspanBiceps,
  WingspanCrunch: the per-build contact fix of Phase 4.
- **Open for the user / later phases:**
  1. The squat bar sits **0.08-0.15 into the upper back** on all three prototype bodies (their traps are thicker than
     the block box the approved arm angles were set on). Suggest fixing it once the Phase 2 bodies exist (the back
     changes again), with a per-body bar depth next to `squatBarRest`, or moving the hands back ~0.15 for all.
  2. Hype_CrowdLift: a one-frame catch-up at the top of the first overhead lift (0.69 in 0.025 s; taller's fastest
     step 0.52). Small; worth a look in Studio.
  3. The lower-leg PREVIEW box dips 0.06 into the floor at the deadlift fail's bottom (block-box artefact; the real
     calves don't).
  4. Fail_*_Bench pictures show the bench fails upright (drawn in the root's frame, not on the bench).
- **User review 2026-11-13: NOT accepted** (clipping, chicken-wing deadlift arms, hips sitting back, bar into the
  back). Diagnosis and standards: `References/Character Animation Quality.md`. Measured root causes: the torso table's
  arms (x1.2) are too short for its torso (x1.35): no correct deadlift set-up exists on it (arms x1.5 make one); the
  animations use one shoulder width but the six bodies have six (hands land up to 0.6 apart); shared bar contact on
  different body depths. **APPROVED 2026-11-13: arms x1.5** (user: "1."): torso table arms x1.5 (elbow 3.287, wrist
  2.148; hands at hip height), deadlift solver fixed (torso rig only), all 84 animations re-made (times identical).
  The Phase 2 bodies need the longer arms too (TORSO_TALL E/WR in build_cartoon_body_04.py; Phase 2 session).

### Phase 2: production bodies
- Six bodies built from the prototype's distance-field method on the shared base (if approved in Phase 0), the
  anatomy checklist in §4, the small in-between steps in §5.5 as per-part width/depth scales in code.
- **Hand-tuned shoulder weights** (the armpit tear at full arm raises, §10.3): traps and upper chest held by the torso
  (started in `build_cartoon_rig_04.shoulder_weights`), the deltoid split torso/arm, checked in arms-up, overhead clap,
  double biceps and the squat bar hold.
- **Lighter hands:** about 600 triangles each instead of 1,400 (open hand plus the Fist, Point and ThumbsUp swaps),
  sized per build (prototype 1.05 / 1.30 / 1.50).
- **Budget per body:** about 5,500 with hands (today 7,600).
- **Check:** check_models.py CHECK PASSED, 0 folds, the pose check, front/back/side/three-quarter pictures with
  backface culling, then the user's look.

**Phase 2 results (2026-11-13) [EXPERIMENTAL, waiting for the user's look].** Headless Blender only; nothing uploaded,
exported or committed; no game file changed.
- **Rebuilt with arms x1.5 (2026-11-13, user's pick "1. Arms x1.5", see `References/Character Animation Quality.md`
  §2.1):** elbow 3.287, wrist 2.148 (were 3.51 / 2.59); legs, torso, shoulder 4.38 and hands unchanged. Set in
  `build_cartoon_body_05.py` (`S` = the heights the shapes are written on, `L` = the built skeleton; `body_spec` stretches
  the arm shapes along the arm, muscles lengthened with their bone, same thickness); `build_cartoon_body_04.py` left as
  it was. Shoulder zone kept at the measured place (shoulder - 0.57). Now 2,114 points / 2,112 quads, body 4,224 + hands
  1,200 = **5,424 triangles**; 0 folds / 0 inside-out on all six; CHECK PASSED on both files (32,544 / 60,840 tris).
  Tee test, skin points through: squat bar hold 0-1, arms up 0, bench 0-2, double biceps 0-9, overhead clap 28-128
  (about as before). The figures below are the x1.2-arm build's where they differ; its two .blend files are kept in
  `D:\ClaudeScratch\bodies05_armsx12`. Pose pictures still use the committed block-rig animations (made for short
  arms: the deadlift fists now go into the floor until Phase 1's re-made set is used).
- **Longer thighs (2026-11-15, user: "Can we make the legs, a little longer. so there is a gap between the singlet,
  and the knee sleeves?", then "Knee 1.00" from a mock-up, `art/previews/Bodies05_LegTrial_{Front,Side}.png`):** knee
  1.178 -> **1.00**, hips kept at 2.0 (HipHeight, station heights and the arms x1.5 deadlift fix unchanged): thigh
  0.822 -> 1.00, shin 0.926 -> 0.748. `build_cartoon_body_05.py`: `L["K"] = 1.00`, `leg_z` stretches the leg shapes
  along thigh and shin like the arms. Raising the hips instead was advised against (taller lifter, the hands above the
  hips again). Now 2,168 points, body 4,332 + hands 1,200 = **5,532 triangles**; 0 folds; CHECK PASSED on both files.
  Tee test about as before (squat bar hold 0, arms up 0-1, double biceps 0-6, bench 0-2 but Big and buff 14 at most
  0.05 deep, overhead clap 32-120). Every knee-bending animation and the gear need re-making for the new knee. The
  knee-1.178 files are kept in `D:\ClaudeScratch\bodies05_knee1178`.
- **Softer inner elbow (2026-11-15, asked by the animation session):** on the big builds a deeply bent elbow sank the
  forearm into the biceps (anim_qa arm_in_body over its 0.26 limit on Big and buff from ~128 degrees, so ~10 moves had
  their elbows capped). Measured on every point, the knee-1.178 bodies were just as deep; anim_qa samples every other
  point and missed it there. Fix in `build_cartoon_rig_05.spread_elbows`: the upper-arm/forearm weight split blended
  over +-0.75 along the arm on the INSIDE of the elbow only (the bony back keeps its point; a blend all round made a
  rubber-hose bend at 90 degrees). Big and buff at 130/138/148 degrees: 0.26/0.27/0.32 -> 0.06/0.14/0.26 (every
  point), 0/0.085/0.21 (anim_qa's sampling). Tee test unchanged; CHECK PASSED. Picture:
  `art/previews/Bodies05_Close_ElbowBend.png` (top: before, bottom: after; Big and buff and Fit at 90 and 130 degrees).
- **Body polish: armpit and hip folds (2026-11-17, user picked "Body polish") [EXPERIMENTAL, waiting for the user's
  look; nothing exported, uploaded or committed].** New `art/scripts/skin_split_solve.py`, called by
  `build_cartoon_rig_05.py` (RIG05_SOLVE=0 = the old weights, checked identical to the live ones): round the shoulder
  and the hip, each skin point's share of torso vs limb is SOLVED so the skin keeps its edge lengths, flips no
  triangle and doesn't crumple over arm/hip sweeps plus the game's own hardest moments (arms up, overhead clap, squat
  bar hold, bench, double biceps, squat bottom, deadlift, sitting), all six builds together. The R15 part split is
  unchanged (taken before the solve). Skin folding onto itself, all six: arms up 14-104 -> 0-10 triangles, squat bar
  hold 14-84 -> 0-35, squat bottom hip 18-52 -> 0-2, sitting 0-48 -> 0-4; bench / chest slap / deadlift unchanged or
  better; overhead clap about as before (thin builds better, the two biggest a little worse bare). Clothed (gear v7
  rebuilt on the new weights, check_layers_05): body under tee / tee under singlet fewer on all six (Fit 62 -> 25,
  66 -> 21); v4 tee test overhead clap 32-119 -> 10-34, Big and buff bench 14 -> 0; elbow sweep identical; CHECK PASSED.
  **Found:** the "jagged seat facets" in Blender pictures are mostly Blender bending each face's stored normals; shaded
  as Roblox does (each point's normal turned by its own bone blend) they are not there. Pictures are now rendered that
  way. **Left:** the tee's sleeve hem crumples into a zigzag under a fully raised arm on every build (worst Big and
  buff), about the same before and after: the hem follows skin that bunches under the arm (one-joint shoulder); best
  fixed in the gear (a stiffer hem). The shirt slips a little more under the rigid belt's lower edge in the squat
  bottom (Fit 63 -> 87 points; known, nothing goes through the belt). Front crease across the chest with the arms up is
  still there. Pictures: `art/previews/BodyPolish/BodyPolish_*.png` (rows: bare before/after, clothed before/after).
  Knock-on if approved: rebuild CartoonBodies_05_Rigged.blend (rig_05), then re-export the bodies
  (export_cartoon_body_08.py) and rebuild + re-export the gear (build_cartoon_gear_07.py, export_cartoon_08.py: v7
  copies the body's weights); re-run anim_qa. The result built in scratch: D:\ClaudeScratch\folds\Prod_Rigged.blend.
  **Big and buff's deltoid cap (same day, anim_qa on all 108 animations):** 19 clips failed upper_in_head 0.15-0.19
  (limit 0.12), all Big and buff with the arms overhead: the solve had moved its outer deltoid cap a little further onto
  the arm (torso share 0.12 -> 0.07) and it rose into the head. `build_cartoon_rig_05.deltoid_cap_patch`: on Big and
  buff ONLY, the cap (more than ~0.45-0.7 from the shoulder joint, outside it, at shoulder height) takes back the
  pre-solve weights, blended. Head depth back to 0.06-0.09 (as before the solve); the other five builds identical (weight
  difference 0); Big and buff keeps arms-up folds 0 (was 14), squat hip 0 (18), deadlift 0 (28), sitting 0 (20); squat
  bar hold 28 (polished 26, before 20), double biceps 4 (polished 0, before 10). So Big and buff no longer shares every
  weight with the other builds (only the deltoid cap differs; the part split is still shared).
- **Collarbone / shoulder helper bone: tested and STOPPED (2026-11-17, user: "Ship, test collarbone", then "Stop
  here").** Goal: the singlet stretching/tearing at the armpit with the arms up. Headless Blender test on all six (scratch
  D:\ClaudeScratch\folds\clav_*.py, Clav_Rigged.blend): a helper bone per side at the shoulder joint turning half as
  far as the arm (as a client script would drive it), shoulder skin re-split torso -> helper -> arm. Folds went to 0 (arms
  up, squat bar hold) but the skin round the armpit stretched MORE (p99 2.0-2.3x -> 2.3-2.8x; under the straps
  1.2-1.6x -> 1.6-2.1x); lifting the shoulder joint like a real collarbone (0.15 / 0.3 studs) was worse (2.4-2.9x);
  with simple weights the shoulder tops bulged and opened slits beside the head. Reason: with the arm overhead the skin
  between the side of the ribs and the arm's root must cover a longer path; bones only change where that stretch goes.
  So the singlet's armpit has to be solved in the singlet's design (a deeper armhole cut out of the stretching zone,
  straps held on the torso). Not tested in Studio (the one test upload was refused by the user's permission settings;
  not needed after this result). Also tried and dropped the same day: pinning the strap band of the skin to the torso
  (`skin_split_solve.py` SOLVE_HOLD_X, OFF): more stretch and the folds came back.
- **Grip hand (2026-11-13, for the deadlift, later every lift; user: the fingers must be "actually wrapped around
  grabbing it"):** `build_cartoon_hands_04.py` shape "Grip": a bar hole along hand-space X at `GRIP_C` (0, -0.197,
  -0.40), radius 0.062 (0.075 studs at Fit's 1.22; one mesh scaled per build). Fingers run from the knuckles under the
  bar, up its far side and curl back over the top; the thumb closes the other way across the index and middle fingers.
  600 triangles. In `CartoonBodies_05_Rigged.blend` as `<Build>_Grip<Side>` in "SwapHands05" (hidden like the others),
  each with a `grip_point` property (rest, rig space: where the bar's centre goes; game code should use it instead of
  the hand centre). CHECK PASSED (138 meshes). Pictures: `Bodies05_Close_Grip.png` (with a bar), `Bodies05_Close_HandShapes.png`.
- **Files (new):** `art/scripts/build_cartoon_body_05.py` -> `art/blender/CartoonBodies_05.blend` (the six bodies +
  open hands; stand-in heads in "Preview"); `art/scripts/build_cartoon_hands_04.py` (the hands);
  `art/scripts/build_cartoon_rig_05.py` -> `art/blender/CartoonBodies_05_Rigged.blend` (`<Build>Rig` + the 14 parts
  `<Build>_<Part>`, the layout `build_cartoon_gear_04.py` reads; swap hands in "SwapHands05");
  `art/scripts/check_bodies_05.py` (pictures + shoulder measure, read-only). Build names in objects: Skinny, SkinnyFat,
  Fat, Fit, Muscular, BigBuff. Prototype 04 files untouched.
- **One shared base mesh:** the Fit field meshed with OpenVDB and remeshed into even, mirror-symmetric quads
  (QuadriFlow): 2,062 points, 2,060 quads, closed, one piece. Every build (Fit too) is that mesh reshaped onto its own
  distance field (points carried along with their body part by rays from the bone axes, snapped onto the surface,
  evened out along it). **Same point count, order and faces on all six**; weights and the R15 part split are shared by
  point, so every part also has one topology across builds.
- **The six:** Skinny, Fat (the prototype's Heavy) and Muscular keep the prototype's shapes (Muscular's grooves
  widened for the even mesh, the delt/pec line moved off the armpit: §10.1 issue 3); Skinny-fat (skinny frame, soft low
  belly and handles, flat chest), Fit (the base: athletic V, round delts, faint abs) and Big and buff (widest: traps up
  the head, deep thick chest, thick firm waist, no ab lines) are new. Side silhouettes differ per build.
- **Shoulders:** the torso/arm split spread over a wide strip of skin (`build_cartoon_rig_05.spread_shoulders`). Tested
  with the gear session's v4 tee (`make_tee`, in memory, its `hold_shoulder` off) and `gear_fit_03.clearance` on all
  six, skin points through the tee: squat bar hold, arms up, bench 0 on five builds (Big and buff 2-5, at most 0.055
  deep; Fit's bench 3, 0.009 deep); double biceps 0-5 (the §10.3 tear). Automatic weights tore in the squat bar hold
  (Fit 5, Fat 17); a zone-based tuning (torso only under the armpit, a short ramp) tore in every raise (23-58) and was
  dropped. **Left:** arms crossed overhead (OverheadClap) still pokes through (21-121 points): the one-joint R15
  shoulder; candidates are the in-game hand contact fix (it changes how far the arms cross) or more tee room there
  (Phase 3).
- **Hands:** one distance field per hand (palm, knuckles, fingers with hard creases between them, thumb), 600
  triangles each, 0 folds: Open in the body, Fist / Point / ThumbsUp as swaps; sizes Skinny 1.05, Skinny-fat 1.12,
  Fit 1.22, Fat 1.30, Muscular 1.50, Big and buff 1.58.
- **Budget:** body 4,120 + two hands 1,200 = **5,320 triangles per body** (was 7,600).
- **Checks:** check_models.py CHECK PASSED on both files (CartoonBodies_05 18 meshes; _Rigged 126 meshes); 0 folds
  and 0 inside-out faces on all six; posed with the committed block-rig animations (Phase 1's set not ready) in squat
  bottom, bench, deadlift, squat bar hold, arms up, overhead clap, double biceps, crouch roar, chest slap, walk.
- **Pictures:** `art/previews/Bodies05_Lineup_{Front,Back,Side,Threequarter}.png`, `Bodies05_Silhouette_{Front,Side}.png`,
  `Bodies05_Close_{HeadShoulders,Hands,HandShapes}.png`, `Bodies05_Pose_*.png` (+ `_ShoulderClose`/`_ShoulderBack` for the
  raises). Backface culling on, the same stand-in head.
- **Known:** the R15 parts now keep the whole body's smooth normals (no shading line at the cuts); chest-slap hands
  still sink into the wide chests (needs the per-build hand contact, Phase 4); the in-between steps (§5.5) are code
  (Phase 4), not built here; for Phase 3, `build_cartoon_gear_04.py` must read `build_cartoon_body_05.body_spec` and the
  six names, and its `hold_shoulder` should go (the tee then copies the body's spread weights, as tested).

### Phase 3: clothes and gear on every body (v04 pipeline)
- Run `build_cartoon_gear_04.py` on all six bodies: tee and under-tee, singlet, belt, knee sleeves, wrist wraps,
  sneakers (built). Still to build the v04 way: long sleeve, tank, shorts, joggers, squat suit, deadlift suit, bench
  shirt, knee wraps.
- **Budgets:** under-tee ~800, singlet ~1,600, belt ~700, knee sleeves ~800 a pair, wraps ~500, sneakers ~600.
  That puts full meet gear at about 5,000; with the body, a fully geared lifter lands about 10,500, the §6.4 target.
- Game-format export (one skinned mesh per R15 part, colour keys, the CENTRAL logo as the one tinted decal). Also
  test ONE skinned mesh per item instead of per part (fewer draw calls) in Studio; switch if it works.
- **Check:** clearance and pose checks on every item, every build, rest and the lift poses; the user's look.

### Phase 4: game code (needs Studio tests; written incrementally, existing game kept playable)
- `ClothesConfig`: HipHeight 2.0; per-body neckMark, squatBarRest, benchBarClear for the six bodies; the asset ids.
- `HandShapeConfig`: hand sizes and the new shapes model.
- `LifterBuild` (+ ComputerLifters, MeetFigures, LocalMeetService, MockMeetService): six bodies and the two axes,
  only after the Phase 0 OK; GAME_DESIGN §38 updated to match.
- `LifterBodyService` / `WornGearFit.dressCartoon`: with gear on, the under-tee replaces the tee.
- `StationPoseAnimator`, `StationPoses`, `MeetLiftAnimation`: bar heights from the new body marks.
- **Hand contact fix:** a per-move contact table (claps, prayer, fists together, palms on the chest, fists on the
  belt) and an IKControl per arm that puts the hands on their contact point for each build (the preview's rule).
- Computer lifters wear random gear (memory: NPC lifter gear) on the new bodies.

### Phase 5: uploads (only on the user's OK, one batch at a time)
- Six bodies, the hands model, a clothes and a gear model per body, the logo image, every re-made animation; then the
  ids into ClothesConfig / WornGearConfig / HandShapeConfig / the animation configs.
- The old cartoon bodies and the block-rig animations stay until the new ones pass Phase 6.

### Phase 6: Studio and phone tests
- Studio play tests: the gym, every station lift, a meet with computer lifters, celebrations, emotes, the gear toggle,
  the clothes menu; two-player test; `tools/studio/PerformanceAudit.luau`; Rojo checksums (memory: Rojo misses edits
  during Play).
- The user checks the frame rate on a phone (Claude can't measure it).
- Then DEVELOPMENT_STATUS.md (coordinated with the gear session, which owns it today) and the switch-over.

**Order and size:** Phase 0 is decisions only. Phases 1 and 2 can run at the same time (skeleton/animations vs body
sculpting), then 3, 4, 5, 6 in order. Each phase is a session's worth of work or more; Phase 4 is the riskiest (game
code that needs Studio).

## 12. The three coach bodies (prototype 01, 2026-11-24) [APPROVED 2026-11-24, user: "They look right" (the toned version)]

From the user's descriptions (2026-11-23), GAME_DESIGN §40.5. Built by `art/scripts/build_coach_bodies_01.py` ->
`art/blender/CoachBodies_01.blend`, pictures `art/previews/CoachBodies01_{Front,Back,Side,Threequarter}.png` (next to
the Fit lifter for scale, backface culling on). Nothing rigged, exported, uploaded or committed.
- **Method:** the approved body-05 method on each coach's OWN skeleton: the shared base mesh (Base05_Fit, same points
  and order as the six lifter bodies) reshaped onto the coach's field; an approved build's shapes moved onto the coach's
  joint heights (each part stretched or squashed between its joints) plus the coach's own shapes.
- **Coach Squatavious** ("a really muscular short midget"): the Muscular build, 8% wider, big traps, on a very short
  skeleton: thigh 0.52, shin 0.42, torso 1.95, arms 0.70 + 0.70 (hips 1.19, neck 3.14; ~4.3 studs with the head, the
  lifters ~5.9).
- **Coach Benchamin** ("a muscular guy with less muscular legs"): the lifters' skeleton; Muscular torso with a bigger
  chest, Big-and-buff delts, traps and arms; the Skinny build's legs 14% thinner.
- **Coach Sumo** ("a skinnier/leaner guy with a really short torso long legs and long arms"): the Skinny build on
  thigh 1.55, shin 1.10, torso 1.70, arms 1.40 + 1.45 (hips 2.90, neck 4.60, wrist 1.50: hands at the knees).
- **More toned (user 2026-11-24, "Make them all more toned"):** Sumo is now the Fit build's muscles slimmed (torso 88%
  wide, limbs ~80% thick) instead of Skinny; Benchamin's legs are the Fit build's leg muscles at 80% (thin but
  defined) instead of Skinny legs. All three get DEFINITION LINES measured off their own surface (`tone()`: sternum,
  pec edge, centre line, ab rows (two on Squatavious's short torso, three on the others), obliques, spine, shoulder
  blades, biceps/triceps, delt/biceps, two quad lines, hamstrings, calf; groove radius 0.065, depth 0.030-0.034), so
  the lines sit at the same shallow depth on any shape. The Muscular build's own grooves are replaced by these.
- **Checks:** 4,332 triangles each + 600 per hand; 0 folds, 0 faces turned in; CHECK PASSED.
- **Rigged (2026-11-24, after the approval) [EXPERIMENTAL, nothing exported or uploaded]:**
  `art/scripts/build_coach_rig_01.py` (run on CartoonBodies_05.blend) -> `art/blender/CoachBodies_01_Rigged.blend`:
  `<Coach>Rig` + the 12 skin parts + open hands + stand-in head, swap hands (Fist, Point, ThumbsUp, Grip, SquatGrip)
  in "CoachSwapHands"; each rig keeps `hip_height` (Squatavious 1.192, Benchamin 2.0, Sumo 2.902: the game's
  HipHeight per coach) and `skeleton`. Weights: build_cartoon_rig_05's own weight code (the lifters' shared weights and
  R15 part split, same faces per part), exactly the lifters' weights (a coach-only re-run of the fold solve,
  COACHRIG01_SOLVE=1, changed nothing visible and made the clothes' sleeves bend differently from the arms: off);
  5,532 triangles each with hands.
- **Clothes (2026-11-24, user: "Start the coaches cloths") [APPROVED 2026-11-24, user: "Cloths look right"]:**
  `art/scripts/build_coach_clothes_01.py` (run on CoachBodies_01_Rigged.blend) -> `art/blender/CoachClothes_01.blend`:
  every basic clothes item (tee, long sleeve, shorts, joggers, sneakers, with their white pieces) as
  `<Coach>_<Item>__<Part>`, taken from the uploaded clothes 14 (tee: CartoonGear_07, the rest: CartoonGear_05_Knee100)
  of the most similar lifter body (Squatavious: Muscular; Benchamin: BigBuff tee, Fit joggers/shoes; Sumo: Fit tee and
  shoes, Skinny joggers). Each clothes point is PINNED to the skin triangle under it (same triangles on every body) and
  re-placed on the coach at the same height above the skin; loose fabric (over 0.05 from the skin, and the whole
  jogger lower legs) follows the skin's smooth movement round it instead (pinned, it frayed into spikes at Sumo's cuffs
  and crotch); the jogger cuff keeps its own height (0.20 above the ankle; Squatavious's half-length shins crushed it);
  the lifter pieces' weights are kept (= the coach skin's); shading normals recomputed for the coach's shape (the copied
  ones drew spiky creases); then a pose RELIEF (gear_fit_03.pose_relief's method for split pieces) in the coach moves,
  the joggers also over the tee hem; not the sneakers (it swelled a shoe). Coaches wear tee + joggers + dark sneakers
  in their QuestConfig colours (MeetFigures.build).
  Check `art/scripts/check_coach_clothes_01.py` (skin points the clothes cover at rest that come out in the coach
  moves; the same check on the lifters' approved clothes as the baseline): every coach at or near the lifters' level
  (upper arms 1-8 vs lifters 2-7, torso 4-24 vs 1-25, feet 13-16 in the walk vs 10-18; Squatavious's walk legs 14/13
  vs at most 6/9, not visible in the pictures); CHECK PASSED (207 meshes). Pictures
  `art/previews/CoachClothes01_{Front,Back,Side,Threequarter,Poses}.png`. Small leftovers: the white sleeve bands
  ruffle a little on Sumo and under one arm on Benchamin; the tee hem's red dots under Benchamin's waistband are gone.
  About 11,000 triangles per dressed coach (body ~5,500 + clothes worn ~5,500), the same as a dressed lifter.
  Pose check `art/scripts/check_coach_rig_01.py` (the game's animations posed as Roblox does) ->
  `art/previews/CoachRig01_Poses.png`: standing, coach talk, chalk clap and walking bend cleanly on all three. Known,
  for the animation phase: the coach back slap's hands land at face height without a lifter in front (on Squatavious
  a lifter's back is far above his reach); on Sumo the talk's hand-on-hip lands on the upper thigh (his hips are
  high and his arms long); arms raised sideways (not a coach move) pull the big delts flat on Squatavious and
  Benchamin (the coach fold solve changed that little).
- **Next, after the user's OK:** rig each on its own skeleton (build_cartoon_rig_05 with the coach's joint heights),
  clothes in each coach's colours fitted per body, uploads (ask first), then the game: a per-build HipHeight and joint
  marks (LifterBodyService already takes joints from the template), the gym coaches, the meet coach (MeetCoachLook),
  the Mock Meet coach and the dialogue portraits.

## 13. Coach personality redesign: the four turnaround sheets [APPROVED 2026-11-30]

User, 2026-11-30, after "Coach personalities": four turnaround sheets made from Claude's descriptions (ChatGPT), then
"Now create the ingame models based off these characters, You can go against the player build rule of the current
body builds". Sheets: `References/Coach Concepts/{GymOwner,Squatavious,Benchamin,Sumo}_Turnaround.webp` (front, side,
back, three-quarter). The coaches may have their own bodies, not only shapes of the six player builds. The Gym Owner
is based on the user's own coach, with his permission (a cartoon likeness; real logos become CENTRAL).

Checklist per coach (what each sheet shows; every in-game piece is checked against it):
- **Gym Owner:** heavy, extremely buff (huge round shoulders and arms, deep chest, a firm belly low and forward, long
  thick torso on shorter thick legs, big calves); bald; red headband with a navy top stripe and a front patch saying
  CENTRAL, knotted with two tails; light jaw stubble; big smile; fitted black tee with a dark-grey CENTRAL across the
  chest; black shorts above the knee; black smartwatch on the left wrist; short black socks; black trainers, red laces.
- **Coach Squatavious:** very short, extremely muscular (deep six-pack, big chest, huge traps, huge quads and calves);
  tall golden spiky hair standing straight up (a full crown of spikes), short blond sides below the band; wide yellow
  headband; yellow racerback tank; black lever belt (red edge, white stitching, steel lever); black wrist wraps with
  red stripes; black shorts with white piping and a white drawstring; black knee sleeves; white high socks; black
  squat shoes with a strap.
- **Coach Benchamin:** huge muscular upper body with a six-pack on thin, lean legs; backwards trucker cap (white mesh
  front with a strap, red back panel and brim, red button); brown hair down the back and sides below the cap; thick
  brown full beard and moustache, smile showing; red racerback tank with CENTRAL in white varsity letters; black elbow
  sleeves; black wrist wraps with red stripes; white towel over the left shoulder; black shorts with a white waistband
  and drawstring; black trainers with white soles.
- **Coach Sumo:** lean and lanky (long legs, long arms, short torso); full tousled brown-grey hair swept up and back;
  grey beard and moustache, smile; blue track jacket, cropped at the waist, half zipped, stand-up collar, white
  stripe down each sleeve, white cuffs, white CENTRAL on the chest; stopwatch on a black lanyard; black track pants
  with a white stripe down each side and a white drawstring; white knee-high socks with two black stripes; black flat
  slippers.
- **All:** the game's standard head and face (the sheets' smile); chunky mitt hands.

### 13.1 Full quality pass against the sheets (2026-11-30 to 12-01) [REJECTED 2026-12-01: bodies and clothes; heads, hair, faces and prints kept - see §13.2]

User 2026-11-30 (a full redesign brief, written with ChatGPT): reference fidelity first, all four views; heads,
shoulders, custom clothes, soft materials, natural hair, faces; before/after comparisons in the same cameras; nothing
uploaded, imported, committed or marked final before approval. The 01 coaches and every earlier Blender file are kept
(backups of the scripts in `D:\ClaudeScratch\coach_backup_2026-11-30`).

**Measured, not eyeballed.** Each sheet's figures and each render are cropped to the figure and put side by side on a
5% height grid (`D:\ClaudeScratch\coach02\grid_compare.py`); landmarks are read in HEAD WIDTHS (head width = 1).
Finding (2026-12-01): the v02 pass had made the heads bigger (head scale 1.15-1.30) but the bodies were the problem:
their legs were a third to a half of the sheets' length (crotch 0.34-0.67 head widths high against the sheets'
1.4-2.4), so the heads looked too big and the figures squat. The "heads too small" look of the 01 coaches came from
bodies that were far too WIDE (the Owner's shoulders ~3.75 head widths against the sheet's ~3.0), not from the heads.

| Sheet landmarks (% of the height from the top) | chin | shoulder joint | elbow | wrist | crotch | knee | height in head widths |
|---|---|---|---|---|---|---|---|
| Gym Owner | 19 | 27 | 40 | 53 | 66 | 80 | 5.45 |
| Coach Squatavious (spikes included) | 28 | 35 | 44 | 57 | 64 | 76 | 5.6 |
| Coach Benchamin (cap included) | 18 | 29 | 43 | 55 | 64 | 79 | 6.0 |
| Coach Sumo (hair included) | 16.5 | 27 | 40 | 55 | 49 | 72 | 7.7 |

**What changed (v03 proportions):** every coach is built with the lifters' head size (1.2 studs, head scale 1.0) and
the sheet's own body lengths around it (`build_coach_bodies_02.SK3`); the game scales the WHOLE coach to his size in
the world (`MODEL_SCALE`: Owner 1.0, Squatavious 0.78 so he stays tiny, Benchamin 0.90, Sumo 0.76). Widths are matched
in head widths too (the Owner 10% narrower than v02 with thighs 1.27x thicker; Squatavious narrower; Benchamin's top
15% wider and his "thin" legs 1.5x the 01 ones; Sumo's legs and pants much slimmer).

**Coach head (proposed):** every sheet head rounds off into a dome on top; the default Roblox head is a flat-topped
block. The pass makes one coach head mesh: the default head's width, height and jaw, a bigger top rounding (0.40
against 0.28), so faces and head pieces sit as before (`build_coach_heads_02.py`, `Shared_Head`). This changes the
"All: the game's standard head" line above and needs the user's OK (one extra mesh upload; the face then goes on the
head as its texture instead of a decal).

**Rebuilt in the pass (all [EXPERIMENTAL] until the user approves; the 01 coaches and files are kept):**
- Bodies on the v03 skeletons (`build_coach_bodies_02.py` -> `CoachBodies_02.blend` -> rig v2 ->
  `CoachBodies_03_Rigged.blend`, then `refine_coach_detail_02.py`: one subdivision pulled onto each coach's shape so the
  raised muscles show, the upper torso trimmed to 4,900 triangles; ~16,700 triangles per body). Owner: round delts on
  the torso's corners, thick arms, thighs 1.27x; Squatavious: Muscular masses, raised pecs and six-pack, legs 1.45x,
  arms 1.30x; Benchamin: his own big top 15% wider (the BigBuff arm swap squashed his forearm on the new skeleton and
  was dropped), legs 1.5x; Sumo: slim, long.
- Clothes and gear made for each coach on his own body (`build_coach_garments_02.py` -> `CoachDressed_03.blend`, 74
  pieces), placed at the sheets' heights: the Owner's tee over the shorts' top, mid-bicep sleeves, short-inseam
  shorts, crew socks, chunky trainers with red laces, the watch; Squatavious's racerback tank, deep lever belt (red
  edges, white stitching, steel lever), piped shorts, knee sleeves, high white socks, strap shoes, wraps; Benchamin's
  red racerback tank, elbow sleeves, wraps, towel, white-soled trainers; Sumo's cropped half-zip jacket (collar, zip,
  white cuffs and sleeve stripes), slim striped pants, ribbed knee socks over them, slippers, lanyard and stopwatch.
  Tops are measured from the torso, arms and upper legs together (the rig's parts have open edges at the shoulders,
  and the hips' flanks belong to the leg parts: measured alone they tore the shoulders and notched the hem).
- Head pieces (`build_coach_heads_02.py` -> `CoachHeads_02.blend`): the domed coach head; the Owner's soft fabric
  band (lower, the dome showing), chunky knot, long fabric tails; Squatavious's dense crown of fat flame spikes
  growing above the band, short neat hair below it; Benchamin's tall structured trucker cap worn backwards (mesh
  front with holes, snapback arch and strap, red back panel, big brim angled down), wavy hair under it, a round full
  beard; Sumo's hair from big swept locks (quiff, top, back, sides) and his short trimmed beard with a pointed tuft.
- Faces (`make_coach_faces_02.py` -> `art/images/CoachFace_*.png`) and the CENTRAL prints (`make_coach_prints.py` ->
  `art/images/Print_CENTRAL_Sans.png`, `Print_CENTRAL_Varsity.png`; the Owner's tee and patch, Benchamin's tank,
  Sumo's jacket).
- Checks: `check_models.py` CHECK PASSED on CoachBodies_03_Rigged, CoachDressed_03 and CoachHeads_02; the same 16
  bones and 14 body parts on every coach, every garment weighted (`D:\ClaudeScratch\coach02\rig_check.py`).

**Still different from the sheets (honest list, 2026-12-01):**
- Skin colour: the game paints coaches (198, 140, 104); the sheets are lighter and pinker (the user's call).
- The sheets stand the arms out a little (an A-pose) with the hands clear of the hips; the rig's rest pose hangs the
  arms straight, so in the stills the big hands touch the hips (an idle animation can open them out).
- Tank necklines and straps are wider than the sheets' thin straps and deep scoops; the Owner's sleeve hems still
  show a small notch where sleeve meets body.
- Fine surface detail the sheets show is simpler here: the mesh holes on Benchamin's cap, the beard and hair strands,
  Squatavious's ab and quad separations under the tank, the shoes' panels.
- Sumo's hair is fuller and rounder than before but still less tousled than the sheet.

**Performance (warn before uploading; counted 2026-12-01, `D:\ClaudeScratch\coach02\tri_count.py`):** Owner 36,500
triangles (body with hands 20,600, clothes 11,600, head and pieces 4,300), Squatavious 50,600 (23,300 / 20,300 /
7,000), Benchamin 51,800 (26,800 / 14,500 / 10,500), Sumo 46,900 (22,900 / 17,400 / 6,600); all four on screen ~186,000.
That is heavy for phones. Before upload: drop the detail pass on the bodies (about -11,000 each) or keep it only for
cutscene close-ups, and decimate the busiest clothes (Squatavious's belt pieces and socks, Sumo's pants); a target of
~20,000-25,000 per coach is realistic without visible loss at gameplay distance.

### 13.2 Clothes rebuilt as real garments on the APPROVED coach bodies (2026-12-01) [EXPERIMENTAL, waiting for the user's visual approval]

User 2026-12-01 on §13.1: "it looks like you just placed the cloths on the models and not made the cloths fit the
model ... I don't know why you changed the actual build of the coaches ... Look at the old models how the body and legs
actually blend together smoothly ... I ask for improvements only for just the clothing and hair." The v03 bodies gave
the Owner and Squatavious tiny waists (shorts and legs looked stuck on), Squatavious huge legs and a belt that did not
fit, every coach "traps" (a muscle ridge at the neck that the clothes were stretched over), a dent in Sumo's chest and a
wide neck; the clothes were skin-tight, torn at the shoulders, and the body showed through (Benchamin, Sumo).

**Rules from this (APPROVED by the user's correction):**
- When the user asks for clothes and hair, the approved BODIES are not touched. The coach bodies are the 2026-11-30
  rigged bodies `art/blender/CoachBodies_02_Rigged.blend` (the "BEFORE" in the comparisons), heads at the v02 head
  scales (`build_coach_bodies_02.HEAD_SCALE`: Owner 1.21, Squatavious 1.30, Benchamin 1.30, Sumo 1.15). The v03
  skeletons, `widen` and `refine_coach_detail_02.py` are not used (kept in `D:\ClaudeScratch\coach_backup_2026-12-01`).
- Clothes are never a thin copy of the skin. A garment is its own shape: it spans muscle grooves, hangs from the
  widest point above it, stands off the skin by its looseness, and ends in clean hems; no muscle ridges show through
  a shirt or jacket, and no skin shows through anything.

**Method (`art/scripts/build_coach_garments_04.py` -> `art/blender/CoachDressed_04.blend`):** each garment is a "tube"
round a line (the torso's vertical, a bone): the body is measured round it by rays from outside (the outermost skin at
every height and angle), every skin point of the measured parts forced inside it, muscle grooves bridged (a closing:
grown then shrunk, so it never gets bigger than the body), smoothed, HUNG from the chest (front and back) or the thigh,
and kept clear of the arms. The cloth is a 0.06-stud shell of that shape, its ease applied along the surface's normal,
cut by clean planes and curves; it is solid inside except near an opening, where it is hollow with a real hem (half the
triangles). Sleeved tops go smoothly over each shoulder (the deltoid's own round surface + ease, from a smoothed copy);
sleeves start under that and are capped at both ends. The neck opening is measured at the neck itself (the top ring of
the torso part, not the trapezius) and widens a little going up; tees and jackets also lose anything climbing the neck.
Skin weights come from the parts under each region (the shirt's body from the torso, sleeves from the arms, blended).
Every piece reports how far inside it the skin lies (`clearance ... skin at least X inside`).
- Gym Owner: a normal crew-neck tee (hangs from the chest over the belly, covers the trapezius to the neck, short
  sleeves to mid upper arm), shorts with a waistband and drawstring, crew socks, trainers with red laces, the watch.
- Squatavious: a scoop tank hanging from the chest to under the belt (racer back), a rigid lever belt of one even
  height sized round his own waist and clear of the tank and waistband (red edges, white stitching, steel lever, four
  holes), piped shorts with a dark waistband, knee sleeves round the knee only, white socks, strap shoes, wraps.
- Benchamin: a red racerback tank with deep armholes to the top of his shorts, even neoprene elbow sleeves, wraps, a
  thick towel over his left shoulder measured round the shoulder (drapes over the top, hangs down the front and back),
  shorts with a white waistband, white-soled trainers.
- Sumo: a loose cropped half-zip jacket (hangs from the chest, smoothed so no muscles show, full slim sleeves, white
  stripes and cuffs lying on the jacket's own surface, snug stand-up collar, zip), slim (not skin-tight) track pants
  with side stripes tucked into ribbed knee socks, slippers, lanyard and stopwatch.
- Heads: the §13.1 head pieces, faces and prints are kept unchanged at the v02 head scales; their triangle budgets were
  cut (`build_coach_heads_02.py` PIECES).

**Checks (2026-12-01):** `check_models.py` CHECK PASSED on CoachDressed_04 and CoachHeads_02; the same 16 bones and
14 body parts on every coach, every garment weighted (only the spare hand shapes are unweighted, as before).

**Performance (visible triangles per coach, counted 2026-12-01):** body with hands 5,532 (unchanged); Owner ~18,700,
Squatavious ~24,100, Benchamin ~24,400, Sumo ~24,000 (v03 was 36,500-51,800). Small pieces were cut to 55% of their
budgets and the big garments to 85% (`piece()`); hair, cap and beard budgets were cut too.

**Still not perfect (honest list):** small rough spots at a few cut edges (the lower front end of Benchamin's towel, the tank straps' armhole edge, the jacket's
shoulder line near the collar); Sumo's jacket still shows a soft hint of his chest; the sheets' A-pose arms, lighter skin
and fine surface detail (cap mesh holes, hair strands, ab lines) as in §13.1. Not checked in motion yet: the clothes in
the coaches' animations (needs the game's animations on the rig, or a Studio test after upload).

**APPROVED LOOK (2026-12-01, user: "They look good", seen in Studio):** the approved bodies, the CoachDressed_04
clothes (rounds 2-3 below + Benchamin's racer Y back), a STANDARD Roblox head per coach at its HeadScale
(1.21/1.30/1.30/1.15) with the skin colour and no built-in texture, the user's catalog picks (Squatavious 12843720696;
Benchamin 18847669290 raised 0.16 + 110662151667834; Sumo 128977425250405 + 134050595089533; the Owner bald, headband
still to choose) and the user's OWN faces (`art/images/CoachFaceUser_<Coach>.png` from References/Coach Faces). The
Blender heads, hair, caps, beards and my drawn faces are no longer used for the coaches.

**The gym owner made much bigger (user 2026-12-02: "Make gym owner much bigger, bigger than benchamin, Im not saying
rebuild his whole character just make him way bigger and wider"):** the same body and clothes stretched in the game,
`ClothesConfig.Bodies.CoachOwner.bodyScale` (1.4 across, 1.3 up, 1.3 deep; hip height with it), head 1.21 -> 1.36, the
headband scaled with the head. 7.7 studs tall and 4.7 across the chest (Benchamin 7.2 / 2.7). Seen in Studio, not yet
approved from pictures.

**Clothes in motion (2026-12-02, user: "make sure they are not phasing through their close"):**
`art/scripts/check_coach_clipping_02.py` counts skin through the clothes in the coaches' own clips on the game's files.
Fixes in `export_coach_02.py`: cloth close to the skin takes the skin's weights (`follow_skin`), and sleeves over a joint
(elbow sleeves, knee sleeves, socks) are two overlapping halves, each moving with its own body part (`JOINT_SPLIT`),
because the bodies are separate parts that overlap at the joints. Rule: never one continuous tight sleeve across a
joint on these bodies.

**In the game (2026-12-01):** the face sits on a CLASSIC head shape (SpecialMesh Head) over the invisible standard
head: today's standard head is a dynamic head whose sculpted eyes and nose show in the game (not in Studio's edit mode)
and bent the face drawing. Clothes go into the game CUT PER BODY PART (the game welds each piece to one part), stiff
pieces whole; a loose garment's sleeves must be PARTED from its sides below the armpit (`sleeves.separate`), or they
pull the side up like bat wings when the arms rise. Check every coach garment change with the arms raised and the legs
bent in a Studio play test, not only standing.

**Round 2 (2026-12-01, user: "gym owner has this weird texture to his shirt shoulder", Squatavious's tank "two giant
random curves", Sumo's jacket "crease texture kinda like it's extremely tight"):**
- Every top's body (+ the shoulder covers) is now SMOOTHED AS A SHAPE before it becomes a mesh (`blurred_field()`: the
  uncut outer surface sampled on a 0.02 grid and blurred with a 3D Gaussian, sigma 0.06; Sumo's jacket 0.08), then the
  openings are cut crisply and the hollow follows the smoothed surface. This removed the deltoid lumps, the shoulder
  ridge and the crinkles. Sleeves are left as plain tubes (blurring them separately from the body tore the shoulder).
  Smoothing the finished mesh instead was tried and rejected: it shrank the cloth and tore it open.
- A new check measures skin outside the FINAL cloth: 0 points on the tee, Benchamin's tank and the jacket; 2 tiny
  points (0.007) on Squatavious's tank.
- Squatavious's tank is a normal tank (as on his sheet): the armhole runs from the strap on top of the shoulder down to
  the armpit (`armholes=(arm_x + 0.24, SH - 0.15, 0.45, 0.50)`), no curves cut into the chest.
- Still left: a small sliver of arm skin at the Owner's armpit seen close up from the front; Benchamin's towel end.
- Hair, caps, headbands and beards will be REPLACED by Roblox catalog accessories on a standard Roblox head (user's
  request); the Blender hair pieces are not to be shipped.

---

## 14. Classic muscle bodies, prototype 01 (2026-12-03) [EXPERIMENTAL, waiting for the user's look]

**Why:** the user finds the current bodies "too weird" and asked whether to switch to R6 like popular gym games
(reference: the YouTube "Power Lifters GUIDE" video, about 16 moments sampled; the Medal clip would not play). Claude
advised against R6 (no knees or elbows: no real squat, bench or deadlift; all animations lost) and proposed the LOOK on
our R15 skeleton instead; the user: "Yes, prototype it". This would replace §1's 2026-12-02 "slightly realistic" body
direction only if approved.

**Seen in the reference:** the player's own Roblox head, face and hair; a skin-coloured sculpted torso (pecs, abs,
round delts) and thicker arms; plain block legs with shorts; muscle growth as part scaling ("+4% Muscle Size", "+8% Leg
Size" gene effects); only simple lifts (curls, wrist curls, crunches, incline bench), no deep knee bends.

**Built (headless Blender, nothing exported, uploaded or committed):**
- `art/scripts/classic_body_builds_01.py`: three builds on the CURRENT skeleton (hips 2.0, knee 1.00, shoulder 4.38,
  neck 4.70, elbow 3.287, wrist 2.148): Level 1 (beginner: the default block, soft pec plates), Level 2 (chest block over
  a waist block, square pecs, round delts, six-pack, biceps/triceps), Level 3 (big V of blocks, huge delts, traps up
  the neck, deep pecs). Rounded boxes with muscle melted on with small blends, grooves carved. The neck shows (torso top
  at the shoulder line). Hands: the approved hand meshes, 1.76 / 1.96 / 2.16.
- Read by the existing pipeline through `BODY05_BUILDS` (new optional hook in `build_cartoon_body_05.py`; also a
  zero-area-face cleanup before QuadriFlow that only runs when such faces exist; the six live builds are unaffected)
  and `check_bodies_05.py` (accepts the prototype's LABELS). Files: `art/blender/ClassicBodies_01.blend`,
  `art/blender/ClassicBodies_01_Rigged.blend`; pictures `art/previews/ClassicBody/`.
- One shared mesh for all three (4,976 body + 1,200 hand triangles), 0 folds; check_models.py CHECK PASSED on both files.

**Pose check with the live animations (honest result):**
- Deadlift start and walking: knees and elbows bend and read well.
- **Squat bar hold, squat bottom and bench: the shoulders crumple** (shoulder fold count 121-183 in the bar hold, the
  live bodies 0-35) and the hip area turns rubbery in the bench and walk. Cause: the shared weights were tuned for the
  round cartoon bodies; flat, wide block shoulders and a box pelvis need their own shoulder/hip weight pass (and maybe
  a softer delt-to-torso join). Not fixed: waits for the user's yes on the look first.
- Also left: a small dark dimple at the bottom of the sternum on Levels 2-3; Level 1's shoulder caps slightly faceted.
- Not done yet: clothes/gear on these bodies (each new body needs its fitted gear), Studio test, in-between steps.

**User's verdict on prototype 01 (2026-12-03): REJECTED** ("what you made just looks iffy"; its top was really a mid
stage). The user sent five screenshots of the bodies they like (top stage: enormous, many sharp-creased muscle masses;
beginner = the plain default block body; novice = normal proportions with a sculpted torso). Study notes:
`References/Power Lifters Study.md` (that game is R15 too).

**Look prototype 02 (2026-12-03) [EXPERIMENTAL, NOT shown to the user]:** `art/scripts/build_classic_body_02.py`
(high-resolution field meshes for pictures only, `art/blender/ClassicBodies_02_Look.blend`). Attempt 1: separate
ellipsoid muscles with crisp blends read as balls stuck on (abs, knees). Attempt 2: solid masses with carved grooves:
the grooves read as thin cuts, pecs as a pillow, knee lumps, slab feet. Hand-placed distance fields are not reaching
the reference's anatomy; next proposal: start from a real anatomical base (MPFB, CC0, already used by
build_lifter_body_01.py) with exaggerated proportions, detail baked to a normal map.

**Anatomy-based look test 01 (2026-12-03) [EXPERIMENTAL, NOT shown to the user]:** `art/scripts/build_anatomy_body_01.py`
(MPFB max-muscle male, head cut, each R15 part moved/stretched onto our joints and thickened, creases sharpened;
`art/blender/AnatomyBody_01_Look.blend`). Four tries. The real anatomy reads well on the arms, back and chest, but:
moving the arms out to a wide top-stage stance stretches the shoulder skin into a flat slab ("cape"); squashing the
legs to our 2.0-stud hips makes the thighs and calves balloon with pinched knees; the cut neck flares; MPFB shape targets
pushed past 1.0 deform badly (box delts, lat wings). Conclusion: our procedural tools do not reach the top-stage look;
it needs a properly sculpted base (a sculpted or generated stylised body, then fitted to our rig).

**Roblox avatar generator test 01 (2026-12-03, user: "Yes, try Roblox's") [EXPERIMENTAL, shown to the user]:** Studio's
generate_avatar ("modesty" body, static head), prompt: a hugely muscular stylised strongman, crisp creases, shorts,
bald. Result (uploaded by the tool as a private asset on the user's account; the models were deleted from the place
afterwards, place not saved): a rigged R15 avatar 6.0 studs tall, HipHeight 3.11 (ours 2.0), upper torso 4.76 wide.
The MESH itself is sculpted (pec slabs, deep 8-pack, round delts, thick arms, stocky calves: seen on a plain-skin copy);
the fine arm creases are painted in its texture. Against the user's screenshots: right kind of muscle, but nearer the
upper-mid stage than the top (traps not up the head); a black tank and shorts are painted on even in "modesty"; the
head is a realistic human head (ours uses the player's head); arms rest in an A-pose and the legs are longer than our
skeleton's, so using it needs fitting (re-pose to arms-down, legs to our 2.0 hips). Pictures:
`art/previews/GeneratedAvatar01/`.


**Generated ladder test 01 (2026-12-03, user: "Make the ladder"; they rated generator test 01 as "low high stage") [EXPERIMENTAL, shown to the user]:**
Four new generate_avatar bodies (modesty, static head; private assets on the user's account; ids, sizes and textures in
`art/previews/GeneratedLadder01/ladder01_assets.json`): Novice, Strong, High, Top, plus Roblox's default block body as
Beginner. Results: all generated bodies are 6.0 studs tall, HipHeight ~2.8 (ours 2.0). Widths: novice 4.72, strong 5.01,
high 5.27, top 5.26 (the generator does not go wider; the top gets its size from traps up the neck, stacked delts and
bigger arms, legs barely change). Top = closest to the user's screenshots so far. Weak points: the novice is almost
featureless; the strong one got a blocky head and painted knee lines; every body is a separate random sculpt (no shared
mesh, so growth cannot blend smoothly between them and gear would need fitting to each); the black tank is painted on
every one; skin colour is baked into the textures (bare copies with the textures removed keep the sculpt). The default
block beginner is 5.2 studs tall and a very different shape, so beginner -> novice is a big jump.
Width slider test: the bare High and Top scaled in width and depth only (0.78, 0.89, 1.00, 1.12) read as light -> heavy
weight classes with the same muscle; a plain stretch gives no belly for the heaviest classes. Pictures:
`art/previews/GeneratedLadder01/`. Test models deleted from the place afterwards (place not saved).

**One growing body, test 01 (2026-12-03, user: "do what you recommend with one growing body"; also: no block beginner,
everyone starts skinny; same progression for fat bodies; textures off; go bigger than the generator) [EXPERIMENTAL]:**
Meshes pulled out of Studio with AssetService:CreateEditableMeshAsync and posted to a local receiver (user added
127.0.0.1:34990 to the Assistant HTTP allow list). `art/scripts/gen_ladder_assemble.py` snaps the 15 parts of each body
together by their identical cut loops (checked against Studio's recorded positions: error 0.0001 studs).
`art/scripts/build_generated_body_01.py`: every body re-posed to the Top's pose (soft joint weights), ONE shared mesh
made from the Top (voxel remesh + decimate) and laid onto all six (per-part fit + nearest-surface steps; mean gap
0.001 studs), then shape keys: Novice -> High -> Top -> TopPlus (0.6 past Top along High->Top, smoothed), fat deltas at
the skinny end (FatUntrained - Novice) and strong end (FatStrong - Top); Body(muscle, fat) = Lean(muscle) +
fat x FatDelta(muscle); width slider = x/z scale. Strong dropped (block head, boxy torso); half-way Novice->High
replaces it. Clean-ups: shorts zone smoothed (generator's hem steps and crotch lump), tank edges softened on the plain
bodies, skull/face locked to the Novice head (the player's head replaces it in game). Fat Untrained re-posed from a
T-pose. Output `art/blender/GeneratedBody_01.blend` (40,000 tris, look prototype: check_models FAILS only on Roblox's
20,000 limit, nothing inside out), pictures `art/previews/GeneratedBody01/`. Known faults: ~1% folded triangles on
Novice/FatUntrained (small crumples), A-pose and legs still the generator's (HipHeight ~2.8 vs our 2.0), no rig yet.
Production path: ~5k-tri version + baked normal maps per stage for the creases, fitted to our skeleton and rigged.

**Six game slots from the growing body, test 02 (2026-12-03, user: "Yes, make it game-ready") [EXPERIMENTAL, not
exported or uploaded]:** `art/scripts/build_generated_bodies_02.py` makes the six live build names from the growing body
(Skinny (m0,f0), SkinnyFat (0.2,0.5), Fat (0.6,1.0), Fit (0.7,0), Muscular (2.0,0) = Top, BigBuff (2.8,0.35) = past the
top with a little fat), fitted to the live skeleton with each build's LIVE arm_x / pivot_x (so joints and animations
line up): torso stretched in height 1.35-1.55x between hips, waist and shoulders (our tall-torso skeleton vs the
generator's long legs), limbs moved per bone with soft joint weights, the generator's hands and head cut off (our open
hands, the player's head), one mirror-symmetric QuadriFlow base on Fit carried onto every build through the shared
mesh. Output `art/blender/GeneratedBodies_02.blend` in body_05's layout; hook `gen_body_builds_02.py`;
`build_cartoon_rig_05.py` ran unchanged -> `GeneratedBodies_02_Rigged.blend`. check_models: CHECK PASSED (heaviest part
UpperTorso 2,676). 8,572 triangles per body with hands (live 5,532: +55%, a performance cost). check_bodies_05 with
the live animations: SHOULDERS CRUMPLE in the squat bar hold (fold count Skinny 60, SkinnyFat 109, Fat 207, Fit 128,
Muscular 186, BigBuff 199; live bodies 0-35) and on Muscular/BigBuff arms up / overhead clap (146-208): the shared
shoulder weights were tuned for the old shoulders, a new weight pass is needed. Other faults: pointed bare feet, a
small cuff step where the forearm meets our hand. Still to do for the game: shoulder weights, feet, gear and clothes
refitted to all six builds, export + new config values (ClothesConfig.Bodies, HandShapeConfig.HandSize), upload (ask
first), Studio test. Pictures: `art/previews/GeneratedBodies02/`.
Fixes the same day (user: the right elbows "pointing out a little too much"; "Fix that, then start fixing the
shoulders"): (1) ELBOWS: the forearm (and shin) were each turned on their own when the arms were straightened, which
twisted them against the upper arm and swung the elbow tip outward; now forward kinematics (the forearm carried by the
upper arm's turn, then only straightened in its bend plane). (2) A web from wrist to hip on the slim builds came from
the wrist taper picking points by position: it now moves forearm points only. The quad base is now made on a copy of
Fit with the arms spread 0.6 (no fusing). (3) FEET: shrunk evenly they were half as wide (thin and pointed); now height
to our ankle, width and length to each live build's foot width. (4) SHOULDERS: rig_05's shoulder spread reaches 0.85
below the joint with 200 rounds for these bodies (env RIG05_SPREAD_DROP / RIG05_SPREAD_ROUNDS, set in the hook; live
bodies unchanged at 0.57 / 120): the armpit pinch with raised arms is softer on the slim builds. The crease count
(check_bodies_05) stays high (squat hold 170-216) because the thicker backs touch the upper arms and the mesh is
denser, but the official anim_qa PASSES on Setup_Squat, Celebrate_ArmsUpBounce, Entrance_Hype_OverheadClap,
Emote_DoubleBiceps, Entrance_Hype_ChestSlap for all six builds, level with or better than the live bodies (squat
setup arm_in_body BigBuff 0.10 vs live 0.25; overhead clap Fit 0.16 vs live 0.11).
Armpit pass, same day (user: "Yes, keep going" on the big builds' armpits). Fold counts (check_bodies_05, SquatBarHold /
ArmsUp / OverheadClap) before -> after: Fat 200/14/4 -> 28/4/22, Muscular 144/144/52 -> 14/18/0, Big and buff
228/159/192 -> 13/52/0, Skinny 46/70/44 -> 28/36/44, Skinny-fat and Fit 0-14 both times. Three changes, all set in
the hook `gen_body_builds_02.py` (live bodies unchanged): (1) the fold solve (skin_split_solve.py) reaches down to
elbow + 0.15 (env SOLVE_ARM_FLOOR, live 0.4), because these bodies' armpit crease sits lower; this alone did most of it
for Fat and Muscular. (2) Muscular and Big and buff re-solve the shoulder for their own shape only (env
RIG05_SOLO_BUILDS; new `solve_shoulders_only`); Fat was better on the shared answer (arms up 4 vs 24). (3) NO deltoid-cap
patch (env RIG05_CAP_BUILDS=none): it was made for the live Big and buff's shoulder rising into the head, and here it
caused most of Big and buff's folds (221-235 -> 0-52 without it). Diagnosis: Fat's folds were a true crease at the back
of the armpit; Big and buff's were the cap fighting the solve plus arm skin against the traps. anim_qa PASS on 25 of 26
clips (every arms-overhead celebration and entrance, the squat/bench/deadlift setups); upper_in_head 0.00 on every
build and clip without the cap. The one FAIL, Celebrate_SkyFingerArmsCrossed, Skinny arm_in_body 0.15 (limit 0.15),
is the same before this pass: the new Skinny's chest vs the crossed forearm (live Skinny 0.14). check_models CHECK
PASSED. Look (close-ups `Bodies05_Gen02d_Armpits_BeforeAfter.png`): Big and buff's crumpled slit and Muscular's deep slit
are now smooth; every build still shows a smooth V hollow behind the armpit with the arms up (the one-ball-joint
shoulder; softening it further needs a clavicle bone, see skin_split_solve.py). Also seen: a jagged neck-top edge
beside the stand-in head on Fat/Muscular (the head cut; check once real heads are on).

**Champion build (2026-12-04) [EXPERIMENTAL, test 1 shown, not approved]:** the World/Sheffield champion tier is made
by reshaping pieces, not by pushing the generator (pushing its muscle setting past BigBuff only swells chest and back
into blobs). `art/scripts/gen_body_champion_02.py`: limb pieces grown round their bones (upper arm +50%, forearm +70% at
the elbow and +32% at the wrist, thighs +30% with the inner side held back so the legs never cross, calves), then torso
muscles pushed out (traps up to the ears, shoulder caps, chest, lats sideways only: pushed along the surface they hung
off the back as two balloons). Runs before the joint steps, so the rigid-piece arms are rebuilt for the new size. In
game a smooth slider is not possible (Roblox cannot reshape a body mesh live): plan = a few finished levels per build
plus small piece resizing between them. Reference: user's Power Lifters photos (2026-12-04).

**Rigid-piece arms, joint inside (2026-12-04) [APPROVED: user "Yes, build it in"; NOT exported or uploaded]:**
The user wanted arms like the Power Lifters game: rigid pieces that just turn, nothing stretching, pinching or turning
inside out, even straight overhead. After many rejected tries the reference study settled it (user's screenshots,
2026-12-04): the joint sits INSIDE the arm like a skeleton; the arm is ONE solid piece that includes its shoulder muscle;
only a small knob shows from below when the arm lifts; the chest stays a closed, normal shape; arm and chest overlap.
- **Built:** `art/scripts/build_generated_bodies_02_joints.ps1` runs three steps from `GeneratedBodies_02.blend` and writes
  NEW files only: (1) `gen_body_thicken_02.py` -> `GeneratedBodies_02_Thick.blend` (slim builds' shoulders recentred on and
  deepened round the joint; joints from `art/blender/GeneratedBodies_02_joints.json`); (2) `build_cartoon_rig_05.py` with
  the `gen_body_builds_02.py` hook -> `GeneratedBodies_02_ThickRigged.blend`; (3) `gen_body_joints_02.py` ->
  `GeneratedBodies_02_Jointed.blend`; (4) `gen_body_straighten_02.py` straightens the resting arms in that file. The
  approved settings are the scripts' built-in defaults.
- **Straight elbows (step 4; user: "a noticeable elbow flare ... the shoulder area is going one direction and the elbow
  ... a whole nother direction"):** the rest pose bent the forearm back toward the hip by 11 deg (Skinny) to 29 deg
  (BigBuff); a smooth skin hid it, rigid pieces show it as a break. The upper arm now turns in round the shoulder and
  the forearm out round the elbow (bones and meshes together): 60% of the bend is gone, the elbow angle is now 5-12 deg
  and the hands stay by the thighs. Leaving 50% sank Fat's hand into the outfit in Entrance_Hype_ChestSlap; 30% swung
  the big builds' hands out.
- **Shoulder:** the upper arm is rigid, closed toward the chest by a shallow rounded inner side; a knob 0.55 x the arm's
  radius at the joint inside the arm's root; the chest's opening closed by a faired patch that carries on its own curve,
  dipped slightly under the arm (no hollow). **Elbow:** the forearm ends in a round knob on the joint, the upper arm's
  end tucked inside it. Sharp corners and folded triangles near the joints are rounded off.
- **Checked (the Jointed file):** check_models CHECK PASSED (162 meshes, 120,204 triangles for all six bodies with their
  hand swaps); anim_qa PASS on all six builds for Station_Squat, Station_Bench, Station_Deadlift,
  Celebrate_ArmsUpBounce, Emote_DoubleBiceps, Entrance_Hype_OverheadClap, and Setup_Squat with each build's own grip
  (hands on their own targets, the bar in the middle of the hand, elbows tucked under the bar). Pictures:
  `art/previews/GeneratedBodies02/ShoulderInsideJoint_Standing02.png`, `ShoulderInsideJoint_Moving02.png`.
- **Known, small:** with the arms up, a slight point on the outline where the arm's skin turns into its inner side, and
  a soft edge there.
- **Rejected on the way (do not bring back):** a big ball at the shoulder ("balloon floatie"); a smaller ball (a knob
  under a raised arm with a line round it); a ball the size of the shoulder muscle (a giant sphere in front of the
  chest); a separate shoulder pad turning half as far as the arm (doll-like at rest); a socket hollow in the chest (the
  shoulder "sinking into a black hole"); cutting the arm skin flat across and moving a strip to the chest (pockets).
- **Still to do for the game:** gear and clothes refitted to the new shoulders (the old gear sits wrong in the checks),
  export of the new pieces (each upper arm now carries its inner side and knob), config values, upload (ask first),
  Studio test.

### 14.x Muscle body hands: size changes tried and TURNED DOWN (2026-12-08) [the original hands stay]

- The muscle body keeps the approved cartoon hands as they are (the Fist as the hand, the swap shapes), at the sizes
  the game already gives them. Do not propose another hand size change.
- Tried on 2026-12-08 and turned down by the user: slimmer grip fingers (not possible: they are already as thin as the
  open hand's over the bar); the whole hand x1.28 ("i dont thicker hands"); a palm 0.09 hand units longer, built into
  the game data and re-fitted on all eight class bodies, then: "Nah what we had original was better ... just revert
  back to normal". Reverted the same day; the game data equals the last commit.
- Still true: the 0.20 bar is thicker than the ring of the grip hand's fingers on small bodies and runs through them.

## 14. The coaches on muscle bodies (2026-12-11) [OWNER BUILD APPROVED: user "B, with the belly"; the other three shown, no change asked]

The user (2026-12-11): "Change the coach bodies, Why are they all the same height? you can go against the player character
rules and give them their own unique body", then "Give the gym owner thicker arms", then on his thick arms over a small torso
"Fix the gym owners build", and picked version B. Each coach is the live muscle body (MuscleBody.templatesFor at a class and
levels) given HIS OWN lengths from the approved concept sheets (section 13): the legs scaled about the hips, the torso about the
hips, the arms about the shoulders, each with its own width; feet and hands keep their own proportion; then the whole coach
scaled. Built in Studio for the pictures `art/previews/Coaches_own_bodies_v3.png` and `Owner_torso_options.png` (B); NOT in
the game yet (needs a per-coach skeleton in the game and the coach clips solved on it).

Numbers (studs from the floor; widths against the class body; the class bodies' 2026-12-11 growth, (kg/59)^0.14, is taken
back out of the widths so the coaches keep these sizes):

| coach | class, levels (sq/dl/bn) | hips | neck | wrist | torso width / depth | legs | arms | hands | whole |
|---|---|---|---|---|---|---|---|---|---|
| Squatavious | 120, 1/1/1 | 1.30 | 3.20 | 1.75 | 1.08 / 1.05 | 1.12 | 1.00 | 1.00 | x1 |
| Benchamin | 105, 0.25/0.85/1 | 2.60 | 5.15 | 3.10 | 1.05 / 1.00 | 0.74 | 1.05 | 1.05 | x1 |
| Gym Owner (B) | 120, 0.22/0.28/0.32 | 2.45 | 5.80 | 3.30 | 1.32 / 1.24 | 1.14 | 1.36 | 1.12 | x1.13 |
| Sumo | 66, 0.6/0.9/0.4 | 4.30 | 6.25 | 3.70 | 0.92 / 0.90 | 0.82 | 0.85 | 0.85 | x1.07 |

Heights to the top of the head: Squatavious ~4.7 (6.3 with his spikes), Benchamin ~7.6 with the cap, Owner ~8.3, Sumo ~8.3
with his hair; the lifters 5.8 (59 kg) to 7.2 (trained 120 kg). The Owner's chest is 3.4 across, 3.0 deep; his belly stays
(low lift levels = fat).

**Squatavious stays as in the table (user 2026-12-11: "nevermind we can just keep the before").** Tried and turned down the same day: longer arms with a smaller hand tucked into the forearm, extra fat on full muscle, straight sides with no waist groove, slimmer legs (pictures `art/previews/Squatavious_build_options.png`, `_v2.png`, `_v3.png`). The options built for that remain in `CoachBodyConfig` (fat, handTuck, waistWidth, straightSides, legEase, beltClear), all unused; do not re-propose a Squatavious build change unless the user brings it up.

