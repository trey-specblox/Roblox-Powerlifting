---
tags: [reference, progression, bodies, animations]
date: 2026-12-03
---
# Power Lifters (Roblox) study: progression, bodies, animations

Studied for the user (2026-12-03: "study the animations, and study mainly the progression aspect of the game").
References are for ideas only: our bodies, systems and art stay our own. Related: CHARACTER_ART_DIRECTION.md §14,
memory `classic-muscle-body-direction`.

## Coverage (exact)
| Source | Length | What was looked at |
|---|---|---|
| "Power Lifters GUIDE!" (CHALLS), youtube U3yIDuRluZw | 8:04 | ~16 moments (earlier pass) |
| "Playing Power Lifters on Roblox" (Diablox), youtube 0BXj3Yk-y1A | 5:46 | 31 frames, every ~12 s, plus zooms on the stats screen; mostly one Undead-rank player on the ab crunch machine |
| "I Bought ALL GAMEPASSES To Became The Strongest..." (GravyKoalaMan), youtube WUzcX3ELZ8Y | 14:48 | 48 frames, every 18-24 s, the chapter list, zooms on the stats screen; a fresh account from Untrained to Champion |
| User's 5 screenshots (2026-12-03) | - | top-stage bodies; a beginner and a novice side by side |
Not every second was watched. Sound was off (auto captions were read where shown).

## Key finding: the game is R15, not R6
Elbows bend on the chest press, seated curl and shoulder press; knees bend in the squat. Same rig family as ours.

## Progression (seen)
- **Eleven muscle stats:** Chest, Back, Shoulders, Biceps, Triceps, Forearms, Abs, Glutes, Quads, Hamstrings, Calves.
  **Total strength** = their sum (e.g. Champion at 10,676; Undead at 28,106 with every muscle ~2,200-3,065).
- **Each station trains 1-3 muscles**, shown as icons with % over the player (incline bench: triceps/chest/shoulders;
  squat: quads + 2; deadlift: 3; hip thrust: glutes; pull-ups: biceps/back; wrist curls: forearms; treadmill: stamina).
  The coach NPC ("Garry Wheels", top-centre dialogue) says which muscle to train "for a balanced physique".
- **Rank title** floats over the head in huge stylised 3D letters, the gene name under it. Seen in order on the fresh
  account: Untrained -> Novice (~1.5 min in) -> Amateur (~3.5 min) -> Advanced (~11 min) -> Champion (~13 min,
  10.7k). Also seen on other players: Elite, Master, Undead (28k), Titan (screenshots). Their exact order above
  Champion was not seen.
- **Weight picker** per station (2.5 kg ... 13,750 kg), "NEW PR REACHED!" banner per exercise, strength and cash per
  rep ("+133 Strength", "You earned $218").
- **Stamina** bar: each rep costs stamina; the AFK treadmill raises max stamina; supplements (energy drink, protein
  bar, creatine, max energy) refill it or boost gains for a timer.
- **Bars cap the weight:** Standard holds 2,400 kg, Golden 4,820, Titanium, Molten Obsidian 9,620, Anti-Matter (cash).
- **Equipment upgrades** (levels I, II...): wrist straps, elbow wraps, belt, slingshot: % boosts.
- **Genes** (a gacha roll with pity: Legendary 75, Mythic 150; extra slots for cash/Robux): Baseline 24.75%,
  Metabolic Boost / Endurance 19.25%, Fast-Twitch / Elasticity 10%, Ironbone / Hypoxia / Pack Instinct 4%, Oxygen
  Surge / Rapid Recovery / Silverback 1.25%, Myostatin Deficiency / Cellular Overdrive 0.4%, Titan Genome / Aeon Heart
  0.1%. Effects: strength gain %, stamina; and BODY effects ("+4% Muscle Size", "+8% Leg Size").
- Monetisation: Auto Lift, Super Protein (2x), bundles; daily login and playtime rewards, codes, group reward,
  quests ("Do 10 Biceps reps +$400 +20 Candy"), an event currency (Halloween candy), leaderboard.

## Bodies over the progression (seen)
- **Untrained:** the default R15 avatar body in skin colour (the user's "complete beginner": plain blocky white body).
- **Novice / Amateur:** almost default; faint pec shading, slightly thicker arms.
- **Advanced / Champion (~10k):** clearly muscular torso but still normal-sized at a distance.
- **Undead (~28k):** big pec slabs, an 8-pack, thick arms (the camilovel99 screenshot is this kind of body).
- **Top (Titan etc., screenshots):** enormous: traps the head sinks into, stacked delts, slab pecs, 8-pack and
  serratus, arms far out with huge forearms, teardrop quads, diamond calves; many sharp-creased muscle masses.
- Growth is slow and gradual; real size only at very high totals. Per-muscle stats plus gene "size %" suggest each
  muscle group's size follows its own stat (not confirmed).

## Animations (seen)
Short looping reps (~1 per second), one per station: seated curl, preacher curl, chest press, wrist curls on a
bench, hip thrust, incline bench, crunches on mats, ab crunch machine (arms overhead, crunch forward), squat with the
bar on the back, deadlift, seated shoulder press, pull-ups, calf raise, treadmill run. Simple and repetitive, no setup,
no technique, no meet rituals. Our lift animations are already far more detailed.

## What this means for us (Claude's reading)
- The look the user wants needs **sculpted anatomy with crisp creases**, from a near-default body up to an enormous
  top stage, growing gradually.
- Our two-axis rule (muscle from PP, size from bodyweight) can drive the same visual ladder; per-muscle stats are a
  bigger gameplay change (needs the user's decision, GAME_DESIGN.md).
- A paid gene gacha is a paid random item: Roblox requires odds shown, and we keep coins/Robux away from gambling-like
  systems (memory w-chews-restaurant). Not proposed.

## Muscle construction study (2026-12-05, user's 6 game screenshots + 4 anatomy charts, looked at closely)
User: "look at the anatomy, see how many pieces a body has to give the appearance of muscles, and look at the game
photos to see how the game uses real muscles to add points to the character". My two earlier tries (blobs grown on
one skin) ignored this; this section is what the references actually show.

### What the game's top bodies are made of
- **Every muscle is its own mass.** On the white, pink and brown top bodies nothing is one smooth skin: the body is
  covered in separate rounded masses, one per real muscle from the charts, sitting ON each other like stacked stones.
  Each mass is slightly faceted (low-poly, flat-shaded lumps), and a dark crease shows wherever one mass overlaps
  the next. There is no bare skin between muscles on a big body.
- **Overlap order (what sits on top):** deltoid over the pec's corner and over the top of the upper arm; pec over the
  ribs and serratus; upper traps over the top of the shoulders and up the neck; lats tucked UNDER the arms and over
  the lower ribs; triceps under the rear deltoid; quads over the top of the knee; calf heads bulging out behind the shin.
- **Front (pink, white flexing):** two big pec slabs from the breastbone out to the shoulder, the bottom edge a
  hard horizontal crease; deltoid in three heads (front, side, rear), each a separate lump; biceps a big oval,
  brachialis a smaller lump beside it; forearm = 2-3 thick blocks (brachioradialis on top, flexors underneath) that
  stay thick almost to the hand; the FIST is a big block nearly as wide as the forearm, so there is no thin wrist.
  Abs: 3-4 rows of separate square blocks, serratus as finger-like lumps on the ribs, obliques at the sides.
- **Back (two lifters on the treadmills):** upper traps a hump from neck to shoulder, middle traps a diamond down
  the spine; on each shoulder blade separate lumps for infraspinatus, teres major and teres minor; rear-delt lump;
  lats two wide wings from the armpit down to the waist; two lower-back columns (erectors) beside the spine;
  triceps three distinct heads down the back of the arm.
- **Legs (charts; the game's legs mostly under shorts):** quads as separate masses (vastus lateralis the outer sweep,
  rectus femoris down the front, vastus medialis the teardrop above the inner knee), sartorius a strap across the
  thigh, adductors inside; hamstrings 2-3 long masses (biceps femoris outside, semitendinosus/semimembranosus inside);
  glutes (maximus big, medius above); calves = gastrocnemius two heads (the diamond) on top of the soleus.
- **Beginners** are the plain default body: no muscle shapes at all. Size and detail come in gradually.

### The piece list (from the charts), each a separate piece with its own size
Neck/torso front: sternocleidomastoid, upper trapezius, pectoralis major (upper and lower), serratus anterior,
rectus abdominis (8 blocks), external oblique. Back: trapezius (upper, middle, lower), infraspinatus, teres major,
teres minor, rhomboids, latissimus dorsi, erector spinae, gluteus medius, gluteus maximus. Shoulder: deltoid front,
side, rear. Arm: biceps (long and short head), brachialis, triceps (long, lateral, medial head), forearm
brachioradialis, extensors, flexors. Leg: vastus lateralis, rectus femoris, vastus medialis, sartorius, adductors,
biceps femoris, semitendinosus/semimembranosus, gastrocnemius medial and lateral head, soleus, tibialis anterior.
About 45 pieces a side-and-middle.

### What this means for building ours (proposal, not approved)
- Build a plain skinny base body (our approved Skinny on the new skeleton, straight arms), then EVERY muscle above
  as its own piece shaped from the chart outline, laid on in the overlap order above. The creases then come from the
  overlaps by themselves, like the game, instead of being carved into one skin.
- Each piece has its own size (0 = flat on the base body, max = the top builds in the photos), driven by the lifts:
  deadlift = traps, rhomboids, infraspinatus, teres, lats, erectors, rear delts; bench = pecs, front delts, triceps,
  serratus, abs; squat = quads, sartorius, adductors, hamstrings, glutes, calves; arms (biceps, brachialis,
  forearms, side delts) with the torso. A slider, not fixed builds.
- In Roblox each piece can be its own small mesh fixed to its body part and resized while the game runs: smooth
  growth with no mesh editing, so the "Allow Mesh / Image APIs" switch would not be needed for this. Cost to check:
  about 45 small meshes per lifter (a few hundred triangles each).
