# Last Eclipse Set (Ryo Tachi = Ichigo)

What was built and where. The study it comes from, with links: [[Ryo Tachi (Ichigo) Study]]. Order and the user's words: [[Anime Sets Work Order]].

**The user, 2026-12-24:** the robe, half mask and red-collar gear were rejected ("the coat just looks fat", "just dont look good"). "Lets have the anime accessory for ichigo be ichigos Final Getsuga Tensho ichigo (Mugetsu), His gear can be like a black aura wrapped thing like in the anime and how games portray it."

So: **Ryo himself stays the orange-haired swordsman in the black robe (the quest person); what he GIVES is his final form.** Players only ever see the name Ryo Tachi.

| Piece | What it is | Boost |
|---|---|---|
| Bound Shadow Singlet | slate bandages bound round the chest, black aura from the waist down, real tongues of it licking up | gear |
| Shadow Ring Belt | a black lever belt with aura standing up from its top edge | gear |
| Shadow-Bound Knee Sleeves, Wrist Wraps | the same bandages with black aura burning up them | gear |
| All four together | | +2 technique on every lift |
| Oath Badge (accessory) | wooden badge, red cord, three claw marks | +3% coins from gym jobs |
| Bound Face Wrap (accessory) | the bandage up to the nose | +1.5 technique on the squat |
| Last Eclipse (outfit) | long black streaming hair, a slim ragged aura from the waist | looks only |

**His four jobs** (`GymQuestConfig.Lines.Ryo`): 3 for 3 on squat in 5 meets; the same on bench; the same on deadlift; 9 for 9 in 3 meets (the user's amounts, 2026-12-24, GAME_DESIGN §49; 2nd attempt at least 100%, 3rd 105%); then 10 minutes in the sauna for the outfit, face wrap and badge. They pay the gear; the three moves are won at Hype Man's spin and open the quests.

**The moves** (all worked by code on the player's own body: `ActedMoves`, `EclipseMoves`, `EclipseWalk`, `EclipseFail`, `EclipseKit`)
- Celebration, The Last Eclipse, 9.4 s: one thin blue light, black tears up round them, it sinks and they stand there changed among black flames, a blade grows out of the hand, it goes up, one cut, the whole picture goes black, silence, and the black breaks off them in flakes.
- Walk-out, The Long Dark: the blade trails low behind, black flames stand up left and right as they pass. At the bar the blade goes up, turns over and into the floor BESIDE them (never between the legs), black runs out over the ground, four flames stand up, all of it lets go.
- Miss, The Dark Lets Go: the flames climb while they fight for it, shake, and shatter as the lift slips. They look at the empty hand and close it.

**Files:** gear `MuscleCords`, `GearSkinConfig` Ryo; models `art/scripts/build_ryo_props_01/02.py`, `build_eclipse_props_01.py`; sounds `make_eclipse_sound.py` (four tracks; every effect and the music made in ElevenLabs); shop pictures `render_set_icons_01.py -- ryo`, then `glow_ryo_icons_01.py` (black pieces cannot be seen on a dark tile without the glow); ids in `art/ui/ryo/ryo_uploads.json` and `art/ui/items/item_icons.json`.

**Learnt here, for the next sets**
- Columns made of winding, spreading strands look like bare trees. Black flame = broad tongues over each other, every tip up, a bright line on both edges.
- A sword goes into the floor beside the lifter, its broad side to the front.
- Only about eight meshes made by code fit on a screen: scenes use uploaded models.
