# Anime character method (from the user's video)

Source: https://youtu.be/DEuUyQ3rCmY, YorusDevs, "Opus 5.6 can make any anime character for Roblox", 9:44, 2026-12-23.
The user sent it on 2026-12-26: "thoroughly study this video and engrave this to memory".

**What was studied:** the whole video, one frame every 1.5 s (390 frames) with every spoken word, and the main pages of the
written guide behind it (github.com/yorusd1/yoruskills: `roblox-anime-character` with its clothes, hair, design, paint, face,
bodies and Roblox pages, parts of `roblox-anime-wardrobe` and `keyframe-coach`). The guide's scripts were NOT read, run or
installed. The two anime skills carry no reuse licence, so these are notes in our own words: ask the user (and check the
licence and the scripts) before installing them or copying code.

**Read this before:** any new character set, dress, armour, hair or face. It goes with the rules in memory (details are the
garment, each set its own shapes, picture first, never reshape bodies, 10 mm lever belt).

## The three ideas that carry it

1. **The drawing comes before the model, and it is drawn ON our body.** A picture of "an anime woman" comes back tall and
   slim and fits nothing. Give the image tool our own grey body from front, left, back and right in one picture and have it
   draw the outfit over that. Then modelling is measuring.
2. **Geometry decides, the image model only paints.** Every garment and every lock of hair is built by us.
3. **The first version is never good.** Lay the drawing over the model, find the BIGGEST difference, fix only that, repeat.
   Big shapes first, small details last. Their hair alone took 8 rounds. "This is the step people skip."

## The nine steps, and what we do with each

| Step | Their method | For us |
|---|---|---|
| 1 Body | 15 parts, joints untouched, muscles raised out of the skin, never lumps stuck on | We already have the muscle body. Nothing to change. |
| 2 References | Turn pictures into words: hair as a black silhouette, clothes, colours, mood. Only the words go to the image tool | Write the word page before the first picture. A known character's picture gives that character back. |
| 3 Own design | Choose "how close" in percent, and write two lists: what STAYS, what is OURS | Ask the user for a percentage. Table below. |
| 4 Clothes | Every piece its own model; slim; thick rolled edges; folds only where cloth gathers | Biggest lesson for the girls' sets. Details below. |
| 5 Hair | Lock by lock, each with a root, a swell and one point; laid over the drawing from four sides | For set hair and character NPCs (e.g. QueenHair). |
| 6 Paint | Lay all pieces flat, block in colours ourselves, image tool paints over that sheet | Better than plain colours for cloth. No light or shine in the paint. |
| 7 Face | Rough face in hard shapes, image tool repaints it, second one with eyes closed for blinking | Only for NPCs: players keep their own face. |
| 8 Match | Overlay, biggest difference, fix, again | Do it for every new model, 5 to 10 rounds, before showing the user. |
| 9 Move | Play kicks, crouches, reaches; look for limbs through cloth and holes | We check squat, bench, deadlift, walk and the set's own scenes. |

## How close to the picture (percent)

From about 15 the mood stays; 25 the kind of hero; 40 the colour family; 55 the kind of clothes; 65 the hair; 70 the way it is
drawn. **Always our own at any number:** face, patterns, symbols, name, trims, fastenings, accessories. 70 is their closest;
100 is a copy and Roblox can take it down. This fits our "real characters as the base, our own names" rule: ask the user for a
number instead of guessing. The stricter limits already agreed for one set (e.g. Brunhild's) still win.

## Clothes

- **Slim wins.** The usual fault is everything too thick, so the body turns into a barrel. Depth in three or four chosen
  places, close to the body everywhere else.
- **Edges are thick and rolled** (0.03 to 0.05 stud), never a knife edge: thin edges look like paper.
- **Folds only at the belt, knees and elbows**, two or three big ones that start wide and run out. No folds looks like plastic,
  folds everywhere looks dirty.
- **Has an edge = model it** (collar, cuff, belt, hem, pocket, lapel). **Has no edge = paint it** (seams, patterns, small folds).
  Anything standing off less than about 0.04 stud is not seen as depth in a game: paint it.
- **Flicker:** two layers of cloth need at least 0.007 stud between them. Halves that slide over each other at a joint must not
  lie in the same plane.
- **Skirts and coats are split at the hip:** the back and sides ride on the hips, the front half on each thigh, the split under
  a fold. Things that hang (bags, sashes) hang from the hips, never the leg.
- **Plates belong to the body part under them** and move with it. Dark suit first, plates on top: the gaps between them are what
  make it read as armour.
- **Close every end you can look into**, and give insides the cloth's own colour, not black.
- A calm outfit lets one thing be the star (plain coat, big hair).
- Test each garment in a kick, crouch and reach as soon as it is made, not at the end: look at knees, heels, hips, from below
  and from behind.

## Hair

- Three ways it fails: the **helmet** (fine from the front, a smooth cap from the side), the **wig** (one straight line at the
  forehead or neck), the **hedgehog** (fifty equal spikes).
- Start from the black silhouette, front and side. Build the 6 to 14 big locks first and compare outlines before any small one.
- A lock: root 0.03 to 0.08 inside the scalp, widest a third of the way, one clean point, one bend.
- A darker full core lies under the locks so gaps show shade, never skin.
- Three sizes, uneven; neighbours overlap by a third; never mirrored exactly; tips of different length at forehead, temples, nape.
- Few big locks beat many thin ones (their first try was too thin). Big chunky hair reads from far away.
- White hair about 90 % white with cool grey-blue shade; black hair a very dark blue or brown.
- Look from 8 sides, from above and from below, in plain grey.

## Paint and face

- Block every piece in its own flat colour, darker where something lies on top, lighter on edges. The painter keeps shapes and
  adds the hand. **No light, shine or shadow painted in:** the game lights it, and painted light stands still when he turns.
- Hard shapes in, hard shapes out; a soft guide gives a soft, blurry face.
- Name each piece in the request, say what stays "to the pixel", end with a leave-out list. Mend three spots by hand rather
  than paying for a fifth try.
- Matte look: Fabric material with no reflectance, or a SurfaceAppearance with full roughness. Judge it in our gym's light.
- Big bright pure red can be read as blood by moderation; wine or brick is safer.
- Blink: the same face with only the eyes closed, shown about a tenth of a second every three to six seconds.

## Moves (keyframe-coach)

- Plan key poses with frame numbers first, block them, then the in-betweens, then smooth.
- Head, free arm, hair and cloth follow 1 to 3 frames late and settle after the stop. Left and right never on identical frames.
- Snappy anime = fast moves into long holds. Feet planted don't slide. Hands and arms never go into the chest.

## Sizes they aim at

A whole character, hair and clothes included: 5,000 triangles blocky, 10,000 muscular. About a third of a muscular one is hair.
Build light from the start; shrinking at the end turns hair and straps into chips. Our own limits in CLAUDE.md still apply.

## Where it differs from us

- Their characters are whole NPCs or skins. Ours are GEAR worn on the player's own body and face through all weight classes,
  so each piece must also fit every build; their fixed distances are for one body only.
- Their clothes are cut hard at the joints. Ours follow our own fitting system: keep that.
- Everything here is their experience, not tested by us yet. First real test: the second girl's outfit.
