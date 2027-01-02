## MECHANIC ASSIGNMENT — CURRENT SOURCE OF TRUTH

Each lift has its own first phase. All three converge on the same reusable timing
skill check as their second phase.

| Lift | Phase 1 | Phase 2 | Phase 1 stat | Phase 2 stat |
|---|---|---|---|---|
| Squat | Fisch-style Control (`References/FischeGame.md`) | Depth timing check (`References/DBD.md`) | Squat Control | Depth Awareness |
| Bench | Test Your Might power (`References/testyourmight.md`) | Press timing check (`References/DBD.md`) | Start Control | Press Power |
| Deadlift | Fluid Typing pull (`References/TypingGame.md`) | Lockout timing check (`References/DBD.md`) | **none** -- see section 34.6 | Lockout |

The Fisch-style control mechanic is **Squat-only**. The Test Your Might mechanic is
**Bench-only**. The timing check is shared by all three, which is why it was built
once and is driven entirely from per-phase configuration.

> **This table is a correction.** `testyourmight.md` and `FischeGame.md` were
> originally swapped: Test Your Might was assigned to Squat Control and the
> Fisch-style mechanic to the Bench. Sections 7 and 9 below, and both reference
> files, have been corrected to match this table. Where anything in this document
> still disagrees, this table wins.

> **One exception, and it is the only one: `Pull Strength` is removed as a
> trainable stat -- see sections 34.6 and 34.9.** The Deadlift's Phase 1 has **no**
> technique stat and no replacement is created for it. Where this table and section
> 34 disagree about `Pull Strength`, **section 34 wins**.
>
> **Phase 1 itself is unaffected and is still required.** The competition Deadlift
> remains a **two-phase** lift: the typing pull still gates the attempt and failing
> it is still a NO LIFT. Only its *stat* is removed, and its difficulty is rebased
> on attempt intensity and player execution alone (section 34.9).
>
> The field is still live in code. Removing it is checkpoint 9 in section 34.14 and
> must happen in the same change as the Deadlift typing retune (section 34.9).

Failing either phase of a lift is a NO LIFT and the second phase does not run.

---

1. Game Vision

RPF is a progression-focused Roblox powerlifting RPG/simulator built around the real concepts of Squat, Bench Press, Deadlift, weight classes, training, meets, equipment, records and competition.
The goal isn't simply:
click → gain strength → rebirth.
The player should actually have to perform their lifts.
A player's performance comes from three things:
CHARACTER PROGRESSION
        +
PLAYER SKILL
        +
POWERLIFTING STRATEGY
        ↓
PERFORMANCE
A highly developed character should make lifting easier, but a skilled player should still perform better than an unskilled player with identical stats.
The long-term fantasy is:
NEW LIFTER
    ↓
TRAIN
    ↓
LOCAL MEETS
    ↓
IMPROVE TOTAL
    ↓
EQUIPMENT / MONEY / COSMETICS
    ↓
NATIONALS
    ↓
WORLDS
    ↓
RECORD CHASING
    ↓
ELITE / ENDGAME LIFTER

2. Core Gameplay Loop TRAIN
  ↓
Increase lift-specific stats
  ↓
TEST COMP MAXES
  ↓
Establish forecasted S/B/D
  ↓
ENTER MEET
  ↓
Choose attempts
  ↓
Perform lifting minigames
  ↓
Build total / Sheffield-style performance
  ↓
Earn rewards
  ↓
Buy equipment / food / cosmetics
  ↓
Improve character
  ↓
Enter harder competitions
The important design principle is that training and competition aren't the same activity.
Training develops the character.
Competition tests the character and the player controlling them.
3. The Three Competition Numbers

> **See section 29 for the finalized progression specification.** Player-facing
> terminology is now **Competition Number**, not "Forecasted". The `Forecasted`
> naming below and in code is retained only until the implementation rename.
>
> **See section 33 for Competition Scale.** A second per-lift quantity now sits
> beside Competition Number: Scale is the heaviest weight the lifter has actually
> **proven** in competition, while CN is what training has built. The physical
> difficulty formula below is **unchanged** — it still divides by Competition
> Number. Scale adds a separate, capped challenge modifier on top of it, and
> **meets no longer increase CN at all**.

Every player should have three major performance values:
Forecasted Squat
Forecasted Bench
Forecasted Deadlift
Squat:    210 kg
Bench:    140 kg
Deadlift: 250 kg

Forecasted Total:
600 kg
These represent approximately what the character is capable of under competition conditions.
Training changes these numbers.
The player then chooses actual attempts during competition.
Base physical intensity
Physical Intensity =
Attempt Weight / Forecasted Max
Forecasted Squat = 200 kg
Attempt = 180 kg

180 / 200 = 0.90
That's a 90% attempt. 

But: 
Attempt = 210 kg

210 / 200 = 1.05
Now they're attempting 105% of their expected capability.
That should dramatically increase difficulty.
Execution Difficulty
Each lift then evaluates the relevant technical stats.
Squat: 
Control
Depth Awareness

Bench:
Start Control
Press Power
Deadlift:
**[REMOVED -- see section 34.6]** Pull Strength
Lockout
Modifier layer
Then modifiers influence the result:
Height / Leverages
Equipment
Coach
Origin trait
Clan

Therefore conceptually: 
Attempt Intensity
       ↓
Base Difficulty
       +
Execution Difficulty
       ↓
Modifiers
       ↓
FINAL MINIGAME DIFFICULTY
       ↓
0–100
Your scale works well as the universal language of the game:
Difficulty
Classification
0–10
Extremely Easy
10–20
Beginner
20–35
Easy
35–50
Moderate
50–65
Hard
65–80
Very Hard
80–90
Expert
90–97
Extremely Difficult
97–100
Near Maximum

Then every minigame translates this number differently.
For example:
Difficulty 20
→ slow target
→ large zones
→ generous timing

Difficulty 95
→ extremely fast target
→ tiny zones
→ small reaction window
should become a centralized progression curve.
That allows enormous stat numbers without players immediately becoming perfect.
Claude should eventually build something like: 
Stat
 ↓
Progression Curve
 ↓
Effective Stat
 ↓
Minigame Modifier
rather than scattering those numbers across scripts. 
7. Squat
Competition Squat
Purpose:
Establish/improve the player's forecasted squat.
## Squat

### Control Phase
The player completes the Squat Control minigame: a Fisch-style control mechanic.

Reference: `References/FischeGame.md`

Relevant Stat: Squat Control

> **Corrected.** This section previously pointed at `References/testyourmight.md`.
> The two mechanic references had been swapped. The Squat's first phase is the
> Fisch-style control mechanic; Test Your Might belongs to the Bench. See the
> mechanic assignment table at the top of this document.

See `References/FischeGame.md` for the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior.


### Depth Phase
The player completes a timing Skill Check to achieve legal depth.

Reference: `References/DBD.md`

Relevant Stat: Depth Awareness

Player attempts to keep an indicator inside a moving target.
Control influences:
target movement speed
target size
stability
reaction time
required successful actions
Your proposed baseline can begin around:
Difficulty 20 → 100 px/sec
Difficulty 50 → 180 px/sec
Difficulty 80 → 280 px/sec
Difficulty 95 → 400 px/sec
These should be configuration values, not permanently hardcoded assumptions.
Depth check
A Dead-by-Daylight- style circular skill check.(Check (skillcheck) for reference and direction) https://www.youtube.com/watch?v=G1zOTjYRXdE 
See references/DBD.mdfor the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior. 

Depth Awareness influences:
target-zone size
needle speed
reaction window
Failure can result in:
HIGH SQUAT / RED LIGHT
rather than simply making the character fall over.
That's important because it teaches actual powerlifting concepts.
8. Each variation of lifts players will be able to train those specific variations for the stat.
. Squat Training Variations
Competition Squat (Stat: Forecasted squat PR)
Primary purpose:
Forecasted Squat ↑
Pause Squat (Stat: Control)
Primary:
Control ↑
Secondary effect:
Makes the control challenge more manageable during future squats.
Tempo Squat (Stat: depth Awareness)
Primary:
Depth Awareness ↑
Training should make future depth skill checks more forgiving.
That gives each exercise a reason to exist.
9. Bench Press
Bench should feel mechanically different from squat.
Primary stats:
Bench Forecasted Pr
Start Control
Press Power
Start Control mechanic
## Bench Press

### Power Phase (Test Your Might)
The player builds explosive drive off the chest through rapid repeated input.

Reference: `References/testyourmight.md`

Relevant Stat: Start Control

> **Corrected.** This section previously described a Fisch-style "Bar Control Phase"
> and pointed at `References/FischeGame.md`. The two mechanic references had been
> swapped. The Bench's first phase is the Test Your Might rapid-input power
> mechanic; the Fisch-style control mechanic belongs to the Squat and is Squat-only.
> See the mechanic assignment table at the top of this document.
>
> The stat is unchanged: Start Control still drives the Bench's first phase.

A **circular** progress meter. The player's ring starts at the outer edge and
contracts inward as progress builds; decay pushes it back out. The inner success
circle is 100% complete, and **reaching it is the single authoritative completion
condition** — there is no separate "power" requirement to satisfy afterwards.

The mashing is interrupted two or three times by a **HOLD**. The instruction changes
from `MASH!` to `HOLD!` and the player must press and keep the input held:

- holding correctly **preserves** progress (decay pauses)
- not holding lets progress **slip outward**
- continuing to spam click **costs** progress

A hold has no deadline and no press budget. It ends when the input has been held
continuously for the required duration, so a legitimate continuous hold can never
fail. Holds are triggered by **progress**, not by the clock, so every player meets
every hold on the way in however fast they mash, and no hold can arrive after the
circle is already complete.

Once the inner circle is reached the phase passes immediately, progress freezes, and
no further decay, hold or input is processed.

This phase tests explosive repeated input plus one deliberate mode switch; the Press
phase below provides the precision timing, so this one does not duplicate it. There
is no moving indicator and no strike zone.

> **Superseded.** An earlier prototype used a *vertical* meter with no hold, and a
> later one used fixed STOP windows that failed the phase outright. Both are gone.
> The hold replaced STOP because a punishment of lost progress is fairer than an
> instant loss, and the circle replaced the bar because the inner target reads as a
> finish line.

See `References/testyourmight.md` for the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior.


### Press Phase
The player completes a timing Skill Check.

See references/DBD.txt for the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior. 


Relevant Stat: Press Power


BAR
 ↓

Player maintains control of the bar.
Higher Start Control: 
larger safe area
slower instability
better recovery
slower danger movement
Press command
Then transition into a timing/skill check.
Press Power determines:
target-zone size
needle speed
reaction window
This also gives you room to represent commands:
START
PRESS
RACK
10. Bench Variations
Competition Bench (Bench Forecasted Pr)
Improves:
Forecasted Bench
Paused Bench (Press Power)
Improves:
Press Power
and/or competition pause execution.
Slingshot Bench (Bench Control)
Improves:
Start Control
and makes the balance portion more forgiving during training.
11. Deadlift
Deadlift should have its own identity.
Your unusual idea here could actually make it memorable.
Phase 1 — Fluid Typing pull

Relevant Stat: **none.** ~~Pull Strength~~ is removed -- see section 34.6.

A vertical bar rises from the floor toward lockout, driven by ONE authoritative
progress value. The bar reaching lockout IS the pass; there is no second
requirement behind a visually completed bar.

The player types a CONTINUOUS LINE of short original powerlifting cues, left to
right, the way they would type any words. Completed characters dim green, the
current one carries a highlight and cursor at normal size, and upcoming ones fade
ahead. The line scrolls to keep the cursor in place. Spaces are rendered but never
typed, so word boundaries advance on their own and the spacebar stays free for the
lockout. Each correct character raises the bar; the bar sags continuously, so
hesitation costs height.

    correct character -> bar rises
    wrong character   -> no advance, bar drops, ~0.12s slip stall,
                         and the expected character does NOT change
    no input          -> continuous sag

    bar reaches lockout -> PASS, terminal
    budget expires      -> NO LIFT

Difficulty scales through the AMOUNT of typing rather than its speed: 9 characters
at 80% against 24 at 110%, with sag and mistake cost roughly doubling. The
required rate only moves from 19 to 36 WPM, under what a modest typist manages.
This is deliberately not a typing-speed test.

**[OBSOLETE -- SUPERSEDED BY SECTIONS 34.6 AND 34.9]** Pull Strength increases
progress per character, reduces sag and reduces the mistake penalty, so a trained
lifter needs FEWER keystrokes rather than faster ones. It never reduces the
threshold, the window or the cue content, so the pull can never become automatic.

> **`PullStrength` is removed and no replacement typing progression stat is
> created** (sections 34.6, 34.9). The paragraph above is retained only as the
> record of what the three typing curves were originally shaped by.
>
> **Deadlift typing is now an active skill mechanic whose reward is strictly
> cosmetic currency** (section 34.9). Cosmetic currency can never raise
> Competition Number, technique stats or any lifting modifier.
>
> **The mechanic itself is unchanged, and it is still Phase 1 of a competition
> Deadlift** -- the rising bar, the continuous cue line, the sag, the mistake stall
> and the lockout threshold all stand, and **failing the pull is still a NO LIFT**.
> The competition Deadlift remains a **two-phase** lift (section 34.9): typing
> pull, then the Lockout skill check, which still uses the `Lockout` technique
> stat.
>
> Only what **scales** this phase changes: it must be **rebased on attempt
> difficulty / intensity and the player's own execution alone**, with no trainable
> stat and no replacement for one. That rebase is **[PROVISIONAL]** -- no curve
> exists yet -- and it is checkpoint 9 in section 34.14, which must ship in the
> same change as the schema migration that drops the field.

> **Superseded presentations.** This section first described typing "recognizable
> original/parody gym phrases or game-created motivational lines", then a giant
> single character reacted to one key at a time. Both are gone. The phrase version
> tested reading rather than typing; the giant character capped a fluent player at
> the speed they could read one letter. The giant-token idea is kept for a future
> controller vocabulary, where a prompt genuinely is one button at a time.
>
> PC input is captured as text entry rather than key presses, because Roblox's
> built-in controls claim some letters and a keybind competing for them loses.
> See References/TypingGame.md.
See references/TypingGame.md for the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior. 



Difficulty influences:
characters required (9 at 80%, 24 at 110%)
available time
bar sag rate
mistake penalty

It does NOT influence required typing speed beyond the 19-36 WPM band.

Phase 2 — Lockout
At the top:
LOCKOUT SKILL CHECK
Lockout stat controls:
target-zone size
needle speed
reaction window
Failure means:
NO LIFT
See references/DBD.md for the visual/mechanical reference and implementation direction for this minigame. Read that file before designing or implementing this mechanic. If the reference is unclear or inaccessible, ask me rather than inventing the missing behavior. 

12. Training

> **Training is now the PRIMARY source of Competition Number.** Under section 33,
> meets no longer grant CN, so the "Primary progression" column below is no longer
> one progression channel among several — it is the main one. The matrix itself is
> unchanged and still correct: Competition Squat/Bench/Deadlift build the
> corresponding Competition Number, and the variations build technique stats.
>
> **The "how much" is now answered in section 34.** Training EV rates exist:
> `BaseRate = 1.00 EV per hour` under the per-lift diminishing-efficiency function
> `H(t)`, against a **4.00 EV account-wide daily cap** (section 34.4). They are
> **[PROVISIONAL]**, no longer [TBD].
>
> **Training is now the ONLY source of Competition Number** (section 34.2).
> Dailies, login rewards and purchases do not award it either. It is delivered by
> Auto-Train at an **eligible gym training station**, on **one manually selected
> lift** at a time (section 34.3).

Training should therefore have a clear matrix.
Exercise
Primary progression
Competition Squat
Forecasted Squat
Pause Squat
Control
Tempo Squat
Depth Awareness
Competition Bench
Forecasted Bench
Paused Bench
Press Power
Slingshot Bench
Start Control
Competition Deadlift
Forecasted Deadlift
Block Deadlifts
Setup practice
Lockout / execution
You gain cosmetic currency through training this.

> **Cosmetic currency is confirmed, and constrained -- see section 34.9.** It is
> **strictly cosmetic**: it can never increase Competition Number, technique stats
> or any lifting modifier, and **AFK training awards none of it**. Its rate and
> daily cap are **[TBD]**.



13. Bodyweight & Weight Classes

> **The gains rule below is SUPERSEDED by section 29.** Competition Number gains
> do NOT accelerate below a target bodyweight and do NOT slow as the player
> approaches it. Under R2, reward magnitude scales with the class Progression
> Reference, so every class progresses at the same PP rate. Muscle determines
> bodyweight and physical size only -- never lift strength.

Your current proposed classes:
59
66
74
83
93
105
120
120+
Bodyweight becomes strategically meaningful.
Higher bodyweight can provide:
Once the weight class threshold gets passed, Forecasted stats ( Forecasted Bench, Squat, Deadlift) Gains increase. Slowly decreases the closer they are to desired Bodyweight. 
Ex: at 53Kgs User’s Gains will be drastically increased to lessen the time needed to get to desired weight class. Lets say 59kg. Forecasted Lifts will increase slower and slower to prevent players from having a ridiculous Record
but moves the player into a stronger weight class.
Therefore gaining weight isn't automatically optimal.

14. World-Record Scaling

> **Refined by section 29.** "Record Percentage" has since split into TWO distinct
> quantities: **Progression Proximity** (CN / Progression Reference), which drives
> difficulty and progression, and **Actual Record Proximity** (CN / real world
> record), which drives prestige and record eligibility. The real record sits
> between PP 81.7% and PP 99.5%, so PP 100% is NOT the world record. Records do
> live in a configuration table, as suggested: `ReferenceRecordConfig.luau`.

This is one of your more interesting concepts.
The game's difficulty can consider:
Player performance
÷
reference performance for weight class
Call it something generic internally such as:
Record Percentage
If the game's reference record is 300 kg and someone attempts:
150 kg = 50%
270 kg = 90%
300 kg = 100%
315 kg = 105%
difficulty rises dramatically as the player approaches record-level performance.
I'd make the records a configuration table, because records and your balancing targets can change.

15. Meet Structure

> **"Progression" in the reward list below no longer includes Competition Number.**
> Under section 33, meets grant Competition Scale, technique, placement, prestige,
> currency and items — never CN. See section 33.3.

Local Meets
Entry-level competition.
Players learn:
attempt selection
commands
judging
totals
weight classes
Rewards:
Currency
Progression
Equipment chance
Titles
Cosmetics
After:
10 local victories
the player unlocks Nationals under your current design.
> **[CHANGED BY THE USER, 2026-10-31]:** ladder points from Local, Regional and
> State meets now qualify a player for Nationals, per monthly season (§35.8).
> **[CHANGED AGAIN, 2026-11-01]:** ladder points, kept per weight class, now
> qualify for the State Championship in its own arena (§36).
I would test whether wins or qualifying performance feels better later. Requiring wins can become frustrating if experienced players repeatedly dominate new players.

16. Nationals
Scheduled approximately:
Every hour
Current requirements:
Local progression requirement
Minimum 3 competitors
Potential rewards:
National Champion title
Higher equipment drop chance
Currency
Rare cosmetics
Worlds qualification
I'd reconsider permanently banning National champions from local meets. You could instead create divisions or prevent them from earning local progression rewards, because locking players out of content permanently can hurt replayability.
17. Worlds
Major server event.
Your idea:
5 National Champions present
→ special Worlds event
could be really cool because players would notice something unusual happening in the server.
Give it a major presentation:
Arena lights
↓
Announcements
↓
Walkouts
↓
Competitor introductions
↓
Attempt selection
↓
Squat
↓
Bench
↓
Deadlift
↓
Final standings
Rewards could include:
exclusive singlets
titles
rare equipment
cosmetic bars/plates
aura cosmetics
reduced future entry fees
18. Meet Presentation / Aura
This deserves its own progression category.
Players customize:
Walkout song
Deadlift bar
Plates
Aura
Singlet
Title
Entrance animation
These are excellent monetization/cosmetic opportunities because they don't inherently require selling competitive power.
19. Equipment
Functional equipment:
Knee sleeves
Belt
Wrist wraps
Rare/mythic equipment:
Knee wraps
Squat suit
Bench shirt
Novelty singlets
But Claude should separate:
EQUIPMENT STATS
from:
EQUIPMENT APPEARANCE
That lets you rebalance equipment without rebuilding models.
20. Character Height / Leverages
Neutral zone:
5'5" – 5'9"
No major leverage modifier.
Short builds
Advantages:
Squat leverage ↑
Bench leverage ↑
Early muscle gain ↑
Tradeoffs:
Earlier diminishing returns
Deadlift lockout difficulty ↑
Tall builds
Early disadvantages:
Squat leverage ↓
Bench leverage ↓
Early muscle gain ↓
Later advantages:
Higher long-term size potential
Deadlift lockout advantage
The important goal is:
height changes playstyle rather than creating one objectively superior height.
21. Origin Traits
Lifter Origin / Archetype
For example:
Japanese School
→ bench execution bonus

Nigerian School
→ deadlift execution bonus

French School
→ squat control bonus

American School
→ increased meet/career earnings

22. Coaches
Coaches specialize in disciplines.
For example:
Squat Coach
Bench Coach
Deadlift Coach
Effects might include:
+training efficiency
+specific stat progression
If you're using real lifters' names/likenesses commercially, I'd get permission rather than assuming you can build them into the game.
23. Economy
Your current base:
Local/meet rewards
Jobs
Cooking
Trading
Selling
Equipment
Cosmetics
is enough for an actual economy.
The important part is establishing currency sources and sinks.
Sources
Meet rewards
Retail job
Selling food
Trading
Quests
Sinks
Food
Ingredients
Meet entry fees
Equipment
Cosmetics
Cooking
Rerolls
Upgrades
Without enough sinks, inflation will eventually destroy the player economy.
24. Retail Center
This should be an actual social hub.
Players can:
Work
Cook
Sell
Buy
Trade
Socialize
That means your world isn't just:
GYM → GYM → GYM.
You now have a reason for players to gather.
25. Cooking
I like the idea of scalable meals, Your rough steak system:
1 steak    → +1%
2          → +2%
5          → +5%
10         → +10%
25         → +24%
50         → +45%
100        → +80%
250        → +150%
500        → +250%
The higher the count of steaks are put in, the longer it takes to cook but the steak becomes larger and larger. creates a funny macro/economic system, 
Players Can sit and AFK on this.
26. Trading
Trading should be server-authoritative from day one.
Never let clients decide:
what they own
what another player owns
whether an item transferred
currency transferred
trade completion
Server validates everything.
This matters because valuable rare equipment will make trading an exploit target.

27. World Layout
Now we're at the part related to your Claude question.
I would structure your first map approximately like:
                NATIONAL/WORLDS
                       │
                       │
LOCAL MEET ───── CENTRAL PLAZA ───── RETAIL CENTER
                       │
                       │
                 STARTER GYM
                       │
                 TRAINING AREA
Your Starter Gym contains:
Squat racks
Bench stations
Deadlift platforms
Warm-up area
Locker area
NPC coach area
Comp max testing

> **Starter Gym layout direction (approved 2026-10-18).** The Starter Gym is **one
> big open gym floor full of equipment**, not split into sections. The other
> Starter Gym rooms above (warm-up, locker, NPC coach, comp max testing) are
> **decoration only for now**, with no gameplay; some may become interactive
> rooms later. The **local meet venue** and the **trading area** stay
> **separate places**, outside the gym. Visual style: bright and clean, see
> `References/Visual Style/Visual Style.md`. Station visuals: §34.12, decision 15.
> **One station type:** every training station is a black ER-style combo rack
> with a bench (§34.12, decision 15). There are no separate squat, bench and
> deadlift areas. The exact number and positions of stations are not approved
> yet; they stay in `TrainingStationConfig.GymRacks`.

> **Starter Gym floor plan: Option B, "three rows" (approved 2026-10-19).**
> Chosen by the user from three drawn options (A: two wall rows of 15; B: three
> rows of 10; C: two back-to-back islands of 16).
> - **30 racks** (one per player on a full ~30-player server) in **three rows
>   of 10**, all facing the same way: the open front of every rack faces the
>   entrance and lobby.
> - ~~Racks 12 studs apart, rows with a 12-stud walkway, the decoration rooms
>   in a strip along one side wall, about 166 x 89 studs~~ — **superseded on
>   2026-10-21 by the Starter Gym building below** (the user found it too
>   small, too crowded and too basic). The three rows of 10 stay.
> - Racks are numbered from the entrance: row 1 (nearest) holds Training Racks
>   01-10, left to right as you walk in; row 2 holds 11-20; row 3 holds 21-30.

> **Starter Gym building, "version 2" (approved 2026-10-21).** Chosen by the
> user after seeing references (`References/Visual Style/Visual Style.md`,
> refs 11-15) and two drawn redesigns.
> - **Size:** about 250 x 145 studs (56 x 33 m), bigger than the first shell
>   (it grew 9 studs deeper with the wider balcony).
> - **Rack hall:** all 30 racks downstairs, in the middle, in a double-height
>   hall under a **pitched roof with skylights** (not a flat ceiling).
> - **One roof over the whole building** (user, 2026-10-21): the pitched roof
>   covers the entire building, room blocks included. There are **no flat
>   roof tops** anywhere on the outside. Racks
>   16 studs apart, rows 28 apart, wide side aisles and an open area in front
>   of row 1 for later equipment.
> - **Two floors of rooms on three sides** of the hall (left, right and
>   front), not all on one side: "plenty of rooms scattered across the gym",
>   like Academia 2.0. Every room has a **glass front** onto the hall (bright
>   rooms, and you can see the gym), **except the Lockers** (user,
>   2026-10-25, see "Private Lockers" below). **Revised by the user 2026-10-26**
>   (see "Closed rooms and the spa wing" below): only the Cafe, the Supplement
>   Bar and the Shop keep glass fronts; every other room gets a solid wall onto
>   the hall and a real door. About 21 rooms. They are **decoration
>   only for now**; the user plans to put **plenty of NPCs** in them later
>   (no NPC design yet). Room names are placeholders until then.
> - **Upstairs:** reached by **two open staircases in the rack hall's two
>   front corners**, right where you walk in from the lobby, going up to the
>   balcony (user, 2026-10-21; this replaces the drawing's stairs rooms, which
>   did not connect to the hall, so the two front-corner rooms stay rooms).
>   The staircases are **glass** (user, 2026-10-21), and they must leave
>   **every room behind or beside them reachable**: no stair may block a
>   room's door or the way to it. Walking up them must feel **smooth** (user,
>   2026-10-21; built as an invisible ramp under the glass steps). A
>   U-shaped **balcony walkway** with a glass railing runs around three sides
>   of the hall and leads to every upstairs room. It must be **wide enough
>   for 2-3 Roblox characters side by side, including bulkier future
>   players** (user, 2026-10-21; 12 studs wide).
> - **Entrance** (in the front block): **glass doors**, a lobby with the
>   **spawn**, a **reception desk** and a **gym-name wall**, and a glass wall
>   with a wide opening into the rack hall.
> - **Gym name: "ELITE PREP GYM"** (user, 2026-10-21). It is shown on the
>   **name wall behind the reception desk** (the lobby's left wall as you
>   walk in) and **on the front of the building outside, above the
>   entrance**.
> - **Reception style** (user, 2026-10-21, from the Academia 2.0 reception
>   photo): a bigger lobby and a better-built desk with a computer and other
>   reception things, entrance gates, lights and glowing sign effects.
>   Decoration only: the gates never block anyone and nothing here has
>   gameplay yet (the receptionist can become an NPC later).
> - **Automatic entrance doors** (user, 2026-10-23): the entrance gets
>   automatic sliding glass doors "like the ones you see in stores": two
>   glass panels that slide apart when anyone comes near (inside or outside)
>   and close again a moment after everyone has gone. The lobby's wide
>   opening into the rack hall gets them too (user, 2026-10-23). Decoration
>   only, no gameplay.
> - **Desk logo** (user, 2026-10-21): the user's own **"SBD Central"** logo
>   on the front of the white reception desk, as uploaded images owned by
>   the game's group: the wide version (a barbell over "SBD CENTRAL" on one
>   line), as big as the desk front allows. The desk front is not bare: white
>   marble, chrome trim, a black band with red lines behind the letters, and
>   red and black speed slashes at both ends.
> - **Name wall art** (user, 2026-10-21): the "ELITE PREP GYM" sign behind
>   the desk gets background artwork of a **muscular back** behind the
>   letters (made by the user, uploaded by the game's group).
> - **What is in the rooms** (user-approved 2026-10-23, from Claude's
>   proposal; still decoration only, NPCs later; **revised 2026-10-25, see
>   "Room purposes" below**, which wins where the two differ). Built from
>   simple Roblox parts in code, in three Studio-tested steps:
>   - **6a, ground floor:** Lockers (lockers, benches, mirror), Showers
>     (the left corner room behind Lockers: tiled shower stalls), Cafe
>     (counter with a drinks fridge and shakers, small tables and stools),
>     Kitchen (the right corner room behind Cafe: counters, fridge, oven),
>     Office (desk with computer, chair, shelves), Recovery (ice baths, foam
>     rollers, mats), Massage (two massage tables, towel shelf), Physio
>     (treatment table, band rack), Storage (shelves with boxes, spare plates
>     and bars), Sauna (wooden benches, heater), Coach (desk, whiteboard with
>     a training plan, chairs), Shop (belts, knee sleeves and wrist wraps on
>     shelves; may become a real shop later).
>   - **6b, upstairs:** Warm-up (mats, light dumbbells, bands), Max Testing
>     (competition platform with a rack, three judge chairs, attempt board),
>     Mobility Studio (mirrors, stretching mats), Room1-8 become Dumbbells,
>     Machines, Cardio, Classroom, Meeting Room, Media Room (podcast set),
>     Nutrition and Strongman; the two upstairs corner rooms become Lounge
>     (sofas, TV) and Trophy Room.
>   - **6c, the rack hall:** mirrors on the walls, big wall graphics, a
>     walkway strip in another floor colour, plate trees, chalk stands and
>     benches between the rows.
> - **Room quality** (user, 2026-10-23): rooms must not look basic or like
>   filler. The **sauna** is a real wooden sauna with a closed wooden door
>   (no open doorway). The **shop** looks like a powerlifting gear stand
>   (user's SBD booth and shop photos): 3D models of knee sleeves, wrist
>   wraps, lever belts, a one-piece singlet (high neck, red trim, red side
>   panels down body and legs, mid-thigh legs) and tees on mannequins.
> - **Sauna upstairs** (user, 2026-10-25): a sauna belongs upstairs, in a
>   bigger room, with a bigger door. It is the two front rooms of the right
>   side's upper floor joined into one (where Room8 and Room7 were, about
>   30 x 54 studs), reached from the balcony next to the right staircase,
>   with **wooden double doors** in an 8 x 10 doorway; benches run along the
>   back and both side walls. Its old ground-floor room became the
>   **Supplement Bar**.
> - **Room purposes** (user-approved 2026-10-25, from Claude's proposal with
>   the user's changes). Every room gets a purpose; the rooms are built and
>   made to look real first, and each purpose's feature comes later as its
>   own system. **No room gives Competition Number, technique or lifting
>   performance** (§33-34); anything that would is a separate decision.
>   - **Ground floor:** Lobby (spawn, check-in); Lockers (change outfit, wear
>     cosmetic gear, later); Showers (look only); Cafe (social hangout);
>     **Staff Room** (was Kitchen: staff break room, look only, staff NPCs
>     later); Office (gym manager's office, help point); Recovery and Massage
>     (relax spots with sit and lie-down emotes; **moving upstairs into the
>     spa wing**, user 2026-10-26); **Index** (was Physio:
>     explains Competition Number vs Competition Scale, the five technique
>     stats, weight classes and the meet ladder Local -> Nationals -> Worlds
>     -> Sheffield; numbers the design has not settled show "coming soon",
>     never invented rules); Storage (look only); **Supplement Bar**
>     (cosmetic shakes only, no boosts); Shop (cosmetic gear for cosmetic
>     currency, §34.9, later). The ground-floor Coach room gets a new use
>     later, since the coaches move upstairs (**it becomes Cardio**, user
>     2026-10-26; where every room now goes: "Closed rooms and the spa wing"
>     below).
>   - **Upstairs:** Sauna; **Coach** (the big front-right room, 63 x 32,
>     where the Mobility Studio was planned: room for **plenty of coaches**,
>     e.g. Squat, Bench and Deadlift coaches, §22, as NPCs later; what a
>     coach does is **[TBD]**); **Max Testing** (**renamed the Mock Meet
>     Room**, user 2026-10-27, see §29.10; front middle: the gym's
>     **Solo meet room**, §29.10: a competition platform where a player runs
>     a Solo / Qualifying meet at any time to prove new maxes and raise
>     Competition Scale; official meets stay at the separate local meet
>     venue); **Warm-up and Mobility** together (front left: practice lifts
>     with no rewards, stretching mats); six side rooms: Dumbbells, Machines,
>     Cardio, Strongman, Classroom (tutorial for the three lift minigames),
>     Media Room; the two corner rooms: Lounge and Trophy Room (World Records
>     and Sheffield champions, §31-32). Nutrition, Meeting Room and a
>     separate Mobility Studio are dropped.
>   - **The Kitchen is its own building** outside the gym, with the steak
>     cooker (§25: more steaks cook longer into one giant steak; players can
>     AFK there). It is built **after the gym's rooms**, as the first
>     building of the outside world (Retail Center area, §24). What the
>     steak "+%" boosts is **[TBD]**.
>   - **Look:** real CC0 textures and models through the downloaded kits,
>     uploaded under the game's group, so rooms are not bland.
>   - **Supplement Bar look** (user-approved 2026-10-25, the first room
>     remade with the kits): dark wood floor, cream tile feature wall, black
>     marble counter and tables, dark plank slats, charcoal side walls, a red
>     neon "SUPPLEMENT BAR" sign, menu screens, pendant lamps, modern bar
>     stools, two leafy potted plants, and walls of CENTRAL products.
>   - **Variety, not just red and black** (user, 2026-10-25, with photos of
>     real supplement walls): props come in many shapes and colours. The
>     CENTRAL products are seven lines, each with its own shape and colours,
>     shown in rows of one product like a real store: Whey Protein (round
>     tub; red/black and white/black), Isolate (square tub; white and blue),
>     Mass Gainer (tall jug; black and yellow), Pre-Workout (small jar;
>     green, and purple), Creatine (smaller jar; silver/white), BCAA
>     (capsule bottle; white and orange), shakers in six colours. Every
>     label still says CENTRAL.
>   - **Lockers look** (user-approved 2026-10-25, textures picked from a
>     preview sheet, props from Blender previews): dark grid-tile floor;
>     sixteen lockers in four colours (navy, sage, oak, light grey) against an
>     oak slatted wall with a "LOCKER ROOM" sign; oak benches with CENTRAL gym
>     bags (five colourways) and bottles; a vanity with three basins under
>     round glowing mirrors on a green penny-tile wall; two changing cubicles
>     with coloured curtains (teal, mustard; where outfits will be changed
>     later); towels by the Showers door.
>   - **Private Lockers** (user, 2026-10-25: a locker room / bathroom must
>     not be seen into and must have a door): the Lockers have a **solid
>     wall** onto the hall instead of glass and a **single solid oak door**
>     (no window) that swings open when someone comes near and closes after.
>     The hall side of that wall has oak slats with battens and a big glowing
>     "LOCKER ROOM" sign over the door. The Showers stay reachable only
>     through the Lockers.
>   - **Cafe look** (user-approved 2026-10-25): herringbone wood floor, red
>     brick back wall, cream side walls; a back bar and serving counter in
>     dark green tiles with white marble tops; two espresso machines (silver,
>     mint), grinders, shelves of CENTRAL COFFEE bags in four colours, a
>     menu board and a warm neon "CAFE" sign; a glass pastry case of donuts,
>     muffins and croissants; takeaway cups and mugs in many colours; two
>     booths (green, terracotta), round marble tables, shell chairs in
>     mustard, teal, terracotta and white, pendant lamps in four colours; a
>     window bar with stools looking out at the gym; a "STAFF ONLY" sign over
>     the Staff Room door.
>   - **Staff Room look** (user-approved 2026-10-25; the old Kitchen corner
>     room, renamed): laminate floor and a dusty blue accent wall; a
>     kitchenette with sage units, a wooden worktop, a cream tile
>     splashback, sink, kettle, microwave and mugs; a retro mint fridge and
>     a water cooler; a table with six chairs; a mustard sofa facing a wall
>     TV with staff notices; four staff lockers under a cork "STAFF ROTA"
>     board; a rail of CENTRAL STAFF tees (black, red, navy).
>   - **Showers look** (textures and props approved by the user 2026-10-26,
>     built the same day): dark blue mosaic floor, white marble tiles; five
>     stalls with tiled walls, glass screens and rain showers (chrome, black,
>     brass), a soap dispenser and a shelf of CENTRAL body wash and shampoo in
>     many colours in each, oak duckboards; a colourful terrazzo wall with an
>     oak bench, towels on rails in six colours and CENTRAL slides; a shelf of
>     folded towels, "USED TOWELS" bins and an icy blue "SHOWERS" sign.
>   - **Recovery look** and **Massage look** (approved and built 2026-10-26 in
>     the ground-floor rooms; they move into the spa wing, below, keeping this
>     look): Recovery has a rubber floor, a micro-cement wall and icy blue
>     walls, two ice baths (oak barrel, white), four zero-gravity loungers,
>     stretching mats with foam rollers, rolled yoga mats, CENTRAL massage guns,
>     an oak wall ladder and an icy "RECOVERY" sign. Massage has a light wood
>     floor, a grey stone wall and warm limewash walls, two massage tables with
>     face cradles, a folding screen, warm pendant lamps, candles, diffusers,
>     CENTRAL massage oils, spa stones, folded towels, poufs and a warm
>     "MASSAGE" sign.
> - **Closed rooms and the spa wing** (user, 2026-10-26: the layout "does not
>   make sense"; real-life rooms like recovery, sauna and massage must be
>   concealed, not seen through windows, and have doors):
>   - **Only the Cafe, the Supplement Bar and the Shop keep glass fronts**
>     (shop windows). Every other room, both floors (Office, Staff Room,
>     Storage, Index, Coach, the training rooms, Max Testing, Warm-up and
>     Mobility, Classroom, Media Room, Lounge, Trophy Room), gets a solid wall
>     onto the hall and a **real door** that closes, like the Lockers. The
>     Lockers and Showers stay private (Showers only through the Lockers).
>   - **A Recovery & Spa wing upstairs**: the four upstairs rooms of the left
>     block (Room1-4) are joined into one private wing, reached from the
>     balcony through **one door** into a small reception / corridor, with
>     **bigger closed rooms** off it for the **Sauna** (moved there from the
>     right block), **Recovery** and **Massage**. No windows onto the gym.
>   - **Settled by the user 2026-10-26** (from a drawn top-down plan; all
>     four of Claude's recommended options):
>     - **Where the rooms go.** Ground floor, left block (front to back):
>       Office, **Dumbbells** (where Recovery was), **Machines** (where Massage
>       was), Index. Ground floor, right block: Storage, Supplement Bar,
>       **Cardio** (the old ground-floor Coach room), Shop. Upstairs, right
>       block: **Strongman** in the big room where the Sauna was (its two
>       front places joined), then **Classroom** and **Media Room**. Upstairs
>       front: Warm-up and Mobility, Max Testing, **Coach** (the big
>       front-right room; the coach room's furniture moves up there). The
>       upstairs corners: Lounge (left) and Trophy Room (right).
>     - **The spa wing plan: three big rooms.** A **spa reception** at the
>       front of the wing (about 20 x 30; desk and waiting seats), its one
>       door from the balcony right where the left staircase arrives; from it
>       a **corridor** (about 6 wide) runs back along the hall side, with the
>       **Sauna** (about 33 x 24, its wooden double doors), **Recovery** (about
>       28 x 24) and **Massage** (about 28 x 24) off it, each with its own
>       door. The cold plunges stay in Recovery; no extra rooms.
>     - **The closed walls from the hall:** ~~each room's wall painted its own
>       colour with a big glowing name sign over its door~~ — **rejected by
>       the user 2026-10-26** after Studio screenshots ("very lazy, just
>       different colour walls as room indications"); kept only as a
>       temporary look until the themed fronts below are built.
>     - **Themed room fronts** (user-approved 2026-10-26, from Claude's
>       list): every closed room's front onto the hall is designed around
>       what is inside, with real CC0 textures and 3D details (props in many
>       colours, CENTRAL on any gear label), so you can tell the room
>       without seeing in. Each keeps a big name sign over its door
>       (**superseded** 2026-10-26: a small name plaque beside the door, see
>       "Name plaques" below). Built in batches, textures and props previewed
>       first:
>       - **Office:** dark walnut panels, a frosted window with blinds beside
>         the door (no seeing in), a brass name plate, a wall lamp.
>       - **Dumbbells:** black steel frame on a diamond-plate base, a big 3D
>         dumbbell over the door, a short dumbbell rack beside it.
>       - **Machines:** brushed-steel panels with bolts, a 3D weight stack
>         with its pin and cable beside the door.
>       - **Index:** teal tiles with a big lit board of the meet ladder
>         (Local → Nationals → Worlds → Sheffield).
>       - **Storage:** corrugated metal, stencilled letters, crates and a
>         plate stack outside.
>       - **Cardio:** a red running-track stripe with white lane lines
>         sweeping across the wall, LED speed lines.
>       - **Lockers:** keeps its approved oak slats.
>       - **Strongman:** rough timber and steel, chains, an atlas stone on a
>         stand and a log by the door. (Superseded the same day: Strongman is
>         now the outdoor Strongman Yard, below; its timber and steel look goes
>         to the yard.)
>       - **Classroom:** a chalkboard wall in a wooden frame with chalk
>         drawings of squat, bench and deadlift technique.
>       - **Media Room:** acoustic foam panels in several colours, a big
>         microphone, a red ON AIR lamp over the door.
>       - **Warm-up & Mobility:** light oak slats, hooks with coloured
>         resistance bands, a foam-roller rack.
>       - **Max Testing:** black with red competition stripes, a wall of
>         coloured competition plates, an attempt-board screen over the door.
>       - **Coaches:** navy panels with a big whiteboard showing a training
>         programme, and clipboards.
>       - **Recovery & Spa:** stone cladding, oak slats, planters with warm
>         uplights, a wooden door.
>       - Batch 1 (most visible): Recovery & Spa, Strongman, Max Testing,
>         Dumbbells, Cardio.
>       - **Max Testing, revised** (user, 2026-10-26, with photos of wall bar
>         racks): **barbells on the wall instead of plates**: a horizontal
>         barbell rack left of the door and a vertical "gun rack" of bars right
>         of it; bars in silver, red, blue and **rusted** (no black bars: they
>         vanish on the black wall).
>       - **Batch 2** (user, 2026-10-26): built in two smaller batches, the
>         ground floor first (2a: Office, Machines, Index, Storage), then
>         upstairs (2b: Classroom, Media Room, Warm-up & Mobility, Coaches).
>         Textures picked by the user from a preview board, props approved
>         from Blender renders. **Batch 2a approved in Studio screenshots**
>         (user, 2026-10-26), as built: **Office** dark walnut panels with
>         grooves and a brass rail, a frosted window with white blinds, brass
>         wall lamps, a "GYM MANAGER" plate, a framed "HELP POINT" sign and a
>         planter; **Machines** bolted steel panels, a yellow door portal, two
>         CENTRAL weight stacks (pin, cable, pulley) in different colours and
>         "how to use" boards; **Index** teal tiles, a lit "THE MEET LADDER"
>         board with rising steps (Local, Nationals, Worlds, Sheffield),
>         medals on a brass rail and a "LEARN THE GAME" board naming the topics
>         the room explains; **Storage** green corrugated steel over a yellow
>         kick band, stencilled "STORE 01 / KEEP CLEAR / MAX LOAD 500 KG",
>         CENTRAL crates on a pallet and stacks of mixed-colour bumper plates.
>         Look only (no gameplay).
>       - **Batch 2b approved** (user, 2026-10-26, from Studio screenshots;
>         "commit and push" as a save point), as built: **Classroom** a green
>         chalkboard in an oak frame with a chalk tray, oak pillars beside the
>         door and four chalk drawings by Claude (TECHNIQUE 101, SQUAT, BENCH,
>         DEADLIFT with their cues; the bench arm fixed to a straight,
>         locked-out arm at the user's request), oak panelling, a school clock;
>         **Media Room** charcoal felt covered in acoustic foam panels in
>         several colours, a red ON AIR lamp over the door, a red studio mic on
>         a wall arm, a glowing equaliser, headphones on pegs; **Warm-up &
>         Mobility** oak slats over a sage-green dado, glowing "MOVE WELL" /
>         "LIFT WELL", seven flat loop resistance bands on a rail, two
>         foam-roller racks, a warm-up routine board, planters; **Coaches**
>         navy panels with a white and a gold stripe, a big whiteboard with the
>         week's programme, "SQUAT / BENCH / DEADLIFT COACH" name plates over a
>         row of big clipboards, a clock, planters. Look only.
>       - **Name plaques instead of big signs** (user, 2026-10-26, with photos
>         of real office door signs: "instead of the big ugly text on top of
>         every room, a small sign"; picked "wall plaque only", names only, no
>         room numbers): the big glowing sign over every closed room's door is
>         gone. Each room with a wall onto the hall has a small wall plaque at
>         eye height beside its door (brushed-steel back plate on stand-offs,
>         black face, the name in pale gold; right of the door, or left where
>         the front needs it). Rooms reached only from inside (spa rooms,
>         Lounge, Trophy Room) keep the small plaque over their door. The shop
>         windows and the Strongman Shed keep their own signs.
>     - **The open dumbbell & machine zone and the records wall** (user,
>       2026-10-26, from screenshots and a drawn plan, "yes, build it";
>       **approved in Studio screenshots** the same day): the
>       ground floor's **Dumbbells, Machines and Index rooms lose their walls**
>       and join the hall as one open **dumbbell & machine zone** (the gym's
>       rubber floor, steel columns with yellow bands holding up the spa wing
>       above; dumbbell racks, benches and weight-stack cable stations from the
>       approved props now, new machine models previewed later). The
>       **Office stays** and takes over the Index room's job (it explains the
>       game: Competition Number and Scale, the technique stats, weight
>       classes, the meet ladder). The **hall's back wall** becomes the
>       **records wall**: a leaderboard, the main records (squat, bench,
>       deadlift, total) and the meet ladder, as display boards first; their
>       names and numbers come from player data in a later gameplay step
>       (it needs its own design decision on what counts as a record).
>       - **The wall is the records and nothing else** (user 2026-12-23: "you
>         can remove the leafs, and the wall should have the gym records and
>         stuff"): no plants in front of it, no leaves through it. Left, THE
>         BIG THREE with the heaviest squat, bench and deadlift and who holds
>         each (Claude's detail); the records table bigger in the middle; the
>         meet ladder right.
>       - **A chalk records wall** (user, 2026-10-26, with photos of real
>         gym record boards: "make it look more like a drawn-on chalk wall, to
>         give the game a more homely feeling"): the back wall is one black
>         chalkboard in an oak frame with a chalk tray. In the middle, **GYM
>         RECORDS** in hand-drawn chalk: one row per weight class (§13's
>         classes, **smallest at the top to biggest**), columns **Squat,
>         Bench, Deadlift, Total**; each record shows the holder's **Roblox
>         avatar (headshot)**, their **username** and the **kg**. This table
>         is the leaderboard (the separate top-10 board is gone). The meet
>         ladder is drawn in chalk on the right, a chalk barbell ("the big
>         three") on the left. The cells are filled from player data in a
>         later gameplay step; until then they show "?" and "—".
>         - **What counts as a gym record** (user, 2026-10-27, picked from
>           options): **meet lifts only**. A good lift in a meet that beats
>           the record for the lifter's weight class goes on the wall; training
>           numbers (Competition Number), test keys and lifts outside a meet
>           never do. The wall therefore stays "?" until the meet system
>           exists. Which meets are "eligible" (§33's open list) is decided
>           with the meet system. **Solo meets do not count** (user,
>           2026-10-27): only official multiplayer meets put a name on the
>           wall.
>         - **Total = the sum of each best** (user, 2026-10-27): the Total
>           column is the record holder's best meet Squat + best meet Bench +
>           best meet Deadlift in that class, even if they came from different
>           meets. This applies **only to this gym wall**; §31.2 (a World
>           Record total must be one real meet total) is unchanged.
>         - **Whole game, saved** (user, 2026-10-27): one set of gym records
>           for every server, saved like the treadmill leaderboards; a record
>           set anywhere shows everywhere. Studio runs never reach it.
>         - **Ties: the first lifter keeps it** (user, 2026-10-27): a new
>           record must be heavier, not equal.
>         - This wall is the **GYM RECORD** board of §31.6 (the WORLD RECORD
>           board is separate); beating a gym record at a meet earns the
>           bonus in §30.5 (user, 2026-10-27).
>       - **Real mirrors** (user, 2026-10-26: "make this mirror reflect like
>         a mirror"): the dumbbell zone's wall mirror shows the room and the
>         players in it, mirrored, from each player's own view (visual only).
>       - **The zone's machines** (user, 2026-10-26: picked from a list, then
>         changed from Blender previews with photos; **approved in Studio
>         screenshots** the same day): the plain weight-stack stations are
>         replaced by **four CENTRAL weight-stack machines**, each in **mixed
>         frame colours** (three colour options per machine): a **tricep
>         pulldown station** (a tall covered stack with a rounded cap, a column
>         with a top pulley and a **tricep rope**, an arm pad, a low pulley;
>         this replaced a first cable-tower idea that was "just a pull-up bar
>         with two stacks"), a **lat pulldown** (seat, knee rollers, wide bar),
>         a **seated cable row** (visible pulleys at the top and at knee height,
>         a **double-D row handle**, an angled foot plate, a long bench) and a
>         **leg extension / leg curl** seat. Sized to the power racks (a player
>         is about 5.7 studs, the racks 7). On the back wall two tricep
>         pulldowns and two lat pulldowns, on the end wall two leg extensions
>         and two seated rows. Look only: no gameplay, no Competition Number,
>         technique or lifting performance from them.
>     - **The Cardio room** (user, 2026-10-26: "make Cardio a look-only room
>       (treadmills, bikes, rowers, ski erg, TV) where players can hop on a
>       machine for a fun running/cycling animation, no stats"; layout and
>       Blender previews approved, "yes build it"): **4 treadmills** facing a
>       big **wall TV** on the back wall, **3 exercise bikes** behind them
>       facing the TV, **2 rowers** on the left wall, **2 ski ergs** on the
>       right wall, a water cooler and a "heart-rate zones" board by the door
>       (11 machines, mixed colours, CENTRAL on every label). **Hop on** with
>       the machine's prompt (hold E / tap / controller X): your character
>       runs, cycles, rows or skis on it in a loop, everyone sees it; **hop
>       off** with Jump (also on death, respawn or leaving). One player per
>       machine; not at the same time as a rack. **Fun only: no stats, no
>       rewards, nothing saved.** **Approved in Studio screenshots** (user,
>       2026-10-26, after two fixes they asked for: the ski erg's cords had
>       turned into a "big black paper", and the bike "is not even pedalling
>       the right way"). The bike is therefore sized for **Roblox avatars, not
>       real people** (saddle about 1.75 studs up: a Roblox avatar's hips are
>       only about 2 studs up), its crank turns forward and the rider's feet
>       stay on the pedals and hands on the bars.
>       - **The treadmill rhythm game** (user, 2026-10-26, idea: "whenever one
>         person is on the treadmills, it plays a rhythm game like Robeats,
>         Friday Night Funkin' or Guitar Hero, and a leaderboard in the room
>         that adds up how long a player survives"; choices picked the same
>         day). An **original** rhythm game (no copied songs, art or charts
>         from those games): when someone is on a treadmill, a **song starts on
>         the wall TV for everyone running**, and each runner also gets **their
>         own 4 note lanes on their own screen** (arrow keys or D F J K, 4 tap
>         zones on phones, 4 controller buttons); the TV shows every runner's
>         lanes and health for people watching. The music is **our own endless
>         beat** that **gets faster and harder the longer it runs**; you
>         **survive** until your health runs out (missed notes cost health).
>         A **leaderboard in the room** shows each player's **best single run
>         (survival time)**: top 10 with Roblox avatar, username and time,
>         saved. **No rewards**: it gives no Competition Number, technique,
>         lifting performance or currency. The server decides the song, the
>         timing and when a run ends (clients only send their key presses), so
>         times can't simply be made up. Built as its own step after the room.
>         - **Settled** (user, 2026-10-26, picked from options):
>           - **Health: misses only drain.** Every missed note costs health,
>             good hits never give it back, so every run ends eventually.
>           - **Levels every 30 seconds:** the beat steps up a level every 30
>             s (faster tempo, more notes); the TV shows the level.
>           - **Rounds:** when someone hops on a treadmill a round starts after
>             a 5-second countdown, and everyone who hops on during the
>             countdown joins it, so all runners start at the same speed.
>             Late arrivals can run (just the running animation) and watch,
>             and join the next round when the last runner of this one is out.
>           - **Two boards in the room:** the **all-time** 10 best single runs
>             and **this week's** 10 best (resets every Monday), each with
>             avatar, username and survival time.
>           - **The numbers** (approved by the user, 2026-10-26, after the
>             Studio test; in `CardioRhythmConfig`): **100 health**; a
>             **missed note costs 10** (10 misses and you are out); pressing
>             a lane with **no note near costs 4** (so mashing every key does
>             not work). A press within **0.15 s** of a note is a hit
>             ("GOOD"), within **0.06 s** "PERFECT" (only a label: both count
>             the same); the server allows **up to 0.2 s** for a player's
>             lag. The beat starts at **100 BPM** and gets **8 BPM faster
>             each 30-second level**, up to **196 BPM** (level 13). Notes take
>             **1.6 s** to fall at level 1, a little quicker each level, never
>             under **1.0 s**. The beat is our own: kick and snare on the
>             beats, a hi-hat on the half beats from level 2.
>           - **The boards** (user, 2026-10-27, picked from options): **one
>             on each side wall** of the Cardio room, between the rowers /
>             ski ergs and the treadmills: **all-time** on the rowers' wall,
>             **this week** on the ski ergs' wall. The week **resets Monday
>             00:00 UTC**. A run's time counts when the runner is out, hops
>             off or leaves; the 15-minute safety stop counts as 15:00. Each
>             board keeps a player's best only (a slower run never lowers it).
>           - **How they are saved** (user approved the design, 2026-10-27):
>             one Roblox ordered save store per board (the weekly one is a
>             new store named after its Monday, so nothing is deleted); the
>             **player's own save is not touched**. Runs in Studio **never
>             reach the live boards** (separate "Studio_" boards, or a test
>             board in memory when Studio has no save access).
>     - **Strongman becomes an outdoor yard** (user, 2026-10-26: a rusty,
>       woody strongman front right beside bright, colourful rooms "makes 0
>       sense"; it must NOT be connected to the other rooms). Chosen from a
>       drawn plan: the **Strongman Yard** is outside, **behind the gym**,
>       about 80 x 60 studs under the open sky, reached through **its own
>       steel door in the middle of the rack hall's back wall** (from the back
>       aisle) with a "STRONGMAN YARD" sign over it. Black rubber ground,
>       enclosed by a tall **weathered timber fence on dark steel posts**; two
>       **turf lanes** (yoke, farmer's walk); atlas stones on stands, logs, a
>       steel rig with chains, a yoke and farmer's handles loaded with CENTRAL
>       plates, a tractor tyre, sandbags, floodlights. New props previewed
>       before upload. Look only for now (no gameplay; no CN, technique or
>       lifting performance, §33-34).
>       - **Moved beside the gym** (user, 2026-10-26, the same day, from a
>         drawn plan: "a random rusted door in the middle of the gym" made no
>         sense, and players should see the yard when they walk outside):
>         the yard is **outside, on the gym's right side as you face the
>         entrance from outside** (the Cafe / Staff Room corner), its front
>         level with the gym's front. **No door from the gym**: you walk out
>         of the entrance and in through the yard's **open gate** in a
>         **see-through black steel railing** along its front, under a steel
>         **arch with a "STRONGMAN YARD" sign**; timber fence on its other
>         sides. Same equipment inside.
>       - **Now a big shed** (user, 2026-10-26, the same day: "a big shed,
>         disconnected from the gym itself"; choices from Claude's options):
>         the **Strongman Shed** is **its own building**, in the same place
>         (beside the gym on the Cafe side, front level with the gym's front)
>         with a **gap of about 12 studs** to the gym. A **steel and timber
>         barn**: weathered timber along the bottom, **dark corrugated steel**
>         walls and a pitched corrugated roof (CC0 textures picked from a
>         preview board), steel trusses with hanging lamps inside, a **big
>         roller door, always rolled up** so you see the equipment from
>         outside, and a **"STRONGMAN" sign** over it. The same equipment
>         inside (turf lanes, yoke, farmer's handles, rig with chains, atlas
>         stones, tyres, logs, sandbags). The secret-NPC idea below now means
>         the shed.
>         - **Sign removed** (user, 2026-10-27: the plain lettering looked
>           "basic and bland"): the shed has **no sign** over its door.
>       - **Approved in Studio screenshots** (user, 2026-10-26): the closed
>         rooms and doors, the spa wing, the themed fronts batch 1 (Recovery
>         & Spa, Max Testing with its barbells, Dumbbells, Cardio) and the
>         Strongman Shed.
>       - **[TBD] idea, NOT approved** (user, 2026-10-26: "I might"): a
>         **secret NPC** in the yard that **sells stat boosts**. Before it can
>         be built it needs its own design decision: it conflicts with the
>         rule above (no room or area gives Competition Number, technique or
>         lifting performance; §33-34), so what it boosts, what it costs, how
>         "secret" works and whether it touches Competition Number must be
>         settled first.
>     - **The freed upstairs room** (right block, front, where Strongman and
>       before it the Sauna were): an **empty closed room, its use decided
>       later** (user, 2026-10-26).
>     - **The doors:** one **solid door** (no window) per closed room,
>       **coloured to match its room's wall**, that swings open when someone
>       comes near and closes after (like the Lockers'). The Sauna keeps its
>       wooden double doors. The Showers stay reached only through the
>       Lockers, as before.
>     - The new rooms (Dumbbells, Machines, Cardio, Strongman, Classroom,
>       Media Room and the other upstairs rooms) stay **empty until their own
>       room batch** (textures and props previewed first, like every room).
> - **Gear brand: "CENTRAL"** (user, 2026-10-23). Every logo box or badge
>   on in-game gear carries the word CENTRAL; never an empty box. Real
>   brands (SBD, Inzer) are not copied onto items. The shop's sign uses the
>   user's own "SBD Central" logo.
> - Wall decoration (mirrors, graphics) in the hall comes in step 6c (above).
> - The exact numbers are **[PROVISIONAL]**: rack spacing in
>   `TrainingStationConfig.GymLayout`, the building in `StarterGymConfig`.

> **Rack signs (user decision, 2026-10-21).** Racks have **no floating sign**
> above them. A rack's name and whether it is free ("Train" / "In use") show
> only in its hold-E prompt, which appears when the player is close. The
> occupant sees their own training status in their menu.

Local meet venue:
Competition platform
Judges
Audience seating
Scoreboard
Warmup room
Attempt board
Awards area
Retail center:
Food shop
Cooking stations
Player market
Trading area
Equipment store
Job area
That already gives you three visually distinct environments.

28. Progression Layers

> **Lift progression is now TWO layers, not one.** See section 33.

Your game actually has several progression systems:
LIFT PROGRESSION
Forecasted S/B/D
(trained capability — Competition Number)

PROVEN PROGRESSION
Competition Scale S/B/D
(demonstrated capability — raised only by a successful eligible meet attempt)

TECHNIQUE PROGRESSION
Squat Control / Depth Awareness / Start Control / Press Power / Lockout

> **Five trainable technique stats, not six -- see section 34.6.** `Pull Strength`
> is removed and no replacement is created. The Deadlift has one trainable
> technique stat, and that asymmetry is accepted.

CAREER PROGRESSION
Local → National → Worlds

ECONOMIC PROGRESSION
Money → food → equipment → trading

COLLECTION PROGRESSION
Equipment / cosmetics

SOCIAL PROGRESSION
Titles / rankings / rare items

PLAYER-SKILL PROGRESSION
Actually becoming better at minigames
That combination is what could make the game much deeper than a standard Roblox lifting simulator.

---

## 29. Competition Number Progression — FINAL SPECIFICATION

> **⚠ PARTIALLY SUPERSEDED BY SECTION 33**
>
> **Section 33 revises where Competition Number comes from.** Meets no longer
> grant CN. Training does. Where this section and section 33 disagree about the
> **source** of CN, **section 33 wins**.
>
> What section 33 does **not** touch, and what therefore remains fully
> authoritative in this section:
>
> | Still authoritative | Where |
> |---|---|
> | Terminology (CN, Competition Total) | 29.1 |
> | The three quantities — CN, Progression Reference, Real World Record | 29.2 |
> | The frozen Progression Reference table, FitVersion 1 | **29.2b** |
> | `PP = CN / ProgressionReference` and the Hill soft cap | 29.3 |
> | R2 reference normalization | 29.4 |
> | Weight class and build interactions, RP Preservation | 29.11 |
> | Internal precision and the "never discard fractional progression" rule | 29.12 (plus one new **[TBD]** row for Scale) |
>
> What section 33 supersedes or sends back for recalibration — each marked
> individually below:
>
> | Changed | Where | How |
> |---|---|---|
> | Attempt EV and failure credit | 29.5 | superseded |
> | 65 / 20 / 15 source split | 29.6 | **requires recalibration** |
> | The "Compete" daily pillar | 29.7 | **[TBD]** |
> | The "meets never stop paying" rationale | 29.8 | superseded |
> | The three Competition Budgets | 29.9 | **[TBD]** — subject removed |
> | Solo vs Official CN parity | 29.10 | superseded; replaced by Scale eligibility |
> | Pacing target (P4) | 29.13 | **requires recalibration** |
> | Archetype rates | 29.14 | **requires recalibration** |
> | Failure credit as a tunable | 29.15 | obsolete |
>
> The arithmetic in this section was never wrong. Only its **inputs** changed.

This section supersedes any earlier statement in this document about how
Forecasted / Competition Numbers grow. Where sections 3, 12, 13 or 14 disagree
with this section, **this section wins** — except where section 33 overrides it,
as tabulated above.

Rules in this document carry one of six status markers. The first four are the
original vocabulary; §34 added the last two for the approved Step 5 design.

- **[FROZEN]** — architecture. Changing it changes the design.
- **[TUNABLE]** — a balance constant. Expected to move after playtesting.
- **[TBD]** — not yet decided. Must be approved before implementation.
- **[OBSOLETE]** — superseded. Retained for audit only; **never implement it**.
  Obsolete text is struck through or labelled in place, never silently deleted.
- **[FINAL]** — an approved **mechanic or rule**. Same force as [FROZEN]; the
  separate word records that it was decided at the Step 5 design review rather
  than being original architecture.
- **[PROVISIONAL]** — an approved mechanic's **unvalidated number**. Same force as
  [TUNABLE], and deliberately louder: it has never run in a real game, it **will**
  move, and it must be implemented as named configuration rather than inlined.

> **A [FINAL] mechanic may carry [PROVISIONAL] numbers, and most of §34 does.**
> The mechanic is settled; the magnitude is not. **Never read a [FINAL] heading as
> freezing the figures beneath it** — each figure carries its own marker.

### 29.1 Terminology

| Player-facing term | Meaning |
|---|---|
| **Competition Number (CN)** | What the character can lift under competition conditions, in kg |
| **Competition Total** | Squat CN + Bench CN + Deadlift CN |

**[FROZEN] Player-facing terminology is "Competition Number", never "Forecasted".**

> **Migration note.** The profile schema and existing code still use
> `Forecasted` (`PlayerProfileSchema.ProfileData.forecasted`,
> `StartingValuesConfig.Forecasted`, `DifficultyResolver`'s `forecastedMax`).
> This naming is **flagged for a safe rename during implementation** and must
> not be renamed piecemeal — it is load-bearing for the difficulty engine and
> would need a schema migration. Until then, `Forecasted` in code means
> Competition Number.

### 29.2 The three quantities — do not confuse them

| Quantity | Definition | Used for |
|---|---|---|
| **Competition Number (CN)** | the character's capability, in kg | attempt selection, display |
| **Progression Reference** | the frozen M2 allometric reference, §29.2b | the denominator of PP |
| **Real World Record** | the actual record from `ReferenceRecordConfig` | prestige, record eligibility |

```
Progression Proximity   PP  = CN / ProgressionReference(lift, class)
Actual Record Proximity ARP = CN / RealWorldRecord(lift, class)
```

**[FROZEN]** PP drives difficulty and progression. ARP drives prestige and
record eligibility. **PP 100% is NOT the world record** — the real record sits
between PP 81.7% and PP 99.5% depending on class and lift.


### 29.2b The frozen Progression Reference table — FitVersion 1

**[FROZEN]** Lives in `src/shared/Config/ProgressionReferenceConfig.luau`.

**This is a progression-normalization table. It is NOT a world record table.**
`ReferenceRecordConfig` holds the real records and drives prestige; this holds
progression references and drives pacing. They are different quantities with
different jobs.

| Class | Squat | Bench | Deadlift |
|---|---|---|---|
| 59 kg | 294.2668 | 202.0288 | 334.4681 |
| 66 kg | 317.3189 | 214.5675 | 350.2647 |
| 74 kg | 342.7050 | 228.1653 | 367.1538 |
| 83 kg | 370.2130 | 242.6723 | 384.9150 |
| 93 kg | 399.6555 | 257.9609 | 403.3666 |
| 105 kg | 433.6515 | 275.3345 | 424.0275 |
| 120 kg | 474.4075 | 295.8054 | 447.9851 |

> **Displayed to four decimals for readability.** The config stores the full
> derived double precision, deliberately unrounded, because PP feeds a
> fifth-power curve and rounding would move it in the fourth significant digit.
> `295.8054` is the 120 kg Bench **Progression Reference**; do not confuse it
> with `291.5`, which is the 120+ kg Bench **real world record** and belongs
> only in `ReferenceRecordConfig`.

#### Provenance

```
reference = Coefficient x bodyweight ^ Exponent

            Exponent                Coefficient           RawCoefficient
Squat       0.67269077281080014     18.945475535859227    18.8512194386659
Bench       0.53706504721053849     22.612599532213689    22.500099037028548
Deadlift    0.41160160566320991     62.440908240461866    62.130256955683457

HeadroomMultiplier = 1.005
```

Fitted from the real records in `ReferenceRecordConfig`, capped classes only,
using the **class upper bounds** 59 / 66 / 74 / 83 / 93 / 105 / 120 as the
bodyweight x-values. The exponent is a least-squares fit on `log(WR)` against
`log(bodyweight)` per lift; `RawCoefficient = max(WR / bodyweight^Exponent)` so
the curve sits at or above every real record; `Coefficient = RawCoefficient x
HeadroomMultiplier`.

The headroom exists so no real record sits at exactly PP 100%. Because `k` is
fitted to the maximum, exactly one class per lift is pinned near the reference —
**74 kg Squat, 66 kg Bench and 83 kg Deadlift all land at PP 99.5%** — and their
records are therefore the hardest to reach. Accepted and frozen; see §29.13.

#### Changing these values

**[FROZEN] A change to a real world record does NOT change this table.** If
these were derived live from `ReferenceRecordConfig`, then a record being broken
in the real world would silently move every existing player's PP, shift their
Hill soft-cap position and re-pace their character retroactively. That must not
happen.

So:

- Production runtime treats the frozen literals as **authoritative**.
- Load-time validation checks **structure only**: all 21 values present, finite,
  above zero, and strictly ascending with class per lift.
- Load-time validation deliberately does **not** re-derive from
  `ReferenceRecordConfig` and compare, because real records may legitimately be
  updated and that must never fail startup or alter progression.
- A **dev-only** provenance check (`deriveFromProvenance`, exercised by
  `CompetitionNumberRewardProbe`) confirms the literals still match the recorded
  fit. It compares against the stored coefficients, not live records.
- **Changing the table at all is an explicit progression-version decision**:
  bump `FIT_VERSION`, and understand that every existing player's pacing moves.

#### 120+ kg is deliberately absent

The unlimited class has no upper bodyweight bound, so the allometric fit has no
x-value to evaluate at — the formula is **undefined** there, not merely
unspecified. Its progression basis must be unbounded while becoming
increasingly difficult, which is a different system, and no finalized rule for
it exists in this document.

Three things it must **not** be:

- an extrapolation of this fit
- the 120+ real world record used as a progression reference
- the C3 capped-class export formula, which is a **translation** rule between
  classes and not a **growth** rule within one

The reward engine returns an explicit `UnsupportedClass` result for 120+ and
must never fall back to the 120 kg reference.
### 29.3 The core formula

```
Hill(PP) = 1 / (1 + (PP / 0.75)^5)

dCN = ProgressionReference x BaseProgressRate x EV x Hill(PP) x BudgetMultiplier
```

| Constant | Value | Status |
|---|---|---|
| `h` (Hill midpoint) | 0.75 | **[TUNABLE]** — recalibrate from telemetry |
| `m` (Hill exponent) | 5 | **[TUNABLE]** |
| `BaseProgressRate` | **0.00482389** | **[TUNABLE]** — single config constant. **This is the value in the code today.** A **[PROVISIONAL]** Step 5 recalibration to **0.01113418** is proposed in §34.11 and is **not implemented** |

**[FROZEN]** The soft cap is asymptotic. There is **no hard strength cap** at any
PP. Progression slows without limit and never reaches zero.

`BaseProgressRate` means: one unit-quality attempt grants **0.4824% of that
lift's Progression Reference**, before the soft cap.

> **Two numbers exist, and only one of them is implemented.**
>
> | | Value | Status |
> |---|---|---|
> | **In the code today** | **0.00482389** | **[TUNABLE]** — live, and the 0.4824% above follows from it |
> | **Proposed for Step 5** | **0.01113418** | **[PROVISIONAL]** — a calibration candidate (§34.11). **Not implemented. Not frozen.** |
>
> Under the candidate the same sentence would read **1.1134%**. Nothing else moves:
> **the formula above, the 21 frozen Progression References (§29.2b) and the Hill
> curve are identical under either value.** `BaseProgressRate` enters as a single
> multiplier, which is exactly why recalibrating it stays a one-line change
> (§29.15).

### 29.4 R2 — reference normalization

**[FROZEN]** Reward magnitude scales with the destination build's Progression
Reference, **per lift**:

```
BaseRawReward = ProgressionReference(lift, class) x BaseProgressRate
```

Normalization is **per lift**, using that lift and class's own reference. There
is no combined SBD progression value.

Consequences, all verified:

- Every class and lift reaches a given PP milestone in **the same calendar time**
  (spread 1.03x-1.25x, caused only by differing starting PP).
- Weight class is about identity, records, body size, competition and headroom —
  **not progression speed**.
- Heavier lifts move in larger kilogram increments, which matches real lifting.
- ~~Class switching is **exactly progression-neutral**: the reference ratio that
  inflates the reward is the same ratio that deflates it under RP Preservation,
  so the round trip multiplier is exactly 1.0000.~~ **[SUPERSEDED, user
  2026-10-28]** Class changes no longer use RP Preservation: returning restores a
  build exactly and a first-time entry copies the closest lighter build's kg
  (§29.11, "Weight-class builds"). Switching can cost relative progress but never
  adds any.

**The Hill input is never normalized.** It remains `PP = CN / ProgressionReference`.

### 29.5 EV — what each event is worth

> **⚠ SUPERSEDED IN PART BY SECTION 33, AND THE WHOLE CHANNEL LIST IS NOW
> SUPERSEDED BY SECTION 34.** Meet attempts no longer grant CN (§33.3), the failure
> credit is zero (§33.6), and under §34.2 **every channel except gym-station
> training is removed** -- dailies included. The obsolete rows are **kept, not
> deleted**, because the meet EV figures are the historical basis of §29.9's
> capacity and of the §29.13 / §29.14 calculations, which must stay auditable.
> Each row's status is marked individually.
>
> ~~The daily and AFK rows survive; only their **shares** change (§29.6).~~ They do
> not survive, and there are no shares left to move: there is exactly **one** CN
> channel (§34.2).

**[FROZEN]** EV is reference-independent. Kilograms follow from §29.3.

| Event | EV | Status |
|---|---|---|
| Successful attempt | = intensity factor | **[OBSOLETE as a MEET reward]** — no longer a CN source. Retained as the EV *shape* a training event may reuse |
| Failed attempt | = intensity factor x **0.20** | **[OBSOLETE]** — superseded by section 33.6. Zero EV, zero CN, no Scale increase |
| Full 9-attempt meet (Normal strategy) | ~5.658 (~1.886 per lift) | **[OBSOLETE as a CN figure]** — historical reference only |
| **Compete Daily** | ~~0.3948 to EACH active S/B/D lift~~ | **[OBSOLETE]** — superseded by §34.2. ~~Daily quests award **no CN**~~ **Changed by the user 2026-11-19: daily quests give CN directly (§40.1)** |
| **Daily Set completion** | ~~0.1974 to EACH active S/B/D lift~~ | **[OBSOLETE]** — superseded by §34.2. The bonus survives; its CN component does not |
| AFK training | ~~0.2591 per hour~~ | **[OBSOLETE RATE]** — superseded by §34.4. The channel became the *only* channel, so the rate was re-derived from scratch rather than retuned |
| **Gym station training** | **1.00 EV/hour x `H(t)`**, capped at **4.00 EV/day account-wide** | **[PROVISIONAL]** — the **only** CN source. §34.2, §34.3, §34.4 |

> **Daily wording is deliberately explicit.** Both daily rewards are **per lift**,
> not a total to be divided. A completed Daily Set awards 0.1974 EV to Squat,
> 0.1974 EV to Bench and 0.1974 EV to Deadlift — 0.5922 EV in total. The
> alternative reading (0.1974 total, 0.0658 each) yields only a 15.6% daily share
> and misses the 20% target. **[FULLY OBSOLETE under §34.2]** — daily quests now
> award no CN at all, so there is no per-lift reading left to get right. Retained
> only as the record of what these figures once meant.

#### Intensity factors (I-A) — **[TUNABLE]**

| Relative intensity | Factor |
|---|---|
| <= 60% | **0.00** |
| 75% | 0.35 |
| 85% | 0.70 |
| 90% | 0.90 |
| 95-100% | 1.00 |
| 105% | 1.10 |
| 110%+ | 1.20 (capped) |

~~**[FROZEN] Aggressive lifting does not need to be CN-optimal.**~~ **[OBSOLETE
FOR MEETS]** Safe and normal attempts give better reliable CN; aggressive attempts
exist for PR, record, victory and prestige upside. Verified: Conservative beats
Aggressive by 21% in CN, and this is intended.

> **⚠ The 21% figure measured meet-derived CN, so it is obsolete — and the
> incentive it balanced has INVERTED.** Meet strategy is now scored against
> **Competition Scale**, a maximum raised only by success, while failure costs
> **zero** (§33.6). Both sides of the old expected-value trade are gone, and the
> optimal meet strategy becomes "attempt the heaviest weight with any chance of
> succeeding". Whether the existing brakes suffice is ~~**[TBD]** (§33.11)~~
> **DECIDED (user, 2026-10-29, §33.3b):** misses above CN use the daily meet
> allowance, and a bomb-out saves nothing.
>
> This affects **meet** strategy only. The original reasoning may still hold for
> training, scored against trained CN rather than Scale.

**[FROZEN]** Nothing at or below 60% relative intensity awards CN.

> Still true, and now trivially so for meets. **The question of whether a 60%
> floor should also apply to training EV is RESOLVED, and the answer is that it
> cannot apply:** station training is **time-based** (§34.4), so a training hour has
> no relative intensity to compare against a floor. The rule survives as a meet
> rule with nothing left to govern.

### 29.6 Source distribution target — **[OBSOLETE — RESOLVED BY SECTION 34.2]**

> **⚠ DO NOT BALANCE AGAINST THIS TABLE.**
>
> **✅ The replacement distribution is RESOLVED, and it is trivial: one channel,
> 100% (§34.2).** Gym-station training is not merely the dominant CN source, it is
> the only one, so there is no longer a distribution to balance at all. The
> questions this section left open are answered at the foot of this notice.
>
> **The 65 / 20 / 15 split is obsolete.** It is retained as the historical record
> of what `BaseProgressRate` was solved against, and because §29.13 and §29.14
> are derived from it and must be re-derived with it.
>
> Meets contributed the **65%** row and now contribute nothing. By the table's own
> figures the two surviving channels sum to 5.078 of 14.508 EV/week per lift —
> **about 35% of what the constant was calibrated for**. That shows the size of
> the hole; it is **not** a new target.
>
> The four questions this section raised are now **answered** (§34.2, §34.4,
> §34.11):
>
> - *What share does training take?* — **100%.** It is the only channel.
> - *Do the daily and AFK absolute EV values stay?* — **No.** The daily values are
>   removed with the channel; the AFK rate was re-derived from scratch, not
>   retuned, because it went from carrying 15% of CN to carrying all of it.
> - *Is `BaseProgressRate` re-solved, or do the training rates absorb the gap?* —
>   **`BaseProgressRate` is re-solved.** Candidate **0.01113418**, [PROVISIONAL]
>   (§34.11). It remains one global constant.
> - *Does §29.13's pacing target still stand?* — The **shape** stands; the anchor
>   moved. §34.11 anchors on **combined-CN Record Potential Ratio** rather than on
>   single-lift PP, because the approved endgame target is an elite three-lift
>   total. Both tables in this section remain outputs and remain stale.

**[OBSOLETE PLAYER MODEL — "meets/week" is no longer a CN variable]** For the
**reference engaged player** (~5 days/week, ~5 meets/week, ~70% daily completion,
~60% Training Energy use):

| Source | Share | EV/week per lift |
|---|---|---|
| Meets | **0%** — channel removed; was 65% | — *(was 9.430)* |
| Dailies | **0%** — channel **removed** by §34.2; was 20% | — *(was 2.902)* |
| AFK, as a side channel | **0%** — absorbed into station training; was 15% | — *(was 2.176)* |
| **Gym station training** | **100%** (§34.2) | **up to 28.00 EV/week across all three lifts** -- 4.00 EV/day account-wide, §34.4 |

~~**[FROZEN] hierarchy: MEETS > DAILIES > AFK.**~~ **[OBSOLETE]** — meets are no
longer a CN channel, so the hierarchy is void. The percentages were always a
balancing target, not a guarantee for any individual player.

### 29.7 Daily architecture

> **✅ RESOLVED BY SECTION 34.2 — the "Compete" pillar awards no Competition
> Number.** The three options once open here are moot. **Daily quests are not a CN
> source**, so whether completing Compete requires entering a meet no longer
> affects CN at all, and the section 33.3 loophole it threatened cannot open.
>
> Compete awards placement, prestige and economy rewards. Its former CN allocation
> is **not relocated to the Develop pillar** -- it is removed. The only CN channel
> is gym-station training (§34.2, §34.3).
>
> The **Daily Set completion** bonus survives as a daily reward and **loses its CN
> component** for the same reason. It remains a consistency reward for engaging all
> three pillars, paid in other currencies.

**[FROZEN]** Three daily pillars, three different reward types:

| Daily | Awards |
|---|---|
| **Compete** | ~~CN progression~~ — **no CN** (§34.2). Placement, prestige, economy |
| **Develop** | Technique / Muscle |
| **World** | economy (money, items) |
| **Daily Set completion** | ~~additional CN consistency bonus~~ — **no CN** (§34.2). A consistency reward in other currencies |

**[FROZEN] Cooking and trading never grant Squat/Bench/Deadlift CN directly.**
The Set bonus is a *consistency* reward for engaging all three pillars, not
economy activity converting into strength.

**[FROZEN] Daily Set distribution:** awarded to all three lifts of the **currently
active build**, **one claim per account per day**. Build slots cannot duplicate it;
switching build before claiming only chooses the destination, and because R2 makes
the gain PP-equivalent regardless of class, that choice is cosmetic.

### 29.8 AFK progression and Training Energy

> **RETIRED (user, 2026-10-29).** Training Energy is removed from the game and
> from save data (schema version 8). It limited nothing since §34; this section is
> historical.

> **⚠ SUPERSEDED AS A CN THROTTLE BY SECTION 34. THE WHOLE OF §29.8 IS NOW
> HISTORICAL.** Two approved decisions remove its job:
>
> - **§34.1 decision 2** -- the CN limit is a **4.00 EV account-wide daily cap**,
>   not a minute allowance.
> - **§34.3** -- there is **no hard daily training-hour limit at all**. A player may
>   stand at the station indefinitely. What runs out is EV, not time.
>
> A 120-minute allowance and "no hour limit" cannot both be live rules, so the
> allowance is the one that goes. Within-day pacing is handled instead by the
> per-lift diminishing-efficiency function `H(t)` (§34.4), which **slows** a lift
> rather than stopping it.
>
> **The field is still persisted in the player schema**, so its fate is an open
> implementation decision: retire it in a later schema version, or give it a
> different job. **[TBD]** -- §34.13 item 8. Do **not** quietly repurpose it.
>
> Everything below is retained unchanged as the record of the original model. The
> one rule that is **not** superseded is called out in place.

**[FROZEN — HISTORICAL]** Training Energy limits **passive AFK CN only**.

**[FROZEN — STILL LIVE] Training Energy never limits Muscle.** Muscle progresses
independently and continues when Training Energy is empty. This rule survives
§34's supersession intact, whatever becomes of the resource itself.

| Parameter | Baseline | Status |
|---|---|---|
| Maximum capacity | **120 minutes** | **[TUNABLE]** |
| Regeneration | **5 min/hour** (full in 24 h) | **[TUNABLE]** |
| Regenerates online and offline | yes | **[FROZEN]** |
| Consumption | 1 minute capacity = 1 minute AFK CN training | **[FROZEN]** |
| At zero | **AFK CN stops** | **[FROZEN]** |

Available per week: 840 minutes (14 hours). The reference player uses ~60%.

**[OBSOLETE RATIONALE]** **Why AFK stops but meets never do:** meets are active
play, and a player at the keyboard must never be told their effort is worth
nothing. AFK is passive, and a hard allowance is what holds the intended ratio.
Target: 100% Training Energy utilization ~= **0.25x** the reference active total
rate, so AFK-only progression is ~4x slower.

> **⚠ The paragraph above is obsolete and its 0.25x target requires
> recalibration.** The comparison was AFK against **meets**, which no longer award
> CN. The principle survives and points elsewhere: the active channel that must
> never be throttled to nothing is now **training**.
>
> - **0.25x** was defined against a "reference active total rate" that was 65%
>   meets. That denominator is gone, so the figure must be re-derived with §29.6.
> - Whether **training** should be limited by Training Energy at all is now a live
>   question. Training was a minor channel when this was written and is the
>   primary one now, so capping it at 120 minutes a day is a far larger decision
>   than capping a background trickle. **[TBD]** — §33.10.
>
> The Training Energy parameters in the table above are **not** superseded. Only
> the ratio they were calibrated to produce is.

**Player-facing explanation:**

> **Training Energy** — your gym stamina for background training. 2 hours
> maximum, fully recovered every day, and it refills whether you are online or
> not. *Background training only.*

### 29.9 The three Competition Budgets

> **REMOVED (user, 2026-10-29).** First kept to limit meet CN raises (§33.3b),
> then replaced by a **per-build meet allowance** when the Local meet's rewards were
> built (save version 9), and **removed in save version 10**: the stored pools,
> their config, the `CompetitionBudget` module, and the budgeted meet-EV award
> (`CompetitionNumberReward.calculate`, unused since §33.3). Training's award
> (`calculateTrainingAward`) never read it and is unchanged. The text below is
> kept for its history only.

> **⚠ THIS SYSTEM HAS LOST ITS SUBJECT — [TBD]**
>
> Every rule here exists to **throttle meet-derived CN**, so as written these
> pools now throttle nothing. Nothing below is *wrong*, but it is the largest open
> question section 33 creates: the pools are **already persisted** (schema v3) and
> already have a specified presentation, so leaving them attached to nothing is
> the one outcome to avoid.
>
> **Section 34 did NOT resolve this, and the 4.00 EV daily cap must not be
> confused with it.** They are different scopes doing different jobs:
>
> | | Scope | Period | Quantity |
> |---|---|---|---|
> | **§34.1 daily CN cap** | whole account | per day | **4.00 EV** |
> | **These three budgets** | one per lift | per week | **9.43 EV** each |
>
> The daily cap bounds how much CN a day can produce. These pools were built to
> bound how hard one lift could be farmed within a week, and that is still
> attached to nothing. **[TBD]** -- §34.13 item 7. Note also that the "rehome to
> training" option below refers to a Training Energy overlap that §34 has since
> superseded (§29.8), so only two of the three options there are still live as
> written.
>
> Three options, none chosen:
>
> | Option | What it means |
> |---|---|
> | **Rehome to training** | Throttle the new primary CN channel. Needs a rename, a recalibrated capacity (9.43 EV is currently defined as "five meets"), and a ruling on overlap with Training Energy, which would become a second throttle on one channel. |
> | **Repoint at Competition Scale** | Throttle how fast Scale rises. **The consumption rule does not survive this**: "proportional to the CN actually awarded" has no quantity to track, because a Scale increase is a kilogram jump, not an EV amount. A new basis would have to be designed. |
> | **Retire** | Accept an unthrottled training channel and deprecate the three pools in a later schema version. |
>
> **Everything below is retained unchanged**, because the harmonic overflow model,
> path independence and the per-lift-pool reasoning are proven and worth reusing
> wherever the pools land. The anti-specialization argument below was about *meet*
> farming; whether a squat-only **trainer** needs the same correction has not been
> examined. See §33.10.

**[FROZEN]** There are **three separate pools**: Squat, Bench and Deadlift.

Each pool is **account-wide for that lift** and shared across:

- all weight-class build slots (59 kg Squat and 120 kg Squat draw the same pool)
- Solo Meets and Official Meets

Each pool is **NOT** per weight class, **NOT** per build slot, and **NOT** shared
between the three lifts.

| Parameter | Baseline | Status |
|---|---|---|
| Capacity (each pool) | **9.43 EV** (= 5 meets) | **[TUNABLE]** |
| Regeneration | **0.0561 EV/hour** (9.43/week) | **[TUNABLE]** |
| `k` (overflow softness) | **3** | **[TUNABLE]** |

**[FROZEN]** Full-rate allowance, then **harmonic diminishing overflow**:

```
BudgetMultiplier = 1 / (1 + overflowMeets / k)     where overflowMeets = overflow / 1.886
```

| Meet # in a week | Multiplier |
|---|---|
| 1-5 | 1.000 |
| 6 | 0.750 |
| 7 | 0.600 |
| 8 | 0.500 |
| 10 | 0.375 |

**[FROZEN] Active meet progression is never hard-zeroed.** The 30th meet of a week
still pays 10.7%. 1000 meets/week would yield ~3.2x the reference rate, not 200x.

**[FROZEN] Budget consumption is proportional to the CN actually awarded**, not to
meets or attempts counted. Consequences, all verified:

- Bombing a meet consumes almost nothing — **no double punishment**.
- EV per unit of budget is **identical** whether an attempt succeeds or fails, so
  there is **no reason to fail on purpose**. Failing only wastes wall-clock time.
- Leaving halfway or disconnecting consumes exactly what was earned; no refund is
  needed and none is given.
- Repeated sub-60% openers award nothing and therefore consume nothing.

> **⚠ All four consequences above are MEET-SPECIFIC and therefore obsolete as
> stated.** They are retained because the *property* that produced them — that
> consumption tracks the reward and nothing else — is the reason the model has no
> exploitable ratio, and that property should be carried into wherever the pools
> are rehomed.
>
> Two of them die outright rather than relocating:
>
> - **"No reason to fail on purpose"** was proved from the failure credit being a
>   constant fraction of the success. With the credit removed (§33.6), a failure
>   earns zero and consumes zero. The conclusion still holds, but trivially and
>   for a different reason.
> - **"Bombing consumes almost nothing"** no longer protects anything, because
>   bombing a meet now has no CN consequence to be protected from.

**Why three pools and not one:** with a single shared pool, a squat-only player
earns 3x the squat progression of a full powerlifter per unit of budget. Per-lift
pools invert that: a squat-only player doing **six times** the meets reaches 1.82x
squat while their bench and deadlift sit at 0.35x. Specializing becomes a trade,
and a bad one.

**Player-facing presentation — [FROZEN]:** per-lift freshness state, **not three
resource bars**.

| State | Budget remaining | Meaning |
|---|---|---|
| **FRESH** | > 60% | full progression |
| **WORKED** | 20-60% | still good |
| **FATIGUED** | < 20% | reduced progression from here |

> **Fatigued** — you have competed this lift a lot recently. It still progresses,
> just more slowly. Recovers over the next day or two.

### 29.10 Solo vs Official meets

**[FROZEN]** Basic strength progression is **never population-gated**.

> **⚠ The CN row is superseded; the FROZEN principle above SURVIVES, applied to a
> different quantity.** Under section 33 the quantity that governs meet challenge
> is **Competition Scale**, and Scale is **raisable in Solo meets** (§33.7), so
> basic strength progression stays un-population-gated for exactly the reason
> given below the table. Solo still cannot establish an official World Record;
> section 31 is unchanged and remains authoritative on records.

| | Solo / Qualifying | Official multiplayer |
|---|---|---|
| Full 9-attempt S/B/D format | yes | yes |
| Attempt selection and 2.5 kg rules | yes | yes |
| **Build CN progression** — **[OBSOLETE]**, was "full rate / full rate" | **none** | **none** |
| **Competition Scale raise** (§33.7) | **yes** | **yes** |
| Technique progression | yes | yes |
| Personal records | yes | yes |
| Bomb-out consequences | yes | yes |
| Competition Budget consumed | **[TBD]** (§29.9) | **[TBD]** (§29.9) |
| **Official victories** | no | yes |
| **Placing** | no | yes |
| **Leaderboard / record eligibility** (§31, via Worlds only) | no | yes |
| **Prestige / career history** | no | yes |
| **Nationals qualification** | no | yes |

~~Solo grants **full** CN rather than a reduced rate deliberately:~~ **[OBSOLETE
as a CN rule — but this is the argument that now justifies Solo raising Scale]** a
reduced rate would make waiting for players optimal and would punish
low-population servers. Multiplayer is desirable because everything prestigious is
multiplayer-only, not because progression requires it.

#### The Solo meet — first build (user, 2026-10-27, picked from options)

- **Where:** the upstairs room once called Max Testing, **renamed the Mock Meet Room**
  (user, 2026-10-27: "more realistic"; its door plaque reads MOCK MEET, and a solo
  meet is called a **Mock Meet**). Official meets stay at the separate local meet venue.
- **Everyone gets their own private room** (user, 2026-10-27: "it teleports them into
  their own Mock meet room. Just to make sure its not crowded, or there is no line").
  The gym's Mock Meet Room is the **check-in**: a desk where the player starts a Mock
  Meet. They are moved into **their own private meet room** (a competition platform
  with the gym's rack, three judges with lights, an attempt board), built just for
  them away from the gym where nobody else can see or reach it, and cleared away when
  they leave (Leave button, dying, or leaving the game), which puts them back at the
  check-in. Chosen over sending them to a separate Roblox server, which loads slowly
  and takes them out of their friends' server and chat.
- **How a Mock Meet runs** (built 2026-10-28 from the approved plan; the numbers are
  **[PROVISIONAL]**): the weigh-in shows the class; for each lift (squat, bench,
  deadlift) three attempts. **Choose:** the opener suggestion is 95% (90% until 2026-12-20) of Competition
  Number (rounded down to 2.5 kg); weights move in 2.5 kg steps, inside the usual
  attempt range of 40% to 125% of Competition Number; 60 s to choose, and when time
  runs out the opener is the suggestion, after a miss the same weight, after a good
  lift the smallest legal increase. If no legal heavier weight is left inside the
  range, the attempt is **passed**. **Ready:** the lifter stands on the platform and
  presses **LIFT**; like a real meet's one-minute clock, not starting within 60 s is
  a **no lift**. **Lift:** the existing minigames decide good lift or no lift.
  ~~the three judges' lights always agree~~ **[CHANGED, user 2026-10-28: "for a mock
  meet we do not need refs"]** A Mock Meet has **no judges**; the verdict shows on the
  screen (GOOD LIFT white, NO LIFT red, like meet lights) and on the attempt board.
  The attempt board and the scorecard update after every lift; at the end the best
  lifts and the **total** show, or **bombed out** (a lift with no good attempt; the
  meet still runs to the end). The test keys are off during a meet; walking out
  mid-lift stops the lift. Nothing is saved.
- **The coach watches** (user, 2026-10-28: "the coach will be watching as well for
  these mock meets and meets"): the lifter's coach stands by the platform in every
  Mock Meet and will in every meet. For now they only watch and react with a short
  line (encouragement before a lift, a reaction after it); what a coach actually does
  is still §22's open question. Official meets keep their referees; only the Mock
  Meet has none.
- **Choosing a weight is typed** (user, 2026-10-28: clicking +2.5 over and over was
  too slow): the player types the kilograms (Enter or CONFIRM declares it), with
  −5, −2.5, +2.5 and +5 buttons to nudge it. The box starts at the suggestion and
  says straight away what the server would refuse (outside the range, not a 2.5 kg
  step, below an earlier attempt).
- **The meet screens' look** (user, 2026-10-28: "ugly ... clean UIs", with two example
  screenshots of bold comic-style menus): bold, slightly tilted black cards with a
  white card behind, a red tag across the top, heavy italic type; an original design,
  not a copy of the examples. **[SUPERSEDED the same day by the game-wide style
  below.]**
- **[DECIDED BY THE USER, 2026-11-18] Building signs float on top of their buildings** ("replace them with floating
  text UI with the same names and timers", "make it float on top the building and make the text bigger, Same with the
  gym and local meet, and state meet"): the gym (ELITE PREP GYM), the Local meet, the State arena and the Nationals
  building show their names (and Nationals its countdown) as big floating text above the roof over the entrance, in the
  game's style (slanted black tag, white and yellow lines), no board on the wall. **The gym's name is huge and high in
  the sky over the middle of the gym** (user: "make it bigger with the ui in the sky in the middle of the gym, like high
  up in the air. Just make sure floating names, dont overlap"): 120 x 24 studs, about 25 above the ridge; the four names
  are 150+ studs apart and at different heights, so they never overlap. **[DECIDED BY THE USER, 2026-11-18] The other
  three float high over the middle of their buildings too, with live timers** ("put the timers for the meets like
  nationals, for local meet building, expand the model/shell and make the meet timer stack up ... if there is a regional
  meet you can change it"): the Local meet building (now bigger, 60 x 44) lists every meet, one line each, "MEET 1 ·
  1:23" in white, "MEET 3 · REGIONAL · 1:18" in yellow, "MEET 2 · LIFTING NOW" in green; the State arena says "Next
  State meet in m:ss"; Nationals keeps "Next one in". (There are 5 Local meets, LocalMeetConfig.HallCount; the list
  grows by itself if that changes.)
- **One UI style for the whole game** (user, 2026-10-28: "MAKE SURE everything that
  requires a ui has the same style", with screenshots of another game's menus as
  direction only; picked from options): **yellow, white and dark navy** with a faint
  grid, angled frames and slanted black tags. Every screen uses it: the Mock Meet,
  the lift minigames, the rack's stat picker, the "E" prompts, a new **stats screen**
  and the rhythm game. In the lifts, each lift's **lockout timing check becomes a
  shrinking ring** onto a target, **squat yellow, bench red, deadlift blue**; the bench
  mash becomes a coloured ring; the deadlift typing game shows a row of pattern
  boxes. The **stats screen** (Competition Numbers, the technique stats, weight class)
  opens with a key or an on-screen STATS button (phones).
  - **Varied heading marks** (user, 2026-10-28: "Not every title needs a double
    line. Change it up sometimes with different cues"): a heading's mark is one of
    two slashes //, a four-point star, chevrons », a bar, a corner bracket, three
    dots, or none; screens mix them (action buttons use chevrons).
  - **In-world screens and signs** (the Cardio TV, the Mock Meet boards and banners,
    the leaderboards) use the same style, and the coach's speech bubble matches
    (white with a yellow accent bar and a tail).
  - **The PLAYER STATS screen** (built 2026-10-28): **C** or the **STATS** tab on the
    left edge opens and closes it. It shows the avatar, name, weight class,
    bodyweight and target; the **Competition Number** per lift and their sum; the
    lifts **proven in a meet** (Competition Scale, or UNPROVEN); and the five
    technique stats as a **five-cornered radar** (effective values, the edge = 100).
    It only shows numbers; the server answers with a read-only copy and nothing can
    be changed from it.
  - **The TELEPORT menu** (user, 2026-10-30: "a teleport button on the left, where
    you can tp to any place"; built the same day): **T** or the **TELEPORT** tab
    under the STATS tab opens a short list of the **main areas only** (user, same
    day: "Too much areas to tp ... only lobby, Shop, Mock meet desk, and Local meet
    area"): **LOBBY, SHOP, MOCK MEET DESK, LOCAL MEET** (inside the venue). Free,
    for everyone.
    The server checks every teleport: not during a lift, on a machine or posed at a
    rack, in the private Mock Meet room, or while lifting in a running Local meet
    (LEAVE first); a 2-second wait between teleports. Teleporting out of the Local
    meet venue keeps the player on any sign-up list, like its EXIT (changed by the user 2026-11-06, §37.5 "Sign up from anywhere"). New places are
    one line in `TeleportConfig`.
- **Meet first, rewards next.** The first build is the whole meet: weigh-in (class
  locked, §32.7), attempt choice, the 9 lifts with the existing minigames, judges'
  lights, the attempt board and the total. It **saves nothing permanent**: no
  Competition Scale, no records, no money. Rewards are switched on in a second step,
  after the weight-class build question (§33.8, §33.11 item 11) is decided, because
  no meet may raise Scale before class scoping exists. **Decided 2026-10-28**
  (§29.11 "Weight-class builds"): a Mock Meet raises the Competition Scale of the
  build for its weigh-in class ~~with each good lift~~, and a finished meet's Total
  can become that build's best Total. Still no records and no money.
  **[CHANGED BY THE USER, 2026-10-29, §33.3b]:** Scale is saved only when the meet
  ends **with a total**; a bomb-out or leaving early saves nothing. Built since
  `dda82af`. Leaving during the last verdict still saves, because all nine attempts
  are already taken.
- **Attempts are chosen one at a time**, like a real meet: the opener at weigh-in,
  then each next attempt right after a lift, in kilograms with ±2.5 kg steps and the
  % of Competition Number shown, with a short timer. The server checks every choice
  with the legal attempt rules (§15, `AttemptRules`).
- **A cooldown between solo meets** (e.g. one every **30 minutes**,
  **[PROVISIONAL]**): failed lifts cost nothing (§33.6), so without a limit players
  could spam heavy attempts until one lands (§33.11 item 1). Real lifters test maxes
  rarely too.
- **Solo meets never count for the GYM RECORD wall** (§31.6); only official
  multiplayer meets do. A solo meet is personal: it proves Scale (once switched on)
  and nothing else.

**[FROZEN]** Account-wide rewards (currency, items) must **never** reuse the
build-CN relative-intensity formula, because a fresh low-CN build reaches 100%
relative intensity and ~100% Hill efficiency at trivial absolute weight. The
actual currency/item formula belongs to economy design and is **not specified
here**; raw absolute kilograms is explicitly **not** frozen, since it would create
a heavier-class economic advantage.

#### The Local meet — first build (user, 2026-10-29, picked from options)

The first meet against other players is the **Local meet** (§15). Nationals,
Worlds and Sheffield come later and are untouched here.

| Question | Decision |
|---|---|
| Turns | **Everyone lifts together.** Each lifter has their own platform, side by side; every lifter takes squat attempt 1 at the same time, then attempt 2, and so on (9 rounds). A whole meet takes about 15 minutes even with 8 players. Chosen over one platform with the lightest bar first (about 50 minutes for 8 players) |
| Placing | **[CHANGED BY THE USER, 2026-11-06: points, not %. See §37.4 "Points".]** **One ranking by score** for everyone in the meet: **Score = Total ÷ the weight class's score Total**, shown as a percentage. The score Totals are made-up, evenly spaced numbers for Local and Regional meets (user, 2026-11-01; `MeetLevelConfig.ScoreTotals`): about 8% more per class, 59 kg 670 · 66 kg 725 · 74 kg 780 · 83 kg 845 · 93 kg 915 · 105 kg 985 · 120 kg 1065 · 120+ kg 1150, so no class scores more easily than its neighbours. (Until 2026-11-01 this used `ReferenceRecordConfig`'s real records, which were uneven: 83 kg was below 74 kg. Those still drive difficulty, prestige and Sheffield, §32.4.) A light lifter can beat a heavy one, and a lifter alone in their class does not win automatically. Class winners are shown too. A bomb-out has no score and no place. **Ties: more good lifts first** (user, 2026-11-01: on an equal score 9/9 beats 8/9; good lifts do not outrank score, so heavy third attempts stay worth taking), then **[PROVISIONAL]** the lighter bodyweight, as in real meets |
| Start | **[CHANGED BY THE USER, 2026-11-01: a meet runs with 1 real player, and computer lifters fill it up to 4; 2 real players now only gate the full rewards. See §37.2.]** **On a timer.** A Local meet starts every **10 minutes** if at least **2 real players** (`MeetConfig.OfficialLocalMeetMinimumRealPlayers`) have signed up at the sign-up desk; sign-ups close **1 minute** before the start. Fewer than 2: no meet, and the sign-ups carry to the next start. **[PROVISIONAL]** times |
| Venue | **A separate building on the same server**, reached through a door from the gym (like the Mock Meet rooms), so friends and chat stay together. Not a separate Roblox place. Modelled in Blender like the rest of the map (§15's list: platforms, judges, seating, scoreboard, attempt board, warm-up, awards area) |
| Rules inside a meet | Everything the Mock Meet already has: weigh-in with the class locked, 3 attempts per lift in 2.5 kg steps inside 40-125% of CN, a choose timer and a ready timer, the existing minigames. **Plus three referees with lights** (official meets keep referees, §29.10) and the coach watching |
| What it saves | §33.3b in full: CN raises within the daily allowance, misses above CN use it, Competition Scale and best Total, and **a bomb-out or leaving early saves nothing**. A **win** (1st place in a meet with at least 2 real players) counts toward the 10 Local wins that unlock Nationals (`MeetConfig.LocalVictoriesForNationals`) |
| Not in the first build | Money, equipment, the gym record wall bonus (§30.3-§30.5) wait for the economy design; Nationals and above |

**Five meets at once (user, 2026-11-05; plan approved the same day, "Yes, start the venue";
built):** "I am not waiting 10 minutes everytime to compete at a meet. Make it way larger.
Everything the same just 5 Different meets can happen at once. All with separate rewardings,
and placings."

- **Five identical halls**, numbered 1 to 5, each with its own meet, sign-up list, level, placings
  and rewards, its own 8 platforms, warm-up room and awards stage.
- **Staggered starts:** each hall has a meet every 10 minutes, evenly staggered, so a meet starts
  somewhere every **2 minutes [PROVISIONAL]**. Each hall rolls its own level, so one can be Regional
  while the others are Local.
- **The MEETS list** on the venue screen, shown anywhere in the venue, has one row per meet: number,
  level, countdown, sign-ups, SIGN UP (the same press takes a name off) and SPECTATE, which
  teleports there. Each hall's desk signs up for its own meet.
- **One list and one meet at a time:** signing up for another meet moves the name there. When a meet
  starts, its lifters are moved to its hall, wherever they were watching.
- **Everyone arrives in hall 1.** Standings, awards and meet sounds reach only the people in that
  hall, so another hall's awards never take over a player's camera.
- **The stands are full of fake characters:** blocky seated figures in varied colours, some cheering,
  a different seating and colours section to section. Never real players' avatars.

- **Every menu closes and reopens the same way, on every device** (user, same day): a − / + button
  on the MEETS list, the standings, the scorecard, the meet's weight and result panel and the warm-up
  card. Closed, its title and the + stay. A new weight choice or the meet's end reopens that panel, so
  neither is missed. Full-screen menus close with BACK or EXIT and their tabs. The lift minigames don't
  close, because the lift needs them. On a phone the standings start closed.

The rule that full rewards need 2 real players in a meet is unchanged, so five meets can make meets
with only one real player more common. Watch this once real players are in.
The WATCH button on a gym record attempt lands at the doors of that meet's hall (user, 2026-11-05),
from the gym or from another hall, and the line names the meet ("at regional meet 3"). There is no
button for the lifter, for anyone already in that hall, or for anyone lifting in a meet of their own.

**How the lift games are played (user, 2026-11-05; built):** a tap anywhere on a phone or the
left mouse button on a computer works every press game: the squat's bar, the bench's mashing and
holds, and every skill check, which also still takes Space. There is no on-screen button to find. A controller: §55.
**A phone's deadlift is four big letters (user, 2026-12-27: friends "are just ass at typing too and they played on mobile",
"mobile playerse shoulder just have a easier game"; after trying two buttons: "for the mobile keyboard do four letters";
built):** two under each thumb, the word's own letters in mixed places, and the one to press lights up. Another letter
counts as a wrong key. Same words, time limit and penalties. It
replaces the game's own phone keyboard (2026-11-05, glowing key 2026-11-24). A computer, or a phone with a real keyboard
attached, still types.

**Easier for everyone, more so for beginners (user, 2026-12-27: "my friends keep struggling at the lifts, even the beginner
part so you might have to make it easier"; built) [PROVISIONAL numbers]:** a longer moment for the final press, fewer
letters and mashes, a calmer squat marker. A new lifter's difficulty is about half (x0.55 up to a 35 kg Competition Number
on that lift) and returns to normal at 100 kg.

**Build order** (one step at a time, each tested before the next):
1. The meet itself: sign-up desk, timer, weigh-in, rounds, referees, placing and
   the results screen, on a simple temporary venue so it can be played at once.
2. Its rewards: the daily CN allowance (replacing the Competition Budget's stored
   pools, a save-data change), Scale, best Total, Local wins.
3. The venue, modelled in Blender.

> **Step 1 built (2026-10-29), saves nothing.** A temporary venue (plain walls,
> the Mock Meet's Blender platform, board, bench and desk, 8 platforms) far from
> the gym; until step 3's door, the way in is a **temporary prompt right of the
> Mock Meet Room's check-in desk**. Referees' lights all agree (the minigames
> decide; the referees show it). In Studio one signed-up player is enough to
> hold a meet, and the timetable runs every 90 seconds, so it can be tested
> alone; a live server needs 2.
>
> **Step 3 built (2026-10-29): the venue** (user, picked from options): **a
> separate building outside the gym**, beside the gym's right side with its front
> level with the gym's front, whose doors take you in ("Go to the Local Meet";
> the temporary Mock Meet Room prompt is gone); a **dark arena with lit
> platforms** under a pitched ceiling on steel rafters; **referee light boxes**
> whose three lamps light white or red after every lift; **tiered seating**; an
> **awards podium** the top three stand on while the final standings show; and a
> **warm-up area** with racks and plate trees. The entrance building has a
> **pitched gable roof and a projecting entrance porch** (user, 2026-10-29: "I
> dont want any places to just have a square shape, and flat roof" — a standing
> rule for every building). Models: LocalMeet_01 (art/scripts/build_local_meet_01.py).
>
> **Venue redesign and awards ceremony (user, 2026-10-29, "my original idea of
> how i want meets ran"; layout picks were Claude's recommendations, accepted with
> "I approve build order").** Replaces the step-3 hall layout; the step-3 models
> carry over.
> - **Bigger venue, three parts.** An **entrance lobby** where you sign up for the
>   meet (the sign-up desk sits at the doors); the **meet hall**; a **warm-up
>   room** behind the platforms, like a real meet's backstage, which lifters walk
>   out of to their platform and which also has its own door from the lobby.
> - **Spectators.** Anyone can walk in and watch a running meet, signed up or not.
> - **Meet hall.** The **8 platforms** in a row along the back, each with a
>   **platform number sign on a post**, **three referees seated on chairs** (head
>   referee in front), the light box, and **metal crowd barricades** in front;
>   an open standing floor for spectators behind the barricades, and the **stands
>   pushed back against the walls**, raised. Look: **the dark arena** with spotlit
>   platforms stays.
> - **Warm-up room.** **8 working racks for practice lifts**: squat, bench and
>   deadlift with the real minigames at any weight, **earning no CN** (the gym
>   stays the only place that trains CN), plate trees, and a **hangout corner**.
> - **Awards ceremony.** When the meet ends the **8 racks disappear** and an
>   **awards stage** appears in front of the platforms: the 1-2-3 podium in front
>   of a big backdrop banner reading **LOCAL CENTRAL MEET**. The top three stand
>   on it; **everyone in the venue gets a camera shot of the podium**, and the
>   **winner gets a close-up**. The winner's **theme song** plays and they do a
>   **celebration** (a default song and cheer at first); the user's custom theme
>   songs and celebrations plug into these slots later.
> - **Build order:** (1) the new venue layout with the new models (barricade,
>   referee chair, platform number sign, awards backdrop); (2) the awards
>   ceremony; (3) the working warm-up racks.
> - **(1) built (2026-10-29):** the layout above (models LocalMeet_02). The
>   warm-up racks are for looks until (3). The racks-away / awards-stage swap
>   already happens at the end of a meet; the winner camera, theme song and
>   celebration are (2).
> - **(2) built (2026-10-29): the ceremony.** For the 20 seconds the awards
>   stage stands, everyone in the venue gets the same camera: a wide shot of
>   the whole stage (4 s), a close-up of the winner's face (10 s), then the
>   stage again. The crowd cheers, the **winner's theme song** plays, and the
>   winner does their **celebration**. Defaults until custom ones exist: an
>   original 16-second fanfare (our own, synthesized) and Roblox's R15 "cheer"
>   emote. Custom theme songs and celebrations plug in on the server
>   (`themeFor` / `celebrationFor` in LocalMeetService); how a player picks
>   or earns them is not decided yet. With no winner (everyone bombed out)
>   there is no close-up and no theme, only the stage and the cheer.
> - **(3) built (2026-10-29): the working warm-up racks** (user: "make them
>   work like a normal meet"; few will use them at Locals, where everyone has
>   their own rack, but at Nationals and Worlds lifters wait longer and can
>   practise their lifts over and over). Hold E at a free rack: you step up to
>   it and get the WARM-UP card. Pick squat, bench or deadlift and the bar
>   weight (the meet's 2.5 kg steps inside 40-125% of your CN, starting at
>   90%); LIFT runs the real meet minigame at meet difficulty (the Scale
>   challenge included); GOOD LIFT or NO LIFT; again as often as you like.
>   **Practice only: nothing is saved** (no CN, no Scale, no records, no
>   allowance). One player per rack; starting a meet lift, leaving the venue
>   or dying takes you off it.
> - **Platform screens (user, 2026-10-29):** the boards over the platforms
>   are now big lifter screens. They show the lifter's **username**, weight
>   class, bodyweight, **forecast total** (the sum of their three CNs), their
>   best lift so far per lift, what they are doing now (the attempt, the
>   weight, GOOD LIFT in green or NO LIFT in red) and a strip of **fun facts**,
>   two at a time in turn: what they are breaking right now first ("BEAT
>   THEIR BENCH CN!", "NEW BEST TOTAL!", "GOING FOR A NEW SQUAT CN"), then
>   titles ("2x LOCAL CHAMPION") and their best Total. **Gym and world records
>   join the facts once the record wall exists (§31).** An empty platform
>   says OPEN.
>
> **Step 2 built (2026-10-29), save version 9.** The rewards of §33.3b: CN raises
> within each build's meet allowance, misses above CN using it, Competition Scale
> and best Total for a meet with a total, and Local wins (`career.localWins`). The
> venue card shows how far each lift's CN could still be raised.

### 29.11 Weight class and build interactions

**[FROZEN]**

- Progression is **build-scoped**. Each weight-class build has its own CN.
- Saved lighter builds **restore exactly**.
- ~~First-time downward translations follow the frozen transition architecture
  (RP Preservation: `CN_new = CN_old x ref_new / ref_old`).~~ **[CHANGED, user
  2026-10-28]** A first-time entry copies the closest lighter build's kg; see
  "Weight-class builds" below.
- Meet entry takes a **weigh-in snapshot** (`weighInKg`, `meetClass`, `meetBuild`)
  frozen until the meet resolves.
- Bodyweight above 120 kg is **cosmetic**; it confers no additional progression.
- Muscle determines **bodyweight and physical size only** — never lift strength.

#### Weight-class builds — DECIDED (user, 2026-10-28, picked from options)

A **build** is the lifter's saved progress in **one weight class**: that class's
Competition Number, Competition Scale and best meet Total.

- **One build per weight class** (confirms the frozen rule above). Keyed by the
  class label ("59 kg", "66 kg", … "120+ kg"), the same keys
  `ProgressionReferenceConfig` uses.
- **The active build is the class of the current bodyweight.** Training, the meets
  and the stats screen use it. A meet uses the class **frozen at its weigh-in**
  (§32.7), never the bodyweight at the end.
- **Competition Number when the class changes** (user, 2026-10-28, in their words:
  "59kg lifter totals 500kg moves up 74kg totals 1000kg, goes back down to 59kg
  returns to 500kg, moves back up to 74kg, back to 1000kg"):
  - **Returning to a class you had: restore that build exactly**, wherever you left
    it.
  - **Entering a class for the first time: copy the kg of your closest lighter
    build.** Moving up therefore keeps your kilograms, so you sit further from the
    heavier class's soft cap and gain faster there, but you skip nothing: a lifter
    at 99% of the 59 kg World Record does **not** become 99% of the 120 kg one.
  - **Every class you pass through gets a build.** While bulking 59 → 74, the
    66 kg build is saved with whatever you had while in 66; cutting back to 66
    later restores it (user: "whatever stats they were at while being in that
    66kg threshhold thats where they will start at"). If bodyweight ever jumps past
    a class in one step, that class copies the closest lighter build, which is the
    same result.
  - If no lighter build exists (not reachable today: every lifter starts at 53 kg,
    the lightest class), the new build starts at the starting values.
  - **Rejected:** "same kilograms both ways" (bulk to 120 kg for the faster gains,
    then cut and be far stronger than everyone) and "scale every move with the
    class math" (lets a near-record light lifter skip the heavy classes'
    progression).
  - **Replaces** the earlier rule that first-time **downward** moves use RP
    Preservation (`CN_new = CN_old x ref_new / ref_old`) and §29.4's note that
    switching is "exactly progression-neutral". Now moving up costs relative
    progress and moving down never gains any, so switching can never make a lifter
    stronger than they earned.
- **Competition Scale never carries between classes.** A new build starts
  **UNPROVEN** (`0`); returning to a class restores that build's own Scale. Closes
  §33.11 item 11.
- **Best Total per build:** the best Total from **one** meet in that class
  (`MeetTotal`, the three best lifts of the same meet), `0` = none yet. It is
  personal: never the GYM RECORD wall (§31.6), never a World Record (§31), and
  never built from Scales (§33.8).
- **How many builds:** one per class, **free**, created on first entry and **kept
  forever**; at most 8. No paid slots.
- **Account-wide, not per build:** technique stats, bodyweight, the daily training
  counters, the Competition Budgets and Training Energy.
- **Idea, not decided (user, 2026-10-28):** a Game Pass that lets a player "train
  every weightclass at once". Not designed: how it meets the 4.00 EV account-wide
  daily cap (§34.1) and pay-to-win concerns need a decision first.

### 29.12 Display precision — four separate concepts

> **Competition Scale is the fourth concept**, added by section 33. Its precision
> is **[TBD]**: Scale is not a derived decimal like CN but a copy of a weight
> actually loaded on a bar, so it is already a legal 2.5 kg value and may need no
> rounding rule at all — which is a decision to confirm, not an assumption. See
> section 33.8. Nothing else in this subsection is affected.

**[FROZEN]** These must not be conflated:

| Concept | Precision |
|---|---|
| **Internal CN** | full decimal precision |
| **Main player-facing CN** | **nearest 0.5 kg** |
| **Legal meet attempts** | **2.5 kg increments** |
| **Competition Scale** | **[TBD]** — see the notice above |

**[FROZEN] Fractional progression is never discarded** merely because it is not
currently visible. Small passive and daily gains accumulate internally.

**[FROZEN]** Do not show repeated `+0.0 kg`. Aggregate small gains into meaningful
feedback:

```
Background Training: +0.5 kg
Today's Squat Progress: +1.0 kg
```

For scale, one AFK hour at PP 100% on a 59 kg bench is ~0.048 kg — individually
invisible at any sane display precision, but ~0.7 kg across a week of full
utilization.

### 29.13 Pacing target (P4)

> **⚠ REQUIRES RECALIBRATION**
>
> **Every time below was computed with meets supplying 65% of EV** (§29.6), so all
> of them are now too fast by the same factor and must be re-derived once the
> replacement distribution is approved. Keep two things separate:
>
> - **The TARGET may well stand** — "PP 60% in roughly 8 weeks" describes how the
>   game should *feel*, and section 33 does not argue against it. Whether it stays
>   the **[FROZEN]** anchor is a decision (§29.6).
> - **The TABLE does not stand** — it is output, produced *by* `BaseProgressRate`
>   against the old channel mix, so it moves automatically when either is re-solved.
>
> The **1.76x class spread** is a *reference-table* property, not a channel
> property: the spread is unaffected and only the absolute months move.
>
> **§34.11 now carries the approved pacing projection, and it is anchored
> differently.** This section measures single-lift **Progression Proximity**;
> §34.11 measures **combined-CN Record Potential Ratio** against the class total
> benchmark, because the approved endgame target is an elite three-lift total
> rather than any one lift. Both tables below remain outputs of the old channel mix
> and remain stale. Use §34.11 for pacing; use this section for the *shape* of the
> curve and for the class-spread reasoning, which are unaffected.

**[FROZEN — target only; see the notice above for the table]** The reference
engaged player reaches **PP 60% in approximately 8 weeks**. This is the baseline
against which `BaseProgressRate` is solved.

| PP | Time | | PP | Time |
|---|---|---|---|---|
| 20% | 1.8 wk | | 90% | 3.9 mo |
| 40% | 4.7 wk | | 95% | 4.6 mo |
| **60%** | **8.0 wk** | | 100% | 5.4 mo |
| 75% | 2.6 mo | | 110% | 7.5 mo |
| 85% | 3.4 mo | | 125% | 12.7 mo |
| | | | 150% | **2.58 yr** |

**Record-level CN** (reaching the number, not successfully lifting it) arrives at
**3.2 to 5.6 months** depending on class and lift — a 1.76x spread. The three
hardest are **66 kg Bench, 74 kg Squat and 83 kg Deadlift**, whose records sit at
PP 99.5% because they bound the M2 `k`-fit. This variation is **accepted and
frozen**; no per-class Hill correction coefficient is applied.

Reaching record-level CN is **not** the same as setting the record. Execution still
decides whether the lift is made.

### 29.14 Archetype rates — verified

> **⚠ REQUIRES RECALIBRATION — THE INDEPENDENT VARIABLE IS GONE**
>
> **Every row below is keyed on meets per week**, and meets no longer produce CN.
> This table needs **re-authoring against training volume**, not re-tuning, once
> §29.6 and §33.9 are settled -- **both now are** (§34.2, §34.4), so this table is
> ready to be re-authored. Three things to carry into the replacement:
>
> - **"Meet spammer"** loses its meaning. Whether a "training spammer" needs the
>   same logarithmic brake depends on §29.9, and the answer is not obviously yes —
>   training is bounded by real time in a way that queueing meets is not.
> - **"Squat-only specialist"** justified the three separate budget pools. Whether
>   the same pressure exists for a trainer has not been examined (§29.9).
> - **"Only the meet channel is unbounded"** is now false. Which channel, if any,
>   is unbounded is **[TBD]**.
>
> The **spread** is the part worth preserving: the intent was that the most
> dedicated player lands near 1.5x the reference and not 10x. That is unaffected.
>
> **§34 supplies the replacement independent variable: station hours per day.** It
> also bounds the spread by construction rather than by a logarithmic brake -- the
> **4.00 EV account-wide daily cap** (§34.1) means the most dedicated player cannot
> exceed **1.00x** the capped rate however long they stand there, and §34.4's
> accrual curve sets the rest of the table: one hour is 0.25x a full day, two hours
> 0.50x, four hours 0.85x. "Meet spammer" has no successor, because meets no longer
> produce CN at all. This table still needs re-authoring on that key.

Per-lift progression rate relative to the reference player:

| Archetype | Meets/wk — **[OBSOLETE KEY]** | Rate |
|---|---|---|
| Casual | 2 | 0.45x |
| **Reference** | **5** | **1.00x** |
| Hardcore | 10 | 1.48x |
| AFK-heavy | 1 | 0.52x |
| Meet spammer | 30 | 1.47x |
| Squat-only specialist | 15 | 1.53x squat / **0.35x** bench+deadlift |
| Dailies-only | 0 | 0.29x |

~~Channel ceilings: dailies cap at **0.29x**, AFK caps at **0.25x**. Only the meet
channel is unbounded, and it is logarithmic.~~ **[OBSOLETE]** — the dailies and
AFK ceilings were expressed relative to a reference rate that included meets, so
both figures move even though neither channel changed.

### 29.15 Constants expected to be recalibrated after playtesting

| Constant | Why |
|---|---|
| **`BaseProgressRate`** | solved from an **assumed** success-probability curve; the single largest uncertainty in the model. **Re-solved against the single-channel model: candidate 0.01113418, [PROVISIONAL]** (§34.11) |
| ~~Failure credit (0.20)~~ | **[OBSOLETE]** — superseded by section 33.6. A failed attempt is worth zero. The original note, retained for the record: sensitivity testing showed 0.30 inverts optimal play toward reckless spam; keep <= 0.20. **The code constant `ProgressionConfig.FailureCredit` has been removed** (§33.12 step 2) |
| I-A intensity factors | depend on real pass rates. **No live system uses them**: meets award no CN (§33.3) and station training is time-based, not intensity-scored (§34.4). Retained for any future relative-intensity EV channel; nothing to calibrate until one exists |
| `h` = 0.75, `m` = 5 | `m` = 6 is the lever for a harsher elite grind; affects only players past PP 110%. **Unaffected by section 33** — the Hill curve still reads `PP = CN / ProgressionReference` |
| Competition Budget capacity, regen, `k` | ~~depends on observed meets/week~~ — **[TBD]** whether this system survives at all (§29.9) |
| Training Energy max and regen | ~~depends on observed AFK behaviour~~ — **[SUPERSEDED as a CN throttle]** by §34.1 decision 2 and §34.3. Still persisted; retire it or re-task it. **[TBD]** (§29.8, §34.13 item 8) |
| ~~Daily EV values~~ | **[OBSOLETE]** — daily quests award no CN (§34.2). Nothing left to calibrate |
| ~~65/20/15 source split~~ | **[OBSOLETE]** — a target, not a guarantee, and now a target for a channel mix that no longer exists. **Requires recalibration** (§29.6) |
| **Scale Challenge Ratio curve and cap** | **[TBD]** — new in section 33.4. No values exist |
| **Station training EV rates** | **[PROVISIONAL]** — `BaseRate` 1.00 EV/hour, `FullRateHours` 2.00, `K` 2.00, `DailyCapEV` 4.00. Section 34.4. Not validated in a running game |
| **AFK technique rates** | **[PROVISIONAL]** — 3.50 raw points/hour (2.00 until 2026-12-28). **No technique earning cap** (checkpoint 5B.7; the former 6.00 raw/day allowance is obsolete). Section 34.7 |
| **Meet technique rates** | **[PROVISIONAL]** — 4.00 raw per successful attempt, 60.00 raw/day account-wide. **Blocked on meet duration, which does not exist** (section 34.8) |
| **Cosmetic currency rate and cap** | **[TBD]** — new in section 34.9. No values exist |
| ~~**Starting Competition Scale**~~ | **DECIDED, NOT A CONSTANT TO TUNE** — unproven, stored as `0` (section 33.8). Implemented in schema v4 |

**[FROZEN] `BaseProgressRate` must remain a single configurable constant.** Real
playtest success rates will require recalibration, and it enters the formula as one
multiplier so rescaling is a one-line change.

## 30. Competition Rewards

> **Scope.** The preamble below was written for §30, §31 and §32 together, which
> were designed as one approved system. Only numbering and heading depth were
> normalized to match this document's conventions — **no rule was changed,
> reinterpreted or removed**.

This section defines the intended competition reward hierarchy, World Record lifecycle,
Worlds qualification system, and monthly Sheffield-style championship.

These are GAME DESIGN RULES.

Do NOT implement these systems merely because they are documented here.
Exact economy values, equipment probabilities, meet schedules, and some edge cases
remain TBD and must be approved before implementation.


### 30.1 Competition Reward Philosophy

> **⚠ Category 1 is superseded by section 33.** Competitions award **Competition
> Scale**, never Competition Number. Only category 1 changed; categories 2 to 5
> are unchanged and approved, and this subsection's core principle — that these
> rewards must not all share one calculation — is untouched.

Competitions provide multiple distinct reward categories:

1. **Competition Scale progression** (§33.7) — **[was "Competition Number
   progression"]**
2. Money
3. Equipment / item reward opportunities
4. Placement / prestige
5. World Record progression where eligible

These rewards must NOT all use the same calculation.

~~Competition Number represents the strength the player demonstrated.~~
**[SUPERSEDED]** — that is now the definition of **Competition Scale**. Under
section 33: **Competition Number** is the strength the player **trained**;
**Competition Scale** is the strength the player **demonstrated**.

Money and equipment should reward competitive success, placement, meet size,
and overall meet performance.

World Records and Sheffield qualification are separate prestige/endgame systems.


---

### 30.2 Competition Number Rewards — ⚠ SUPERSEDED BY SECTION 33

> **⚠ THIS ENTIRE SUBSECTION IS OBSOLETE AS A CN RULE**
>
> **Meets do not award Competition Number.** Section 33.3 is authoritative. Every
> statement below that attaches CN to a meet attempt is superseded.
>
> It is **retained rather than deleted** because it is the clearest written record
> of the previous model, and because three of its rules survive the change intact
> and are called out in place below:
>
> | Rule | Fate |
> |---|---|
> | All 9 attempts contribute individually toward **CN** | **superseded** — they contribute toward **Competition Scale** instead, and only the heaviest success counts |
> | Successful attempts receive full intensity-based EV | **superseded as a meet rule** |
> | `FailureCredit = 0.20` | **superseded** — zero (§33.6) |
> | 3/3 yields more progression than 1/3 | **superseded** — Scale is a maximum, so 3/3 and 1/3 at the same heaviest weight are worth exactly the same |
> | No flat CN bonus for going 3/3 | **survives** — and now trivially, since there is no CN at all |
> | Placement does not multiply progression | **survives, and extends to Scale** |
> | Player count does not multiply progression | **survives, and extends to Scale** |
>
> The old model rewarded **consistency across attempts**; the new model rewards
> **the single best attempt**. That is the source of the open strategy question in
> §33.11.

~~All three attempts on Squat, Bench, and Deadlift contribute individually toward
Competition Number progression.~~ **[SUPERSEDED]**

~~A full meet therefore contains up to 9 progression-producing attempts:~~
**[SUPERSEDED]** — a meet contains up to 9 **Scale-eligible** attempts, of which
only the heaviest success per lift has any effect (§33.7).

- Squat Attempt 1
- Squat Attempt 2
- Squat Attempt 3
- Bench Attempt 1
- Bench Attempt 2
- Bench Attempt 3
- Deadlift Attempt 1
- Deadlift Attempt 2
- Deadlift Attempt 3

~~Successful attempts receive their full intensity-based EV.~~ **[SUPERSEDED]**

~~Failed attempts receive the currently frozen failure credit:~~

~~FailureCredit = 0.20~~

> **[OBSOLETE — zero, per §33.6.]** The code constant
> `ProgressionConfig.FailureCredit = 0.20` has been removed (§33.12 step 2).

~~Therefore, a player who successfully completes 3/3 attempts on a lift will generally
receive more progression than a player who completes only 1/3 at comparable intensities.~~
**[SUPERSEDED]** — see the fate table above.

However, attempt difficulty still matters.

**A player must not receive a flat CN bonus simply for going 3/3.** *(Survives.)*

~~Higher-intensity successful attempts should naturally produce greater progression through
the existing EV system.~~ **[SUPERSEDED as a meet rule]** — no meet attempt
produces CN at any intensity.

~~Competition Number progression remains governed by:~~ **[SUPERSEDED — this is
the governing list for TRAINING-driven CN, not for meets]**

- Attempt intensity
- Success/failure
- Raw EV
- Competition Budget
- Progression Percentage
- Hill soft-cap
- CompetitionNumberReward

> **The pipeline above is still correct; only its trigger moved** — see §33.9 and
> §34.2. **Three entries do not carry over**, because station training is
> time-based rather than attempt-based (§34.4):
>
> - **Attempt intensity** -- there is no attempt. The station's analogue is the
>   per-lift diminishing-efficiency function `H(t)`.
> - **Success/failure** -- an undefined concept for training, and deliberately so
>   (§33.9). Nothing is passed or failed at a station.
> - **Competition Budget** -- **[TBD]** (§29.9, §34.13 item 7).
>
> **Raw EV, Progression Percentage, the Hill soft cap and `CompetitionNumberReward`
> all carry over unchanged.** That is the half of the pipeline worth keeping.

**Placement does NOT directly multiply Competition Number progression.**

**Player count does NOT directly multiply Competition Number progression.**

This prevents players from gaining additional permanent strength merely because they
entered a weak field or a large field.

> **Both rules SURVIVE and extend to Competition Scale**: Scale is set by the
> weight on the bar and nothing else, so a weak or large field changes a player's
> money and prestige but never their proven strength (§33.7).


---

### 30.3 Money / Prize Pot

Competition money rewards should use a meet-level Prize Pot.

The Prize Pot increases based on the number of legitimate participating players.

Conceptually:

Prize Pot =
Base Meet Pot
+ Player Count Contribution

Higher-tier meets may have larger base pots and/or stronger player-count scaling.

Exact values are TBD.

Placement determines how the Prize Pot is distributed.

Higher placement receives a larger share.

First place should receive the largest reward.

Money may also include smaller performance-based bonuses.

Examples may include:

- 9/9 performance
- exceptional total
- record performance
- other approved meet accomplishments

However, placement should remain a major component of competition money rewards.


#### Qualified Player Count

Not every player who joins a server should increase the Prize Pot.

Only legitimate meet participants should count.

A player must satisfy server-authoritative participation requirements before they
contribute toward the Prize Pot.

This exists to prevent alternate-account / fake-player Prize Pot inflation.

Exact qualification requirements are TBD.


---

### 30.4 Equipment / Item Rewards

Competitions may provide opportunities to receive lift-improvement equipment.

Examples include:

- Knee Sleeves
- Wrist Wraps
- Belt

Equipment should NOT roll independently after every successful attempt.

Instead, equipment rewards should primarily occur at the end of the competition.

Equipment reward chance and/or reward quality may scale from:

- Placement
- Overall meet performance
- Successful attempts
- Meet tier
- Other approved competitive accomplishments

Exact item pools, rarity tiers, probabilities, and equipment effects are TBD.

> **DECIDED (user, 2026-11-06, §35.12):** normal stat gear comes **from crates only**, not as a meet reward. Meets drop only
> DripStones and the super-rare suits, at the end of the meet, as above.

Going 9/9 should generally be more rewarding than performing poorly, but players should
not be encouraged to intentionally choose trivial attempts merely to farm item rolls.

Placement should meaningfully improve competition rewards.


---

### 30.5 Gym record bonus (user, 2026-10-27)

Beating a **gym record** (§31.6) at a meet earns a **money bonus**, one of the
"record performance" bonuses §30.3 already allows. It gives the chalk wall a purpose
and players a reason to enter meets.

- **Where:** Local, National and Worlds meets. At Worlds, a lift that is **also a
  World Record** earns the World Record reward **instead**, not both.
- **Only for taking a record someone else holds.** The first record in an empty spot
  (a "?" cell) puts the lifter's name on the wall but pays **no bonus**; otherwise
  every empty class would hand out free bonuses early on, and lifters would move to
  empty classes to collect them.
- **Not for beating yourself over and over.** Breaking your **own** record still
  updates the wall but pays a smaller bonus or none (exact rule TBD with the
  economy), so a holder cannot add 2.5 kg at every meet for a bonus each time.
- **One bonus per lift.** Because the wall's Total is the sum of each best, beating
  a lift record often beats the Total record too; that counts as **one** bonus, not two.
- **Solo meets do not count for the wall at all** (user, 2026-10-27, §29.10), so
  they never pay this bonus and it cannot be farmed alone on an empty server.
- **Amounts are TBD** with the money system; a bigger meet may pay a bigger bonus.
- **Server-decided.** The server decides whether a lift beat a record, from its own
  meet result; the client never reports it.

### 30.6 The money system — first build (user, 2026-10-30, picked from options)

> **[CHANGED BY THE USER, 2026-11-23]: the meet pay below (prize pot, finishing 25, 9/9 50, records 150 / 40) is
> REPLACED by §41.4** (finishing 500, 9/9 200, place 200 / 130 / 70, one gym record bonus 100, all times the level).

- **One currency first: COINS.** Earned at official meets. The deadlift-typing
  **cosmetic currency** (§34.9) stays a separate, later step, so a player-skill
  reward can never buy anything that adds strength.
- **Where coins come from (first build):** official meets only (the ones that
  reward: at least 2 real players, §29.10). Solo / Mock Meets pay **nothing**.
  **[CHANGED BY THE USER, 2026-11-01]:** a meet with **1 real player** and
  computer lifters pays the finishing and 9/9 coins only (§37.2).
  - **Prize pot** (§30.3): a base pot plus an amount per **qualified** lifter, a
    lifter who took at least one attempt (withdrawing before the first lift does
    not count, so empty sign-ups cannot grow the pot). It is split by **place**
    among lifters with a total: 1st the most.
  - **Finishing bonus:** every lifter who ends the meet **with a total** gets a
    small amount, so a newcomer in a strong meet still earns something.
  - **9/9 bonus:** all nine attempts good.
  - **Gym record bonus** (§30.5): taking a record **someone else holds** pays the
    full bonus; beating **your own** record pays a **small bonus** (user's choice,
    about a quarter); an empty spot pays none; one bonus per lift (a Total record
    broken by the same lift is not paid again).
- **[CHANGED BY THE USER, 2026-11-06: gear is no longer sold. Crates are the only way to get it, §35.12.]**
- **What coins buy first:** **cosmetic gear in the Shop** (belts, knee sleeves,
  wrist wraps, singlets in colours and designs; **appearance only**, no lifting
  stats). Equipment with real stats (§30.4, §19) stays undecided. No entry fees yet.
- **Server-decided.** Coins live in the player's save; only the server adds or
  spends them, after checking (a purchase checks the price, the coins and that the
  item is not owned yet). The client only asks and shows.

**[PROVISIONAL] starting amounts** (one config table, changed freely):

| What | Coins |
|---|---|
| Local prize pot | 100 + 50 per qualified lifter |
| Pot split by place (lifters with a total) | 1st 50%, 2nd 30%, 3rd 20% (with only 2: 60% / 40%) |
| Finishing with a total | 25 |
| 9/9 | 50 |
| Taking someone else's gym record | 150 per lift |
| Beating your own gym record | 40 per lift |
| Shop gear prices | about 150 to 1,500 |

Example, a 4-lifter Local meet: pot 300 -> 150 / 90 / 60, plus 25 each for a
total; a winner who also went 9/9 and took a squat record earns 150 + 25 + 50 +
150 = 375.

**Build order:** (1) coins in the save (a new save version) with the server's
add and spend rules; (2) coins on screen (a coin counter, "+150 COINS" pop-ups,
the STATS screen); (3) meets pay (prize pot, finishing, 9/9, record bonus) and the
results screen lists what each lifter earned; (4) the Shop: a catalogue of
cosmetic gear and prices, buying at the counter, owned items saved; (5) wearing
the gear (Blender models of each item on the avatar).

> **(1) built (2026-10-30), save version 12.** Every player has a coin wallet:
> their coins, plus every coin ever earned and spent. Everyone starts at **0**
> (nothing earned coins before). Coins are **whole numbers**; only two server
> rules change them: **add** (a payout) and **spend** (a purchase, refused when
> the player cannot afford it, never below 0). A fraction, a negative or a
> ridiculous amount is refused, never saved. Nothing pays coins yet: meets start
> paying in step 3.
>
> **(2) built (2026-10-30): coins on screen.** A **COINS badge** on the left edge
> above the STATS tab shows a gold coin and the balance ("1,250"), counting up or
> down when it changes. Every change gets a **pop-up** beside it that rises and
> fades: "+150 COINS" in green (or "-200 COINS" in red) with what it was for
> under it ("1ST PLACE", "SHOP: RED BELT"); several in a row come one after
> another. The **STATS** screen shows the coins under the bodyweight. Display
> only: the server keeps the balance and the client can never change it.
>
> **(3) built (2026-10-30): official Local meets pay.** At the end of a meet that
> rewards, each lifter gets their share of the prize pot by place, the finishing
> bonus and the 9/9 bonus, with the amounts in the table above; each shows as its
> own pop-up, and the meet's result screen lists the coins earned. A lifter counts
> toward the pot once they have **started a lift** (pressed LIFT), so AFK sign-ups
> add nothing. The **gym record bonus** is paid right after the record is saved
> (150 for taking someone else's record, 40 for your own, nothing for an empty
> spot, one per lift). A bomb-out or withdrawal earns nothing. Solo / Mock Meets
> pay nothing.
>
> **(4) built (2026-10-30): the Shop, save version 13.** Hold **E at the Shop's
> counter** ("Browse the shop") to open the menu: tabs for **BELTS, KNEE SLEEVES,
> WRIST WRAPS, SINGLETS**, your coins at the top, and a card per item with a 3D
> preview of the gear model in its colours, its name and price. **BUY, then
> CONFIRM** (two presses, so nothing is bought by accident); owned items say
> OWNED, and BUY is greyed out when you cannot afford it. The first catalogue
> (`ShopConfig`, prices [PROVISIONAL]): 5 belts (500 to 900), 4 knee sleeves (300
> to 400), 4 wrist wraps (150 to 250) and 4 singlets (800 to 1,500), in many
> colours, every logo CENTRAL. What a player owns is saved (account-wide). The
> server checks every purchase: a real item, its own price, enough coins, not
> owned yet, and the player at the counter; the coins and the item change
> together. Walking away closes the menu. Owned gear is for looks only and is
> **not worn yet**: wearing it is step 5.

**Step (5), wearing the gear — plan (user, 2026-10-30, picked from options):**

- **All four kinds are 3D Blender models on the avatar**, singlets too (user's
  choice over a shirt-and-pants texture): a lever belt round the waist, a knee
  sleeve on each knee, a wrist wrap on each wrist, and a one-piece singlet over
  the torso and upper legs (in pieces that move with the body). Each item is
  the worn model in that item's colours (the same part names as the Shop
  previews, so `ShopConfig` colours apply), every logo CENTRAL.
- **Always visible until taken off:** around the gym, at the racks and at meets.
- **Put on and take off anywhere, from a GEAR tab** on the left edge (next to
  STATS and TELEPORT) that opens **MY GEAR**: one slot each for belt, knee
  sleeves, wrist wraps and singlet, showing the owned items to pick from.
  **[CHANGED BY THE USER, 2026-10-30]:** this replaces the earlier idea of
  changing at the Lockers (§27 room list: "Lockers (change outfit, wear cosmetic
  gear, later)").
- **R15 bodies only**, like the lift animations: an R6 player can own and pick
  gear, but it is not drawn on them.
- **Server-decided:** what is worn is saved; the server checks the player owns
  an item before putting it on, and dresses the character on every spawn.
- **Performance:** each worn item is a few small coloured pieces with no
  collision and no shadow; a fully dressed player adds about 20 to 30 small
  parts. Measured with `PerformanceAudit` once built.

**Build order:** (5a) the four worn models in Blender, fitted to the R15 body,
`check_models` passing, previewed and approved by the user before upload;
(5b) what is worn saved (a new save version), the server dressing characters,
and the GEAR tab with MY GEAR.

> **(5a) built, waiting for the user's approval (2026-10-30):** the worn models
> fit the default R15 body (measured in Studio). Each piece is a snug rounded
> tube around one body part, and each moves with that part:
> - the **belt** goes round the waist over the singlet, buckle on the front;
> - each **knee sleeve** is two halves, one on the thigh and one on the shin,
>   that overlap at the knee, so the sleeve bends with the knee in a squat;
> - each **wrist wrap** has two wound layers over the wrist, with the loose end
>   and CENTRAL on the front;
> - the **singlet** is pieces on the chest, the hips and each thigh, with the
>   high neck, armholes, straps, trim, side panels and the chest badge.
>
> The pieces use the same colour pieces as the Shop items, so every catalogue
> colour applies. A fully dressed player wears 29 pieces (about 10,000
> triangles). Approved by the user (2026-10-30: "Looks good, go on").
>
> **(5b) built (2026-10-31), uploaded and tested in Studio:**
> - **MY GEAR:** a **GEAR** tab on the left edge (under TELEPORT), or the **Y**
>   key, opens MY GEAR. It has one row per slot (singlet, belt, knee sleeves,
>   wrist wraps): what you're wearing, a card for each item you own in that slot
>   (3D preview, name, **WEAR** or **WORN**), and **TAKE OFF**. An empty slot
>   says "Nothing yet. Buy one at the Shop."
> - **Saved:** what you wear is saved (save version 14), one item per slot.
> - **Checked by the server:** you can only wear items you own, and only in
>   their own slot.
> - **Always visible:** your R15 character is dressed on every spawn and after
>   every change. Each piece is placed from your body's own joints (knee, wrist,
>   waist, hip, neck) and grows or shrinks with its body part, so it fits any
>   R15 body shape; if your avatar's size changes, the gear is re-fitted.
> - **Reworked look (2026-10-31, user's reference photos):** a chunky belt that
>   stands out from the singlet, with a big steel lever; knee sleeves that read
>   as one tube from the singlet's leg to mid-shin, still whole when the knee
>   bends; wrist wraps that cover the whole wrist.
> - **R6 avatars:** they keep their choices, but nothing is drawn (MY GEAR says
>   so).
>
> The worn models are drawn only once their upload is in the game
> (`WornGearConfig.AssetId`). Until then, choices are saved and MY GEAR says the
> gear will show once its models arrive.


---

## 31. World Record System

> **⚠ Changed by the user, 2026-10-27 (see §31.6, §32.4 and §32.5).**
> - **World Records start empty.** There are no preset World Records in game.
>   The first players to compete at Worlds set them; Worlds stays the only way
>   in (§31.1 unchanged).
> - **The configured records in `ReferenceRecordConfig` are no longer shown or
>   treated as "the World Record".** They are the fixed yardstick that
>   **Sheffield scores against** (§32.4), and they keep their existing jobs
>   (Record Percentage, Actual Record Proximity, §29).
> - The **player-set Official World Record** keeps everything else in §31 and
>   §32: the monthly freeze, the Pending race at Worlds, Sheffield
>   qualification by the highest Worlds total, ties, and the update after
>   Sheffield (§32.6). It is **no longer the Sheffield denominator**.


### 31.1 Worlds is the only World Record gateway

A player may ONLY establish or increase a Pending / Unofficial World Record through a
valid performance at a designated Worlds meet.

Performances from:

- Local meets
- Qualifying meets
- Training
- Normal competitions
- Debug systems
- Other non-Worlds activities

must NEVER update the Pending World Record leaderboard.

Even if a player lifts more than the current World Record outside Worlds, the World Record
leaderboard does not change.

Worlds is the exclusive gateway into the World Record system.


---

### 31.2 Total World Record determines Sheffield qualification

Sheffield qualification is based on TOTAL.

Individual Squat, Bench, and Deadlift World Records do NOT qualify a player for Sheffield.

Each weight class tracks a Total World Record.

The Total World Record must represent an actual meet total achieved by one player.

DO NOT calculate Total World Record by adding separate Squat, Bench, and Deadlift records
that may belong to different players.


---

### 31.3 Official World Record

Each weight class has an Official Total World Record.

The Official World Record is FROZEN throughout the active monthly cycle.

It does NOT immediately change when somebody exceeds it at Worlds.

Instead, qualifying performances enter the Pending / Unofficial World Record system.

The frozen Official World Record serves as the established standard for that monthly
cycle ~~and as the denominator for Sheffield scoring~~.

> **[CHANGED, user 2026-10-27]** It is no longer the Sheffield denominator; Sheffield
> scores against the configured records (§32.4). A class whose Official World Record
> is still empty simply has none yet: the first valid Worlds total sets it (§32.6
> treats an empty previous record as nothing to beat).


---

### 31.4 Pending / Unofficial World Record

During the monthly Worlds qualification window, players compete to establish the highest
Pending Total World Record in their weight class.

Example:

Official 83 kg Total WR = 800 kg

Worlds results:

Player A = 810 kg
Player B = 820 kg
Player C = 825 kg

Pending 83 kg WR becomes:

825 kg

The Official WR remains:

800 kg

until the monthly Sheffield cycle is completed.

If another player later totals 827.5 kg at a valid Worlds meet before the cutoff:

Pending WR = 827.5 kg

This creates an active monthly race between players in each weight class.


---

### 31.5 World Record ties

Multiple players may hold the same highest Pending Total World Record.

Example:

Player A = 825 kg
Player B = 825 kg

Both players are recognized as tied Pending WR holders.

Both qualify for Sheffield.

Do NOT resolve Sheffield qualification ties by:

- who achieved the result first
- bodyweight
- timestamp
- arbitrary player ID
- random selection

If multiple players legitimately share the highest qualifying Total, all tied players
qualify.


---

### 31.6 The two in-game record boards (user, 2026-10-27)

The game shows two separate record boards. They never feed each other.

| | **WORLD RECORD** board | **GYM RECORD** board (the hall's chalk records wall) |
|---|---|---|
| Starts | **empty** | empty ("?") |
| Set by | valid **Worlds** performances only (§31.1) | good lifts at **official multiplayer meets** only (Local, Nationals, Worlds; **never Solo meets**, user 2026-10-27; other eligibility details are decided with the meet system) |
| Shows | the player-set Official (and Pending) World Records per weight class | the best meet Squat, Bench, Deadlift per weight class, and **Total = the sum of those bests** (gym wall only) |
| Ties | §31.5 (all tied players share it) | the first lifter keeps it; a new record must be heavier |
| Scope | whole game, saved | whole game, saved |

The configured records in `ReferenceRecordConfig` appear on neither board. They are
the Sheffield yardstick (§32.4), not anyone's record.

A gym record is **not** a World Record and never counts towards one, and §31.2's rule
(a World Record total must be one real meet total) is unchanged by the gym wall's
sum-of-bests Total.

#### The gym record wall — first build (user, 2026-10-30, picked from options)

- **Which meets:** only **official** meets, the ones that reward (at least 2 real
  players, `LocalMeetConfig` reward minimum); Local now, Nationals and Worlds when
  they exist. Never the Solo / Mock Meet.
- **Any good lift counts, total or not** (user's choice): a good lift goes on
  the wall **right after the lift**, even if the lifter later bombs out or
  leaves. This is an exception for the wall only; §33.3b's "a bomb-out or
  leaving early saves nothing" still holds for CN, Scale and best Total.
- **The lifter's class** is the class they weighed in at for that meet.
- **Each lifter's official-meet bests** (per class: best squat, bench,
  deadlift) are kept in their own save, because the wall's Total is one
  lifter's three bests added up. These are separate from Competition Scale
  (Scale also counts Solo meets).
- **Announcements:** a new gym record shows on the lifter's platform screen
  ("NEW GYM RECORD!") and **everyone in the server** gets a short message
  (name, kg, lift, class). **Beating your own record is announced too** and
  updates the wall (its money bonus stays undecided, §30.5).
- **Build order:** (1) each lifter's bests in their save; (2) the shared gym
  records save (heavier only, so ties keep the first lifter; Studio uses a
  test board); (3) the chalk wall shows avatar, username and kg, every server
  re-reading about once a minute; (4) the meet: platform screen, facts strip
  ("GYM RECORD HOLDER"), the announcement. The §30.5 money bonus waits for the
  money system.

> **(1) built (2026-10-30), save version 11.** Every build keeps
> `officialMeetBest` (squat, bench, deadlift; 0 = none yet), starting empty for
> everyone (nothing before recorded which lifts were at official meets). The
> Local meet saves it right after each good lift when the meet rewards.
>
> **(2) built (2026-10-30): the shared gym records.** One saved set for the
> whole game (`GymRecords`, store `GymRecords`, one key for every class): per
> class the Squat, Bench, Deadlift and Total record with the holder and kg.
> When a good lift raises a lifter's official-meet best, the meet claims that
> lift and (once all three lifts have a best) their Total; a claim is saved
> only when it is **heavier** than the record, so a tie keeps the first
> lifter, and two servers can never lower a record. Every server reads the
> records again every 60 s. Studio uses a `Studio_` store or memory, never
> the live wall.
>
> **(3) built (2026-10-30): the chalk wall shows them.** Each cell of the
> hall's GYM RECORDS table shows the holder's Roblox headshot, username and
> kg, and changes as soon as a record falls (here, or within a minute from
> another server). An empty record still shows "?" and "—". In Studio the
> title reads "GYM RECORDS (STUDIO TEST)".
>
> **(4) built (2026-10-30): the announcements.** When a lift sets a gym record,
> **everyone in the server** gets a card at the top of the screen for 7 seconds
> ("NEW GYM RECORD": the name, the kg and lift, the class, and who held it
> before, "BEAT THEIR OWN ..." or "FIRST RECORD IN THIS CLASS"; a Total broken
> by the same lift on the line below) and a line in the chat. The lifter's
> platform screen puts "NEW GYM SQUAT RECORD!" first in its facts strip, and
> a lifter who already holds gym records in their class shows "GYM SQUAT
> RECORD HOLDER" (or "HOLDS 3 GYM RECORDS"). The first build of the gym record
> wall is complete; the §30.5 money bonus waits for the money system.
>
> **[CHANGED BY THE USER, 2026-10-30]: quieter news, and record attempts.** "Make
> sure the serverside announcements is on top and less visible ... I dont want
> players getting annoyed": the card is gone. Record news is **one short line of
> outlined text at the very top of the screen** (no box), coloured words for the
> name, the record and the kg, gone after a few seconds; at most 3 lines at once.
> While a player's own lift banner is up, the lines sit just below it. Example:
> "treylicious1 broke builderman's GYM RECORD: 190 KG SQUAT + 540 KG TOTAL
> (83 kg)". The chat line stays.
>
> **[DECIDED BY THE USER, 2026-11-18]: the meets' notices are lines up here too.** With a picture of the small boxed
> notice under the meet's title ("An admin started Nationals early: it starts in 31 seconds! ..."): "make any text that
> pops up here with this font, change it to a pop up on top the screen, like the regional, and gym record text ui pop
> up". Every notice a meet sends a player (Mock Meet and Local meet venues, Nationals: refusals, "starts in 30 seconds",
> ...) is now one white outlined line at the top, in the same place and look as the record news. One notice at a time (a
> newer one takes the older one's place); it stays 4 to 9 seconds, longer the longer it is to read. The boxed line is
> gone.
>
> **[DECIDED BY THE USER, 2026-11-18]: the side menus go on the lifter's turn, every platform.** "When someone is
> walking to the platform to lift, make sure the UI's disappear like the gear, teleport etc. and make sure keyboard
> players cant press a short cut-key to pop it up." From the walk out to the platform until the walk back is over, the
> side menus (ADMIN, MEETS, coins, STATS, TELEPORT, GEAR, EMOTES, and the shop, with any of their panels that was open)
> are hidden and their keys (M, C, T, Y, B) do nothing. Then they come back as they were. The meet's own screen (the
> scorecard, the turn's card) stays. At every meet with a walk out (Local, State, Nationals, lift-offs).
>
> **[DECIDED BY THE USER, 2026-11-18]: no EXIT button on a phone; bigger EXIT signs.** "Fix the exit button, mobile
> players can easily press it on accident. Just make the exit sign in the back bigger." On a phone (touch screen, no
> keyboard) the meet venues show **no EXIT bar** (top right of the venue screen) and, during a meet, **no LEAVE bar**
> (which withdraws the lifter): the way out is the venue's **EXIT sign and its prompt**. On a computer both stay as they
> were. The Mock Meet's private room keeps its LEAVE (it has no other way out). The EXIT signs are about twice the
> size: the Local meet halls' board over the doorway (now 19.6 x 8.4), the State arena's sign on the walkway (12 x 3.6,
> was 6 x 2.6, kept under the upper tier's railing), the Nationals sign on the concourse (13 x 5.4, was 6 x 2.6).
>
> **Record attempts** (user, same day: "if a player confirms a number and its a
> gym record/national record/world record. then it gets announced + a tiny
> option to tp to watch"): when a lifter at an official meet confirms a weight
> (or the timer picks it for them) that would beat a gym record in their class,
> everyone in the server gets a line "builderman is going for a GYM RECORD:
> 280 KG DEADLIFT (93 kg) at the local meet" with a small **WATCH** button that
> teleports the player into the venue (the same check as the TELEPORT menu). The
> Total counts when making the lift would push the lifter's official-meet bests
> in the class past the Total record. Once per attempt. No WATCH for the lifter
> or for players already at the meet. **An empty record spot is not announced**
> as an attempt (otherwise every opener in a new class would be), only beating
> an existing record. National and world records use the same lines when they
> exist (each record carries its level: GYM, NATIONAL, WORLD); only gym records
> exist now.
>
> **The platform during a record attempt** (user, same day: "it needs to be more
> visible when someone is going for a gym record, if someone were to tp to see who
> is lifting the gym record ... maby with a bigger sign at the top saying GYM
> RECORD ATTEMPT"): from the moment the weight is confirmed until the lift's
> result, a **big red "GYM RECORD ATTEMPT" sign floats above that platform's
> screen** (always facing the viewer, readable across the venue, its edge
> flashing), with what is tried under it ("30 KG SQUAT · RECORD 25 KG", "+ TOTAL"
> when the Total would fall too). The screen's fun-facts strip turns red with
> "GYM RECORD ATTEMPT!" first. The sign comes down at the result; a record that
> was set then shows as "NEW GYM ... RECORD!" in the facts.


---

## 32. Monthly Sheffield Championship


### 32.1 Monthly cycle

The intended high-level monthly lifecycle is:

Official WR Snapshot
        ↓
Worlds Qualification Window
        ↓
Players challenge Pending Total WRs
        ↓
Worlds cutoff
        ↓
Pending WRs freeze
        ↓
Highest Total holder(s) from each class qualify
        ↓
Sheffield Championship
        ↓
New Official WRs are established
        ↓
Next monthly cycle begins

The exact calendar dates/times are TBD.


---

### 32.2 Sheffield qualification

At the Worlds cutoff:

The player(s) holding the highest valid Pending Total WR in each eligible weight class
qualify for Sheffield.

Qualification is PLAYER-BASED and TOTAL-BASED.

Individual lift World Records do not independently grant qualification.

If multiple players are tied for the highest qualifying Total in a class, every tied
player qualifies.


---

### 32.3 Worlds cutoff

Once the monthly Worlds qualification window closes:

Pending WR leaderboards freeze for that cycle.

Additional Worlds results cannot modify that cycle's Sheffield qualification.

Players cannot enter after the cutoff and retroactively qualify for the already scheduled
Sheffield event.

A new qualification period begins only when the next monthly cycle begins.


---

### 32.4 Sheffield scoring baseline

> **⚠ CHANGED by the user, 2026-10-27. Sheffield scores against the configured
> records, not the player-set World Record.** The denominator is the class's
> **configured Total record** in `ReferenceRecordConfig` (the records the user set
> in this design):
>
> SheffieldPercent = SheffieldMeetTotal / ConfiguredClassTotalRecord × 100
>
> **Why** (agreed 2026-10-27): with a player-set denominator, a weight class with few
> players has a weak World Record, so its lifters could pass 100% easily and beat
> lifters from busy classes. The configured records are equally hard for every class,
> never move during the event, and exist even while the World Record board is empty.
> The rules below still apply word for word with "Official Total World Record"
> read as "configured class Total record": it is fixed for the whole event, and a
> player's own Worlds performance can never change it. The worked examples keep their
> arithmetic; only the source of the denominator changed.
>
> **Sheffield is hosted by admins** (user, 2026-10-27): it runs once enough players
> are competing at that level; the calendar in §32.1 stays TBD.

~~Sheffield uses the Official Total World Record that existed BEFORE the current monthly
Worlds qualification cycle.~~ **[CHANGED — see the note above.]**

This value is frozen for the entire Sheffield event.

A player's own Worlds qualification performance must NOT increase their Sheffield
denominator.

The denominator must not change during Sheffield.


#### Sheffield Score

For each competitor:

SheffieldRatio =
SheffieldMeetTotal / FrozenOfficialClassTotalWR

SheffieldPercent =
SheffieldRatio * 100

Example:

Frozen 59 kg Official Total WR = 700 kg

Player Sheffield Total = 721 kg

721 / 700 = 1.03

Sheffield Percent = 103%


Another competitor:

Frozen 120 kg Official Total WR = 1000 kg

Player Sheffield Total = 1020 kg

1020 / 1000 = 1.02

Sheffield Percent = 102%


The 59 kg competitor wins:

103% > 102%

even though the 120 kg competitor lifted more absolute weight.


---

### 32.5 Sheffield winner

The Sheffield winner is determined by who achieves the highest percentage relative to
their ~~frozen class Official Total World Record~~ **class's configured Total record
(§32.4, changed 2026-10-27)**.

Conceptually:

Winner =
MAX(
    SheffieldMeetTotal / ConfiguredClassTotalRecord
)

This allows lifters from different weight classes to compete against one another through
relative record performance rather than raw kilograms.


---

### 32.6 World Record update after Sheffield

Official World Records update AFTER Sheffield.

For each weight class:

NewOfficialWR =
MAX(
    PreviousOfficialWR,
    HighestValidWorldsPendingTotal,
    HighestValidSheffieldTotalForThatClass
)

A player performing worse at Sheffield must NOT erase a stronger valid Worlds result.

Example:

Previous Official WR = 800 kg

Worlds Pending WR = 825 kg

Sheffield Total = 815 kg

New Official WR = 825 kg


Example:

Previous Official WR = 800 kg

Worlds Pending WR = 825 kg

Sheffield Total = 832.5 kg

New Official WR = 832.5 kg


After the update, this value becomes the frozen Official WR for the next monthly cycle.


---

### 32.7 Authoritative weight class

World Record performances must belong to the player's legitimate meet weight class.

At authoritative meet entry / weigh-in, freeze:

- weighInKg
- meetClass
- meetBuild

World Record eligibility must use this frozen meet state.

Changing bodyweight or build state after meet entry must not move a result into another
weight class.


---

### 32.8 World Record data separation

There are multiple record/reference concepts in this game and they MUST remain separate.


#### Progression Reference

The frozen FitVersion progression reference used for Competition Number progression.

This must NOT change because players break World Records.


#### Official Player World Record

The frozen monthly Total WR established by player competition.

Used as the Sheffield scoring baseline for the appropriate cycle.


#### Pending / Unofficial World Record

The highest eligible Worlds Total achieved during the active monthly qualification
window.

Used for Sheffield qualification.


#### Live Historical Records

Historical player achievements / record history may be stored separately for prestige,
leaderboards, profiles, and event history.


NEVER automatically derive or modify ProgressionReferenceConfig from player World Records.


---

### 32.9 Sheffield rewards

Sheffield should be one of the highest-value competitive events in the game.

Potential reward categories include:

- Very large money rewards
- Rare / exclusive equipment
- Exclusive cosmetics
- Titles
- Trophies
- Permanent championship history
- Prestige / profile recognition

Exact values and reward pools are TBD.

The Sheffield champion should receive exceptional rewards.

However, Sheffield should NOT provide an enormous permanent Competition Number multiplier
that causes the current champion to snowball uncontrollably into future championships.

> **Section 33 strengthens this rule rather than contradicting it.** Under section
> 33.3 no meet grants Competition Number at all, so the Sheffield CN multiplier is
> not merely "not enormous" — it is **zero**. Read this rule as a floor that has
> since been exceeded, never as permission for a small CN multiplier.
>
> Sheffield may of course still raise **Competition Scale** through its attempts,
> on exactly the same terms as any other eligible meet (§33.7), and all its money,
> equipment, cosmetic, title, trophy and prestige rewards are unaffected.


---

### 32.10 First-cycle bootstrap

The first monthly cycle requires an initial Official Total WR baseline for every eligible
weight class.

The exact bootstrap source has NOT yet been finalized.

Possible approaches include using a fixed developer-approved reference baseline.

DO NOT automatically assume or implement a bootstrap source until explicitly approved.


---

### 32.11 Implementation status

DESIGN DIRECTION FROZEN:

- Worlds is the only gateway for Pending WRs.
- Sheffield qualification uses Total WR only.
- Official WR stays frozen during the monthly cycle.
- Worlds creates/challenges Pending WRs.
- Highest Pending Total holder(s) per class qualify.
- Exact ties all qualify.
- Worlds qualification freezes at cutoff.
- Sheffield uses the PRE-CYCLE Official Total WR as its denominator.
- Sheffield winner is highest percentage above/relative to their class baseline.
- Official WR updates AFTER Sheffield.
- New Official WR preserves the strongest valid Worlds or Sheffield result.
- Player count scales normal competition Prize Pots.
- Placement scales money/equipment rewards.
- ~~CN progression remains based on individual attempt performance, not placement/player count.~~
  **[SUPERSEDED BY SECTION 33.3]** — meets do not advance CN at all. The rule's
  intent survives and transfers to **Competition Scale**: a Scale increase is
  based on the weight actually lifted, never on placement or player count (§33.7).
- Progression References and player World Records remain completely separate.
- **Competition Scale is a third separate quantity** and must never be used to
  construct an official Total (§33.8). Section 31.2's prohibition on summing
  separate lift records applies to Scale with full force, because three per-lift
  Scales may come from three different meets.

TBD / REQUIRES FUTURE DESIGN APPROVAL:

- Exact monthly schedule
- Exact Worlds eligibility requirements
- Exact Sheffield scheduling/hosting flow
- Initial first-cycle WR baselines
- Prize Pot formula
- Placement payout percentages
- Minimum participation requirement for Prize Pot contribution
- Equipment drop rates
- Equipment rarity tiers
- Equipment effects
- Sheffield reward amounts
- Record-history retention rules
- Handling disconnected/no-show Sheffield qualifiers
- Exact handling of 120+ record/scoring behavior

---

## 33. Competition Number and Competition Scale — REVISED PROGRESSION MODEL

> **This section is authoritative where it disagrees with sections 3, 12, 15, 28,
> 29 or 30.** Section 29's mathematics, its frozen Progression Reference table
> (§29.2b) and its weight-class rules (§29.11) are **not** superseded — only the
> question of *where Competition Number comes from*, and the addition of a second
> per-lift quantity.
>
> **§34 is authoritative over this section on the training channel.** This section
> established that training is where CN comes from and left *how much* open.
> §34 answers it, and also narrows the channel further than this section did:
> dailies and AFK-as-a-side-channel are gone too, and **gym-station training is the
> only CN source**. Where §33.9 and §34.2 differ, **§34 wins**.
>
> **Do NOT implement these systems merely because they are documented here.** The
> fate of the Competition Budget is still **[TBD]** and must be approved before
> implementation. (The Scale challenge curve and cap were approved and built on
> 2026-10-29, §33.4.) The starting Scale and the
> migration backfill are **decided and implemented** (schema v4), and the training
> EV rates are now **[PROVISIONAL]** in §34.4. See §33.11 and §33.12.

The design principle in one line:

> **Training builds strength potential. Competition proves that strength.**

Under the previous model these were the same number, and meets were its largest
single source — a meet both demonstrated strength *and* created it. That made the
game's most dramatic moment into a progression faucet, and it meant a player's
capability number could rise without them ever having stood over a loaded bar and
made the lift.

The revised model separates the two.


### 33.1 The two quantities

**[FROZEN]**

| Quantity | What it is | How it changes | What it drives |
|---|---|---|---|
| **Competition Number (CN)** | the strength the character has **developed through training**, in kg | **gym-station training only** — §34.2 | **physical difficulty**, attempt selection, display, Progression Proximity |
| **Competition Scale** | the heaviest weight the character has **successfully proven in competition**, per lift, in kg | a successful eligible meet attempt, and nothing else | the **Scale challenge modifier** (§33.4) |

Both are **per lift**: Squat, Bench and Deadlift each have their own CN and their
own Scale.

They answer two different questions:

```
Competition Number   "what can this lifter do?"        <- training answers this
Competition Scale    "what has this lifter done?"      <- competition answers this
```

**[FROZEN] Scale is never a cap on CN, and CN is never a cap on Scale.** They move
independently. A player may train CN far above their Scale — that is the normal
state of a lifter who has been training and has not yet competed — and the gap is
not a defect to be corrected.

> **Reading note.** CN and Scale are the *second* and *third* quantities a reader
> must keep apart. §29.2 already distinguishes **Competition Number**, the
> **Progression Reference** and the **Real World Record**. Competition Scale is a
> fourth, separate thing, and in particular it is **not** a record: a record is a
> ranked, contested, Worlds-gated claim (§31), while a Scale is a private per-lift
> high-water mark that every player has.


### 33.2 The training-to-competition loop

```
      TRAIN                          COMPETE
        |                               |
        v                               v
  Competition Number  ------------>  choose an attempt
  (trained capability)               (legal, CN-supported)
        |                               |
        | drives physical difficulty    | if the lift is GOOD
        |                               v
        |                        Competition Scale
        |                      (proven capability)
        |                               |
        |                               | drives the Scale
        |                               | challenge modifier
        +-------------> MEET <-----------+
                      challenge
```

The intended player experience:

- **Training is how you get stronger.** It is the only thing that raises CN, and
  CN is what makes the bar easier to handle. A player who wants a heavier squat
  trains squats.
- **Competing is how you prove it.** A meet converts trained capability into
  demonstrated capability. Nothing about competing makes the character stronger.
- **The first attempt at a new weight is the hard one.** A weight far above
  anything the lifter has proven carries the Scale challenge modifier on top of
  its physical difficulty. Once proven, it stops being unfamiliar territory.
- **Nothing is gated behind grinding.** A lifter who has trained a 200 kg squat
  may walk into a meet and attempt 200 kg on their first ever attempt (§33.5).


### 33.3 Meets never increase Competition Number

> **⚠ CHANGED BY THE USER, 2026-10-29 — see §33.3b.** Meets **against other
> players** may now raise Competition Number, within a weekly per-lift limit.
> Everything below still holds for the **solo** Mock Meet and for every prohibited
> source except the one §33.3b allows. Kept for its reasoning: the farming risk it
> describes is exactly what §33.3b's limits answer.

**[FROZEN]** A meet **never** increases Competition Number — not during it, not
on completion, and not as a reward for placing, winning, qualifying or setting a
record.

This covers every meet type without exception: Solo, Qualifying, Local, Nationals,
Worlds and the monthly Sheffield Championship.

Specifically prohibited:

- CN for a successful attempt
- CN for a failed attempt
- CN for a completed meet, a total, or going 9/9
- CN for placement, victory, meet size or field strength
- CN for a World Record, a Pending WR, or a Sheffield win
- a CN **multiplier** awarded by any of the above

**Why this rule is absolute.** A partial version of it would be unenforceable. If
any competition outcome advanced CN even slightly, then CN would again become
farmable by competing, the Competition Budget would have to return to throttle it,
and the distinction this section exists to create would blur back into the model it
replaced. The rule is easier to hold at zero than at "small".

**What meets still award:** Competition Scale (§33.7), technique progression,
placement, prestige and career history, currency and the prize pot, equipment and
item chances, titles, cosmetics, Nationals and Worlds qualification, and World
Record eligibility where §31 permits. Sections 30, 31 and 32 remain authoritative
for all of those.

> Supersedes: §29.5 attempt rows, §29.6 meet share, §29.10 CN parity row, §30.1
> category 1, §30.2 in full, §32.11's CN bullet.


### 33.3b Meet CN raises against other players — [APPROVED] (user, 2026-10-29)

**The user's design:** a lifter who makes a big lift at a meet against other
players — say 125% of their Competition Number, to beat an opponent — should have
their CN go up to that weight. Big risks get big rewards, but a lifter who is simply
very good at the minigames must not be able to keep stepping CN up with small,
repeated raises.

| Rule | Decision |
|---|---|
| Which meets | **Only meets against other players** (Local, Nationals, Worlds, Sheffield and any later multi-player meet). The **solo Mock Meet never raises CN**; it only raises Competition Scale (§33.7) |
| What a good lift does | **[ADDED BY THE USER, 2026-11-06: a lift over 125% of CN raises no CN and costs no allowance; it pays coins instead, §37.5 "Over the limit".]** A **good** lift above the lift's current CN raises CN **all the way to the weight lifted** (200 kg CN and a good 250 kg lift: CN 250 kg). A failed lift does nothing (§33.6). CN never goes down |
| ~~The weekly limit~~ | ~~at most +25% per lift per week~~ **[CHANGED BY THE USER, 2026-10-29: daily instead of weekly, "so players can have a NEED to play the game"; a weekly limit lets a once-a-week player gain as much as a daily one]** |
| The daily allowance | **[CHANGED BY THE USER, 2026-11-01: a day is now worth 2× a full day of gym training for that lift, half in a meet with only one real player; see §37.1. The rest of this row still holds.]** Each lift's allowance **refills +4% of its CN per day** and **stacks for up to 3 days** (at most +12% waiting). One maximum-risk lift can use all that is waiting; several small raises add up to the same. Missing a day is not wasted; more than 3 days off is. **[PROVISIONAL]** values (user picked from options, 2026-10-29) |
| Near the world record | The daily allowance **gets smaller the closer the lift's CN is to the weight class's world-record level** (the Progression Reference, §29.4), **on the same curve training uses** (user, 2026-10-29): one day is worth `4% x Hill(PP)` (§29.3), so about +4% far from the reference, +2% at 0.75 of it, under +1% at the reference, never zero. The unlimited class (120+ kg) has no reference, so meets never raise its CN, as training never does |
| Refill | **Smoothly all day** (user, 2026-10-29): one day's worth every 24 hours, offline too, no reset time. Stored as days saved up (0 to 3); what a day is worth uses the lift's CN **at the time it is used** |
| When it is used up | **Meet raises stop** for that lift until it refills (no tapering). A raise that would pass what is left is cut to what is left |
| What a miss costs | A **missed** attempt above the lift's CN **uses the allowance it would have used had it been good** (cut to what is left), even though CN does not rise (user, 2026-10-29). A miss at or below CN costs nothing. A Mock Meet raises no CN, so this applies to meets against other players only |
| Bomb-out | A meet where any lift has **no good attempt** has **no total**, like a real meet, and **saves nothing**: no CN raise, no Competition Scale, no placing or money. Misses in it still use the allowance. **This applies to the Mock Meet too** (user, 2026-10-29), where leaving before the meet ends also means no total. So raises are applied **when the meet ends**, not after each lift |
| ~~Where the allowance lives~~ | ~~The Competition Budget (§29.9), reused for this~~ **[CHANGED BY THE USER, 2026-10-29]:** **one allowance per lift in each weight-class build**, kept and restored with the build like its CN. A build entered for the first time **copies the allowance of the lighter build it copies its kilograms from**, so moving up never hands out a fresh one. The old account-wide Competition Budget was removed in save version 10 |
| In what order a meet is settled | Each lift's attempts **in the order they were taken**: a good lift above what is raised so far uses what its raise costs; a miss above it uses what it would have cost. All measured against the CN at the weigh-in |
| Which meets reward | A meet that **started with at least 2 lifters** (`LocalMeetConfig.RewardMinimumLifters`). A **win** is 1st place in such a meet with a total. In Studio a one-lifter meet counts too, so it can be tested alone |
| Training | **Unchanged.** Gym training stays a CN source with its own 4.00 EV daily cap and per-lift efficiency (§34); the two do not share a limit |

**Why this answers maximum-risk play (§33.11 item 1):** a failed attempt now costs
something. A miss far above CN burns the allowance a success would have earned, and
a bomb-out throws away the whole meet, so a safe opener comes first and the gamble
belongs on attempts 2 and 3. Big jumps are still possible for a lifter who saves up
three days and makes the lift.

> **Built (2026-10-29), Local meet step 2, save version 9.** The allowance
> (`MeetCnAllowance`, `ProgressionConfig.MeetCnAllowance`), the per-build data,
> the Local meet's settlement and `career.localWins`. The three points once left
> "to decide when built" are decided in the table above (curve, refill, where it
> lives). The Mock Meet saves only with a total since dda82af.

### 33.4 The two difficulty roles

**[FROZEN] Physical difficulty is unchanged.** It still divides by Competition
Number, exactly as sections 3, 14 and 29 specify, and exactly as
`DifficultyResolver` already implements:

```
Physical Difficulty = Attempt Weight / Competition Number
```

This is the single most important compatibility statement in this section. The
difficulty engine, the `IntensityConfig` curve and all four minigame phase
services keep their existing meaning. **Trained strength is still what makes the
bar manageable.**

**[FROZEN] Competition Scale adds a SEPARATE challenge modifier**, on top of
physical difficulty and never in place of it:

```
Scale Challenge Ratio = Attempt Weight / Competition Scale
```

Worked example:

```
Squat Competition Number = 200 kg
Squat Competition Scale  = 100 kg
Attempt                  = 200 kg

Physical Difficulty  ->  200 / 200 = 1.00   (a 100% attempt for this lifter)
Scale Challenge      ->  200 / 100 = 2.00   (twice anything they have proven)
```

The lifter is physically equal to the weight — their training says so — but they
have never demonstrated anything like it in competition, and the attempt carries a
modifier reflecting that.

**[FROZEN] constraints on the modifier**, whatever curve is eventually chosen:

- It must be **moderate**. It is a flavour of competitive pressure, not a second
  difficulty system. It must never dominate physical difficulty.
- It must be **capped**. An uncapped ratio is unbounded — a lifter with a very low
  Scale and a well-trained CN can produce a ratio of 5, 10 or more — and an
  unbounded modifier would make §33.5 meaningless in practice.
- It must **not** feed the `IntensityConfig` base-difficulty curve. That curve is
  anchored on 0.50 to 1.10 of CN and saturates near 100 past ~130%; routing a
  Scale ratio of 2.00 through it would read as "Near Maximum" regardless of the
  actual attempt and would destroy the difficulty signal.
- It must **never** make an attempt impossible. A player may always attempt what
  their CN and the legal attempt rules allow (§33.5).

**[APPROVED] The curve, the cap and the shape of its effect** (user, 2026-10-29,
checkpoint 6; the values are **[PROVISIONAL]** balance, the shape is decided):

| Question | Decision |
|---|---|
| What the modifier modifies | **Base difficulty**, as extra points added on the 0-100 scale AFTER the `IntensityConfig` curve (the `BaseDifficulty` modifier channel), so every phase of the lift feels it and the curve itself is never fed the ratio |
| The curve | **Linear**: 0 points at ratio 1.00, rising evenly to the cap at ratio **1.50** |
| The cap | **+10 points** (a 100% attempt is difficulty 65 and a 110% one 95, so +10 feels like about 3% more on the bar) |
| Behaviour at ratio <= 1.00, a weight at or below proven Scale | **Neutral**: no easing bonus |
| Behaviour when Scale is unproven (0) | **The full +10.** The first meet in a lift carries the most pressure; a finished meet sets the Scale and removes most of it from the next meet |
| Where it applies | **Meet attempts only** (the Mock Meet now, other meets later). Practice and training lifts never carry it |
| Shown to the player | **As its own line** on the attempt screen (for example "unproven weight +5"), and included in the displayed difficulty |
| Which Scale it reads during a meet | **The Scale proven BEFORE the meet, fixed for the whole meet** (user, 2026-10-29). Good lifts earlier in the same meet do not ease later attempts, because nothing is proven until the meet ends with a total (§33.3b). So a first meet carries the full +10 on every attempt |

Worked example, a proven Squat of 180 kg: 180 kg +0, 200 kg (1.11) about +2,
225 kg (1.25) +5, 270 kg or more (1.50+) +10.

> **Implementation note, not a design rule.** `DifficultyResolver.resolve` asserts
> its denominator is above zero, and the attempt flow rejects a non-positive
> Competition Number. Any modifier that divides by Scale needs the same guarantee,
> which is why the starting-Scale decision (§33.8) blocks this one.


### 33.5 Attempt eligibility — no Scale milestones

**[FROZEN]** A player may immediately attempt any weight supported by their
trained Competition Number and the existing legal attempt rules, **however far
above their Competition Scale it is**.

**[FROZEN] There are no intermediate Scale milestones.** The game must never
require a lifter to prove 110 kg, then 120 kg, then 130 kg on the way to 200 kg. A
player who has trained a 200 kg squat and never competed may open at, or work up
to, 200 kg in their first meet.

The rules that **do** bound an attempt are unchanged:

- the **legal attempt rules** of §15 and Group C — three attempts per lift, never
  below a weight already attempted, 2.5 kg minimum increments, a failed weight may
  be repeated
- the **attempt percentage bounds** applied server-side relative to Competition
  Number
- **physical difficulty**, which rises steeply past 100% of CN and is the real
  deterrent against absurd attempts

Scale is **not** on that list. It changes how hard an attempt feels, never whether
it is allowed.

**Why no milestones.** Milestones would turn proving strength into a grind, and
they would reintroduce exactly the treadmill this model is meant to avoid: because
raising Scale requires succeeding at or above current Scale, a milestone system
would force every lifter through a fixed ladder of high-intensity attempts
regardless of how strong they actually are. The design intent is that training is
the grind and competing is the payoff, not both.


### 33.6 Failed attempts earn nothing

**[FROZEN]** A failed attempt yields:

- **zero** progression EV
- **zero** Competition Number gain
- **no** Competition Scale increase

**[FROZEN] The old failure credit is removed.** `FailureCredit = 0.20` is
**[OBSOLETE]**. Players must not permanently progress merely for attempting and
failing a weight.

> **Implemented.** The code constant `ProgressionConfig.FailureCredit` has been
> **removed**, together with the dev-probe assertions that depended on it
> (§33.12 step 2). It was read by nothing in production, so no gameplay path
> changed.
>
> Previously affected text: §29.5 EV table, §29.15 recalibration list, §30.2.

**A consequence that needs attention, not a rule.** The previous model's safety
against reckless play came from failures being worth a constant fraction of
successes, which made the EV-per-budget ratio identical either way (§29.9). With
the credit at zero *and* Scale defined as a maximum (§33.7), a failed meet attempt
costs nothing but time, and only the single heaviest success matters. Both sides of
that balance have been removed. See §33.11, question 1 — **answered by §33.3b**
(user, 2026-10-29): misses above CN use the daily meet allowance, and a bomb-out
saves nothing.


### 33.7 Raising Competition Scale

**[FROZEN]**

```
New Scale = max(Old Scale, Heaviest Successful Eligible Meet Attempt)
```

Properties, all frozen:

- **Monotone.** Scale **never decreases**. A poor meet, a bomb-out, a bad day or a
  long absence leaves it exactly where it was. Proven strength stays proven.
- **Success only.** A failed attempt cannot raise it, at any weight (§33.6).
- **Heaviest only.** Only the single heaviest successful attempt is considered.
  Going 3/3 and going 1/3 give the identical Scale when the heaviest made lift is
  the same.
- **Per lift.** A squat raises the Squat Scale and touches nothing else.
- **Not multiplied by anything.** Placement, player count, field strength, meet
  tier and prestige do not scale a Scale increase. It is the weight that was on the
  bar, full stop. This extends the surviving rules of §30.2 to the new quantity.

**[FROZEN] Solo meets may raise Competition Scale.**

This preserves §29.10's frozen principle that basic strength progression is
**never population-gated**, and it preserves it for the same reason the original
rule gave: if Scale could only be raised in Official meets, waiting for other
players would become optimal and low-population servers would be punished.

**[FROZEN] Solo results cannot establish an official World Record.** Section 31 is
unchanged and remains the only authority on records: Worlds is the sole gateway for
Pending World Records, and Official records update only after Sheffield. A
solo-raised Scale is a private high-water mark with no record standing whatsoever.

> The two rules above are deliberately asymmetric, and the asymmetry is the point.
> Scale is **personal** — it describes one lifter's own history and needs no
> witnesses. A record is **contested** — it is a ranked claim against every other
> player and requires the full Worlds pipeline. One is not evidence for the other.

**[TBD] What "eligible" means precisely.** Solo and Official meets are in. Whether
the following count has not been decided: practice or warm-up modes, training
sessions styled as meets, meets abandoned or disconnected part-way, meets
subsequently voided for rule violations, and any future tutorial meet. The
principle to apply is that an eligible attempt is one taken under full competition
conditions and judged.

**DECIDED for the Mock Meet (user, 2026-10-28):** a **Mock Meet** is eligible~~, and
**a good lift counts even if the lifter leaves early** (Leave, dying, quitting):
each good lift raises that lift's Scale as soon as it is judged, like a real meet
where completed lifts stay on record~~. **[CHANGED BY THE USER, 2026-10-29, §33.3b]:**
Scale and the **best Total** are saved only when the meet ends **with a total**; a
bomb-out or leaving early (Leave, dying, quitting) saves nothing. The rest of the
list above stays **[TBD]**.


### 33.8 Competition Scale data rules

**[FROZEN] Scale is per lift**: three values, Squat, Bench and Deadlift.

**[FROZEN] Scale ultimately belongs to the weight-class build**, alongside
Competition Number. A Scale is a weight proven *by a particular build in a
particular class*, so it travels with that build. Section 29.11's build and
weight-class architecture governs it, and the `competitionNumber` field's existing
note about moving into a future `builds[classKey]` map applies equally to Scale.

> Until the Weight-Class Build Slot system exists, Scale — like CN — describes the
> player's only build. No `builds` map should be invented for it ahead of that
> system.

**[FROZEN] Competition Scale must NEVER be used to construct an official Total.**

Section 31.2 already prohibits calculating a Total World Record by adding separate
Squat, Bench and Deadlift records. That prohibition applies to Scale **with full
force and for exactly the reason it was written**: three per-lift Scales may have
been proven in three different meets, possibly months apart, possibly in different
weight classes, so summing them produces precisely the fictional total §31.2
forbids. An official Total must represent one lifter's three best lifts **in a
single meet**, which is what `MeetTotal` computes from a meet's own attempt
history.

A player-facing "Proven Total" display, if one is ever wanted, is a **cosmetic
curiosity** and must be labelled clearly enough that it can never be mistaken for a
competition total or a record. **[TBD]** whether to have one at all.

#### The stored representation — DECIDED AND IMPLEMENTED

**[FROZEN] A Scale is a weight number only.** One number per lift, in kilograms.
No meet, class, date or other proof metadata is stored. If a future feature wants
to show a player *where* a Scale came from, that is a separate record and a
separate decision; it is not needed to satisfy §33.7.

**[FROZEN] UNPROVEN is stored as `0`.** A lift that has never been successfully
made in an eligible meet holds exactly `0`, exposed as
`PlayerProfileSchema.UNPROVEN_SCALE`.

`0` is safe as a sentinel because a Scale is a weight that was actually loaded on
a bar and lifted, and 0 kg is not a liftable weight, so it can never collide with
a legitimate value. Any value above `0` is a real achievement.

A sentinel is used rather than an absent field because a DataStore stores JSON and
a Lua table cannot hold a nil value — `{ Squat = nil }` *is* `{}`. After a save and
load, "absent" and "never written" are indistinguishable, so a fixed-shape record
with an explicit `0` is the only representation that survives the round trip.

> **`0` IS NOT A PROVEN 0 KG LIFT, AND IT IS NOT 25 KG.** §33.4 may eventually
> have the Scale challenge modifier substitute 25 kg when no Scale exists. That
> substitution would belong to the calculation and **must never be written back to
> storage** — writing it would fabricate a successful meet attempt. A fallback is
> not an achievement, not a record, and not a persisted Scale.

**[FROZEN] New players and migrated v3 players both start UNPROVEN.**

| | Competition Number | Competition Scale |
|---|---|---|
| **New lifter** | 25 kg per lift, from `StartingValuesConfig` | `0` — unproven |
| **Migrated v3 lifter** | whatever they trained, preserved exactly | `0` — unproven |

A migrating player's Scale is **never** inferred from their Competition Number.
Someone who trained a 182.5 kg squat and never competed has proven nothing, and
copying the trained number would hand them an achievement they did not earn and
silently remove a mechanic from their account. No profile in the DataStore
contains a record of a successful meet attempt, because no meet system has ever
existed, so there is no data from which a Scale could honestly be derived.

#### Class scoping is DEFERRED, and that deferral has a deadline

> **✅ DECIDED (user, 2026-10-28): §29.11 "Weight-class builds".** One build per
> class; Competition Number and Scale move into `builds[classKey]` together,
> keyed by the class label, with a best Total beside them. The text below is the
> reasoning that led there, kept for the record.

**[FROZEN] Competition Scale is stored flat today, mirroring Competition Number**,
because the Weight-Class Build Slot system does not exist and §33.8 above forbids
inventing a `builds` map ahead of it. The two fields sit together under one note in
the schema and migrate into `builds[classKey]` together or not at all.

Keying Scale by weight class while CN stays flat was considered and **rejected**:
it would give the profile two different answers to "which build is this", and the
only class key derivable today is the player's *current* bodyweight class, whereas
§29.11 makes the authoritative class for a meet the **weigh-in snapshot**. Writing
under the wrong key would be a silent, permanent error.

> **⚠ CLASS SCOPING MUST EXIST BEFORE ANY MEET AWARDS SCALE**
>
> The flat shape does not *enforce* the rule that a Scale proven in one class is
> not proof in another. That confusion is **unreachable today**, because nothing
> writes Scale at all — but it becomes reachable the moment meets can raise it.
>
> **§33.12 step 7 is blocked on this.** The meet wiring must key the raise off the
> meet's weigh-in snapshot (§29.11), never off current bodyweight, and the
> weight-class build system must exist by then. This is a hard prerequisite, not a
> preference.

> **Implemented in schema version 4.** See §33.12 step 3. **Class scoping
> implemented in schema version 6** (2026-10-28): `migrations[5]` moved the flat
> Competition Number and Scale, unchanged, into `builds[classKey]` for the class of
> the current bodyweight, and removed the flat fields.


### 33.9 Where Competition Number now comes from

> **✅ ANSWERED IN FULL BY SECTION 34. Read §34 for the live rules; this subsection
> is now the bridge to it.** The two things it left open are both settled:
>
> | This section said | §34 says |
> |---|---|
> | Training is the **primary** CN source; dailies and AFK remain sources on their existing terms | Gym-station training is the **only** CN source. Dailies, logins and purchases award **none** (§34.2) |
> | The training EV rates are **[TBD]** and no value exists | `BaseRate` 1.00 EV/hour under `H(t)`, capped at 4.00 EV/day account-wide -- **[PROVISIONAL]** (§34.4) |

**[FROZEN] Training is the source of Competition Number.** Section 12's training
matrix is unchanged and still correct — Competition Squat builds the Squat CN,
Competition Bench builds the Bench CN, Competition Deadlift builds the Deadlift
CN, and the variations build technique stats.

**[FINAL] It is the *only* source**, and it is delivered by Auto-Train at an
eligible gym training station on one manually selected lift (§34.2, §34.3).

**[PROVISIONAL] The training EV rates now exist** — §34.4. They are balancing
candidates, not validated balance, and must be implemented as named configurable
constants.

#### The existing reward engine is reusable — for training, not for meets

**The `CompetitionNumberReward` engine does not need to be replaced.** It was built
to take an authoritative EV value and knows nothing about meets, attempts, success
or failure — converting an event into EV was deliberately left to the caller. That
decision is what makes it survive this change untouched.

Reusable **as-is**, with no modification:

| Component | Why it carries over |
|---|---|
| `ProgressionReferenceConfig` — the 21 frozen literals, FitVersion 1 (§29.2b) | A progression-normalization table. Never had anything to do with meets. |
| `PP = CN / ProgressionReference` (§29.2) | CN is still trained capability and PP is still its normalization against the class reference. Unchanged in meaning. |
| `Hill(PP) = 1 / (1 + (PP / 0.75)^5)` (§29.3) | A soft cap on trained progression. Unchanged. |
| R2 reference normalization (§29.4) | Reference-independent and source-independent. Every class still progresses at the same PP rate. |
| `dCN = Reference x BaseProgressRate x EV x Hill(PP)` (§29.3) | The arithmetic is correct; only the EV **producer** changes. |
| RP Preservation on class change (§29.11) | Untouched. |

What is actually needed is **a training event to EV converter** — the training-side
equivalent of the meet-attempt converter that was never built.

> **Implemented in checkpoint 5B.5 — see §34.12, "The training progression
> award".** The write lives on `PlayerDataService` as
> `awardTrainingProgression(player, lift, elapsedSeconds)`. It takes observed
> station **seconds**, not EV and not kilograms, and derives both itself. The
> earlier reserved name `awardProgression(player, lift, effectiveEV)` was
> **not** built: accepting EV from a caller would let it skip `H(t)` and the
> daily allowance.

Two inputs did **not** carry over cleanly. One is now resolved:

- **Success / failure -- RESOLVED, and the answer is that there is no such notion.**
  Station training is **time-based** (§34.4): an hour at the station yields
  `BaseRate x H(t)` EV and there is nothing to pass or fail. A failed *training
  set* is not a concept this design has, and none should be invented. Success and
  failure belong to **meets**, where failure earns zero (§33.6, §34.8).
- **Competition Budget -- RESOLVED FOR TRAINING: station EV bypasses it.**
  Approved as checkpoint 5B.5 decision A (§34.12). Training neither spends the
  three per-lift pools nor is scaled by them; the 4.00 EV daily allowance is its
  only throttle. The `CompetitionNumberReward` engine gained a budget-free
  entry point, `calculateTrainingAward`, for this; the budgeted `calculate` is
  unchanged. **The fate of the budget itself is still [TBD]** (§29.9, §33.10,
  §34.13 item 7) — this decision says only that training does not use it.

**[FROZEN] `BaseProgressRate` remains a single configurable constant** (§29.15),
so rescaling stays a one-line change. **It has been re-solved** against the
single-channel model: candidate **0.01113418**, **[PROVISIONAL]** (§34.11).


### 33.10 What this leaves unresolved in section 29

Three section 29 systems are left without a settled role. Each is marked in place;
collected here so the list is in one spot.

| System | Where | Status |
|---|---|---|
| **The three Competition Budgets** | §29.9 | **[TBD]** — the system exists to throttle meet-derived CN and now throttles nothing. Rehome to training, repoint at Scale, or retire. Note that the consumption rule "proportional to the CN actually awarded" does **not** survive being repointed at Scale, because a Scale increase is a kilogram jump and not an EV amount. The pools are already persisted, so leaving them attached to nothing is the one outcome to avoid. |
| **Training Energy scope** | §29.8 | **SUPERSEDED as a CN throttle, FATE [TBD]** — §34.1 decision 2 replaces it with a 4.00 EV account-wide daily cap, and §34.3 removes any hard training-hour limit. The 120-minute allowance is therefore not a live rule. The **field is still persisted**, so it must be retired in a later schema version or given a different job — §34.13 item 8. Its **[FROZEN]** rule that it never limits Muscle is unaffected. |
| **Channel distribution and everything derived from it** | §29.6, §29.13, §29.14 | **RESOLVED by §34.2** — there is one channel at 100%, so there is no distribution to balance. `BaseProgressRate` has been re-solved against it (candidate 0.01113418, §34.11) and §34.11 carries the approved pacing projection. The §29.13 and §29.14 **tables remain stale outputs** and still need re-authoring; the pacing *target* survives in a re-anchored form. |

**Unchanged and still fully authoritative**, for the avoidance of doubt: §29.1,
§29.2, §29.2b, §29.3, §29.4, §29.11, §29.12, and the whole of §31 and §32 except
the two items marked in place. **§34 does not disturb any of them** — it specifies
the EV producer only.

**Two further §29 systems were superseded by §34 after this list was written**, and
are marked in place: §29.5's channel table and §29.7's "Compete" pillar CN award,
both removed by §34.2.


### 33.11 Open design questions — [TBD]

Collected so none is lost. None of these should be answered by implementation
choice. **Section 34 closed items 5, 7 and 8 and opened nine more of its own --
see §34.13.**

1. ~~**What stops maximum-risk meet strategy?**~~ — **DECIDED** (user, 2026-10-29,
   §33.3b): a miss above CN uses the daily meet allowance it would have used had it
   been good, and a bomb-out (no total) saves nothing from that meet, in the Mock
   Meet too. Previously: With failures costing zero (§33.6)
   and Scale being a maximum (§33.7), the optimal meet strategy is to attempt the
   heaviest weight with any chance of succeeding. This **inverts** §29.5's frozen
   note that conservative play should out-earn aggressive play. Existing brakes:
   three attempts per lift, the no-lowering rule, bomb-out consequences, entry
   costs, and placement money. Whether those suffice, or whether Scale needs a
   per-meet increment cap, is undecided.
2. ~~**The Scale challenge curve, its cap, and what it modifies**~~ — **DECIDED**
   (§33.4, user 2026-10-29): base-difficulty points, linear from ratio 1.00 to the
   +10 cap at 1.50, neutral at or below Scale, the full +10 when unproven, meets
   only, shown as its own line. Implemented in checkpoint 6.
3. ~~**The starting Competition Scale**~~ — **DECIDED** (§33.8): unproven, stored
   as `0`. Implemented in schema v4.
4. ~~**The migration backfill for existing players**~~ — **DECIDED** (§33.8):
   unproven, never inferred from Competition Number. Implemented in schema v4.
5. ~~**Training EV rates**, and the replacement channel distribution they belong
   to~~ — **DECIDED** (§34.2, §34.4). One channel at 100%; `BaseRate` 1.00 EV/hour
   under `H(t)`, 4.00 EV/day account-wide. **[PROVISIONAL]** values, not [TBD].
6. ~~**The fate of the Competition Budget**~~ — **DECIDED** (user, 2026-10-29):
   kept as the limit on meet CN raises (§33.3b, §29.9); since changed to a daily
   allowance (+4% per day, stacking 3 days).
7. ~~**Training Energy's scope**~~ — **DECIDED as a throttle** (§34.1 decision 2,
   §34.3): it no longer limits CN, and there is no hard training-hour limit. Its
   **fate as a persisted field remains [TBD]** — §34.13 item 8.
8. ~~**The "Compete" daily pillar**~~ — **DECIDED** (§34.2): it awards **no CN**, and
   neither does the Daily Set completion bonus. The question of whether completing
   it requires a meet no longer affects CN.
9. **What "eligible meet" includes** for the purpose of raising Scale (§33.7).
   **Partly decided** (2026-10-28): the Mock Meet is eligible~~, and its good lifts
   count even when the lifter leaves early~~ **[CHANGED BY THE USER, 2026-10-29,
   §33.3b]**: a meet that ends without a total (a bomb-out, or leaving early) saves
   nothing.
10. ~~**What a stored Scale records**~~ — **DECIDED** (§33.8): a per-lift weight
    number only, no proof metadata. Implemented in schema v4.
11. ~~**Scale across weight classes.**~~ — **DECIDED** (user, 2026-10-28, §29.11
    "Weight-class builds"): Scale **never** carries between classes. A new build
    starts unproven; returning to a class restores that build's own Scale.
12. **Scale display precision and presentation** (§29.12), including whether an
    "unproven" state is shown and whether a cosmetic Proven Total exists at all.

#### Risks the confirmed rules already resolved

Recorded because they were live concerns during the audit and should not be
re-raised as though open:

- **CN becoming gameplay-irrelevant** — resolved by §33.4. Physical difficulty
  still divides by CN, so training still directly determines how manageable the
  bar is.
- **A forced ladder of proving weights** — resolved by §33.5. No milestones.
- **Difficulty-curve saturation** — resolved by §33.4's rule that the Scale ratio
  must not feed the `IntensityConfig` base-difficulty curve, together with the cap.
- **Population-gated progression** — resolved by §33.7. Solo meets may raise Scale.
- **A runaway feedback loop between Scale and success** — substantially damped,
  because Scale now drives only a moderate capped modifier rather than the
  difficulty denominator itself. A lucky heavy success still permanently reduces
  that modifier, but the benefit is bounded by the cap, and CN remains the main
  driver of difficulty.


### 33.12 Implementation status

**Steps 1 to 4 and 5A are done, and step 5B is in progress. Steps 6 onward are
not implemented.** The original note here
read "nothing in this section is implemented", which was true when it was written
and is no longer. The step table below is the current status.

Current repository reality, verified:

- There is **no meet system**. The only meet code is two pure modules,
  `AttemptRules` and `MeetTotal`, neither of which is used by any live system. So
  **no production code has ever awarded Competition Number for a meet**, and
  §33.3 requires no code change to become true.
- `CompetitionNumberReward` has **zero** production callers. It is exercised only
  by a dev probe that defaults to disabled.
- `PlayerDataService` exposes **one** Competition Number writer,
  `awardTrainingProgression` (checkpoint 5B.5), which takes station seconds and
  derives EV and kilograms itself. Its only caller is the gym training rack of
  5B.6, and there is still no arbitrary-kilogram writer.
- **Update 2026-10-28: the Mock Meet now raises Competition Scale** (step 7, schema
  v6). The bullet below describes the state before that.
- **Competition Scale is STORED and RAISABLE, but unreachable from gameplay**
  (schema version 4, steps 3 and 4). The field, its type, the `UNPROVEN_SCALE`
  sentinel, the v3 to v4 migration, two read accessors and the monotone
  `raiseCompetitionScale` all exist. **Nothing calls the raise** — it is internal
  to `ProfileOperations`, which only the gateway and a disabled dev probe require,
  and `PlayerDataService` exposes no Scale writer at all. So every Competition
  Scale in existence is still `0`.
- `ProgressionConfig.FailureCredit = 0.20` has been **removed**, with the dev-probe
  assertions that read it (step 2 below). It was read by nothing in production.
- Physical difficulty already divides by Competition Number, so §33.4's frozen
  half is **already how the game behaves**.

Suggested sequencing, smallest safe steps first. Each leaves the game playable and
none should begin without the decisions it depends on:

| # | Step | Status / blocked on |
|---|---|---|
| 1 | This documentation revision | **DONE** |
| 2 | Remove `FailureCredit` from config together with the probe section that asserts it | **DONE** — constant removed from `ProgressionConfig`, 7 obsolete probe checks removed, two stale comments in `CompetitionBudget` and `ProfileOperations` corrected. No production path touched |
| 3 | Add Competition Scale to the player schema as a stored but unread field, with a migration | **DONE** — schema v4: `competitionScale` per lift, `UNPROVEN_SCALE = 0`, `migrations[3]`, two read accessors, no writer. Validated in memory and against a real DataStore on a disposable key |
| 4 | A pure, monotone `raiseCompetitionScale` operation, with no callers | **DONE** — on `ProfileOperations`, internal, zero production callers. See the operation contract below |
| 5A | **Define** the training CN channel | **DONE** — approved and documented as **section 34**. The §33.9 rates and the §29.6 distribution that blocked this are both resolved |
| 5B | **Implement** the training CN channel | **DONE** — 5B.1 to 5B.7 done and verified in Studio; 5B.7 (uncapped technique) committed as `5999fa1`. The Game Pass fallback is a later, separate item. Checkpoints in §34.14 |
| 6 | Implement the Scale challenge modifier | §33.4 curve, cap and target |
| 7 | Wire meets to raise Scale | **DONE for the Mock Meet (2026-10-28)** — schema v6 `builds[classKey]` (§29.11 "Weight-class builds"); `MockMeetService` raises the weigh-in class's Scale ~~after each good lift (`MeetTotal.bestSuccessful`)~~ **only when the meet ends with a total (§33.3b, since `dda82af`)** and a finished meet's best Total (`raiseBestTotal`). Probes 462/298/205 passed, the v5→v6 fixture passed 30/0 on a disposable key in the real DataStore, and a Mock Meet in Studio saved Scale 25/0/22.5 to the 59 kg build. Official meets still to come |
| 8 | Resolve the Competition Budget | §29.9 |

> Step 7 must be built on `MeetTotal.bestSuccessful`, which already computes
> "the heaviest successful attempt on one lift" — the exact input §33.7 needs.
> There is no reason to write a second one.

#### The Competition Scale raise operation — step 4, implemented

```
ProfileOperations.raiseCompetitionScale(data, lift, provenKg)
    --> (outcome, resultingScaleKg?)
```

Pure and deterministic: no clock, no `Player`, no ProfileStore, no randomness, and
no timestamp parameter. It implements §33.7's `New Scale = max(Old Scale, proven)`
and nothing else.

| Outcome | When | Second return |
|---|---|---|
| `"Raised"` | valid input, strictly heavier than stored | the new Scale |
| `"Unchanged"` | valid input, at or below stored | the Scale that still stands |
| `"Rejected"` | input or stored value unusable; **nothing is written** | `nil` |

**`"Unchanged"` is a success, not a failure.** A lifter opening at 150 kg who has
already proven 180 kg made a legal lift that simply does not move their best. A
meet handler needs to tell that apart from a malformed request — one is routine,
the other is a bug worth alerting on.

Rejected inputs: an unknown lift, zero (the `UNPROVEN` sentinel, and no bar is
loaded to 0 kg), negatives, `NaN`, either infinity, and non-numbers. A **corrupt
stored Scale is refused rather than repaired**, because the operation cannot know
whether the corrupt value was higher than the incoming proof; repair belongs to
`migrations[3]`, which runs on every load.

**[FROZEN] SECURITY RESTRICTION — it does not verify that a meet happened.**

It receives a kilogram number and a lift name. It cannot know whether that weight
was ever on a bar, whether the attempt was judged a good lift, whether the meet was
eligible, or which weight class the lifter was in. **It is a low-level data
transformation, not proof of an achievement.**

Everything it does not check is the caller's responsibility, and only one kind of
caller may ever exist: a **server-authoritative meet-result handler** that has
already established all four of —

1. the attempt was taken in a meet this server was running;
2. the attempt was judged a **GOOD LIFT** (§33.6 — a failure may never raise Scale
   at any weight). `MeetTotal.bestSuccessful` is the correct source because it
   filters on `result == "GoodLift"`, so a failed attempt cannot reach the raise
   through it;
3. the meet was **eligible** under §33.7 — Solo and Official both qualify, what
   else does is **[TBD]**;
4. **the weight class matches the build being credited** — see the class-scoping
   prerequisite in §33.8.

**[FROZEN] No client, RemoteEvent, dev trigger or existing gameplay system may
reach it.** A client-supplied weight arriving here would let a player write their
own proven strength. It is deliberately **not exposed on `PlayerDataService`**, so
the gateway every gameplay system actually uses has no path to it, and
`ProfileOperations` lives in `ServerScriptService` and creates no remotes.

~~**[FROZEN] It must keep zero production callers until class-scoped build storage
exists.**~~ **Met (2026-10-28):** class-scoped builds exist (schema v6), so the
raise now takes the **weigh-in class** as an argument,
`raiseCompetitionScale(data, classKey, lift, provenKg)`, writes only that build,
refuses a class with no build, and has exactly one production caller, the Mock
Meet (`MockMeetService`, through `PlayerDataService.update`). It is still **not**
exposed on `PlayerDataService`. `raiseBestTotal(data, classKey, totalKg)` follows
the same contract.


## 34. Training, AFK Gym Stations and Technique Progression — APPROVED STEP 5 DESIGN

> **This section is authoritative where it disagrees with sections 3, 11, 12, 28,
> 29 or 33.** It answers the questions section 33 deliberately left open: where
> training Competition Number comes from, how much of it there is, how technique
> is trained, and what the station does once a daily allowance is exhausted.
>
> **It does not supersede section 29's mathematics.** The 21 frozen Progression
> References (§29.2b), `PP = CN / ProgressionReference` (§29.2), the Hill soft cap
> (§29.3), R2 reference normalization (§29.4) and RP Preservation on class change
> (§29.11) are all **unchanged**. Only the EV **producer** is specified here.
>
> **Status discipline — read this before implementing anything below.** Every rule
> carries one of three markers:
>
> | Marker | Meaning |
> |---|---|
> | **[FINAL]** | Approved. Implement as written. Do not re-open without a decision. |
> | **[PROVISIONAL]** | A balancing candidate. Not validated in a running game, and it **will** move. Implement only as a named, configurable constant — never inlined, never assumed stable. |
> | **[TBD]** | No approved value exists. **Must not be implemented.** |
>
> A [PROVISIONAL] number is safe to build *against* and unsafe to build *into*.
>
> These map onto the document-wide legend in §29: **[FINAL] carries the force of
> [FROZEN]** and **[PROVISIONAL] carries the force of [TUNABLE]**. The distinct
> words exist to mark which review approved a rule, not to create a new tier.
>
> **A [FINAL] heading does not freeze the numbers under it.** Where a mechanic is
> approved but its constants are not — which is most of this section — the
> heading says so and each figure is marked in place.

### 34.1 The approved decision set — [FINAL]

These five decisions override every earlier proposal in this document, including
proposals made during the section 29 and section 33 audits.

| # | Decision | Overrides |
|---|---|---|
| 1 | **Auto-Train CN efficiency is 100%.** There is **no** AFK discount — not 55%, not any other figure. | the proposed AFK efficiency discount |
| 2 | **The daily CN progression cap is 4.00 EV, shared across the whole account.** | §29.8's 120-minute Training Energy allowance as a CN throttle |
| 3 | **There is no per-lift EV cap.** The proposed 4.20 per-lift cap is **removed**; the account-wide cap is the only authority. | the proposed dual-cap model |
| 4 | **Squat and Bench AFK technique splits 80% primary / 20% secondary.** Deliberate, even though the secondary develops slowly. | the proposed 70/30 split |
| 5 | **The configured 74 kg total-record benchmark stays at 891.5 kg.** | the proposal to adjust it to close the pacing window |

**Decision 1 is the one with teeth.** A discount below roughly 95% would make the
4.00 EV daily cap **unreachable**, because efficiency multiplies the hourly rate
while the cap stays fixed: at 55% a full day of training on one lift tops out
around 2.3 EV. A discount would therefore not *slow* the CN economy, it would
**halve** it and turn the cap into decoration. Auto-Train at a station **is** the
intended training system, not a lesser substitute for a faster manual one, so it
runs at full rate.

**Decision 3 removes a cap that could never have fired anyway.** With one lift per
station and an account cap of 4.00 EV, a per-lift ceiling of 4.20 EV is
unreachable by construction. Keeping it would have left a constant in the config
that no test could ever exercise.

**Decision 5 is a rule about process, not about one number.** Record values are
balancing *inputs*, not outputs. They are never adjusted to make a progression
target land where a simulation would prefer. The consequence — one weight class
sitting outside the pacing window — is documented honestly in §34.11 instead of
being tuned away.

### 34.2 Competition Number has exactly one source — [FINAL]

> **⚠ CHANGED BY THE USER, 2026-10-29:** meets **against other players** are now a
> second, limited CN source (§33.3b). Gym training stays the only CN source
> everywhere else, and every other prohibition below still holds.
>
> **⚠ CHANGED BY THE USER, 2026-11-01:** meets are now the **main** CN source,
> about 3/5 of it for a player who does both (§37.1; 2/3 until the racks went up, 2026-12-28).
>
> **⚠ CHANGED BY THE USER, 2026-11-19:** **daily quests now give CN directly** (§40.1, "Strength directly"), a third
> source; gain boosts (steaks, meet meals, the strongman NPC's boosters, coaches) multiply what training and meets
> give rather than granting CN themselves (§40). Purchases still never grant CN.

**[FINAL]** Competition Number is awarded **only** by training at an eligible gym
training station.

**[FINAL]** Specifically prohibited as CN sources:

- **meets** of every type — already absolute under §33.3
- **daily quests**, including the Compete pillar and the Daily Set completion bonus
- **login rewards** and login streaks
- **purchases** of any kind, Robux or in-game currency
- cooking, trading, jobs, and every other economy activity

> **This closes three open questions at once.**
>
> - **§29.7's "Compete" pillar [TBD] is resolved: it awards no CN.** The three ways
>   out listed there are moot. Compete awards placement, prestige and economy
>   rewards; its former CN allocation is not relocated, it is removed.
> - **§29.5's Compete Daily (0.3948 EV per lift) and Daily Set (0.1974 EV per lift)
>   rows are [OBSOLETE].** Both were quest rewards.
> - **§29.6's replacement channel distribution is resolved trivially.** There is no
>   distribution left to balance. Training is not merely the dominant channel; it is
>   the **only** channel, at 100% of CN.

**[FINAL] The Daily Set completion bonus survives as a daily reward and loses its
CN component.** §29.7's frozen rule that cooking and trading never grant CN
directly is unaffected, and is now a special case of the general rule above.

**[FINAL] No offline progression.** CN accrues only while the player is connected
and at the station. A disconnect stops accrual; it does not bank, refund or
back-pay it. That is what makes the station a place in the world rather than an
idle timer.

### 34.3 The gym training station — [FINAL]

| Rule | Detail |
|---|---|
| Where | **An eligible gym training rack only.** Every rack is a **universal** station (§34.12, checkpoint 5B.6). Auto-Train runs nowhere else in the world. |
| Offline | **Never.** §34.2. |
| Daily training-hour limit | **None.** A player may stand at the station indefinitely. The only daily limit is on **CN EV** (4.00). **Technique has no earning limit at all** (§34.7, checkpoint 5B.7). |
| Selection | The player holds E at a rack and **manually selects** in the Training Selection menu either **Competition Number for ONE lift** (Squat, Bench or Deadlift) or **Technique** for one lift with a primary stat (§34.7). |
| What is trained | **Only** what is selected: the selected lift's CN, or (from 5B.7) the selected technique stats. |
| Automatic rotation | **Never.** The station does not rotate between lifts or change mode on its own, at the cap, at a daily reset, or on any other trigger. |
| End of CN for the day | When the **account** reaches 4.00 EV. |
| What happens then | **Free players: training STOPS.** No more CN, no technique, no change of mode or lift. The rack stays occupied and shows "Daily CN Limit Reached — Training Stopped." The player may **manually** select Technique to keep training. *(Revised in 5B.6: the earlier automatic switch to technique is now a **future Game Pass** feature only, §34.12.)* |
| At the next daily reset | CN can be earned again, but a session stopped at the cap **waits for the player to press Start**, and a manually selected technique mode is **never overridden**. *(Revised in 5B.6: CN no longer resumes automatically.)* |
| Changing selection | Permitted at any time, manually, by the player, through the rack menu. |
| What a change never does | **Changing lifts, technique stats, stations or servers never resets the daily CN allowance, the per-lift hours or any technique stat.** §34.12. |
| Accounting | **Server-authoritative** timestamps and allowance accounting. §34.12. |
| Practice Lifts (user, 2026-11-05) | A third choice in the rack menu beside Competition Number and Technique, so a player can practise in the gym as well as the warm-up room. The rack works exactly like a warm-up rack: pick the lift and the weight (2.5 kg steps inside 40-125% of CN), LIFT runs the real minigames at meet difficulty, again as often as you like. **Nothing is saved** (no CN, no technique, no Scale, no records, no allowance). **Practice and training never run together:** picking it pays out the training time so far and stops the training. LEAVE RACK ends it; hold E again to train. |

**[FINAL] "No automatic rotation" and "no hard hour limit" are a deliberate pair.**
Removing the hour limit is what makes a long session worth standing through;
forbidding automatic rotation is what keeps a long session a **choice** rather
than a schedule the game runs on the player's behalf. Together they put the whole
CN allocation decision in the player's hands, which is the point of §34.10.

### 34.4 Per-lift diminishing efficiency — H(t) — [PROVISIONAL]

**[PROVISIONAL]** Within a single day, a lift's CN efficiency decays with the
hours already spent **on that lift** today:

```
H(t) = 1 / (1 + max(0, t - FullRateHours) / K)

    t              = hours of station CN training on THIS lift today
    FullRateHours  = 2.00      full efficiency for the first two hours
    K              = 2.00      harmonic softness
    BaseRate       = 1.00      EV per hour at H = 1
    DailyCapEV     = 4.00      account-wide (section 34.1, decision 2)
```

Cumulative EV on one lift is the integral of that rate:

```
EV(t) = BaseRate * t                                     for t <= 2
EV(t) = BaseRate * (2 + K * ln(1 + (t - 2) / K))         for t >  2
```

**[PROVISIONAL] Time for a single lift to exhaust the 4.00 EV daily cap:**

```
t* = 2 + K * (e^((DailyCapEV / BaseRate - 2) / K) - 1)
   = 2 + 2 * (e - 1)
   = 5.4366 hours
```

| Hour | H(t) | EV this hour | Cumulative EV | % of the daily cap |
|---|---|---|---|---|
| 1 | 1.0000 | 1.0000 | 1.0000 | 25.0% |
| 2 | 1.0000 | 1.0000 | 2.0000 | **50.0%** |
| 3 | 0.6667 | 0.8109 | 2.8109 | 70.3% |
| 4 | 0.5000 | 0.5754 | 3.3863 | 84.7% |
| 5 | 0.4000 | 0.4463 | 3.8326 | 95.8% |
| 5.4366 | 0.3679 | 0.1674 | **4.0000** | **100.0%** |

**The shape is the useful part, and it is strongly front-loaded.** The first two
hours deliver **half** the daily cap. Four hours deliver **84.7%**. The final
0.44 hours deliver **4.2%**. A player with one hour to spare collects a quarter of
a full day's progression; a player who stands there the whole 5.44 hours is
collecting a thin tail. That is the intended relationship between session length
and reward, and it is why no hard hour limit is needed.

> **Why the harmonic form rather than an exponential or a cliff.** It is the same
> model as §29.9's Competition Budget overflow, for the same reason: it never
> hard-zeroes, so a player at the keyboard is never told their time is worth
> literally nothing, while the marginal rate still falls fast enough — 36.8% of
> the opening rate by the time the cap is reached — that grinding one lift all day
> is poor value. Reusing a shape already proven elsewhere in this document is
> deliberate.

**[FINAL] H(t) is scoped per lift and the cap is scoped per account.** These are
different scopes on purpose, and §34.10 is the consequence.

**[PROVISIONAL] `FullRateHours`, `K` and `BaseRate` are candidates, not settled
balance.** Note in particular that `BaseRate = 1.00 EV/hour` is **3.86x** §29.5's
old AFK figure of 0.2591 EV/hour. The old rate was calibrated for a background
trickle worth 15% of CN and this one carries 100% of it, so the two are not
comparable and the old figure is **[OBSOLETE]** rather than merely retuned.

### 34.5 The station state machine

> **Revised in checkpoint 5B.6.** The original machine switched to technique
> **automatically** at the CN cap and back to CN at the reset. For **free**
> players that is replaced: training **stops** at the cap and every change of
> mode is **manual**. The automatic CN-to-technique switch survives only as a
> **future Game Pass** feature (§34.12) and is not implemented.

**Two kinds of state, kept apart on purpose.** The **allowances** — CN EV
spent today and the per-lift hours (technique has no allowance since 5B.7) — are persisted, day-keyed account
counters (§34.12); they are never session state, so a server change, a lift
switch or a rejoin can neither lose nor duplicate them. The **rack session** —
which rack, which selection, whether it is stopped — lives only while the player
holds the rack (5B.6 decision 10) and is never trusted for an amount.

```
      player holds E at a free rack, server checks presence
                             |
                             v
    +-------------------- SELECTING --------------------+
    |  menu open, rack reserved, nothing earned         |
    +---------------------------------------------------+
           |  Start: CN, one lift        |  Start: Technique, lift + primary
           v                             v
    +---- TRAINING: CN ----+     +---- TRAINING: TECHNIQUE -----------+
    |  SELECTED lift only  |     |  Squat / Bench: 80% primary,       |
    |  BaseRate * H(t)     |     |    20% the other stat              |
    |  toward 4.00 EV      |     |  Deadlift: 100% Lockout            |
    |  ACCOUNT cap         |     |  2.00 raw/hour, NO CAP: never      |
    +----------------------+     |  stops on its own, keeps running   |
           |                     |  across UTC midnight (5B.7)        |
  account EV reaches 4.00        +------------------------------------+
           |
           v
    +------------------ STOPPED AT CN CAP --------------------+
    |  FREE players: no CN, no technique, mode unchanged      |
    |  "Daily CN Limit Reached — Training Stopped."           |
    |  rack stays occupied until the player leaves or stops   |
    +---------------------------------------------------------+
           |  the player MANUALLY presses Start
           |  (Technique any time; CN again after the UTC reset)
           v
       TRAINING with the newly chosen selection
```

| Transition | Trigger | What carries over |
|---|---|---|
| Selecting to Training | the player presses Start | nothing is credited for the time spent choosing |
| CN to Stopped | account CN EV reaches **4.00** | the selection is left exactly as chosen; nothing switches |
| Stopped to Training | the player presses Start: Technique at any time, CN once the UTC reset has restored the allowance | per-lift hours, the CN allowance and every technique stat, unchanged |
| any selection to another | the player changes lift, mode or primary stat | the old selection is credited up to now; **nothing resets** |
| leaving | Stop, death, respawn, leaving range, disconnect, or the server changes | the rack session ends; the persisted counters are untouched |

**[FINAL] CN eligibility is derived, never stored.** The rack reads the
account's spent-today counter and computes whether CN can be earned. There is no
stored "capped" field and no event that can be missed:

| Case | Behaviour |
|---|---|
| The player changes the selected CN lift **mid-session** | The target changes immediately. **The CN allowance does not reset.** H(t) for the newly selected lift reflects **that lift's** hours today — see §34.10. |
| The 4.00 EV cap is reached **during a server update or shutdown** | Eligibility is a function of `spentToday >= 4.00`, so whichever server the player lands on computes the same answer, and Start CN is refused there too. |
| A **daily reset** lands while the player is at a rack | The next read sees a new server-stamped day key; the CN allowance and the per-lift hours reset to zero. A session stopped at the CN cap stays stopped until the player presses Start. A **running technique session simply keeps earning**: technique has no daily allowance and no day boundary (5B.7). **The reset never changes a selection.** |
| The player **changes server** | The rack session is lost by design (the player re-selects); the allowances live in the profile, so nothing is lost or duplicated. |

### 34.6 Exactly five trainable technique stats — [FINAL]

**[FINAL]** There are **five** trainable technique stats, and no others:

| Lift | Trainable technique stats |
|---|---|
| **Squat** | `SquatControl`, `DepthAwareness` |
| **Bench** | `StartControl`, `PressPower` |
| **Deadlift** | `Lockout` — **one only** |

**[FINAL] `PullStrength` is not a trainable stat.** It is removed from the design.

**[FINAL] No replacement stat is created for it.** The Deadlift has one trainable
technique stat and that asymmetry is accepted. Inventing a sixth stat to restore
symmetry would reintroduce the thing being removed under a new name.

> **Removed from the code in checkpoint 9 (2026-10-29, schema version 7).** The
> `technique.PullStrength` field, its starting value and the typing curves it drove
> are gone; a version 6 to 7 migration deletes the field from every saved profile,
> and the version-1-to-2 step stays as a repair-only step so old saves are not
> stranded (§34.14). The Deadlift's typing phase now names no technique stat at
> all, and the config refuses one at startup, so the silent `or 0` fallback this
> note used to warn about can no longer retune the Deadlift by accident.

### 34.7 AFK technique specialization — [FINAL rule, PROVISIONAL rates]

**[FINAL] Technique is trained only when the player MANUALLY selects it** at a
rack: a lift, and for the Squat or Bench a primary stat. *(Revised in 5B.6: it
no longer starts automatically at the CN cap. Automatic CN-to-technique fallback
is a future Game Pass feature only, §34.12.)* **[FINAL] Technique may be selected
and earned at any time, whether or not CN allowance remains** (checkpoint 5B.7,
which settled the question this paragraph used to leave open).

**[FINAL] There is NO technique earning cap** (checkpoint 5B.7): no daily,
weekly, lifetime or per-lift limit, no maximum training duration, and no
slowdown of the RAW earning rate. A player earns technique for as long as they
are connected, legitimately occupying a rack and training technique, including
straight across a UTC midnight. The former 6.00 raw/day allowance is
**obsolete**; its saved `techniqueAllowance` record is kept only as unused
legacy data (§34.12).

**[FINAL] Unlimited RAW earning is not unlimited EFFECTIVE technique.** The two
are separate and must not be confused:

| | Raw technique (stored) | Effective technique (read) |
|---|---|---|
| What it is | the number in `technique.<Stat>` | `TechniqueCurve.toEffective(raw)`, what a lift actually uses |
| How it grows from rack training | **linearly**, 2.00 raw/hour, forever | with **diminishing returns**: 10 at raw 0, ~19.5 at 180, ~41.5 at 1,095, ~52.8 at 2,190, never above 99.5 |
| Where the limit lives | nowhere — there is none | in the log-space curve, applied **on read** |

The award never calls the curve, and the curve never feeds back into the earning
rate. Future approved training buffs (`ModifierChannel.TrainingEffectiveness`)
would scale the one raw-earning calculation, `TechniqueTraining.rawPointsFor`;
none exists yet.

**[FINAL]** Distribution:

| Selected lift | Player choice | Award |
|---|---|---|
| **Squat** | `SquatControl` **or** `DepthAwareness` as primary | **80%** to primary, **20%** to the other Squat stat |
| **Bench** | `StartControl` **or** `PressPower` as primary | **80%** to primary, **20%** to the other Bench stat |
| **Deadlift** | none — there is one stat | **100%** to `Lockout` |

**[FINAL] The 80 / 20 split is deliberate, and the secondary develops slowly.**
This was chosen with the consequence known: at 20% of 2.00 raw/hour the
secondary receives 0.40 raw points an hour, and on the log-space technique curve
that is a small effective gain. The decision is that AFK
technique should express a **clear** specialization, and that the secondary's job
is to not be frozen at zero rather than to keep pace. Players who want balanced
technique have the right tool for it, and it is meets (§34.8), not the station.

**[PROVISIONAL] Candidate AFK technique rates:**

| Parameter | Candidate |
|---|---|
| Rate | **3.50 raw technique points per hour**, total across the split (user 2026-12-28, §37.1; it was 2.00, and the examples in this section still use 2.00) |
| Earning cap | **none** — **[FINAL]**, checkpoint 5B.7 |
| Fractional awards | **required** — see below |

**[FINAL] Fractional raw technique awards must be preserved.** A 10-second rack
tick is 0.00556 raw points, split 0.00444 / 0.00111. Rounding to integers would
discard every award. The technique curve is continuous over raw points, so
storing a non-integer costs nothing. The secondary's share is computed as
`total − primary`, so the two parts always add up to the award exactly.

**[FINAL] What technique training never does:** it never awards CN, never
spends CN allowance or per-lift CN hours, never raises `PullStrength` or any
typing stat, and never starts on its own — not at the CN cap, not at midnight.

**Implementation (checkpoint 5B.7):** the pure `TechniqueTraining` module, the
atomic `ProfileOperations.applyTechniqueTraining`, and the server-only
`PlayerDataService.awardTechniqueTraining(player, lift, primary, elapsedSeconds)`,
called only by the rack tick (§34.12). The pairing table is
`ProgressionConfig.TrainableTechnique`.

### 34.8 Meets remain the main technique progression activity — [PROVISIONAL]

> **BUILT 2026-12-28** (user: "i thought meets gave all stats? it should give technique stats as well"). As written below:
> **4.00 raw per good lift, 120.00 raw a day (UTC), account-wide** (`ProgressionConfig.MeetTechnique`; saved in `meetTechnique`,
> schema version 49). Settled with it **[PROVISIONAL, Claude's choices]**: a lift's two stats **share evenly** (the racks keep
> 80/20; the Deadlift's one stat gets all); the meal, flasks and the coach's bond raise it by the same percent as the
> Competition Number, **on top of the day's cap**; a good lift **does not** have to be above the Competition Number; one
> **over the normal limit** gives none; the meet must end with a **total**; Mock Meets give none. Measured against real
> meets (about 15 minutes): a 9 for 9 gives 36 raw, as much as 10 hours at a rack. **Worn gear's training speed** counts at meets
> too, so good gear never makes the racks the better place.

**[FINAL] Meets must remain the primary source of technique progression.** This is
the counterweight that stops the game being solved by standing still. CN is
AFK-only, so technique is where active play has to pay better.

**[PROVISIONAL] Candidate meet technique rates:**

| Parameter | Candidate |
|---|---|
| Per **successful eligible** lift attempt | **4.00 raw technique points** |
| Daily cap | **120.00 raw meet-technique points**, account-wide (60 until the racks went up, user 2026-12-28, §37.1) |
| Failed attempt | **zero** |
| Bare participation, bombing, an empty entry | **zero** |

**[FINAL] Zero technique for failed attempts and for empty participation.** This
mirrors §33.6 and closes a farm: an award for merely entering is an award for
bombing out quickly and re-entering, which pays better per hour than competing
properly. Awarding only on a good lift makes the fastest technique route also the
honest one.

> **⚠ These values must be tested against real meet duration before
> implementation.** Meet duration **does not exist anywhere in this document or in
> the code**, and the whole active-versus-AFK ratio depends on it. 4.00 points per
> successful attempt is 36.00 for a 9-for-9 meet, and the 60.00 daily cap binds
> partway into a second one — but whether that is generous or stingy is unknowable
> until a meet takes a measurable number of minutes. **[TBD]** — §34.13.

> **⚠ Superseded:** meets against other players raise CN since §33.3b
> (2026-10-29), and are the main CN source since §37.1 (2026-11-01).

**[FINAL] Meets award no Competition Number.** §33.3, restated here because this
is the section that gives meets a progression reward, and the two must not be
allowed to blur.

**[FINAL] Official meet totals and records come from successful eligible lifting
performances.** They are **never** derived from combined Competition Number, from
summed Competition Scales, or from any historical high-water mark. §31 and §32
remain authoritative. See §34.11 for why this has to be stated explicitly.

### 34.9 Deadlift typing and cosmetic currency — [FINAL mechanic, PROVISIONAL numbers]

**[FINAL] The competition Deadlift remains a TWO-PHASE lift.** Removing
`PullStrength` removes a **stat**, not a phase.

| Phase | Mechanic | Required for a good lift? | Trainable stat | Difficulty scales with |
|---|---|---|---|---|
| **1** | Typing-based pull (§11) | **Yes** | **none** | attempt difficulty / intensity, and real player execution |
| **2** | Lockout skill check (§11) | **Yes** | **`Lockout`** | attempt difficulty, and effective `Lockout` |

**[FINAL] Phase 1 is still required for a successful Deadlift.** Failing it is a
NO LIFT and Phase 2 does not run, exactly as before. Nothing about removing the
stat makes the pull optional, automatic or skippable.

**[FINAL] Phase 1 uses no trainable stat, and no replacement is created.** Its
difficulty is rebased on **attempt difficulty / intensity plus the player's own
execution** — nothing else (§34.6).

**[FINAL] Phase 1 may reward cosmetic currency**, under a separately balanced
reward system.

**[FINAL] Phase 2 is unchanged.** It uses the `Lockout` technique stat, which is
one of the five trainable stats (§34.6), and it is still required to complete the
lift.

> **The resulting asymmetry, stated plainly so nobody has to discover it later.**
> Squat Phase 1 scales with `SquatControl`; Bench Phase 1 scales with
> `StartControl`. **Deadlift Phase 1 scales with no trainable stat at all** — only
> with the weight on the bar and the player at the keyboard.
>
> The Deadlift's character progression therefore lives entirely in two places:
> **Competition Number**, which sets the attempt's physical difficulty (§33.4),
> and **`Lockout`**, which governs Phase 2. Both are fully intact.
>
> This is a deliberate consequence of the five-stat decision, not an oversight.
> The typing pull is the game's one pure player-skill gate, and §1's premise that
> character progression and player skill are **separate** inputs is what makes
> that acceptable.

**[FINAL] Cosmetic currency is strictly cosmetic:**

| Rule | Status |
|---|---|
| Cannot increase Competition Number | **[FINAL]** |
| Cannot increase any technique stat | **[FINAL]** |
| Cannot increase any lifting modifier or lifting performance | **[FINAL]** |
| AFK training awards **none** of it | **[FINAL]** — §34.3 |
| No `PullStrength`, and no replacement trainable typing stat | **[FINAL]** — §34.6 |

**Why cosmetic-only is load-bearing.** Typing speed is a real-world player
attribute that the character cannot train and that no in-game progression should
be able to buy. Paying it in strength or technique would make a fast typist
permanently stronger than a slow one with the same character, which contradicts
§1's premise that character progression and player skill are separate inputs.
Paying it in cosmetics rewards the skill without pricing it into competition.

**One quantity is approved in direction and uncalibrated in magnitude, and may
not be implemented until it is calibrated; the other is now settled:**

| Quantity | Status |
|---|---|
| The **typing difficulty rebase** — how Phase 1's character count, sag and mistake penalty derive from attempt intensity alone | **[APPROVED]** (user, 2026-10-29: "keep it the same") — the existing curves from attempt difficulty, unchanged: 9 characters at 80% to 24 at 110%, the window 8 to 12 s, sag and mistake penalty rising with intensity. Every lifter had `PullStrength` at 0, where its curves multiplied by 1, so nobody's pull changed. A shorter window at high intensity was considered and rejected: it would raise the required rate past what a slow typist can do (§11's rate band). Done in checkpoint 9 |
| The **cosmetic currency reward quantities** — per-attempt award, rate and daily cap | **[PROVISIONAL]** — the approach is approved; **no value exists yet**. Checkpoint 11, §34.14 |

**§12's note that Deadlift training yields cosmetic currency is consistent with
this and survives.**

### 34.10 The manual lift-selection tradeoff — [FINAL mechanic, PROVISIONAL figures]

> **What is [FINAL] here and what is not.** Path independence, and the existence of
> a time-for-concentration tradeoff, are **[FINAL]**: they are properties of the
> Hill formula and of `H(t)`'s per-lift scoping, not balance choices, and they hold
> whatever the constants turn out to be.
>
> **Every day count and hour count in this section is [PROVISIONAL].** All of them
> are outputs of `BaseProgressRate = 0.01113418` (§34.11) and of `H(t)`'s three
> candidate parameters (§34.4). When those move, these move.

**[FINAL] Rotation order is mathematically irrelevant. The hours are not.**

The progression derivative is

```
d(CN_i) / d(E_i) = Reference_i * BaseProgressRate * Hill(CN_i / Reference_i)
```

whose right-hand side is a function of **`CN_i` alone**. A lift's CN therefore
depends only on the **cumulative EV that lift has received**, never on when it
arrived. This is the same path-independence property §29.9 proves for the
Competition Budget, and it has three consequences worth stating plainly:

| Consequence | Detail |
|---|---|
| **There is no ordering to discover** | A daily Squat → Bench → Deadlift rotation gives **identical** results to a perfectly even split at every multiple of three days. Verified: 872.5 kg combined at day 75 by both routes, 83 kg class. |
| **Between the multiples, rotation is very slightly behind** | Worst case **5.63 kg, or 0.65%**, at the one-day remainder. The over-fed lift converts its surplus EV at a worse Hill rate than the two under-fed lifts lose — a small concavity penalty, not a design problem. |
| **There is no schedule exploit** | No rotation pattern beats any other at equal cumulative EV per lift. The CN channel cannot be gamed by sequencing. |

**[FINAL] What the player is actually trading is time, not progression rate.**
Because `H(t)` is per lift while the cap is per account (§34.4), the hours needed
to reach the 4.00 EV cap depend on how many lifts the day is spread across.

**[PROVISIONAL] The hour figures below** follow from `FullRateHours`, `K` and
`BaseRate`, all three of which are candidates (§34.4). The **direction** is final;
the **magnitudes** are not:

| Allocation | Hours to exhaust 4.00 EV | Where the EV lands |
|---|---|---|
| One lift all day | **5.4366 h** | 4.00 EV to one lift |
| Two lifts, 2.00 h each | **4.0000 h** | 2.00 EV to each |
| Three lifts, 1.33 h each | **4.0000 h** | 1.33 EV to each |

**Any split that keeps every lift at or under two hours reaches the cap in exactly
4.00 hours.** Concentrating on one lift costs **1.44 extra hours** for the same
4.00 EV. That is the tradeoff: a player who wants everything in one lift pays for
it in wall-clock time at the station, and a balanced trainer is rewarded with a
36% shorter day. No specialization penalty is applied to the CN itself.

> **⚠ Confirm this is intended.** It follows directly from H(t) being per lift and
> the cap being per account, and it is a pleasing result — soft anti-specialization
> pressure that costs the specialist nothing in progression. But it does mean the
> **fastest** route to the daily cap is to switch lifts at the two-hour mark, which
> is worth knowing before the station UI is designed. The alternative, making H(t)
> account-wide, would make all allocations cost 5.44 hours and remove the tradeoff
> entirely. **[TBD]** if the per-lift scoping is not what was wanted.

**[FINAL] Specialization is correctly priced with no artificial penalty.**
Verified across all seven classes: the optimal uneven allocation beats an even
split by **under 2% in every class** (1.7% to 2.1%), because `Hill` falls roughly
as the fifth power of Progression Proximity and so crashes a concentrated lift's
own marginal yield. A pure single-lift trainer plateaus around **517 kg of an
890 kg total** — that is arithmetic, not a punishment. A lifter who cannot bench
cannot total.

**Strategy comparison — days for combined CN to reach 100% of the total-record
benchmark:**

| Class | Rotate S-B-D | S-S-B-D | D-D-S-B | 7 days Squat, then B, D | Pure single lift |
|---|---|---|---|---|---|
| 59 kg | **64** | 68 | 64 | 108 | **never** |
| 66 kg | **80** | 84 | 82 | 132 | never |
| 74 kg | **96** | 100 | 98 | 154 | never |
| 83 kg | **80** | 86 | 84 | 134 | never |
| 93 kg | **78** | 82 | 80 | 126 | never |
| 105 kg | **76** | 80 | 80 | 122 | never |
| 120 kg | **68** | 70 | 72 | 108 | never |

**The real risk in a manual-selection design is forgetting, not min-maxing.** A
mild skew costs 2 to 6 days. Leaving one lift selected for a week before switching
costs **44 to 58 days** — a 1.6x to 1.7x slowdown. That is not an exploit; it is a
**usability trap**, and it falls hardest on the casual player who checks in weekly
rather than daily. See §34.13.

### 34.11 CN calibration — the approved projection — [PROVISIONAL]

**[FINAL] What is preserved:**

- the existing **21 frozen lift references** (§29.2b), FitVersion 1
- the existing **Hill curve**, `h = 0.75`, `m = 5` (§29.3)
- **one global `BaseProgressRate`** (§29.15) — a single configurable constant
- **training-only** CN progression (§34.2)
- **no artificial specialization penalty** (§34.10)
- **no per-class multiplier or per-class Hill correction**

**[PROVISIONAL] Candidate `BaseProgressRate = 0.01113418`. NOT FINAL, AND NOT
IMPLEMENTED.**

| | Value | Status |
|---|---|---|
| **In the code today** | **0.00482389** | **[TUNABLE]** — live in the progression config, unchanged by this section (§29.3) |
| **Proposed for Step 5** | **0.01113418** | **[PROVISIONAL]** — a calibration candidate. Not implemented, not frozen, and expected to move |

Adopting the candidate changes **nothing structural**: not the §29.3 formula, not
the 21 frozen Progression References (§29.2b), not the Hill curve, not `h` or
`m`. It is one multiplier, and every number in this section scales with it.

With the configured 74 kg total-record benchmark retained at 891.5 kg (§34.1
decision 5), the manual Squat → Bench → Deadlift rotation reaches 100% Record
Potential Ratio in **64 to 96 days** across the seven classes:

| Class | Day 30 | Day 60 | Day 75 | Day 90 | Day 120 | 95% RPR | **100% RPR** | 105% RPR |
|---|---|---|---|---|---|---|---|---|
| 59 kg | 433 | 663 | 730 | 781 | 856 | 56 | **64** | 70 |
| 66 kg | 456 | 703 | 774 | 828 | 908 | 70 | **80** | 90 |
| 74 kg | 481 | 745 | 822 | 880 | 965 | 84 | **96** | 110 |
| 83 kg | 507 | 790 | 873 | 935 | 1026 | 72 | **80** | 92 |
| 93 kg | 535 | 838 | 926 | 993 | 1090 | 68 | **78** | 88 |
| 105 kg | 567 | 893 | 988 | 1059 | 1163 | 68 | **76** | 86 |
| 120 kg | 605 | 958 | 1060 | 1137 | 1249 | 62 | **68** | 76 |

*(Combined CN in kg, three lifts summed. RPR is combined CN divided by the class
total-record benchmark in `ReferenceRecordConfig`.)*

Per-lift CN at day 90:

| Class | Squat | Bench | Deadlift | Combined | RPR |
|---|---|---|---|---|---|
| 59 kg | 276.4 | 191.6 | 313.3 | 781.3 | 116.7% |
| 66 kg | 297.5 | 203.2 | 327.8 | 828.5 | 105.9% |
| 74 kg | 320.9 | 215.7 | 343.3 | 879.8 | 98.7% |
| 83 kg | 346.1 | 229.0 | 359.6 | 934.7 | 105.0% |
| 93 kg | 373.1 | 243.0 | 376.5 | 992.7 | 107.0% |
| 105 kg | 404.3 | 259.0 | 395.5 | 1058.8 | 108.0% |
| 120 kg | 441.7 | 277.8 | 417.5 | 1137.0 | 113.7% |

**[FINAL] The DECISION is approved: accept this projection and keep the 74 kg
benchmark at 891.5 kg. [PROVISIONAL] The completion times themselves are not
approved balance** — they are simulation output and move with `BaseProgressRate`.
Six of seven classes
land inside the 60 to 90 day contention window. **The 74 kg class sits outside it
at 96 days**, because its configured total benchmark of 891.5 kg is the lowest
sum-of-three-to-total ratio in the table (1.011 against 1.040 to 1.067 elsewhere).
Per decision 5 this is **not** corrected by changing the record, by adding a
per-class multiplier, or by re-solving the formula. It is a known, bounded,
documented deviation of six days.

> **Why `BaseProgressRate` should not be retuned to hide it.** Re-solving the
> constant so the slowest class lands at exactly 90 days gives `B` near 0.01188
> and a 60 to 90 day window — but it reaches that by making **every other class**
> faster to compensate for one benchmark value. That is curve-fitting to a single
> data point, and it would have to be undone the moment the 74 kg benchmark is
> ever revisited. The honest 64 to 96 day range is the better record.

**[FINAL] Record-contender CN potential and an achieved meet total are separate
concepts.** Summing the three Competition Numbers gives a lifter's **potential** —
"this character could contend at this total". It is **never** a total, a record, or
a result. An official total comes from three successful eligible attempts under
§31 and §32, and nothing else. The RPR column above measures potential, which is
why a class can exceed 100% long before any player has set anything.

> **Three summable-looking per-lift quantities now exist** — Competition Number,
> Competition Scale, and the best successful attempts of a single meet — and only
> the third of them produces an official total.
>
> **[FROZEN] An official meet total is the best successful Squat, Bench and
> Deadlift attempts from the SAME eligible meet** (§31, §32, and what `MeetTotal`
> computes). **Historical Competition Scales must never be substituted for it.** A
> Scale is a high-water mark that may have been set in three different meets months
> apart, so summing three Scales describes a total nobody ever lifted.
>
> **This is NOT a prohibition on a cosmetic display, and it resolves nothing that
> was open.** §33.8 permits a player-facing "Proven Total" as a clearly-labelled
> **cosmetic curiosity**, and whether to have one at all is still **[TBD]** (§33.8,
> §33.11 item 12). That question is untouched here. The rule above governs what
> counts as an **official** total, not what may be shown on a profile.

### 34.12 Server-side allowance accounting and safeguards — [FINAL]

**[FINAL]** All allowance accounting is **server-authoritative**. The client may
request to start training, to change lift, or to change technique primary; it
never supplies elapsed time, accrued EV, technique points, or a day boundary.

**[FINAL] FIVE counters are persisted: two account-wide records and three
per-lift training-time accumulators.** All five are server-authoritative and
day-keyed.

> **Revised in checkpoint 5B.7: `techniqueAllowance` is LEGACY DATA.** Technique
> training has no earning cap (§34.7), so nothing spends this record and nothing
> reads a limit from it. It is **kept** — not removed, renamed or migrated — so
> every saved profile loads unchanged, and the CN award still rolls and stamps
> it exactly as before, which keeps CN accounting byte-for-byte identical. Only
> the **CN** allowance is a live limit. Removing the record is left to a later
> cleanup checkpoint with its own migration.

**The two account-wide records:**

```
cnAllowance = {
    spentToday      = <number>,   -- EV spent today, 0.00 to 4.00
    dayKey          = <string>,   -- SERVER-stamped day identifier
    lastUpdatedUnix = <number>,   -- SERVER clock
}

techniqueAllowance = {           -- LEGACY since 5B.7: never spent, never a limit
    spentToday      = <number>,   -- stays as stored (0 in every real save)
    dayKey          = <string>,
    lastUpdatedUnix = <number>,
}
```

**[FINAL] The three per-lift training-time accumulators are REQUIRED.** `H(t)`
(§34.4) is scoped **per lift**, so `t` cannot be derived from either account
allowance. Three separate daily accumulators are needed:

```
trainingTimeToday = {
    Squat    = <number>,          -- hours of station CN training on Squat today
    Bench    = <number>,          -- hours on Bench today
    Deadlift = <number>,          -- hours on Deadlift today

    dayKey          = <string>,   -- SERVER-stamped, shared by all three
    lastUpdatedUnix = <number>,   -- SERVER clock
}
```

Each lift's accumulator feeds `H(t)` for **that lift and nothing else**. The
account-wide daily CN allowance remains **4.00 EV** and is **not** per lift.

| Counter | Scope | Cap |
|---|---|---|
| `cnAllowance.spentToday` | **whole account** | **4.00 EV/day** — **[FINAL]** |
| `techniqueAllowance.spentToday` | whole account | **none — legacy, unused** since 5B.7. Technique earning is uncapped, §34.7 |
| `trainingTimeToday.Squat` | **that lift only** | **uncapped** — it shapes `H(t)`, it never stops training |
| `trainingTimeToday.Bench` | **that lift only** | uncapped |
| `trainingTimeToday.Deadlift` | **that lift only** | uncapped |

**[FINAL] Switching the selected lift preserves everything.** It does **not**
reset:

- the account-wide **EV** already spent today;
- any **technique stat** already earned (technique has no daily allowance since 5B.7);
- **any** of the three per-lift time accumulators, including the one belonging to
  the lift just left.

A player who trains Squat for two hours, switches to Bench, and later switches
back to Squat resumes Squat at **`t` = 2.00**, not at `t` = 0. **Returning to a
lift does not restore its full efficiency, and leaving a lift does not forfeit the
time already banked against it.** Switching is a choice about where the next EV
goes, never a way to re-open a lift's full-rate window.

**[FINAL] None of the five counters is scoped to a build slot, a weight class, a
station or a server.** They are account state, day-keyed, and nothing else.

**[FINAL] All five are persisted and must be safe across:**

| Event | Required behaviour |
|---|---|
| **A reconnect** | every counter reloads from the profile at the value it held. No reset, no re-grant, no back-pay for the time offline (§34.2) |
| **A server change** | identical for the allowances, because none of them lives in session state (§34.5). The new server reads the same five counters and derives the same CN eligibility and the same `H(t)` for every lift; only the rack selection must be chosen again |
| **A daily reset** | a new server-stamped `dayKey` zeroes **all five** on the next read — the CN allowance, the legacy technique record **and** all three time accumulators. `H(t)` returns to full efficiency for every lift. Technique stats are never reset, and running technique keeps earning (5B.7) |
| **A mid-session shutdown or crash** | the counters were already written on each tick, so nothing is lost beyond the unwritten remainder of the tick in progress |

**[FINAL] CN lift selection stays manual.** None of this changes §34.3: the
station never rotates on its own, and the per-lift accumulators exist to **price**
the player's own choice (§34.10), never to make it for them.

**[FINAL] Computed on read.** A station recomputes the current allowance state
from the persisted counters on every read, rather than reacting to events. This is
what delivers the §34.5 transition guarantees, and it is the mechanism behind the
central rule:

> **[FINAL] Changing the selected lift, the technique primary, the station or the
> server NEVER resets the daily CN allowance or any earned technique.** There is nothing to reset, because
> none of it is scoped to any of those things.

**[FINAL] Required safeguards:**

| Safeguard | Why |
|---|---|
| The **day key is stamped by the server**, never derived from a client clock or a client-supplied date | a client-chosen day boundary is an unlimited allowance |
| **Elapsed time is ACTIVE, server-observed station time**, measured by the station from its own session-local record of when it last ticked that player — **never** derived from `lastUpdatedUnix` | a client-reported duration is a client-reported reward; and `lastUpdatedUnix` is an **audit stamp** of the last write, so a profile loaded after three days offline carries a three-day-old stamp — measuring from it would credit offline time (§34.2). Losing the session-local record on a server change credits less, never more |
| **Presence at the station is verified server-side** | §34.3 is otherwise unenforceable |
| **Elapsed time is attributed only to the lift selected at that moment**, server-side | otherwise a client could bank hours against a lift it was not training and reset `H(t)` at will |
| All five counters are **rolled over by comparing the stored `dayKey` to the server's current one**, never by a scheduled job | a missed timer must not hand out a second day's allowance, and a rollover must happen even if nobody was online when the day turned |
| CN accrual is **clamped to the remaining CN allowance** before it is written. (Technique has no allowance to clamp to; it is bounded only by the rack's server-measured, 30-second-per-tick time) | a long tick near the cap must not overshoot 4.00 EV |
| The CN write goes through the single operation `awardTrainingProgression(player, lift, elapsedSeconds)` | it derives EV from the allowance and kilograms from EV, so no caller can get either magnitude wrong — §33.9 and "The training progression award" below |
| **No RemoteEvent, RemoteFunction or dev trigger may write CN, Scale or technique directly** | the §33.12 security boundary, applied to the training channel |
| Technique is stored as a **float** | §34.7's fractional awards |
| A **monotonic** server clock source is used for elapsed time where available | a backwards clock step must not create negative elapsed time |

**[FINAL] The CN allowance is never granted retroactively.** A player who was offline
across a daily reset gets a fresh allowance for the current day and nothing for
the days missed. Allowances do not stack, bank or roll over. Technique, which has no allowance, is likewise never back-paid: offline or absent time earns nothing (§34.2).

#### The training progression award — checkpoint 5B.5

**Three decisions approved for checkpoint 5B.5:**

| # | Decision | Status |
|---|---|---|
| A | **Training EV bypasses the Competition Budget entirely.** It neither spends the three per-lift pools nor is scaled by them. The 4.00 EV daily allowance is the only throttle on training. The budget data is preserved untouched; its own fate stays **[TBD]** (§34.13 item 7) | **[FINAL]** |
| B | **The operation is `awardTrainingProgression(player, lift, elapsedSeconds)`.** The caller never supplies earned EV, kilograms or a timestamp. EV comes from the allowance plan (`TrainingAllowance`, `TrainingEfficiency`); kilograms from the §29.3 formula; the clock is `os.time()` read inside the gateway | **[FINAL]** |
| C | **A weight class with no configured Progression Reference — including 120+ — rejects the whole update.** No CN is awarded and no allowance is spent, not even a pending day rollover | **[FINAL]** |

**The award formula is §29.3's without the budget stage:**

```
earnedEV = the allowance plan's EV: H(t) per lift, clamped to the 4.00 EV account cap,
           split at UTC midnight
deltaCN  = ProgressionReference x BaseProgressRate x earnedEV x Hill(PP before the award)
```

It uses the **live** `BaseProgressRate` (0.00482389). The §34.11 candidate is
**not** activated by this checkpoint.

**[FINAL] One write, all or nothing.** The allowance debit and the CN award are
made together, in one synchronous update to the same profile table, with no
yield between validation and mutation. A rejected update changes nothing: no CN,
no counter, no stamp. Because both land in the same profile, a crash before the
next save loses both together and can never keep one without the other.

| Outcome | Meaning | Written |
|---|---|---|
| `Awarded` | EV was earned and bought CN | CN and all three accounting records |
| `NoProgress` | valid, but nothing earned — cap spent, or zero or negative elapsed time | the accounting records only (rollover and audit stamp); **CN unchanged** |
| `ClockWentBackward` | a stored day key is later than the interval's start | **nothing** |
| `Rejected` | bad lift, time, elapsed time, bodyweight, class, CN or accounting data, or a failed invariant | **nothing** |

**Elapsed time must be at most one day per call** and finite. Each call is a
separate interval; the station of 5B.6 owns the tick period and a tighter
per-tick bound.

**Implementation:** `ProfileOperations.applyTrainingProgression` (pure, tested
by `TrainingProgressionProbe`), wrapped by `PlayerDataService.awardTrainingProgression`.
**It had no caller in 5B.5.** Since 5B.6 its only caller is the gym training
station below; no remote or other timer invokes it.

#### The gym training racks — checkpoint 5B.6 (revised)

**Revised design approved for checkpoint 5B.6.** It replaces the first,
uncommitted 5B.6 implementation (four prompts per station, no GUI, automatic
technique phase). Nothing from that version shipped; the replaced decisions are
listed below so no contradictory rule survives.

| # | Decision | Status |
|---|---|---|
| 1 | **Every rack is a universal training station.** Same menu, same rules, no per-rack scripts. Racks are registered through the CollectionService tag `GymTrainingStation` plus a `StationId` attribute, so the gym can grow to many racks and placeholders can be swapped for models without touching progression code | **[FINAL]** |
| 2 | **One ProximityPrompt per rack, hold E** (0.5 s, configurable) to open the **Training Selection menu**. The server checks presence and availability **before** authorizing the menu, and a free rack is **reserved** for the player while the menu is open | **[FINAL]**; hold time **[PROVISIONAL]** |
| 3 | The menu offers two clearly separate categories: **Competition Number** (Squat / Bench / Deadlift) and **Technique Stats** (Squat Control or Depth Awareness; Start Control or Press Power; Lockout). The player **manually** chooses; the rack never rotates lifts or changes mode on its own | **[FINAL]** |
| 4 | **One player per rack; one rack per player** | **[FINAL]** |
| 5 | **Free players STOP at the 4.00 EV daily CN cap.** No more CN, **no technique points**, no change of mode or lift. The rack stays occupied and shows **"Daily CN Limit Reached — Training Stopped."** The player must manually select Technique Stats to keep training | **[FINAL]** |
| 6 | At the **UTC reset** CN becomes available again (as `TrainingAllowance` already specifies), but a session stopped at the cap **stays stopped until the player presses Start**, and a manually selected technique mode is **never overridden** | **[FINAL]** |
| 7 | ~~Technique can be selected in 5B.6 but earns nothing until 5B.7~~ — **superseded by checkpoint 5B.7**: selected technique **earns**, 2.00 raw/hour split 80/20 (or 100% Lockout), with **no cap**, at any time (§34.7). See "Technique at the racks — checkpoint 5B.7" below | **[FINAL]** |
| 8 | A small purpose-built remote interface (`TrainingRemotes`): one client-to-server request event and one server-to-client state event. See the security model below | **[FINAL]** |
| 9 | **Presence is verified server-side** on menu authorization, on every request and on every tick. The character is **not** anchored | **[FINAL]** |
| 10 | The selection is remembered **only while the player holds the rack**. No schema change, no cross-session persistence | **[FINAL]** for 5B.6 |
| 11 | **Roblox's idle kick is accepted.** It ends accrual like any disconnect. No offline progression and no anti-idle workaround. Whether multi-hour idle training needs a different answer before release is open | **[FINAL]** for 5B.6; release question **[TBD]** |
| 12 | ~~**Two temporary placeholder racks** (plain Parts near spawn). Real models come after 5B.7~~ — **retired in checkpoint 6D.2c** (approved 2026-10-17): the placeholders were replaced by modeled power racks `GymRack_03` and `GymRack_04`, spawned at the same spots from the Git-tracked rack template like every other rack. Rack positions stay configurable in `TrainingStationConfig.GymRacks` until a gym layout is approved. No station rule changed | **[FINAL]** for 5B.6; **[RETIRED]** 6D.2c |
| 13 | Lift attempts stay **independent** of the racks | **[FINAL]** for 5B.6 |
| 14 | Tick **10 s**, at most **30 s** credited per tick, **12 stud** presence radius, **1 s** selection cooldown, **8 requests per 4 s** spam limit | **[PROVISIONAL]** — `TrainingStationConfig` |
| 15 | **Station visuals match the selected lift** (approved 2026-10-18). Every station stays universal (decision 1 unchanged); only what the player **sees** changes. **Every station is the same model: a black ER-style combo rack with a bench** (reference photo `References/Visual Style/Images/Rack_ERCombo_Bench.webp`); the current four-post `PowerRack_01` is to be replaced by it. **Squat:** the bench is hidden, so the lifter never squats through a bench; the lifter is walked out in front of the posts with the bar on their back, **facing the rack**, with a wide stance and toes turned out (user choices 2026-10-19). **Bench:** the lifter lies on the bench, feet on the ground, and the barbell never passes through the rack. **Deadlift:** the bench is hidden and the lifter stands slightly away from the rack, for room to pull; the bar is on the floor in front of the rack and the lifter stands behind it, **facing the rack** (user choice 2026-10-19). **Poses (approved 2026-10-19):** while training, the lifter does **slow repeating reps** of the selected lift (a rep every few seconds, then a rest) with a **barbell and plates** (`Barbell_01`, built before the poses); everyone sees everyone's poses. Animations are keyframed in Blender on an R15 rig and imported into Studio. Visual only: no effect on CN, technique or any station rule | **[FINAL]** rule; implementation **partly done** (2026-10-18, user-tested in Studio): every gym station uses the `ComboRack_01` model; its bench is hidden for squat and deadlift, and its J-cups move to the squat hole for squat (`StationVisuals`). **Poses DONE** (2026-10-19, user-tested in Studio, 2 players): every station has a loaded barbell; the lifter is placed and held per lift (`StationPoses`) and plays a looping rep animation (squat, bench, deadlift; `StationPoseAnimator`), the bar following the hands. Animations are published under the group that owns the game **Rack height follows the lifter (user 2026-12-08, with a photo of a competition rack's telescoping upright: "this part of the bench can extend taller ... if a player is taller they need a taller rack"):** on the new rack and bench the inner post that carries the bar hook slides up and down in the upright, and the game sets it to the lifter's own height for squat and bench (the bar still rests at the shoulder blades for a squat). Looks only; no effect on training rules. To be built with the new rack model. **Size rule (user 2026-12-08, after the first preview looked "too short and wide", with photos of six lifters of every size in a combo rack: "the rack is always around their height"; "the tip of the rack can just be the lifters height, and the barbell alined with their upper chest but lower than neck"):** the tip of the rack (the top of the bar fork's tall rear plate) stands at about the lifter's own height, and the racked bar sits at the lifter's upper chest, below the neck. **Built 2026-12-08 (ComboRack_02, the rack of every station and meet platform; user on its preview: "It looks right"):** the muscle body's rack is set to its own weight class; the block and cartoon bodies keep their two fixed heights. A rack nobody is lifting on rests at the smallest (53 kg) lifter's bench height, its sliding posts all the way down (user 2026-12-08: "make the rack naturally sit like the standing alone model just be the normal rack height of a 53kg lifter"). |

**Decisions replaced from the first 5B.6 implementation:**

| Replaced | By |
|---|---|
| Four prompts per station (Train Squat / Bench / Deadlift / Stop) | one hold-E prompt that opens a menu (decision 2) |
| "No RemoteEvents, no client code, no selection UI" | a temporary ScreenGui and a two-event remote interface (decision 8) |
| At the cap the station **automatically** enters a technique phase and displays it | free players **stop** at the cap (decision 5); automatic fallback is a future Game Pass feature, below |
| After the UTC reset, CN resumes automatically on the same lift | the stopped session waits for the player to press Start (decision 6) |
| 1 s **lift-switch** cooldown | 1 s **selection** cooldown covering lift, mode and primary stat |

**The session.** Holding E at a free rack reserves it in **Selecting**. Start
Training moves it to **Training** (CN or Technique). CN training that hits the
cap moves to **StoppedAtCNCap**. Close hides the menu: from Selecting it frees
the rack; while Training or Stopped the rack stays the player's. Stop Training
credits the interval so far (if the player is still present) and frees the rack.

**How a tick works.** One server loop measures every occupant each tick with
`os.clock()` from that player's previous tick, **moves the tick start forward
before anything else** (so the same seconds can never be counted twice, and time
spent Selecting or Stopped is never paid later), clamps the interval to the
per-tick maximum, and reads CN eligibility from the saved allowance record **at
the end of the interval**. A Training session in CN mode calls
`awardTrainingProgression`; the gateway itself caps the partial tick at 4.00 EV
and splits a UTC midnight. If CN is capped — before the call, or because that
call reached the cap — the session becomes StoppedAtCNCap. A Training session in
Technique mode calls `awardTechniqueTraining` with the same clamped seconds
(checkpoint 5B.7); it has no cap and no day boundary, so nothing stops it.

| Event | Behaviour |
|---|---|
| Manual switch (lift, mode or primary) | whatever was running is credited up to now to the **old** selection, then the new one starts. Per-lift hours are never reset |
| Start CN while capped | refused with the cap message; the current selection is untouched |
| Stop Training | the interval so far is credited if the player is still present, then the rack frees |
| Close | frees an unused reservation; otherwise only hides the menu |
| Death, respawn, leaving range, disconnect | the occupancy ends with **no credit** for the unfinished interval |
| A second player at an occupied rack | refused |
| One player at a second rack | refused until they stop at the first |
| A whole-update rejection (e.g. the 120+ class) | **CN only** (revised in 5B.7): refused when **CN is started**, by a zero-second CN gateway check, with "CN training isn't available for your weight class — Technique training is." The rack and technique stay open to that player. Mid-session any rejected award ends the occupancy |
| A corrupt technique stat (NaN, negative, non-number) | the technique award is refused with **nothing written**, and the session ends with a clear message. The stat is **not** repaired (5B.7) |

**Security model.** A client may only **request**: Start with `{ mode, lift,
primary? }`, Stop, or Close. It never sends a station id (the server knows which
rack the player holds), a position, a duration, a timestamp, EV, CN or a Game
Pass entitlement; a request with **any** extra field or argument is refused, not
ignored. The server validates the mode, the lift and that the primary stat
belongs to that lift (`PullStrength` is never accepted), checks presence itself,
applies a per-player rate limit and the selection cooldown, and measures all
time with its own clock. There is **no remote that reaches
`awardTrainingProgression`**; the tick is its only caller. The menu is opened
only by the server.

#### Future Game Pass — automatic technique fallback — NOT IMPLEMENTED

> **Nothing in this subsection exists in the game.** No purchase, no
> MarketplaceService check, no entitlement and no automatic switching is
> implemented. It is recorded so the 5B.6 stop rule is understood as the
> **free** behaviour, not the only one.

| Rule | Detail | Status |
|---|---|---|
| What it unlocks | When a pass owner's CN training reaches the 4.00 EV daily cap, the rack **automatically** switches to technique training on the **same lift**, using a **primary stat the player configured in advance** | **[TBD]** — later checkpoint |
| Example | Selected CN Squat, preferred primary Depth Awareness → at the cap: 80% Depth Awareness, 20% Squat Control | design intent |
| Conditions | Only while the player is still connected and occupying a valid rack. No offline progression | **[FINAL]** when built |
| What it never does | It never raises the 4.00 EV cap, never changes the CN progression rate or H(t), and never changes the technique earning rate (2.00 raw/hour). It automates only the **choice**; the free player can make the same choice by hand | **[FINAL]** when built |
| Ownership | Checked on the **server** only; a client-reported entitlement is never trusted | **[FINAL]** when built |

**Implementation:** `TrainingStationRules` (pure, tested by
`TrainingStationProbe`), `TrainingStationService` (prompt, menu authorization,
request validation, presence, the tick), `TrainingRemotes`,
`TrainingStationConfig`, the client `TrainingMenuController`, and (since 6D.2a)
`RackSpawner` / `RackConfigurator`, which build every rack from the template.
The temporary `PlaceholderStations` was removed in 6D.2c.

#### Technique at the racks — checkpoint 5B.7

**Approved decisions:**

| # | Decision | Status |
|---|---|---|
| A | **No technique earning cap** of any kind; the raw rate never slows (§34.7) | **[FINAL]** |
| B | Free players stopped at the CN cap stay stopped at midnight until they press Start; **technique that is already running keeps running across midnight** | **[FINAL]** |
| C | 2.00 raw/hour; the raw-to-effective curve is unchanged; no buffs yet, but the earning calculation is centralised (`TechniqueTraining.rawPointsFor`) for future approved ones | rate **[PROVISIONAL]** |
| D | Pairings as §34.7, from `ProgressionConfig.TrainableTechnique`; never PullStrength or a typing stat | **[FINAL]** |
| E | The 120+ class may train technique; only CN needs a Progression Reference | **[FINAL]** |
| F | Technique can be chosen at any time, whatever CN allowance remains | **[FINAL]** |
| — | `techniqueAllowance` stays as unused legacy data; no migration | **[FINAL]** |
| — | Corrupt technique stats are refused (no partial write) and end the session; never silently repaired | **[FINAL]** |

**The award is atomic and server-only.** `applyTechniqueTraining` validates the
lift, the primary, the interval (finite, at most a day) and both target stats
(finite, not negative) before computing anything; computes the raw points and
the new values on locals and refuses any non-finite or decreasing result, or
parts that do not sum to the total; and only then writes both stats with plain
assignments, in one profile, with no yield. It never takes points, EV, CN or a
timestamp, and no remote reaches it.

**The menu shows** the selected primary and secondary, their 80/20 split (or
100% Lockout), the total and per-stat raw rate, every stat's current raw value
(four decimals) and effective value, the raw points earned on each stat **this
rack session** (server-kept, never saved, reset on leaving), and "INCREASING
NOW" while technique runs. It shows **no** technique daily figure, remaining
allowance or countdown. The CN daily allowance line is unchanged.

### 34.13 What section 34 does NOT settle

Recorded so none of it is lost, and so none of it is answered by an implementation
choice:

| # | Open item | Status |
|---|---|---|
| 1 | **Meet duration.** Unspecified in this document and absent from the code. It blocks the active-versus-AFK reward ratio and therefore the validation of every §34.8 number. | **[TBD]** — highest-value missing decision |
| 2 | **The Deadlift typing difficulty rebase**, and the **cosmetic currency reward quantities** for it (§34.9). The two-phase structure and the cosmetic-only rule are **[FINAL]**; both sets of numbers are **[PROVISIONAL]** and do not exist yet. | **[PROVISIONAL]**, no values |
| 3 | **The forgetfulness mitigation.** §34.10 shows weekly switching costs 44 to 58 days. Candidates: a persistent indicator of which lift is selected and for how long; a one-tap switch at the station; or an **opt-in**, player-configured rotating routine — which would not violate §34.3, since what is forbidden is the station rotating on its own, not the player choosing a rotation. | **[TBD]** |
| 4 | **Whether H(t)'s per-lift scoping is intended**, given the 4.00 h versus 5.44 h result in §34.10. | **[TBD]** |
| 5 | **How a meet's technique award is split** across a lift's two stats — evenly, or weighted by which phase the attempt tested. | **Evenly** (built 2026-12-28, §34.8) |
| 6 | ~~Whether 8.44 hours is an intended full daily cycle~~ — **moot since 5B.7**: technique has no cap, so there is no fixed "full cycle". Four hours already yields 84.7% of the CN cap. | **[RESOLVED]** |
| 7 | **The fate of the three Competition Budgets** (§29.9). The 4.00 EV daily cap does **not** resolve them and must not be confused with them: the cap is a daily account ceiling, the budgets are three persisted weekly per-lift pools with a 9.43 EV capacity. They are still attached to nothing. **Training does not use them** — 5B.5 decision A (§34.12) — so that much is settled; what they are for is not. | **DECIDED** (user, 2026-10-29): first kept as the limit on meet CN raises, then replaced by a per-build meet allowance (§33.3b) and **removed in save version 10** |
| 8 | **The fate of Training Energy** (§29.8). Superseded as a CN throttle by decision 2 and by "no hard daily training-hour limit", but still persisted in the schema. Retire it, or give it a different job. | **DECIDED** (user, 2026-10-29): **retired**, removed in schema version 8 |
| 9 | Everything still open in **§33.11** — ~~the Scale challenge curve and cap~~ (decided), ~~maximum-risk meet strategy~~ (decided, §33.3b), eligible-meet definition, ~~Scale across weight classes~~ (decided), and Scale display. | **[TBD]** (partly decided) |

**Not open, for the avoidance of doubt:** the five decisions in §34.1, the single
CN source in §34.2, the station rules in §34.3, the two-phase Deadlift and the
five-stat set in §34.6 and §34.9, the 80/20 split in §34.7, the zero-for-failure
rule in §34.8, and the accounting model in §34.12.

**And, equally for the avoidance of doubt, NOT FROZEN.** Every constant below is
**[PROVISIONAL]** or **[TBD]**, must be implemented as named configuration, and is
expected to move:

| Constant | Candidate | Where |
|---|---|---|
| `BaseProgressRate` | 0.01113418 | §34.11 — the code still holds 0.00482389 |
| `BaseRate`, `FullRateHours`, `K` | 1.00 EV/h, 2.00 h, 2.00 | §34.4 |
| AFK technique rate | 3.50 raw/h (2.00 until 2026-12-28; no cap: **[FINAL]**, 5B.7) | §34.7 |
| Meet technique award and daily cap | 4.00 raw, 60.00 raw/day | §34.8 — also blocked on meet duration |
| Deadlift typing difficulty rebase | **no curve exists** | §34.9 |
| Cosmetic currency rate and cap | **no value exists** | §34.9 |
| Every day count and every hour count | — | §34.4, §34.10, §34.11 |

**The 4.00 EV daily CN cap is the one number in §34 that is [FINAL]**, because it
was approved as a design decision rather than derived as a calibration (§34.1
decision 2).

### 34.14 Implementation dependencies and recommended checkpoints

**Rack time to reach the daily CN cap, for reference:**

| Phase | Hours |
|---|---|
| CN, one lift, 0 to 4.00 EV | **5.4366** |
| CN, split across two or more lifts, none over 2 h | **4.0000** |
| Technique | **no daily cycle** — uncapped at 2.00 raw/hour (5B.7). The former "technique 3.00 h / full cycle 8.44 h or 7.00 h" figures are obsolete |

**Recommended checkpoints, smallest safe step first.** These refine §33.12 step 5
and add the steps this section creates. Each leaves the game playable, and none
should begin before the decisions it depends on:

| # | Checkpoint | Depends on |
|---|---|---|
| 5B.1 | Add the two day-keyed allowance records to the player schema with a migration, written by nothing | nothing — §34.12 shape is [FINAL] |
| 5B.2 | Add the **training EV config**: `BaseRate`, `FullRateHours`, `K`, `DailyCapEV`, and the technique rate and cap, all as named constants (the technique cap was later removed in 5B.7) | 5B.1; values are [PROVISIONAL] by design |
| 5B.3 | Implement `H(t)` and the cumulative-EV integral as a pure, tested module | 5B.2 |
| 5B.4 | Implement the derived-phase allowance reader — spend, clamp, day-key rollover — pure and tested | 5B.1, 5B.2 |
| 5B.5 | Implement `awardTrainingProgression(player, lift, elapsedSeconds)` on the data gateway, server-only, no remote, budget-free — **DONE**, verified in Studio; see §34.12 | 5B.1, 5B.3, 5B.4; §33.9 |
| 5B.6 | Wire the universal gym training racks: hold-E Training Selection menu, server-validated requests, presence check, manual CN lift selection, the accrual tick, **stop at the CN cap** for free players — **DONE (revised design)**, verified in Studio; see §34.12 | 5B.3, 5B.4, 5B.5; §34.13 item 4 |
| 5B.7 | Technique rewards for the manually selected technique mode: the 80/20 (or 100% Lockout) award path, float-stored, **no cap**, 120+ eligible, legacy `techniqueAllowance` kept — **DONE**, verified in Studio (TechniqueTrainingProbe 73/0, TrainingStationProbe 205/0), committed as `5999fa1`; see §34.7 and §34.12 | 5B.4, 5B.6 |
| later | **Game Pass:** automatic CN-to-technique fallback with a player-configured primary stat (§34.12). Never raises a cap or a rate | 5B.7; a monetization decision |
| 6 | The Scale challenge modifier — **DONE 2026-10-29** (§33.4 decisions approved by the user) | §33.4 curve, cap and target |
| 7 | Wire meets to raise Scale | a meet system; §33.7 eligibility; **and the class-scoped build system** per §33.8 |
| 8 | Resolve the Competition Budget — **DECIDED 2026-10-29** (replaced by the per-build meet allowance, removed in schema v10). Training Energy retired in schema v8 | §29.9, §34.13 items 7 and 8 |
| 9 | **Remove `PullStrength`** — schema-version migration, `TypingPhaseConfig` rebase, test updates, and the §3 / §11 / §28 / mechanic-table documentation. **See the migration requirements below** — **DONE 2026-10-29** (schema version 7; PlayerDataProbe 470/0, TrainingProgressionProbe 298/0, TrainingStationProbe 205/0, TechniqueTrainingProbe 73/0) | §34.6, §34.9. Must be **one controlled change**, because a partial removal degrades silently |
| 10 | Meet technique awards — **DONE 2026-12-28** (schema version 49) | §34.8 |
| 11 | Cosmetic currency for Deadlift typing | §34.9; blocked on §34.13 item 2 |

> **Checkpoint 9 is the one with a trap in it.** `PullStrength` is read through
> `attempt.techniqueSnapshot[techniqueStatName] or 0`
> (`LiftAttemptService.luau:173`), and `TechniqueCurve.toEffective(0)` returns the
> curve's base anchor of **10** rather than raising an error -- verified: its assert
> accepts `raw >= 0`, and `TechniqueConfig.EffectivenessCurve` has an explicit
> `{ x = 0, y = 10 }` anchor.
>
> So a migration that drops the field **without** rebasing the typing curves
> produces a Deadlift that still runs, never errors, and is quietly wrong -- every
> lifter silently pinned to the weakest technique the curve can express. That is
> the worst possible failure mode: no crash, no log line, no test failure, and a
> real balance change. The schema change and the rebase must ship together.

#### The `PullStrength` removal — migration requirements

**Implemented in checkpoint 9 (2026-10-29, schema version 7).** This was its
specification; every requirement below is met.

The intended game has exactly five technique stats (§34.6, §34.9). Removing the
sixth is a **schema-version migration**, not a field deletion, and the schema's
own rule is what makes that distinction load-bearing:

> **A migration step must exist for every historical version gap.** `migrate()`
> warns and abandons the profile at its old version if it finds no step for a gap,
> so a missing entry is not a harmless omission — it strands the save.

| # | Requirement |
|---|---|
| 1 | **Preserve a migration step for every historical version gap.** The chain must stay unbroken for the oldest profile the DataStore can still hold |
| 2 | **Do NOT simply delete `migrations[1]`.** It is the version-1-to-2 step, and its *purpose* was to add `PullStrength`, so that purpose disappears — but **the step itself must remain**, as a no-op if nothing else, or every version-1 save is abandoned at version 1 |
| 3 | **Audit and remove obsolete `PullStrength` references from the historical migration bodies** where strict typing and schema correctness require it. Once the `ProfileData` field and the starting-value entry are gone, any surviving reference to them is a `--!strict` type error, so the historical bodies **must** be edited. Edit the **references**; never edit the **version boundaries** |
| 4 | **Preserve valid conversion of historical profiles through the full version chain.** A version-1 profile must still arrive at the new current version with everything else intact: Competition Number, Competition Scale, the five surviving technique stats, the Competition Budgets and their timestamps, Training Energy, bodyweight and meta |
| 5 | **Add a new forward migration that removes the obsolete `PullStrength` field** from profiles that still carry it. Dropping it from the template is **not** sufficient — a saved profile keeps whatever was written to it, so the field must be explicitly removed |
| 6 | **Update the migration tests to validate a final five-stat profile.** The dev probe currently asserts the opposite in several places, including that the version-1 step adds the field at 0. Those assertions become false **by design** and must be retargeted to assert the field is **absent** after migration |
| 7 | **Rebase Deadlift typing difficulty in the same controlled checkpoint** (§34.9), before the removal is treated as complete |

**The order inside the checkpoint matters, and doing part of it is worse than
doing none of it.** The new forward migration is what makes the removal real for
existing saves. The historical-body audit is what makes the code compile. The
rebase is what stops the removal from silently changing gameplay. A checkpoint
that ships any two of the three leaves the game running and wrong, which is the
one outcome the §34.6 note exists to prevent.


---

## 35. Roadmap and big ideas (user, 2026-10-31)

The game's stepping stones: what is built, what the user has decided, the
ideas that still need a design, and the recommended order. Each item says
its status:

- **[APPROVED]**: the user decided it; the details may still be open.
- **[IDEA]**: wanted, but not designed yet.
- **[NOT DESIGNED]**: an area still waiting for its design.

Nothing here changes an earlier decision until its own design is approved,
except where it says so.

### 35.1 Built so far (committed)

- **Lifting:** squat, bench and deadlift, each with its minigames.
- **Training:** the gym's AFK training stations and technique (§34), and the
  Competition Number / Competition Scale progression (§33).
- **Meets:** the Mock Meet (solo) and the **Local meet**, with the awards
  ceremony, working warm-up racks and gym records (§29.10, §30.5).
- **The Starter Gym:** its rooms, props and lighting (§27).
- **The money system** (§30.6):
  - coins, earned at official meets (prize pot, finishing, 9/9, gym records);
  - the Shop with 17 cosmetic items;
  - wearing gear on R15 avatars from MY GEAR.

### 35.2 Cosmetics as a main goal: [APPROVED direction]

The user wants **lots of cosmetics** that players chase for their own sake
(this extends §18's list of cosmetic ideas):

- **Singlets, belts, wrist wraps, knee sleeves:** built (Shop + worn).
- **Plate designs and barbell designs:** new. They show on the player's own
  bar when they lift, at the training racks and on the meet platform.

**Plate designs, bar skins and Christmas gear (built 2026-12-27).** User, 2026-12-27: "Make the battlepass 100 tiers, add a few
crates in the free pass, add more in the premium pass, add bar skins to the crate, and add Christmas's themed gear as well the
deep freeze should be the exclusive premium skin at the end, you should add like a aura for the deep freeze, like a frozen air
aura". Blender models with the sizes of the real plates and bar, pictures in `art/plates/` and `art/bars/`:
- **DEEP FREEZE (ice plates) is the exclusive premium reward at the very end, level 100 [APPROVED]. It has a frozen air aura
  [APPROVED idea; its look is Claude's until the user has seen it]:** cold air pours off the plates to the floor, thin strands
  rise from them, snowflakes fall, frost grows on the floor under each side, and there is a quiet ice sound. It stays at the plates and
  never covers the lifter. Everyone near sees it.
- **The season's crate, the WINTER CRATE, holds plates, bar skins, Christmas gear AND normal gear. CHANGED BY THE USER, 2026-12-27:**
  "Make the winter crate give you duplicates, let's make the winter gear rare, so add a normal stuff to the crate, let's make the
  normal legendaries a little bit less rare for the Christmas crate and make the Christmas stuff the legendary rare drop, and we can
  add a cool Christmas Santa factory cutscene for the Christmas stuff".
  - **Duplicates [APPROVED].** Gear you already have comes again as a second piece (wear it or scrap it, 8,000 coins). Plates or a bar
    you already have can't be used twice, so they pay 8,000 coins [PROVISIONAL].
  - **Normal gear [APPROVED]**, any item of the five coin crates. Chances [PROVISIONAL]: Common 45%, Uncommon 26%, Rare 14%, Epic 5%,
    normal Legendary 2% (a coin crate has 1%): a Lava piece, with its own Lava scene.
  - **Christmas things are the Legendary drop [APPROVED]**, 8% together [PROVISIONAL]: Fresh Baked 0.9, Ugly Sweater 0.8, Yule Log 0.8,
    Gift Wrapped 0.7, Candy Cane bar 0.7, wraps 0.7, sleeves 0.7, Holly Belt 0.6, Space Rock 0.5, Icicle 0.5, Fairy Lights 0.4,
    Santa Hat 0.4, Santa Singlet 0.3. About 1.4 of them in a pass's 17 crates; 76% of players with premium get at least one, 34% on the free row.
  - **Christmas gear has the numbers of a Legendary; the four pieces are the SANTA SET with the same full-set bonus as the Lava set
    [PROVISIONAL].** The hat is looks only. Its belt is the usual 10 mm lever belt, in holly green leather.
  - Luck does not change this crate's chances.
- **THE SANTA FACTORY SCENE [idea APPROVED; look and timing Claude's until the user has seen it].** User: "a north pole and goes inside a
  huge Christmas factory where you can see the Christmas gear be manufactured", Santa "a jolly happy man". North pole at night, through
  the big doors, along the line where the gear is pressed, striped and hammered, a giant powerlifter Santa boxes yours ("HO HO HO! You've
  been lifting ALL year! This one's YOURS!"), the box opens, it lands on you (or your bar), and the light throws you back out of the
  crate. About 37 seconds. It plays the first time you get each Christmas thing; a repeat lands on the reel. A piece of gear has REPLAY SCENE in
  the Inventory.
- The real chances show on WHAT'S INSIDE (in the pass and in the Inventory, before opening) and in the Index.
  WHAT'S INSIDE lists everything: the Christmas things first, then every normal item from the five coin crates with its own
  chance (user 2026-12-27: "for the normal gear area, just add all of the normal stuff").

**How they work (players see them once the pass is live).** A plate design changes the plates and collars, a bar skin the bar; never the
weight, and one of each can be on together. The Inventory's SKINS tab has USE / TAKE OFF; the choice is saved. While its owner is at a
training rack or on the meet platform their bar has their skins and everyone sees them; the next lifter gets their own, or the
CENTRAL ones. A new season gets its own crate in `PlateDesignConfig.Crates`.

Open questions:

- How each kind is earned: the Shop, meet rewards, the Gym-Express pass
  (§35.3), or all three.
- What other players see.
- Performance: each design is one Blender mesh, reused on every bar that
  uses it.

### 35.3 Gym-Express pass (monetization): [IDEA]

- **What it is:** a paid season pass (a battle pass, bought with Robux).
- **Its final, exclusive reward:** a **novelty plate design**, a normal
  barbell loaded with something fun instead of plates (examples from the
  user: a giant cookie, a bowling ball, a meteor, a meatball).
- **Guardrail, already a rule:** purchases never give lifting power. CN never
  comes from purchases (§34.2), and paid items stay cosmetic (§18). Every pass
  reward is cosmetic.

**CHANGED 2026-11-28 (user: "i know i want to add a 'battlepass' like system ... like the game fortnite. Where there
is a free section and premium section"):**
- **A FREE track and a PREMIUM track**, unlocked by playing. The free track gets about half the rewards of premium.
- **Main rewards: WEIGHT (PLATE) DESIGNS** shown on the lifter's bar on the platform, themed by season (for example
  Christmas: plates gift-wrapped, or a Christmas-tree pattern with lights wrapped round them). Premium ends with another,
  exclusive plate design.
- **Seasonal crates** (for example Christmas crates for Christmas skins) come only from the pass, or are bought
  directly with Robux; **the odds are shown before buying** (Roblox's rule for paid random items).
  BEFORE PREMIUM IS SOLD: the game must also ask Roblox's PolicyService (`ArePaidRandomItemsRestricted`) and not sell crates
  (alone or inside premium) to players in countries where paid random items are not allowed. BUILT 2026-12-27: they see no
  offer, and every crate and celebration spin shows each thing's chance.
- **After maxing premium:** more coins, crates and similar (the user first wanted bonus gains there; agreed with
  Claude's push-back that paid stat gains would be pay to win). Also **a few skip-cooking-cooldown passes**.
- **Plate colours:** designs need not keep the IPF plate colours readable (user): the screen above the lifter shows
  spectators the weight, and the lifter's own panels show the numbers.
- **Build order (agreed):** one plate design working end to end first, then the pass, then the crates.
- **CHANGED 2026-11-28 (user: "We don't need to work on the bar designs yet. That's a last step for when the game is
  ready"):** plate designs wait until the game is ready for release. A Christmas-wrapped set is prototyped in Blender
  (art/scripts/build_xmas_plates_01.py; 7 wrapped plates, a gold bow collar with a CENTRAL tag, one texture; not
  uploaded, not approved). The battle pass SCREEN comes first (user: "Perhaps the battle pass ui,gui").
- NOTE (Claude): coins and cooking skips from the paid track are not cosmetic; the guardrail above now applies to
  direct lifting power (no stats, CN or gains from the pass).

**BUILT and LIVE since 2026-12-27 (version 2768). The 45-day countdown starts only when the user says the game is released
(user: "when i say the game is released, then start the countdown of the battlepass event timer").** The numbers and names below
are Claude's proposals, not approved:
- **Season 1 "WINTER LIFT"**, 45 days, **100 levels [APPROVED, user 2026-12-27: "Make the battlepass 100 tiers"]** of 500 pass XP
  each. A new season starts everybody at 0.
- **Pass XP comes from playing:** first meet of the day 300, every meet finished with a total 200, a good lift 30, winning
  a meet 150, a coach's quest 250, a gym job 150, a legendary set's quest 400, the daily reward 100, training 10 a minute
  (300 a day at most). A usual day is about 1,900, nearly four levels, so level 100 takes about 26 such days.
- **CRATES ON THE ROWS (user, 2026-12-27: "dont have premium give normal crates, give that to the free pass", "make it where the
  free lifters get the same amount of winter crates", "make sure the premium players can get the free winter crates and their
  premium golden winter crates"):** 25 season crates on each row, on the same levels: Winter Crates on free, Golden Crates on
  premium. Gear crates only on the free row. Premium players get both rows.
- **Free row in all:** 15,000 coins, 15 gear crates, 3 cook skips, **25 Winter Crates**, the title "Winter Lifter".
- **Premium row in all:** 144,750 coins, 7 cook skips, **25 Golden Crates**, the title "Winter Legend" (level 50), the Deep
  Freeze plates at level 100. (The coins, cook skips and gear crate count are Claude's: [PROVISIONAL].)
- **After level 100 (premium):** every 2,000 XP gives 5,000 coins, and every third time a Golden Crate.
- **TWO CHRISTMAS CRATES (user, 2026-12-27: "a normal christmas crate, and a golden christmas crate, so people who get premium
  just have a higher chance to get the good loot"):** the Winter Crate is on the free row, the Golden Crate on the premium row
  and in PREMIUM PLUS. The same things inside, only the chances differ. The chances
  were set again on 2026-12-30 (§60). Golden Crate (Winter Crate): MYTHIC (the Christmas things) 6% (3%), Legendary
  10% (5%), Epic 14% (8%), Rare 20% (14%), Uncommon 23% (25%), Common 27% (45%).
- **Rewards nobody collected** are paid out as 500 coins each when the season ends (never more than collecting them).
- **BUYING PREMIUM: BUILT 2026-12-27 (user: "Yes, finish it"). PRICES APPROVED by the user the same day:**
  **PREMIUM PASS 599 Robux; PREMIUM PLUS 749 Robux** = premium, half the pass at once (50 levels) and 5 event crates ("premium
  plus lets make it give players half the battlepass, + 5 event crates"). PLUS is sold only up to level 50. Claude's rules, not yet
  confirmed by the user: premium is for one season; bought twice or too late, it is kept for the next season.
- Never CN, stats or gains.

Open questions:

- The price of a season crate bought directly (selling one directly isn't built).
- Whether exclusive items ever come back.

### 35.4 The meet ladder: [APPROVED by the user, 2026-10-31; designed in §35.8]

**Local → Regionals → State → Nationals → Worlds → Sheffield.**

- **[CHANGED BY THE USER, 2026-10-31]:** this replaces the earlier four-step
  ladder (Local → Nationals → Worlds → Sheffield; §15–17, §29.10).
- **Why:** more steps give an average player more goals to reach.
- **Regionals and State are held in the Local meet venue:** a Local meet can
  turn into a Regional or a State meet, which pays the top 3 more.

Open questions, for the ladder's own design (**answered in §35.8**, except Nationals itself):

- **How a meet becomes Regional or State:** by chance? On a schedule (for
  example every few meets)? Announced in advance so players can plan for it?
- **Who may enter:** anyone, or players who qualified on the step below?
- **How the steps lead to Nationals.** Today N Local wins qualify for
  Nationals (`MeetConfig.LocalVictoriesForNationals`); that rule changes.
- **Rewards per step:** prize pot, top-3 bonuses, and later item drops (§30.4).
- **Per step:** the CN raise rules (§33.3b) and records.

### 35.5 DripStone: [DESIGNED IN §35.12, user 2026-11-06; kept for its reasoning]

**A rare item that combines two pieces of gear:** the **look** of one (for
example a singlet with a design the player loves) with the **stat buff** of
another. The player keeps the look they like and the stats they want.

- **It depends on an undecided rule.** Today Shop cosmetics are appearance
  only (§30.6), and gear with real stats is undecided (§30.4, §19). DripStone
  only means something once some gear has stats. So **equipment stats must be
  designed first**:
  - which items can carry stats;
  - where stat gear comes from (meet rewards, per §30.4; **the user's later
    ideas: Shop crates with stat rolls, §35.9, and super-rare equipment,
    §35.10**);
  - how big a buff can be without breaking the CN / Scale balance (§33).
- **Guardrails:**
  - Stats must never be bought with Robux (§34.2). A DripStone only moves
    stats a player earned.
  - If DripStones were ever sold for Robux as a random reward, Roblox
    requires the odds to be shown.

Open questions:

- How DripStones are found (a rare reward from higher meets?).
- What happens to the item whose look or stats are taken.

### 35.6 Not designed yet

- **Origins** (§21) and **Coaches** (§22).
- **The map:** beyond the Starter Gym, the world, other gyms and the meet
  venues for the higher steps.
- **The avatar body:** forcing R15, perhaps one realistic body made for the
  game, and later visible muscle gain and loss (open question, 2026-10-31).
- **Equipment with stats** (§19, §30.4): the user's direction is crates
  with stat rolls (§35.9) and super-rare suits and shirts (§35.10); the stats
  themselves still need a design (§35.11).
- **Meet presentation** (§18): walkout songs, aura, entrance animations,
  titles.
- **Every NPC re-dressed on the muscle body** (user, 2026-12-19, "note to
  self", on the roadmap, not designed or scheduled yet): all NPCs (referees,
  loaders, spotters, announcers, crowd, shop and gym people, computer lifters)
  (the gym's staff and members: BUILT 2026-12-23, §48)
  get the muscle bodies (§38) instead of the old blocky ones, and real clothes
  that fit their job, e.g. referees in suits. Clothes follow the garment rules
  (CHARACTER_ART_DIRECTION.md: garments, not skin copies; approved bodies
  untouched). Coaches keep their own looks and heights.

### 35.7 Recommended order (Claude, 2026-10-31; the user decides)

1. **A short playtest check of what is built:** gear during real lifts, two
   players, phone performance with several geared players.
2. **Design the meet ladder (§35.4): DONE, see §35.8.** It is the most connected decision. It
   sets what every step pays, where rare drops such as stat gear and
   DripStones come from, and what a player works toward. Regionals and State
   reuse the Local venue that is already built, so they are the cheapest new
   content once designed.
3. **Decide on equipment stats** (§30.4, §19), yes or no and how big. That
   unlocks the DripStone design (§35.5).
4. **Plate and barbell designs** (§35.2): first a few in the Shop, made in
   Blender. This builds the cosmetic pipeline the pass needs.
5. **The Gym-Express pass** (§35.3). It needs a source of pass points,
   enough cosmetics and the Robux product.
6. **Design sessions** for Origins, Coaches, the map and the avatar body,
   whenever the user is ready. Each one can change what the steps above pay
   or unlock, so none of them is built before its design is approved.


### 35.8 The meet ladder — design (user, 2026-10-31, picked from options)

The steps below Nationals (§35.4). Every choice was the user's pick from
options. Numbers marked **[PROVISIONAL]** are starting values, tuned after
playtesting.

**[CHANGED BY THE USER, 2026-10-31]:** ladder points replace "10 Local wins
unlock Nationals" (§15, §29.10, `MeetConfig.LocalVictoriesForNationals`).
This takes up the old note's worry that needing wins frustrates players who
keep meeting stronger lifters.

#### Regional and State meets in the Local venue

> **[CHANGED BY THE USER, 2026-11-01]:** State is no longer rolled in the
> Local venue; it moves to its own arena (§36). Ladder points qualify for
> State, per weight class (§36.3). Regional stays as below.

| Question | Decision |
|---|---|
| **How a meet is upgraded** | **At random, announced early.** Each scheduled Local meet has a chance to be a **Regional** (about **1 in 4**) or a **State** meet (about **1 in 10**) **[PROVISIONAL]**. The roll happens when the meet's sign-ups open, about 10 minutes ahead. The sign-up desk, the lobby board and a server message show it straight away ("The next meet is a STATE MEET!"), so players can rush to join a big one. |
| **The venue** | The same Local venue. Its signs, screens and awards backdrop show the meet's level (LOCAL / REGIONAL / STATE). |
| **Who may enter** | **Anyone** who signs up, at every level. Roblox servers are small, and this keeps upgraded meets from failing for lack of lifters. |
| **Start rules** | Unchanged from the Local meet (§29.10): at least 2 real players, or no meet. If an upgraded meet does not start, the next meet rolls again: the level is not kept **[PROVISIONAL]**. |
| **Lifting, judging, CN** | Unchanged at every level for now; the CN raise rules (§33.3b) are the same **[PROVISIONAL]**. |

#### What the top 3 get at Regional and State meets

- **A bigger prize pot,** shared by place exactly like a Local meet (§30.6):
  **Regional ×2, State ×3** **[PROVISIONAL]**. The finishing, 9/9 and gym
  record bonuses stay the same.
- **Titles and trophies:**
  - 1st, 2nd and 3rd earn "Regional Champion / Runner-up / 3rd Place" (and the
    same for State).
  - Titles show on the lifter's card and STATS screen, and the top 3 hold a
    trophy on the awards podium.
  - This needs a place in the save for titles (a new save version).
- **A rare drop chance, later:** once rare items exist (stat gear §30.4,
  DripStones §35.5), the top 3 at upgraded meets get a chance at one. The
  higher the level, the better the chance. Not built until those items are
  designed.

#### Ladder points: how a player reaches Nationals

- **Points per official meet:**

  | Result | Points |
  |---|---|
  | 1st place | 3 |
  | 2nd place | 2 |
  | 3rd place | 1 |
  | Finishing with a total (on top of any place) | +1 |

  - The whole amount is multiplied by the meet's level: **Local ×1,
    Regional ×2, State ×3**.
  - A bomb-out, leaving early, or a Solo / Mock Meet earns nothing.
  - **[PROVISIONAL]** numbers.
- **Qualifying for Nationals:** reach **25 points** in a season
  **[PROVISIONAL]**. That is about **15 meets** for an average player. A
  player who always finishes but rarely places needs about 20 or more; a
  player who often wins needs fewer. Steady progress either way.
- **Seasons: monthly,** in step with the monthly Sheffield cycle (§32.1).
  Points reset when a season starts, and qualifying counts for that
  season's Nationals. The ladder stays alive for everyone every month.
  *(Changed 2026-11-01: a new season now keeps half the points, see "Kinder
  to new and impatient players" below.)*
- **Kinder to new and impatient players** (user, 2026-11-01, "Yes, all
  three"; the target now qualifies for State, §36.3). All numbers
  **[PROVISIONAL]**:
  - **First State: 10 points.** A player who has never qualified for State,
    in any class or season, needs only **10** points. After the first
    qualification the normal **25** applies. The save counts qualifications
    (`career.stateQualifications`).
  - **Perfect meet: +1 point.** Finishing with every attempt a good lift
    (9/9) adds 1 point before the level multiplier, so it is +2 at a
    Regional. This rewards clean lifting, not just strength. The result
    screen says "(9/9 bonus)".
  - **Half the points carry over.** When a season starts, each class keeps
    **half** its points from the season just before (rounded down, and
    always under the target, so nobody starts a season already qualified).
    Points from older seasons are gone.
  - Why: with meets every 10 minutes, a player who always finishes but
    rarely places needed about 20 meets (over 3 hours) for a first State.
    The newest players, the most likely to quit, had the longest grind, and
    late-month joiners had no chance before the reset.
- **Once qualified:**
  - the player can still enter every Local, Regional and State meet and earn
    coins, titles and drops;
  - extra ladder points stop for that season;
  - nobody is ever locked out.
- **Local wins players already have:** each saved win (`career.localWins`)
  becomes **3 points**, a Local 1st place, in the first season, once, when
  the save is updated. `career.localWins` stays as a lifetime statistic.

#### Not decided here

- **Nationals itself:** where it is held, how often, the format, rewards, and
  how it leads to Worlds. That is the next design session. Worlds and
  Sheffield stay as designed (§31, §32).
- **The exact season boundary:** use the Sheffield cycle's (§32.1).
- **How titles look:** the lifter card, the STATS screen, the podium trophy.

#### Build order

1. **Meet levels in the Local venue:**
   - the random roll and its announcement (desk, board, server message);
   - the signs showing LOCAL / REGIONAL / STATE;
   - the prize pot multiplier;
   - titles and trophies, with a new save version for titles.
2. **Ladder points and seasons:**
   - points saved per season, and the qualified flag;
   - turning old Local wins into points;
   - points on the result screen and STATS ("Ladder: 14 / 25 for
     Nationals").
3. **Nationals:** design session, then build.
4. **Rare drops:** once stat gear and DripStones are designed.

> **Step 1 built (2026-10-31), trophy uploaded:**
> - **The level roll:** each meet's level is rolled when its sign-ups open
>   (`MeetLevelConfig`).
> - **Announcements:** a Regional or State meet is announced to everyone in
>   the server with one news line and a **GO** button to the venue. The lobby
>   card, the sign-up desk's monitor, the hall banner and the awards backdrop
>   show the level and its perks.
> - **Pay:** the prize pot is multiplied by the level.
> - **Titles:** the top 3 earn a title, saved in their career (save version
>   15). Titles show on the lifter's platform card and on STATS.
> - **Trophies:** the top 3 hold a gold, silver or bronze trophy (a Blender
>   model with CENTRAL on its base) on the awards podium, once the model is
>   uploaded.
> - **Local wins** still count toward Nationals until ladder points (step 2)
>   replace them.

> **Step 2 built (2026-11-01): ladder points and seasons.**
> - **Points** are paid exactly as the table above says, for every official
>   meet finished with a total (`MeetLevelConfig.Ladder`). The result screen
>   shows "+4 ladder points: 16 / 25 for Nationals", then "QUALIFIED FOR
>   NATIONALS!", then "Already qualified for Nationals this season".
> - **Seasons are calendar months in UTC for now** (November 2026, December
>   2026, ...). The Sheffield cycle has no dates yet (§32.1), so the month is a
>   stand-in until it does **[PROVISIONAL]**. A new season starts at 0 points.
> - **Saved in the career** (save version 16): the season, its points, and
>   whether the player qualified.
> - **Old Local wins became 3 points each**, once, counted in the first
>   season the player earns points in. `career.localWins` is kept as a
>   lifetime statistic (the big screen still shows "3x LOCAL CHAMPION").
> - **STATS** shows "NATIONALS 14 / 25" with a bar, or "QUALIFIED", and how
>   many days the season has left. A qualified lifter's big screen at a meet
>   shows "QUALIFIED FOR NATIONALS".
> - **Qualifying unlocks nothing yet:** Nationals itself is step 3.

### 35.9 Shop crates with stat rolls: [DESIGNED IN §35.12, user 2026-11-06; kept for its reasoning]

**Crates at the Shop.** Opening one is two rolls:

1. **What item:** a singlet, wrist wraps, knee sleeves or a belt.
2. **Its stats, by rarity:** from **Common** (small stats, a small technique
   bonus that makes lifts a little easier) up to **Legendary** (a lot of
   stats and a big technique bonus).

**This changes approved rules,** so it needs its own design and the user's
sign-off before anything is built:

- **[WOULD CHANGE §30.6]:** today Shop items are appearance only. Crate items
  would carry stats, so this decides the old open question "equipment with
  stats" (§30.4, §19): yes, from crates (and from rare equipment, §35.10).
- **Balance:** technique bonuses make lifts easier. That touches the minigame
  difficulty (§33.4) and technique training (§34.6–34.8). Bonuses need caps so
  a Legendary helps without making training or meets pointless.

**Guardrails (existing rules):**

- **Stats are never bought with Robux** (§34.2, §18). Crates that roll stats
  are opened with **coins earned by playing**.
- If any crate were ever sold for Robux, Roblox requires the odds of every
  result to be shown, and it would be pay-to-win. Not recommended.

**How it connects:**

- **DripStone (§35.5)** becomes meaningful: crates are a source of stats to
  move onto a look the player prefers.
- **The look and the stats are separate rolls.** So the Shop's plain
  cosmetics (§30.6) and the Gym-Express pass's cosmetics (§35.3) can stay
  looks-only.

Open questions:

- The rarity tiers and their odds (Common, Uncommon, Rare, Epic, Legendary?).
- Which stats exist: technique bonuses only, or also something like a small
  CN or Scale help? (CN has exactly one source, training, §34.2, so a CN
  bonus is ruled out unless that rule changes.)
- How big each tier's bonus is, and whether bonuses stack across slots.
- The crate price in coins.
- Duplicates (what a roll of something already owned gives).
- Whether a stat item can be sold or rerolled.
- How stats show in MY GEAR and on the Shop card.

### 35.10 Super-rare equipment: squat suit, bench shirt, deadlift suit: [DESIGNED IN §35.12, user 2026-11-06; the drop chances below stand]

**The rarest items in the game:** the supportive gear of equipped
powerlifting:

- a **squat suit**;
- a **bench shirt**;
- a **deadlift suit**.

They can drop at **every official meet**, more often the higher the meet:

| Meet | Drop chance [PROVISIONAL] |
|---|---|
| Local | 0.01% |
| Regional | 0.1% |
| State | 0.5% |
| Nationals | 1% |
| Worlds | 10% |
| Sheffield | 25% |

Open questions:

- **Who rolls:** every lifter who finishes with a total, or only the top 3?
  Once per meet or once per lift?
- **What they do:** a big help on one lift (as in real equipped lifting)?
  How big, without breaking CN, Scale and records (§33)?
- **Records:** real powerlifting keeps raw and equipped records apart. Do
  equipped lifts count toward gym and world records (§31)?
- **Wearing them:** a new worn model each, made in Blender like the other gear. (Which ones replace
  the singlet: corrected in §35.12.)
- **Trading:** can they be traded? (No trading system exists.)
- **Showing them off:** a server-wide announcement when one drops?

### 35.11 Order, updated for §35.9–35.10 (Claude, 2026-10-31; the user decides)

The ladder build continues first: step 2 (ladder points and seasons), then
Nationals. Crates (§35.9) and the super-rare equipment (§35.10) both need **one
shared design session for gear stats**: the stat list, the size of each bonus,
the caps, and how stats change the lifting difficulty. That session also
settles DripStone (§35.5). **Held 2026-11-06: §35.12.** Building crates comes after it. The equipment's drop
chances by meet level are ready to plug in once Nationals, Worlds and
Sheffield meets exist.

### 35.12 Gear stats, crates, DripStone and rare suits: [APPROVED by the user, 2026-11-06, picked from options; gear, crates, rare suits and knee wraps built, DripStone not yet]

**Why it stays fair:** gear makes a lift easier to perform and technique faster to train. It never raises
Competition Number: the modifier system has no way to touch it (`ModifierChannel`). Stats are never bought with
Robux (§34.2): crates cost coins earned by playing, and the odds are always shown. Numbers are [PROVISIONAL].

**This changes §30.6, and replaces buying (user, 2026-11-06: "remove the ability to buy knee sleeeves belts, wrist
wraps, and singlets. i just want them to be able to unlock it through crates"):** belts, knee sleeves, wrist wraps and
singlets can't be bought any more. **Crates are the only way to get gear, and every piece has stats.** The Shop sells
only crates. What a player already bought stays theirs, wearable for its look, with no stats. Stats and looks are kept
apart (§19), so the gear can be rebalanced without touching its models.

**What gear does.** Each piece has two stats, set by its rarity:

| Rarity | Crate odds | Technique bonus | Technique training speed | Scrap value |
|---|---|---|---|---|
| Common | 60% | +1 | +2% | 50 coins |
| Uncommon | 25% | +1.5 | +3% | 100 coins |
| Rare | 10% | +2 | +5% | 200 coins |
| Epic | 4% | +3 | +7% | 400 coins |
| Legendary | 1% | +4 | +10% | 800 coins |

- **Technique bonus:** added to effective technique (10 to 99.5, §34), so minigames get easier. It can't pass the ceiling.
- **Training speed:** technique training only, **never CN**, capped at **+25%** in total.
- **Where it works:** everywhere you lift: meets, Mock Meets, warm-ups and practice.

**Which piece helps which lift (like real lifting):**

| Lift | Pieces that help | Most from a full Legendary set |
|---|---|---|
| Squat | Knee sleeves, belt, singlet | +12 |
| Bench | Wrist wraps, belt, singlet | +12 |
| Deadlift | Wrist wraps, belt, singlet | +12 |

Training speed counts the pieces that help the lift being trained. (The first choice had the belt off bench and a
smaller singlet, but that left bench with 2 pieces and no lift reaching +12, so the user picked this instead.)

**Crates:**

- **500 coins each**, sold at the Shop. Meets pay about 100 to 400, so roughly 2 meets per crate, and a Legendary takes
  about 100 crates on average.
- **One crate per item (user, 2026-11-06: "I want every item to have its own crate, like a belt crate, wrist wrap crate,
  singlet crate, knee sleeve crate"):** the player chooses the crate, so they choose the item. This replaces the first of the
  two rolls this section first approved, which picked the item at random. **What is left to chance is its rarity,** on the
  same odds in every crate, and its look, from the Shop's existing looks for that item. All four costing the same is Claude's
  choice, open to change: belts and singlets help all three lifts, wraps two and sleeves one, so they may need different prices.
- **Every piece is its own item,** so there are no duplicates.
- **Scrap:** any piece can be scrapped for the coins above. On average that returns about 99 coins per crate, so a
  crate really costs about 400 and scrapping can't pay for more crates.
- **Normal stat gear comes from crates only,** not as a meet reward (settles §30.4).
- **Opening is a spinning reel (user, 2026-11-06, shown a CS:GO case opening: "remake our crate opening to have a animations
  like that"):** gear cards race past a marker with a tick for each card, slow over about 5.5 seconds and stop on the prize; a
  tap skips it. Our own look, with our gear on the cards and a bar in each card's rarity colour. **The reel is only a display:**
  the server rolls and saves the piece before it starts, and the other cards are rolled on the same odds, so it never fakes a
  near miss.
- **[CHANGED BY THE USER, 2026-11-29] Buying and opening are separate:** "When a player buys a crate I want them to have to go
  to inventory, and press on the crate to open it. Because when they open it, then the character opening the crate animation
  plays, then the little animation where you can see what the crate lands on plays. So what this means for the shop, is The
  left section is the crate options, and the right section can just be the photo of a crate." **Built 2026-11-29:** BUY CRATE
  at the Shop (still at the counter, press again to confirm) puts an unopened crate into the INVENTORY (a new CRATES tab;
  crates of a kind stack); OPEN there rolls on the server (the opener's luck applies when opening), then the opening plays in
  the world (below), then the reel, then the piece with WEAR / SCRAP / CLOSE. The Shop's right half is the crate's picture
  in its colour. Free rank crates (§41) are **claimed** at the Shop into the Inventory the same way. **[CHANGED BY THE USER,
  2026-11-29] The character opens it:** "Make it where he just puts it down. then opens it": the character starts holding
  the crate at the waist, sets it down, flicks its two latches open and leans back as the lid flies up (about 2 s, the
  animation Crate_Open; built and published 2026-11-29). The crate is sized to fit between each body's hands. The old
  drop-in (below) remains only as the fallback if the animation can't play. No free skip (§40.3: the skip pass, built 2026-12-28, §57).
- **The crate's intro, before the reel (user, 2026-11-06):** the crate drops onto a lifting platform with a thud, rattles, its
  latches snap and its lid flies up, then a circle of light fills the panel and fades to show the reel, about 2 seconds, and the
  same tap skips it. Each crate has its own colour and big lettering (user: "the difference is too subtle ... like CENTRAL
  Belts"): CENTRAL over BELTS on navy, WRAPS on red, SINGLETS on teal, SLEEVES on charcoal.

**The rare suits' plan (user, 2026-11-06; the cutscene and the test are BUILT, the skin crates are NOT, they wait for skins):**

- **Getting one:** only by winning it as a drop. **Stats: technique only.**
- **Skin crates:** owning a suit unlocks crates that reroll **just its cosmetic**, never its stats, unboxed for **a lot of coins**.
- **A cutscene when one drops:** the coach says "You should use this... Let me see you try it on i have to know if you can handle it"
  (the user's words). **How it plays (user, 2026-11-06):** the player gets the drop, all UI disappears, the coach walks up and really hands them
  the suit, hands on it. **The shot stays on that moment, with the real coach beside the player, facing them and never turned to the screen.** A
  comic-style dialogue pops up over it: a big portrait of the coach, their name, their line and the player's two answers.
- **A test they must pass (the user's picks, 2026-11-06):** the player **must** take the gear to a mock meet and beat the minigame: **three
  attempts in the gear on its own lift, at 100%, 105% and 110% of their Competition Number, rounded down to the weight step (so on a small
  number two can match: 25 gives 25, 25, 27.5), and all three must be good.** **The suit is locked
  until they pass:** it can't be worn. **If they fail they keep it but must wait 24 hours** to try again.
- **Built with Claude's choices, open to change:** the cutscene plays after the meet's awards, and "Let's do it." or "Not yet." can be chosen (MY
  GEAR has the same button). The test starts from anywhere the player is free. The first miss ends it. The 24 hours count from when a try
  starts, so walking out can't dodge a fail. It saves only its result, never Scale, Total, Competition Number or coins, and doesn't use the
  mock meet's cooldown. Passing once unlocks every suit of that kind, and it stays on. A suit can be scrapped while locked. The drop's news
  line still shows at the meet.

**Crate types and rarity looks, the user's idea (2026-11-06, "for your information"; NOT BUILT, skins come later, "I need a lot more skin ideas"):**

- **Two crates by stat:** gear has two stats, technique (performance in a lift) and stat gain (training speed). Because competing gives
  so many stats, a **"Competitor Crate"** would target the competitive stat and a **"Strength Crate"** the stat gain stat. Not settled: how these sit
  with today's one crate per item, and whether each rolls only that stat.
- **What each rarity looks like:** **Commons** are the models built so far. **Uncommons** are the current Epic and Legendary looks.
  **Epics** get actual skins and models of their own, for example a "tungtungsahur" singlet. **Legendaries** get VFX on them.

**DripStone** (§35.5): puts one piece's stats onto another piece's look, of the same item type.

- A meet reward: about **5% for each of the top 3** at Regional meets and up.
- The piece that gives its stats is **used up**, so stats can't be copied.

**Rare suits** (§35.10, drop chances as listed there):

- **Squat suit, bench shirt, deadlift suit:** **+15 technique on their one lift.**
- **How they are worn (corrected by the user with photos, 2026-11-06: "Your supposed to wear you singlet over ur bench shirt
  ... Squat suits are just way tighter singlets, same as deadlift suits"):** the **squat and deadlift suits are very tight
  singlets**, so each replaces the singlet while worn and on other lifts you lose the singlet's bonus. The **bench shirt is
  worn under the singlet**, in its own slot, so it replaces nothing. With Legendary gear that makes up to **+23** on squat and
  deadlift and **+27** on bench; the bench's extra +4 is to watch once it is live.
- **The bench shirt pushes the arms forward (user, 2026-11-06, with a photo):** a player wearing it stands with their arms held
  out in front, as a real shirt forces them.
- **How they look (user, 2026-11-06: "way more texturized ... very rough ... rough and 3d modeled ... cannot just be a flat
  plane"):** rough stiff canvas with real depth: creases, doubled straps, raised stitching, rolled hems, sewn patches.
- **Redesigned from the user's photos (2026-11-29, References/Equipped Gear, uploaded as gear v15):** the **suits are the
  approved singlet's cut** (high round neck, wide piped straps, high armholes, crotch covered), two-tone (a centre panel
  narrowing to the crotch, straps, sides and legs in the side colour), legs to mid-thigh (the deadlift suit's shorter);
  construction, not decoration (user 2026-11-29: "not just random lines ... creases and patchwork ... highlight the core
  areas"): one clean seam along each side of the centre panel and a hip seam curving from the crotch over each hip (a
  shade off the dark panels, raised), soft creases from the crotch over the hips, no gold thread, one white chest emblem. The **bench shirt is skin-tight with no gap at the armpit**, sleeves to just above the elbow,
  thick dark collar and cuffs, a stitched chest panel with a big CENTRAL logo (left off when a singlet or suit is worn over
  it) and a dark back and sides; its item picture shows the arms held forward. The **knee wraps** are a thick strap wound
  in overlapping turns, each turn's edge standing out, a bold stripe along it. All of it in the rough canvas, with raised
  stitching and hems and compression creases.
- **KNEE WRAPS ARE OUT OF THE GAME FOR NOW (user, 2026-12-28:** "make sure players cant just unlock a knee wrap ... knee wraps are going to a completly different thing, like a whole new crate, when i say to make em. so remove them from the shop"**).** No crate, reward or text gives them; the shop sells four gear crates. They come back only when the user says so, in a new crate of their own. A pair a player already has stays theirs.
- *Before that:* **Knee wraps are a new item of their own (user, 2026-11-06),** not part of the suits: a striped strap wound round the knee.
  They have **their own crate, the fifth** (500 coins, the same odds), and are worn **in place of the sleeves**, helping squat as sleeves do
  (Claude's suggestion, accepted when the user approved the upload).
- **Built with Claude's choices, open to change:** a suit gives **no training speed** and scraps for **5,000 coins**. Suits drop
  **only at meets that pay a prize pot**, not alone with computer lifters, so nobody can farm them. A dropped suit arrives **even with a
  full inventory**. The news is the one quiet line at the top of the screen and the chat, as records are (§31.6).
- **Who rolls:** every real lifter who finishes with a total, once per meet. A drop is announced to the whole server.
- **Records:** suit lifts **count for everything**, gym records and official bests included (user's pick; real
  powerlifting keeps raw and equipped apart, and the user chose not to here).
- **Normal gear** counts as raw, like belts and sleeves in real meets.

**Built 2026-11-06 with Claude's choices, open to change:** a player holds at most **100 pieces**, and a full inventory has to scrap
before opening another crate; a worn piece has to be taken off before it can be scrapped; the crate's model appears only in the
Shop's opening intro, not standing in the gym. The deadlift's typing pull is pure player skill and ignores technique, so gear helps its lockout, not its pull.

**Still to decide when it is built:** the DripStone screen; whether a piece being used up can be worn at the time; trading (no
trading system exists).

**To watch once it is live:** suits and Legendary sets on gym records, since a lucky drop could put a record out of
others' reach; and the coins against crate prices. Each piece needs no new model unless it has a new look; the three
suits each need a worn model made in Blender.

**The coach says his two lines out loud (user 2026-12-23):** "like someone who sees potential like a scout ... like someone
waiting for the user to get strong enough and now is the time." Each of the four coaches in his own voice; the answers
show when he has finished speaking.

### 35.13 The blacksmith, cursed gear: [IDEA, user 2026-12-27; the FIRST UPDATE AFTER RELEASE, not designed, not built]
The user: "im going to add like a blacksmith type thing where players can go and take normal crate items and do like a curse on
their gear where it makes another lift harder, but the benefits outweigh the bad. Which will lead to players wanting to unlock
the good legendaries from the crates." and "the blacksmith idea will be the first update after release".
- What is decided: normal crate gear only; a curse makes another lift harder; the good side is bigger than the bad side.
- Why: it gives crates a purpose, so many free crates in the battle pass are fine.
- To ask before building: what a curse costs, whether it can be taken off, whether the curse is chosen or random (random and
  paid would need its chances shown), how it counts at meets and for records, and how it sits beside DripStone (§35.12).

## 36. The State Championship: its own venue (user, 2026-11-01)

**[CHANGED BY THE USER, 2026-11-01]:** State is no longer a random upgrade of
the Local meet (§35.8). The user's reason: a new player's first meet could
turn out to be State, and they would only lose and get nothing. State gets
**its own venue** and **its own way of running**. Regional stays as built
(an upgrade of the Local meet). **The Local venue's State roll was turned
off on 2026-11-01** (user's pick; `MeetLevelConfig` State chance 0). Until
the arena exists there are no State meets, except when forced in Studio for
testing.

### 36.1 The user's vision (recorded as given; details still to design)

**The venue: a big indoor arena** (user's reference photos, 2026-11-01: a
domed college arena with a brick base and arched entrances outside; inside,
tiered seats all round, a big screen cube hanging over the middle, the lifting
floor in the centre with platforms side by side, screens behind each
platform, judges' tables, a warm-up area on the floor, barriers between
areas, camera stands).

**What the 7 reference photos show** (re-sent 2026-11-01; written down here
because pasted photos do not stay available between sessions):

- **Outside:** a round building. A two-storey **red-brick base** with a row
  of **three big round arches** at the entrance (dark doors inside them) and
  a flat grey cornice; above it a **pale cream drum with vertical ribs**
  (pilasters) all the way round and a few small square windows; on top a
  **shallow dome** in pale pinkish beige with a thin white edge ring. Grass,
  two round trees and a picnic bench in front.
- **The bowl:** **seats all the way round** a rectangular floor, in a lower
  and an upper tier, steep, with aisles (stairs) between sections and metal
  handrails at the front of each tier. One arena has **dark navy seats**,
  another **bands of red, orange and yellow** by tier. A **lit ad ribbon**
  (an LED band) runs round between the tiers; **press boxes / suites** sit
  on the top ring; seat sections on the floor's short ends.
- **The roof:** a **dome of steel lattice** (a criss-cross truss pattern)
  seen from inside, washed in **blue/purple light**, with a **ring of
  spotlights** round its edge and lights on the catwalks.
- **Hung over the middle:** a **centre-hung video cube** (big screens on
  each face, a smaller lit ring under it), **vertical speaker stacks**
  hanging beside it, a big **flag** hanging from the roof, and a row of
  **championship banners** round the top rim. Big name signs on the end
  walls ("LOUISIANA" in the photos: ours say our own names).
- **The floor:** a **grey mat** over the arena floor with a darker centre
  aisle. Platforms each have a **tall numbered board / screen behind**
  (6, 7, 8 in one photo), **judges' tables** with chairs in rows facing the
  platforms, **white divider boards** between areas, **sponsor boards**
  round the floor's edge, **warm-up racks round the outside** of the floor
  (red racks with plates on the floor beside them), long tables along the
  sides, and a **lifting stage** at one end with a scoreboard banner over it.
- **Cameras:** **video cameras on tripods** in the front row of the stands,
  aimed at the platforms.
- Real logos and brands in the photos (sports drinks, sportswear, the state
  name) are replaced by CENTRAL and the game's own names, in the game's
  colours.

- **4 racks (platforms)**, so the venue can be big and each platform easy to
  watch.
- **A screen above each rack** showing the lifter's minigame **live**: when a
  lifter walks up to a weight, spectators watch them play their minigame on
  the screen above.
- **Slower than Local and Regional meets,** made to be **fun to watch**.

**Showing off (each one unlocked from crates, §35.9):**

- **Minigame customization:** different UI designs for the minigames.
- **Struggle effects:** for example, a squatter who stays in the control game
  a long time starts crushing and cracking the floor under them.
- **Failure animations:** for example, a failed squat makes the lifter
  explode.
- **Walk-outs:** the lifter walks out to the platform in their own style,
  with their own theme music. The user's idea: a gamepass that lets a
  player paste a music id.
- **Celebrations after a lift:** for example, a backflip with a voice line
  (pre-made).
- **Dances, emotes and every other show-off item come from crates.**

**Spectators help their lifter:**

- Once State opens, players **jump between spectate zones**, one per rack
  area.
- **Screaming in voice chat fills a bar** that makes the lifter's minigame
  easier. It scales with how many players are spectating.
- **Spectators who scream earn bonus coins.**

**A fair, competitive top of the ladder:** State, Nationals, Worlds and
Sheffield must feel competitive and fair, and give players a reason to grind
in their weight class and stay in it. This reopens the ladder points
(§35.8) for discussion.

### 36.2 Problems to solve before building (Claude, 2026-11-01)

- **Voice screaming:** Roblox's newer audio system can measure how loud a
  player's voice is, but only on that player's own device. So the game has
  to trust what the device reports, and a cheater could fake it. Voice chat
  is also only for verified players aged 13 and up, so many players could
  never help. It needs a server-side cap on the help and the coins, and
  probably a second way to cheer that works without voice (for example, a
  HYPE button to tap). It must be tested in a prototype first.
- **Pasted music ids:** since Roblox made most uploaded audio private (2022),
  most pasted ids will not play in this game, and pasted songs can be
  copyrighted. A curated list of licensed tracks (Roblox's free licensed
  music) works reliably. To decide.
- **Crates:** show-off crates bought with Robux must show the odds of every
  item (Roblox rule for paid random items). Looks-only items (animations,
  emotes, UI designs) are not pay-to-win; the spectator help bar and lift
  difficulty must never be bought.
- **The live minigame screens:** possible. The server already runs each
  lift; it would send the lifter's minigame state (bar position, cue, timer)
  to everyone watching, about 10 to 20 times a second for up to 4 lifters,
  and each screen redraws it. Cheap enough.
- **Performance:** a big arena is costly. Seats are built from a few reused
  meshes, the crowd is cheap, and effects like the cracking floor are
  limited in size and time.
- **Few players per server:** a State meet needs enough qualified lifters
  at the same time. Who may enter, and whether State gathers lifters from
  many servers, decides whether meets can fill (§36.3).

### 36.3 Decisions (user, 2026-11-01, picked from options)

| Question | Decision |
|---|---|
| **Who may enter State** | Players who reached the season's **ladder points** target (§35.8's points from Local and Regional meets). Claude recommended a qualifying Total; the user chose points. |
| **Per weight class** | **Yes.** Ladder points belong to the weight class they were earned in. Qualifying in 74 kg lets a player enter State in 74 kg only; switching class starts that class's season at 0. This gives players a reason to stay in a class. |
| **Where State runs** | **A State arena in every game server**, next to the gym. Qualified players in that server lift; everyone in the server can watch. |
| **State in the Local venue** | **Turned off now** (2026-11-01). |

**[WOULD CHANGE §35.8, follows from the above]:**

- Ladder points now qualify for **State**, not Nationals.
- Points are kept **per weight class**. Built step 2 keeps one account-wide
  ladder (save version 16), so a save change moves them per class. Old
  points (from Local wins) go to the class the player is in at that moment.
- **How Nationals is reached** (from State results?) is decided in the
  Nationals design.
- The target (25 points) and the multipliers stay **[PROVISIONAL]**.

> **Built (2026-11-01): per-class ladder points.** Save version 17 keeps
> one ladder per weight class (`career.ladders`). A meet pays points to the
> class the lifter weighed in at. The old account-wide points moved to the
> player's current class. The result screen says "+4 ladder points: 16 / 25
> for State (74 kg)" or "QUALIFIED FOR STATE (74 kg)!". STATS shows "STATE
> LADDER 16 / 25" for the class the player is in now, with "74 kg class ·
> season ends in N days". A qualified lifter's big screen shows "QUALIFIED
> FOR STATE". Qualifying unlocks nothing yet: the State arena is not built.

> **Built (2026-11-01): kinder qualifying** (§35.8 "Kinder to new and
> impatient players"). Save version 18 adds `career.stateQualifications`.
> Old saves count each qualified class ladder once. The first State needs
> 10 points and later ones 25. A 9/9 meet pays +1 (times the level), and a
> new season keeps half of the season just before, under the target.
> STATS shows the player's own target ("STATE LADDER 4 / 10").

### 36.4 Decisions: how a State meet runs (user, 2026-11-01, picked from options)

| Question | Decision |
|---|---|
| **When State runs** | **On a timer:** a State meet starts every **20 minutes** if at least **2 qualified players** signed up at the State arena's sign-up desk, like the Local meet (§29.10). Fewer than 2: no meet, and sign-ups carry to the next start. **[PROVISIONAL]** times |
| **Placing** | **One ranking by IPF GL points** for everyone, as at Local and Regional (§37.4 "Points", changed by the user 2026-11-06), ties by more good lifts, then lighter bodyweight. The **top 3 overall** get the State titles. Class winners are shown too. Lifters still enter only in the class they qualified in (§36.3) |
| **What State pays** | All four: the **bigger coin pot** (×3 the Local pot, `MeetLevelConfig`); **titles and trophies** for the top 3 (already built); a **Nationals spot** for the top 3 (the details come with the Nationals design; **[CHANGED BY THE USER, 2026-11-17]:** 10 top-3 State placings earn the spot, see "The Nationals spot" below); and a **State finisher badge** for everyone who finishes with a total, for that season. **[CHANGED BY THE USER, 2026-11-16]:** no finisher badge; instead a **numbered State Champion badge** for the **winner** only (see "Built (2026-11-16)" below) |
| **The format ("slower, big stage")** | **4 racks, one lifter at a time** (user, 2026-11-01, settling "one main platform" vs §36.1's 4 racks): each of the 4 lifters has **their own rack**, with its live screen above and its spectate zone, and they lift **in turn**, lightest bar first in each round as in real meets, with the camera and the big screens on each lift. **At most 4 lifters** per meet, about 20 minutes. **[PROVISIONAL]**: with more than 4 sign-ups, the first 4 lift and the rest carry to the next meet |

> **Built (2026-11-01): the arena, step 1 (visits).** The State arena
> stands in every server, far from the gym, with its **entrance building
> across the plaza in front of the gym, facing the gym's doors** (there is
> no ground beside the gym: the plaza ends at x and z ±256). Hold E at its
> middle doors to go in (you arrive on the main stand's walkway); the EXIT
> beside the arrival takes you back where you came from. Anyone may visit
> and look round; the stands are walkable (hidden slopes), and spectators
> may hop the low wall onto the floor. **The meet area** (inside the
> barricades round the racks, the warm-up area included) **is closed to
> everyone but the lifters competing in the meet** (user, 2026-11-01): its
> walls cannot be jumped over. The 4 racks read RACK 1–4 left to right
> from the main stand; their gantry screens say "RACK n · STATE
> CHAMPIONSHIP" until the State meet draws the live minigame there.

> **Built (2026-11-06): the State meet itself.** Every 20 minutes at the arena, sign up at its desk or in the MEETS list (qualified
> in your class, §36.3); it needs 2 lifters, at most 4 lift and the rest carry over, and there are never computer lifters. (Replaced 2027-01-01 for State: computer lifters fill it, §66.)
> **Each round (user 2026-11-06, choosing between two earlier decisions):** everyone sits on their bench and picks their weight there,
> then the bar goes **strictly lightest first**, one lifter at a time. On their turn a lifter gets up, chalks up at their stand and walks
> out, then walks back and sits down. So the choice is locked in before the turn, rather than made on the turn as first asked for
> (memory of 2026-11-06). It pays the x3 pot, titles and trophies for the top 3 as already built. Each rack's screen shows its
> lifter's name, lift, weight and result. **Not built yet, in this order:** the finisher badge, the Nationals spot, then show-off items
> and spectator help (§36.5). **[Update 2026-11-16]:** the badge is built (as the numbered State Champion badge, below); next is the
> Nationals spot. **[Update 2026-11-17]:** the Nationals spot is built (below); next is the Nationals design, then show-off items.

> **[DECIDED BY THE USER, 2026-11-16] The numbered State Champion badge (replaces the finisher badge).** Asked about the badge's
> look and where it shows, the user changed it: "instead of State finisher Nov 2026, it should be ... the number of total state's ...
> so if the game has 1000 state meets ever played, the next player would be, '#1001 State Champion'", then "No finishers, just state
> champions, people who win state." Picked from options:
> - **Who:** only the State meet's **winner** (1st place, in a meet that pays in full). Runners-up and finishers get no badge.
> - **The number:** **one counter for the whole game** (every server), **never reset**: every badge ever given takes the next number.
> - **Seasons:** **one badge per season** (calendar month), collected: "NOV 2026 · #1001 STATE CHAMPION". A second win in the same
>   month gives **no new badge or number** (the title still counts up as before).
> - **Where it shows:** the **STATS screen** and the **meet screens' fun-facts strip**. No name tag over heads.
> - **Roblox profile badges (user's addition):** "Local meet winner", "Regional meet winner", "State meet winner", for **1st place in
>   a meet that counts as a win** (enough real players, not solo or the Mock Meet), one per level, given once.

> **Built (2026-11-16): the numbered State Champion badge and the win badges.**
> - **Saved** in the career (save version 26, `career.stateChampionBadges`: month -> number). The winner's meet save adds this
>   month's badge, then the server takes the next number from the game-wide counter (a DataStore `IncrementAsync`, which Roblox runs
>   one at a time across servers, so no two winners share a number). If the counter can't be reached the badge waits ("number on
>   its way") and is numbered a minute later or when the player next joins; the count can skip a number, never repeat one.
>   **Players who already won State** got their November 2026 badge in the save change; it is numbered when they next join, in the
>   order they come back. Studio counts on its own key, so tests never use up live numbers. Server-side only: no client can ask for a
>   badge or a number (`ChampionBadges`).
> - **The awards:** as the camera reaches the winner, a gold medal pops up low on everyone's screen in the hall over turning rays,
>   "STATE CHAMPION #1001", their name and "NOV 2026 · the 1001st State Champion ever", with the big reveal sound, and the rack callers
>   say "Please welcome State Champion number 1001, NAME!" over the speakers. The result line reads "New badge: #1001 STATE CHAMPION ·
>   NOV 2026".
> - **STATS:** the newest badge is a gold medal (number, month, red STATE CHAMPION ribbon) pinned on the avatar's corner, "x3" when
>   there are more; pressing it lists every month's badge. **Meet screens:** "#1001 STATE CHAMPION · NOV 2026 (+2 MORE)" in the
>   fun-facts strip.
> - **Roblox badges:** the code gives them after a counting win and, on joining, for wins a player already had. They switch on when
>   their ids are filled in `MeetLevelConfig.WinnerBadgeIds`. **The user made all three on 2026-11-16 and they are ON:** "Local
>   Meet Winner!", "Won Regionals!" and "State Champion!" (made on the Creator Dashboard).

> **[DECIDED BY THE USER, 2026-11-17] The Nationals spot.** Asked what earns a spot and how long it lasts, the user added "a
> special twist. to qualify for nationals, you need to place top 3 in state 10 times." Picked from options:
> - **A placing:** a **top-3 place at a State meet** that pays in full, finished with a total, but **never for more than half the
>   lifters in that meet** (rounded up), so a small meet can't hand everyone one: 2 lifters give 1 placing (the winner), 3-4 give
>   2, 5 or more give 3. **[PROVISIONAL]** numbers (`MeetLevelConfig.Nationals`).
> - **The spot: 10 placings** in one weight class earn that class's Nationals spot (the class the lifter weighed in at, as §36.3).
> - **Placings never reset with the month** (the user's pick over "reset monthly" and "half carries over"): they add up until 10.
> - **How long the spot lasts:** "you keep it until you compete at a national meet, once you compete at a national meet, at the end
>   of the month then you get reset." So the spot is kept however long it takes; when the month of the player's first Nationals
>   meet on it is over, that class goes back to 0 placings and no spot.
> - **Old results:** State places from before 2026-11-17 do **not** count (the user's pick); everyone starts at 0.
> - **Then Nationals itself** is designed next (the user's pick: "Spot + design Nationals").

> **Built (2026-11-17): the Nationals spot.**
> - **Saved** in the career (save version 27, `career.nationals`: class -> placings, spot, month of the first Nationals meet on
>   it). Only the server counts a placing, from the meet's own result (`ProfileOperations.addNationalsPlacing`); no client can ask
>   for one. `markNationalsCompeted` is ready for the Nationals meet to call when it exists.
> - **At the meet:** the result line says "Top 3 at State: 4 / 10 toward Nationals (74 kg)", "NATIONALS SPOT EARNED (74 kg)!"
>   or "You already hold a Nationals spot", and for a top-3 place in too small a meet "3rd place counts toward Nationals with 5+
>   lifters". At the awards, after the State Champion badge, a card slides up **on that lifter's own screen only**: "TOWARD
>   NATIONALS" with ten diamonds (the new one pops in with the good-lift lights chime), or "NATIONALS SPOT EARNED!" all gold over
>   turning rays with the big reveal sound.
> - **STATS:** a NATIONALS row under the State ladder: "4 / 10" with a bar, or "QUALIFIED" ("Kept until you compete at
>   Nationals"). **Meet screens' fun-facts strip:** "QUALIFIED FOR NATIONALS" or "4 / 10 TOWARD NATIONALS".
> - **Admin panel:** PLAYER STATS has a NATIONALS PLACINGS box (0-10) for testing.
> - **Qualifying unlocks nothing yet:** Nationals itself is the next design.

> **Built (2026-11-07): the live minigame on the rack screens.** While a lifter lifts at the State meet, their rack's screen shows their
> minigame as they play it: the squat's track and marker, the bench's closing ring with MASH! and HOLD!, the deadlift's letters, and the
> timing check's ring with WAIT... and NOW!, in the same colours as on the lifter's own screen. Their name, lift and weight run along the
> top, and it ends on GOOD LIFT or NO LIFT, then goes back to their card. The State meet only, as §36.1 asks: Local and Regional screens
> stay as they were. It decides nothing: the lifter's client sends only numbers, which the server checks, and any words on the screen come
> from the server, so nobody can put their own text on a big screen.
> **A second screen for the benches (user, 2026-11-07):** the big screens face the stands, so each rack also has one on the back of its
> banner, facing its benches, low enough to watch sitting down. It shows the same card and the same live minigame.
> **[CHANGED BY THE USER, 2026-11-08]:** "for realism" the lifters' side matches the spectators': the card and live minigame are up
> high on the back of the gantry's screen. The lower board on the banner's back now shows the rack's **lifting order**: who is up, on
> deck, in the hole and the next ones, with their weights.
> **Watching is from your own view, no WATCH button (user, 2026-11-07):** spectators watch the lifter in the world from wherever they
> stand or sit, seeing the lifter and their game on the arena screens at the same time, and cheer them on in voice chat. Do not add a
> button or an overlay that puts another lifter's game on the watcher's own screen.

> **Cheering (user, 2026-11-08). This fills in §36.1's "Spectators help their lifter" and settles §36.2's voice question:**
> - **Where:** State meets and up (Nationals and later, when they exist). Not Local or Regional (user's pick).
> - **Who cheers:** spectators standing in a rack's **watching zone** in the stands, and other lifters watching **from behind that rack's
>   coach**. Never the lifter themself. **Voice only (user's pick):** players without voice chat can watch, but cannot fill the bar or earn.
> - **[CHANGED BY THE USER, 2026-11-08], the zones:** the spot behind the coach was too small. **For lifters the whole meet area is a
>   cheer zone**, and they **pick which lifter to cheer for** (< and > on the bar) when more than one is up; **one lifter at a time**.
>   **For spectators each rack's zone in the stands is as wide as its side referees, cut off at the gap** lifters walk out of, so in a
>   busy meet nobody stands in two racks' zones.
> - **The cheering bar:** cheering through voice chat in a rack's zones fills that rack's bar; more people cheering fill it faster. When it
>   maxes out, the lifter's lift gets easier.
> - **How much easier: a second discount, not a doubled one.** It's based on the lifter's own gear Technique on that lift, like "30% off,
>   then an extra 30% off" giving 51% and not 60%: a full bar adds bonus x (1 - bonus / 100). Gear with +15 gets +12.75 more (+27.75 in
>   all, not +30). **A lifter with no stat gear counts as +5**, so a full bar adds +4.75 (user's pick). It never passes the technique ceiling.
> - **Coins:** if the lift is good, everyone who helped fill the bar gets **coins equal to that lift's GL points** (the weight times the
>   lifter's GL factor, the points meets rank by, §37.4). For example, a 200 kg squat by an 80 kg lifter is about 28 points, so 28 coins (user's pick).
> - **Fairness [Claude, 2026-11-08]:** Roblox measures voice loudness only on the cheering player's own device; the server hears nothing.
>   So the server checks that a cheerer is in a zone, has voice chat and isn't the lifter, limits how fast one person can fill the bar, and
>   pays only for good lifts by someone else. A cheater could still fake their own loudness for a friend: that is the limit of voice.
> - **Built (2026-11-08).** The zones are invisible; walk into one while that rack's lifter is up and the bar pops up at the top of the
>   screen: **"CHEER FOR <NAME>"** (user 2026-11-08), with your own microphone's level beside it. The bar opens when the lifter is called
>   up to chalk and closes when they sit back down; after the lift it shows GOOD LIFT or NO LIFT. A full bar gets a roar from the crowd.
>   The lifter sees only a short note, "THE CROWD IS BEHIND YOU! +4.75 TECHNIQUE". **[Claude's numbers, to tune after a real voice
>   test]:** one person yelling fills the bar in about 10 seconds, several in as little as 2.5; quiet, it drains over 30 seconds; coins
>   need at least 2 seconds of full-voice cheering into that attempt.
> - **Two parts (user 2026-11-08), built 2026-11-09 now that entrances and lift setups are longer:** a bar maxed out before the lifter
>   starts their minigame makes **both parts** of the lift easier. Once the lifter is already in the minigame, the crowd has to **cheer
>   again and fill the bar again** for the second part to get the buff. [Claude's reading, as built: when the minigame starts, a bar that
>   isn't full goes back to empty; filling it during the first part helps the second. A full bar stays full and helps both parts.] The
>   bar says so: "FILL IT BEFORE THEY START!", then "AGAIN! FILL IT FOR PART 2!"; full, "BOTH PARTS EASIER" or "PART 2 IS EASIER". The
>   lifter's note adds "ON YOUR NEXT PART" for a refill. The crowd's roar still comes once per attempt.

> **[CHANGED BY THE USER, 2026-11-06]: the State meet's format.** After playing the build above, the user changed it. This replaces §36.4's
> "4 racks, at most 4 lifters" and "one lifter at a time" across the arena, and the "stuck on the bench" of the note above:
>
> - **Between meets the floor is empty:** the racks, banners, benches and meet area go away. Only the sign-up desk and small weigh-in
>   booths with a shower curtain stand there. When the meet starts, those go. The booths are **scenery for now**; weigh-in stays automatic
>   (the user's pick), so signing up from the MEETS list still works.
> - **The timer restarts when a meet finishes** (20 minutes to the next), rather than running on a fixed clock. **[Claude's reading]**
> - **One rack per 10 lifters signed up** (1-10: one rack, 11-20: two, and so on), **at most 4 racks, so 40 lifters [Claude's pick]**. Still at
>   least 2 lifters and never computer lifters (replaced 2027-01-01: 1 lifter is enough, computer lifters fill it, §66). **The racks run at the same time**, each with its own order, lightest bar first, one lifter at
>   a time on that rack; everyone is ranked together (user's pick). A full rack takes about 37 minutes.
> - **Waiting lifters are free:** after a lift they celebrate and walk to the bench and sit, but they can get up and roam, and practise at the
>   warm-up racks. **When their turn comes they are brought back automatically**, so nobody loses an attempt by being away (user's pick).
> - **Nobody steps onto a platform but the lifter. [DECIDED BY THE USER, 2026-11-27]** ("Players can step onto the platform. Make
>   sure players cant do that, they can only be on the side, and behind the platform to kinda spectate"): an invisible fence
>   round every meet platform (Local, Regional, State), too high to jump; the lifter is walked on and off by the game.
> - **Benches where nobody sits or walks inside anybody. [DECIDED BY THE USER, 2026-11-18]** (after the same fix at
>   Nationals, §39: "Yes, fix State"). The seats were 2.4 studs apart and the slimmest body is 2.74 wide. Now the seats
>   are **4.4 apart** (the widest body, 4.31). A rack has up to 10 lifters but only 34 studs of width, so they sit in
>   **two rows of up to 5, both facing the lifting order board**: the front row first, the back row only when a rack has
>   more than 5 lifters. Each row has a **walking lane** in front of it (as at Nationals); the back row's lane is the
>   aisle between the rows, and its lifters walk **round the end of the front row**, never through it. To make room,
>   **both rows of warm-up racks moved back** (8 and 4 studs); none was taken out. (Claude's layout, for the user to
>   change.)
> - **A new worker at each rack** calls out who is up, who is on deck and who is in the hole. **Out loud too (user 2026-11-07), with each lifter's own name**, by Roblox's
>   text to speech; a screen hears only its own rack's caller, or the nearest. If Roblox gives no voice for a line, the speech bubble still says it.
> - **The lifter walks up first and the coach follows behind to watch (user 2026-11-07),** at every meet (§37.5).
> - **The user wants different entrance animations (2026-11-07):** today's walk is "so bland and everyone has the same walk". Not built yet.
>   **[DECIDED BY THE USER, 2026-11-08]:**
>   - **An entrance is a walk style plus a hype moment:** a lifter walks out in their own style (for example a swagger, a bouncy hype walk
>     or a slow stomp), then stops at the platform's edge for a short hype move before the bar (for example chest slaps and a roar,
>     tightening the belt, a flex or a neck roll). The longer entrance is what the two-part cheering rule (§36.4, Cheering) waits for.
>   - **One default for now, the rest from crates:** the system and a few entrances are built, but players own only the default until
>     crates exist (§35.9). Every entrance is saved per player, so crates only have to hand them out.
>   - **Walk styles at every meet; the hype moment at State and up,** so Local meets (8 platforms at once) don't get longer.
>   - **Computer lifters get a random walk style** at Local meets, so the room isn't all the same walk.
>   - **[Claude, 2026-11-08, to judge in play]** The State walk out is about 55 studs, and a walk style looks right only at its own,
>     slower speed (3.5 to 5.5 studs a second against the usual 9), so all the way it would add up to 10 seconds to every attempt.
>     **The walk style covers the last 16 studs**, out on the platform; before that the usual walk. With the hype move an entrance is
>     about 6 seconds longer than today's walk. The first four: **STANDARD** (the usual walk, a belt tug and a clap; everyone's),
>     **SWAGGER** (swagger walk, double biceps flex), **HYPE** (bouncy walk, chest slaps and a roar), **STOMP** (slow heavy walk, a
>     neck roll and a point at the bar). Until crates exist the admin panel's PLAYER STATS page hands them out, to test.
>   - **[DECIDED BY THE USER, 2026-11-08], after Claude studied two elite meet videos (SBD Sheffield 2026, Avancus Houston 2026):**
>     "These major celebration changes will be for State, Nationals, Worlds, Sheffield. Local and regional meets are specifically for
>     grinding quickly and efficiently." The big presentation (the arena wall reacting with the lifter's name, record attempts and NEW
>     RECORD; a darker arena with the active platform spotlit; the crowd chanting the lifter's name; the coach's ritual before the walk
>     out; more celebration styles; lifter introductions; stakes on the big screen) belongs to **State and up only** (Nationals,
>     Worlds and Sheffield don't exist yet). **Local and Regional meets stay quick:** nothing is added that makes them longer.
>   - **[DECIDED BY THE USER, 2026-11-08] Local and Regional walk-outs:** "I don't want their entrances to be flashy and long but
>     right now it is too bland, and not smooth." Walk styles stay at every meet. The fix: (1) **smooth walking** at every meet:
>     every walk (out, back, coaches) eases into its stride, eases into a walk style, slows into the stop and turns smoothly, drawn
>     every frame on each player's screen (it stuttered before); (2) the user chose **a quick "game face"** over the last steps of
>     the walk out at Local and Regional (where no hype move plays): two chalky claps, then both hands tap the belt, arms only, so the
>     legs keep walking; it ends as the walk does and **adds no time**. Everyone does it, players and computer lifters.
>   - **[DECIDED BY THE USER, 2026-11-10] The arena wall and the dark arena (State and up), the first of the presentation:**
>     - **The centre cube follows the biggest moment (user's pick):** up to four racks lift at once, so all four of its screens show
>       one lifter. First a **GYM RECORD ATTEMPT** on the bar (the screen turns red, with what is tried); then a record just broken,
>       **NEW GYM RECORD!** flashing gold; then another big moment just made (TAKES THE LEAD!...); then a lift's result (GOOD LIFT /
>       NO LIFT); otherwise the lifter up with the most riding on it, the stakes in the strip. Equals swap every few seconds; with
>       nobody up it says STATE CHAMPIONSHIP.
>     - **Dark for the whole meet, lit racks (user's pick):** from the meet's start to its end the arena is dark and its bowl lights
>       low; a rack with a lifter on it (called up to sitting back down) is spotlit bright, idle racks stay dim. Only for players
>       inside the arena; normal again when the meet ends.
>     - **[CHANGED BY THE USER, 2026-11-10] Easier to see:** the cube was hard to see (55 studs up, over the racks), so the **two big
>       side-wall signs show the same moment too**, and the cube **hangs lower** (its screens 43 studs up, was 55) so it sits in view
>       from the seats (user's pick).
>     - **Built 2026-11-10** (`StateArenaShow`, `StateArenaLights`). The rest of the list is built too: the coach's
>       ritual and the celebrations (2026-11-11); lifter introductions were dropped by the user (2026-11-11).
>   - **[CHANGED BY THE USER, 2026-11-10] The crowd's chant, NOT the lifter's name:** "i dont think the ai voice could say the names
>     clearly, and in a good way. So instead ... stomps, claps, the chant can be 'Lift Or lose' 'Squat it up' 'Press it up' 'Lift it
>     up' 'This all you'" (reference: a game's "sudden death" music, for its feel only: the beat is our own). From a lifter's walk out
>     until their lift's result, everyone in the arena hears the crowd stomp, stomp and clap (116 BPM), and a chant on every loop: the
>     lift's own (SQUAT IT UP / PRESS IT UP / LIFT IT UP), then LIFT OR LOSE or THIS ALL YOU, in turn. The beat is built and in the
>     game (own work). The chants are made with ElevenLabs (user's go-ahead, 2026-11-10) and word-checked: LIFT OR LOSE, SQUAT IT UP
>     and THIS ALL YOU are in the game; PRESS IT UP and LIFT IT UP wait for the user to pick a take by ear (the word check could not
>     confirm any).
>   - **[CHANGED BY THE USER, 2026-11-10] Only on third attempts:** "I want the chants to play when ... someone is on a 3rd
>     attempt and if they make the lift they get number one, the chants is 'Lift or lose' when someone is on a normal 3rd attempt
>     the normal lift chants." The stomp-clap beat and chants play only from a lifter's walk out on a third attempt until its
>     result. If making the weight they chose would put them in first place (passing everyone ahead of them, the same check as
>     the card's "TO TAKE THE LEAD" / "FOR THE WIN"), the crowd chants LIFT OR LOSE every loop. On any other third attempt it
>     chants the lift's own chant (SQUAT IT UP / PRESS IT UP / LIFT IT UP) and THIS ALL YOU in turn (THIS ALL YOU alone while that
>     lift's chant is not made yet). With several lifters out at once, LIFT OR LOSE wins; otherwise whoever walked out last.
>   - **[CLARIFIED BY THE USER, 2026-11-10] It starts at the chalk:** "when it is third attempt, i want the chants to start
>     playing while the lifter is in its animation on putting on chalk." The beat and chants start when the lifter is called up
>     and starts chalking up at the chalk stand, not at the walk out, and go on until the lift's result.
>   - **[CHANGED BY THE USER, 2026-11-10] One mix, faster, one chant:** the first chants "dont blend in with the background
>     audio enough ... You can hear where the audio starts, and theres like a tiny stutter" and were nothing like the
>     reference; then "Rebuild as one mix", and "the clap is too slow. its it needs to be quicker and more repeatable. Remove
>     'this all you' from the audio. just make the chants repeat whatever lifts main chants is more often and with the faster
>     claps." Each chant is now one finished stereo loop (art/scripts/make_chant_mix.py): the stomp, stomp, clap beat at 144
>     BPM with the chant stacked into a whole crowd, all in the same arena echo as the background crowd, the chant on every
>     other bar. THIS ALL YOU is gone. A normal third attempt repeats its lift's own chant (SQUAT IT UP / PRESS IT UP / LIFT IT
>     UP); a third attempt for first place repeats LIFT OR LOSE.
>   - **[CHANGED BY THE USER, 2026-11-10] Deadlift has two chants:** "the bench's chant shoulder of been 'PRESS IT UP' Deadlift is
>     'lift it up' 'pick it up'". Bench repeats PRESS IT UP; deadlift's loop has LIFT IT UP and PICK IT UP in turn.
>   - **[CHANGED BY THE USER, 2026-11-11] No lifter introductions; the coach's ritual as a cinematic:** "We dont need lifter
>     introductions. We can do coach ritual before the walk out." Reference: https://www.youtube.com/watch?v=dHn-gvJpzPU (Austin
>     Perkins at the IPF World Classic 2026), for its camera angles and scene changes: "once it is the lifters turn to lift, the
>     camera angle changes and a little cinematic scene plays ... the coach talking to the lifter WHILE the lifter is chalking
>     up, then walking out with the coach ritual, slapping the back, shouting etc." Studied (2026-11-11): every change is a hard cut, slightly
>     handheld, the background soft; before each attempt a profile close-up of the face with a caption (attempt and weight),
>     over the coach's shoulder while they talk, detail inserts (hands, belt), from behind with the coach's hand on the back,
>     following from behind toward the lit platform, a low side shot crossing the stage, then wide for the lift. The user's
>     choices: **every turn at State and up** (Local and Regional unchanged); the coach's words **as text only** (no voice);
>     **a Skip button after the first time each meet** (the first turn always plays it). Only on the lifter's own screen.
>     **Built 2026-11-11** (LocalMeetConfig.Ritual, MeetRitualShot, MeetCinema, MeetLiftMoment): about 7.6 s at the chalk
>     stand (Face with the caption, OverCoach with the coach's line, Hands, SendOff: the coach goes round, slaps the back twice
>     and shouts), then the walk out low behind them and low from in front to one side; black bars, every other screen and the
>     staff tags hidden meanwhile. It replaces the State walk out's earlier in-front shot.
>   - **[DECIDED BY THE USER, 2026-11-11] Celebrations from real meets:** the user sent 15 meet videos (IPF Worlds 2026,
>     Sheffield 2024-26, highlight reels): "pay attention to the camera angles, the coach 'rituals', the lifters before stepping
>     on the platform, the lifters walking up to the platform, the pre-lift rituals, the celebrations, the setup rituals ... how
>     everyone sets up and how they move their body with the bar, because when we start working on having actual builds for the
>     game these are going to be your references". All 15 were studied frame by frame into `References/Clip Study/` (an index,
>     six notes files and a Celebration Catalogue of 71 celebrations and 13 coach moves). Then: "Make all the celebrations you
>     want, make sure i can click through them to inspect ... I will most likely make celebrations unlockable through crates.
>     Make sure there is tons of emphases on these celebrations ... if their is a REALLY dramatic celebration, you can add
>     cinematic to them like the coach ritual cinematic specially with the lightings". The user's choices: a **viewer screen**
>     to click through and quick-watch them, **only the admin for now** ("in the future when these celebrations become
>     unlockable, a player should be able to skim threw them knowing what they could unbox"); until crates exist **one default
>     for everyone** after a good lift at State and up; **computer lifters follow the same rules** (none lift at State today,
>     §37, so they keep their cheer at Local and Regional).
>     **Built 2026-11-11** (CelebrationConfig, CelebrationService, client CelebrationViewer and CelebrationCinema;
>     art/scripts/celebration_rig.py and celebration_animations.py): 19 celebrations, each a real lifter's, uploaded:
>     the Default (Chalk Clap & Pump), 3 Common, 3 Uncommon, 3 Rare, 4 Epic and 5 Legendary. Two Common/Uncommon ones play
>     over the walk back (arms only), as real lifters never stop walking. The **Legendary** ones each have a cinematic on the
>     lifter's own screen: hard cuts through shots taken from the videos' camera work, the coach ritual's film look, and the
>     lifter lit for it (a coloured key light, a white rim light, a tint, more haze). The viewer: the admin panel's
>     CELEBRATIONS tab; a copy of your own avatar on a lit stage plays each over and over (3/4, FRONT, SIDE, SLOW-MO), the
>     list by rarity, where each came from, and PLAY ON ME (plays it on your real character, cinematic included).
>     **Sounds (user: "Yes, make them", 2026-11-11), then [CHANGED BY THE USER, 2026-11-11] no voices:** "We dont need
>     voices for the celebrations, just have the sound affect like knee thumping and stuff, just make them very clear and
>     smooth". Only the body's sounds: knees hitting the platform, a jump landing, sitting down, light foot taps (hops,
>     prances, steps) and a firm stomp, plus the chalky clap; each starts right on its hit and dies away like a real impact,
>     on its moment in the animation, heard from the lifter by whoever is near.
>     **[CHANGED BY THE USER, 2026-11-11] One sound track per celebration:** "Take all these celebrations, have
>     elevenlabs make sound affects for it. The sound affects are just very off putting." Then: "Make sure the audio lines
>     up with the animation, send eleven labs the animations so they can line up properly and match each other." Each
>     celebration has its own ElevenLabs take, made at its exact length from a prompt of its moves in order (ElevenLabs'
>     sound effects only take text here: there is no video-in for sound, only for music), then edited so its hits land on
>     the animation's own frames, and played in step with the animation on every screen (it follows where the animation
>     actually is, even when it loaded late). The separate body sounds remain only as a fallback.
>     **[DECIDED BY THE USER, 2026-11-11] Effects:** "add vfx to the celebrations, Like a movement/wind affect, more chalk, a
>     visible yelling affect, like a shouting visual etc." Wind trails off the hands through fast arm moves (and off the
>     feet in the air) with chalk shaken off them; the shout made visible as rings and speed lines blasting from the mouth
>     for as long as each roar lasts; dust rings at stomps, landings and knee drops; bigger chalk puffs, and a full chalk
>     cloud on the record jump's clap. White with a dark ink edge so they read in a bright room and the dark arena. Drawn on
>     each player's own device (not in the viewer's stage, which can't show particles: PLAY ON ME shows them).
>     **[DECIDED BY THE USER, 2026-11-11] Unlocking celebrations: the celebration spin.** "lets make celebrations unlockable, in
>     this corner at the dumbell area, remove this bench and dumbells. and replace it with a npc, this will be our first npc as
>     a placeholder for now, but make it where u can hold e on it, the celebrations screen pops up, Make it where its like a
>     rollable thing like the video here" (a style-reroll Short from a boxing game). The user's choices: a **reroll** like the
>     video (each spin REPLACES your one celebration; nothing is collected), **500 coins** a spin (a gear crate's price), the
>     **gear crates' odds** (Common 60%, Uncommon 25%, Rare 10%, Epic 4%, Legendary 1%; then one celebration of that rarity
>     at random; never the Default), and landing on **the one you already have gives half back (250 coins)**. The corner flat
>     bench and its two dumbbells in the dumbbell area are gone; a placeholder NPC, **"Hype Man"** (a plain avatar, never a
>     real player's), stands there facing the room and now and then shows off one of the celebrations while someone is near.
>     Hold E on him: the spin screen, laid out like the video: CURRENT CELEBRATION (its name big in its rarity's colour,
>     its rarity, what happens in it), your own avatar doing it, the odds, the price and your coins, and a big SPIN button
>     that turns into a green SKIP while the name flips through the celebrations, slowing down until it lands (a tick per
>     flip, a thud on landing, a bigger hit and a thick rarity-coloured border for Epic and Legendary); your avatar then does
>     the new one. SEE ALL opens the celebration viewer for every player (without the admin buttons), to see what a spin can
>     land on. The server checks the coins and the distance and rolls the result; the client only shows it. Your celebration
>     is saved (schema version 22) and is the one you do after a good lift at State and up. Computer lifters keep the Default.
>     Built 2026-11-11 (CelebrationConfig.Spin, server CelebrationSpinService, client CelebrationSpinner and CelebrationStage).
>     **[DECIDED BY THE USER, 2026-11-11] Walk-outs at Hype Man too.** The spin screen has two tabs, CELEBRATIONS and
>     WALK-OUTS. The user's choices: **six new walk-outs** made from the real walk-ups and pre-lift rituals in the user's meet
>     videos (References/Clip Study), **the same rules** as celebrations (a reroll of the walk-out you use at meets, 500
>     coins, the gear crates' odds, 250 back on a duplicate), the card shows **your avatar walking up in the style, then its
>     hype move**, and **ElevenLabs sounds for every hype move**, lined up with each move. Ten walk-outs now, by rarity:
>     STANDARD (everyone's); Common SWAGGER and ARM UP (one arm straight up for noise; at the bar a clap overhead, arms
>     flung out); Uncommon HYPE and AIRPLANE (arms out like wings; wings, then up into a V); Rare STOMP and RAISE THE ROOF
>     (both hands pumping overhead; trap slaps and a hard clap); Epic LIFT THE CROWD (palms-up lifts; two big lifts and a
>     point at the bar) and SUPER HEAVY (the super-heavyweight's wide rocking walk; thigh slaps, an X arm swing, a chalk
>     clap overhead); Legendary WAR CRY (a low prowl, arms swung back; a trembling war crouch, then up roaring). The walk
>     style plays at every meet; the hype move and its sound at State and up (unchanged). Computer lifters pick a random
>     walk style from all ten. Built 2026-11-11 (EntranceConfig, art/scripts/entrance_animations.py, ProfileOperations
>     spinEntrance, CelebrationSpinService, client CelebrationSpinner, CelebrationStage.playEntrance, CelebrationFx.playHype;
>     the sounds in art/sounds/hype_tracks.json).
>     **[DECIDED BY THE USER, 2026-11-11] SEE ALL for walk-outs, then fail styles and emotes.** SEE ALL opens the list for
>     the spin screen's open tab (celebrations, walk-outs, fail styles or emotes). Then: "2, then 3": unlockable fail
>     animations and emotes, also won at Hype Man (two more tabs, FAILS and EMOTES, same price and odds).
>     - **Fail styles: the failure itself is replaced** (the user's choice over a reaction after the miss): three styles
>       (the user's pick), each a full set of the six fails (squat, bench, deadlift; two ways each), timed with the bar
>       and the spotters, **played at every meet** (each about the default's length, so no meet gets slower): BAIL-OUT
>       (Common: quick escapes, dumps the squat off the back, lets go at once on the bench, drops the deadlift fast),
>       GRINDER (Uncommon: long shaking grinds that get close, then give out), DRAMATIC (Rare: big collapses and
>       frustration, floor slaps, head in hands, flopped out on the bench). A reroll like celebrations. Computer lifters
>       keep the default set. The spin card shows the style's squat and deadlift fails with the game's loaded barbell.
>     - **Emotes: a wheel on B** (a tab on the left for phones), anywhere outside a lift, a meet's turn or a mock meet;
>       everyone nearby sees it with its sound; walking ends it. **A collection** (the user's choice): every emote won is
>       kept; a duplicate gives 250 coins back. **Eight gym emotes** (the user's pick): Wave and Chalk Clap free for
>       everyone; Belt Tighten and Double Biceps (Common), Trap Slap and Point & Laugh (Uncommon), Catch Your Breath
>       (Rare), Most Muscular (Epic). Each has its own ElevenLabs sound (no voice), lined up with it.
>     - With fewer things than rarities (three fail styles, eight emotes), a rolled rarity with none lands on the nearest
>       one that has some, and each tab's odds line shows those real odds.
>     Built 2026-11-11 (art/scripts/fail_styles.py and emote_animations.py; StationAnimationConfig.FailStyles,
>     EmoteConfig; save schema version 23; EmoteService and client EmoteWheel; the spin screen's tabs).
>     **[DECIDED BY THE USER, 2026-11-11] The walk-out style starts at the banner; celebrations that last the walk back.**
>     "make the entrance animation start right when you start walking to the platform, so basically right when ur equal
>     to the banner, make sure you include in celebration list a celebration that continues even when your going back to
>     the bench".
>     - **The walk style starts at the banner:** the walk-out style plays from the point where the lifter draws level with
>       their banner (State: the gantry banner in front of their rack; a local meet: the hall's doorway) all the way to the
>       bar, not just for the last few studs. The walk-out's time limit grows to match.
>     - **Two walk-back celebrations** ("WalkLoop"), made from the user's meet videos rewatched for how lifters step off and
>       walk away (fist pumped high while roaring, arms flung out wide, double thumbs up to the crowd, an open-palm wave):
>       THANK-YOU WAVE (Rare: an open hand waved up to the crowd, then a hand on the heart and a nod) and CROWD PLEASER (Epic:
>       two roaring fist pumps, arms flung wide, double thumbs up to the stands). Arms and head only, so the legs keep walking;
>       they repeat with their sound all the way back and stop when the lifter reaches their spot (never more than 45 s).
>       Won at Hype Man like every other celebration.
>     - **Belt sounds are a crisp snap** (user, with a reference Short): any belt adjusting gets a sharp snap or flick, never
>       a slow leather creak, and every ElevenLabs prompt says plainly that it is powerlifting. The STANDARD walk-out's belt
>       hype move and the Belt Tighten emote were remade this way.
>     Built 2026-11-11 (MeetEntrance.styleStudsFrom, the venues' `styleFrom`; CelebrationConfig WalkLoop, CelebrationService
>     endWalk, CelebrationFx's looped sound; art/scripts/compose_belt_snaps.py).
>     **[DECIDED BY THE USER, 2026-11-12] Collect them all, with a slot for each attempt.** "I retract my previous
>     statement. I want people to be able to collect these walk outs, celebrations, and lift fails. In the "emotes" section,
>     add a Arrow, and a indicator that tells users that they can switch between emotes, Entrances, celebrations etc. And
>     they can collect them. Give the user 3 slots for each lift. 1st attempt celebration, 2nd attempt celebration 3rd
>     attempt. Do the same for walk outs, 3 slots, and they are able to collect and swap them out." **This replaces the
>     reroll above** for celebrations, walk-outs and fail styles (emotes were already a collection):
>     - **Collections:** everything won at Hype Man is kept. Landing on one you already have (the Default included) gives
>       the duplicate coins back, as before. Everyone has each kind's Default.
>     - **Three slots per kind:** 1ST, 2ND and 3RD ATTEMPT, for walk-outs, celebrations and fail styles. A slot is used on
>       that attempt at every lift (squat, bench and deadlift alike); the same one can sit in several slots. Fail styles
>       got slots too, so all three kinds work the same way (Claude's reading: the user listed fails as collectable).
>       Warm-up racks use the 1st-attempt fail style.
>     - **A new win fills the first slot still on the Default**, so it shows at the next meet without a trip to the wheel;
>       slots the player filled are never changed by a spin.
>     - **Swapping is on the emote wheel (B):** gold < and > arrows either side of the wheel and a row of page chips
>       (EMOTES · WALK-OUTS · CELEBRATIONS · FAILS, the open one gold) with the hint "switch pages · collect them all at
>       Hype Man". On a slot page: the three slots over the hub, the collection under it (owned lit in their rarity's
>       colour, the rest dark and LOCKED, "3 / 21 collected"); click a slot, then one you own. WATCH plays them all on
>       your avatar.
>     - The server checks every swap (the kind, the slot, that they own it). Saves made before this keep what they had,
>       in all three slots.
>     Built 2026-11-12 (LoadoutConfig; save schema version 24; ProfileOperations setLoadoutSlot; the CelebrationSpinRemotes
>     GetLoadout and SetLoadoutSlot; client EmoteWheel pages).
>     **[CHANGED BY THE USER, 2026-11-12] Local and Regional get them too, without the cinematics.** "i also retract another
>     statement, i want local and regionals to have these celebration, fails, entrances etc. but no flashy cinematic, just to
>     keep local and regionals quick but still a little styleish." This replaces the 2026-11-08 "State and up only" for
>     these three (the rest of the big presentation, the dark arena, chants, the arena wall, the coach's ritual and its
>     film-look walk-out shots, stays State only):
>     - **Walk-outs:** the walk style and now the **hype move** at the bar at every meet (EntranceConfig.HypeMeetLevels); the
>       quick "game face" claps remain only for a walk-out with no hype move. Adds the hype move's few seconds per attempt.
>     - **Celebrations:** after every good lift at every meet, players and computer lifters (the Default for them), with
>       their moves, sound and effects; **the celebration's own camera shots play at State only**
>       (CelebrationConfig.CinematicMeetLevels; the admin's PLAY ON ME still shows them).
>     - **Fail styles** already played at every meet.
>     **[DECIDED BY THE USER, 2026-11-15] Miss reactions.** The full Meet Study (References/Meet Study) found that two built
>     celebrations, Leap & Bow (CEL-04) and Relief Roar (CEL-34), were studied from lifts that were really MISSES. "for the
>     lifts that were actually fails, we can make it where its a normal fail, then the fail animation plays." Picked from
>     options: **some misses at random** and **everyone, picked at random**. So they are no longer celebrations (not in the
>     spin or a loadout; a player who owned one now has the Default there): after a failed lift's own fail animation,
>     about **1 miss in 3** (CelebrationConfig.MissReactionChance) the lifter does one of the two, picked at random, players
>     and computer lifters alike, at every meet that has celebrations, without camera shots; then walks back as usual
>     (CelebrationConfig.MissReactions; CelebrationService.missReaction; LocalMeetService after the result).
>     **[CHANGED BY THE USER, 2026-11-15, after a Studio test]** "the lifter does NOT do the fail animation while looking at
>     the crowd, the lifter would be facing the direction they are going back to, then yelling or screaming ... it should be
>     fail, turn while walking hand gestures, scream." So EVERY miss now goes: the fail animation, the lifter turns toward
>     where he is going and walks off doing one of three walking reactions picked at random (hands on the head, a fist
>     swipe, a yell with fists down), with a roar. Leap & Bow and Sinking Roar (standing, facing the crowd) are no longer
>     used. MissReactionChance = 1.
> - **Their own walk-out and camera:** every lifter gets a walk-out with its own camera shot. One default for now; styles unlocked from crates
>   (§36.1) plug in later.
> - **More room:** one row of warm-up racks goes, and the banners stand further back from the racks and further apart. **Each chalk stand is right behind its own
>   banner (user 2026-11-07).**

### 36.5 Still open

- **The build order** (Claude recommends): the arena and the meet itself
  first, then the rewards (badge, Nationals spot), then the show-off items,
  crates and spectator help.
- ~~The badge's look and where it shows (nameplate, STATS, both).~~ Decided and built 2026-11-16 (§36.4, the numbered State
  Champion badge).
- ~~Who earns a Nationals spot and how long it lasts.~~ Decided and built 2026-11-17 (§36.4, "The Nationals spot").
- ~~**Nationals itself** (§35.8 "Not decided here"): where, how often, the format, rewards, and how it leads to Worlds.~~
  Designed 2026-11-17 (§39); not built.
- The open questions in §36.2 (voice cheering, music, crates).

## 37. Meets as the main strength source, and meets that always run (user, 2026-11-01)

**Why (user, 2026-11-01):** "i want meets to be the main source of gaining
stats", and meets must keep players playing. The crate loop (§35.9) also
depends on meets, since they are the coin source. Two problems stood in the
way:

- **Training was the bigger, steadier strength source.** §33.3b's meet
  allowance was a flat +4% of CN per day, so early on training gave more.
- **A meet needed 2 real players.** On a quiet server nothing ran, and no
  strength, coins or ladder points came in.

**Which meets this covers:**

- **§37.1 (the strength split): every meet against other players, now and
  later:** Local, Regional, State, and Nationals, Worlds and Sheffield when
  they are built (the meets §33.3b already covered). Mock Meets still raise
  no CN.
- **§37.2 (computer lifters): the timed Local meets only**, which includes
  the Regional meets rolled there (§35.8). Local and Regional are where
  anyone can keep playing and grinding strength at any time (user,
  2026-11-01: "giving them a way to have a choice to stay on the game
  grinding stats"). **State, Nationals, Worlds and Sheffield are real players
  only, never computer lifters** (user, 2026-11-01: "i want Nationals,
  Worlds, SHeffield to be competetive with real players"; "I want State,
  Nationals, Worlds, Sheffield. To be real players only"). [FINAL] (State changed by the user 2027-01-01: computer lifters may fill it, §66. Nationals, Worlds and Sheffield stay real players only.)

### 37.1 Meets give most of the strength (user, picked from options)

| Question | Decision |
|---|---|
| **The split** | **About 2/3 of a player's strength comes from meets, 1/3 from gym training**, for a player who does both fully. Training stays as the steady source for days without meets |
| **What players are told** (user, 2026-12-28: "the word 'stronger' is too broad"; "players need to know that they get stats from meets, and for now that is their main source") | Every text and voice line **names the stat and where it comes from**, never only "stronger": racks raise the **Competition Number and technique** (steaks boost that); at meets a **good lift above the Competition Number raises it** (meet meals boost that), and meets are the **main way** it goes up. Finishing a meet alone raises nothing, so no text may say so **Meet rewards show the stats too (user, 2026-12-28: "letting players know much stats you get not just coins and the possible drops"):** STATS is the first tile on the rewards board, the weight picker shows the exact gain of a good lift ("SQUAT NUMBER +3.1 KG", meal included), the end card lists the gains in green before the coins. |
| **The rule** | **A day's meet allowance for a lift is worth 2× what a full day of gym training gives that lift.** In kg: `2 × the lift's Progression Reference × BaseProgressRate × (DailyCapEV ÷ 3) × Hill(PP)`, the training formula of §29.3 / §34 for one lift's share of the daily EV cap. This replaces §33.3b's flat "+4% of CN per day". Because it follows the training formula, it follows any retune of `BaseProgressRate` automatically, and it shrinks near the world-record level on the same curve as before. **[PROVISIONAL]** factor 2 |
| **Racks, steaks and meet meals beside each other** (user, 2026-12-28: "increase the afk gains ... to a point where players will need to keep buying steaks, to keep up in stat gains compared to a player doing meets, BUT if a player is doing meets with meet meals they will always have the upper edge") | **Racks give 1.4x what they did** (`ProgressionConfig.DailyTraining.RackGain`, Competition Number) and **3.5 raw technique an hour** (was 2). Meets keep their Competition Number gain (2 plain days a day), and their technique limit doubled to **120 raw a day** so they stay ahead of a full day at a rack. One full day, in plain training days: **racks 1.4, racks + 25 steaks 1.7, racks + 50 steaks 2.0, meets 2.0, meets + 25 meals 2.5, meets + 50 meals 2.9**; at the most, racks 3.5 and meets 5.0. **For the same coins (a meal costs two steaks) meets with meals always give more**: 12,500 coins = 50 steaks (2.0) or 25 meals (2.5); 62,500 = 250 steaks (3.5) or 125 meals (3.8). Only a rack player who spends far more on food than a meet player can pass them. A meet pays about 5,000 coins or more, so one or two meets buy a day of steaks. **[PROVISIONAL]** numbers. So for a player who does both, about 3/5 of their Competition Number comes from meets (it was 2/3) |
| **Technique** (user, 2026-12-28) | **Every good lift also raises that lift's technique** (§34.8), above the Competition Number or not |
| **Unchanged from §33.3b** | Strength comes only from a **good lift above the lift's CN**, up to the weight lifted. A miss above CN uses the allowance it would have used. A bomb-out saves nothing. The allowance stacks for up to **3 days**. Mock Meets (alone, §29.10) raise no CN. Training keeps its own 4.00 EV daily cap; the two do not share a limit |
| **Meets with only one real player** (§37.2) | ~~Count half: a raise there uses twice the allowance.~~ **[CHANGED BY THE USER, 2026-11-19: "for computer lifters we can do the fully meet gains", "I want players to be able to grind local meets for stats"]** **Full strength**, the same as with real players (`SoloCostMultiplier` 1). The other reduced rewards of §37.2 stay (no prize pot, no gym record, no titles, no Local win) |

### 37.2 Meets always run: computer lifters fill empty spots (user, picked from options)

| Question | Decision |
|---|---|
| **When a meet runs** | Every timed Local meet (§29.10) **runs with at least 1 real player** signed up. Empty spots fill with **computer lifters** up to **4 lifters in total**. With 4 or more real players, no computer lifters join |
| **What a computer lifter is** | A lifter the server runs. It weighs in, chooses its attempts and lifts on its own platform alongside everyone else (everyone lifts together, §29.10, so the meet takes no longer), with judges' lights and a place on the board. The server decides its results; no client is involved |
| **How strong they are** | **Near the real lifters' level:** their scores land a bit below to a bit above the real lifters' expected scores, so placing is a real race every meet. **[PROVISIONAL]** spread |
| **Computer lifters never take a reward from a real player** | Prize-pot shares, ladder place points, titles and Local wins go by the **real lifters' order among themselves**. The pot counts real lifters only. The board still shows the full placing, computer lifters included. **[PROVISIONAL]** (follows from the decisions above) |
| **What a meet with only 1 real player pays** | **Reduced**, so nobody farms an empty server: **coins for finishing and for 9/9**, **ladder points for finishing** (times the level), Competition Scale, and **full strength** (§37.1, changed by the user 2026-11-19; was half). **No prize pot, no gym record bonus or wall entry, no titles, no Local win:** those still need **2 or more real players** |
| **Meets with 2 or more real players** | Pay in full as before (§29.10, §30.6, §35.8), whether or not computer lifters fill the rest |
| **What they wear** (user, 2026-11-01 idea, approved 2026-11-12: "Computer lifter yes they can have random gear") | **Random shop gear over a tee**, fitted to their own body build exactly like a player's: always a singlet, a belt 85% of the time, knee sleeves 75%, wrist wraps 60% (`LocalMeetConfig.ComputerLifters.GearChances`). Any colour from the shop, CENTRAL on every logo. **Never a rare suit or knee wraps** (meet drops only, §35.12). Picked once when the body is made, so the look stays the same for the whole meet **On the live muscle body (2026-12-15, the user's task "Computer lifters onto the muscle body"):** a computer lifter now stands on the same muscle body as the players (cartoon bodies retired 2026-12-08): the weight class of its bodyweight and one training level for all three lifts (the average of its lifts' levels, rounded to 25% steps), in its random gear fitted like a player's (singlet, lever belt, knee sleeves, wrist wraps; no tee). Rounded so a meet's computer lifters share one or two bodies, built while the meet starts (performance: each new body takes 2-4 s and about 25 MB). The beach strongman, the Nationals callers, the Kitchen chef and the meet spotters keep their cartoon bodies for now: they wear shirts and uniforms, which the muscle body cannot wear yet. |
| **What they do: celebrations, fails, emotes** (user, 2026-11-01: "have the same animations. and emotes n stuff"; built 2026-11-19 with Claude's defaults on how often and which, **approved by the user 2026-11-19: "It looks good"**) | The game's own moves, nothing new made. Each computer lifter gets its own **celebration, fail style and emotes**, picked once when its body is made (like its gear), so it keeps the same style all meet. **Celebration** after a good lift: a rarity by weight (free one 30%, Common 25%, Uncommon 20%, Rare 15%, Epic 10%), then one of that rarity at random, with its own sound track; **never a Legendary** (the rare prizes players chase, and the longest). **Fail style:** Standard 40%, Bail-out 25%, Grinder 20%, Dramatic 15% (miss reactions were already shared with players). **Emotes:** the free ones (Wave, Chalk Clap), Belt Tighten only when it wears a belt, plus 2 more at random (Double Biceps, Trap Slap, Point & Laugh, Most Muscular); never Catch Your Breath (it sits on the floor). An emote plays only while it stands still at its waiting spot, never walking, chalking, lifting, celebrating or seated, and only while another lifter is still out for longer than the emote lasts (a round's chalk-up starts the moment the last lifter is back and would cut it off); about one every 14-32 s at most (70% chance each time, never the same twice in a row), so in practice about one in each wait. **On the podium** (before: Roblox's stock cheer for 20 s): a wave, each at its own moment, then now and then one of its emotes. Numbers in `LocalMeetConfig.ComputerLifters` (CelebrationRarityWeights, FailStyleWeights, IdleEmotes) |

**[WOULD CHANGE, follows from the above]:**

- §29.10's start rule ("at least 2 real players, or no meet") becomes "at
  least 1 real player". The 2-real-player rule now only gates the full
  rewards.
- §30.6's "official meets only (at least 2 real players)" now also pays the
  reduced amounts above in a meet with 1 real player.
- §33.3b's daily allowance row is replaced by §37.1's rule.

> **Built (2026-11-01): §37.1 and §37.2.**
>
> - **The allowance:** `ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay`
>   is 2, and `SoloCostMultiplier` is 2.
> - **The computer lifters** live in `ComputerLifters` and are set up in
>   `LocalMeetConfig.ComputerLifters`:
>   - Each copies a real lifter's class and CN ×0.92–1.08.
>   - Its attempts aim at 90 / 96 / 102% of its CN, made 95 / 85 / 60% of
>     the time, and it repeats the weight after a miss.
>   - It has a made-up first name marked "(CPU)" (Claude's recommendation,
>     taken while building) and a plain avatar in a coloured singlet that
>     stands on its platform. It has no lift animation yet.
> - **The meet** runs with 1 real player and fills to 4.
>
> TESTED in Studio:
> - The save checks passed: 535 passed, 0 failed.
> - A live Local meet with 1 real player and 3 computer lifters ran to the
>   end. The board showed the (CPU) names, there was no prize pot, and the
>   bodies were cleared.
>
> NOT tested yet: a real player finishing with a total alone (the
> half-speed CN, finishing coins and ladder points in a live meet), and a
> meet with 2 real players plus computer lifters.

### 37.4 Understanding the meet (user, 2026-11-01)

The user found the Local meet hard to follow:

- every platform's coach talking fills the screen;
- nobody can work out the score %, so it is unclear what weight wins or
  keeps a podium place;
- the coach should say when a rival misses, so the lifter can go up and
  take the lead.

| Rule | Decision |
|---|---|
| **Private coach** | Each lifter's coach (its name tag and speech bubble) shows **only on that lifter's own screen**. A computer lifter's coach says nothing. |
| **THE RACE** (on the weight-choosing panel) | It says in **plain kilograms**, with no % to work out, and converts between weight classes automatically. Reworded 2026-11-06 (§37.5 "Attempt selection made plain"): the weight you need for the lead or the win comes first, and it counts what rivals have declared. |
| **The coach as you choose** | In this order: a bomb-out warning; a rival ahead who just missed ("Silas (CPU) missed 27.5 kg! 25 kg takes 3rd."); the weight that passes the next lifter; "out of reach, lock in your spot"; or "You're in the lead". After a bomb-out the coach says the lifts are practice. |

**Points (user, 2026-11-06: "im changing the % to POINTS, this is IPF points the actual point system"):**
every meet against other players ranks by points, replacing the old % of a made-up class Total.

`points = total x 100 / (A - B x e^(-C x bodyweight))`, with total and bodyweight in kg.

- **One real set of numbers for everyone** (user's pick): the IPF GL men's raw numbers, A 1199.72839,
  B 1025.18162, C 0.00921. No men's/women's or equipped tables.
- It uses the lifter's real weigh-in bodyweight, not the class limit. A 90 kg total is 14.89 points at
  59 kg and 15.78 at 53 kg.
- Live standings work it out on the subtotal so far. Ties work as before: more good lifts, then
  lighter bodyweight, then earlier entry. A bomb-out has no points and no place.

**The standings panel (user, 2026-11-06: "i cant see my name or do a quick look to see how much more
% i am over the next person"):** each row shows place, name, **weight class, total and points**. The
player's own row is highlighted in yellow, and a line under the table says where they stand, for
example "YOU: 2ND · 1.14 BEHIND THEO (CPU) · 0.82 AHEAD OF ROSA (CPU)". Spectators see no highlight
or line. Lift-by-lift numbers left the panel; the scorecard still has the lifter's own.

> **Built (2026-11-01).**
>
> - **Private coach:** `LocalMeetVenue.coachFor` moves the coach's bubble
>   into the lifter's own screen.
> - **The race:** `LocalMeetService.raceFor` works it out and
>   `coachLineFor` picks the coach's line. They are sent as `race` (a
>   `MockMeetRemotes.RaceView`) with the Choose state, and `MockMeetUI`
>   draws it in the panel's "THE RACE" block.
>
> TESTED in Studio: the race panel showed the right places (a tie loses on
> the tie-break), the coach's miss call-out appeared, and no coach bubbles
> were left in the shared world.
>
> The meets still feel bland overall. The user wants a separate discussion
> about meet quality.

### 37.5 Meet presentation: real lifts on the platform (user, 2026-11-01)

The user, from screenshots of a Local meet:

- "we have no animation... im just watching my self do nothing";
- the lifter shouldn't stand on the platform choosing a weight;
- the referees and coach are in the wrong places;
- "everything should be the same" as the gym training racks.

Decisions:

| Rule | Decision |
|---|---|
| **Where you wait** | While choosing a weight you stand **behind the platform, in the warm-up area near the entrance**, not on the platform. On the bar-loaded call you **walk out** onto the platform. |
| **The coach** | Stands **at the entrance you walk out from**, with the supportive text (only you see it, §37.4). |
| **The referees** | Around the platform: **one left, one in the middle (in front), one right**. |
| **The rack** | The same as the gym's training racks (§34.12 decision 15): for squat and deadlift the **bench disappears**, the J-cups sit at the lift's height, and the bar follows the lifter's hands. |
| **The lift is animated** | You **do the lift**. The animation follows the minigame: the **first part of each lift is the descent** (squat down, bar to chest; the pull for deadlift), and how far you have gone matches how long you take on that part. The second part is the drive back up or the lockout. **No up-and-down movement of the character itself** (no looping reps, no bobbing), for realism. |
| **Referee commands** | As in real powerlifting: **Squat:** "SQUAT" (descend, hit depth, stand) then "RACK". **Bench:** "START" (lower the bar to the chest), a pause until the bar is motionless, "PRESS", then "RACK". **Deadlift:** no start command, the lifter pulls when ready, then "DOWN". Only the lifter sees the commands. |
| **A failed lift** | Plays a **fail animation for that lift**. |
| **Computer lifters** | The **same everything**: walk-out, rack setup, lift animations, commands and fail animations. |
| **Screen space** | "I dont want UI filling up peoples screens blocking the view." The referee and coach tags, the coach's words and the commands show **only on the lifter's own screen**. |

**Later (user):** unboxable **failure animations, celebrations and emotes**
that players unlock. So the fail and celebration animations are chosen per
player (a default now), never hard-wired.

**Getting to the bar, as real lifters do (user, 2026-11-08).** The user's words: "On squat im basically teleporting
inside the bar, no unrack animation either on squat and bench. No walk up animation, no sitting down animation." The
user asked for the two meet videos they sent to be used as the reference. Then, after the first squat version: "the
character literally breaking their knees touching the floor to get under the bar? change that... Make the Rackheight
higher so the lifter is not visually touching the ground to get under the bar, just make it the height of their
shoulder blades."

| Lift | Decision |
|---|---|
| **Squat** | **The rack's J-cups sit at the lifter's shoulder blades.** The lifter walks up to the bar and grips it wide. They step under it with only a slight knee bend while the head ducks under the bar, and the bar sits across the upper back with the elbows back. They brace and stand straight up to lift it out of the J-cups, take three steps back and set their stance. |
| **Bench** | The lifter turns round at the foot of the bench, steps back to it and **sits on its end**. They **lie back** and slide up until their eyes are under the bar, plant their feet, grip the bar and arch. The bar is **handed off** to arms' length. |
| **Deadlift** | The lifter sets their feet, stands tall and breathes, then **bends down and grips the bar one hand at a time** (right, then left), drops the hips and sets. |

**Later (user, 2026-11-08):** realistic bodies. Avatars will range from skinny-fat or skinny to big and buff. Within each
weight class, the lower a lifter's stats are against that class's thresholds, the more fat or weak they look; the higher,
the more muscle. They always look like their weight class: a 59 kg lifter looks like a 59 kg lifter. Not built yet. Until
then, the block avatar's big head brushes the bar for a moment while ducking under it at squat, and while lying back
at bench.

> **Built (2026-11-08): the setups.** Squat, bench and deadlift each play a setup animation from where the walk out ends
> (`art/scripts/setup_animations.py`, `StationAnimationConfig.Setups`, `MeetLiftAnimation`). The lift then carries
> straight on from the setup's last pose. The bar stays in the J-cups until the unrack and slides into the hands at the
> grab, which is the hand-off at bench. The rack's posts now have holes every 0.175 studs (was 0.35), so the squat J-cups
> sit at 3.975 with the bar at 3.665 (was 3.49). The bench height is unchanged. Each attempt is longer: about +3 s squat,
> +5 s bench, +1 s deadlift.

> **Built (2026-11-01): step 1, the staging.**
>
> - **Waiting and walking:** each lifter waits in the warm-up room, 5 studs
>   behind the doorway beside their platform. On the bar-loaded call they
>   walk out: through the doorway, onto the platform's back corner, round
>   the rack, to the lift spot. Players walk with their own character;
>   computer lifters use Roblox's R15 walk animation. Each lifter walks back
>   once their own lights have shown.
> - **The rack** uses `StationVisuals`, like the gym racks: no bench for
>   squat or deadlift, the J-cups at the lift's height, and a loaded bar.
> - **Staff:** the referees sit left, in front and right; the coach stands
>   at the doorway. All their tags show only on the lifter's own screen
>   (`LocalMeetVenue.staffFor`); a computer lifter's staff show none.
>
> TESTED in Studio:
>
> - Computer lifters and the test player walked out and back every round.
> - Screenshots showed the left / middle / right referees, the coach by the
>   doorway, and the squat rack without its bench.
>
> NOT YET: the lift animations, the referee commands, and the fail
> animations (steps 2–4).

> **Built (2026-11-01): step 2, the lift and the commands.**
>
> - **Setup:** on arriving the lifter is set up for the lift
>   (`MeetLiftAnimation`). Squat: walked out in front of the rack. Deadlift:
>   behind the floor bar. Both face the head referee (Claude's choice for
>   realism; the gym racks face the rack). Bench: lying under the bar. The
>   lifter is held still.
> - **The lift:** the server plays the gym rep animation one stage at a time
>   (`StationAnimationConfig.MeetStages`):
>   - each minigame phase moves it through its stretch over that phase's
>     time, then holds it;
>   - a good lift then plays its finish;
>   - a miss holds where it stopped (until step 4's fail animations).
> - **The bar** follows the lifter's hands on every screen, as at the gym
>   (`StationPoseAnimator`).
> - **Commands:** the head referee says them in a bubble only the lifter
>   sees (`LocalMeetConfig.RefereeCommands`).
> - **Walking:** staff figures and computer lifters are in a collision group
>   that touches nothing, and the walk squares off the platform's back edge,
>   so lifters can't get stuck or trip. While on a platform, a lifter can't
>   fall over.
>
> TESTED in Studio (automated player, so every minigame failed):
>
> - The squat was set up facing the head referee; its descent moved steadily
>   through phase 1 (6 s) and held at the bottom.
> - Bench: lying on the bench with "START!" in the head referee's bubble.
> - Deadlift: behind the bar, bench hidden.
> - The walk out and back no longer gets stuck.
>
> NOT TESTED yet:
>
> - a GOOD lift's finish and the "RACK!" / "PRESS!" / "DOWN!" timing (that
>   needs someone playing the minigames);
> - how the lift looks to a second player;
> - the look of the animations (the user's visual check).

**Changes after the user's play test (user, 2026-11-01, screenshots):**

| Rule | Decision |
|---|---|
| **The rack faces the entrance** | "with the rack facing the entrance": the lifter walks **straight** from the doorway, along behind the platform to its middle, and in to the bar, never round to the front. Every lift faces the rack (as at the gym racks), and through it the head referee. |
| **No LIFT button** | "its useless": the lift starts by itself once the lifter is ready at the bar. |
| **Squat** | Walk in under the bar, unrack, **step slowly back from the rack** with the bar on the back, settle into the stance, **then "SQUAT!"**, then the lift. |
| **Bench** | Lie down, **unrack and get steady, then "START!"**. |
| **Deadlift** | Set up behind the bar; no start command. |
| **Walking** | "one fluid walk, maybe slow it down": no stops at the corners, and a calmer pace (9 studs per second instead of 16) for players and computer lifters alike. |
| **Minigame panels** | **See-through**, so the lift behind them shows. |
| **The weight-choosing panel** | **In the middle of the screen.** |
| **Menu hot keys** | C, T and Y no longer open STATS, TELEPORT or GEAR **during a lift** (they hid the deadlift lockout while typing). |
| **Computer lifters** | Do the same lift: the same setup, unrack and stages over their lift time, the same finish. (Real avatars and random gear are built since: §37.2 "What they wear", §38.4; their own celebration, fail style and emotes since 2026-11-19: §37.2 "What they do".) |
| **Fail animations** | Still to make. The user will send a video of a real meet's fail as the reference: a squat stuck at the bottom, a bench sinking, a deadlift's soft knees. Like all animations, they are made in Blender and published in Studio under the game's group. The squat's step-back and the bench unrack are approximations until their own animations are made the same way. |

> **Built (2026-11-01): the changes above** (except the fail animations,
> the step and unrack animations, and the computer lifters' avatars).
>
> TESTED in Studio (automated player):
>
> - **Squat:** walked straight in under the bar, unracked, stepped back
>   about 1.2 studs in three steps, then "SQUAT!" and the descent.
> - **Bench:** lying on the bench, steady, then "START!". A computer lifter
>   lowered, paused and pressed through the stages.
> - **Deadlift:** behind the bar facing the rack, in the set position.
> - **Walking back:** all the way to the warm-up room.
> - **Panels:** the typing panel is see-through.

> **Built (2026-11-01): the computer lifters' avatars** (user: "Make sure
> the npc have avatars").
>
> - **Looks:** each gets a random hairstyle from 29 free hairstyles made by
>   Roblox (sometimes none), now and then free Roblox glasses, a skin tone,
>   a coloured singlet, and a broader or narrower, taller or shorter build.
>   The list is in `LocalMeetConfig.ComputerLifters`; never a real player's
>   avatar.
> - **Animations:** they stand about with Roblox's R15 idle, cheer for a
>   moment after a good lift before walking off, and cheer on the podium.
>
> TESTED: six sample avatars were made in Studio and photographed, and in a
> live meet the computer lifters spawned with their hair and the idle
> animation.
>
> Later: random CENTRAL gear (belts, sleeves, wraps, singlet designs) on
> them, and an emote set.

**The fail animations: which fail goes with which part (2026-11-02).** The
user sent 22 YouTube moments of squat, bench and deadlift fails (meets and
gyms). They asked Claude to sort them into first-part and second-part fails and
to invent fails where that makes sense. Claude studied them frame by frame.

A lift's two parts are its two minigames (§ MECHANIC ASSIGNMENT):

| Lift | Part 1 | Part 2 |
|---|---|---|
| Squat | Control: the descent after "SQUAT!" | Depth timing check: the bottom and the drive up |
| Bench | Power: the bar down to the chest after "START!" | Press timing check: the press after "PRESS!" |
| Deadlift | Typing: the pull off the floor | Lockout timing check: finishing at the top |

The fail animation plays from **wherever the lift stopped**. Decided by
Claude (the user asked Claude to decide):

| Fail | What happens | From the clips |
|---|---|---|
| **Squat, part 1: "Lost it on the way down"** | Balance goes during the descent: the hips shoot back, the chest tips forward and the bar rolls up the neck. The spotters grab the bar, and the lifter stumbles forward onto hands and knees, then gets up. | IPF Worlds fall onto the platform; a gym fall forward |
| **Squat, part 2: "Stuck in the hole"** | Reaches the bottom, drives up a few centimetres and stalls. Grinds for about 2 seconds, then sinks back down. The spotters take the bar, the lifter sits down on the platform, then stands. | IPF Worlds 2016 (the clip the user said to copy); meet grinders with the spotters taking the bar; a gym lifter dropping the bar onto the safeties |
| **Bench, part 1: "Crushed on the way down"** | The bar comes down too fast and lands hard on the chest, pinned. The lifter strains and the legs kick, and the spotters lift it off. | Three meet and gym clips with the bar pinned on the chest; legs kicking |
| **Bench, part 2: "Stalls on the press"** | Presses a third of the way up, the bar stops and tilts (one arm lower), then sinks back to the chest. The spotters take it. | Two presses stalling partway and sinking; one bar tilting |
| **Deadlift, part 1: "Won't break the floor"** | Pulls hard, the hips rise, the bar barely leaves the floor or stops at the shins. Sets it down, lets go, stands, hands on hips. | A Nationals third attempt; a meet stall at the shins; three gym clips |
| **Deadlift, part 2: "Can't lock out"** | The bar passes the knees and stalls at mid-thigh. The knees stay soft and the shoulders can't get back (a "soft knees" no lift). One hitch, then it is lowered under control. | Two gym stalls above the knees; one near lockout losing balance |

After every fail there is a short **reaction** (head drop, hands on hips),
then the walk back as now.

**Later, as unboxable fail animations (§37.5 "Later"):**

- the bench "roll of shame" (the bar rolled down to the hips);
- sitting back with the bar rolling off behind (gym clip);
- a face-down fall (gym clip);
- collapsing backwards after the lockout, from an IPF Worlds clip. That lift
  was actually a good lift, so it could also be a celebration.

**Spotters (user, 2026-11-02, picked from options): three spotters** catch the
bar, as at a real meet: one at each end of the bar and one behind the lifter.

- **For now:** simple avatars. "3 spotters bald, Central shirt, black shorts,
  black shoes."
- **Later:** once the game has its own realistic bodies (players with muscles),
  the spotters get an **average build**.

**The bar shows its real weight (user, 2026-11-07, with screenshots of each load):**

- A bar is **20 kg**. **22.5 kg** is the bar and one silver a side, with no collars.
- **Anything heavier has a 2.5 kg collar on each side.**
- Plates: silver 1.25, black 2.5, white 5, green 10, yellow 15, blue 20, red 25 kg.
- Each side takes **the biggest plates that fit**, biggest nearest the middle of the
  bar: 75 kg is one red and a collar, never a blue and a white.
- Plate sizes follow the screenshots, compared with the red.
- **No NPC phases through or touches the bar**, whatever is loaded.
- **The lightest weight anyone can choose is 20 kg, the empty bar** (user, 2026-11-07),
  at meets, warm-up racks and gym practice. This raises the bottom of the "40-125% of CN"
  range in §29.10 and §33.3b, for a Competition Number under 50 kg. Nothing else about the
  range changes.

> **Built (2026-11-07), and what the user left to Claude:**
>
> - The rules and sizes live in `src/shared/Training/BarLoad.luau`. A weight that
>   isn't a whole 2.5 kg step shows the nearest one, and under 20 kg shows the bare bar.
> - Until someone lifts on a rack, its bar holds one of a few everyday loads
>   (`TrainingStationConfig.BarbellIdleLoadsKg`), always the same for that rack. It
>   keeps the last lifter's load afterwards.
> - **A light deadlift bar goes up on stacks of flat black rubber plates**, so the bar
>   stays at the height the hands reach. Its plates rest on the stack rather than float.
> - Spotters' hands stay past the outermost plate, and they go straight to their
>   place when the lift changes rather than gliding through the bar.
> - A good squat is walked back in, let down into the J-cups, and the lifter dips under
>   it and steps out. A good bench goes up into the J-cups before the lifter gets up.
> - Cheers and celebrations happen at the lift spot, clear of the bar.

> **Built (2026-11-02): the fail animations and the spotters.**
>
> - **Animations:** `art/scripts/fail_animations.py` builds the six fails on the
>   same R15 rig and tools as the lift animations. It exports them as
>   `art/animations/Fail_<Lift>_<Part>.rbxmx`, and they are listed with their
>   timings in `StationAnimationConfig.Fails`.
> - **On a miss** (`MeetLiftAnimation.finish`):
>   - the part that failed picks the fail (`LocalMeetService.failAnimationFor`,
>     the hook for future unboxable fails);
>   - its animation cross-fades in from where the lift stopped;
>   - the bar stays in the hands until the fail's release, then glides back to
>     the J-cups, or to the floor for a deadlift;
>   - a computer lifter's miss fails in a random part and stops partway through
>     it.
> - **Spotters:** three per platform while a meet runs (`MeetFigures.buildSpotter`):
>   - red CENTRAL tee, black shorts and shoes, bald;
>   - no name tag;
>   - they stand at the bar's ends and behind the lifter, and for deadlift
>     they stand aside;
>   - on a squat or bench miss they step in, reach for the bar, lift it as the
>     lifter lets go, then step back (`LocalMeetVenue.spottersCatch`).
>
> TESTED in Studio (automated player):
>
> - The first squat failed part 1 and used the part-1 fail: the bar was
>   let go at 1.3 s.
> - The second failed part 2 and let go at 2.6 s.
> - The back spotter stepped in behind the lifter and back out each time, with
>   no errors.
> - A photo showed the spotters' red CENTRAL tees, black legs and arms
>   reaching forward at the bar.
>
> **Published (user, 2026-11-02)** under the group: all six are Animation
> assets owned by group 529442797, with their IDs in
> `StationAnimationConfig.Fails`.
>
> TESTED in a Studio meet afterwards:
>
> - **Squat, part 1 fail** on the player's own screen:
>   - the 5-second animation played;
>   - the bar stayed in the hands until 1.3 s, then glided into the J-cups
>     in about 0.5 s;
>   - the lifter went down onto hands and knees, stood up at about 4 s, and
>     held there until the walk back.
> - **Bench, part 1 fail:** the bar was held until about 2.2 s, then went
>   back to the J-cups.
> - **Spotters:** a screenshot showed the covers working (skin forearms and
>   shins, black shorts and shoes).
> - **A computer lifter's miss** ran with no errors.
>
> NOT YET: the user's visual check of how the fails look; the part-2 bench
> and both deadlift fails seen live.

**Changes after the user's second play test (user, 2026-11-02, screenshots):**

| Rule | Decision |
|---|---|
| **The lift follows the minigame, not a clock** | "I'm completing the lift then out of no where I fail." Each lift's **first part moves only with that minigame's progress**: the squat goes down as the control meter fills, the bench bar comes down as the power ring closes, the deadlift comes up as the typing bar rises. "If my progress bar goes down just make my character stand still": it **never goes back**, it holds. |
| **Deadlift: no lockout before the lockout game** | "why am i even locked out before i do the lock out game?" The pull ends **above the knees** (mid-thigh) and **waits there** through the lockout game. Passing it locks out (then "DOWN!" at the lockout). Failing it plays the **drop**: one strain and hitch, then the bar is dropped. |
| **Deadlift: can't break the floor** | A pull that never got going fails **with the bar on the floor**: the hips shoot up, the bar barely moves, and it is set down. |
| **Spotters follow** | **Squat:** the side spotters crouch as the bar goes down, hands hovering under the sleeves, and follow it back to the rack (or carry it on a miss). The **back spotter is right behind the lifter**, hands hovering behind their hips. **Bench:** the side spotters bend and crouch with the bar; the back spotter stands behind the head on the rack's deck, hands hovering over the bar. |
| **No spotters on deadlift** | None on the platform. |
| **Nothing touches** | No spotter passes through the rack, the bar or the lifter (hats and big heads included): hands hover a gap away. |
| **Spotters make way for celebrations** (user, 2026-11-11) | "Make sure the spotters cant get in the way of the celebrations." After a good lift, while the lifter steps back to the lift spot and celebrates (or a computer lifter cheers), all three spotters step off to the platform's front corners, past the rack and the bar's ends, and watch; they step back once the lifter has walked off. Their spots stay out of the celebration cinematic's shots and out of the usual camera behind the lifter. |
| **Spotters make way for entrances too** (user, 2026-11-12) | "i seen this on bench fix it. make sure any spotters or loaders are not in the way of entrances or celebrations" (a spotter filling the State walk-out shot on bench). The spotters are also the loaders. From the moment a lifter walks out until they are set up at the bar (through the walk style and the hype move) the spotters stand aside, then come back for the lift. At State the walk-out's camera rides along the platform's left side, so they go to spots found against every recorded frame of that camera: two just off the platform on the left (between the side referee's chair and the lights), one at the back right corner. Elsewhere they use the celebration spots. They **walk** there and back at a steady pace, round the rack (never through it or the bench) and never across the front middle where the lifter walks in. |

> **Built (2026-11-02): the changes above.**
>
> - **Live progress:** the minigame panels report their progress
>   (`MeetLiftProgress`, at most 10 a second, visual only), and the server moves
>   the lift with it (`MeetLiftAnimation.progress`, never backwards).
> - **Deadlift timing:** `StationAnimationConfig.MeetStages` holds the
>   deadlift at 2.2 s, mid-thigh.
> - **Remade deadlift fails:** both were remade and must be published again.
> - **Spotters on each player's screen:** the client's `MeetSpotterAnimator`
>   moves them. It bends their hips, knees, ankles, waist and shoulders.
>   - The side spotters hover by the bar's ends.
>   - The squat back spotter follows the lifter's hips and stays at least 2.7
>     studs behind their root.
>   - The bench back spotter stands upright on the deck and steps back onto the
>     rail when a big hat reaches over it.
>   - The server only builds them and takes them off for deadlift
>     (`LocalMeetVenue.standSpotters`).
>
> TESTED in Studio (automated player, with Studio's overlap checks):
>
> - **Squat:** no spotter touched the lifter or the rack across a whole
>   attempt, including the fail. The side spotters crouched to follow the bar
>   and followed it back to the J-cups.
> - **Bench:** the lifter was untouched; the deck spotter stood on the rail
>   behind the user's large hat.
> - **Deadlift:** no spotters. With no typing, the bar stayed on the floor.
>   Sent progress moved it: 30% gave 1.09, 60% gave 1.29, a slip to 40% held
>   at 1.29, and 100% gave 1.65 (mid-thigh, not locked out).
>
> **Published (2026-11-03):** the two remade deadlift fails, under the group
> (`art/scripts/upload_animations.py`, no Studio step needed). What Roblox
> stored was read back and matched the source.
>
> NOT YET: the user's visual check.

**No rack on a meet's deadlift (user, 2026-11-03):** "for deadlift make sure the
racks are removed, and its only the bar." From the start of the deadlift round,
each meet platform shows only the bar on the floor: the whole rack is invisible
and not solid. It comes back after the meet. This covers the Local meet's
platforms. Gym racks stay standing when someone picks deadlift (§34.12 decision
15 is unchanged), and so do the warm-up room's racks.

**Meet sounds (user, 2026-11-04: "Yes, meet sounds"; part of making meets less
bland):** the Local meet gets the sounds of a real meet, each from the platform
where it happens: the head referee's clap with each command, the bar leaving and
going back into the J-cups, a deadlift set down, a deadlift dropped at a failed
lockout, the spotters taking a missed squat or bench, the three lights coming on,
the crowd cheering or groaning just after, and a low hall murmur while you are in
the venue. Sounds come from the Sonniss GDC bundles, Roblox's licensed Creator Store
library or our own work, never the SFX kit in RobloxKits (no licence; ripped from
other games).

On a miss the crowd groans when the bar actually goes, not when the lights come on.
A sound from another platform never cuts off one from the player's own.

**A deadlift lands by its weight (user, 2026-11-04: "when players get to heavy heavy
weights, I would want them to hear the satisfying loud thud for their weight"):**
four thuds, light to massive, for bars up to 100 kg, up to 180 kg, up to 260 kg and
heavier. Each is louder, deeper and carries further across the hall than the last. A
bar dropped at a failed lockout lands one size bigger than one set down, and the sound
comes when it reaches the floor, not when it leaves the hands.

**Heavier means deeper, never slower (user, 2026-11-04: a slowed-down recording "is very
lazy" and won't line up with the animation):** no recording in a thud is slowed down,
and every thud hits at the same moment. The noise of the bar itself, the plates clacking
on the sleeve after the landing, is the same at every weight. Only the deep low end grows.

**Heavier means deeper and more compact, never longer (user, 2026-11-04: "Its the Plates
that are getting heavier and more compact the bar stays the same"):** the bar sounds like
a normal drop every time, and every thud is the same length. The plates' hit gets deeper
and harder, and is over as quickly as a real landing. Each thud also has real metal hits
packed into the moment of impact, more of them on a heavier bar (the user chose the
"Strong metal" version by ear, 2026-11-04).

**Every place has its background (user, 2026-11-04):** the main gym, the Local meet
hall, the State arena and the Mock Meet rooms each have a looping background, and the
old one fades into the new one as the player moves between them. Outside them there is
none. Warm-up racks and Mock Meet lifts make the same bar sounds as a meet lift.

**Gym training reps have bar sounds (user approved, 2026-11-04):** each deadlift rep lands
with the same thud as a meet, picked by the lifter's own Competition Number for the lift
(every gym rack's bar looks the same), and each squat or bench rep rattles at the bottom.
They play on the animation, quieter than a meet lift because they repeat. Another
lifter's reps are heard only within 45 studs and at most one every 1.5 s, so a full gym
doesn't turn into constant banging.

**The bar's rack sound comes when the bar goes back (user, 2026-11-04):** after a good
squat or bench the referee calls RACK, and soon after the bar goes into the J-cups with
a clear clank that can be heard over the crowd.

**Sound is part of every feature from now on (user, 2026-11-04: "for everything else
in the future if need be").**

> **Built 2026-11-04; the user approved the recorded takes by ear (bar in the rack,
> rattles, crowds, backgrounds) and rejected a lone plate or handle drop as "too
> underwhelming".** The thuds were then rebuilt until the user approved them by ear. The
> catch, clap, chime and buzzer were in the same listening files without complaint, but
> nothing has been judged at in-game volume yet, so sounds and levels may still change.
> `art/scripts/make_meet_sounds.py` builds them (WAVs outside the public repo, ids in
> `art/sounds/sonniss_sounds.json`), `MeetSoundConfig` lists them with each source,
> `MeetSoundController` (client) plays them, remote `LocalMeetSound`.

**The meet runs itself, and only lifters reach the platforms (user, 2026-11-04):**

- **Spectators stay out:** nobody can jump onto or over the barricades or step onto a
  platform. The warm-up room's doorways are closed to anyone walking there themselves.
- **A lifter can't disrupt their turn:** the walk out to the bar and back is run by the
  server, so a player's controls can't stop it, steer it or make their turn not happen.
- **Back in the warm-up room first:** the next attempt is chosen only once everyone is
  back there.
- **A lifter stays put for the whole meet:** from the weigh-in until the meet ends or they
  withdraw, a lifter's controls don't move them. They wait at their spot in the warm-up room.
- **The deadlift bar lies in the middle of the platform.**
- **Warm-up racks play the same lift and fail animations and bar sounds as a platform**,
  and carry a bar. Still practice only: nothing is saved.

**Your moment (user, 2026-11-05: "Build your moment"; part of making meets less bland):**
at a meet against other players, a lifter's turn feels like an event. On **their own
screen only**, so nobody else gets extra labels (§37.5, no screen clutter). **[PROVISIONAL]**
until the user has judged how it looks and sounds.

- **Walking out:** a card shows their name, the lift, the attempt and the weight, plus what
  is at stake when anything is: FOR THE GYM RECORD, MUST MAKE IT FOR A TOTAL, TO TAKE THE
  LEAD, TO MOVE UP TO 2ND, LEADING THE MEET. Stakes go by the standings as the lifter walks
  out, since the others are lifting at the same time. The camera follows low behind them.
- **At the bar:** the camera glides to the lift's shot and slowly pushes in (user, same day).
  **Squat:** near the head referee's own view, the referee who calls SQUAT!, facing the lifter
  through the rack. **Bench** and **deadlift:** from higher up and further back than the first
  low shots; bench looks from toward the feet, clear of the spotters' arms.
- **People yell the lifter on during the lift** (user, same day: "Its actually the opposite in
  powerlifting ... people screaming saying stuff like 'you got this' or 'UPPPP' while the
  lifter is lifting"). ~~The hall goes quiet for the lift~~ was built first and replaced. Every
  lifter gets it, players and computer lifters: the crowd, and single voices shouting between,
  heard loudest on the lifter's own platform. Other platforms' shouts are spaced out.
  **It starts on the walk out** (user, same day: "while im walking out towards the rack, the
  cheering, and yelling starts"), with its own lines until the lift starts: You got this!, Easy
  weight!, Let's go!, Easy! The lift's shouts then take over until the lights.
- **Nothing covers the view** from the walk out until the verdict: no scorecard, standings or
  bottom panel. The lift's own minigame screens still show.
- **The lights:** the crowd's answer to this lift is louder than usual.
- **Walking back:** the player has their normal camera again.

It decides nothing and changes no lift result. LEAVE ends it at once. **Mock Meets don't have
it**: they have no crowd. Rituals before the lift: chalking up, built 2026-11-06 (below).

**Stakes that build (user, 2026-11-05: "Yes, start stakes"; part of making meets less bland):**
a meet gets bigger as it goes. **[PROVISIONAL]** until the user has judged how it looks and sounds.
Every lifter gets it, computer lifters too. Each attempt has a level:

| Level | When |
|---|---|
| 1 | An opener |
| 2 | A second attempt |
| 3 | A third attempt |
| 4 | The top: a third attempt with something on it, or the meet's last attempt |

Something on the line (a gym record, a must-make, the lead, a place, a new best) raises an earlier
attempt one level too. Once a lifter has bombed out, everything is level 1.

- **The crowd:** the higher the level, the louder it yells and the closer together the shouts come.
  Meets stay loud at every level (§37.5: never a hush). Other platforms' shouts stay spaced out.
- **The stage light:** that platform's light gets brighter, from the walk out until the walk back.
  (First idea: darker lights on third attempts. Eight platforms lift at once, so the hall can't
  darken for one of them. One platform getting brighter says the same thing.)
- **The camera:** the slow push in goes further.
- **The card says more:** besides the lines above, FOR A NEW BEST SQUAT; and on the meet's last
  attempt, FOR THE WIN and FOR 2ND PLACE.
- **The lights:** the crowd's answer, cheer or groan, is louder the higher the level.
- **A good lift that did something gets its own reaction:** NEW GYM RECORD!, STILL IN THE MEET! (a
  must-make, made), TAKES THE LEAD!, NEW BEST!, or UP TO 2ND!. The cheer is louder with a second
  one after it, and the lifter's result panel says it in place of GOOD LIFT, once the minigame's
  own verdict has gone, so the two never overlap. On their own screen only.

A new best only counts in a meet that saves bests. It decides nothing and changes no lift result.
No new parts or lights.

**Many more crowd voices (user, 2026-11-05: "add a lot more crowd noises ... Just add more to the
rotation and mix"):** 68 lines in all, many voices and tones, so a meet doesn't repeat itself.
Every line plays once, in a random order, before any comes round again in that walk or lift.

| When | Lines |
|---|---|
| Walking up | Let's goooo!, Light weight!, You own this!, This is yours!, Go get it!, Nice and tight!, Time to work!, Easy money!, and the earlier ones |
| During any lift | Wordless happy rallying cheers (YEAAAH!, WOOOO!, HOO-RAH!, AYYYY!; never frightened screams, user 2026-11-05), Push! Push! Push!, Get it!, Don't you quit!, All you!, Finish it!, Stay tight!, Keep going!, Up! Up!, and the earlier ones |
| During that lift only | Squat: Knees out!, Chest up!, Stand it up!. Bench: Leg drive!, Stay on it!, Squeeze it!. Deadlift: Pull! Pull!, Lock it out!, Hips through! |
| After a good lift | Let's goooo!, Yeah! Let's go!, That's what I'm talking about!, Light work!, Too easy!, There it is!, Beautiful lift!, So strong!, What a lift!, a long whoop |
| After a miss | Three loud laughs, Nice try! (two voices), So close!, You'll get it next time!, You've got the next one!, Unlucky!, Almost!, Ooooh!, Next one! |
| First after a big moment | New PR!, That's a PR!, New gym record!, Yes! Still in it!, You took the lead! |

After the lights one voice reacts on levels 1 and 2, two on level 3, three on level 4, over the
crowd's cheer or groan. Other platforms' voices stay spaced out, as before.

**Chalking up while choosing a weight (user, 2026-11-06, from their photos of meet chalk stands):**
"a clean animation where the lifter is seen putting on the chalk while waiting for attempt
selection."

- **The chalk stand:** every platform in use has one in the warm-up room beside the lifter's waiting
  spot: black post and X foot, stainless bowl of chalk blocks, CENTRAL on the post.
- **The lifter** faces the stand while they choose: hands in the bowl, rubs their palms, claps twice
  with a puff of chalk, relaxes, and repeats until they walk out. Everyone is seen doing it once
  (about 5 seconds), however fast they choose.
- **The coach is with the lifter, not behind the wall:**
  - **Squat:** behind the lifter, chalking their upper back while the lifter does their hands, then
    two slaps on the back. No clipboard, both hands on the back.
  - **Bench and deadlift:** facing the lifter across the stand, holding the clipboard, talking.
  - **The clipboard is really in the coach's left hand** (user 2026-11-06), never floating in front of them.
  - **[CHANGED BY THE USER, 2026-11-07]** The lifter walks out first and **the coach follows behind**, about 9 studs back on their own line,
    never inside the lifter, then stops beside the doorway (or the banner's gap at State) and turns to **watch the lift**. They used to go
    ahead of the lifter on the same path. When the lifter walks back, the coach lets them pass and follows. This holds at every meet.
  - A computer lifter's coach stands watching at the doorway, to save performance. Computer lifters chalk up too.
- **The view:** the camera holds side-on to the group, and at a Local meet the weight panel sits on
  the right instead of the middle (changes the 2026-11-01 "in the middle" choice for this meet only,
  so the lifter can be seen). The scorecard hides while choosing, as the panel takes its place.

**Attempt selection made plain (user, 2026-11-06):**

- **QUICK PICK:** every button is a different weight the lifter may actually choose, with its true %
  of their CN. On a small CN the old shares rounded to the same weight ("100% 25kg but 105% 25kg").
- **THE RACE** now counts the weight each rival has declared, as if they make it, not only finished
  lifts (which said "needed 2.5 kg" at the start of a lift). It says the one thing that matters
  first: **"YOU NEED A 25 KG BENCH TO TAKE THE LEAD"**, or "TO STAY IN THE LEAD", or on the meet's
  last attempt "TO WIN THE MEET"; "1ST IS OUT OF REACH · A 27.5 KG BENCH GETS YOU 2ND"; or "YOU STAY
  IN 1ST EVEN IF YOU MISS". The needed weight is never below what the lifter may choose. Under it:
  what the weight in the box does if made or missed, then what the top rivals are going for. It
  updates when another player declares. The coach says the same thing in their bubble.
- This replaces the earlier IF MADE / IF MISSED / NEEDED FOR 1ST-2ND-3RD lines (§37.4).

**The meet's panels, redrawn (user, 2026-12-20: "they are so basic and simple that it looks overcrowded on the screen, and
confusing for new lifters", then "easily understandable, but higher tier players to be more effiecient with it, like there
should be more areas telling the lifter what the user needs to win or get 2nd or get 3rd or what points u gain or how much
you gain"; mock 2 "looks good"; pictures in References/Meet Panels). This replaces the QUICK PICK / THE RACE panel above,
the standings and the SCORECARD beside a lifter, at every meet that uses the screen (Mock, Local, Regional, State, Nationals):**

- **Choosing a weight.** WHAT YOU NEED: a row each for 1st, 2nd and 3rd with who that means beating, what the place pays
  (coins and State points), the weight it takes and how hard that weight is. Tap a row to pick it. Places that take the
  same weight share a row ("BEAT EVERYONE"). Spare rows: a safe weight, a new best. A place out of reach shows dimmed.
- **The shares of your max** (user: "i dont want players to have to keep clicking + ... Add the choices, of like the
  percentages"): one button per share, each a different weight the lifter may take, with its true % and kg.
- **The number starts at 95% of the lift's CN** (user: "i think the base number should be 95%"; it was 90%), rounded down to
  2.5 kg. It is also what a lifter who runs out of time opens with. On screen the CN is called "YOUR MAX".
- **IF YOU MAKE IT / IF YOU MISS:** the place, points and total it gives, a new best, and what a miss costs.
- **Keys** for quick players: 1 2 3 a row, the arrows the weight, Enter locks it in.
- **Where you stand:** one strip at the top left (place, what the next place takes, nine attempts, total, points). Tap it
  for everyone, with the kg it takes to pass each. The final standings open by themselves.
- **The verdict's card** says what the lift gained: place, points, total.
- **During the lift nothing else shows:** the strip, the card and LEAVE hide from the walk out until the lift's own verdict
  has gone. The coin counter and REWARDS are away for the whole meet; coins earned show beside the strip.
- **Every boxy panel in this style** (user, 2026-12-21: "Looks good, can replace all panels that have this with the same
  style"): a dark navy panel with two cut corners in a gold frame, slanted tags and rows. It is the shared UIStyle.panel, so
  the walk-out card, the lift minigames, the MEETS list, the standings, the warm-up, cheer and lift-off cards, the training
  menu, the treadmill, the E prompts and the admin panel all have it. The full menus (Shop, Stats, Ranks, Inventory,
  Emotes, Teleport, Daily Rewards) keep their own personalities.
- **Phones get their own, smaller panels** (user, 2026-12-21, two phone pictures of version 2000: "The pulses are good, the
  panels are huge tho for mobile it takes up a lottt of space, and the coach people takes up screen space when the lifter is
  walking out"). The words stay the same size, the panels round them shrink: the opened table from 41% x 72% of the screen to
  about a quarter x 37% (only the lifts already begun), the weight chooser from about 40% x 70% to a third x 60%, the card
  after a lift to a quarter, the walk-out name card and the coach's speech bubble to about two thirds. An opened table closes
  by itself for the lifter's own turn. **Nobody stands in front of the lifter:** your coach waits in the chalk room until you
  are at the bar, and if he still comes between the camera and you (the walk back) he fades out on your screen until clear.
- **Choosing a weight at State and Nationals shows the lifter from a clear side** (Claude, 2026-12-21, found in the overnight
  test: the camera was left behind the bench, inside the coach's head and beside the caller): as the choice opens the camera
  turns, in half a second, to the lifter's front, or the nearest side nobody stands on. The player can still turn it. The
  caller's speech bubble no longer grows to half the screen when he is close.
- **The winner's walk at State and Nationals** (Claude, 2026-12-21, from the user's rule that coaches never walk through
  banners): the scene opens with the winner and their coach on the open floor behind the line for the podium and they walk
  straight up to it, never through the stage, the awards' wall or the podium; the camera never stands behind that wall.
- **Nothing opens over the weight choice** (Claude, 2026-12-21, from the standing rule that screens never overlap): a menu
  left open closes as the meet starts and as each choice opens; the menu keys wait until the weight is locked in or the
  panel is folded away. In a meet hall on a phone the MEETS list starts closed, like the standings; its + opens it.
- **On phones the red danger pulse reaches the edges of the glass**, closes in round (not a box) and fades out when the lift
  ends (user, 2026-12-21).
- **The heads are the lifters' own** (user: "make sure its the head of the users character"): their skin colour, face, hair,
  hat and glasses, copied from the character in the hall.

**Over the limit (user, 2026-11-06: "A lifter should be able to attempt heavier weights ... if they
succeed it wont go towards their CN, but they will get performance bonuses that stack with their
other bonuses"; numbers picked by the user from options):**

| Rule | Decision |
|---|---|
| The normal limit | **125% of CN**, unchanged. Up to here a good lift can raise CN as in §33.3b |
| How heavy | A real lifter at a meet may go on up to **150% of CN**, so nobody has to pass at 125%. **[CHANGED BY THE USER, 2026-12-28: "my friend didnt get his second attempt that is not how shit works"] An attempt is never passed for a real lifter: once they have made 150% the next step up is still theirs to try, so everybody gets all three.** There is a top limit because difficulty hardly rises past 120% (98 at 120%, about 99 at 130%): with none, a skilled player could type any weight and win |
| What a good lift over the limit counts for | **The total and the place only.** No CN raise, no Competition Scale, no official best, no gym record, no record attempt sign |
| A miss over the limit | Costs **no meet allowance** (it could not have raised CN), but it still counts as a miss |
| The performance bonus | **50 coins, plus 25 for every full 5% of CN past 125%**: 130% pays 75, 140% pays 125, 150% pays 175. **Every** such good lift pays, on top of all other bonuses. Paid at the end of the meet, only with a total. [PROVISIONAL] numbers, `CoinConfig.LocalMeet` |
| Where | Local meets and up. The Mock Meet also allows it, so it never forces a pass, but pays no coins, as it pays none anywhere |
| Not for | Computer lifters, warm-up racks and gym racks, which stay at 125% |

This changes the "40-125% of CN" range in §29.10 and §33.3b for real lifters at meets only.

**Sign up from anywhere (user, 2026-11-06: "I should be able to sign up, go do something else, then be
automatically teleports to compete in my meet"):**

- **A MEETS tab** on the left edge, outside the venue, opens the same list of five meets, with WATCH in
  place of SPECTATE. Once signed up, the tab counts down: "MEET 3 0:45".
- **Leaving the venue keeps the sign-up:** EXIT, the TELEPORT menu or dying. Only leaving the game or
  pressing TAKE OFF removes it.
- **15 seconds before the meet** a lifter elsewhere is told they are about to be taken there.
- **At the start** the game brings them to the hall: off a training rack or cardio machine, and out of
  a gym lift, none of which is worth missing a meet for.
- **Someone in their Mock Meet stays there**, and stays on the list for the next meet, as does anyone
  who could not be brought (dead at that moment, for example). They are told so.
- After the meet they are still in the venue; EXIT takes them back to where they were.

**For later, when meets make lifters wait their turn (user, 2026-11-06, not built):** meets with real
turns, where you wait for other players, get a seat. After a lift the lifter walks back and **sits
down on a bench** to wait. When their turn comes they **get up, start chalking up and choose their
attempt**, as above. Today everyone lifts at once, so nobody waits long enough to sit.

> **Built 2026-11-05:** client `MeetLiftMoment`, `MeetSoundController.expectRoar`, `stakesFor`
> and `crowdBehind` in `LocalMeetService`, settings in `LocalMeetConfig.LiftMoment` and
> `MeetSoundConfig.LiftCrowd`. The single voices are cues `LiftShout1-8`, eight lines in
> different voices (men and women): UP! UP! UP!, UPPPPP!, You got this!, Come on!, Let's go!,
> Drive!, Keep pushing!, Big lift, come on! The walk out adds `WalkShout1-2`, Easy weight! and
> Easy! (`MeetSoundConfig.walkOutShouts`). The downloaded bundles had no such shouts, so they
> were made with ElevenLabs Sound Effects, the style the user picked by ear over Text to Speech
> (2026-11-05). Prompts and ids: `art/sounds/elevenlabs_shouts.json`.

#### How a meet lift feels (user, 2026-12-20, approved: "Yes start")

The user: "meets are very anti climatic, like there is no signs of struggle", "the act of doing the squat and bench and
deadlift have no feeling to it". From the study of 13 Roblox videos (References/Game Feel Study), four effects were
approved (a fifth, a big referee-command stamp, was left out). Display only: the server still judges every press and lift.

| # | Effect | Decision |
|---|---|---|
| 1 | **The grind** | While the lift is going badly *right now* (squat marker off the bar, power ring slipping or barely gaining, typing bar sagging), the lifter's screen edges close in dark red and pulse like a heartbeat, the camera trembles a little, the bar rattles and the hall yells harder. A heavy attempt (over 85%) starts a little tense. Recovering eases it all off. Real meets stay LOUD: nothing goes quiet. |
| 2 | **Grades** | Every timing press is graded in the ring's own middle: PERFECT! (gold, chime, faint gold flash, sparks), GOOD (tick), EARLY / LATE (dull thud). Sparks off the ring per mash press, off the letter per typed letter; a wrong letter pulses the red edges. The squat marker locking on gives a tick. |
| 3 | **Lockout hit** | A made lift: a short soft white flash, a small camera kick, chalk and a ring off the hands. A no lift: the colour drains for a moment and the red edges flash. A deadlift set down or a bar racked throws dust on the platform for everyone near, bigger the heavier the bar. |
| 4 | **Verdict ladder** | GOOD LIFT / NO LIFT pops in. What the lift did (the meet's moment) takes over the meet card's banner when it shows: a new best gold with the kg gained ("NEW BEST!! +2.5 KG"), a gym record purple ("NEW GYM RECORD!!!"), with sparks and photographers' flashes; a gym record also pulses the hall's light gold for everyone near. |

**Second round (user, 2026-12-20, after trying it):** "add sound affects for more stuff like if you hit a perfect there
is a satisfying sound affect", "if the lifter is failing the lift there should be a noise that lifters would want to
escape that drastically increases momentum or fear the closer the lifter gets to failure", "if any failure animations
have it where the lifter is getting hurt like for squat when the lifter folds foward, there should be a indication like
the screen goes blurry", "it is very akward at the end of the lift like its just silence", "add like failure noises".

- **Danger:** a drone that swells and speeds up the closer the lift is to failing (the squat's control meter draining
  toward empty; the bench's or deadlift's clock running out with the ring or bar still short). The heartbeat races with
  it, and the view starts to blur at the very edge of failure. It cuts off the instant the lift is made.
- **Hurt:** a missed squat or bench whose bar comes down on the safeties blurs the view hard and clears over about 1.7 s,
  with a red flash and the crash. A dropped deadlift gets a lighter version.
- **End of a lift:** a reward sting 0.3 s after the lockout on a good lift, a fail sting on a no lift.
- **The wind sound** at the start of squat and bench was the old gym recording "BarShake" (mostly breathing), used as
  the grind's rattle; replaced by a real plate rattle.
- **The crowd cheers for the whole celebration** (user, 2026-12-20: "while the lifter is celebrating their should still be
  cheering"): after a good lift the crowd stays up from the first cheer until the celebration, cheers right through it
  with single shouts over the top, and settles just after it ends. Another lifter's celebration gets a quieter cheer. A
  miss reaction gets none. The celebration moves themselves keep their lengths. Numbers:
  `MeetSoundConfig.CelebrationCheer`; code: client `Meet/CelebrationCheer`.

Pushed back on (user's pasted list): slow motion at lockout (fights the live minigame and crowd), a zoom during the set-up
(the meet camera already pushes in), a calm vignette before heavy attempts (reads as the rejected hush), confetti (not a
real-meet thing). Numbers: `LiftJuiceConfig`; code: client `Lifting/LiftJuice`, `Meet/LiftWorldFx`. Sounds: ElevenLabs,
`art/sounds/lift_juice_sounds.json`.

### 37.3 Still open

- **Lift animations for computer lifters** (they only stand on the
  platform while the lights decide; §37.5 builds them).
- Whether the timer gets shorter when only one player is waiting.

## 38. Body types: bodies that show the lifter's progress (user, 2026-11-12)

**[APPROVED by the user, 2026-11-12, after Claude's review]** The user's idea, with
Claude's four suggestions accepted (user: "I agree with one ... two as well ... 3, I agree").

### 38.1 What decides the look

- **Players get the game's lifter body.** Their own head, face, hair, skin colour and hats
  stay; the body below the head is the game's. Computer lifters and spotters get the same
  bodies (the spotters an average build, §37.2 note).
- **Size comes from bodyweight.** A lifter always looks like their weight class: a 59 kg lifter
  looks like a 59 kg lifter however strong.
- **Muscle comes from closeness to the class's Progression Reference table** (§29.2b): how
  close the active build's three Competition Numbers are to that class's references (PP, §29.2).
  Far away looks skinny (light) or fat (heavy); close looks muscular, and big and buff in the
  heavy classes. A 53 kg starter is measured against the 59 kg references, so starts skinny.
- **Technique stats do not change the body** (Claude's suggestion, accepted). They count in
  every class, so they would make a lifter look fully built the moment they moved up. Technique
  is skill, not muscle.
- **Worked through the frozen build rules (§29.11):** moving 59 -> 66 kg keeps the kilos, so PP
  falls about 6%: a little softer, a little more belly, not suddenly fat. A 120 kg lifter with
  half the 59 kg numbers sits near 34% of the 120 kg references: really fat. Cutting back
  restores that class's saved build, and its body with it.
- The body is **looks only**. It never changes strength (§29.11: muscle decides bodyweight and
  size only).

### 38.2 Builds

- ~~Five builds to start: skinny, skinny-fat, average, muscular, big and buff.~~ **Changed
  2026-11-13 (user's pick, CHARACTER_ART_DIRECTION.md §5 and §11): six sculpted bodies**,
  Skinny, Skinny-fat, Fat, Fit, Muscular, Big and buff ("average" is Fit's smallest step), all
  reshaped copies of **one shared base mesh** (clothes, gear and later builds stay cheap to fit),
  with small per-part width/depth steps between them. Each is resized to the lifter's bodyweight.
- **Two separate axes (user's pick, 2026-11-13):** muscle level from PP (Low under 0.35, Mid
  0.35-0.70, High from 0.70; the top looks held for PP 0.95-1.10+) and fat from bodyweight over
  that muscle level's lean weight (about 66 / 83 / 105 kg). Bodyweight moves through the weight
  goal (§38.3, built 2026-11-18) and the admin panel. The exact thresholds are tuned when the bodies are built (art doc §5).
- **Height in the torso (user's pick, 2026-11-13):** the R15 block rig's leg length (HipHeight
  2.0), the torso about x1.35 and the arms x1.2 of the block rig; the player's own head at its
  normal size.
- Roblox can't morph a body gradually, so the look changes in steps. **For later polish (user):
  more than five set builds**, so players don't all share the same five.
- **Idea for later (user, 2026-11-18, not designed):** after trying the weight goal: "make even more
  fatter, bigger, wider, builds". Heavier, wider builds past Fat and Big and buff for the top of
  the weight range (120+ is unlimited, §38.3).
- Style: **one smooth body, no gaps at the joints** (user's pick over chunky pieces), made in
  Blender and uploaded.
- **New look direction (user, 2026-12-03, CHARACTER_ART_DIRECTION.md §14):** sculpted muscle
  bodies in the style of Roblox gym games, from Roblox's avatar generator, made into one growing
  body in Blender. **No default block body:** every player starts on the skinny body. The same
  muscle progression also exists for fat bodies (a player who goes up to 120+ kg without the
  numbers to fill it out looks fat), which matches the two axes above. A width slider per weight
  class sits on top. The top stage may go bigger than the generator's biggest body.

- **Muscle groups and size, restated (user, 2026-12-05, with screenshots of the Power Lifters game and anatomy
  charts):** the body is built from the real muscle groups, every one with its own lines of separation, and the
  **same muscle designs exist in every class**. **Size comes from the weight class** (a 59 kg lifter is fairly small;
  each heavier class is wider with bigger muscles); **the stats decide the build**. Each lift grows its own muscles:
  **deadlift = the back** (traps, lats, shoulder blades, lower back, rear shoulders), **bench = chest, front shoulders,
  triceps and core**, **squat = all of the legs**, and the arms grow with the torso; players never train a muscle on
  its own. A lifter who stays in a class and keeps raising the stats gains pure muscle, no fat. A lifter whose
  bodyweight climbs past what the stats fill out gets **fat in the stomach** (a round belly that pushes forward, the
  visceral-fat references) while the arms and legs keep growing their muscles. Not fixed builds: a slider with many
  steps (look work: CHARACTER_ART_DIRECTION.md, `art/scripts/build_muscle_pieces_01.py`).

- **The muscle body replaces the cartoon body for everyone (user, 2026-12-08).** "Players should start and spawn with
  the muscle bodies, and all animations should be based off the muscle bodies"; "i dont like the cartoon body ... I felt
  the cartoon body was weird, with extremely long arms and small legs." Every player spawns on the untrained muscle
  body (53 kg starter: no muscles) and grows from there. Every animation is made on the muscle body's skeleton. The
  cartoon bodies (CartoonBody08) stay only until the muscle body goes live, and get no more work.
- **No cartoon body in the game at all (user, 2026-12-09):** "I don't want the cartoon body to be in the game at all,
  we made the muscle bodies because the cartoon was just bad, so have the bodies for the game to be only muscle." The
  game ships with muscle bodies only: players and the computer lifters. Nothing new is built, fixed or tuned on the
  cartoon body (the hooked deadlift wrist on it, reported the same day, is not fixed for that reason). The switch
  (`ClothesConfig.MuscleLiveEnabled`) goes on only once the muscle body's lifts work in the game: turned on before
  that, every lift plays the cartoon animation on the wrong skeleton and the bar runs through the body (Studio play
  test, 2026-12-09). Work order in DEVELOPMENT_STATUS.md, "MUSCLE BODIES ONLY".
- **The coaches too (user, 2026-12-09, later the same day):** "I dont want players to keep cartoon bodies, i want cartoon
  bodies completely gone from the game, i want everything to be used with muscle bodies, Coach bodies as well, we can
  remake them and give them their own suitable bodies." The four coaches (and the Gym Owner) are remade on muscle
  bodies, each with a body that suits them; their approved looks (hair, clothes, CENTRAL logos, voices) carry over.
  This replaces the 2026-12-01 coach bodies. Nothing in the finished game uses a cartoon body.
- **Open hands when idle (user, 2026-12-08):** "make sure you inputting the open hand as its idle, i dont want everyone
  walking around with just balled up fist." The muscle body's hand at rest is the open hand; fists, grips and the
  other hand shapes only show when an animation asks for them.
- **The big trained lifters' arms are 30% slimmer (user, 2026-12-10: "We can lessen the size of the big muscluar people
  arms, if its too big and causing a lot of issues", "i do see that it is unporportionally huge", then "B, 30% slimmer" on
  `art/previews/SlimmerArms_120kg.png`).** Thickness only: the length, the muscles, the round shoulders, the joints and the
  hands stay. Fully trained: 120 kg 30%, 105 kg 25%, 93 kg 21%, 83 kg 17%, less below, none at 59 kg and under or on an
  untrained body. Every lifter can now hold their head in a celebration with the face in view; the arms-wide stand-in
  for the biggest arms is no longer used.
- **Untrained heavy lifters are fat, not small (user, 2026-12-08):** "There should be no reason a untrained 120kg, looks
  so much smaller than a trained 120kg." Body SIZE follows bodyweight: an untrained lifter fills about the same space as
  a trained one of the same weight, the difference being fat (round belly pushing forward, softer chest, sides, back,
  thicker arms and legs) instead of muscle. Raising the stats turns that fat into muscle. Starters stay skinny: the fat
  grows with the class (none at 53/59 kg, full at 120 kg) and shrinks as the lifts grow.
  Fat shape APPROVED (user, 2026-12-09, "Looks right", picture MuscleBody_fat_v1: 53 / 59 / 83 / 120 kg untrained,
  120 kg half grown and maxed). Rule: fat = thickness(class) x (1 - the average of the three lifts), so an
  untrained 83 kg carries 0.39 of it and a half-grown 120 kg half. Built in `MuscleBody.luau` (data
  `MuscleBodyDataFat`, from `art/scripts/make_body_fat_01.py` + `export_body_fat.py`).

- **Size per weight class: TALLER AND WIDER (user, 2026-12-06, "Taller + wider").** 59 kg is the base player; inside a
  class the stats make the body more and more muscular up to max; moving UP a class makes the lifter noticeably bigger,
  in height too (one height for everyone made a max-stat 120 kg look wrong). The user's chart is the BODYWEIGHT step
  between classes (59 -> 66 +11.86%, 66 -> 74 +12.12%, 74 -> 83 +12.16%, 83 -> 93 +12.05%, 93 -> 105 +12.90%,
  105 -> 120 +14.29%). A body's weight goes with its volume, so each class's body is that much bigger in VOLUME, mostly
  as width and depth with a little height (like real heavy lifters):

  | class | 59 | 66 | 74 | 83 | 93 | 105 | 120 |
  |---|---|---|---|---|---|---|---|
  | height | x1.00 | x1.02 | x1.04 | x1.06 | x1.08 | x1.10 | x1.12 |
  | width and depth | x1.00 | x1.05 | x1.10 | x1.15 | x1.21 | x1.27 | x1.35 |

  (height = (kg/59)^0.16, width = depth = sqrt((kg/59) / height); 120+ uses the 120 size.) **The hands grow EVENLY**
  (user, 2026-12-06, "Yes, grow evenly"): not stretched like the body (x1.35 wide, x1.12 long made a palm too wide for its
  fingers), but by one factor in every direction, the cube root of width x height x width = (kg/59)^(1/3) (120 kg:
  x1.27), about the wrist; the arm-level fist growth (x1 plain .. x1.62 max) is unchanged on top. Applying the percentages to
  height and width directly was rejected: a 120 kg would be twice the 59 kg's size in every direction. One shared bar
  and plates for everyone (plates x1.15, 2026-12-06); the racks' J-cups adjust to each lifter like a real rack; the lift
  animations that touch the floor bar are made per class by the same scripts (same moves, each class's own lengths);
  bigger lifters grip wider, never narrower.

- **BIGGER STEPS BETWEEN CLASSES (user, 2026-12-11, "120 kg at 7.2"; REPLACES the table above).** On the fully trained
  bodies side by side the 120 kg was only ~10% taller than the 59 kg (the head did not grow): "120kg should be taller ...
  when a lifter grows to a different weight class, they will be getting bigger in all aspects". The user's percentages
  stacked (x2.03 in every direction: a 120 kg twice a 59 kg's height, 11.6 studs) and option C (120 kg 7.8 studs) were
  shown and judged too big; the user picked the version where a fully trained 120 kg stands 7.2 studs (head included)
  against the 59 kg's 5.8 (picture `art/previews/WeightClass_smaller_C.png`). With m = kg / 59:

  | class | 59 | 66 | 74 | 83 | 93 | 105 | 120 |
  |---|---|---|---|---|---|---|---|
  | height (and the HEAD) | x1.00 | x1.03 | x1.07 | x1.11 | x1.15 | x1.19 | x1.24 |
  | width and depth | x1.00 | x1.06 | x1.14 | x1.21 | x1.29 | x1.38 | x1.49 |
  | hands (cube root) | x1.00 | x1.05 | x1.11 | x1.18 | x1.24 | x1.31 | x1.40 |

  (height = m^0.30, width = depth = m^0.56: today's body x m^0.14 in every direction; the head grows with the height,
  so it is no longer one size on every class.) 53 and 59 kg are unchanged (below 59 kg the body stays kg / 59 in every
  direction). Everything made for the classes above 59 kg (lift, celebration, walk-out and ceremony animations, the
  racks' J-cups, seat spacing) is made again for the new sizes.

- **The 53 kg starter is the smallest body; a 59 kg lifter is bigger overall (user, 2026-12-07).** "The starter class is
  53kg and the jump between 53-59 is 11.32% so a maxed out 59kg lifter should be 11.32% all around bigger then the beginner
  body but with the same styles muscle and maxed out body", then "Total size", and on the approved maxed 59 kg body:
  "make sure the 59kg lifter is wider, taller, bigger, etc then the 53kg lifter. the 59kg should just overall be bigger".
  A first test used the chart's own formula from 53 kg (x1.017 tall, x1.046 wide): the user, "I dont really see a big
  difference so lets make it, everything increases by the percentage i gave you ... the whole body all around should be
  11.26% bigger" (the figure given earlier, and the real 59/53 step, is 11.32%). **DECIDED: between 53 kg and 59 kg the
  whole body differs by x1.1132 in EVERY direction** (height, width and depth; +38% in total size), whatever the stats.
  The steps above 59 kg keep the chart above (volume steps) unless the user says otherwise: every direction on every
  step would make a 120 kg lifter 2.26 times the starter's height. **The 53 kg STARTER IS THE ONE THAT
  CHANGES (user, 2026-12-07, "Yes, shrink the 53"):** the 59 kg lifter stays exactly today's size, so everything fitted to it
  (animations, racks, benches, bar grips) stays; the 53 kg starter becomes 1 / 1.1132 = x0.898 of today's body in every
  direction (the hands by the same factor). In the test body since 2026-12-07 (`MuscleBody.classSize`; not live): between
  53 and 59 kg the body follows the lifter's own bodyweight (kg / 59), Claude's choice for the weights in between. The
  53 kg starter still needs its own fitted lift animations and grips, like every other class.
- **The maxed 59 kg look: LEAN AND MUSCULAR (user, 2026-12-07, "Yes approve").** The big body built first "looks right, not
  for a 59kg lifter". A maxed 59 kg lifter keeps a slim frame with every muscle clearly raised on it: full round
  shoulders, round pecs (two discs with a curved lower edge, like a real chest: user, "Make it circular like a real chest", then "a tad
  bit flatter", approved "Yes, chest good"), abs joined down to the hips, muscle all round the hips, glutes that fill the seat; the muscles add about 13%
  to the body's size. No muscle piece may sit loose on its own. **Thickness grows with the weight class (user, 2026-12-07, "Yes,
  grow to 120"):** lean at 59 kg, a little thicker in each class, reaching today's big body at 120 kg (so a maxed 120 kg
  lifter stays exactly as today, class size included). The amount per class follows the bodyweight between 59 and 120
  ((kg - 59) / 61 of the way). The row of classes was shown and approved ("Yes, classes good"): against the maxed
  59 kg body the maxed 66 kg is x1.19 in total size, 74 x1.46, 83 x1.84, 93 x2.35, 105 x3.12, 120 x4.35 (heights +2% to
  +12%); the untrained 53 kg starter is 0.64 of it. Prototype only (`art/scripts/build_muscle_pieces_01.py`, switches
  PIECES_BULK / PIECES_FIST_K / PIECES_SHOULDER_R); in the test body since 2026-12-07 as two sets of key shapes, lean and big, blended by class (`MuscleBody.thickness`). The fist's growth with the arms follows the thickness: x1.20 at max on the
  lean 59 kg body, up to today's x1.62 at 120 kg (same decision).

### 38.3 Gaining and losing weight (approved, not designed in detail yet)

- Today only the admin panel changes bodyweight. **A Bulk / Maintain / Cut setting** on the stats
  screen (the save already has `bodyweight.targetKg`) moves the weight **a little each time the
  lifter trains** (user: "Keeps it fairly easy weight changes as you train"). No food system
  (Claude's suggestion, accepted). Food could come later as an optional speed-up.
- **Being heavier never adds strength at once** (accepted). The heavy "buff" is the faster
  gains a heavier class already gives (§29.3's Hill curve: further from the reference, faster
  gains), so bulking, grabbing strength and cutting back can't be abused (§29.11).
- ~~Amounts per session: to be designed and approved before building.~~ **Designed and approved below
  (user, 2026-11-18, picked from options).**

#### The design (user, 2026-11-18, picked from Claude's options)

| Question | Decision |
|---|---|
| **How the lifter chooses** | **Pick a goal class** (Claude's recommendation, picked): on the STATS screen, MAINTAIN or a goal weight class. ~~The body moves to just under that class's limit (the limit minus 0.5 kg; 125 kg for 120+).~~ **Changed by the user, 2026-11-19:** the bulk or cut keeps going **until the lifter reaches the class limit exactly** (a lifter may weigh exactly 74.00 kg and be a 74 kg lifter, just never over it), and **then the goal switches to MAINTAIN by itself** until the lifter picks again (user: "if a player wanted to bulk from 59-66kg once they get 66kg then it automatically switches to maintain"). So nobody over-bulks or over-cuts. **The 120+ class is unlimited** (user): there is no 125 kg stop; a bulk into 120+ keeps going until the lifter picks MAINTAIN (confirmed by the user, 2026-11-19: "Yes, keep it"), with only a 200 kg safety stop for a bulk left running. Choosing the class you are in fills you out to its top. MAINTAIN holds the weight you have. Stored in the save's existing `bodyweight.targetKg` (no new player data) |
| **The class lines** | The user's table (2026-11-19), unchanged in the code: up to 59.00, 59.01-66.00, 66.01-74.00, 74.01-83.00, 83.01-93.00, 93.01-105.00, 105.01-120.00, 120.01+. **Bodyweight is shown with two decimals** (74.01 kg). The weight never rests on the hair between a limit and limit + 0.01 (e.g. 74.004 kg, which showed as "74 kg ... an 83 kg lifter" in the user's live test): a bulk steps on to 74.01, a cut back to 74.00 |
| **How fast** | **CHANGED BY THE USER, 2026-12-28** ("Were gonna add a panel. and when players are training at a rack, and they pick weight gain to a weight class. they will afk at a rack, and the gains will slowly increase or decrease. so like the longer they are, the more they gain and lose"): the weight moves **0.5 kg an hour the whole time the lifter trains at a rack**, Competition Number or technique, with **no daily limit** (the same speed as before while training strength; practice lifts and meets still never change it). The rack's menu has its own **BODYWEIGHT panel**: weight now, a button for each class, STAY, and how long it takes. STATS keeps its GOAL button. *Before that:* **Fast: 2 kg per full day of training** (user's pick over Claude's 1 kg; Claude warned it makes changing class cheap). Tied to **Competition Number training at the racks**: the weight moves 0.5 kg for each EV earned, and a full day is the daily cap of 4.00 EV (about 4 hours over the lifts), so the daily cap is also the weight cap. The same speed up and down. **Meets, technique training and practice lifts never change weight** (technique has no daily cap, so it can't carry a "per day" speed). One class (7-15 kg apart) is about 4-8 full training days |
| **A spot in the class you leave** | **Stays in its class** (Claude's recommendation, picked): Nationals and Worlds spots, ladder points and State qualifications are kept per class (as saved since versions 17, 27, 28) and wait there. To use a spot, weigh in for that class (§32.7's weigh-in snapshot). **Before a goal would take you out of a class where you hold a Nationals or Worlds spot, the game warns you and asks you to confirm** |
| **Records and bests** | Unchanged: gym records and each class's best Total stay in the class they were set in (§29.11, §31.6) |
| **Strength** | Unchanged: §29.11's builds (moving up keeps your kilos, coming back restores that class exactly, every class you pass through gets a build). Weight never adds strength at once (above) |
| **The body** | The look follows the new weight through the approved build rules (§38.1, §38.2: more weight without more strength looks softer). ~~A new build shows the next time the character spawns.~~ **Live (user, 2026-11-18: "Yes, make it live"):** when training moves the weight into another build, the character is remade on the spot with the new body (clothes and gear back on) **as soon as the lifter is free**: not lifting, not in a meet or Mock Meet, not posed at a rack, not on a cardio machine, not seated. In practice: the moment they step away from the rack. At most once every 20 s. (A change of build from strength alone still shows at the next spawn.) **Grows in place (user, 2026-12-14: "I hope its possible that it can be live progression and players dont have to just reset to see their change"):** the muscle body no longer respawns the character: when its lifts move a whole step (5% of a lift's range) or its weight class changes, the same character's body pieces are swapped for the new body where it stands and its clothes and gear are fitted again (`LifterBodyService.regrow`), at most once every 8 s, still only when the lifter is free. A change of build (not a muscle-body change) still remakes the character. |
| **News** | A line at the top of the screen when the lifter enters a new class and when they reach their goal (Claude's default while building) |

### 38.4 Order

1. The bodies and the look formula (looks only), starting with one average body tested on a
   player and a computer lifter: gear fit, the bar in the hands, the head clear of the squat bar.
2. The other four builds.
3. Bulk / Maintain / Cut (§38.3). **Built 2026-11-18 as the weight goal on STATS, tested in Studio.**
4. Random gear on computer lifters (user approved, 2026-11-12), fitted to the new bodies. **Built 2026-11-16,
   checked on all six builds in a Studio meet 2026-11-18** (§37.2 "What they wear").

### 38.5 The realistic skeleton (user, 2026-11-12, picked from pictures)

Claude showed a real body drawn inside the game's R15 block skeleton: at the same neck height
the block body is about twice as wide, with legs about 0.5 studs shorter. Two options were shown
as pictures (art/previews/BodyOptions_1_vs_2.png). **The user picked Option 2, "realistic"**:
bodies keep real human proportions on a new skeleton, instead of being bent onto the block
skeleton (Option 1, rejected: wide shoulders, low wide hips, short legs).

What it means:
- **One new skeleton for everyone** (players, computer lifters, spotters, the coach). The same
  15 R15 part names, so Roblox's own walk/run/jump still play.
- **Overall height stays about 5.2 studs**, as today, so doors, cameras and the gym still fit.
- **The player's own head is shrunk to about 70%** (Claude's suggestion, from the same
  picture), so it doesn't look like a bobblehead on a real body. To be judged in the first test.
- **All 84 animations are remade** by the existing scripts with the new joint table, then
  re-uploaded. The bar, rack and bench heights in the code are retuned to the new body. Worn
  gear is refitted.
- Done in steps, keeping the game playable: (1) the skeleton and the average body, tested on a
  player in Studio with Roblox's own walk; (2) the animations and lift heights; (3) the five
  builds and the look formula (§38.1); (4) Bulk / Maintain / Cut; (5) computer lifters' gear.

### 38.6 Clothes and the gear toggle (user, 2026-11-12)

User: "build the basic cloths, lift animations, and Fit the gear. in the future i will remove a few downstairs
rooms to replace with, clothing stores. So for now just make a bunch of plain basic cloths, shorts, shoes, shirts.
a Player will be able to toggle on and off, lifting gear. So if they have pants on they can click toggle gear on,
and their singlet (removing pants showing legs), belts, wraps, all of that will be put on, For squat suits, and
singlets. The shirt shall be slightly showing through the empty space of the singlet/squat suit."

- **Basic clothes, plain, free for now:** shirts, shorts and pants, shoes, each in many colours (no logo boxes, so
  no CENTRAL label needed). **Clothing stores come later**, in a few downstairs rooms the user will clear; the save
  keeps a list of owned clothes ready for them.
- **An outfit:** one shirt, one bottom (shorts or pants), one pair of shoes.
- **The gear toggle** (a button in the gear menu): **gear ON** puts on everything in the gear slots (singlet or
  squat/deadlift suit, bench shirt, belt, knee sleeves or wraps, wrist wraps) and **takes the shorts/pants off, so
  the legs show**. **The shirt stays on under the singlet or suit**, showing through its open sides, neckline and
  arm holes. **Except under a bench shirt (user 2026-11-29, "Yes, upload"):** the bench shirt is skin-tight and
  covers the whole shirt, so the shirt comes off while it is worn (over the shirt, the shirt's cuffs came through it).
  Shoes stay on. **Gear OFF** is the outfit alone.
- **How it's built (Claude, tested 2026-11-12):** each piece of clothing and gear is its own Blender mesh, shaped
  over the new body and bending with it exactly like the skin (a test piece followed a raised arm and bent elbow
  in Studio). Colours come from the part colour, so one mesh serves every colour.
- **Claude's default, for the user to confirm:** at a meet, gear goes on automatically for the walk-out (real meets
  require a singlet), and goes back to the player's choice after.
- Order: (1) clothes in Blender, upload; (2) the body on every spawn, the outfit, the toggle, the save; (3) the lift
  animations on the new skeleton; (4) the worn gear remade to fit the new body. Until (3) is done the new body stays
  switched off in the live game (Studio only), so lifting keeps working.

### 38.7 The cartoon style replaces the realistic body (user, 2026-11-12, approved from pictures)

**[2026-12-02: to be replaced by §44.2 (a little more realistic, one body per weight class) once that redesign is
approved from pictures; until then this style stays in the game.]**

**[CHANGED BY THE USER, 2026-11-12]** After seeing the realistic body and its clothes, the user said the models were
"too sloppy" and sent screenshots, 3 Medal clips and a YouTube video of a chunky cartoon Roblox gym game as
references (studied in References/Body Study.md; references only, our bodies are our own). Claude built examples;
after two shoulder fixes the user approved: **"Yes, looks good."** This replaces §38.5's realistic skeleton.

- **The game's original Roblox block skeleton stays.** The full-size Roblox head sits into the body; every existing
  animation keeps working.
- **[CHANGED BY THE USER, 2026-11-20] The neck shows.** Was "no neck". The user, seeing the coaches, the chef, the
  spotters and the referees in Studio: "they have no neck, and their shirts are covering almost to their chin fix
  that ... If i seen my neck was covered or i just had no neck ... i would tell you something." The tee's collar is now
  a round crew neck at the base of the neck (front lower than back), so skin shows between the chin and the collar on
  every build (art/scripts/tee_neck_fix.py, clothes v13). The bodies themselves did not change. Every worn piece
  (clothes, gear, hats, aprons) must fit like this: nothing covering the neck, nothing floating off the body.
- **Style:** every muscle its own smooth, rounded shape, fused into one surface with clean creases where they meet
  (`art/scripts/build_cartoon_body_02.py`). Heavy bodies are smooth and round with a low belly; skinny bodies are
  slim with level shoulders.
- **Width tells the build:** a skinny body is narrow with its arms hanging close to its sides (shoulders about twice
  the head's width); heavy is wider; muscular is widest, its arms where the block arms hang. The skeleton only fixes
  the shoulder's pivot, not where the arm's shape hangs.
- **Hand-shape swaps** (user's pick): real fingers, as separate shapes a celebration switches to: Fist, Open, Point
  (also "shhh"), ThumbsUp (`art/scripts/build_cartoon_hands_02.py`).
- **Still stands from §38.1-38.4:** the build comes from closeness to the class's Progression Reference table, size
  from bodyweight, technique never changes the body, Bulk / Maintain / Cut, gear toggle and clothes (§38.6).
- **From the progression video (Claude's suggestion, not decided yet):** each lift grows its own muscles (squat:
  thighs and glutes; bench: chest, shoulders, triceps; deadlift: back, traps, forearms), growing a little at a time.
- **Dropped:** the realistic MPFB body (LifterBody_01), its realistic clothes shapes and the 70% head. The clothes
  system's code (outfit, gear toggle, save v25, menu) stays and is fitted to the new bodies.

### 38.8 Clothes on the muscle body (user, 2026-12-09)

User: "Yes players will always have to have shorts on, they have no shirt if they choose too, we will have catalogs
of clothing soon, for shirts, pants, shorts, maby hoodies later, Players can choose to walk out with gear or just
normal cloths, but players will have to have a singlet on during meets they can choose if shirt or no shirt probably
in a setting."

- **Shorts are always on.** A lifter on the muscle body is never without shorts (or, later, pants). This is the
  one garment nobody can take off.
- **The shirt is the player's choice:** a player may go without one.
- **Clothing catalogs are coming soon:** shirts, pants and shorts first, maybe hoodies later (the clothing stores
  of §38.6).
- **Gear or normal clothes outside a meet is the player's choice** (the gear toggle of §38.6 stays).
- **A singlet is required during meets.** Whether a shirt is worn under it is the player's choice, probably as a
  setting. This confirms Claude's default at the end of §38.6 (gear on for the meet, back to the player's choice
  after), with the singlet as the part that is not optional.
- **How it is built (Claude, 2026-12-09):** muscle bodies have no fixed builds, so their clothes are not one model
  per build. Each garment is one design that the game fits to every body itself (`MuscleGearFit.luau`, a copy of
  the Blender tools `muscle_singlet_fit_01.py` and `muscle_belt_fit_01.py`) and builds as one bendable piece
  (`MuscleGear.luau`). The shorts are the singlet's own lower half, so a singlet replaces the shorts rather than
  going over them. Wired to muscle bodies 2026-12-09 (user: "Yes, wire them"; `MuscleWear.luau`): shorts in the
  outfit's bottom colour, a worn singlet or suit in its shop colours instead, a worn belt over either. Shirts
  and shoes followed 2026-12-22 (next point).
- **On a phone the clothes colours are wide chips in two rows** (Claude's detail, 2026-12-23, the user can change it): the
  round dots came out 11 pixels wide there. A computer keeps the dots.
- **The neck shows above a shirt** (user 2026-12-23: "can you reveal more neck, the shirt is very upright on the
  head"): T-shirts and long sleeves have a round neckline as wide as the head, with a strip of skin between chin and
  collar on every build and coach, never the chest ("front shows too much", 2026-12-23). Under a singlet a smaller scoop stays inside the singlet's neckline.
  The trap beside the head is lower on every player body, so a collar goes round the neck and never up the head ("it
  should be around the neck not around the head", 2026-12-23); the coaches keep their approved shapes.
- **Shirts, joggers and sneakers on the muscle body (user, 2026-12-22):** the CLOTHES page's T-shirt, long sleeve,
  tank top, joggers and sneakers are fitted per body in the player's colours. **The default shirt stays the grey
  T-shirt** ("keep grey tee"); going without one is the choice NO SHIRT. **Sleeves look the same length on every
  build and on both sides** ("make sure sleeves are all even"): a short sleeve ends at the same share of the
  torso's height on every body. **Shirts stay fitted** over the shoulders and arms ("It should stay fitted,
  because arms are already big for max builds", 2026-12-22), with no hard ridges, flaps or wavy edges where the
  shirt meets its sleeves or the neck. **On the big builds whose shoulders slope down to low arms, the top of the
  shirt blends into the top of the shoulders** ("the top of torso should blend into the top of the shoulders like
  how the body traps would be", 2026-12-22): the cloth runs straight from the collar onto the sleeve, not as a tall
  box with the sleeves hung on lower. **Singlet straps lie on top**, never broken up and never under the shoulder
  muscle ("Make sure the singlet straps are ontop and not getting phased through or not being hidden by skin",
  2026-12-22); the tank top's straps follow the same rule. **Straps lie smooth and flat along the body** ("the
  straps look flared, rough and rigid, instead of smooth and flat along the body", 2026-12-22, on the big trained
  builds in a tank): a strap never stands off the shoulder as a flap, and its edge runs just inside the shoulder
  muscle, clear of it, with the neck opening a little narrower on those builds so the strap keeps its width
  (the result approved by the user 2026-12-22: "Looks good"). **Tops are worn to fit, never boxy** ("The coach
  cloths look extremely boxy, and not worn to fit", 2026-12-22): below the chest and the back a top comes in to the
  waist with the body, on coaches and players alike, and hangs straight only over the waistband; and a top **shows
  a little of the chest and back under it** instead of lying across them as a flat panel (asked 2026-12-22 whether
  shirts should show some of the chest's muscle shape, to soften the fold across the short coach's chest: "Yes,
  try it"; the result approved by the user the same day: "Looks good"). **A body is never
  seen half dressed** ("make sure that does NOT ever happen", 2026-12-22, on a bare body with scraps of colour at
  the hips): when clothes change the old outfit stays on until the new one is fully drawn on that player's screen,
  and a body with no clothes yet (just spawned, just grown) stays out of sight until its clothes are on. At a meet the picked shirt is worn under the singlet (a tank top is not drawn
  under it); a bench shirt replaces the shirt; joggers replace the shorts and hide knee sleeves and wraps.
  Built, Studio-tested and committed 2026-12-22 (3432c12), not published; see DEVELOPMENT_STATUS.md.
- **Knee gear, wrist wraps and the bench shirt on the muscle body (approved by the user 2026-12-12):** knee sleeves,
  knee wraps and wrist wraps are fitted per body like the singlet (`MuscleGearLimbs.luau`). The **knee wraps** follow
  the user's photos: a strap wound up the knee in leaning turns, each turn's edge standing out, lines along the strap,
  a flat turn to start and finish, the loose end hanging at the outer side ("yea there good"). The **bench shirt**
  follows the user's four photos: **one solid colour** (said twice) and a **wide, low opening** across the upper chest,
  over the tops of the shoulders and round the upper back, so the traps and top of the chest are bare and the
  singlet's straps lie on the bare traps; short sleeves over the shoulder caps to just above the elbow; worn under the
  singlet without ever showing through it. A crew-neck shirt with dark sides was rejected ("just looks like a normal
  shirt").
- **Heavy classes have a thick waist (user 2026-12-12, "Yes, thicker waist"):** the user found the fully trained
  120 kg body "extremely weird ... the waist is extremely small and looks like its getting compressed while the chest
  is large and poking out". From 83 kg up the torso's sides run straighter from the chest to the hips (83 kg 72%,
  93 kg 77%, 105 kg 82%, 120 kg 87% of the torso's widest, sideways only; `MuscleBody.WaistShare`); 74 kg and lighter
  keep their own shape, and the coaches keep the bodies approved for them. **Revised the same day** ("too boxy, and the
  back sticks out unproportionally"): not straight sides but a gentle curve from the hips to the chest (83 kg 70%,
  93 kg 73%, 105 kg 76%, 120 kg 80% of their width), the belly and sides filling out and the back only a little.
- **A rounder chest (user 2026-12-12):** "its just flat and flares out ... have a little bump on the middle chest area"
  and "a little pinch crease". The chest's front curves back toward the sides so its middle is the forward-most point
  (the bench bar still lands where the animations put it), and the fold along its lower edge is smoothed. Every
  player class; the coaches keep theirs. Second pass the same day ("like you put a clay and flat it out ... the top part
  ... like you can peel it off ... looks like a dent ... Give it a smooth small curve"): the chest's front is one smooth
  small dome, highest in the middle, rolling back to the sides, up to the collarbones and down under the chest, with no
  ledge at its top and a softer step under it.
- **Shorts length (user, 2026-12-09: "also make shorts longer"):** the shorts end three quarters of the way from hip
  to knee; the singlet's legs stay at half. **Approved from pictures (user, 2026-12-09: "Yes, length good").**
- **At a meet (built 2026-12-09):** while a lifter is in a running meet the saved singlet or suit is on even with the
  gear toggle off; the rest of the gear follows the toggle. **Claude's default, for the user to confirm:** a lifter
  who owns no singlet wears a plain one in their shorts' colour for the meet; it is a look only, not a gear item,
  and gives no bonus.

## 39. Nationals (user, 2026-11-17, picked from options)

> **LIVE FOR EVERYONE [DECIDED BY THE USER, 2026-11-18]** after their live phone test and a two-player test ("Everything
> is good, 2 is tested too its good"): `NationalsConfig.Live = true`. Every spot-holder sees Nationals, one every 2
> hours, at least 2 lifters. (The "NOT LIVE YET" notes below are history.)

The step after State (§35.4): this settles §35.8's "Not decided here: Nationals itself". Entry is the **Nationals spot**
(§36.4: 10 top-3 State placings in a class; built 2026-11-17). Real players only (§37, [FINAL]); cheering and the big
presentation apply, as at State and up (§36.4). Numbers marked **[PROVISIONAL]** are starting values.

| Question | Decision |
|---|---|
| **How lifters get together** | **At set times, across all servers.** Spot-holders are rare, so one server would seldom have two. Every **2 hours** **[PROVISIONAL]**, every spot-holder who is online and signs up is sent to **one Nationals server**, where the meet runs (each about 30-40 minutes). Claude's note: this needs cross-server teleports (a reserved server) and a sign-up queue shared by every server; the user accepted the bigger build. |
| **Where** | **A new, bigger arena** of its own, made in Blender. **The user will send reference photos** first, as for State (§36.1). |
| **Ranking** | **Per weight class:** a **National Champion** in each class ("74 kg National Champion"), plus Runner-up and 3rd, by total in the class. Lifters lift in the class their spot is in. |
| **A class with one lifter** | **They can win it if they finish with a total**, as at real meets. |
| **What it pays** | **5x the Local prize pot** **[PROVISIONAL]**, National Champion / Runner-up / 3rd **titles and trophies per class**, and a better rare-suit chance than State. |
| **What it leads to** | **Each class's National Champion qualifies for Worlds.** Worlds stays as designed (§31, §32). |
| **The spot afterwards** | As decided for the spot (§36.4): competing at a Nationals keeps the spot for the rest of that month; then the class goes back to 0 placings. |

**Not decided yet:** the arena's look (the user's photos), how a Worlds spot is stored and how long it lasts, the
rare-suit chance's number, and how long the meet's format runs with many classes at once.

**Build order (Claude's recommendation; the user decides):** 1) the cross-server sign-up and teleport, tested with a
stand-in venue (the State arena re-dressed) so the hard part is proven first; 2) the meet itself per class, titles,
pay and the Worlds spot; 3) the new arena from the user's photos, in Blender, then swapped in.

> **[DECIDED BY THE USER, 2026-11-17] Sign-up, the meet clash and the minimum** (picked from options, for step 1):
> - **Where to sign up:** the **MEETS list** (a NATIONALS row) **and a NATIONALS desk** (in the State arena's lobby, beside
>   the State desk, for now).
> - **A spot-holder mid-meet elsewhere when Nationals starts:** **pulled out of that meet** (it counts as withdrawing:
>   their misses so far are saved, no total) **and sent to Nationals.** Claude had recommended "stay, go next time".
> - **The minimum:** **2 lifters across all servers.** Fewer: no Nationals, and every sign-up carries to the next one.
>   (This also covers "a class with one lifter": with 2+ at Nationals, a class can still have only one.)
> - **The arena (user, 2026-11-17, during step 1):** "i dont want nationals to be another arena, i have my reference
>   photos". The State arena re-dressed is **only the step-1 stand-in**; Nationals gets its own arena from the user's photos.

> **[DECIDED BY THE USER, 2026-11-17] The Nationals arena (step 3)** (references and study: `References/Nationals Arena/
> Nationals Arena Study.md`):
> - **The building** is based on the user's exterior photos: a long hall with a row of repeated pitched roof bays, exposed
>   steel truss frames in front, a glass front, teal roofs and a brick base. **The inside** follows the user's civic-center
>   photos (tiered blue seats along the sides behind a rail, exposed blue roof trusses, a wide lifters' floor), **lit as a
>   dark room with the platforms spotlit** (the user's two lighting photos), and **each platform looks like the user's
>   YouTube meet**: a low raised stage, a tall backdrop, a big video wall above it, side drapes, matching loaders, the head
>   referee in front. Branding says CENTRAL / NATIONALS, never the real logos.
> - **4 platforms** (Claude had recommended 2, as in the video).
> - **The building stands in every server too** (Claude had recommended the Nationals server only): a landmark on the
>   plaza anyone can visit; the meet itself only happens in the Nationals server.
> - **Lifters arrive outside and walk in** (Claude's recommendation): they land in front of the glass front and go in.
> - **Simple crowd figures** fill the stands (the Nationals server holds only the lifters, so the stands would be empty);
>   kept cheap, with the crowd sounds.

> **Built (2026-11-17): step 3, the arena** (after the user approved the blockout and the detail previews). The building
> stands on the plaza in every server, left of the gym's front and facing it; hold E at the porch's doors to go in (you
> arrive on the main stand's concourse, by the NATIONALS desk; EXIT takes you back out). Inside: the dark hall with 4 lit
> platforms, the crowd in the main and end stands (the end stands stop at the backdrops' line: user, "spectators that
> are just watching nothing"), the banner, the officials' tables and a warm-up area. At Nationals, lifters land outside
> the porch and walk in. The porch sign counts down to the next Nationals ("Coming soon" while it isn't Live). The State
> arena is no longer dressed as Nationals and its Nationals desk is gone.

> **[DECIDED BY THE USER, 2026-11-17] Arena fixes after seeing it in Studio, and the Nationals meet's look** (user's
> words, then picks):
> - **Barricades** where the officials' "CENTRAL desks" stood (the desks go), and **barricaded all around** the meet
>   area, with walls nobody can jump over. **Spectators may walk round into the warm-up area** (its racks usable by
>   **anyone in the hall**), but **cannot cross the white line** between the warm-up area and the stages; lifters pass.
> - **More warm-up racks**; **callers, benches and chalk stands** as at State.
> - **A bigger hall** (the plaza building stays its size) with **wider gaps between the platforms** for the lifters to
>   walk through; **the curtain stands line up with the platform screens**.
> - **Screens:** the lifting order (**up, on deck, in the hole**...) and **the live screen** (the lifter's minigame), as
>   at State.
> - **A new Nationals walk-out** (in place of the lifter and coach at the chalk stand): the lifter chalks up, then waits
>   **right behind the curtain** in a "flow state", rocking back and forth, while the crowd's chant builds; a small text
>   says **"click anywhere to step onto the platform"**, and a click anywhere starts the walk out.
> - **New chants for Nationals** in the same style as State's, with **different voices**, **not louder but more people**;
>   and **new crowd cheers**, none reused. **"The same quality as the other AI generated voices"** (ElevenLabs, as
>   before).
> - **Order (user's pick):** the arena fixes now; then the Nationals meet itself (step 2), with the screens, the walk-out
>   and the chants built into it.
>
> **[DECIDED BY THE USER, 2026-11-17] The Nationals meet (step 2)** (picked from options unless quoted):
> - **Format:** the lifters' classes are shared out across the **4 platforms, which all run at the same time**, each
>   lifting its own lifters in turn (lightest bar first), like real Nationals. About 30-45 minutes.
> - **The Worlds spot** (each class's National Champion): **like the Nationals spot**: kept until the player competes at
>   Worlds, reset when the month of that Worlds meet ends.
> - **Rare-suit chance: 1%** (State's 0.5% doubled) **[PROVISIONAL]**.
> - **Ties: a lift-off** (user's own idea: "sudden death type game, where the lifter is invited into the platform, they
>   get to choose their lift of choice, the number gets bumped up by 2.5kgs"). Only for ties for **1st, 2nd or 3rd** in a
>   class (lower ties share the place). Each tied lifter is called onto the platform and **picks squat, bench or
>   deadlift**; their weight is **their best in that lift + 2.5 kg**. **They keep going until one misses:** everyone
>   makes it -> +2.5 kg again; everyone misses -> again at the same weight; some make and some miss -> those who missed
>   are out; until one is left. The lift-off **only decides the place**: totals and saved bests don't change. (Claude's
>   guard, not the user's: an attempt nobody starts in time is a miss, and after 5 rounds where everyone missed, the
>   lighter lifter wins, so a lift-off can't run forever.)

> **Built (2026-11-17): the arena fixes.** A bigger hall with the platforms 52 studs apart (wide gaps between the
> curtains), the curtains in line with the screens, barricades in place of the officials' desks and along both sides,
> walls nobody can jump, the white line as the spectators' limit, and each platform's lifters' zone behind it: chalk
> stand, benches, caller and lifting order board (the board fills in with the meet). 30 warm-up racks anyone in the hall
> can practise on. The screens' live content, the walk-out and the chants come with the meet (step 2).

> **Built (2026-11-17): step 2, the meet itself (code; NOT LIVE YET, `NationalsConfig.Live = false`).**
> - **Start:** once every lifter sent to the Nationals server is inside the hall, or 2 minutes after the first landed
>   (Studio 20 s; anyone still outside is walked in). Each lifter must weigh in at the class their spot is in. Every
>   lifter uses up their spot as the meet starts (it resets once that month is over).
> - **Platforms:** the lifters are sorted by class, lightest first, and dealt onto the 4 platforms in blocks; all 4 run at
>   once, each with its own benches, caller and order board (UP, ON DECK, IN THE HOLE).
> - **The walk-out:** called up, chalk at the stand, then walk round to stand **right behind the curtain** while the
>   crowd's chant builds; a small line says **"CLICK ANYWHERE TO STEP ONTO THE PLATFORM"** (TAP on a phone). After 30 s
>   they step out anyway. Behind the curtain they are in a **"flow state"**: a 4 s loop, rocking slowly forward and back
>   on planted feet, head bowed, a slow breath, the hands shaken out loose halfway.
> - **Chants (new for Nationals):** new ElevenLabs voices (a national crowd of men and women, deep and high voices), two
>   phrases per lift (LIFT OR LOSE / LET'S GO when making it wins the class; SQUAT IT UP / STAND IT UP; PRESS IT UP /
>   LOCK IT OUT; LIFT IT UP / PICK IT UP), mixed like State's but with twice the people, at the same level over the
>   crowd (more people, not louder). The chant **builds** while the lifter waits behind the curtain (30% to full over
>   12 s) and stops at the lift's result. The hall also has the arena crowd in the background now.
> - **Crowd shouts (new for Nationals):** 32 new voices for the walk-out (8), during the lift (10), after a good lift
>   (8) and after a miss (6); Nationals never plays the Local/State takes.
> - **[DECIDED BY THE USER, 2026-11-18] The curtain, the cinematic and the camera** (user: "for the 'flow state' i was
>   looking for more of a cinematic animation with camera angles and lighting, also i told you to extend the curtain
>   farther, so ... once the user clicks, they are seen using their arms and moving the curtain to enter the platform";
>   "Once you finish your lift, you camera is seen going behind the screen ... you might want to place the banner
>   farther back"; their reference: a performer from behind before a lit red stage curtain). Built:
>   - **The curtain:** the lifter's side of each stage set is now a **10-wide stage curtain** (4 panels, folded on both
>     faces, **black**, user 2026-11-18: "make curtains a black, design") with a **split** in the middle that the lifter
>     waits behind and **walks through** (no longer round the end). **[DECIDED BY THE USER, 2026-11-18]** From the split
>     they walk **along behind the stage** to **steps in the middle of its back edge**, up them and straight in to the bar
>     ("walking from the curtain, to behind the platform. Not with the stairs on the right side"; from the side they
>     walked through the rack's frame); the walk back is the same way. The two middle panels **swing apart** as anyone walks through (an upside-down V, the bottoms
>     trailing the way they walk) and fall closed after, on every screen. The stage's light shows through the split and
>     under the hem while it is closed. The coach goes round the curtain's outer end. The other side keeps its narrow
>     drape.
>   - **Waiting behind it (the lifter's own screen):** the film look (black bars, soft background, the attempt and weight
>     as a caption, "CLICK ANYWHERE TO STEP ONTO THE PLATFORM" in the bottom bar), a warm top light over them, warm pools
>     of light on the curtain and on their face, a cool fill from behind, and **two** slow shots: wide from behind
>     looking across the curtain, then their profile, held until they step out (four in turn until 2026-12-23; user
>     2026-12-20: "DO NOT HAVE SO MANY ... Smooth camera movement for all cinematics"). The flow-state rocking plays
>     throughout.
>   - **The click:** their hands come up together into the split, push the halves apart and hold them wide as they step
>     through (an arms-only move over the walk). The camera goes over to the stage side, low (through a short dim, no cut), as the curtain parts and they
>     come through toward it, travels ahead of them along the backdrop, and stays ahead of them to the bar (2026-12-23).
>   - **The walk back (State and Nationals, 2026-12-23, "Smooth camera movement for all cinematics"):** one camera stays with
>     the lifter from the lights to the next weight, as at Local meets. At State it steps to their side while they choose; at
>     Nationals it dims over to a still view backstage as they go through the curtain. The walking camera turns at most 100
>     degrees a second round corners, and the shot held after the lights starts softly.
>   - **[DECIDED BY THE USER, 2026-11-18] The curtain line is closed all the way across** ("place a curtain that coveres
>     these open areas"): black curtain runs fill the gaps between the stage sets and out to the side barricades, so
>     nobody sees past the sets into the lifters' zone or the warm-up area. The coach follows the lifter through the
>     split (the curtain parts for them too) to watch from beside the stage.
>   - **The camera:** in the Nationals hall the camera never goes behind a backdrop/curtain or outside the building's
>     walls and roof (zooming out stops at them); after a lift it stays on the lifter's side. The **backdrops moved 5 studs
>     further back** from the stages (7 behind each stage's back edge), and the lifters' area, white line (y 41) and
>     warm-up rows moved back with them.
> - **Placing:** per weight class by **total in kg** (not GL points), live and final. The race, "FOR THE WIN" and the
>   standings all go by class.
> - **Pay:** each class has its own prize pot, **x5**. Titles per class ("59 kg National Champion"), trophies, 1% suit.
>   The class winner earns that class's **Worlds spot** (saved, schema 28; Worlds itself is not built).
> - **Lift-off** as decided above, with a small 3-button pick (each lift and its weight); 15 s to pick, else their
>   strongest. It never adds to totals, bests or records.
> - **Awards:** class by class, lightest first, each class's top 3 on the podium for 14 s; the callers announce each
>   National Champion. Then everyone is sent back to the game 45 s later.
>   **CHANGED 2026-11-27 (user: the podium ceremony at Nationals; "Classes with a player, state and nationals above don't
>   get computer lifters"; the coach walk "When their class is called"):** each class with a podium gets the full §40.5
>   ceremony (the line, the referee, medals for 2nd and 3rd, the floating trophy over 1st, handshakes, the step up), then
>   its 14 s on the podium. As a class comes up, its podium players have their end-of-meet scene then and there (the
>   coach's pat and line, the walk together into the line), one after another, 3rd first: a class shares one platform and
>   its one coach. Lifters off the podium have their scene at the meet's end, as before.
>
> **[DECIDED BY THE USER, 2026-11-18] Platforms, points, screens and two cinematics** (after the user's first two-player
> lift-off test: "if there is two people in the same weight class ... they are split into two different platforms"):
> - **Same class, same platform. BUILT.** A weight class stays together on one platform; with more classes than platforms,
>   whole classes are packed onto them evenly; only a class bigger than a platform's benches spills over.
> - **Everyone on points when a class has one lifter. BUILT.** ("If there is two people at nationals and they are in
>   different weightclasses, they will compete off the point system"; the user picked "Everyone on points".) If any class
>   has only one lifter, the WHOLE meet is placed together by GL points, as a Local meet: one podium, one x5 pot, the
>   title is plain "National Champion" (no class), no lift-offs (the points ranking settles ties). Claude's defaults, for
>   the user to confirm: the points winner still earns the Worlds spot in their own class; classes of 2+ in that meet are
>   placed on points too. Otherwise, unchanged: each class by total.
> - **Live screens. BUILT.** One per platform hanging over the white line facing the warm-up area, and one per platform at
>   the front facing the stands (in the banner's band, the banner narrowed to fit), each showing that platform's lifter
>   and their live minigame like its video wall.
> - **Benches for 40, nobody inside anybody. [DECIDED BY THE USER, 2026-11-18]** ("the tied lifters spawn extremely
>   close together, make sure for the bench it will always be big enough for 40 people to fit on them, without phasing
>   through each others body, or being inside each other"). The seats were 1.95 studs apart and the slimmest body is
>   2.74 wide. Now each platform has **one row of 10 seats, 4.4 studs apart** (the widest body build, 4.31 hand to
>   hand, with a little air): 4 platforms x 10 = 40, Nationals' most. The row is four of the meet benches end to end
>   (each a tenth bigger), set back from the chalk stand, with 8 studs open between one platform's row and the next. A
>   small field sits together, by the caller. (Claude read "40 people" as the hall's 40 lifters, 10 a platform; say if
>   it meant 40 on every platform.)
> - **Nobody walks through anybody. [DECIDED BY THE USER, 2026-11-18]** ("every frame you can see the characters
>   phasing through each other even when they are walking. fix that make sure they are shoulder to shoulder not inside
>   each other, and make sure their is a separation between the walk"):
>   - **A lane** runs along each bench row, clear of the knees of the lifters sitting and of the chalk stand, the caller
>     and the coach (the coach rests 1.5 studs nearer the backdrop for it). A lifter leaving their seat steps straight
>     out to the lane, walks along it, and only then turns off; one coming back walks the lane to the spot in front of
>     their seat and **steps back** to the bench.
>   - **At a lift-off the tied lifters stand on that lane, shoulder to shoulder**: each takes their own body's width
>     with 0.3 of air to the next, in the order they sit along the bench, so no two walks cross. They **get up one
>     after another** (0.6 s apart, the one nearest the curtain first) and walk in a file; the same back to the bench.
>   - Checked with the game's own walk maths on every pair of seats and both the slimmest and widest bodies (98 walks):
>     nobody is ever inside anybody; the closest is two of the widest bodies sitting side by side (0.04 of air).
> - **Lift-off cinematic. BUILT (2026-11-18), tested in Studio with one player; two players not yet.** For every medal
>   tie: both tied lifters are put in a cinematic where the judge walks through the curtain to tell them together that
>   they must lift off for that place; then they pick their lift. How it plays (about 28 s, on the tied lifters' screens
>   only; everyone else in the hall just sees the judge walk):
>   - **[DECIDED BY THE USER, 2026-11-18, after seeing the first version]** ("i see both people just get up then wait at
>     the curtain. Make it where the ref comes through, looks at the two lifters, then they go to him, then he says what
>     he has to say"): the tied lifters **stay on their bench** (anyone up and about is walked back to their seat first).
>     The judge comes through the curtain, **stops and looks over at them**; they **get up and walk over** to stand side
>     by side in front of the judge, who turns with them as they come; **then** the judge speaks. The crowd comes up as
>     the tie is called.
>   - **The judge is the platform's head referee**: gets up off the chair with the **score sheet** (the coach's
>     clipboard, in the left hand), walks along the stage's front behind the side referee, down the stage's side, along
>     the walkway behind it and **through the curtain's split** (the curtain parts, as for a lifter).
>   - **Five shots** (seven until 2026-12-23; fewer after the user's "there is ALOT of camera angles switches ... Just have
>     smooth camera movement ... for all cinematics", 2026-12-20): the tied lifters on their bench from in front ("74 KG ·
>     LEVEL ON 512.5 KG / TIED FOR 1ST PLACE"); the judge getting up with the packed stands behind, the camera turning with
>     them along the stage; in the lifters' zone as the curtain parts and the judge steps through, stops and looks over;
>     from beside the judge as the lifters get up and walk across to them; past the judge's shoulder onto the lifters' faces
>     for all the judge says. The camera glides from one to the next, or dims softly where it can't.
>   - **What the judge says, shown in the bottom bar and SPOKEN** (user 2026-11-18: "tell elevenlabs to generate the
>     same voice for the text": the announcer's own voice, since the announcer is the head judge; ElevenLabs "David -
>     Sports Arena Announcer", firm, raising his voice over the packed arena). The words on screen and aloud are the
>     same, so they carry no class, total or name (those are in the caption): "You finished dead level on total. First
>     place goes to a lift-off." (a take each for First, Second and Third) then "One lift each, your choice: your best
>     plus two and a half kilos. Miss while another makes it, and you are out." (Claude's wording, for the user to
>     change.) Only the tied lifters hear it. The four recordings are uploaded and in the game (user 2026-11-18: "Yes,
>     upload all").
>   - Then the film look ends and the **3-button pick** comes up, the judge waiting in front of them. Once everyone has
>     picked (or the 15 s run out) the lifters walk back to their benches and the judge walks back through the curtain
>     and **sits down again** before the first lift-off attempt (the lift-off needs its head referee).
>   - No lift-off, no cinematic: a meet placed on points has none. Nothing here changes a total or a place.
> - **Opening cinematic. BUILT (2026-11-18), tested in Studio with one player, the announcer's microphone and speaking
>   move uploaded and in (user: "Yes, upload all").** When the
>   lifters enter the meet area: a flying camera tour of the venue; then a pan to the announcer (a judge) talking to the
>   crowd under a spotlight, in a real voice: "Welcome ladies and gentlemen, to Central Nationals! Where these lifters will
>   be in an all or nothing battle, competing for the Worlds invitation! This meet will begin shortly!"; he walks back to
>   his seat; then back to the lifter, whose coach says (text only, no voice yet) either "Alright, no one is competing in
>   your weight class today, so you will be judged based off points" or "Alright, there is your competition [the
>   competitors highlighted]. We are going to play it smart, win this meet and get you your invitation". How it plays
>   (about 35 s, on every lifter's own screen, with SKIP in the corner; spectators see and hear the announcer in the hall):
>   - **When:** the lifters sit down on their benches, the weigh-in shows (6 s), then the opening, then the first round.
>     (Claude's order: "This meet will begin shortly!" then runs straight into the meet.) It waits until the hall has
>     fully arrived on every lifter's screen: a hall only just walked into shows its lights late, and the tour would fly
>     through a black room. A lifter who walked in early waits for nothing; at most 35 s.
>   - **A title card (4 s):** black, "NATIONAL CHAMPIONSHIP / CENTRAL NATIONALS", fading into the tour. (Claude's
>     addition, and it has a job: the camera waits at the tour's start behind it while the hall's light settles, so the
>     picture comes up on lit platforms.)
>   - **The tour (10 s):** one flying move, from high over the far end of the main stand, down across the crowd and along
>     the lit platforms, landing on the spectators' floor in front of the announcer.
>   - **The announcer** is the head referee of the platform nearest the middle that has lifters: gets up, walks round the
>     chair to stand between it and the barricades facing the stands, a spotlight comes on, and the recorded welcome plays
>     over the hall's speakers for everyone in the hall (the words run in the bottom bar in step with it; the crowd
>     cheers after "Central Nationals!" and at the end). **One slowly drifting shot** from the front with the lit platform behind, staying on him back to the
>     chair (three shots until 2026-12-23; fewer views, as the user asked on 2026-12-20).
>     He holds a **microphone** to his mouth in his closed right hand and talks with the open left arm in step with the
>     words (wide to the crowd, up on "Nationals", back at the platforms on "these lifters", three beats on "all or
>     nothing battle", up on "Worlds", an open palm and a nod on "begin shortly").
>   - **Back to the seat:** he walks back to the chair and sits (the microphone goes away with him).
>   - **The coach:** each lifter sees their platform's coach standing in front of THEIR seat, talking. Alone in the class
>     on a points meet: the first line, one held shot. With rivals: "Alright, there is your competition." goes to the
>     rivals on the bench **outlined in yellow**, then back to the lifter's own face for "We are going to play it
>     smart...". Rivals are the rest of their class, or everyone when the meet is on points.
>   - **Claude's addition, for the user to change:** on a points meet a lifter whose class still has others in it hears
>     "Alright, some classes are short today, so everyone here is judged on points. There is your competition." (the
>     user's first line would be untrue for them).
>   - Also changed with it: while nobody is on them the Nationals screens now say "CENTRAL NATIONALS / NATIONAL
>     CHAMPIONSHIP" (they showed the Local meet's "OPEN / SIGN UP AT THE DESK / LOCAL MEET").
> - **Voices** (user): every voice realistic, with emotion, in the context of a huge packed powerlifting meet; the Roblox
>   text-to-speech caller is too robotic and can't say usernames.

> **[IDEA, NOT TO BUILD YET: the user's planned first update after release, 2026-11-17] Spectating Nationals from a
> server list.** When a Nationals begins, other players can join its server **to spectate only** (so the cheer bar still
> works), from a **server list** any player can open. Each server shows its **own name**, **region**, **player count**
> and a **"Kg Total"**: the server adds up every player's total (5 players with 100 kg totals = 500 kg), so players can
> see whether a server has a lot of competition. The user will say when to start it ("once i say the game is ready to
> release") and welcomes better ideas then.

> **Built (2026-11-17): step 1, the gathering. NOT LIVE YET** (`NationalsConfig.Live = false`: in a live server only admins
> see the NATIONALS row, test Nationals come every 10 minutes and need 1 lifter; the desk is only built when Live).
> - **The timetable:** a Nationals every **2 hours** on one clock for every server (00:00, 02:00 ... UTC) **[PROVISIONAL]**;
>   sign-ups close 60 s before; signed-up lifters are warned 30 s before ("even out of a meet").
> - **Signing up:** the NATIONALS row ("NATIONALS · x5", the countdown, how many signed up across the game, SIGN UP / TAKE
>   OFF) and the desk. The server checks the spot in the class the player weighs in at now; without one: "Nationals is for
>   spot holders: 4 / 10 toward nationals in 74 kg". The MEETS tab counts down "NATS 1:59" when no meet is sooner.
> - **The shared list:** Roblox MemoryStore (free within its quota), one list per Nationals, readable by every server.
> - **The start:** one server wins the round, reads the list and either cancels (fewer than 2: "Not enough lifters signed
>   up across the game (1 of 2) ... You're on the list for the next Nationals") or reserves ONE Nationals server and lists
>   who goes (the first 40 signed up; the rest carry over). Every server then pulls its own lifters out of any meet and
>   teleports them there (3 tries; a lifter it can't move goes on the next list).
> - **The Nationals server:** brings each listed lifter into the State arena dressed as NATIONALS (banners NATIONALS / CHAMPS
>   / CENTRAL over the modelled STATE CHAMPS, the centre cube and end signs "NATIONALS CHAMPIONSHIP", the State desk and
>   entrance sign say so); anyone not listed is sent back; no State meet runs there ("HOSTING NATIONALS"). The NATIONALS row
>   reads "YOU ARE AT NATIONALS · 74 kg · 3 LIFTERS" with LEAVE, which teleports back to a public server.
> - **Not yet:** the meet itself (step 2: per class, titles, x5 pot, Worlds spot, `markNationalsCompeted`), the arena
>   from the user's photos (step 3).
> - **Added the same day (user's first live test: "mobile players cannot enter", "no start nationals immediately"):**
>   the phone player was another account, hidden by the admin-only lock, so **testers** were added
>   (`NationalsConfig.TesterUserIds`: listed accounts see and join it too while not Live), and the admin panel got
>   **START NATIONALS NOW**: the next Nationals starts 30 s after the press **in every server** (each server with someone
>   signed up looks for it every 5 s and moves its sign-ups to it); the timetable carries on after it.

## 40. Strength boosts, the gain display and unboxing (user, 2026-11-19)

The user, after a live test ("how low stats you gain from training"): gains must feel faster without killing
longevity. These are the user's decisions; the numbers are **[TBD]** until each part is designed and built.

### 40.1 Decisions

| Topic | Decision |
|---|---|
| **Pacing target** | **A dedicated player starts breaking records in about 2 months** (user: "three is too much specially for the state of Roblox right now"). Boosts count **inside** that target: the base rates get set so a player who uses the boosts lands near 2 months, not far under it. **Measured with a normal set of boosts on** (user 2026-11-19, picking Claude's suggestion). **No Robux "2.0x" gain boost:** daily quests give enough that players won't need one (user) |
| **Meets with computer lifters** | **Full strength** (built 2026-11-19, §37.1): "I want players to be able to grind local meets for stats" |
| **The gain display** | **Every gain shows on screen**, of any kind (user: "gains as a whole should be on a screen gain display. Any sort of gains"): training, meets, quests, boosts, technique. **BUILT 2026-11-19 (§40.4)** |
| **Meets** | The best way to grind strength. **Meet gain boost** items raise what a meet gives |
| **Training** | **AFK-able** (already: §34's stations). **Training gain boost** items raise what training gives |
| **Cooking: steaks** | The **training** gain boost. **Infinite stacking** stays (§25's table: 1 steak +1% ... 500 steaks +250%; more steaks cook longer into one bigger steak). The user's reasons: it trades real training for cooking, and steaks are bought **with coins only, never Robux**. Steaks let you gain **more**, not only faster |
| **Cooking: meet meals** | The **meet** gain boost: raises the strength a completed meet gives. **Designed and built 2026-11-23: §40.7 "Meet meals"** |
| **Monetization: cooking** | A Robux item that **skips the cooking time** (the steaks themselves stay coins only). Built 2027-01-01: **COOK SKIP, 250 Robux**, from the chef (§40.7) |
| **The strongman gym's rare NPC** | Not called steroids. A **rare NPC** spawns at the strongman gym and sells **stat gain boosters** (any stat gained is boosted). A **"TP" notification** to every player when it spawns (the user sees this as monetization). **Limited stock: only half the player count can buy one**. **Boosters cost coins** (user 2026-11-19: "NPC boosters will be for coins. Like The steroid guy") **Designed and built 2026-12-07: §45.2-45.3 (Experiments 861-863)** |
| **Daily quests** | Given by NPCs; **a huge stat gain**, so players come back daily and get stronger even without playing a lot. **Free** (user 2026-11-19). **They give strength (Competition Number) directly** (user 2026-11-19, "Strength directly", picking Claude's recommendation over a gain boost). **[CHANGES §34.2's frozen rule]** that CN comes only from training and meets, and §29.5's "daily quests award no CN": quests are now a third source. The amounts count inside the 2-month target |
| **Coaches** (answers §22's open question) | The coach NPCs (the upstairs Coach room) **give the daily quests**, and players can **get coached** by them (user 2026-11-19): a **Squat Coach, Bench Coach and Deadlift Coach** each **make that lift's minigames easier**, and maybe **an all-round coach (squat, bench and deadlift) gives more gains**. Another source of stat gains, so it counts inside the 2-month target. **[TBD]:** how you get one (coins? quests? for how long?), how many at once, how much easier |
| **Crates** | **Never bought with Robux** (user 2026-11-19), so Roblox's paid random item rule doesn't apply. Robux stays for convenience: the cook skip, the unboxing skip pass (§40.3). The user may look at monetizing **celebrations** later |
| **Gear** | A **huge part of the game**: technique gear, stat gain gear, and fun designs (e.g. **a duck floaty as a belt**) |
| **Unboxing** | Must be **extremely exciting**: an unbox animation, and a **Legendary puts you in a cutscene**, e.g. a blacksmith hammering a belt whose latch and leather are squeezed out of molten lava: over the top on purpose, so players laugh ("is it really this serious"). Study big Roblox games' unlock animations first. **The user's detailed design (character opens the crate, crate pulls you into a volcano dimension, a giant powerlifter forges a Lava Belt, an 80 Robux skip for basic animations): §40.3** |

### 40.2 Claude's notes to settle while designing (2026-11-19)

- **How boosts combine** decides whether the 2-month target holds. Several boosts at once (steak, booster, gear,
  quest) multiplied together grow very fast. Recommended: **added together** (steak +50% and booster +30% = +80%),
  and the 2-month target measured with a normal set of boosts on.
- **Infinite steaks:** the coin price and the cooking time are the only limits, so steaks must cost more per % as
  the stack grows (§25's table already does: 0.5% per steak at 500) and coin income must stay bounded. The
  cook-skip item then turns Robux into speed only; it never buys a steak.
- **The rare NPC:** ~~coins or Robux?~~ coins (user, 2026-11-19). "Half the player count" still needs a rule for a
  server of 1-3 players (e.g. at least 1).
- **Paid unboxing:** settled: crates are never bought with Robux (user, 2026-11-19). If that ever changes, Roblox
  requires the odds to be shown before buying.
- Ties in with §35's crates and rare suits (memory: crate types, rarity looks) and §38's gear fitting.
- **Coaches (2026-11-19):** "easier minigames" is the same lever as technique stats and gear technique (the meet
  difficulty already reads them), so a coach's help should add to that lever with a ceiling, so skill still decides
  lifts. Suggested: **one coach at a time** (a specialist for one lift, or the all-round coach for more gains), so
  picking one is a real choice; the coach you hire is the one who walks out with you at meets (§29.10's watching
  coach).

### 40.3 Unboxing: the user's design (user, 2026-11-19; the LAVA SET is BUILT 2026-12-23, in the project and tested in Studio, not published; design study in References/Unboxing Study.md)

(2026-12-27: the Winter Crate's Christmas things have their own scene, the Santa factory: §35.2.)

The user's decisions after reading the first unboxing study. Numbers and details are **[TBD]** until it is designed.

| Topic | Decision |
|---|---|
| **The opening, for every crate** | The same for every crate: **you buy it, your character lifts the crate up, puts it down and unlocks it** (a character animation in the world). **[WOULD CHANGE §35.12]:** today's intro is a crate dropping onto a platform inside the Shop panel, then the reel |
| **A rare item: the cinematic** | Only when the item is rare, a cinematic plays straight out of the opening. The user's example for a **Lava Belt**: **the crate pulls you in**; you're in **a new dimension**, staring at **a huge volcano**; it **erupts**, and **a gigantic, very buff powerlifter blocks the eruption** from hitting you; the eruption dies away and he says something like **"stay safe kid"**; he **grabs molten lava and rocks and smashes them together into a powerlifting belt**; **you get thrown out of the chest with the belt on your waist**; then the unlock screen: **"You unlocked LAVA BELT, LEGENDARY"**. This replaces the blacksmith example in §40.1 |
| **Skip pass (monetization)** | A cheap Robux purchase (**about 80 Robux**, the user's figure) that skips **only the basic animations**: the crate opening and the celebration reroll spin. **It never skips a rare cinematic the first time**: a player's first time always gets the full cinematic. |
| **Rare cinematic length afterwards** | After the first time, **players choose the length** themselves (the study suggested Full / Short / Off) |
| **Epic gets a shorter cinematic (user, 2026-11-19)** | **Legendary gets the big cinematic; Epic gets a small one** "to get players excited". The user's idea, open to anything: **an old great lifter passes away, his soul goes into his belt, and the belt somehow ends up in the mystery crate the player opens**. The study's shot list: References/Unboxing Study.md §6.4 |
| **When a cinematic can be skipped (user, 2026-11-19)** | **Counted per rarity.** A player's **first Epic** plays its cinematic with **no skip**; any later Epic **can be skipped**. The same for Legendary, separately: a player who has had an Epic but never a Legendary **must watch** their first Legendary cinematic; later Legendaries can be skipped. The user expects players to want to pay to skip the extra cinematics. **Skipping a repeat cinematic is part of the ~80 Robux skip pass (user, 2026-11-19: "Part of the pass")**: without the pass a repeat plays (at the length the player chose) |
| **Replay Cutscene (user, 2026-11-19: "yea you can do replay cutscene")** | Owned pieces get a **Replay Cutscene** button (e.g. in the gear menu), as Sol's RNG and Hot's RNG have |

**Claude's notes (2026-11-19):** the skip pass isn't random and doesn't change odds, so Roblox's paid random item rule
doesn't cover it. To settle while designing:
- ~~Does the free tap-to-skip go away?~~ **Settled (user, 2026-11-19: "Pass only"): skipping the basic crate opening
  is pass only.** **[WOULD CHANGE §35.12]:** today a tap skips the crate intro and reel for everyone (ShopMenu's
  "TAP TO SKIP"); that goes when the new opening is built. So the opening must stay short for players without the
  pass (Claude's target: about 3 s for the opening itself).
- ~~Is skipping a repeat cinematic free?~~ Settled: part of the pass (above). The pass therefore skips the crate
  opening, the celebration reroll spin and repeat Epic/Legendary cinematics, never a first one.
- "First time" is counted per rarity (the user's rule). If different gear pieces get different Legendary cinematics
  (Lava Belt, sleeves...), a player would see only the first one in full; Claude recommends also playing each
  *new* cinematic in full once, for the user to decide.
- ~~Which rarities get a cinematic~~: settled above (Legendary big, Epic small).
- **THE LAVA SET, AS BUILT (2026-12-23; the user has not approved the final look yet):**
  - **Four pieces:** belt, knee sleeves, wrist wraps, singlet. Wearing all four gives **+2 technique on every lift [PROVISIONAL]**,
    worked out by the server from what is worn. The new piece is put on at the end of its scene.
  - **The gear IS lava** (user: "i want players to wear lava in the shape as a singlet"): 3D rock plates over molten cracks, no
    piping, stitching or stripes.
  - **The user turned down the first scene** ("super poorly made ... why would a tsunami of lava come out of no where? and its
    just one camera angle", "not smooth at all"), then the first land ("just one volcano and a floor"). Now: eight shots, each
    one long smooth move, every cut with a reason; the lava can be seen coming all the way from the crater; a land with storm
    clouds, lightning, lava falls, an arch, chained islands and giant plates and bars. The giant is **buff, not big-headed**.
  - **The player's lifter acts** (user: "show the user that its a scary place or add more emotion"): lands wincing, looks about
    worried, ducks at lightning, freezes at the eruption, backs away, trips and crawls (a shot of their face), shields it with
    an arm, gets up in awe, grins and punches the air when the piece lands on them. Faces move on heads that can (FaceControls).
  - **The crate:** it jolts three times, bursts, drags the lifter in hands first; afterwards it throws them out and they land on
    their feet beside it. Same scene for every piece. REPLAY SCENE is on the piece in the inventory.
  - **The giant's voice (user, 2026-12-23: "Loud and Proud"):** he shouts "Stay safe, kid." loud and proud; it is in the scene's own sound track.
  - **Music (user, 2026-12-23: "there needs to be a music that fits the theme instead of just noises"):** the scene has its own theme (heavy guitars, drums, choir), one piece from the crate to the card, cut dead with the two silences.
  - **Open:** Epic's small cinematic. (The skip pass is built: SKIP SPIN, §57.)
- **MUSIC IN THE WHOLE GAME (user, 2026-12-23: "same for the game in general like there is no music and it makes the game feel empty"). WANTED, NOT BUILT.** The user has a list of songs. Roblox only allows songs from its own free music store (Creator Store, Audio) or audio the uploader owns the rights to; a famous song not in the store cannot be used. Roblox's music terms also ban charging players to pick a specific store song, so the pasted-music-id gamepass idea (§36.1) cannot be sold that way. To decide: which songs, and where each plays.
- **LEGENDARY SETS (user, 2026-12-23; the user's words; built as above):** "for the lava belt idea, let's have it in
  sets as in same animation for knee sleeves singlets etc but your getting a different item". So one Legendary cinematic
  per SET: the **Lava set** (belt, knee sleeves, singlet, and the other gear kinds) shares one forge scene, and only the
  item being made changes. **A set buff:** "if a lifter has a full lava set they get technique additions or something".
  To settle when it is designed: which pieces make the set, and the size of the buff (a Legendary piece already gives +4
  technique, so it must stay small; it must be read by the server from what is worn).
- **AFTER THAT, ANIME SETS (user, 2026-12-23; idea):** a themed set brings its own celebration, walk-out and so on; owning
  the full set opens a quest from a new NPC that pays the set's singlet or a whole outfit to lift in. The user named a real
  anime as the example ("bleach", "bankai", "ichigo outfit"; "we can use the same technique anime games do to avoid
  copyright"). **DECIDED BY THE USER, 2026-12-23 (after Claude's warning about takedowns):**
  - **The sets are based on real anime characters** (ten franchises, 66 characters: the user's two prompts), recognisable by
    look, ability and personality. The design catalogue is **ANIME_COSMETIC_DESIGN_BIBLE.md** (design only, nothing built).
  - **Every name is our own:** "for the names of these things, make sure not to use names that can be copyrighted obviously".
    No character, technique, group or catchphrase names on any item, title, set, coach or NPC.
  - **A quest NPC per set:** "if there is a Naruto set thing, add a npc that happens to look exactly like Naruto somewhere and
    he can have quest lines and stuff where players can get their accessories from him". An NPC goes in when its set does.
  - **Accessories have stats:** "even those accessories can have their own stats technique boost coin boost whatever". Claude's
    numbers, [PROVISIONAL]: one small boost each, only one worn accessory's boost counts, never strength or CN, never sold for
    Robux (§34.2).
  - **Players customize their barbell and plates:** "remember we gotta make sure players can also customize their barbell and
    weight plates". Claude's design, [PROVISIONAL]: bar, plates and collars are three slots that mix freely. The rules and
    the timing in §35.2 and §35.3 stand (plate designs need not keep the weight colours; built last). NOT BUILT.
  - The risk stays: a look-alike can still be taken down by Roblox even with its own name.
  - **The model is the big anime tower defense games** (user: "like anime vanguard": look exactly like the anime, changed name).
    Studied in `References/Anime Games Study.md`: they do get model takedowns. Claude's rules from it, [PROVISIONAL]: every set can be
    swapped (the save keeps our own item id, players keep item, stats and quest progress); no anime in the game's icon, title or
    adverts; My Hero Academia, Jujutsu Kaisen and Demon Slayer come late (reported claims against Roblox games).
  - **A set's entrance is one unique scene, seat to seat** (user 2026-12-24: "the whole walk out needs to be unique, specially when
    the lift is over", "no unique scream audio for failing", "more vfx camera shake"): own way to the platform, own way under the
    bar, own exit after a good lift and after a miss, own sounds. Built for Ryo Tachi; not yet for the Ferry and Drum sets. At
    Nationals the lifter still walks.
- With no pass, the basic opening should stay short: Blade Ball's 5-10 s unskippable spin is the reason its players buy
  a skip, and it annoys everyone who doesn't.

### 40.5 Getting coached: Coach Squatavious (user, 2026-11-19; STAGE 1 BUILT 2026-11-24: hiring, both trials, the active coach)

| Step | The user's design |
|---|---|
| **The coaches** | Coaches stand around the gym. Example: **Coach Squatavious** (first called Coach Olivera), the squat coach ("he has a really good squat") |
| **Talking to one** | The **same dialogue screen as the coach handing over a rare suit** (§35.12: big portrait, name, line, answers). Two answers: **"Can you coach me?"** and **"I need a stronger squat"** |
| **"Can you coach me?"** | The coach: **"It's gonna cost you..."**. Once the lifter pays, he **brings the lifter to a Mock Meet room** where the trials begin: **"I don't want you to waste your money or your time, show me what you got."** |
| **The trials (user's first idea, asked whether it's too cruel)** | 1: **50 perfect squats in a row**, no misses. 2: **go 3/3 on squat in a meet, and win** |
| **Retries (user, 2026-11-19)** | **Failing trial 1 resets everything: pay again.** **Trial 2 can be retried over and over** for free |
| **THE APPROVED TRIALS** (user 2026-11-19: "Yes, lock them in"; replaces the first idea above) | **Trial 1, in the Mock Meet room:** **10 good squats in a row at 100% of Competition Number**; one miss fails it, and a fail means paying again. **Trial 2, in a real meet:** **3/3 squats, the third at 105% of Competition Number or more**, AND **a top-3 squat in that meet when other real players are in it, or the best squat of the meet when only computer lifters are** (ties broken the way the meet breaks them). Free retries; the coach walks out and watches every try. The notes below are how these were reached |

**Claude's answer (2026-11-19), to settle with the user:**
- Trial 1 as written is too cruel: a squat takes about 10-15 s, so 50 in a row is 10-12 minutes where one slip restarts
  everything (worse on a phone), and the squat minigame has no "perfect" grade, only good lift or no lift.
  Suggested: **10 good squats in a row at 100% of your Competition Number** (a few minutes, still tense).
- Trial 2's "and win" depends on who else is in the meet: one strong player in the server makes it impossible.
  Suggested: **3/3 squats in a meet, the third at 105% of your Competition Number or more**, the coach watching.
  Entirely in the lifter's hands, and the same idea as the rare suit test (100/105/110%, §35.12).
- ~~Paying first and then failing feels bad. Suggested: pay once; a failed trial can be retried after 24 hours for
  free.~~ The user's retry rules (above) replace this. With them, Claude's suggestion (2026-11-19): trial 1 costs money
  to fail, so it must be short and fair: **10 good squats in a row at 100% of Competition Number** (a weight the
  lifter trains with; about 2-3 minutes, one miss and it's over). Trial 2 is free to retry, so it can be the hard
  one, but still never blocked by other players: **3/3 squats in a meet with the third at 105% of Competition
  Number or more**. The coach walks out and watches every try.
- The user (2026-11-19): "what about place top 3? because i feel like coaches should be really good thing". Claude:
  yes, with free retries a placing works, but make it **top 3 in the SQUAT** (the meet's best squats, computer lifters
  counted), not the overall total: a squat coach shouldn't fail you for your bench or deadlift. Suggested trial 2:
  **3/3 squats, the third at 105% of Competition Number or more, and a top-3 squat in that meet.**
- The user (2026-11-19): "top 3 if facing against real players, but you have to win against computers". Claude
  agrees: computer lifters are tuned to about your level, so beating them all is hard but always possible, while real
  players can be much stronger. So the placing part becomes: **a meet with other real players: a top-3 squat; a meet
  with only computer lifters: the best squat of the meet** (ties broken the way the meet already breaks them).
- **The coaches are made-up characters (user, 2026-11-23):** "I won't have real lifters be the coaches we can just make
  them up" (after a short-lived rename to Coach Olivares and a thought of using real, famous lifters). Made-up names,
  looks and voices, not based on any real person. Name, model and voice are kept as data, not built into the
  coaching code.
- **THE THREE COACHES (user, 2026-11-23):**

  | Coach | Lift | Body (the user's words) |
  |---|---|---|
  | **Coach Squatavious** | Squat | "a really muscular short" man: very short and very stocky, heavily muscled |
  | **Coach Benchamin** | Bench | "a muscular guy with less muscular legs": a big upper body on thinner legs |
  | **Coach Sumo** | Deadlift | "a skinnier/leaner guy with a really short torso long legs and long arms" |

  **Their bodies are BUILT (2026-11-24, approved: the toned bodies "They look right", the clothes "Cloths look
  right"; CHARACTER_ART_DIRECTION.md §12):** each on his own skeleton (Squatavious ~4.4 studs tall, Benchamin 5.9,
  Sumo 5.8; lifters 5.9), the game's basic clothes (tee in his colour, black joggers, dark sneakers). Uploaded and
  live (place version 1082) on the **three gym coaches** (QuestConfig.Coaches[lift].body, ClothesConfig.Bodies Coach*)
  and so in their dialogue portraits. NOT yet on the Mock Meet coach.
- **Your coach at your meets, in his own body (BUILT 2026-11-24, user: "Yes work on that"):** on the lifter's own
  screen only, the platform's coach is hidden and a copy of the chosen coach stands in his place, copying every move
  (walk out, chalking, slaps, talk) joint by joint at his own hip height (MeetCoachLook; the dressed figures:
  CoachingConfig.FiguresFolder, built by CoachingService). Everyone else still sees the gym's coach. During the back
  chalking and slaps the copy keeps his hands where the gym coach's land (as far forward and as wide), so long or short
  arms never go into the lifter's back (Sumo) or hit the air. The gym owner stood in as the plain coach until
  2026-12-01; now he stands in the same way with his own figure (the coaches' approved look, below).
  - **Coach Squatavious's JUMP SLAP (user, same day: "With squatavious Maby just have it where he jumps up in a funny
    way and slaps your back hard"):** too short to reach the shoulders, he crouches, springs up and hangs in the air
    through both slaps, knees tucked like a cannonball, open hands landing on the lifter's shoulders, then lands with a
    squash; the slaps are louder (BackSlapHard) with twice the chalk. Every squat chalk-up and the State send-off.
    His back RUB lands on the middle of the lifter's back (he's that short), only the slaps get the jump.
- **What the coaches do, and where they show (user, 2026-11-23):** "For now they will just stand talk and watch, like our
  current "coach" place holder will be replaced with the coach of the lifters choosing. It's going to be client based
  so the background is not filled with the same coaches."
  - **For now:** stand, talk and watch only; no lifts on screen (so no lift animations on their odd proportions).
  - **At meets:** today every platform has one generic coach figure (MeetFigures "Coach", built by the server for
    everyone) who follows the lifter out, talks, chalks their back and slaps it. That coach becomes **the coach the
    lifter chose, and ONLY THAT LIFTER SEES HIM** (user, same day: "Client based as in only the user can see their own
    coach talking to them"): he exists on the lifter's own screen only, so other players never see your coach, and
    you never see theirs; the meet isn't filled with copies of the same three characters.
  - The coach's existing moves (walk out behind the lifter, talk, chalk the back, back slaps) must be checked on each
    of the three bodies, above all Coach Squatavious's short arms reaching the lifter's back.
  - **Who can be chosen (user, same day): "I don't want players getting the coaches for free, so Maby we set all new
    players with a basic coach like the gym owner."** Every new player starts with a **basic coach, the gym owner**
    (a new made-up character; the Starter Gym already has a GYM MANAGER office he could belong to). A lifter can
    choose only the gym owner or a coach they have **paid for and been coached by** (§40.5's trials).
  - **WHAT A COACH GIVES (user, 2026-11-23, after Claude's proposal):**
    - **No attempt calling:** "players should decide on their own what they want". A coach may only RECOMMEND
      ("this gets you first or second"); the lifter always picks.
    - **No lift cues** ("kinda useless").
    - **COACH BOND is the main path** ("the best path"): meets with your coach raise a bond level that unlocks that
      coach's cosmetic things. **Maxing a coach's bond unlocks their PHYSICAL LOOK** for the player, just for fun (for
      example Coach Squatavious's very short, stocky look). **Usable everywhere, lifts too** (user's pick): the look
      needs every lift animation corrected for the three coach shapes (hands on the bar), like the body-type work, so
      it is its own big phase after the coach bodies exist.
    - **Better quests** from your hired coach (approved).
    - **No new lifting styles for now:** squat and bench have no real second style, only deadlift does (sumo), so it
      would be unfair between the lifts.
    - **CHANGED 2026-11-28: COACH BONDS IN DEPTH (user, after Claude's proposal):** "we need more to it ... Maby a
      specefic stat gain boost matching with the coach's, Maby a special singlet specifcally for the coaches, i think
      the sumo stance for sumo is a good idea actually. Maby a title ... players can unlock multiple coaches, and can gain
      all of the stuff from those coaches, like the specefic stat buffs, BUT they can only choose one coach at a meet".
      Agreed shape:
      - **Several coaches, everything kept:** a player can hire every coach and keeps what each bond unlocks; only ONE
        coach is active at a meet, and only the active coach gives the meet perk below.
      - **Each lift coach has about 10 bond levels**, raised by meets with that coach active, unlocking in turn:
        - **a gains boost for that coach's lift** (Squatavious squat, Benchamin bench, Sumo deadlift), growing to
          **+10% at max bond** (user: "yea lets just do the +10%"), kept for good once earned; the three stack because
          each is a different lift;
        - **a title** (for example "Squatavious's Student");
        - **the coach's signature singlet** (CENTRAL on it);
        - **Coach Sumo: the SUMO deadlift stance** (below);
        - **at max bond: the coach's physical look** (decided 2026-11-23).
      - **The meet perk, active coach only (Claude's suggestion, approved): a TECHNIQUE BOOST** = a small help in that
        coach's lift minigame (for example a slightly wider timing window), at meets only, growing with bond level and
        kept small because meets are against real players.
      - **The Gym Owner (everyone's free starting coach)** has the same bond path and gives the same kinds of things,
        but **a COIN boost instead of a stat boost** (user: "instead of stats, just a money boost").
      - **SUMO DEADLIFT (reverses "No new lifting styles for now"):** a deadlift stance anyone who unlocks it can use,
        with a trade-off so it is a real choice: **the typing game is EASIER, the lockout game is HARDER** (user). It
        needs a new sumo deadlift animation for every body build, plus its setup and entrance, made from the studied
        meet videos (References/Meet Study, the new Sheffield study).
      - **DEFAULTS APPROVED 2026-11-28 (user: "Yes begin the plans with those defaults"):** sumo unlocks at Coach Sumo
        bond level 3 of 10; with sumo the typing game is about 20% easier and the lockout game about 20% harder; sumo is
        chosen in Coach Sumo's talk screen; the technique boost reaches a timing window about 15% wider at max bond.
      - **LEVELLING (user: "I know I want it to take Atleast a week"; Claude's numbers):** bond POINTS from every real
        meet finished with that coach active: Local 20, Regional 30, State 50, Nationals 80, +10 for 9/9, +10 for the
        top 3. **At most 140 points per coach per day** (UTC). **10 levels of 100 points**: level 10 takes at least
        8 days even capping every day (about 2-3 weeks for a few meets a day). The old bond count (meets) carries over
        at 20 points a meet.
      - **CHANGED 2026-11-28 (user: "I don't like the fact that your way of extending the coach bond to a week is having a
        limit, just make it where it takes a lot of meets or playtime that a average player would get maxed out on the
        coach bond in atleast a week, a idea I have is that depending on the coach you have to get 3/3 on the specific
        lift the coach coaches, to get 1 level bond, and have stuff like quest that gives bond points, just increase the
        bond levels to like 100"):** NO daily limit. **100 levels.** A real meet where you go **3/3 on your active
        coach's lift = one level** (the gym owner, who coaches no one lift: 3/3 on any lift). **That coach's daily quest
        done = half a level.** So about 100 clean meets for that coach. Everything scales to 100: +0.1% gains a level
        (+10% at 100), +0.15% technique a level (+15%), the gym owner +0.1% coins a level (+10%); titles at 20, 70 and
        100; sumo at level 30 (the approved 3 of 10); the singlet at 50; the look at 100. The old meet count carries over
        at half a level a meet. (Replaces the points-per-meet-level and 140-a-day cap below.)
      - **What each level gives (lift coaches):** every level +1% gains on the coach's lift (+10% at 10) and +1.5%
        on that lift's minigame timing window at meets while active (+15% at 10); level 2 a title "<COACH>'S STUDENT";
        level 3 (Coach Sumo) the SUMO stance; level 5 the coach's signature singlet (a Blender model, after approval);
        level 7 a title "<COACH>'S PROTEGE"; level 10 the coach's look (its own later phase) and a title
        "<COACH>'S RIGHT HAND". **The Gym Owner:** every level +1% coins from meets (+10% at 10), the same titles in
        his name, his singlet at 5.
      - **BUILT 2026-11-28 (save version 39):** bond points, the daily cap, levels, the titles (a COACHES group on the
        titles screen), the gains boost (training and meet raises on the coach's lift), the gym owner's meet coins, the
        technique boost and the sumo trade-off. HOW the technique boost and sumo work in the minigames: they scale that
        phase's difficulty (the active coach's lift x(1 - 0.015 a level) at meets; sumo's typing pull x0.8, its lockout
        x1.2), which widens or narrows the timing window and slows or speeds the needle together, rather than the window
        alone. Asked through the coach: "Can you coach me?" -> "How's our bond?" / "Deadlift stance" (Coach Sumo).
        NOT YET: the singlets and the coaches' looks (Blender), the gym owner's bond screen (he has no figure in the gym
        yet), the sumo animations in the game (being made).
    - **Price: 28,000 coins per coach** (first 10,000; changed the same day to 12 hours of Local meets, §41.4).
  - OPEN: where the choice is made, and whether the Mock Meet room's coach and the meet scenes (rituals,
    Nationals opening, the rare suit cutscene) use the chosen coach too.
  - **STAGE 1 BUILT (2026-11-24; user: "Yea let's start with the coaching system"):**
    - Save version 38 `coaching` (each coach's stage: not paid / paid / trial 1 passed / hired, a bond count; the active
      coach, "Owner" = the gym owner by default). CoachingConfig has the numbers; CoachingService the rules.
    - **"Can you coach me?"** in the coach dialogue: the price ("It's gonna cost you... 28,000 coins"), PAY (the server
      takes the coins), then "Show me what you got" and LET'S GO into the Mock Meet room for **trial 1** (10 good lifts
      of that coach's lift in a row at 100% of the Competition Number, fixed weight; one miss, or leaving, fails it and
      means paying again). **Trial 2** is judged when a real meet saves (3/3, the third at 105%+ of CN, top 3 with other
      real players or the best of the meet with only computer lifters; ties to the lighter lifter, then the earlier
      entry; the meet must end with a total); its result is a line on the result screen. Passing hires the coach and
      makes them active; a hired coach's **"Be my coach"** switches back to them.
    - **APPROVED by the user 2026-11-24 ("Commit save and publish" after Claude listed them):** the bench and deadlift
      coaches use the same trials on their own lift; the choice of active coach is made by talking to the coach; a newly
      hired coach becomes active at once.
    - The bond counts real meets finished with that coach active (nothing unlocks yet). Admin panel: COACHES NEXT STEP
      per coach and RESET.
    - **YOUR COACH AT YOUR MEETS (BUILT 2026-11-24, user: "Let's do show your chosen coach at meets"):** on your own
      screen only, your platform's meet coach becomes your active coach: the name tag says SQUATAVIOUS / BENCHAMIN /
      SUMO and the shirt takes that coach's colour (yellow / red / blue); with the gym owner as your coach the tag says
      GYM OWNER and the look is the gym's navy. Everyone else sees the normal meet coach. Same moves as before (walk
      out, chalk, back slaps). Until the coach bodies exist, a chosen coach is the meet coach in their colours.
    - **THE COACHES' VOICES (user 2026-11-24: "Give every coach a voice ... Make sure it's within context, like if he's
      saying 'shrug it off' make sure he's saying in a calm Supportive voice"; the voices approved the same day, "They
      sound different enough", after a first set was rejected as "too similar"):** every coach has one fixed ElevenLabs
      voice for all his lines (art/sounds/coach_voices.json): Squatavious high, raspy and hyper; Benchamin very deep and
      Southern; Sumo a calm UK mentor; the Gym Owner a grumbling old guy. Uploaded 2026-11-24 ("Upload them all").
      **Delivery remade 2026-11-25** (user: the first set was "in the most calmest voice. It has to be motivating it
      has to hype the player up"; answers per kind of line): before the lift an intense low growl (**changed 2026-12-23 to loud and hyped**: "like hes whispering, and not talking i dont like lines like that"; no line whispers or growls any more); the back slap a full
      scream; a good lift excited and proud; a missed lift fired up for the next one; attempt advice a calm strategist;
      end of meet proud / fired up; gym talk big personality; trials challenging / hyped / firm. Within a coach a
      scream stays louder than a growl (one loudness per coach, not per line). Re-uploaded on the user's "Yes" the same
      day. Before any new voice batch, ask the user the delivery per kind of line. Heard on your own screen
      only: your coach's speech-bubble lines at meets (ready, good lift, miss, send-off, attempt advice, end of meet), the
      Mock Meet room's lines (the coach on trial in his own voice), and the gym talk screen. Lines that change (weights,
      names, "So far: 1 of 2") stay text only.
    - **Your coach in your Mock Meet room (user 2026-11-25: "The mock meet coach own body"; BUILT):** the coach
      watching in your room is your chosen coach in his own body and clothes (Squatavious, Benchamin, Sumo; the gym
      owner in the gym coach's look, tagged GYM OWNER), and in a coach's trial the coach on trial. His name on the
      tag, his voice for his lines.
    - **Big-moment lines, the end-of-meet scene and the coach-unlock scene (user 2026-11-25, answers picked from
      Claude's options; APPROVED, NOT BUILT):**
      - *Walk-out on a THIRD attempt that decides places* (make it and you take the lead, reach the podium or move
        up; or the last attempt of the meet): your coach SCREAMS hype as you walk to the bar ("This is for first
        place!"). Third attempts only (the user's "really important third attempt"), so first squats, where everyone
        can take the lead, don't wear the line out. "Lead" is said "leed". BUILT 2026-11-25 (MeetCoachCalls).
      - *Big yells after a big made lift* ("AYYYYY!", "LET'S GOOOO!"): only on third attempts and lifts that change
        your place; the normal good-lift lines stay for the rest. BUILT 2026-11-25 (MeetCoachCalls); not at the Mock
        Meet (practice, no rivals).
      - *End-of-meet scene at EVERY meet, kept short with a Skip button* (Local meets run every 90 s): your coach walks
        up, pats your back and talks about how it went (won, 9/9, podium, 4th or lower, bombed out), proud on a good
        day and encouraging on a bad one. Top 3 then step onto the podium where a referee puts the medal on, hands
        1st the trophy and shakes hands. The coach lines work for any meet (no meet names: one line fits all).
        - **Redone 2026-11-26 (user, after testing on the phone: "The cutscene is too slow"):** the scene OPENS on the
          pat, the coach already beside you (no waiting for him to walk up). Off the podium it stays where you are
          (the warm-up room). On the podium you walk off together while he says his line, his arm round your back,
          patting it now and then, his free hand talking ("making it look like the coach is talking through
          motions"); along the floor in front of the platforms to the podium. When you get there he lets go and
          walks away (he must not hang around in the background of the ceremony). He walks BESIDE you with a gap,
          never pressed against or behind you ("the coach is too close"). **At State meets too (user 2026-11-27: "State: add the walk"):** the State arena has no
          platforms to start from, so the top 3 start on open floor where they stand after the last lift, take a few steps
          together, then the same cut into the line by the podium. Nationals still has its own ceremony (not changed).
        - **CHANGED 2026-11-28 (user, after a two-player State test where both winners shared one coach who jumped
          between them):** "every person should have their OWN coach ... coaches are client base and should be only
          visible to the lifters screen", and "Change the cutscene to where it starts at the second screen shot, and
          have the coach actually walk the lifter out, and NOT cut and teleport where they are walking parallel to the
          podium". Every player in the scene gets a coach of their own that only they see (their chosen coach), and he
          says his line in his voice. On the podium the scene OPENS with the two of them already walking, his arm round
          your back, and he walks you the whole way to your place in the line, round barricades, banners and anything
          else in the way, with no cut. The computer lifters in the top 3 walk into the line from where they are.
          Coaches never walk through banners or other furniture in any meet walk (user: "make sure coaches dont just
          phase through the banners").
        - **The line (2026-11-26, user):** "The 1st, second, 3rd winner should be in line, in front the ref, facing
          the ref, then the lifters one by one get their medal and handshake": the top 3 wait in a line beside the
          podium facing the referee, nobody appears from nowhere. Claude's choices: 3rd at the front (called first,
          as real meets do), then 2nd, then 1st; the line stands on the bronze block's side, on the floor in front of
          the platforms.
        - **Order: on the floor, then step up.** The podium blocks are 1.4-3 studs tall, so a referee on the floor
          can't reach a lifter's neck up there: the top 3 are called one by one, the referee puts the medal on or
          hands the trophy and shakes hands in front of the podium, then the lifter steps up onto their spot.
        - **What is handed over:** Local and Regional: a medal over the neck for each of the top 3. State and
          Nationals: 1st is handed a TROPHY, 2nd and 3rd get a medal over the neck. A handshake for everyone, every
          time ("Handshake for everyone and everything").
        - **CHANGED 2026-11-27 (user, after a two-player State test: "the ref gives the trophy upside down, and the lifter
          does a little celebration dance with the trophy in its hand. Lets change it if you are getting a trophy, lets
          just have it where its a big floating trophy over the head, and have it have shiny vfx. for normal meets, you
          can have it where it has a floating #1 #2 #3"; asked whether medals go too: "Keep the medals"):** the trophy is
          no longer handed over or held. 1st at State and Nationals shakes hands and, up on the block, a big gold trophy
          floats over their head, slowly turning, with sparkles and a glow. Everyone else in the top 3 still gets the
          medal over the neck and the handshake, and their place floats over their head on the block: #1, #2 or #3 in
          gold, silver or bronze. Nationals' class podiums (no referee yet) float the same: the trophy over 1st, #2 and #3.
        - **CHANGED 2026-11-28 (user: "for national meets give 1st place winners a medal animation like the second
          and third. They just get a trophy as a bonus. Also have it where the trophy, appears to float and go towards
          the lifters inventory button. Indicating the trophy is in their inventory. Make sure it lines up with mobile
          as well"):** 1st gets the medal over the neck and the handshake like 2nd and 3rd. Up on the block the trophy
          floats over their head for a moment, then on their screen it flies into their INVENTORY button (it pulses as
          it lands; during the ceremony, when the HUD is hidden, a copy of the button shows in the same place), and on
          everyone else's screen it rises and fades; then #1 floats over them like #2 and #3. Claude applied it to State
          winners too (they also win a trophy, and the user's screenshot was a State podium); CONFIRMED by the user the same
          day: "yes 1st place state should have a medal keeping count of how many times they won state".
        - **What is KEPT (changes §42):** only the WINNER keeps one in the inventory: the Local or Regional winner a
          medal, the State or Nationals winner a trophy, and it counts up "LOCAL / REGIONAL / STATE / NATIONAL MEETS
          WON". 2nd and 3rd are medalled in the ceremony but keep nothing. Medals and trophies players already own
          stay (nothing is taken away).
        - **CHANGED 2026-11-28 (user: "1st place state should have a medal keeping count of how many times they won
          state"):** the State winner now keeps the gold medal too, counting "STATE MEETS WON", as well as the trophy
          (the bonus). Claude did the same for the Nationals winner (the user called the trophy "a bonus" there too).
        - **Skip:** ends your scene and frees you: your camera comes back and, if you're not on the podium, you can
          leave at once; podium lifters skip only the camera and stay until the ceremony ends.
        - The worn medal is a new Blender model: the medal disc with CENTRAL plus a ribbon loop round the back of the
          neck, hanging on the chest, rigid on the upper torso, fitted to each body build (the old Medal prop is a
          wall-hanging medal on a flat V ribbon and can't go round a neck).
      - *Coach-unlock scene*: when you pass a coach's trial, no podium; you step off the platform, the coach you just
        unlocked walks up ("You did what I told you, kid ... I'll be there when you need coaching") and you shake
        hands, the hand-clasp kind (user's photo).
    - **THE COACHES' APPROVED LOOK (user 2026-12-01: "They look good", then "Yes, put them in"):** the four coaches
      (the Gym Owner modelled on the user's own coach, with permission) on their approved bodies, wearing their own
      rebuilt garments in fixed colours, a standard Roblox head at each coach's size with the user's own face
      drawings, and the catalog hair / hats / beards the user picked (CoachLookConfig; CHARACTER_ART_DIRECTION.md
      §13.2). The gym owner now has his own figure: at the Mock Meet and, on your screen, at your meets when he is
      your coach.
    - NOT YET: the gym owner as a figure IN THE GYM (no gym spot yet); the coach in the
      meet cutscenes and the rare-suit drop scene (deferred to near release or the first update); better quests;
      bond unlocks.

### 40.6 Daily quests (user, 2026-11-19, picked from Claude's options; BUILT 2026-11-19)

| Question | Decision |
|---|---|
| **Who gives them** | **Three coaches, one quest each:** the Squat Coach (**Coach Squatavious**, §40.5), the Bench Coach (**Coach Benchamin**) and the Deadlift Coach (**Coach Sumo**) each give one quest a day for their own lift, through the coach dialogue ("I need a stronger squat") |
| **What a quest asks** | **Good lifts at a meet** (the user's only pick), e.g. "Make 2 good squats in a meet" |
| **The reward** | **Strength directly** (§40.1): **one full training day for that lift**, the same amount a full day at the rack gives it (the training formula, so it shrinks near the world-record level like everything else). All three quests = a full training day: roughly double a casual player's daily progress |
| **Missed days** | **Each day is fresh:** unfinished quests disappear at the daily reset (the same UTC day as the training cap) |

**Claude's defaults to confirm while building (2026-11-19):**
- Good lifts **add up over the day's meets** (a bad meet doesn't waste the quest); 2 good lifts of the coach's lift a day.
  One meet can finish all three quests, which suits "stronger without playing a lot".
- **Meets against others only** (Local, Regional, State, Nationals; computer lifters count since §37.1); the Mock
  Meet doesn't count. A bomb-out saves nothing, as today, so its good lifts don't count either.
- The reward lands the moment the meet saves, on the gain display (source "Quest").

**Paid reset (user, 2026-11-19):** ~~an instant reset that doubles in price each time (800, 1,600, 3,200 Robux...)~~
**one paid reset a day** (after Claude flagged that unlimited resets buy strength directly). **Price: 250 Robux (user, 2026-12-30:
"add a 'reset daily quest' for 250 Robux Players can only reset it once a day"). BUILT 2026-12-30:** RESET DAILY QUESTS under QUESTS >
TODAY. The coaches' finished quests and the gym jobs done today start over; a quest still going keeps its progress; each gym person then
has another job than before. It can only be bought once something is done today. A reset paid for and not usable at once waits, never lost.

**How it's built (2026-11-19):** save version 29 adds `dailyQuests` (day key, good lifts and done per lift);
`ProfileOperations.addQuestGoodLifts` adds a meet's good lifts in the meet's own save write (only with a total) and
pays a finished quest through the training formula; `QuestService` puts the three coaches (MeetFigures coaches in the
lift's colour: squat yellow, bench red, deadlift blue) on tagged spots in the upstairs Coach room, with a Talk prompt;
the client `CoachDialogue` uses the rare-suit dialogue's look: "Can you coach me?" (says coaching isn't open yet),
"I need a stronger squat" (today's quest and progress) and "Bye." Progress lines appear at the top of the screen after
a meet; a finished quest's strength pops on the gain display. The bench and deadlift coaches' names are placeholders.

**The coaches are spread over the upstairs rooms (user 2026-12-23):** "our coaches, are going to actually be split in
those rooms, all coaches shoudnt be just standing in one room, they are going to be like in a random room doing something
some type of animation, and when we add more npcs they will be in more rooms." Each server puts the three lift coaches in
random rooms out of Classroom, Media Room, Lounge, Trophy Room and Warm-up, each doing what that room is for: teaching,
posing for the camera, on the sofa, showing the trophies, squatting. Claude's details, the user can change them: the Gym
Owner stays in the coaches' office, and a TODAY'S COACHES board outside it says who is where. **LATER:** more characters
in more rooms; **the emote guy** is one of them, dancing or similar, and gets a new character design first ("when its
time").

**Quest tracker and phone dialogue (user 2026-11-19: "whenever we have a quest, Lets have the quest thing ui like
this, on the right side", from their reference picture; and "make the mobile ui smaller, so the whole coach character
can fit"):**
- **Having a quest = asking the coach for it.** "I need a stronger squat" takes that coach's quest for today (save
  version 30: `dailyQuests.taken`, cleared at the daily reset). Progress still counts whether or not it was taken (as
  approved above); a quest a meet moved shows on the tracker too.
- **The tracker** (right side, like the reference): a round "!" and **CURRENT QUESTS [n]**, each quest in white
  ("Make 2 good squats in a meet! (1/2)") with the **time left until the daily reset** in yellow under it and a thin
  line between quests. A finished quest says "Coach Squatavious's quest done!" (timer "--:--") for 20 seconds, then
  leaves. No quests = nothing on screen. Phones: top right corner, 30% bigger text. Computers: right side, below the
  SESSION GAINS panel's space (the player list is top right there).
- **Phone dialogue:** the yellow panel background stays full size, as in the suit scene (user 2026-11-19, after a
  shrunken version looked "like a box": "return the background. but make sure the coach is fully in frame"). Only the
  camera changes: it shows the coach head to feet inside the part of the panel that is on screen, below the top edge
  and just above the name bar, with the answer bubbles beside the coach. On a phone with a notch the panel art also
  fills the strip beside the camera cutout, right to the screen's edge. Computers keep the close-up portrait, unless
  the window is so short the head would go off the top; then they frame the whole coach the same way.

### 40.7 Steaks and the Kitchen (user, 2026-11-19; BUILT 2026-11-20 with sounds; the lifter's dumping animation is still to come)

| Question | Decision |
|---|---|
| **What a steak meal boosts** | **Training gains for 24 hours** (user: "24 hours"): the strength training buys (it still uses the same daily training limit, so steaks give **more** strength from the same training) **and technique** (the minigame stats), which has **no daily limit**, so players always have something to AFK (user: "i wanted stats that help technique to not be limited so people have something to afk") |
| **How much** | §25's table, **infinite stacking** in one cook: 1 steak +1%, 2 +2%, 5 +5%, 10 +10%, 25 +24%, 50 +45%, 100 +80%, 250 +150%, 500 +250%; past 500 the curve keeps rising more slowly (1,000 steaks about +408%) |
| **Price and cooking time** | **25 coins and 10 seconds per steak** (user's pick): 100 steaks = 2,500 coins and about 17 minutes; 500 steaks = 12,500 coins and about 83 minutes; big stacks take hours (user: "i want high boosting steaks to take hours"). Coins only, never Robux |
| **Cooking** | **Cooks while you're away**, even offline (user leaned this way; Claude agreed: making players stand at the oven for hours would push them to leave or pay). Put steaks in, go train or compete, come back and eat when it's ready. **One cook at a time** |
| **Where** | **The Kitchen: its own building outside the gym** (the first outdoor building), with the cooker; built in Blender (pitched roof), the steak getting bigger with more steaks |
| **Robux** | **COOK SKIP, 250 Robux** (user 2027-01-01: "add a skip cook option for players who want to buy and skip the cooking cooldown, make it 250 Robux"; product 3758260460). Sold by the chef, where the wait is ("Skip the wait"), not in the STORE. It finishes ONE pan at once; with two pans on, the player picks which. Same skip as the battle pass gives: who still has one uses that first. Not sold for an empty pan or one with under 60 s left. Never lost: if the food finishes by itself during the payment, the skip is kept. Time only, no stats |
| **Meet meals (user, 2026-11-23, picked from Claude's options)** | The **meet** gain boost: eating one raises the strength (Competition Number) **every meet you finish** gives, for **24 hours** (as steaks). **Double a steak's price and cooking time: 50 coins and 20 seconds per meal**, the **same % table** (§25: 10 meals +10%, 100 meals +80% ...). **One cook at a time**: the cooker holds steaks OR meals. The meal is **a chicken, rice and broccoli plate** (a Blender model, sized by the number of meals, shown to the user before any upload). The boost multiplies a meet's raise without using more of the meet allowance (as steaks give more strength from the same training). **BUILT 2026-11-23** (code; the plate model still to come): the chef's "Meet meals" answer opens the same picker ("HOW MANY MEET MEALS?"); no grinder scene for a meal (that scene makes a steak): the chef answers in a caption; eat it at your pan ("MEAL EATEN!"); a navy MEET MEAL BOOST chip shows the time left. Save version 34. **The plate model uploaded 2026-11-23** (user: "Yes, upload both", after the grill lines were laid onto the breast): a pale blue-grey plate with a navy rim and CENTRAL, grilled chicken, rice, broccoli, on your pan and in the picker. The meat bay's YOUR MEAT words and their bar are gone (same day). **The meal's cutscene (user 2026-11-23: "the chef walks up, drops a chicken inside the meat bay, and pours in a bag of broccoli and a bag of rice then the thing sucks it up, and drops it on the pan. Maby you can add a little staircase"; then "instead of the raw chicken ... a live chicken")**: built and tested 2026-11-23: steps against the meat bay's side; the chef carries a live hen up them and drops it in over the glass, then pours a CENTRAL broccoli bag and a CENTRAL rice bag (no real brands), letting each empty bag fall in; the funnel sucks it all up the tube and the plate builds up on your pan. **REPLACED THE SAME DAY by the dispenser (user: "Instead of the chef dropping the chicken in and pouring the stuff, lets add a dispenser on top of the bay. Where the chef can just press the button and out comes the chickens, brocolli, and rice ... more chickens, broccoli, and rice ... lets not have the plate also drop with the food ... just have the food piling up scaling with how much food is being cooked, then when its done then the plate scaling of the size of the food is in place. Plate should not be cooked with the food")**: a big three-hopper dispenser (CHICKEN / BROCCOLI / RICE, CENTRAL) stands on top of the meat bay; the chef presses his button as for steaks and out drop live hens, broccoli florets and a rice heap, **more of each for a bigger cook**; the funnel sucks it all up and the food **piles up on your pan with no plate**, the pile sized by the number of meals; **when the cook is done the plate replaces the pile**, sized the same way. The steps, the carried hen and the bags are no longer used. Built, uploaded and tested 2026-11-23 (about 19 s) |

**The Kitchen and the chef (user, 2026-11-19, after part 1):**
- **A huge Kitchen** where the chef sells **steaks and meet meals** (and maybe more items later: buying several for more
  interaction). The lifter **walks up to the NPC chef**; the chef's screen has a **slider or typing box** for how many
  steaks (replaces part 1's cooker menu).
- **The chef scene** after you confirm: the lifter **dumps the steaks (a huge bag, or a cow to be funny) into the meat
  grinder (meat blender)**; it shows the grinder **blending**; the chef **picks up the mountain of meat that comes out,
  the same size as the finished steak**, says **"Alright, I'll handle this for you"**, and throws it onto **your giant
  pan**, where it cooks as **one big steak** (user 2026-11-19).
- **One big steak, not a pile** (user 2026-11-19: a pile is "too much single things" and costs performance with 40
  players): whatever number of steaks you buy becomes **one steak in your pan whose size scales with that number**.
  One shared steak model for every pan, sized by code. **Huge** (user 2026-11-19: "hugee like a person size, maby
  multiple person size"): about a person long for a small cook, several people long for a big one; the pans are giant
  to match.
- **Where the pans go (Claude, 2026-11-19, change if wanted):** 40 giant pans with person-sized steaks need a hall far
  bigger than the front square, so the Kitchen works like the meet venues: **an entrance building in the front square,
  and the huge pan hall off the map** (high up, like the Local meet venue and the Nationals hall); walking in takes you
  there. Both are placed from one point each, so the map design (last) can move them. **Skipping it is part of the ~80 Robux
  pass** that skips basic animations (§40.3); without the pass it always plays, kept short (about 6 seconds).
- **Every player gets their own pan zone** (user: like games where each player has their own zone, but it's a huge
  pan): **one per player in the server** (up to 40), handed out on joining. The steaks sit on **the giant pan**
  (sizzling, steam), the pile sized by the cook, with **a giant clock above the pan** showing when it's done. Everyone
  sees everyone's giant steaks.
- **Talk to the chef again** to **start cooking meet meals**, or to **skip the cooking with Robux**.
- **Where:** the **front square between the Nationals building and the State arena** for now; **the overall map and its
  design come last** (user), so the Kitchen is placed from one point and can be moved.
- **Claude's defaults:** a bag for small cooks and a cow for big ones (several cows for huge ones); the pan, the clock
  and the big steak are one shared model each (40 pans stay cheap to draw).
- **REMINDER (user):** the Kitchen's screens must not be the same plain box as the other panels; redo them from the UI kit
  when the chef is built.

**As built (2026-11-20, Claude; change any):**
- **The way in:** the CENTRAL KITCHEN house in the front square (pitched roof, gables, awnings, chimney) has an
  **Enter** prompt at its door; the pan hall's **EXIT** door has a **Leave** prompt back out. The Teleport menu has a
  **KITCHEN** stop.
- **The chef** stands at the front of the hall beside the meat grinder: white top, a CENTRAL chef's hat and a navy
  CENTRAL apron. Talking to him opens the same dialogue as the coaches (panel, portrait, answer bubbles): Steaks /
  Meet meals (built 2026-11-23) / Bye; while cooking he says how long is left and offers "Skip the wait" (the Robux skip,
  not sold yet); when it's done he sends you to your pan.
- **The steak picker** (from the UI kit, not a plain box): turning rays and a glow in steak red, the big steak in 3D
  growing with the count ("ABOUT 3.9 LIFTERS LONG"), a big outlined count, a chunky slider (1 to 2,000; type a number
  for more), quick picks 10 / 50 / 100 / 500, price / cooking time / boost badges, and a glossy COOK IT! button.
- **The chef scene** (about 18 s, only on the cooking player's screen). [CHANGED BY THE USER, 2026-11-21: the first
  version (about 7 s) was "too fast and weird, like the meat just walks away": six hard camera cuts, the meat jumped
  off the floor onto him, and he held it in the "Long V" victory pose, fists in a wide V, so it floated.] Now: the bag
  (a cow from 100 steaks, more cows from 1,000) drops into the grinder; it churns and squirts meat into a growing mound
  while the chef walks over; he **squats, slides both open palms under it, stands with it at his chest and drives it
  up and forward** (his own moves, `art/scripts/chef_animations.py`); he **carries it back to his spot**, turns to your
  pan and holds it up while "CHEF: Alright, I'll handle this for you!" types over the scene; then he **winds up and
  heaves it** in an arc onto your pan with a burst of steam. The camera glides between fewer, longer shots. The meat
  rests on his palms the whole time (its real underside, measured), clear of his tall hat. It plays on a copy of the
  chef on your own screen, so his hands and the meat always keep time; other players see him standing at his spot.
  The grinder now stands in front of him to his left, its spout toward the hall's middle, so the mound grows in the
  open (beside him, the meat he held up ran into the hopper when he turned to the pans). The lifter carrying and
  dumping the bag needs its own animation (a later step): for now the bag drops in from above the shot. It always
  plays the first time. **[DECIDED BY THE USER, 2026-11-21: "Skip after first time"]** Once a player has watched it
  to the end, a SKIP button (bottom right, the UI kit's glossy button) shows on every later cook; it is free (no
  pass). Watching to the end is saved (player data version 32, `kitchen.sceneSeen`); skipping never counts as
  watching.
- **The restaurant's name is W Chews** (user 2026-11-21; said "Double-u Chews"). Its name floats over the entrance
  in the game's floating-name style (like the gym's and the meets'; the flat sign board is hidden: user "i told you
  not to have just boring squares for signs"), "W CHEWS / Steaks for a training boost", seen within 260 studs; while
  a player has steaks cooking, their own time left floats on top of it ("YOUR STEAKS 4:01", then "YOUR STEAKS ARE
  READY!"), only on their screen.
- **The chef greets you** when you walk into the hall (user 2026-11-21): "Hey, welcome into W Chews!" in his voice
  (ElevenLabs, The Sneakerhead Chef) with the words in the dialogue caption; once per visit, not again within 25 s,
  never over his scene.
- **No prompts over NPC screens** (user 2026-11-21: "once your talking to one npc or any npcs, the Ui does not just
  stay on the screen"): while any NPC conversation, the steak picker, the chef scene, the shop or the celebration
  spinner is open, every "E ..." prompt tile is hidden on that player's screen (PromptController.hide). Any new NPC
  screen must do the same.
- **W CHEWS REDESIGN (user 2026-11-21; BUILT 2026-11-21/22: the hall, kitchen, chef scene, meet meals and the cow's luck wheel are in the game (committed 82c7ce0 and later); the notes below record how it got there):** a "beautiful", fancy
  restaurant (the user's photos: a glowing glass-fronted restaurant entrance with steps, a fancy dining room, big
  clean stainless commercial kitchens) laid out as the user's plan: player entrance -> chef / steak handoff counter ->
  giant blender (left) and giant pan (right) -> cold storage, prep area and sinks along the back; a large, clean,
  high-capacity commercial back-of-house kitchen (stainless counters, a long cooking line under hoods, central prep
  islands, wide walkways, a hero meat blender like the user's photo of a stainless mixer-grinder on red wheels; no
  home-kitchen look, no random clutter, no novelty checker floor, no empty giant room). Behind it all a small doorway
  marked **EMPLOYEES ONLY** into a back room in the same beautiful style, with an NPC **mafia boss cow**. Games there
  are to be discussed later ("players are only gambling coins"). **Claude's warning (2026-11-21):** Roblox's rules ban
  simulated gambling, including betting in-experience currency or items (since 2023); a casino LOOK is allowed, but
  betting coins on chance games is not, so the room's games need another shape (see DEVELOPMENT_STATUS).
  - **[DECIDED BY THE USER, 2026-11-21: "Keep 40 own pans"]** every player keeps their own giant pan (40), in rows on
    the kitchen floor beside the grinder, instead of the plan's one giant pan.
  - **THE NEW CHEF SCENE (user 2026-11-21, for the redesign; REPLACES the scoop / carry / throw built the same day):**
    after the player picks how many steaks, the chef **presses a button** (or similar) to start the blender; the
    steaks (a bag) or cows **fall from above** (a chute in the ceiling) into it; it blends; the meat falls into **a
    little area showing the lifter their mountain of meat**; then **a tube picks the meat up and drops it right on top
    of their pan**. Layout pieces this needs: a ceiling drop chute over the grinder, a button panel by the chef's
    counter, a display bay under the grinder's outlet, an overhead tube line with a drop over every pan. The chef
    needs a button-press animation (the scoop / hold / throw animations stay in the repo, unused).
  - **The hero grinder** (built 2026-11-21; **look APPROVED by the user: "Yes, upload it"**; uploaded and IN THE GAME,
    standing in the old hall until the new one is built): `art/scripts/build_kitchen_grinder_02.py` from the user's
    photo of a stainless mixer-grinder (tub with a rounded bottom, grinding head and outlet with its ring and hood,
    square-tube frame on red wheels, coiled cord, navy CENTRAL plate, yellow caution plates); 4,133 triangles, CHECK
    PASSED; preview `art/previews/KitchenGrinder_02_Preview.png`, in the game
    `art/previews/KitchenGrinder_02_InGame_Front.jpg` / `_Back.jpg`.
  - **[DECIDED BY THE USER, 2026-11-21] THE FLOOR PLAN: "Yes build your plan, BUT ... i want players to enter in the
    middle to be able to see the whole kitchen, so like the fancy entrance, then straight across youll see the kitchen
    and the process."** Claude's drawing of that, to scale: `art/previews/WChews_FloorPlan_02.png` (plan 01, with the
    entrance at the left end, is superseded). Walking in at the middle you look straight down the centre line: the
    fancy front (glass doors, dining tables, hanging lights), the chef and steak counter with the start button, an
    open wall into the kitchen, the meat display bay and behind it the giant grinder under the ceiling chute, then
    prep islands; **20 pans on each side** (4 columns x 5 rows, the pans and steaks the size they are now); the
    cooking line under hoods along the kitchen's front wall on both sides of the opening; cold storage, prep counters
    and sinks along the back wall; the EMPLOYEES ONLY door at the back right, the back room behind it. The kitchen is
    about 570 x 285 studs. To put "the process" straight ahead, the grinder moved from the left to the middle and the
    pans were split left and right (the user's first plan had the grinder left and all 40 pans right):
    **[APPROVED BY THE USER, 2026-11-21: "Yes, build plan 02"]**.
  - **PLAN 02 AS MODELLED IN BLENDER (2026-11-21; LOOK APPROVED BY THE USER: "Yes upload it"; UPLOADED AND IN THE GAME
    the same day, pictures `art/previews/WChews_InGame_01_FromTheDoor.jpg`, `_02_Kitchen.jpg`, `_03_ChefCounter.jpg`;
    the Blender pictures were
    `art/previews/WChews_Preview_01_Front.jpg`, `_02_Kitchen.jpg`, `_03_BackWall.jpg`, `_04_TopNoRoof.png`):**
    the hall `art/scripts/build_wchews_hall_01.py` (fancy front 160 x 90, 22 high: glass front wall with glowing
    doors, walnut floor and wainscot, deep green walls with navy panels in brass frames, a coffered ceiling, a
    burgundy carpet from the doors to the counter, W CHEWS glowing over the opening; kitchen 570 x 285, 36 high:
    slate tile floor, white tiled walls with a teal band, light panels; the back room's shell, burgundy carpet and
    walnut panelling) and the kit `art/scripts/build_wchews_kit_01.py` (counter, range, fryer, hood, glass fridge,
    sink, prep island, the chef's walnut service counter, round dining table, chair in teal / burgundy / mustard,
    brass pendant, chandelier, host stand, plant, EMPLOYEES ONLY door, and the chef scene's machines: start-button
    panel, ceiling chute, display bay with a glowing YOUR MEAT sign, and the overhead meat tube with a drop over
    every pan). Where each copy stands is ONE list, `art/scripts/wchews_layout.py`, used by the Blender preview and
    (generated into Luau) by the game. The grinder is scaled to 2.0 (13 x 19 x 27 studs) so it reads from the doors
    and a cow fits it. The kitchen's wall equipment is scaled 1.6 to suit the giant pans. The back room's furniture
    and the mafia boss cow, and the restaurant's front building in the square, come after this.
  - **[USER, 2026-11-21] THE COW IN THE CHEF SCENE:** while the cooking cinematic plays, **the mafia boss cow is seen
    walking into the EMPLOYEES ONLY room**: "a small detail that if players just look down or something they see a
    cow on 2 legs opening and walking through the door, so it raises suspicion" and makes players want to walk
    over there. A background detail, never the shot's subject.
  - **[USER, 2026-11-21] THE BACK ROOM'S GAMES:** "I said gambling just for context. We can have skill games, not
    necessarily 'gambling', and we can include a free daily spin, which we could monetize 'spin again'." So: **skill
    games against the cow** and **one free daily spin**, with a Robux **SPIN AGAIN**. The user asked whether a coin
    buy-in that pays more back on a win is possible. **Claude's answer (Roblox's rules checked 2026-11-21):** Roblox's
    Community Standards ban simulated gambling and say no Robux or in-game items of value may be exchanged in
    connection with it; no official rule says a paid-entry SKILL game is allowed, so a coin buy-in is a risk to the
    whole game and Claude recommends against it: the games are **free to play with a few tries a day, the cow puts
    up the prize** (he "bets against you", you risk nothing). The **paid spin** IS allowed as a "paid random item"
    under three rules: the odds of every prize are shown before buying, every spin wins something (a spin that can
    win nothing counts as gambling), and it is hidden for players whose country bans paid random items
    (`PolicyService` `ArePaidRandomItemsRestricted`). It needs a Developer Product the user creates. Which skill
    games, the prizes and the spin's prize list are still to be agreed; the room's look is built first.
  - **[USER, 2026-11-21, later the same day] NO COIN BUY-IN; A LUCK SYSTEM INSTEAD ("Alright no coins, what about
    we make a 'luck' system like other games"):**
    - **Luck** is a multiplier on your chances at every rollable: crates "and stuff", "and that goes for every
      rollable, even the rare suit meet drops": more luck = better odds of the rarer results.
    - **The cow's wheel** gives the multiplier: one **free spin a day**; "you can only have **one multiplier** from
      the wheel"; the wheel has good results (the user's examples: 1.5x, 10x) **and a bad one (0.8x), "so there is
      risk"**.
    - **Games against the cow earn SPINS** (beat him, get a spin), with **a limit on how many times you can play**,
      "so players lean on using the **SPIN NOW** button for Robux".
    - **Claude's check against Roblox's rules (2026-11-21; Claude's reading, not a ruling from Roblox):** a luck
      wheel is a "paid random item" once Robux can buy a spin, which Roblox allows (it names prize wheels) under
      conditions: **(1)** the odds of every result are shown before buying; **(2)** hidden for players where
      `PolicyService` `ArePaidRandomItemsRestricted` is true; **(3)** because luck changes the odds of other
      rollables, any crate bought with Robux (or with something bought with Robux) must show the player's REAL odds
      with their luck applied. **Claude's two recommended guard rails, WAITING FOR THE USER'S OK:** a spin bought
      with Robux never leaves you worse off (it can't land below 1x, and you keep your current multiplier if it is
      higher), because paying Robux for a result that can be a loss is what Roblox's gambling rule is aimed at; the
      0.8x risk stays on the free daily spin and on spins won from the cow. And nothing is ever staked on the cow's
      games: losing costs one of the day's tries, never luck, spins or coins.
    - **[USER, 2026-11-21] THE 0.8x STAYS ON THE WHEEL FOR EVERY SPIN, PAID ONES TOO:** "i dont see how that is
      gambling its one of the drops you get from spinning, it just happen to make your luck a little 'worse' ... i
      think it will pass". Claude agrees it most likely passes: Roblox's written rule for paid random items asks
      for the odds to be shown, not for every result to be good, and every spin still gives a multiplier. So
      Claude's first guard rail ("a paid spin never leaves you worse off") is DROPPED as a rule matter. What stays
      required: the odds shown before buying, the country check, real crate odds with luck applied. Claude's
      remaining suggestion is about how it feels, not the rules (the user's call, not decided): after a PAID spin
      let the player choose to keep their old multiplier or take the new one, so nobody pays Robux and ends up
      with worse luck than they walked in with.
    - **Still to agree:** how long a multiplier lasts (Claude suggests until the next day's free spin), the wheel's
      full list of results and their odds, the size of the top result (10x on rare suits could flood the game with
      them: the rare suit plan's pacing needs a cap), which games, how many tries a day, the Robux price (a Developer
      Product the user creates).
  - **THE NEW CHEF SCENE IS BUILT (2026-11-21, Studio-tested):** button press (the chef's own animation, his open
    palm landing on the button), the bag or cows out of the ceiling chute, the grind into the display bay, the meat
    drawn up the funnel in lumps and run along the tube to the player's own pan, the steak appearing in steam; about
    14 s. The cow's walk through the EMPLOYEES ONLY door is coded and waits for his model (built with the back
    room). New sounds for it (button, chute, tube, nozzle) are not made yet (ElevenLabs cost to be agreed).
  - **[USER, 2026-11-21] NAME TAGS** stay ON TOP of every character with one ("fix the ui sinking inside the chef,
    and not staying on top of the character, make sure it is like that for every person with a name tag"): the
    tag's bottom edge sits just above the head or hat at every distance (MeetFigures.seatTag).
  - **[USER, 2026-11-21] TALK TO THE CHEF FROM THE COUNTER** ("not have to jump over the barricade"): he stands close
    behind his counter and his prompt reaches across it.
  - **[USER, 2026-11-21] THE BACK ROOM, THE MAFIA BOSS COW AND THE LUCK WHEEL COME NEAR THE END** ("we dont
    [want] to build that now, lets pick something else and work on that near the end").
  - **[USER, 2026-11-21] THE RESTAURANT IS LIT** ("Light the restaurant"): no sunlight inside; the dining room is dim
    and warm (a pool of light under every pendant, the chandelier, the wall lights), the kitchen bright and white
    (KitchenLights). **THE FURNITURE IS SOLID** ("Make furniture solid"): chairs, plants, the host stand, and the
    giant pans (a lifter can jump into a pan and stand on its floor).
  - **[USER, 2026-11-22, after playing it] CHANGES TO THE WHEEL, THE SHUFFLE AND THE CHEF SCENE** (these replace the
    matching lines of the 2026-11-21 entries below):
    - **More results, bunched** ("Add more things you can roll for, like 10x, 9x ... 0.1x ... bunch them up ... this
      makes it even more rare to get 10x and makes players want to keep spinning"): the wheel's 20 wedges are six
      bands; a spin lands in a band, then on one of its results, each equally likely: **3.1x to 10x 5%** (since 2026-12-30: 3.1x to 4.9x 4.5%, MYTHIC 5x to 10x 0.5%, §60),
      **2.1x to 3x 10%, 1.6x to 2x 15%, 1.3x to 1.5x 25%, 0.9x to 1.2x 30%, 0.1x to 0.8x 15%**. The user's message
      gave 5 / 10 / 15 / 30 / 15 (75% in all) with overlapping ranges: the bands' edges and the 25 / 30 split were
      Claude's reading, **APPROVED by the user 2026-11-22** ("Yes, keep them"; the idea in the user's words: "like
      games that have clans or styles, and there is multiple legendaries, you role a legendary and you only get 1 out
      of lets say 10 legendaries"). The card shows every band's chance.
    - **Bad luck lasts 2 hours** (user 2026-11-22: "Keep the bad luck, make it last 2 hours, but they still cant spin
      unless they have more spins, after 2 hours their luck goes back to 1.0x"): a result under 1x ends after 2 hours
      and luck is 1x again; good luck still lasts 24 hours. Bad luck gives no extra spin.
    - **The shuffle**: the cloches swap for **11 seconds**; then **10 seconds** to pick, counted down on screen.
    - **The luck chip** sits at the bottom right of the screen.
    - **The chef scene**: the chef's line is heard in full; raw meat falls into the grinder (not a bag); the mountain
      of meat looks like minced meat (the user's photo); fewer camera cuts, held longer, one shot of the meat
      being drawn up; at the pan the meat STACKS UP, a GIANT MEAT PRESS slams it and slowly lifts off a RAW steak
      (models approved from their pictures and uploaded 2026-11-22: "Yes, upload"; the user has still to see them in
      the game), the steak cooks, and then the mafia boss cow gets a shot of his own walking
      through the EMPLOYEES ONLY door.
    - **Meet notices**: the GO button on "the next meet is ..." asks once more (SURE?) before it takes you there.
    - **Standing rule**: nothing in the game may flash between two colours or have builds overlapping ("This makes
      the game look not well made"): check with tools/studio/FlickerAudit.luau and by eye.
  - **[USER, 2026-11-22, second notes after watching the chef scene; BUILT, UPLOADED ON THE USER'S "Yes, upload" AND
    TESTED IN STUDIO WITH ONE PLAYER THE SAME DAY; the user: "Everything is good" (2026-11-23). See DEVELOPMENT_STATUS
    "W CHEWS, ROUND 3" for what was and wasn't checked]:**
    - **The chef talks to YOU** ("he turns back and talks to the counter, but you cant visibly see yourself, as in my
      character"): the player's own character is seen in the scene, standing where it really is; after pressing the
      button the chef turns to the player and says "Alright, I'll handle this for you!" to them, both in the picture,
      then walks back. The character is hidden only for a later shot it would stand in the way of.
    - **The cow is a background detail again, not a shot** ("too obvious ... if players already know about the door,
      why would they want to keep watching it over and over again. what i was looking for was like a background type
      of thing"): the cow's own shot is REMOVED. He is seen far behind the YOUR MEAT bay during the grinding and
      suction shots, pushing both leaves of the door open and walking through; the camera never moves toward him.
    - **The EMPLOYEES ONLY door is a DOUBLE door in the MIDDLE of the kitchen's back wall, and the back room moved
      behind it** ("make the entrance door way more noticable, like a double door, and the mafia boss cow can push
      open both of them at the same time ... move the room, and the door to the middle of the wall. so its kinda more
      visible for players just walking in"): 16 wide and 13 high (the single door was 6 by 9, at the back right),
      deep red leaves with glowing round windows and EMPLOYEES | ONLY in glowing letters, a walnut frame with a
      pitched pediment and lanterns. This REPLACES "the EMPLOYEES ONLY door at the back right" in the floor plan
      above. To clear the way the prep islands moved out of the kitchen's middle into two lines either side of a wide
      aisle that runs from the grinder to the door. **Claude's finding:** from the entrance doors, on the centre line,
      the grinder hides the exact middle of the back wall; the door shows from a few steps to either side. Whether it
      should move off the exact middle is the user's call.
  - **[BUILT 2026-11-21, under the user's overnight OK "Wheel plus the cow's games"; EVERY NUMBER IS CLAUDE'S FIRST
    DRAFT, for the user to change in LuckConfig] THE WHEEL OF LUCK AND THE CLOCHE SHUFFLE:**
    - **The wheel** has 20 equal wedges, so its picture is its odds: **10x 5%, 3x 10%, 2x 15%, 1.5x 25%, 1.2x 30%,
      0.8x 15%**. One free spin a UTC day; a new spin REPLACES the multiplier you hold, better or worse (the user's
      rule); the multiplier lasts **24 hours**. The wheel's screen always shows every result's chance.
    - **Luck is a true multiplier** on the rare results of every rollable: gear crates, celebration spins, and a
      meet's rare suit drop (**capped at 3x** there). 2x luck is twice the chance of each rarity above Common; Common
      takes what is left. The crate shop and the celebration spinner show the real odds with your luck applied.
    - **The cloche shuffle** ("follow the steak"): the Boss hides a steak under one of three cloches and swaps them
      nine times, faster and faster; pick the right one for **one spin** (at most 5 can wait). **3 tries a day**; a
      try is all a game ever costs. Nothing is staked, ever.
    - **ONE MORE SPIN FOR ROBUX (user, 2026-12-30: "Add a robux option to buy another Luck spin, make it 50 robux"), BUILT:** SPIN AGAIN on
      the wheel's card, only when no free or won spin is left. Same odds as every spin (they are on the card, and add up to 100%); not
      offered where Roblox doesn't allow paid random items. The card says that it replaces the luck they have now.
    - **Not built yet:** arm wrestling against the Boss (the table is in the room; it needs
      a proper two-figure animation).
  - **[BUILT 2026-11-21, under the user's overnight OK] THE BACK ROOM AND THE MAFIA BOSS COW**: behind the EMPLOYEES
    ONLY door (it swings open as a lifter walks up) is the cow's room: walnut and burgundy, the WHEEL OF LUCK at the
    back with THE BOSS beside it, his desk, an arm wrestling table and a cloche shuffle table for his skill games, a
    milk bar (plain, strawberry and chocolate milk), booths, his portraits, THE MOO ROOM in neon. The cow is a big
    upright cartoon cow in a pinstripe suit and fedora, no cigar and no weapon. Nothing in the room is ever bet. His
    name tag says THE BOSS: [CLAUDE'S CHOICE, for the user to rename].
  - **[USER, 2026-11-21] THE BOOST CHIPS FOLLOW THE UI KIT** (the bottom chips were the last plain Kitchen boxes): a
    steak-red pill with the gain in a yellow badge, the time left and a draining bar; a green breathing pill while a
    cooked meal waits. **THE BUILDING'S TERRACE** is a real restaurant terrace (WChewsFront_02: sandstone, a glass
    balustrade, tables under parasols, plants), uploaded under the user's overnight OK ("Upload after your checks").
  - **[USER, 2026-11-21] THE OUTSIDE BUILDING IS APPROVED AND IN THE GAME** ("Upload the new building"):
    WChewsFront_01 stands in the front square in place of the cream cottage, with the Enter prompt on the landing
    in front of its glass doors and the floating W CHEWS name over its roof.
  - **[USER, 2026-11-21] THE DINING ROOM STAYS AS BUILT**: the photos "were just references we can keep it how it
    is" (green walls, cream ceiling, white tablecloths); no restyle to kitchen2.png.
  - **[USER, 2026-11-21] THE SCENE HAS ITS OWN MACHINE SOUNDS** ("Make the sound new sound affects"): the button's
    clunk and a quiet start buzzer, the rumble down the chute, the rush along the tube, and a plop for every lump
    that lands on the pan (ElevenLabs; KitchenConfig.Sounds Button, Buzzer, Chute, Tube, Plop).
  - **[USER, 2026-11-21] THE OUTSIDE BUILDING MUST MATCH THE INSIDE AND THE PHOTOS** ("update the shell"): modelled
    from `References/W Chews/kitchen1.png` (stepped pale wall panels with glowing strips between them, a tall glass
    entrance glowing from inside, wide steps with a light under each edge, black handrails, the burgundy carpet, a
    terrace with a glass rail), with sloping roofs because of the no-flat-roofs rule; waiting for the user's OK
    before upload (`art/previews/WChewsFront_01_Preview.jpg`). `kitchen2.png` shows the DINING ROOM the user has in
    mind (dark ceiling with constellation lights, walnut walls, dark round-back chairs and tables, a patterned
    floor, the open kitchen glowing red and blue): the dining room as built differs; restyling it is offered.
  - **The user's photos** are to be saved in `References/W Chews/` (the building session can't see pictures sent in
    another chat); the restaurant's models are built from them.
- **Sounds** (ElevenLabs, 2026-11-20): a sizzle loop on every cooking pan nearby; in the scene a cow's funny moo, the
  bag's thud, the grinder churning, the chef saying "Alright, I'll handle this for you!" in a warm, hyped chef's voice,
  and the meat's splat and sizzle on the pan; a chomp and a pleased "mmm" when you eat.
- **Eating at your pan:** an **Eat** prompt appears on your own pan when the steak is done; eating starts the boost with
  a big STEAK EATEN! pop. Cooking pans steam (more when ready); the clock says the time left, READY!, EMPTY or FREE.

**Future idea (user, 2026-11-19; NOT for now):** **collectable meat types** that drop from meets; once unlocked you can
cook that meat instead of steaks, with its own buff (e.g. faster cooking, or a slight stat boost). Claude: good for a later
update; keep each meat's buff small and different so steaks stay worth it and the 2-month pacing holds, and give drops a
reveal like the rare suits.

**Claude's defaults (2026-11-19, change any):**
- Boosts **add together** (§40.2): a steak's % adds to gear's technique training speed and, later, the other boosts.
- Eating a new meal **replaces** the current steak boost and starts a fresh 24 hours; the menu warns first if the
  current one is bigger and still running.
- A cook can't be cancelled once started (the coins are spent). Up to 10,000 steaks in one cook (about 28 hours,
  250,000 coins), a safety limit only.
- An on-screen timer shows the active boost and its time left; a line tells you when the steak is ready.

### 40.4 The gain display (built 2026-11-19)

Only on the player's own screen (memory: no screen clutter). Display only: the server saves each gain first, then
tells that one player (`GainNews` -> `GainRemotes.Gained` -> client `GainDisplay`).

| Part | What it does |
|---|---|
| **SESSION GAINS panel** | Right edge, middle. One row per thing that grew since you joined (SQUAT, BENCH SCALE, SQUAT CONTROL...), in the lift's colour, counting up with a little pop each time. Small totals show three decimals so a training tick (about 0.004 kg every 10 s at the start) visibly moves the number. Fades out 20 s after the last gain and comes back with the next. Up to 9 rows |
| **Floating numbers** | Big outlined numbers in the lift's colour rising just left of the panel; a newer one pushes the older ones up. **Training:** "+0.1 kg SQUAT" each time a row passes another 0.1 (kg, or technique points). **Meets:** each gain's full amount, one after another. Not over the head: the training menu covers that spot (tested) |
| **Sounds** | The game's own crate sounds: the Tick, quietly, for a training pop; the Big sting when a meet's gains land |
| **What sends gains today** | Rack training (strength every tick), technique training, the end of every meet against others (Local to Nationals: strength raises and Competition Scale), the Mock Meet (Scale). Quests, boosts and food will send through the same path |

## 41. Ranks and titles (user, 2026-11-23, picked from Claude's options; NOT BUILT)

Why (Claude's core-loop review, 2026-11-23): getting stronger was only a number nobody else sees. A rank and a
title answer "what am I lifting for?" from the first meet, using the lifting and meets that already exist. The user:
ranks, titles and cosmetics must be **earned**; **cosmetics are NOT designed now** ("I will be making the game wider
instead of making the game 100%"), and the top of the ladder (Worlds, Sheffield) waits too.

### 41.1 Decisions

| Question | The user's pick |
|---|---|
| **What a rank is earned from** | **The lifter's best total at a real meet** (Local and up; not the Mock Meet), scored in the **IPF GL points** meets already rank by (`MeetPlacing.points`), so every weight class is judged fairly. Only a total made on the platform counts; training strength (CN), boosts and Robux never give a rank directly |
| **The ladder's style** | **Fun gym names** (not real powerlifting classifications) |
| **Can a rank go down?** | **Never.** The best total is kept forever; a bad meet costs nothing |
| **Titles** | **Earned feats; the lifter picks one to show.** The champion titles meets already give (career.titles, §35.8) plus new feats |

### 41.2 Claude's proposal, waiting for the user's OK

**THE BIGGER LADDER (user, 2026-11-23, picked from Claude's options; replaces the 12-rank proposal).** The user:
"add a lot more ranks, maby atleast a rank a day ... or even a couple of ranks a day as a beginner, with ranks being
harder and harder to accomplish but even more rewards." Picks: **the 12 fun names, each with levels I to V (60
ranks)**; **a daily player reaches the very top in about 3 months**; **every rank-up pays coins that grow with the
rank, and reaching a new name (every 5 ranks) also gives a free crate.**

**SCOPE: THE FIRST 3 MONTHS (user, 2026-11-23):** "for the game we should just be planning for the first 3 months
and let the course of the game determine future updates that can give us the ability to want to add end game+
content which will lead to the 6 months+ threshold." The ladder is built for about 3 months of daily play; content
for 6 months and beyond (more names above Strength God, endgame+) comes in later updates, decided by how real
players play. So the save and code must let new ranks be added on top later without resetting anyone's rank.

Claude's thresholds and coin amounts below are PROVISIONAL (accepted as the 3-month plan, tuned after real
playtests), from the simulation below: the rank's GL points, and in brackets the
day a player who uses all their training and meets every day reaches it. About 7 ranks on day 1, about one a day by
the second week, then every 2 to 3 days near the top. Meets only: about 1.5x the days (the top on day 135);
training only: 3x.

| Name | I | II | III | IV | V |
|---|---|---|---|---|---|
| Fresh Chalk | any total (d0) | 12.5 (d0) | 13 (d0.2) | 13.5 (d0.4) | 14 (d0.6) |
| Plate Loader | 14.5 (d0.8) | 15 (d1) | 16 (d1.4) | 17 (d1.8) | 18 (d2.1) |
| Bar Bender | 19.5 (d2.7) | 21 (d3.2) | 22.5 (d3.8) | 24 (d4.4) | 26 (d5.2) |
| Gym Regular | 28 (d5.9) | 30 (d6.7) | 32.5 (d7.6) | 34.5 (d8.4) | 37 (d9.3) |
| Iron Addict | 40 (d10.5) | 42.5 (d11.4) | 45.5 (d12.5) | 48.5 (d13.7) | 51.5 (d14.9) |
| Platform Pro | 55 (d16.2) | 58.5 (d17.6) | 61.5 (d18.8) | 65 (d20.2) | 68.5 (d21.8) |
| Big Total | 72 (d23.2) | 75.5 (d24.8) | 79 (d26.5) | 82.5 (d28.2) | 86 (d30) |
| Plate Crusher | 89.5 (d31.9) | 92.5 (d33.6) | 95.5 (d35.5) | 98.5 (d37.4) | 101.5 (d39.5) |
| Meet Monster | 104 (d41.4) | 106.5 (d43.4) | 109 (d45.5) | 111.5 (d47.8) | 114 (d50.2) |
| Iron Titan | 116 (d52.2) | 118.5 (d55) | 120.5 (d57.2) | 122.5 (d59.8) | 124.5 (d62.3) |
| Record Breaker | 126 (d64.4) | 128 (d67.3) | 129.5 (d69.6) | 131.5 (d72.8) | 133 (d75.3) |
| Strength God | 134.5 (d78) | 136 (d80.7) | 137.5 (d83.6) | 139 (d86.6) | 140.5 (d89.8) |

- **REWARDS (user, 2026-11-23, picked from Claude's options):**
  - **A free crate on EVERY rank-up** (user: "Let's have a player earn a crate every level"): 60 crates over the 3
    months, about 7 on day 1. The lifter picks which crate.
  - **Plus coins that grow with the rank** (user: "crates + growing coins because gear is going to be needed and
    rare"): 50 for rank 1, +10 per rank, 640 for Strength God V (about 20,700 in all) [PROVISIONAL numbers].
  - **On each new name (every 5 ranks): a big luck boost** that stacks with the cow's wheel luck (the user asked for
    "a food item or just a big luck boost that stacks with the cow luck", then picked how the luck stacks; free food
    was not picked, and it would have sped up strength and shortened the 3-month pacing). **It doubles the luck the
    lifter holds for 24 hours (1.5x from the wheel becomes 3x), total luck never goes above 10x, and a meet's rare
    suit drop keeps its 3x cap** (LuckConfig.SuitLuckCap).
  - Claude's notes: the boost arrives with that rank's own crate, so the crate is opened with the boost on; and the
    100-piece gear inventory (GearStatsConfig.MaxPieces) will fill faster, so scrapping must stay easy.
- **Skipped ranks still pay:** a big meet can pass several ranks at once; every rank passed gives its coins and crate.
- The top sits above world-record level (about 120 GL), because strength keeps creeping up past the records (the
  Hill curve slows but never stops).

**The first titles (all earnable with what is built today): APPROVED by the user 2026-11-23 ("I approve the titles").**
- The meet titles that already exist: Local / Regional / State Champion, Runner-up, 3rd Place, National Champion
  (with "2x", "3x" as now).
- **Nine for Nine:** go 9/9 at a real meet.
- **Gym Record Holder:** set a gym record.
- **Clutch:** make your third attempt after missing the first two on that lift.
- **Total clubs:** 300, 500 and 700 kg Total Club (a meet total of at least that).
- **Lift clubs:** 100 / 200 / 300 kg Squat, 100 / 150 / 200 kg Bench, 150 / 250 / 350 kg Deadlift (a good meet lift).
- **Iron Streak:** finish a real meet on 7 days in a row.
- Later, with coaching (§40.5): "Coached by Squatavious / Benchamin / Sumo".

**Where they show (Claude's default):**
- The rank: a small badge on the lifter's name over their head and in the player list (status means others see it),
  on the lifter's meet card and podium, and on STATS.
- The title: one line under the name, the one the lifter picked on STATS (none picked = their newest).
- **Ranking up:** after the meet's awards, a short kit-style card on the lifter's own screen ("RANK UP! BAR BENDER")
  with its own sound (memory: sound in every feature); a line in that meet's chat feed for everyone there.
- One rank per player: the best GL total across all of their weight-class builds.

**How fast GL points come today (Claude, 2026-11-23, a simulation with the game's real numbers: BaseProgressRate
0.00482389, Hill h 0.75 m 5, the 4.00 EV daily training cap, meets worth 2 days of training; no steaks or meals; the
lifter lifts their full strength at the meet).** A new lifter starts at about 12 GL. With the ladder above, a player
who uses all their training and meets every day ranks up about **every 4 days** and reaches Strength God (120) on
**day 57**; meets only: day 85; training only: day 170. Steaks and meet meals make it faster. **The first rank-up
comes on day 3 or 4, which is too late:** a new player should rank up in their first session. Claude's suggested
retune (not approved): 15 / 22 / 30 / 40 / 50 / 60 / 70 / 80 / 95 / 110 / 125, giving Plate Loader on day 1,
Strength God about day 63 (meets only about day 95). BaseProgressRate is still marked "expected to be recalibrated",
so these days move with it.

**What it needs in the save:** the best meet total (kg, bodyweight, GL points, date) and the titles earned / the title
picked; a new save version that **repairs, never overwrites** (career.titles stays as it is).

### 41.3 How it looks and plays (built 2026-11-23 from the study; user: "research games with ranks and titles ... then build")

From `References/Ranks and Titles Study.md` (Roblox and other games studied from written sources):

- **Every name has a picture in its own material, in an order anyone can read** (the Deadlock lesson: fun names need a
  visible order): chalk, rubber, iron, blue steel, bronze, silver, gold, platinum, emerald, ruby, diamond, cosmic. The
  emblem is a **competition plate** (the game's own symbol); the level I to V shows as five pips under it. Only
  Strength God's plate is animated. (Drawn in code for now; Blender-rendered pictures can replace them,
  RankConfig.Images, after the user approves them.)
- **Two sizes of moment** (Sol's RNG; WoW's pop-up spam lesson), always AFTER the meet's awards, never over a cutscene
  or a turn: a **new level** is a small toast at the top that collects the rewards at once; a **new name** is a full
  ceremony (dim, the old plate shakes and drops, the new one slams in with rays, a flash, a shake and the crowd), then a
  **CLAIM** button (or LATER: the rewards wait, with a red dot on the RANKS tab). A new best that ranks nothing shows a
  toast with the progress bar to the next rank (Overwatch: progress after every meet).
- **TITLE UNLOCKED!** cards, one per new title (up to 3, then "and N more"), with **EQUIP** or LATER.
- **The RANKS menu** (a tab under EMOTES, key **R**): the emblem, rank, best total, a bar to the next rank with the
  kilograms it means at your bodyweight, CLAIM and OPEN FREE CRATES; **RANK ROAD** (every name's picture, material and
  five levels with their points and coins, your spot marked, the ones ahead greyed); **TITLES** (a preview of your name
  tag; every title grouped Feats / Clubs / Meets, owned ones in their colour to tap and equip, locked ones greyed with
  how to earn them and a progress bar where it counts up, NEW tags).
- **Free crates open in the shop's crate opener** (the same reel and reveal), from the RANKS menu, anywhere.
- **Name tags over other players**: a small emblem, their name, their title in its colour (grey rank name if none);
  only near players, the 16 nearest, never through walls, hidden on your turn and in cutscenes; your own never shows
  to you. The player list has a **Rank** column.
- **Title colours**: Common white, Rare blue, Epic purple, Legendary gold with a slow shimmer.
- **One chat line for the whole server** only for reaching a name from Platform Pro up, or a Legendary title.
- **Sounds for now**: the game's crate sounds and the crowd cheer; dedicated ElevenLabs sounds wait for the user's OK.
- Admin: **RANK UP** on the admin panel's PLAYER STATS page gives the next rank through the same path a meet uses.

### 41.4 Meet pay: coins worth a crate for competing, and bonuses worth one more (user, 2026-11-23)

The user: "I wanted every successful meet to give at least one crate" (any real meet finished with a total, computer-
lifter meets included; a bomb-out gets nothing; the Mock Meet doesn't count), then, correcting Claude's free-crate
reading: **"You do not get a free crate from lifting at a meet, you get enough coins to at least get one crate. So for
local meets you're getting one crate, state meets I think the pot is 3x so you're getting 3 crates and so on"**, and
earlier: "the amount of coin bonuses a lifter gets should all together add up to an extra crate". A crate costs 500.

**The rule:** finishing a meet with a total pays **500 coins x the meet's level** (Local 1, Regional 2, State 3,
Nationals 5); **all the bonuses together are worth one more crate at that level**.

**APPROVED by the user 2026-11-23 ("Yea that works let's do 28000"), at a Local meet (x2 Regional, x3 State, x5 Nationals):**

| Pay | Coins (was) |
|---|---|
| Finishing with a total (win or lose) | **500** (25) |
| 9/9 | **200** (50) |
| Place in the whole field, computer lifters counted: 1st / 2nd / 3rd | **200 / 130 / 70** |
| A gym record at the meet (any number) | **100** (150 each, 40 for your own) |
| **Most a Local meet pays** | **1,000 = two crates** (State 3,000, Nationals 5,000) |

- It **replaces the old prize pot** (100 + 50 per lifter, shared by place): the level multipliers now do that job.
- The over-the-limit bonus stays as it is (it pays a risk, not a result). Gym records still can't be set in a meet
  with only computer lifters (§37.2).
- **Claude's warning:** at about 4 Local meets an hour this pays about **2,500 coins an hour** on average, so a
  10,000-coin coach takes about 4 hours of play and 100 steaks (2,500 coins) about one meet hour. Suggested: **coaches
  at 25,000** (about a day or two), and the Kitchen's prices looked at again later.
- **Body looks and body changes (user, same day):** "I'm fine with the body looks because I said before we need steady
  body changes. NOT just 8 phases ... a person does not look big enough for a 120kg lifter only lifting like 30kg." The
  body must change in many small steady steps with bodyweight and strength (CHARACTER_ART_DIRECTION §5.5), not a few
  jumps; the coach looks and every body share that animation work.

**The coach's price from a day of meets (user, 2026-11-23):** "I want players to be able to get a coach in a day. But
nothing more than that ... from local meets only it should take 12 hours of non-stop local meets to get a coach", and
asked how that compares with a player who climbs the ladder.

Claude's simulation with the payouts above (4,000 runs each). Assumptions, to check after playtests: a Local meet about
15 min, State about 22, Nationals about 30, plus 2 min to the next; 9/9 in 40% of meets; 1st / 2nd / 3rd in 25 / 25 /
20%; a bomb-out in 5%; a gym record in 8% of meets with real players; a State meet with real players open half the
time; the first State qualification at 10 ladder points; 10 top-2 State placings for a Nationals spot.

| 12 hours of meets | Coins | Notes |
|---|---|---|
| **Local only** (half with computer lifters, half with real players) | **about 27,800** | 1 hour: about 2,600 |
| **Climbing**: Local and Regional, then State as soon as qualified, Nationals when a spot comes | **about 50,900** | qualifies for State after about 1 hour; a Nationals spot by the end of the day in only about 1 run in 5 (about 11 hours in) |

**BUILT 2026-11-23** (CoinConfig.LocalMeet, MeetPayout, LocalMeetService; the sign-up news says "coins x3"):
the payouts above.

**A coach costs 28,000 coins** (APPROVED 2026-11-23: 12 hours of Local meets; about 6 to 7 hours for a player who
climbs). This replaces the 10,000 in §40.5.

### 41.5 Food: a cook timer, extra pans, and keeping heavy grinders in check (user, 2026-11-23)

Claude's food study (same day) found that with the new meet pay a heavy grinder eating 500 steaks and 500 meals a day
reaches the top rank in about 26 days instead of 90. The user: "a heavy grinder is a issue. What if once the player puts
how much steaks or meet meals they want to make, they can put a timer for how long they want their stuff cooked, and
however long they put that's how long the buff lasts ... for monetization ... players can take up multiple pans and
cook multiple things at once all with different timers."

- **DECIDED:** the cook timer sets the buff's length, **up to 24 hours**. **Extra pans (Robux) only let a player cook
  more at once** (steaks and meals together, or the next cook while one waits): still one steak buff and one meal buff
  active, so Robux never buys strength (§35.3).
- **OPEN, the price:** the user doesn't want a 24-hour buff to cost 24 times more ("I want food buffs to be useful but
  be ethical to want"). Claude's notes: strength is capped every day (training's daily cap, the meet allowance), so
  playing longer gives coins, not more strength; food multiplies the strength inside those caps. So a grinder's real
  edge is affording bigger food, not playing longer. Days to the top rank with the same boost on steaks and meals every
  day: none 90, +24% 72, +45% 62, +80% 50, +150% 36, +250% 26.
- **APPROVED (user: "Sounds good, let's do the plan"):** a 24-hour buff costs today's price (steak 25, meal 50 each);
  shorter buffs cost less; **the boost is capped at +150% per food type** (250 of a kind; no more infinite stacking).
  The max, both kinds for 24 hours: 6,250 + 12,500 = **18,750 coins** (about 7 hours of Local meets, 4 to 5 climbing).
- **The pricing curve (APPROVED by the user 2026-11-23: "Current is good"):** straight per-hour prices would be too cheap for short
  buffs, because the daily strength caps fill in a few hours of play, so a 2-hour buff at 1/12 of the price would give
  almost a whole day's benefit. Instead **price = the 24-hour price x the square root of (hours / 24)**: 2 h 29%,
  6 h 50%, 12 h 71%, 24 h 100%.

  | Steaks + meals | 2 h | 6 h | 12 h | 24 h |
  |---|---|---|---|---|
  | +24% (25 each) | 541 | 938 | 1,326 | 1,875 |
  | +45% (50 each) | 1,083 | 1,875 | 2,652 | 3,750 |
  | +80% (100 each) | 2,165 | 3,750 | 5,303 | 7,500 |
  | +150% max (250 each) | 5,413 | 9,375 | 13,258 | 18,750 |

  Coins per extra day of progress at 24 hours (the boost turns a day into 1.24 / 1.45 / 1.8 / 2.5 days): +24% 7,800,
  +45% 8,300, +80% 9,400, +150% 12,500: bigger food costs more per day gained, but gets the most in total.
- **The user's terms on stats (2026-11-23, restated):** "your competition number gets capped, but your stats don't get
  capped." As built: the Competition Number has daily caps (training's daily cap, which about 4 hours of racks nearly
  fills, and the meet allowance), while technique has no cap (§34.7). Steaks boost both; a long steak buff keeps paying
  on technique all day.
- **Longer cooks are cheaper per hour (user, same day: "make food items cheaper the longer it gets cooked ... so it makes
  players want to save up for a longer and more worth it buff").** The square-root curve does this: for the max food,
  2 h costs 2,706 an hour, 6 h 1,562, 12 h 1,105, 24 h 781 (a 24-hour buff is 3.5x cheaper per hour than a 2-hour one).
  A steeper discount is possible (power 0.4: 4.4x; 0.3: 5.7x), at the cost of short buffs.
- **BUILT 2026-11-23:** the cook timer (30 min, 1, 2, 4, 6, 12, 24 h), the square-root prices, the +150% cap (a cook
  takes at most 250), eating the same boost adds its hours up to 24, save version 36. Extra pans wait for the user's
  Game Pass.

## 42. Inventory, holding items, food pick-up, medals and trophies (user, 2026-11-24; BUILT)

The user (2026-11-24, from their phone, with a reference screenshot of another game's inventory): "make it where
players can just walk up to the chef and ask for their food then it appears in their Inventory, because as of right now
there is not even a way to store the item and I told u I wanted it to be tradable. so make the inventory and make it
where they can hold it. For food make it where they hold it over their head, like a server bringing you food. ... all
items players have in their inventory make it where you hold it out like how roblox has it when someone holds out a
gear ... collectible, gears, medals, foods, trophies ... have it like the screen shot. You can see the gears, items, on
the right u can see where to put the gear like belts singlets wrist wraps knee sleeves. On the left you can see brief
categories ... when players win their first medals/trophies and they get the item in their inventory have a floating ui
that counts their wins. This could be like another way for them to flex their items."

Decisions (picked from Claude's options, same day):

| Question | Pick |
|---|---|
| The INVENTORY screen | **Replaces the GEAR menu.** Categories on the left (ALL, GEAR, FOOD, TROPHIES, MISC), the items in a grid in the middle (rarity-coloured frames), the equip slots on the right (belt, singlet, wrist wraps, knee sleeves), the chosen item's description at the bottom. Layout inspired by the user's reference; never its artwork |
| Food | **Collected from the chef** when it's done ("ask for their food"), then kept in the inventory as an item (its kind, size, boost and hours), **eaten from the inventory** whenever the player wants, and tradable later. **It never spoils** (spoiling can come with the trading center if needed) |
| Holding | Any item can be **held**: held out in the hand like a Roblox gear; **food is carried in front with BOTH hands, palms up under the plate** (changed by the user 2026-11-24 after seeing the over-the-head pose: "just change it to where two hands are foward holding the plate") |
| Small things only at meets (user, 2026-11-28) | "Make it where players cannot equipt giant steaks or any giant foods, while in a meet area. It is too large and they can cover a player's screen. They can equipt trophies and medals, small things." In a meet venue (a Local hall, the State arena, the Nationals hall) nothing longer than 2.5 studs can be held (trophies, medals and gear are smaller; food is its real size, a big steak far more), and a big thing held on the way in is put away. |
| Medals and trophies | **Top 3 at a Local meet: a gold / silver / bronze MEDAL. Top 3 at Regional, State or Nationals: a TROPHY** (the podium trophy model). Each kind stacks with a count. **CHANGED by the user 2026-11-25 (§40.5 "The podium ceremony"): only the WINNER keeps one: a medal for winning a Local or Regional meet, a trophy for winning State or Nationals, counting "... MEETS WON"; 2nd and 3rd keep nothing (items already owned stay). BUILT 2026-11-25 (InventoryService.meetPlaced; the win counter reads "x3 LOCAL MEETS WON"; a Regional win is now a medal, so earlier Regional trophies stay a separate stack)** |
| The win counter | A small floating label over the medal or trophy **while it is held, seen only by players nearby** ("x12 STATE CHAMPION"); nothing floats when it is put away |

Also the same day: **every screen must fit a phone** ("make sure screens don't do this, scale it accordingly with
mobile"): UIStyle.fitToScreen now shrinks a panel to the screen's height and width, and the admin panel's pages scroll.

**Stats, Ranks, Daily Rewards and the Pass have their own phone layout** (user 2026-12-23: "yea if its hard to read then
yea"): fewer things at once behind big tabs, bigger words and buttons. A computer keeps the layouts it had.

**Built (2026-11-24):** stages 1-2 (collect from the chef, the INVENTORY with the slots on the body; commit 15b5326)
and stages 3-4 (uncommitted at the time of writing):
- **HOLD / PUT AWAY** on every item in the INVENTORY (HoldService): a real Roblox Tool, held upright in the fist in
  the standard hold pose; one thing at a time; the Roblox backpack bar is hidden. Put away during any lift, on the
  lifter's turn at a meet, when the item is gone, and on respawn. Tested in Studio: trophy, medal, food, gear piece.
- **Medals and trophies from meets:** the whole-field top 3 (the podium they stand on) at the end of the meet, into
  the inventory with a count, and a line on the result screen ("NEW STATE CHAMPION! It's in your INVENTORY.").
  **Solo meets give them too** (user 2026-11-24, asked whether only full-reward meets should: "yea we can give it to
  them in solo meets too"). Admin **GiveAward** gives one for testing.
- **The win counter** (client HeldCounters): "x3 STATE CHAMPION" in the metal's colour over the held medal or
  trophy, drawn within 60 studs, never through walls.
- **Food carried in both hands** (animation Carry_FoodTray, rbxassetid://107112559176114, uploaded with the user's OK;
  art/scripts/carry_animations.py; the over-the-head pose was made first and replaced at the user's request): the arms
  only, over the walk; each screen fits the plate flat on top of both palms (client HeldPlates). Tested in Studio:
  standing, walking at full speed (stays centred and level), put away when a lift starts.
- **After the user's phone test (2026-11-24):** the win counter is just floating words, no box ("instead of the text ui
  ... inside a box just have it where the text floats"); held food is its REAL size, as long as the pan showed it
  ("if a player has a 250 steak and it's huge on the pan. They should be able to hold it out and flex it. Same for meet
  meals"): a big one sits forward of the chest, held at its near edge, so it never swallows the lifter.
- The meet's weight panel keeps its size on phones (a bigger panel was tried and reverted on the user's word: "The
  panel was fine. Now it's huge"); the typed number in its box is big on a phone (it showed tiny while typing).

## 43. Leaving a Local or Regional meet (user, 2026-11-24)

"Add back a way to leave local regional meets n stuff. Maby make it where u can walk around to a leave sign." Lifters
at a Local or Regional meet wait at a spot behind their platform's doorway, held there, and a phone has no LEAVE button
(a stray tap withdrew lifters, 2026-11-18). So each platform has a **LEAVE sign** on the warm-up room wall right beside
the waiting spot that only that platform's lifter can use: **hold a finger on the sign's screen (or E) for 1.5 s** and
a bar along the sign's foot fills; a stray tap does nothing. No button tile on the screen (user 2026-11-24, after the
first try: "it covers up the screen. Just have the screen n when players hold it the bar fills up"). Holding it withdraws them from the meet, as LEAVE does; they stay in the venue. State and
Nationals lifters can walk about the meet area, so they use the arena's EXIT. A computer still also has its LEAVE button.


## 44. Art direction: clean realistic world, bodies by bodyweight, original DLC packs (user, 2026-12-01/02)

**[APPROVED by the user, 2026-12-02: "yes record them as approved in the design docs"]**, after Claude's review of the
user's ideas (2026-12-01).

### 44.1 The world: clean, realistic, satisfying
- The map and props aim for a **nice, clean, realistic look**, not cartoon (user: "i want the game to look a nice like
  realistic kind of, just really clean satisfying graphics ... if players see the clean map they would want to play
  more"). Only the characters keep a stylised look (§44.2).
- **Real surface materials** from the free CC0 libraries **Poly Haven** and **ambientCG** (rubber gym floors, concrete,
  brushed steel, wood platforms, painted walls), shrunk to Roblox's 1024-pixel size, a few shared materials reused.
  Downloads go to D:\ClaudeScratch; the user approves each batch, and pictures before anything goes in the map.
- The map is **remade one area at a time** (the gym floor and racks first), each with before/after pictures.
- **No Unreal Engine** (user agreed 2026-12-01): its content can't run in Roblox. VFX are Roblox particles, beams,
  trails, mesh effects and sprite sheets rendered in Blender.

### 44.2 The characters: a little more realistic, a body for every bodyweight
- Characters become **a little more realistic** than the 2026-11-12 cartoon style (§38.7) so each lifter reads as a
  unique character (user: "all i wanted was to have the characters a little realistic").
- **The body follows bodyweight like a slider** (user's example: a 72.3 kg lifter's bulk sits at the 72.3 point).
  Roblox can't reshape a body smoothly at runtime, so it is built as **one body per powerlifting weight class** (about
  8-10: 59, 66, 74, 83, 93, 105, 120, 120+) **plus small scale steps in between**, so 72.3 kg looks a little bigger
  than 69 kg. Muscle and fat (§38.1-38.2) still apply on top.
- This **replaces §38.7's cartoon style only when the redesign is approved from pictures**: it is the biggest job here
  (animations, grips and gear are all fitted to today's bodies), so it gets its own design pass, step by step, with the
  user's approval at each step. Until then the approved cartoon bodies stay in the game.

### 44.3 Performance budgets
- Triangles are a smaller cost than parts, materials, texture memory, shadows, transparency and particles. Budgets:
  **hero pieces 10,000-20,000 triangles** (the meet platform, the bar, the crate reveal, arena centrepieces), written
  per object; **repeated and small decor stays low and shares one mesh**; **character bodies stay careful** (a full
  server means 40 of everything they wear).
- A **low quality / low VFX setting** (fewer particles, no extra glows, simpler entrances) comes before the heavy
  effects.
- **Every model gets an optimization check** (hidden faces such as undersides on floors and insides, tiny unseen
  details, duplicate materials) on top of `check_models.py` and `PerformanceAudit`.

### 44.4 Monetization: original anime-style "DLC packs"
- Bundles named **DLC packs**: an accessory, an entrance, a walk-out animation, a fail animation and a celebration in
  one pack, bought with Robux, and free players can roll for them (user, 2026-12-01).
- **[CHANGED BY THE USER, 2026-12-23, §40.3 "After that, anime sets": names stay our own, but looks and abilities may be
  recognisably based on real characters.]** Before that: every pack is original (Claude's condition, agreed): anime-genre power fantasies (transformations, auras,
  lightning, speed lines, ground cracks, slow-motion impacts) with **our own names and designs**, never a real anime
  character, their outfit, signature moves or name (another studio's characters get Roblox takedowns and can freeze the
  game's earnings). Examples to design later: "Overdrive", "Titan Awakening", "Thunder God".
- **Rolls:** a roll paid with Robux (or with coins bought with Robux) shows its odds before buying, and the game asks
  Roblox (PolicyService) whether paid random items are allowed for that player. Rolling with play-earned coins only is
  the safest. Stays clear of Roblox's simulated-gambling ban (§40.7 note on W Chews).
- Ties in with the unlockable emotes and crate plans (legendary VFX). NOT BUILT; designed later.

### 44.5 The campus: master plan v4 "the circle" (APPROVED by the user, 2026-12-03: "Approve plan v4")
The user rejected the first campus ("very unorganized, buildings facing random directions, no clear direction where to
walk ... all you added was random trees blocking the view"), then plan v2's straight streets ("The way all the
buildings are also just on one side is throwing me off. The map should be like a circle, and every Building should
have a area corresponding with that building"). References: the ChatGPT brief, the video x_gcuRLfIVw and screenshots,
a Medal clip (References/Realistic Map Study.md). Approved plan: D:\ClaudeScratch\campus\v3\Campus_Master_Plan_v4.png.
- **A round island.** The Community Center stands in the middle of a round park (outside: the plaza with the SBD
  CENTRAL monument and stage, a statue garden of Hall of Fame statues, fountains; inside: the trading floor, upstairs
  the Hall of Fame). A ring promenade round the park joins every district.
- **Every building on its own themed wedge round the ring, facing the middle:** W Chews (outdoor dining terrace),
  Nationals (Champions Court: flags, fountain), the travel terminal (built with the first Worlds map), the State arena
  (Arena Plaza: ticket booths, screen), the Local meet (meet-day court). The gym (the spawn) at the bottom with a
  garden either side and a luxury forecourt down to the ring.
- **Strongman Beach** replaces the shed (user: "a giant outside area, on the beach ... removing the shed"): the sand
  grows into a bay beside the gym; the walk from the gym arrives on its land side; the crowd stands go on the sea side
  ("I want players to be able to just walk to it").
- **Worlds and Sheffield are whole new maps** (separate places, later), reached by a seaplane from the travel terminal.
- **No road** (user: "Road just doesnt make sense here"): a coastal promenade round the island (stone between timber
  edges, lamps, benches facing the sea), the beach and the sea all round.
- **Walkways:** every path starts and ends on another path, a door, the promenade or the beach; no dead ends, odd
  curves or gaps (user: "Make sure walkways are connected").
- **Trees** frame, never block: planned rings and the gardens, none in front of doors or on paths. No random scatter.
- Built in stages: (1) ground, paths, beach, building moves; (2) the gym's new front and roof (high-tech luxury: the
  brick goes; design approved and uploaded 2026-12-03: white panels, dark tinted-glass bands and aluminium fins, a
  dark portal and timber-soffit canopy between two stone fins lit ELITE / PREP, a dark standing-seam roof with a glass
  ridge lantern and LED fascia; model GymExterior_01; then real windows (user: "Make it see through like glass" ->
  "Windows where it fits"): the café, the coach's office and the mock meet room look out, the rest is tinted privacy
  glass, GymExterior_02); (3) the Community Center's lounge upper floor (Hall of Fame), its own screen style, no indoor
  trees (decisions below); (4) Blender props: the district themes, the strongman stands and platforms, monument, stage,
  statues, palms, pergolas, the travel terminal. Uploads asked for each time.

### 44.6 The Community Center, stage 3 (APPROVED by the user, 2026-12-03)
User: "Give the lounge a two story, The second story is where i can put more leaderboards and like a hall of fame.
Also this little sign thing that you keep reusing, Switch it up, give it its own personality ... The random trees are
extremely out of place." Choices the user picked:
- **ONE main building, no wings** (the user, after seeing the two-storey wing version: "I just want one main building.
  you can make it huge, I want the upstairs of the main building to have the hall of fame, i want the hall of fame to
  be an actual hall, where i could put statues, photos, leaderboards"; plan approved 2026-12-03:
  D:\ClaudeScratch\campus\stage3\CC_OneBuilding_Plan.png): 120 x 96 studs, eaves 30, ridge 52, in ONE design, the old
  atrium's (user: "give it one design, the midle building. just make it one big building"): the whole front a glass
  gable and both sides glass on a dark frame grid, a dark roof, a stone back (no timber, no ridge lantern). Downstairs: the
  atrium (open to the roof) behind the glass, the trading floor (west, more booths), the lounge and juice bar (east),
  seating under the Hall of Fame. Upstairs (floor at 16): THE HALL OF FAME, a real 120 x 50 hall across the back
  (statues on plinths down the middle, a photo wall along the back, trophy cases) and galleries either side, glass
  balconies round the atrium on three sides, twin grand stairs up from the atrium.
- **Leaderboards go OUTSIDE on the plaza** (user: "Leaderboards outside, as long as with statues, where we can put
  Strongest players currently. In the plaza we can just have other hall of fame, with photos and stuff"): the plaza
  gets the leaderboards, statues of the current strongest players and a second, photo Hall of Fame (stage 4 props; the
  live "strongest players" data is part of the saved-leaderboards job below).
- **No indoor trees:** each atrium ring bench gets a bronze sculpture of stacked bumper plates on a bar (CENTRAL on its
  base), made in Blender.
- **Its own "warm civic" style** for the Community Center only (an exception to the one UI style): the floating name in
  cream letters with a terracotta ribbon and teal accents, its screens and boards in cream, terracotta, teal and dark
  brown with rounded corners and a soft warm glow (no navy, no slanted black tag).
- **Leaderboards are the exception to that exception** (user 2026-12-07, on the Hercules Hold board: "its too
  bland ... placement, photo of user, username, then number i want it like that, also styleize the leaderboard in a
  way that our game is styled"; then "Do the same thing for every Leaderboard"; then "replace the box with with
  like a barbell, and "59kg" in the middle"): every ranked board in the game (Hercules Hold, the nine Champions
  Walk boards, the two treadmill boards) uses ONE leaderboard look, in the game's navy and yellow, not the Centre's
  cream: a barbell across the top (red, blue and yellow plates at each end) with the board's name in the middle of
  the bar, a small subtitle between two yellow lines, then one glossy bar per place with the placement number (gold,
  silver, bronze for the top three), the player's round avatar picture, the username and the number in a dark pill;
  empty places read OPEN SPOT; CENTRAL bottom right. The standing boards' frames are navy, dark steel and yellow.
  The gym records wall stays a chalk table (it is a table of records, not a ranked list).
- **A big Robux symbol over the MOST ROBUX SPENT board** (user 2026-12-08: "for the Roblox leaderboard have the
  barbell be replaced with a big robux symbol that has robux vfx like the David bazooka item that shoots robux"):
  the floating golden barbell over that one board is replaced by a big golden Robux symbol (a thick hexagon
  medallion, 6 studs tall, made in Blender), turning like a coin on its edge and bobbing. Every few seconds it fires
  a volley of little gold Robux up and out with a gold flash, and a thin stream of them flies between volleys; they
  fade before they fall in front of the board's text. The eight class boards keep their barbells. The item the user
  meant is Roblox's own "Davy Bazooka - Bazooka" back accessory, which periodically fires golden, flashing Robux:
  only that idea is used (the flying Robux blink between deep and pale gold); nothing of the item is copied.
- **Every leaderboard shows its number 1 as their own Roblox character, doing a basic dance** (user 2026-12-08: "I
  want all the leaderboards to have the number 1 persons Roblox character to be shown, and I want them to have a
  basic dance so they might need space in between the podium"). Champions Walk: on the podium's first place, in
  place of the gold trophy (it returns when nobody is shown); the 2nd and 3rd trophies are smaller and stand at the
  outer ends of their steps so the dancer's arms clear them. Hercules Hold: on a one-person podium beside the
  board. The two treadmill boards in the Cardio room get NO character (user 2026-12-08, after seeing one there: "We
  don't need a podium for the all Time run cardio"). The dances are Roblox's own three
  "/e dance" animations; an avatar taller than 6 studs is scaled down to 6. DECIDED 2026-12-08: on the walk the
  dancer stands in front of the board and hides the middle of the list from close up; offered taller boards, the
  user chose "Keep them as is": the boards stay 14 studs tall.
- **Stage 4a, THE CHAMPIONS WALK** (user 2026-12-03: "We need a leaderboard for every weight class, and a top 3
  podium of the users characters, for each weightclass ... the outside be where all the leaderboard and statues are? We
  can make the walk to the center a pathway, and the path has the leaderboards and statues"; plan approved:
  D:\ClaudeScratch\campus\stage4\Champions_Walk_Plan.png): the plaza walk from the ring to the Community Center's door
  gets 8 stations, one per weight class (59 ... 120+ kg), 4 a side, light to heavy from the ring to the door; each a
  stepped top-3 podium for that class's lifters' OWN characters as statues, facing the walk, with the class's
  leaderboard behind it (the names on the board: one screen per station). Revised the same day (user: "Aline the
  flooring with the entrance, So All of the podiums, and leaderboards are aligned with the edge of the building, and in
  the middle replace the big sbd central thing with another Leaderboard, in the middle of it will be the 'most robux
  spent' ... It will just be one person"): the plaza is as wide as the building (x +-60, ring to glass front), the two
  rows of stations stand on the building's side edge lines, and in the middle of the entrance a MOST ROBUX SPENT
  station replaces the SBD CENTRAL monument: ONE podium for ONE player (the game's top supporter) with its board
  behind it. Then (user: "remove the bronze statues, just put a barbell on top of the leaderboards"): no bronze plate
  sculptures on the walk; every leaderboard (all 9) has a loaded barbell over it (red, blue and yellow plates), and
  then (user: "Make the barbell float, and give it vfx") the barbell floats about a stud over the board, slowly turning
  and bobbing, with gold sparkles along the bar, warm embers drifting up and a soft glow; and it is a GOLDEN barbell
  (user: "make it a golden barbell": bar, plates and collars all gold, the plates alternating bright and deep gold).
  Then (user: "Make the leaderboard longer", picked "Taller" and "All 9"): every board is taller (14 studs instead of 9,
  a screen about 7.5 wide x 9.8 tall: room for a top-10 list), the barbell floating over its new top.
  Until the saved-leaderboards job: champion trophies on the podiums and "coming soon" boards.
  DECIDED 2026-12-22 (the user picked both recommended options): each class board ranks players by their BEST MEET
  TOTAL in that class (the best total of ONE finished meet, Mock meets included: the same number as the Ranks page,
  so players who already lifted show up at once), top 10 on the board; the podium shows the TOP 3 as their own
  characters (1st dancing in the middle, 2nd and 3rd standing on their steps). MOST ROBUX SPENT stays "coming soon"
  until the game sells anything.
- **Inside after 4a:** the ground floor is ALL TRADING (user picked "All trading": booths everywhere downstairs, no
  juice bar or lounge there; seating only upstairs); the upstairs Hall of Fame is photos and usernames (testers, fun
  facts; user: "The upstairs hall of fame will just be photos and usernames of players"): its statue plinths go (the
  statues live on the Champions Walk).
- **The Hall of Fame space now, its data later:** the Hall of Fame wall, portrait frames, plaques and leaderboard boards
  are built now (one board shows the live treadmill leaderboard); saved global leaderboards (State Champions, best
  totals) are their own job with their own plan for the user to approve.

### 44.9 Meet banners: Roville badges (user, 2026-12-09, approved round 6: "Looks right")
- Every meet is held in **ROVILLE**, the game's own Roblox-style city (the user turned down real host cities:
  "lets just have it like roblox themed, The city name can be Roville").
- One badge per meet in a flat sports-badge style (references: national federation event badges, style only):
  the small CENTRAL crest on top, a blocky Roville skyline with studs on the roofs, a blocky lifter in a
  **singlet** doing that meet's lift, and the meet's name on a **studded brick**, then ROVILLE, a line, 20 ★ 27.
  - Local Meet (orange): a back squat at the bottom, the bar on the upper back BEHIND the neck.
  - Regionals (blue): a bench press, lying flat, the whole head showing, face up to the bar.
  - State (red/navy): a deadlift lockout with a belt.
  - Nationals (purple/gold): the champion holding the trophy overhead, under a gold starburst.
- The banner background: the meet's colour, thin speed lines, and on each side a FAINT (low opacity) row of the
  game's real plates (25, 20, 15, 10, 5), each sized to its real diameter, lined up on one centre line, the
  biggest by the badge. No full bar across ("why would you connect the two bars together").
- Files: `art/exports/meet_banners/MeetBanner_<meet>_wide.png` (2400 x 800) and `_badge.png`; source
  `art/scripts/meet_banners/`. UPLOADED 2026-12-09 ("Yes, upload them"; group images, ids in
  `art/materials/materials.json` images MeetBanner_* / MeetBadge_*: banners 1024 x 341). ON THE VENUES 2026-12-09
  ("Yes, put them up"; `src/server/World/MeetBannerArt.luau`): each Local/Regional hall's wall banner shows its NEXT
  meet's picture and switches with the level (its written board stays underneath, hidden; the scoreboard and the
  desk keep the meet number and pay); State: the backdrop in each rack's gantry; Nationals: the hanging banner (both
  sides) and the four stage backdrops (the badge on purple, they are tall). A cloth wider than 3 : 1 gets the
  picture centred on its own colour, never stretched.

## 45. The strongman beach: Hercules Hold, the rare strongman, Experiments 861-863 (user, 2026-12-07)

### 45.1 The Hercules Hold [BUILT 2026-12-07, Studio-tested]
- **What it is** (user: "Add a Hercules Hold prop on the strongman beach ... When nobody is using it, the pillars lie
  fallen down"): two hinged stone columns at the ends of a 34 x 10 stage (user picked "Stage under all of it" after
  "deck too small" twice), chains from two thirds up each column to a handle in each fist, sandbags where they fall
  (study: References/Hercules Hold Study.md, the Giants Live 2019 record watched in full).
- **The game:** hold E on the stage; the columns swing up, then a very hard timing check, **always at 105%** (no
  technique, so everyone gets the same check and the board is fair), followed by the next one **with no pause and no
  "good lift" screen** (user: he saw that pause in the coach trial and does not want it here). The run lasts as long as
  the player keeps hitting; the first miss drops the columns. **The longest time is the best run.**
- **Reward: leaderboard only** (user picked "Leaderboard only"). A saved all-time board (best time per player) in the
  Champions Walk board style beside the rig.
- **Server decides everything:** it builds every check, judges every press and keeps the time.
- **Sounds** (user picked these three): columns falling onto sandbags, chain rattle on grab, strain breathing.

### 45.2 The rare strongman [BUILT 2026-12-07, Studio-tested; name "The Wandering Strongman" is a placeholder]
- From the user's 2026-11-18/19 design (§40.1): sells stat gain boosters for **coins only**, a "TP" news line to
  everyone when he spawns, limited stock. Added 2026-12-07: he **leaves after 10 minutes**; he spawns **doing the
  Hercules Hold** on his own rig; walk up and he says **"Can't you see I'm busy?"**, you ask **"What's your secret?"**,
  he says **"Check my bag, I'll sell you my secret"** and the shop opens as **a look inside his big duffel bag**.
- **His rig faces the players' rig** across the sand (user: "Not side by side, But facing each other"): bigger (x1.25),
  dark stone with brass, chalk on the mat, chain heaped by each column, two spotlights. Players can't use it.
- **Rarity:** a **5% roll each hour** of a server's life (user: "Yes, 5% each hour", knowing it is about once every 20
  hours per server). Admin panel: SPAWN STRONGMAN.
- **Stock = half the players in the server when he arrives (at least 1) = the total number of boosters** he has,
  any sizes (user picked this reading of "only half the player count can get it").
- **Voice:** strained, mid-hold (user's pick), ElevenLabs.
- **Not called steroids** or anything drug-like (Roblox rules); the user agreed.

### 45.3 Experiments 861, 862 and 863 (the boosters) [BUILT 2026-12-07]
- Names (user: "Lets name it Experiment 861", then "make it where its expierement 861, 862, 863"): **Experiment 861**
  (small, a long glowing green science test tube, +15%), **Experiment 862** (medium glowing blue lab flask, +30%),
  **Experiment 863** (large glowing gold flask with a crown, +50%). Each raises **every stat gain** (training and meets).
- **CHANGED BY THE USER, 2026-12-28** ("these stat buffs will be useess, it should be 15% stat boost at meets, or 15% statboost for rack training for hours. a local meet goes over 10 minutes"): each lasts **2, 4, 6 or 12 hours** at the same prices, for meets and racks; flasks players already had grew the same way.
- *Before that:* **The player picks how long** each lasts: 10 / 20 / 30 / 60 minutes, longer costs more (first prices, to tune:
  861 750 / 1,500 / 2,250 / 4,500; 862 1,350 / 2,700 / 4,000 / 8,000; 863 3,000 / 6,000 / 9,000 / 18,000 coins).
- **Bulk buying** (user: "Players can buy as much as they want ... bulk buy and resell them"): any number up to his
  stock; they go into the inventory unused (INVENTORY > BOOSTS, DRINK). **Reselling waits for trading** (the Trading
  Center, planned after release).
- **One active at a time** (user picked "One active, time adds up"): the same size adds its time (at most 24 h from
  now); a bigger one replaces a smaller; a smaller one waits while a bigger runs. Never more than +50% from these.
- Gain boosts still ADD together (§40.2): steak/meal + experiment + Titan Pass.

### 45.4 The Titan Pass [CHANGED BY THE USER, 2026-12-28: now TITAN FUEL, sold only in the Wandering Strongman's bag, §57. BUILT, not on sale yet]
- User: "add a robux booster, like a Super Juicer and it +50% permanently I know its against my rules but i feel like so
  much people will pay for it". Claude pushed back ("juicer" reads as a steroid user; pay-to-win; §40.1 said no Robux
  gain boost); the user chose **"Build it as asked, new name"**: a Robux game pass, **+50% to every stat gain,
  forever**, named **Titan Pass**. **This overrides §40.1's "No Robux 2.0x gain boost" for this one pass.** The save
  already holds its flag (boosts.titan, version 40) and GainBoosts counts it; the game pass and the purchase prompt are
  still to make.

### 45.5 The beach filler [BUILT 2026-12-07]
- 40 Blender props placed as areas (StrongmanBeachConfig): the STRONGMAN BEACH arch and banners at the way in, an event
  lane, a loading race, a heavy corner, a camp (tents, first aid, trailer, restrooms) and a rope fence by the sea.
- **Signs fit what they are** (user, 2026-12-07: "stop using that generic sign for everything ... its a banner why would
  there be a box with another box"): printed banners show printed letters on the banner's colour, the scoreboard and
  timer are LED, the event board is a whiteboard, distance markers are painted plates. The game's navy screen panel is
  only for real screens.

### 45.6 The sky [2026-12-07]
- The user's own sky and lighting (set by hand in Studio) are now the game's (LightingConfig): ClockTime 14, their
  skybox, bloom, atmosphere and colour grade. This replaces §44.1's late-afternoon look; the old values are kept in
  LightingConfig.Previous.
- **The new look (user, 2026-12-28, on before/after pictures: "New look"):** less purple in the light, clearer colours, more
  reflections on floors and metal, soft sunbeams under the rack hall's roof windows. The sky stays the user's. No glow
  (bloom 0), and white skin must keep its shape in the sun: check that after any change to the light. The look before it
  is kept in LightingConfig.BeforeNewLook.

### 45.7 Bigger buildings [BUILT 2026-12-07, Studio-checked by eye; E doors not re-pressed]
- User: "expand all of the buildings", then "Have every building Fit in their designated triangle area ... if the
  building is too big, it can slip into the open area zone, you dont need to expand the island ... if the building is
  bigger than its zone you can scale it down to fit, i just want the buildings to be big like the plaza or gym".
  The insides (far away) are much bigger than any wedge (W Chews' hall is 574 x 451), so true 1:1 shells would need an
  island twice the size; plan approved ("Yes, build it"): each approved outside scaled up evenly and brought forward
  into its paved wedge, insides unchanged, E still enters the real inside.
- Local Meet x2.25 (about 135 x 127, ridge ~74, front at r 190); W Chews x1.7 (about 136 x 73 x 46, front r 200);
  State Arena x1.25 (about 138 round, front r 190); Nationals x1.08 about its door (about 172 x 76; already the widest,
  coming forward would force it smaller). The Gym and the Community Center are walk-in and unchanged.

## 46. Joining a meet: MEET button, picker, join zones, Nationals queue (user, 2026-12-11; NOT BUILT)

Replaces signing up from the MEETS list (§29.10 "Five meets at once", §36.4, §39 sign-up parts). Pictures: `References/Meet Joining UI/`.

- **MEET button:** bigger than the other HUD buttons, in the MIDDLE of the bottom bar. The MEETS tab goes; LOCAL MEET leaves the TELEPORT screen.
- **Picker:** MEET opens a full-screen picker copied from `Picker_layout_reference.webp` (section title + subtitle, big rounded art cards with a glowing frame, a progress card beside them, red X). Cards use the user's art: Local & Regional, State, Nationals; Worlds and Sheffield come after release. Never the old boxy navy panels.
- **Local & Regional room:** 5 join zones (Meet 1-5), each with 8 chairs (the Local maximum). Over each zone: how full it is, its timer and the player list.
  - The first player in a zone is the HOST. The host can start with only themselves (solo with bots) and can kick players and invite friends. No player-limit setting.
  - **Standing counts (user, 2026-12-17: "Yes, Local too"):** walking into a zone counts a player in and walking out takes them out; nobody is sat down (the benches are scenery).
  - **INVITE (user, 2026-12-17):** opens a small list of every player in the server, each with INVITE; the invited player gets a small popup at the top left beside the coins (who, which meet, JOIN / X, 30 seconds). JOIN takes them straight into that zone (State: into the State arena's waiting area). The server checks the inviter is in the zone, the other player is free (not lifting or at another meet), and the zone hasn't started, reset or filled since. A player who hasn't qualified for State can't be invited to the State zone. A last line of the list still opens Roblox's own invite for friends not in the server.
  - If the host never presses start, the meet starts by itself when the zone's timer runs out.
  - Local and Regional meets always fill with bots. A random zone turns Regional each round (coloured zone + Regional sign).
  - Players sit in their zone's chairs until the start, then go into their meet hall.
  - A zone RESETS the moment its meet starts, so the next players can walk up and join without waiting. Many meets can run at once (even 40 solo meets).
- **Spectating:** a panel at the joining area lists every running meet (Meet 1..N, its players, a SPECTATE button). Spectate cards get their own pictures from the user.
- **State room:** one zone with 40 chairs; ladder-points qualification stays; starts on its timer; NO bots.
  - **In the State stadium (user, 2026-12-17: "It should be in the State stadium", "the waiting room should not be the same room as local or regionals its a whole different building"):** the zone stands on the State arena's floor in front of the main stand between meets (where the sign-up desk was; the desk is gone, the weigh-in booths stand either side): red floor, 5 rows of 4 benches (40 places) facing the zone's screen, which stands on the floor at the zone's far end (toward the platforms) FACING THE MAIN STAND, so a player arriving there sees it and the benches (user 2026-12-17: "you should be able to teleport or spawn and can still see their sign thing and chairs"; the camera turns to the floor on arrival). STANDING IN THE ZONE counts (user 2026-12-17: "instead of forcing players to sit, if they are in the zone they are counted as in"): walking in signs a qualified player up, walking out takes the name off; nobody is sat down. No host, START or KICK. 3 seconds before the State timer runs out the players in it are let go (still signed up) and the start makes them its lifters; the zone is cleared off the floor during the meet like the desk was. The waiting area is the only way onto the State list: the MEETS list's State row says "WALK INTO THE WAITING AREA" and its button is GO THERE (into the State arena), hidden while the player is in the arena (2026-12-18).
- **The Nationals split (built 2026-12-17, user picked "Nationals split"):** at each Nationals start the signed-up lifters are grouped by REGION (their country's continent: North America, South America, Europe, Africa, Asia, Oceania; Roblox gives the country). A region with fewer than 2 lifters joins one WORLD group with the other small regions (a WORLD group of 1 joins the biggest region). A group over 40 is split by GL points (their three Competition Numbers as a total at their bodyweight) into the fewest even servers, strongest together (60 in North America: two servers of 30). One Nationals server per group; each lifter goes to theirs. Each Nationals server shows where it is on its signs and in the welcome: its region now, or its city ("Dallas, United States") from one outside lookup of the server's own address once the game allows HTTP requests.
- **Rewards on the zone screens (user, 2026-12-17):** the picture tiles are only the ITEMS: the rare drop as a big "??", a DripStone square (placeholder until the DripStone item exists; "COMING SOON") and the title. Coins (finish, top 3, 9 for 9), ladder points and the medals / trophy are a LIST under them ("+500 coins", "+200 / 130 / 70 coins"). Local and Regional have NO trophies: "TOP 3 · MEDAL". A meet with a trophy (State, Nationals) lists "WINNER · TROPHY" with a glowing trophy icon and "2ND & 3RD · MEDAL".
- **Nationals:** a QUEUE button; a banner stays on screen while queued and the player is free to do anything. A fixed global schedule every 2 hours that starts by itself. Players are matched by GL points (made from their Competition Numbers) and by region. Shown as place names like other games ("Texas, United States"); Roblox only tells a game the player's COUNTRY, so a city can only be the server's location.
- **Picker cards (user, 2026-12-12):** no side progress cards; each level is one big art card with its one number on it (the State ladder points for Local, the next meet's countdown for State and Nationals).
- **Rewards while waiting (user, 2026-12-12):** players sitting in a zone waiting for their meet see that meet's rewards on the zone's screens.
- **Numbers picked (user, 2026-12-11):** a zone starts by itself 60 s after its first player sits; bots fill a Local/Regional meet to 4 lifters (as before); up to 12 meet halls exist at once, each built when its meet starts and removed when it ends (when all 12 are busy the zone shows when the next hall is free); Nationals matches by the player's country/continent and shows the Nationals server's own location ("Dallas, United States") from one outside location lookup when that server starts.

## 47. Daily login rewards and playtime rewards (user, 2026-12-19; BUILT, amounts PROVISIONAL)

From the user's two reference pictures (a 7-tile "Daily Rewards" grid with claimed / today / locked tiles and a wide day-7 tile; a "Rewards" panel with a DAILY LOGIN REWARDS row, a big CLAIM DAY button, a reset countdown and a PLAYTIME REWARDS row). The user's answers:

- **Rewards:** coins, gain boosts (the rare strongman's Stat Gain Boosters, into the Inventory), luck spins and gear crates (unopened, into the Inventory). **Never Competition Number** (§34.2, FINAL: login rewards and streaks give no CN).
- **The calendar goes up to 30 days**, and its rewards change every month (user: "many new rewards every month"). It is one table in `DailyRewardConfig` to swap.
- **Day 7 at release: a special singlet** (user: "a tung tung sahur singlet ... just for release"). **Decided 2026-12-19 (final):** the item is named **"TTT"**, and the singlet shows ONLY the design: no CENTRAL, no TTT, no other text or branding on it (user: "name it TTT, don't have any branding like central on the singlet or the name TTT on the singlet just the design"). The design is the Tung Tung Sahur picture the USER supplied (References/TTT Singlet/ttt_source_user.png, cropped around him, the background sign left out), printed ALL OVER the singlet like a printed hoodie (user: "the design all around like the whole thing recolored ... not like the chest singlet where it's just a black singlet with a photo"; then "the singlet straps and leg areas" must carry it too): him on the front, the scene behind him on the back, straps and legs included, only the thin trims plain. Claude does not draw or generate the character itself. (A plate-mascot design and a chest-only print were tried first and dropped.) **Not built yet.** Until it is, Day 7 gives a Singlet crate + 500 coins; once the item exists, a player who already owns it gets coins instead.
- **A missed day starts again at Day 1** (user: "Back to Day 1"). After the last day it starts again at Day 1. One claim per UTC day.
- **Playtime rewards, built now too:** 5 min, 10 min, 15 min, 30 min, 1 hour and 2 hours of play, each once a day. Claude's rule: playtime counts per UTC day, by the server's clock, so leaving and rejoining can't farm it.
- **Playtime = money multipliers, by meets, plus random rewards (user, 2026-12-19: "Let's have playtime just be a money multiplier", then "let's do it by meets and we can add random rewards as well, like luck spins, luck boost, coins, crates, etc").** Tiers: 5 min mystery (small), 10 min x1.25 coins next meet, 15 min mystery (small), 30 min x1.5 coins next 2 meets, 1 hour mystery (big), 2 hours x2 coins next 3 meets + mystery (big). [PROVISIONAL] sizes and odds in `DailyRewardConfig`.
  - A coin boost waits until used; a meet that pays you coins uses ONE meet of your BIGGEST boost and multiplies all that meet's coins (finish, placings, perfect, gym record bonus). Boosts never multiply each other and never touch strength, cheering coins or the reward screen's own coins.
  - Mystery rewards are rolled by the server from a listed pool (small: coins 75-150, 1 luck spin, x2 luck 15 min, small booster; big: coins 300-600, 2 spins, x2 luck 30 min, a random crate, big booster). Free, never bought or bet (Roblox's gambling rules); the tile lists what it can give.
  - The luck boost is the existing x2 luck boost (RankConfig.LuckBoost) for the minutes given.
- **Button:** a purple REWARDS button with a gift on the LEFT, under the coin counter, with a red "!" while something is ready.

Built 2026-12-19: saved data version 41 (`dailyRewards`), `DailyRewardService` (server checks every claim), `DailyRewardsMenu` (week row of 7 big tiles around today, a 30-dot month strip, CLAIM DAY n / COME BACK TOMORROW, the playtime row). The admin panel's SKIP ALL COOLDOWNS makes the next day and every playtime tier ready; its DAILY REWARD DAY box sets the day to claim.

[PROVISIONAL] amounts (Claude's draft, sized from a meet paying 500-1,000 coins and a crate costing 500): see `DailyRewardConfig.Calendar` and `.Playtime`.

## 48. People in the gym and the Gym Owner's Index (user, 2026-12-23; BUILT)

**The user's words:** "you can start building the other npcs, and put them in areas, put them in interactive areas like one npc can be in the sauna, areas like that just have them all in the gym, the gym owner can be in his office because he will have another interactive where players can ask about the index which is the index of stuff that tells players what everything is". And: "it is a good idea to do clothing as well because looks come first in these games".

**Rules (decided by the user):** every NPC is on a muscle body in real clothes for their job (§35.6), stands in an area of the gym that fits them, and is doing something there: never a standing row. The coaches keep their looks. The emote guy waits for his own new design.

**THE DAILY JOBS PAY STATS, NEVER COINS (user, 2026-12-30: "alot of these quest are just coins. make them just give stats, split them between competition number and technique stats"). BUILT:** every daily gym job gives one thing: Competition Number of one lift, or one technique stat. Every day about half the people pay the one and half the other, and they swap the next day. Sizes (Claude's): 0.35, 0.5 or 0.75 of a training day, through the same formula as a rack, so the closer to the records the less. Four jobs a day are about 7% more than a full day of racks and meets. The list and the person say the exact amount before you start. The gear quests of the anime characters pay what they paid. The accessories that gave "+3% coins from gym jobs" give +3% stats from every gym job.

**Who is where (Claude's picks; names made up, words Claude's draft, text only for now):**

**Their looks (user, 2026-12-23, after the first version: "they shouldnt just have basic hair, give them more to their character give them unique looks, like if its gonna be a girl why would they have a normal button up shirt"):** everyone has their own clothes, hair, and something that is only theirs. No shared polo; the women have their own clothes on a smaller body.

| Who | Where | What they do | Look |
|---|---|---|---|
| Riley | Front desk, on a low step | Types, waves | Raspberry track jacket, leggings, silver space buns, headset |
| Marlo | Cafe counter | Wipes the counter | Flat cap, round glasses, curled moustache, cream polo, green CENTRAL apron |
| Dez (member) | Cafe sofa | Drinks from a mug | Orange REST DAY hoodie, joggers, brown mullet, big headphones, sleepy face |
| Koa | Supplement bar | Shakes a shaker | Heavyweight in a red tank, tied-up dreads, beard, wrist wraps |
| Jules | Shop counter | Folds a towel | Green varsity jacket with pale sleeves, jeans, red hair in a bun |
| Pim (member) | Cardio room | Rides the third bike (players can't take that one) | Lime and violet cycling jersey, tights, big curly afro, freckles |
| Big Otis (member) | Dumbbell area | Curls two dumbbells | Black bandana, huge beard, grey tank, lever belt, wraps, knee sleeves |
| Bruno (member) | Sauna | Sits in the heat | Towel on his head, bushy moustache, tank, shorts, barefoot |
| Sunny (member) | Cold plunge | Shivers in the tub | Red bobble hat, long brown hair, teal and coral singlet |
| Noor | Massage room | Works on a guest's legs | Teal scrubs with a stethoscope, ginger bun, cat-eye glasses |
| A guest | Massage table | Lies face down (no talk) | Purple tank, shorts, black man bun |
| Wren | Spa desk, on a low step | Folds a towel | Sage spa wrap with a clay sash, blonde braids, a pink lily |
| Milo (new, 2026-12-26) | Media Room | Records a show at the microphone | Mustard top, brown hair, headphones |
| Tess (new, 2026-12-26) | Classroom | Writes in a notebook, stops to think | Mint tank, purple leggings, two afro puffs with braids |
| Ryo (Ichigo) | THE DOJO (the old Spare Room) | Cuts a straw roll with his great blade | His own set look |
| Haruki (Naruto) and two copies | Warm-up room | Punch rope-bound posts | His own set look |
| Sun Wukong | W Chews, by the red carpet | Eats on his cloud, three towers of bowls | His own set look |
| Brunhild | The strongman beach (user, 2026-12-28: "place her in the strongmen section like i said make her doing something") | Lifts her stone off the sand and holds it over her head on one hand, bored | Rose training dress |

**Spread out and busy (user, 2026-12-26; BUILT, the user has not tested it):** "You can keep NPCS inside the gym, just dont have them overlapping ... Where there are multiple rooms without any npcs, you can also start filling in rooms with stuff that the npcs can be doing, like how sun wukong is eating at the cafe, i like that he looks interactive, do that with the other npcs." And: "i dont want our main gym to be loaded with npcs"; they may be in rooms, the Kitchen, W Chews and the plaza; Sun Wukong belongs in W Chews. So: one person or one group per spot, never crowded, each doing something that fits the place.

- **Talking:** "Talk" (E) opens the coaches' dialogue: a greeting, then work first when there is some, their questions, "Bye." (three answers at most).
- **JOBS (user, 2026-12-23: "give them random quest for the lifter that improves their gains or gives them coins, or gives them stuff like a cooking cooldown skip"):** everyone who talks has three jobs of their own; each UTC day a player gets one of the three from each person, at random. "Need a hand?" shows the job and what it pays, "I'm on it!" takes it. A yellow **!** over a person: they have a job. A green **?**: go there to be paid. The job is on the quest list with how far it is.
  - Kinds: train for a few minutes, a cardio machine, spend a minute in a room, bring something to another person (who pays), good lifts in meets, start a cook.
  - Pays [PROVISIONAL]: 1,000 to 2,500 coins, luck spins, a small Stat Gain Booster (15% more from meets and racks, **2 hours** since 2026-12-28; 10 minutes was shorter than one meet), or one meet of x1.25 coins. **Never a cook skip** (user, 2026-12-28: "cook skip might be too much for this daily quest. players can just forever get a 24hour buff if they keep doing the quest reset"): Marlo pays 2,500 coins instead, and cook skips come only from the battle pass.
  - Limits [PROVISIONAL]: 2 at a time, 4 paid a day. A job taken stays until it is done, also over the day change.
  - They never pay strength: that stays with training, meets and the coaches' daily job (§ quests).
  - **What a good lift or miss at a gym rack looks like (user, 2026-12-28):** a practice lift ends with the lifter's own celebration, or their set's own miss, and their set's theme plays quietly for the people near them, so others see and hear the workout. A yell every few reps while training.
  - **Cook skip:** finishes the food that is cooking now. Tell the Chef to skip the wait. The boost still lasts the full cook's hours.
- **Clothes** are garments, not paint, one mesh per outfit. They could become clothes for players later (not decided).
- **The Index:** the Gym Owner's "Ask about the Index" in his office. "Show me the Index." opens it, "Where do I start?" opens its first page. Ten pages (START HERE, the lifts, strength, meets, ranks, gear, coaches, food and luck, inside the gym, outside the gym); each entry says what a thing is, its numbers and where to find it. **Only things that are live are in it**, and the numbers come from the game's own settings. When a feature goes live or changes, `IndexConfig` changes with it. It opens only from the Gym Owner: no button of its own on the screen.

**Open:** voices for these people (ask the user how they should talk first; no whispering); the emote guy's new design; quests that belong to a set of gear (the user's idea for the anime sets, §40.3).

## 49. The QUESTS button, and how a character's set is earned (user, 2026-12-24; BUILT, live in version 2355)

**The user's words:** "I want to add a quest button to the left to store all of the quest for players"; "I want it where you need the whole set for that character in order to get the anime accessories"; "Whole set I mean everything rollable like, we made the anime set and everything should be rollable like the walk out entrance all of that, once a player unlocks everything then he gets the quest line to unlock stuff like knee sleeves belt wrist wraps singlet"; "Anything that has sets will be classified as legendary, so all of our current legendaries will become epics and legendaries will be the stuff that can give you a part of a quest".

**Decided:**
1. **A character's walk-out, celebration and fail are won at Hype Man's spin.** Quests no longer give moves.
2. **Own all three and that character's quest line opens.** It gives the knee sleeves, wrist wraps, belt, singlet, accessories and outfit. Before that they tell you what is missing. Quests already taken stay taken.
3. **Legendary means "part of a set", nothing else.** All nine character moves are Legendary. The seven Legendary celebrations and the walk-out WAR CRY are Epic now (they keep their cinematics). The Lava set in the crates is a set, so it stays Legendary (it has no quest). Player titles keep their colours: they are not rolled.
4. **Ryo's quests are hard and take time.** The user's amounts, 2026-12-24 ("knee sleeves quest go 3/3 on squat 5 times at a meet, same thing for bench for wrist wraps same thing for belt on deadlift, for singlet go 9/9 at a meet 3 times"). BUILT, live in version 2362:
   **CHANGED BY THE USER, 2026-12-28, for the four characters in the game (this replaces the counts and weights above):** "once a player starts a anime character quest, all they have to do is do the 3 state champion ships 1 national championship, then they gotta go 3/3 on squat to get the sleeves, 3/3 on deadlift to get belt etc etc. and make up something for the accessories"; "9/9 for 3 meets"; "2nd attempt has to be atleast 105%". Seven quests, one at a time: (1) finish 3 State Championships (any place, with a total); (2) finish Nationals once; (3) 3 for 3 on squat in one meet: knee sleeves; (4) 3 for 3 on bench: wrist wraps; (5) 3 for 3 on deadlift: belt; (6) 9 for 9 in 3 meets: singlet; (7) accessories, made up by Claude: Haruki Senpu 20 minutes of cardio, Sun Wukong 5 cooks with the chef, Ryo Tachi 20 minutes in the sauna, Brunhild 20 minutes of deadlift training. The 2nd AND 3rd attempts must be 105% of the lifter's max or more. Quests 1 and 2 give no gear: 10,000 and 25,000 coins, a small flask, and 3 luck spins for the second [PROVISIONAL]. "3 for 3" is asked in ONE meet per lift because the user gave no number (`GymQuestConfig.CleanMeets`). Old saves: a line already begun skips the two new quests. NOTE: a Nationals spot takes 10 top-3 places at State (§36.4), so quest 2 is by far the longest.
   1. 3 for 3 on squat in 5 meets: knee sleeves.
   2. 3 for 3 on bench in 5 meets: wrist wraps.
   3. 3 for 3 on deadlift in 5 meets: belt.
   4. 9 for 9 in 3 meets: singlet.
   5. After the gear, away from the meets (the user: "you can make up a quest maby something outside meets ... something simple"): 10 minutes in the sauna, all at once or not: the Last Eclipse outfit, the Bound Face Wrap and the Oath Badge. The sauna and the 10 minutes are Claude's choice [PROVISIONAL].
   **Lowest weight (the user: "the 2nd attempt has to be 100%, 3rd can be 105%"):** for quests 1 to 4 the second attempt must be at least 100% of the Competition Number the lifter came in with and the third at least 105%, rounded down to the weight step like the game's own buttons. The first may be anything. While choosing a weight, the meet screen says so if the weight is too light for the quest.
   One quest at a time, so at least 18 meets, not in a row. A meet counts when it is over with a total, against people or computer lifters; a Mock Meet doesn't count.
5. **A character's gear is the second best in the game** (the user: "the anime quest gear should be like a second best gear under the equipped suits and shirts"). Each piece of the four characters' sets gives +5 technique and +12% training (a crate's Legendary, the Lava set too: +4 and +10%). A suit or bench shirt stays +15 on its own lift. All four pieces with the set's +2: +17 on every lift (Lava +14); a suit with a set's belt and sleeves: +25 on its lift. The +5 is Claude's number [PROVISIONAL].
6. **The rewards are a mystery until earned (user, 2026-12-24: "make the anime gear set stuff more mysterious like add substance to the quest where it makes players curious on what this quest is going to give, let them know its worth it"). [BUILT, live in version 2365]** Each quest of a set has a name of its own and a clue. The board shows only a dark shape with "?" and one line on why it is worth it (no crate is this strong). Asked "What will I get?", the person answers with a clue, never the item. Its real name and picture show the moment it is earned. The Index gives nothing away either. What to DO, the counts and the weight rule are always plain.
7. **The Gold Gale set, Haruki Senpu (Naruto) (user, 2026-12-24). [BUILT, NOT PUBLISHED]** The user asked for the ninja in Naruto's colours, with copies of the lifter that load the bar and go up in smoke, and approved the plan in `References/Haruki Senpu (Naruto) Study.md`. His gear is **the chakra cloak**: "do the Naruto 9tail chakra cloak instead, it's like an orange aura" and "I want it to be its own thing just happen to be shaped like a singlet, so it's like a cloak singlet". So: a glowing orange layer with flames for edges, black wind lines of our own, an orange aura round the whole lifter, and no bands, stripes or hems. His quests follow Ryo's (points 2, 4, 5 and 6).

**One theme song per set, and short celebrations (user, 2026-12-25, after testing Sun Wukong). [BUILT, NOT PUBLISHED]** "If a set has a theme song, lets just keep the theme song playing because it going off and on is weird and annoying." The theme starts with the walk-out and plays without a break through the lift, the celebration or the miss, and the way off; it is only a little quieter while the bar is lifted [PROVISIONAL] so the commands are heard. Sun Wukong's celebration: "just have it where he does his final yell, then instant transmissions out": one shout, about 5 seconds, then gone in a blink (it was 15 seconds with three shouts, and a ride round the hall on his cloud).

**Auras, misses and exits of the sets (user, 2026-12-25). [BUILT, NOT PUBLISHED]**
- "If a character has aura, lets make it more visible": every set's aura goes round the whole outline, from the feet to over the head, taller and nearly solid. Sun Wukong's is gold going crimson [PROVISIONAL colours], so it is not Haruki's orange.
- **Sun Wukong's miss:** "just have it where the basic fail animation does not play, and the big rock just falls on him ... less camera cuts ... it would also be funny if the spotters are smushed." The bar stops, the mountain comes down on him, the bar and the spotters, it bursts on one scream, and the spotters are flat. His stamps on the way off make them spring up again (Claude's detail). One shot, no walk.
- **Haruki Senpu (Naruto)'s cloak:** "it's not like a aura or a cloak, its just still the color orange, have it like an actual animated chakra cloak". The black lines and paper-like points are gone; gold light runs over the gear and a cloak of streaming flame hangs from the shoulders and hips and swings as he moves. Only the ring on the belly and the gust on the back are left of the marks. This replaces "black wind lines" and "flames for edges" in point 7 above.
- **Haruki Senpu (Naruto)'s aura and cape (user, 2026-12-31, replaces any cape and big flames above):** "i dont think naruto needs this much aura around him, thats sun wukongs aura ... i dont know what this cape thing is it doesnt fit his body". A thin ragged shell of flame close round the whole body, like his first chakra cloak; no cape. The moving light on the gear stays ("i like it") and never turns off while the set is worn.
- **Sun Wukong (Goku)'s miss (user, 2026-12-31):** the bench and rack stay in the picture when the stone falls, on every lift.
- **His miss:** "he does a awkward walk back then does his failure animation, lets not have any awkward moments". As the bar wins he goes up in smoke and comes out in front, going down on his knees at once: no walk.
- **His celebration** is 4.9 seconds (was 9.4). **His exit after a good lift:** "just have it where he walks back to the door on the shoulders of the clones": carried the real way back to the door, no smoke and no cut; there the copies burst and the last steps are his own.

**Three men, three women (user, 2026-12-25):** "Let's do a female anime characters let's do 3 of them, so we have 3 boy bundles 3 girl bundles". The men: Ryo Tachi (Ichigo), Haruki Senpu (Naruto), Sun Wukong. The women: girly, each with a big feat; Claude proposes originals of our own instead of an Erza copy (user, same day: "let's do Ezra, we might just have to make original characters make it girly, anime girls don't really have feats"). The first is **Brunhild**, from the 800-year-old legend, approved 2026-12-25 (`References/Brunhild Study.md`); the other two are not picked yet. **Her gear changes for each lift** (user, 2026-12-25: "make it where the gear changes modes. Like one default mode, then a mode for squat, then bench, then deadlift. fits the character as well"): the four dresses named at the end of this paragraph. **Every set has shapes of its own, never an earlier set's in new colors** (user, 2026-12-25, on her first gear: "this just looks like a recolor of the sun wukong."). **Details are part of the garment, never pieces attached on top of it, and the women's sets must be pretty to girls** (user, 2026-12-25, on her second gear: "it just looks like its glued on", "these sets are not even pretty for a female audience"; the pearl look is dropped). It changes by itself when she takes the bar, a ring of fire runs up her body, and the default is back about 2 seconds after the lift. Looks only: no lift is easier in any mode. [BUILT, NOT PUBLISHED; nothing pays the set yet] After them the user wants a loading screen, a tutorial, the battle pass finished and the plate weight skins. Approved 2026-12-25 ("Build them"): Brunhild wears four dresses that change by themselves, Rose Queen every day, Crystal Princess for the squat, Winter Aurora for the bench, Swan Maiden for the deadlift (`art/ui/women/brunhild_outfits_03.png`). [ALL FOUR BUILT, NOT PUBLISHED] The change itself must match her (user, 2026-12-25: "make sure you make the changing modes for the gear to match the character"): inside the ring of fire each dress brings something of its own, rose petals, crystal splinters, snow or swan feathers, with its own sound [the choice of what flies is Claude's, PROVISIONAL]. **A set's belt matches the set** (user, 2026-12-25, on plain black belts on Brunhild and Sun Wukong: "Yes, theme them"): always the same 10 mm lever belt in shape, size, place and CENTRAL badge, but in the set's own leather and metal; Brunhild's changes with her dress. [BUILT, approved in pictures ("Looks good", 2026-12-25), NOT PUBLISHED]

**Brunhild's scenes (user approved the plan with "Build them", 2026-12-25; details in `References/Brunhild Study.md`):** walk-out THROUGH THE FIRE (she walks out of a gate of fire, four worn-out spotters drag her giant shield after her); an aura AROUND HER (user: "now its just a long flat aura on the floor, it should be around the character"): strands of light streaming up behind her outline from her feet to over her head, ribbons racing round her, a small whirl at her feet and a shape that bursts out of it, by the dress a rose, crystal, snowflake or wheel of feathers; it never lies over her and stays low when she lies on the bench, with white swan feathers falling from above (the user turned a ring of flame down the same day: "its just a calm effect not a vfx aura"); a celebration of about 5 seconds with one shout, a proud battle cry (user's pick, 2026-12-25; four spotters can barely carry her stone, changed by the user from the legend's twelve; she catches it on one hand); the spotters do not vanish afterwards (user 2026-12-25: "the spotters shoudnt disappear, they should like try to walk it out", "it should be like a background thing", "it shoudnt increase or decrease the celebrations ... The character needs to be going back while the spotters are trying to lift it away"): while she walks back at once, they stagger off behind her with the stone, drop it, and run back to their places, with no camera of their own and no added time; a calm exit with a tied-up spotter over her shoulder (built 2026-12-26: no camera of its own, no added time; the other three carry the stone out; he is set down in the warm-up room, still tied); a miss in one shot (built 2026-12-26, user: "Yes, build her miss": the fire goes out, the dress crumbles to a plain singlet, a yawn and an enchanted sleep, still frowning, carried out on her shield by four spotters; in the warm-up room she wakes and her dress is back; no ordinary fail before it, no walk); one theme song that never stops from the walk-out to the exit.

**Brunhild's quests and powers (built 2026-12-26 after "Finish Brunhild"; same rules as the other character sets):** her three moves come from the spin at Hype Man and open her quests at her spot in the plaza: 3 for 3 on the squat in 5 meets (knee sleeves), on the bench in 5 (wrist wraps), on the deadlift in 5 (belt), 9 for 9 in 3 meets (singlet), 10 minutes of cardio (crown, +15 technique on the squat). Every other number is the shared one for a character's set. Her powers after a rep (crystals, northern lights, swan feathers) are looks only.

**Claude's details [PROVISIONAL]:** a character's move is never won twice; once every one of a kind is owned, a Legendary roll lands on the next rarity down, and the card's odds say so. Characters who are not in the gym (Halden) are not in the spin. Replaces the 2026-12-24 morning rule that the jobs gave the moves (§40.3 notes, `References/Anime Sets Work Order.md`).

**The sure Legendary (user, 2026-12-24: "Yea add pity at 250 spins"; BUILT):** the 250th spin of one kind without a Legendary is one for certain. Walk-outs, celebrations and fails each have their own count (Claude's choice), saved with the player (save version 44, `spinPity`); a Legendary sets it back to 250; a refused spin doesn't count; it stops when there is none left to win. The card shows the count, and the odds line says 100% on the sure spin. Emotes have no Legendary, so no count.

**The numbers:** Legendary is 1% a spin, three kinds, two characters in each kind. About **410 spins** on average for all three of Ryo's, up to about 205,000 coins before the coins back for doubles (a Local meet pays 500 to 1,000). At the very worst 1,500 spins: two waits of 250 for each move, because the first Legendary can be the other character's.

**The screen:** a blue QUESTS button under REWARDS, a green number on it when something is ready to hand in. A clipboard with three pages: MY QUESTS (taken now, how far, where to go), TODAY (the coaches' and the gym people's quests, reward and room), GEAR SETS (each character: the three moves, then the quest line, each reward a dark shape until it is earned). It hides during lifts, meets and talks. It only shows; quests are still taken and paid by talking to the person.

## 50. Bigger numbers, the same pace (user, 2026-12-24) [LIVE since version 2373]

The user: "I just wanted the numbers to look more important but keep the progress map the same", and "Yea let's just do that" to Claude's plan: every coin number times ten. (It replaced a coin buff, never published, that would have made gear come about twice as fast.)

| Coins | Before | Now |
|---|---|---|
| Finishing a Local meet (x2 / x3 / x5 as before) | 500 | 5,000 |
| 9/9; place 1 / 2 / 3; gym record | 200; 200 / 130 / 70; 100 | 2,000; 2,000 / 1,300 / 700; 1,000 |
| A good lift over the limit | 50, +25 a step | 500, +250 a step |
| A crate or a spin; a duplicate back | 500; 250 | 5,000; 2,500 |
| A lift coach | 28,000 | 280,000 |
| A steak; a meet meal | 25; 50 | 250; 500 |
| Gym jobs that pay coins | 100 to 200 | 1,000 to 2,000 |
| Daily rewards, day 1 / day 30 | 150 / 2,000 | 1,500 / 20,000 |
| Reaching a rank | 50, +10 a rank | 500, +100 a rank |

The strongman's boosters, scrap, mystery gifts and cheering are times ten too, and so are the **coins players already have** (once, save version 46). Every coin amount written earlier in this document is the old one: read it times ten. **The rule: never change a payout without its prices, or the other way round.**

**Technique is shown in one bigger unit everywhere** (ten times the real number): gear (Common +10, a character's gear +50, a suit +150), the Stats page and the racks (a new lifter 100, the top just under 1,000). The real strength of everything is unchanged; the tables in §35.12 and §49 give the real numbers. Competition Numbers stay in real kilograms.

**The pace it keeps** (the user's own targets: a dedicated player breaks records in about 2 months, §40.1; a daily player reaches the top rank in about 3 months, §41.2). Checked 2026-12-24 with the live formulas, 59 and 83 kg: record-level strength on about day 60 training fully, meets every day, a coach and a 30% food boost; day 84 without the boosts; day 125 meets only; day 250 training only.

## 51. The loading screen (user, 2026-12-26) [LIVE]

The user: "For the loading screen i think we need to actually make our thumbnail first", then, with the six thumbnails final, "Yes, loading screen next".

**Claude's details [PROVISIONAL]:**
- The six thumbnails full screen, one at a time in a random order, drifting slowly and fading into each other.
- The loading bar is our own barbell, used like a loading circle. **DECIDED (user, 2026-12-26):** "the bar keeps adding reds, n then resets back to no reds, like the normal rotating loading circle but for the barbell, no noises", and "make it smooth, not choppy as well". So: red plates slide on in pairs, eight a side, then all slide off, over and over; no kilos, no sound. (Replaces the first bar, which filled as the game loaded.)
- One short tip at a time. Tips only say what is true in the game now (same facts as the Index).
- It stays until the lifter is dressed and standing there: at least 3.5 seconds, PLAY NOW after 15, never longer than 45. Nothing opens under it; Daily Rewards comes about 8 seconds after it is gone.

## 52. The opening: the dream and the first day (user, 2026-12-26) [LIVE since version 2737, 2026-12-27]

**CHANGED 2027-01-01, §68:** the dream stays; the list of steps after it is now one step (the first meet) and tips that come up while playing. The table below is the OLD order; its lessons and gifts are still used.

**DECIDED by the user:** "I want players to immediately be put into a high energy meet, with the gym owner telling him what to do", as "a cutscene cinematic tutorial" ("i dont want it to be so simple i want them excited"). The player is their own future self, at Nationals, the Gym Owner hyped and yelling over the crowd. Then "once there screen flashes i want them to wake up like they were dreaming, i want the character to urgently get up and then the next screen is them infront the gym then for the rest of the gameplay they should play normally then stuff just pops up letting them know what to do". Part one teaches the minigames; part two is "just them playing the game and understanding everything about it like to join a meet, stats, unboxing, cooking". "the game should be very generous at the beginning where the gym owners gives them a lot of free stuff".

**The dream.** One squat, one bench, one deadlift with the real minigames, on their future body (105 kg class, fully trained, gold singlet). The screen shows 400, 280 and 420 kg; the game underneath is as hard as their real first weight. Then champion, a white flash, waking up late in bed, out of the door, in front of the gym. SKIP is always there, and asks first: a warning sound and every reward still to be won, added up; KEEP GOING or SKIP ANYWAY (user 2026-12-27). Skipping the dream costs no reward, and it says so.

**The dream's lifts (user's test, 2026-12-26):** "Squat and bench in normal gear with big normal celebrations, then he transforms into Sun Wukong for the last deadlift" (so it shows what a player can become). "You need to make the lifts more exciting you need to add insane celebrations".

**The first day EXPLAINS (user's test, 2026-12-26):** "this tutorial was very boring and confusing", "this is a tutorial should be clarification not forcing the lifter to just do what you say". The Gym Owner's voice: "Hyped and friendly", clear enough to follow. Besides the small card with an arrow, he explains each thing in short pages with NEXT, a gold box round what he means, and says why he gives every gift.

| Step | What he explains | The gift [PROVISIONAL amounts] |
|---|---|---|
| The dream | the three minigames | 2,000 coins |
| Train at a rack | training raises your numbers; the three kinds of training | 1,000 coins |
| Look at your stats | the three lifts, the total, technique, THE GOAL (total, ranks, State, Nationals) | 1,000 coins |
| Open a crate | why gear matters; rarities | the crate (Belt Crate) is free |
| Meet the chef at W Chews | a scene: the Gym Owner introduces the chef; meet meals = more stats from meets, steaks = more stats from racks; how cooking works | - |
| Eat a meet meal | what each food raises, and by how much | 25 meet meals and 25 steaks, free |
| Lift a Local meet | the attempts, the weight, the suggestions, make or miss, the lights, what a meet pays, **meets raise your numbers the most**, gym records | 2,000 coins |
| Take a job from somebody with a ! | talk, do it, go back, get paid | 5,000 coins and 3 spins |

**The food comes BEFORE the first meet (user, 2026-12-28):** "the first thing you get is steaks, which only gives you a boost in stats from the training rack, which players would want to keep playing meets for stats, so we need to fix that"; "give players both 25 steaks and 25 meet meals ... make sure players know they are getting a lot of stats from the meets". (Was: meet, chef, eat a steak.)

**The first meet is ALONE (user, 2026-12-26):** "make sure the lifters first meet is alone so you can explain these records, and bonuses". Stepping on any Local floor starts it at once in a hall of its own: no other lifters, no computer lifters, no clock while choosing. It pays as a solo meet does (no titles, gym records or rare drops).

**Also decided in that test:** spotters have the muscle bodies, not cartoon ones; Sun Wukong sits at a table in W Chews; the player leaves the bedroom through the door; wrist wraps look like wraps. **MUSIC** ("we definitely need more music", "You make it now"): a song for the gym, the plaza, W Chews and the meets (MusicConfig), quiet under voices and lifts, silent in cutscenes, with an on/off button beside the coins that is remembered.

**Second test (user, 2026-12-26), decided and built:**
- **Never silence:** "why would it be just silence while the lifter lifts, also there needs to be music after they lift it cant just be a silence anytime". The meets' song plays through the dream, every lift and after it (louder than before, under the voices only quieter); a set's own song takes over without a gap; the lobby's song is already on while the player wakes up. This replaces "silent in cutscenes" above for the dream.
- **The gym's music is chill** ("i also dont like the gym music change that, to something chill"): two slow tracks, GymChill and GymNight.
- **The referee has a voice** for every command: SQUAT, RACK, START, PRESS, RACK, DOWN (deadlift: only DOWN), in the dream, Mock Meets and every meet.
- **The Golden King does not fly in** for the dream's deadlift ("your already at the bar, so no point in flying"). His giant ape stands in front of the stage's wall, whole.
- **The steak page** shows what 0, 25 and 250 steaks do to training, as three bars.
- **Walking is faster:** 22 studs a second (it was 16; MovementConfig) [PROVISIONAL number].
- **The Gym Owner is in his office** on the main hall's left side. "Can you tell me more?" opens the Index, which "needs to have EVERYTHING USEFUL"; also "How do I get to Nationals?". New Index pages: ROAD TO NATIONALS and STUCK? READ THIS. The first day's last step is visiting him (1,000 coins).
- **Brunhild lifts at the strongman beach** (user, 2026-12-28; before that inside the Community Center).
- **The coach says the teaching pages out loud** ("tutorial has a lot of reading, so add a voice from the coach"): every page is spoken in the Gym Owner's voice, hyped and friendly, with the music quieter under him.

**Third test (user, 2026-12-26), decided and built 2026-12-27:**
- **A new player has the beginner's body** ("make sure this is not the beginner body its too strong looking").
- **BURNT OUT instead of explaining "CN today"** ("I changed my mind"): the first time a lift reaches the day's limit, the
  coach says the lifter is burnt out on it for today, and suggests training single stats at the training racks, or meets for
  more money. Once per player.
- **The meet's weight pages** explain the numbers.
- **The first crate shows a legendary as "???"** with its real odds. (It does not promise one.)
- **The Gym Owner sits behind a big desk with his legs up**; the coaches' rooms each have something going on ("they cant
  just be boring").
- **Songs rotate**: four in the gym, three in the plaza, two in W Chews, three in the meets (MusicConfig.Places).

**Claude's details [PROVISIONAL]:**
- Only brand-new players get it. (A miss in the dream used to be lifted once more and then went on anyway; since 2026-12-27 it must be made, see "Fourth test".)
- The step is saved: leaving and coming back carries on. The server pays each gift once.
- No other window opens by itself during the first day (Daily Rewards keeps its "!").
- The gifts are given by the server, never asked for by the player's own game.
- Admin panel: REPLAY TUTORIAL.

**Fourth test (user and friends, 2026-12-27), decided and built [LIVE since version 2752]:**
- **The dream's lifts must be made** ("make sure the user has to actually complete the lift before moving on"): a miss is
  tried again, with a tip, and gets easier each time.
- **The first crate's gold ??? only flashes by** ("it is supposed to just flash by not be in there face").
- **Leaving the rack is clear** ("people get confused when they are told to start a meet, but they have to click stop
  training at the rack"): the card says to press STOP TRAINING first and points at it; MEET and TELEPORT also free them.
- **A path of arrows on the floor** ("change the arrow thing to a path thing", then "that paths ugly make it arrows not just
  a big square"): separate golden arrows lead to each place, with no strip under them and no light at the end. The
  small arrow stays only for buttons on the screen.

## 53. Lifting with a friend: the INVITE button and its bonus (user, 2026-12-27) [published in version 2771, 2026-12-28]

- **An INVITE button on the main screen** (user: yes to "an INVITE FRIENDS button with a small bonus for playing together"),
  in green under REWARDS and QUESTS. It opens Roblox's own invite window. **No tag on it and no big card** (user, 2026-12-28:
  "remove the yellow thing", "i dont like the big green screen thing"): once pressed, one small line by the button says YOU GET
  10% MORE COINS FROM MEETS WITH THEM! ("once players click invite have it tell them your getting 10% more coins with them").
- **The bonus: +10% coins from meets while a Roblox friend is in the same server** [PROVISIONAL, Claude's number]. The same
  with one friend or five. It comes on top of a coin boost. It counts when the coins are paid.
- **Coins only.** Training gains and strength are never changed by it ("numbers LOOK big, the pace never moves").
- **Nothing for sending an invite**, only for really lifting together, so nobody gains by spamming friends.
- The server decides who is a friend (it asks Roblox) and what is paid. Nothing about it is saved.
- The number is `FriendBonusConfig.CoinShare`.

## 54. The first update after release: everything put off for it (gathered 2026-12-28)

The user, 2026-12-28: "im focused on releasing the game right now and i want blacksmith to be apart of the first update, which
should have a big list of things i told you about". Nothing here is started, not even as a design, before the user says so. This
is only the list; each idea's own section holds the details.

**Named by the user for the first update, or for right after release**
1. **The blacksmith** (§35.13): curses on normal crate gear. One lift gets harder, the good side is bigger. "The first update".
2. **The bigger map** (References/Campus Layout): gaps between all buildings, a pretty big Central Plaza with more leaderboards
   (most donated, most meets, most wins) and statues of the top players.
3. **The Trading Center**: trade, ask questions, hang out. Reselling boosters (§45.3) waits for it. Trading needs its own design.
4. **Worlds and Sheffield**: the user moves the map "once we start building worlds, and sheffield". Nationals' class winners
   already get a saved Worlds spot (§39).
5. **Watching Nationals from a server list** (§39): others join a Nationals only to watch and cheer; the list shows each
   server's name, region, players and "Kg Total".
6. **Two more girls' sets**, so there are three boys' and three girls' sets (Brunhild is the first); then original characters.

**Named by the user for "later", no date**
7. **Crates by stat** (§35.12): a Competitor Crate (technique) and a Strength Crate (training speed). Rarity you can see:
   Epics with skins of their own, Legendaries with effects. The user: "I need a lot more skin ideas".
8. **Skin crates for the rare suits** (§35.12): change only a suit's look, never its stats. Wait for skin ideas too.
9. **Bench shirt setup**: the arms stay out in front until they grip the bar.
10. **Bigger bodies past 120 kg**: "even more fatter, bigger, wider" (§38).
11. **The emote guy**: his own design "when its time".
12. **More to do after about 3 months of play** (§41): ranks above Strength God, decided by how people really play.
13. **Fart or throw-up fails**: only an idea. It would change the answers in Roblox's rating questionnaire ("crude humor").

**Decided, not built, waiting for something**
14. **DripStone** (§35.12): one piece's stats on another piece's look. Belongs with the blacksmith: both change gear.
15. **The Titan Pass** (§45.4): +50% gains for good, a Robux game pass the user has to make.
16. **Robux: SPIN NOW, the extra kitchen pans, a paid daily reset, buying a season crate directly.** Prices are open.

**Added by the user on 2026-12-28 (nothing built; the numbers are Claude's PROPOSAL, not approved)**
17. **More Legendary sets that are not equally good**, each with its own cutscene: "maby some legendaries are worst then other
    legendaries because i dont want players to get one legendary and want to stop rolling". Proposal, a full set's technique on a
    lift (Lava today: +14 on every lift): a coin set (+11 and more coins from meets), one set for each lift (+18 on its own lift,
    +9 on the other two), and one best set (+18 on every lift, several times rarer). The numbers stand on the card, never hidden.
18. **Crates only from meets** ("exclusive crates that you get from state, nationals, Worlds"): a State Crate, a Nationals Crate and,
    with Worlds, a Worlds Crate, each with a set of its own that is in no other crate. Proposal: winning the class always gives one,
    anybody else who finishes has a chance; never sold for Robux.
19. **Clothes and pants** ("we also need to add cloths and pants"): after the free basics (§38.8): hoodie, sweatpants, cargo pants,
    jeans, bought with coins, looks only. They need fitting to every body size, like the shirts did.

**Claude's suggested order** (a suggestion, not decided): 1 with 14 first (small, uses crates people already have, no map move),
then 6 one at a time, then 2 + 3 + 4 together as the second, big update, because moving the map, trading and new venues are the
risky ones and the map should move only once.

## 55. Playing with a controller, and on a console (user, 2026-12-28) [LIVE since version 2853]

User: "for the squat you use a button, for bench you use button, or we can do two buttons, or joystick, and for the deadlift game we can do like a rythym thing where ... the screen puts a u press a b press b joystick up joystick up".

| Lift | On a controller |
|---|---|
| Squat | A or the right trigger lifts the white bar |
| Bench | A, the right trigger, or both in turn for speed; hold either when it says HOLD |
| Deadlift | press the buttons the row shows: A, B, X, Y, or an arrow with a stick or the D-pad |
| The timing check at the end | A or the right trigger |

- The deadlift's buttons only replace the letters on the screen: the server checks the same letters, with the same difficulty and speed as on a keyboard. A group uses two or three different buttons, in short runs.
- Every screen: the main button is highlighted in yellow, the stick or D-pad moves, A presses, B goes back. With no screen open, Y goes up to the menu bar. B also presses a scene's SKIP and ends a talk. In the tutorial the highlight goes to the button the arrow points at.
- LEAVE a meet is never on B: one slip would end the meet. The View button (shown on LEAVE and EXIT) highlights it, A presses.
- In the weight panel LB and RB change the weight.
- On a TV the screens and the floating button tiles are up to 1.3x bigger. Computers and phones keep their sizes.
- Every new screen with its own close button must tell `Gamepad.onBack` what B does.

## 56. What friends found in their first games (user, 2026-12-28) [LIVE since version 2894]

- **The tutorial.** It never disappears and never skips a step by itself: only pressing SKIP skips. Leaving a meet, rejoining or teleporting leaves the step where it was. The free steaks and meet meals wait until they are really taken. Nobody goes in before their own body, the Gym Owner and the clothes are loaded. The wake-up is short, and the lifter is seen getting up and running out of the door.
- **People in the gym.** A tap or click finishes a line and goes to the next; the talk closes after the last one. Nobody moves from place to place in view.
- **Never stuck, never bare.** Every teleport waits for the floor to load and puts the player back on it if they fall; clothes that go missing are put back at once.
- **Others see and hear your training.** A yell every few reps; a practice lift ends with the lifter's own celebration or their set's miss; the set's theme plays quietly for people near by.
- **Heavier is harder** ("the more experience a player is the higher the skill ceiling is ... Which makes them NEED gear"): from 25% of the class record a lift's games get harder, evenly up to +18 points of 100 at the record, and up to 20 less of the lifter's effective technique, about what a whole set of gear gives back (`HeavyBar`; a 100% attempt is 65). The choice screen's hardness bars show it. [PROVISIONAL numbers]
- **Going over your number is a real gamble** ("everyone is maxxing out their numbers like doing 150% easy"): a new lifter's help is whole only up to 100% of their number and gone at 140% (`NewLifterHelp`), and past 125% everybody's technique counts for less and less, down to 40% of it at 150% (`HeavyBar`). The timing game's window for a new lifter: 323 ms at 100%, 178 at 110%, 113 at 125%, 61 at 150% (was 214 at 150%). [PROVISIONAL numbers]
- **Everybody gets all three attempts, lightest bar first in every round** ("lighter weight heavier weight, 2nd attempt lighter weight heavier weight, 3rd ..."): see §37.5 for the weights; a lift that breaks off or cannot start is given back and lifted again, and one lifter's trouble never ends the round for the others.
- **State has a crowd** ("we need to add a crowd to state"): blocky fans in both tiers all round the bowl, two thirds full near the floor, thinner higher up.
- **Friends lift side by side**: real players in one meet get neighbouring places.
- **A meet with only computer lifters doesn't wait**: shorter weigh-in and result, and the computers lift while the player gets ready.
- **MEET BEST** goes up only from a lift at a meet and is shown as the weight, never as a rack gain.
- **Scenes show the player's own body**, dressed (the lava and Santa drops).
- **Auras stay in the air**: flames stream up where they were made and are not dragged along by a jump or a run.
- **The stats card has a COACH tab** ("so players can know that they need a coach"): the Gym Owner and the three lift coaches with their face, room, price or trial, and what their bond gives now and at the top. A red "!" stays on it until a lift coach is hired.
- **Weight class at the rack**: §38.3.

## 57. The STORE: what is sold for Robux (user, 2026-12-28) [LIVE in version 2903, prices approved]

**The user's words:** "how do i make the premium a game pass so players can see it in the store, here is what i want to add to the game pass section, and i want to add a store button Premium, Premium Plus, Naruto Character Pack, Goku Character Pack, Ichigo Character Pack, and Erza character pack ... players will gain immediate access to the quest line tho, i think we should buff the quest since i wanted it to be a gear players would want to always wear, but i feel like its really strong and really easy to get"; "i also want to add a game pass where players can get a notification and teleport button when the hercueles hold guy spawns"; "The titan pass ... only accessable when you talk to the steroid hercelues hold guy and you can buy the titan fuel thing which gives +50% to all stat gains forever, I do want to add SKIP SPIN pass and extra kitchen pan pass".

**Decided by the user:**
- **A STORE button** on the LEFT of the screen, under INVITE (key K; user 2026-12-29: "put the store on the left side of the screen this is paid stuff so dont use the same icon"): gold, with the Robux sign, never the coin SHOP's bag. It has: PREMIUM, PREMIUM PLUS, four character packs, SKIP SPIN, the second kitchen pan, the strongman's alert.
- **A character pack opens that character's quest line at once.**
- **TITAN FUEL (+50% to all stat gains, forever) is sold only by the Wandering Strongman**, in his bag. It is not in the STORE.
- **The drum character (Rorik Drumm) and the blue one (Halden Reed, The Last Ferry) are out of the public game for now**, probably to be replaced. Their code stays; what a player already owns stays in the save.
- **The Wandering Strongman and Hype Man get their own designs** (a picture of both was made 2026-12-28 and sent; not approved yet).

**How it is built (Claude's choices):**
- Packs carry **our own names only**: HARUKI SENPU, SUN WUKONG, RYO TACHI, BRUNHILD. A pack gives the character's walk-out, celebration and fail. **The gear is never sold**: it is earned in the quests.
- **SKIP SPIN** is the skip pass of §40.3: crates and Hype Man's spin show the result at once. The very first crate, and a Legendary look the player has never had, always play in full. Once it is on sale, Hype Man's free SKIP button is only for owners.
- **SECOND PAN**: two things cook at the same time. Boosts stay the same size.
- **STRONGMAN ALERT**: the message that he has come, with GO. Once it is on sale only owners get it (until then everybody does). The server checks it.
- **TITAN FUEL** is a Developer Product, because every game pass on sale shows on Roblox's Store page. Bought once, kept in the save.
- **PREMIUM as a game pass**: a game pass is owned forever and Premium lasts one season, so each season needs its own pass (`BattlePassConfig.Products[...].pass`). A pass gives its premium once. PREMIUM PLUS on top of PREMIUM adds its 50 levels and 5 golden crates.

**Decided by the user, 2026-12-28 ("Yes do all"):** the prices in Robux: PREMIUM 599, PREMIUM PLUS 749, each character pack 399, SKIP SPIN 79, SECOND PAN 149, STRONGMAN ALERT 99, TITAN FUEL 699. The packs are named **DLC 1** (Haruki Senpu), **DLC 2** (Sun Wukong), **DLC 3** (Ryo Tachi), **DLC 4** (Brunhild); the next character is DLC 5. The quests: §49 point 4. **The strongman comes with a 10% chance every hour** (rolled in each server at the full hour of the clock, so a young server gets its chance too; about once in 10 hours of one server). **Whoever owns the alert and joins while he is here gets the message with the teleport too**, as soon as the loading screen and Daily Rewards are closed.

## 58. After the overnight play test (user, 2026-12-29)

- **Help after a miss is for beginners only.** The user: "if we are at state national worlds meets if a player cant handle their weight that they picked they shoudnt receieve help if they are that expierenced". Built that way, ON since version 3001: only a brand new player's very first meet (the first day's, alone with computer lifters), only at weights up to their Competition Number. No later Local meet, never Regional, State or Nationals (`LocalMeetConfig.FirstMeetHelp`).
- **Local meets should be quick; State and Nationals stay slow and play out in full.** The user: "i think local meets do need to be quick but i think i do want the state and national meets to be a little slower and really play out that aura walk out n energy because thats what powerlifters do best but let me know what you will change". What gets quicker in a Local meet, APPROVED ("Build both", 2026-12-29) and built (`LocalMeetConfig.Quick`), Local meets only:
  - **The 2nd attempt of each lift starts at the bar.** The full walk-out plays on the 1st and the 3rd attempt. A set's theme song starts at the bar instead. So the 2ND ATTEMPT walk-out slot only shows at Regional and up, and the emote wheel says so.
  - **SKIP on the way back.** After the lights a SKIP button puts the lifter straight back at the chalk stand (dark for a moment), after a made lift and after a miss. With other players the next round still waits until everyone is back.
  - Same lifts, same three attempts, same rewards. Regional, State and Nationals keep every walk-out and every walk back, with no SKIP.
- **The medals get a winning screen like Smash Bros.** The user: "the medal close up is a good idea, but it needs to be like a cool cinematic ... like how smashbros does it or how any other game with a winning screen does it". Built, ON since version 3001 (`LocalMeetConfig.MedalMoment`): a wipe in the medal's colour, the camera comes up past the medal while they pose, the pose freezes in front of a gold, silver or bronze burst as their name slams in, then 1ST / 2ND / 3RD with name, total and points and the other two small. About 7 seconds, SKIP any time. On the podium you see yourself; everybody else sees the winner. Local, Regional and State; Nationals keeps its own ceremony.

## 59. Filming the game: the CINEMATIC page (user, 2026-12-29)

The user, for TikTok and Instagram: "can you add a cinematic maker inside the admin panel, i want to record my self or a npc with like the anime gear and stuff, and i want to fill up state with npc lifters". Admin only.

- The free camera is never taken over by a walk-out, a celebration or any other scene.
- Actors (a copy of the admin, the set characters, made-up lifters) do any move on demand.
- The State arena can be filled with computer lifters to film. **It never counts:** no saves, coins, medals or records, and it can't start over real players' sign-ups.
- (Claude's choice) in a filmed State the computer lifters' names do not end in "(CPU)", since no player competes against them.

## 60. Clear odds, mythic luck, opening crates in a row, settings (user, 2026-12-30)

**Odds that make sense** (user: "make these odds make sense. its just a bunch of random numbers and colors. Match them you have common uncommon rare epic legendary odds"):
- Every ordinary gear look has ONE rarity, so a colour always means the same thing: black = Common, green = Uncommon, blue = Rare, violet = Epic, gold = Legendary.
- **The Christmas things are the MYTHIC section, above Legendary, and rarer than the lava gear** (user, the same day, changing the 1% asked for just before: "Christmas gear does not have to be 1% you can do what it was normally, but make the lava gear set a legendary with more chance, and the mythic which will be the christmas gear a lower chance than the lava gear"; and "rmb the golden crates increase odds for better drops"). Winter Crate: Mythic 3%, Legendary 5%, Epic 8%, Rare 14%, Uncommon 25%, Common 45%. Golden Crate: 6 / 10 / 14 / 20 / 23 / 27, so Mythic and Legendary come exactly twice as often. The numbers are Claude's: [PROVISIONAL]. As gear, Mythic things are saved as Legendary and give the same stats.
- Everything of one rarity in a season crate has the same chance, and a rarer thing always has a smaller chance than a commoner one. The code refuses to start if the numbers break this.
- The screen shows six rows (five for a coin crate), the rarest first, each with its total. No "EACH" lines (user: "remove the each stuff"). A DETAILS button shows every item's own chance, because Roblox requires each real chance to be readable before paying.
- Which look has which rarity, and the season crates' numbers, are Claude's: [PROVISIONAL]. The coin crates keep 60 / 25 / 10 / 4 / 1 (§35.12). Gear a player already owns keeps its old rarity and stats.

**MYTHIC LUCK** (user: "the luck spin might be just too easy like players can get a 10x luck multiplier and be almost guarnteed a legendary ... the 5,6,7,8,9, and 10 luck boost. make it like a mythic"): 5x to 10x are MYTHIC, 0.5% of spins together (1 in 200; it was 4.3%, 1 in 23), and the higher the rarer: 10x is 1 in 5,000 (it was 1 in 140). The other results of the gold wedge are a range, 3.1x to 4.9x, 4.5% together (user: "4x cant just be a stand alone, do the same thing like the other numbers"). It keeps its 5% of the wheel, so the picture of the wheel stays true. The shares inside MYTHIC are [PROVISIONAL]. Unchanged: how strong luck is, 24 hours, the free spin a day, the rank name's x2 (so 4x can still become 8x). Luck works on coin crates, celebration spins and rare suits, never on the Winter and Golden Crates.

**Opening crates in a row** (user: "their inventory stays open so they can just keep clicking open"): the card has OPEN NEXT with how many are left, always in the same place. Closing it brings the inventory back with the next crate chosen.

**The unlock card** (user: "just show what it is and the rarity, and a description"): plates, bars and gear outside a set show a big picture (user: "the fresh baked plates put a visual"), the name, the rarity and one line. A piece of a gear SET still shows its stats and which pieces you have (Claude's choice).

**SETTINGS** (user: "add settings so players can actually customize their thing"), the cog beside the music note. Saved with the player; everything starts ON:
- SKIP OPENINGS (only for owners of SKIP SPIN), MUSIC, THEME SONGS (the user's name for it), CELEBRATION SONGS, VOICES, CROWD.
- A switch only changes what that player hears. The bar and the referee's calls always play, because a lifter needs them.
- With set songs off, the game's own music plays on instead of silence.
- The wheel's card and result are drawn flat, slanted and hard-edged like the other menus (user: "remake the mythical luck thing cs it looks too ai"): no glow, no light rays, no thick gradient letters. This holds for every new screen.

## 61. Big moments: mythics and purchases (user, 2026-12-30)

The user: "can you make it more crazy like give players emotion on unlocking insane stuff like mythics, and like buying a gamepass, give them the feeling that buying stuff makes them different and make them feel like they are gonna be better". Built; how it looks is Claude's draft for the user to judge.

- **Each one is its own scene, on the player's own body, with its own lettering** (user the same day, on the first version: "Now it all just looks the same, like add sum style to it, u dont need to use the same font. why would a player feel accomplished after buying premium just to have a icon be on the left of their screen"). No icon, no strips at the side: the name, and one line under it. Everybody near sees the scene.
  - A DLC pack: the character's own celebration on your lifter, with its music (Haruki the gale, Wukong the king, Ryo the black, Brunhild the stone). Haruki's name is brushed on, Wukong's yelled like a comic, Ryo's cut in two, Brunhild's rises between gold lines.
  - PREMIUM: the gym goes dark, a gold lever belt comes down and you hold it up. PREMIUM PLUS: Golden Crates crash down round you as well. Gold foil letters.
  - TITAN FUEL (user, 2026-12-30: "show the character drinking it and then growing extremely buff and big, then just deflate back to original size"): you drink the whole gold can, one arm blows up, then the other, then the chest, then all of you up to a giant under the ceiling, in the clothes and gear you have on; then the air goes out and you are your own size again. Letters fill with fuel as you grow and run empty as you shrink. A look for this scene only: your real body never changes.
  - SKIP SPIN, SECOND PAN, STRONGMAN ALERT: NO scene (user, 2026-12-30: "these three do not need a cutscene ... just let them know they bought it"). A small card at the top says what they have now and where it works, and goes by itself.
  - A MYTHIC: the word stands in the gym behind you, as wide as the screen. MYTHIC LUCK: the number counts up beside you.
  - In a meet, on a seat or posed at a rack: only the words. A tap ends the words, never the scene.
- **It only says what is true, in numbers:** how rare it was ("1 IN 217"), what a purchase gives. It never says a pass makes a player stronger; only Titan Fuel raises stat gains (+50%) and only that one says so.
- **COLOURED NAMES (user, 2026-12-30: "premium only gets gold name, and premium plus gets a rainbow name that like switches between colors"):** PREMIUM gives a GOLD name, PREMIUM PLUS a RAINBOW name that keeps changing colour, for good and not for one season. Nothing else sold gives one (before, anything bought gave gold). Everybody sees it, over the head and in the chat. It gives nothing else. RANKS > TITLES has WHITE, GOLD and RAINBOW. It can be taken off and put on (user: "where do we equipt gold name"): RANKS > TITLES (NAME COLOUR), SETTINGS, and the card after buying. On by default.
- **AFTER THE SCENE, WHAT YOU GOT AND WHERE IT IS** (user: "the '3 moves, + quest, gold name' is too broad, give players indications on where to look"): one card. A pack: each move by its name and picture with the EMOTES page it is on and SHOW ME; the quest character with where they are and SHOW THE WAY (golden arrows on the floor; Wukong at W Chews: TAKE ME THERE); the gold name. Premium: how many rewards wait in the PASS, the Golden Crates in the INVENTORY, each with its button.
- **The sound goes slowly** (user: "have the sound fade go slower because the sound just stops way too soon"): a theme plays 2 seconds past the scene and fades over 7.
- **No crowd cheering on PREMIUM** (user: "something better than the boring stupid cheering"): its chime, and a short luxury theme of its own that plays until the scene ends and then fades out slowly (user: "it should last until the animation ends then fade out slowly").
- **The server hears of it:** one quiet line for the other players when somebody unboxes a MYTHIC, spins MYTHIC LUCK or buys something.

## 62. A full State of 40, sound zones, calmer flames, clothes that stay on (user, 2026-12-30) [LIVE since version 3095]

- **EACH PLATFORM IS ITS OWN SOUND ZONE** (user: "if a player is watching at one zone to watch and spectate a specefic lifter, they shoudnt be hearing the rack noises and sfx from another lifter from another platform, keep the voice chat screams. NOT the lifter built in screams"). In a meet a player hears one platform: the one they lift on; else the one whose watching zone they stand in; else the lifter they picked to cheer for; else the nearest. Rack noises, plates, built-in yells, set themes and the caller of the other platforms are silent. Real voice chat, the hall's background and the hall's music are heard as before. The gym's own racks are not sound zones.
- **THE FLAMES NEVER HIDE THE PLAYER** (user: "calm down the walking trail, its so much that players cant even see themselves"): full size only standing still and lifting; much smaller while walking, jumping or sitting on the bench.
- **40 LIFTERS on the CINEMATIC page** (5, 10, 20 or 40), user: "add a 40 player option and test it".
- **PEOPLE FAR AWAY ARE ONE LIGHT MODEL** (Claude's choice, for the user's "make sure my game is optimized"): the same body, clothes and colours in one piece. The nearest people and whoever is lifting stay in full: 14 on a PC, 5 on a phone. Nobody within 16 studs is ever swapped, nor the player.
- **NOBODY IS EVER BARE** (user: "some npcs spawned with no cloths"; "i just randomly got naked so make sure that doesnt happen"): clothes are looked at for as long as the game runs. If a screen loses one, dark cloth is shown there at once and the garment is made again.

## 63. Russ Swole, free DLC line, replaying the tutorial, the lava set's show, the owner's own account (user, 2026-12-30/31) [BUILT + STUDIO-TESTED, LIVE since version 3131]

- **RUSS SWOLE REPLACES THE HYPE MAN** everywhere (user: "He is going to replace Hype Man ... Study Russel Orhii ... his bald head, signature headband, Chain, You can give him that Central USA singlet ... make him dance. Make him just be dancing, i do have permission for this"). Wherever this document says "Hype Man", it is him now: same spot, same spins, same prices and odds. Name in the game: "Russ Swole", in our own stylised body, 93 kg and trained; bald, black headband, silver chain, goatee and big smile, the blue and red striped USA singlet from the user's photo over a navy tee, no belt (user 2026-12-31: "make the singlet a one on one copy dont try to make ur own version", "he doesnt need a belt"; the maker's logo in its box is CENTRAL instead). He never stops dancing (user 2026-12-31: "dont make him do basic emotes ... cool emotes like breakdancing or just extravagant emotes"): Top Rock, Break Dance three times, two backflips, a gymnast's flip with a salute, floating (Roblox's own emotes), and since 2026-12-31 the user's three dances (below). His name stands over his head.
- **RUSS'S CHAIN, GOATEE AND THE USER'S THREE DANCES** (user 2026-12-31: "make sure his beard is properly attatched ... just use a Roblox chain accessory, just get a big silver chain"; of the chains shown "Number 2 4 and 5 are the closest"): number 4, the Roblox catalog's "Iced Out Chain". Three dances the user picked, in his show AND won by players at his EMOTE spin at the usual price and odds ("u can add them to the emote wheel as well, as stuff like ppl can roll"): Pick Up Da Hot Sauce (Epic), Brazilian Jamal (Epic), Balenci Wish (Legendary). A player's dance lasts 8 to 9 seconds with one of the game's own songs, during which the area's music steps back; walking ends it. Eleven emotes in all.
- **RUSS'S SKIN** is a deep brown (user 2026-12-31: "a little darker in the skin tone"; he is black in real life). LIVE since 3134.
- **THE STORE'S TOP LINE** (user's own words, DLC'S included): "ALL DLC'S CAN BE UNLOCKED FOR FREE THROUGH RUSS SWOLE", over the whole shop, above its awning (user 2026-12-31: "put the disclaimer on top the shop thing"). True: a character's moves are won at his spin, and that opens the character's quests for the gear.
- **SETTINGS > REPLAY TUTORIAL** (user: "for players who left or something ... dont let them get rewards over and over again"): from the start, dream included. Each gift is given once per player, ever: a step already paid pays nothing the second time. Not possible in a meet or at a rack.
- **NOBODY IS EVER INVISIBLE** (user, with three phone pictures of the dream: "make sure this never happens"): the loading screen waits until the body of everybody on the platform has arrived (30 seconds at most). Whoever is still missing then, there or anywhere in the game, is shown as a simple figure in their own clothes' colours until the real body comes. The player's own floating name is off in the tutorial.
- **HAIR, HATS AND CIRCLETS FIT EVERY HEAD** (user: "when players have unique heads it seems like the hair accessory for sun wukong just mega bugs, and gets huge"): they are sized to the skull that is really seen.
- **THE LAVA SET'S SHOW** (user: "add like a little lava trail ... its too anti clamatic. just give it something cool"): the full set leaves cracked glowing lava footprints that cool to black, a glowing patch under you when you stand still and a splash of it when you land. In the forging scene the giant holds the new piece out on his open hands, everything round it goes dark and it glows gold hot. (The brown block and the floating belt of version 3095 are gone.)
- **THE OWNER'S OWN ACCOUNT IS UNOFFICIAL** (user: "all my data is unoffical and should be unofficial and i can just change it to whatever i want"; "just save everything else but stats"; "i wanna keep all my gear"): REPLACED 2026-12-31 (user: "Actually make my stats save, just don't let me be on any official record or anything like I don't wanna be in the leaderboard or something or qualify for something or have the world record"): everything of the owner's is saved as for anybody, stats too. They are never on a leaderboard or record, get no champion number, and earn no State ladder points, Nationals placing or Worlds spot (any saved ones are emptied on each join). Titles and ranks still show on them. State and Nationals can still be started from the admin panel.
- **BUY TEST IN THE LIVE GAME** (user: "just dont let my data be saved at all"): from the first press on that page the owner plays on a practice copy of their save; nothing is kept until they leave and join again. A real purchase made meanwhile is given on the next visit.
- **STATE AND NATIONALS ALONE** (user: "if i want to start state or nationals i can start it solo"): two buttons in the admin panel, at once, no qualifying.
- **I LIFT TOO** on the CINEMATIC page (user: "you dont have it in cinema mode that i can play in the cinema fake state"): the owner lifts in the filmed State too, among the computer lifters. Nothing of it is saved.

## 64. After a friend played: landing, eating, the X, the first luck spin (user, 2027-01-01) [BUILT + STUDIO-TESTED, LIVE since version 3153]

- Nobody falls through the map: after every trip the body stands still until the floor has loaded for that player, and whoever falls out of the world anyway is put back.
- Steaks and meet meals: the player picks how many to eat (- / number / +, or typed). It starts at all of them; the rest stays in the inventory. The boost is the same per steak as before.
- Every panel with a BACK also has an X in its top right corner.
- SKIP TUTORIAL asks first, with the line "TUTORIAL IS RECOMMENDED AND BENEFICIAL".
- The first time a player ever owns a luck spin: one line at the top, "A luck spin? The Chef at W Chews might know what's up", with GO. Once per save.
- The chef has the answer "What other boost can you give me?": he sends the player to the back of the kitchen, where the boss is waiting.

## 65. The road to Nationals: what a player works for (user, 2027-01-01: "there is a deadspace when players are finished the tutorial") [BUILT + STUDIO-TESTED, LIVE 2027-01-01, version 3182]

The user left the how to Claude ("i have no direct ideas"). Nothing about rewards, points or rules changed: this only shows what was already there.

- **The road**: LOCAL MEETS > STATE > NATIONALS in one picture, where you are, how far along, what each pays, the next step in one sentence and one big button. It closes the first day (the Gym Owner's last words), and opens from the goal line and from his answer "How do I get to Nationals?".
- **The goal line**: always on top of the list at the right, with "+N" and a filling bar after a meet. It is called STATE POINTS everywhere.
- **A stop reached**: qualifying for State, or earning a Nationals spot, opens the road once by itself when the player is free: "YOU QUALIFIED FOR STATE!", DONE stamped on the stop.
- **After a meet**: the big MEET button of the bottom bar stays in the hall as NEXT MEET, straight to the join zones, with the State points over it (user 2027-01-01: the yellow slab looked out of place, "i liked the unique button that we had").
- **Arriving**: GO TO STATE puts a qualified lifter at the waiting area on the floor between meets (watchers, and everyone during a meet: the stands). JOIN THE QUEUE opens MEETS at Nationals. On a phone the view now turns with the lifter after every teleport.
- The first luck spin's line (section 64) waits until the first day is over and the player is not at the meets.

## 66. Computer lifters at State, the coach on 20,000 coins, no silence at the big meets (user, 2027-01-01) [BUILT + STUDIO-TESTED, LIVE 2027-01-01, version 3190]

- **STATE HAS COMPUTER LIFTERS** (user: "yea you can do the computer lifters for state"): with fewer than 4 real lifters, computer lifters make it 4. One real lifter is enough to start. Real lifters always come first, and share the first rack; each computer lifter has a rack of their own and lifts at the same time, so nobody waits for them.
  - Two or more real lifters: everything pays as before, by the order of the real lifters.
  - Alone with computer lifters: State points as at any meet against computer lifters, and a step toward Nationals only for WINNING the whole field (2nd and 3rd give none), so the spot still means something.
  - Qualifying for State is unchanged. Nationals, Worlds and Sheffield: real players only, as before.
- **A LOT OF COINS** (user: "hey I see you have a lot of coins why don't you go to the sbd shop and purchase more gear", "when a player first has like maybe 20k"): the first time somebody has 20,000 coins the Gym Owner says so out loud, on his own page with his face; GO SHOP takes them there, the X leaves it. Once per player, ever. Never in the first day, at a meet, in a lift or over another window.
- **NO SILENCE AT STATE AND NATIONALS** (user: "make sure it's not just awkward silence and default crowd noises"): the area's music plays all the time, and steps aside only for a set's theme that this player really hears. State and Nationals have their own songs, two each (user: "Yes make the songs").
- **THE UPDATE LIST** (user: "start adding content changes to a list. I want to update my discord"): `UPDATE_LOG.md`, kept up with every change, ready to paste.
- **THE BATTLE PASS COUNTDOWN WAITS** (user: "hold on to the battlepass countdown no one is there to buy it"), though the game is released. It starts when the user says so.

## 67. Arriving: you face the racks (user, 2027-01-01: "adjust the lighting, pathways, landmarks and environmental cues until they all agree") [BUILT + STUDIO-TESTED, LIVE version 3198]

- Everybody arrives in the lobby FACING THE RACKS (it was the way out), and both glass doors on the way in are already open for whoever arrives in front of them.
- **Nothing is laid or hung just to point the way.** A red carpet from the street to the racks was rejected by the user: "it just doesn't make sense", "extremely out of place". Only things a real gym has.

## 68. The tutorial is mixed into playing (user, 2027-01-01) [BUILT, Studio tests in DEVELOPMENT_STATUS.md, LIVE as version 3220]

**DECIDED by the user:** "what ur supposed to be doing is going to meets and grinding there", "make it where its not a tutorial players are necessary forced to do", "like if a player clicks w chews or somethig the coach tells them come to the kitchen let me show you someone", "the tutorial progresses with their progression like it's mixed into the gameplay instead of seeming like just a tutorial". The plan below was shown and approved ("Yea build the new Tutorial").

**The steps (the only thing they are sent to):** the dream -> their first Local meet -> out of the hall. Then the road to Nationals card (§65), and no more steps.

**The tips.** The Gym Owner brings up ONE thing at a time when it fits; the player presses SHOW ME (arrows and the lesson) or the X. A tip left alone comes up once more, after a later meet, then never again. Doing the thing by themselves counts just the same, with the same gift.

| Tip | When he brings it up | Gift [PROVISIONAL amounts] |
|---|---|---|
| The chef at W Chews ("You must be hungry!") | after the first meet | 25 meet meals and 25 steaks |
| A crate | with 5,000 coins | the first crate is free |
| Eat a meet meal | once they have met the chef | - |
| Train at a rack (after a miss he also says that good lifts in meets raise technique, user 2027-01-01: "let players know that") | after a missed lift, or two meets | 1,000 coins |
| A job from somebody with a ! | after two meets | 5,000 coins and 3 spins |
| His office and the Index | after three meets | 1,000 coins |
| The stats, then the body weight | never brought up: told the first time they open the page | 1,000 coins (stats) |

Never during a meet, in the meet room, in a scene or with a menu open; at least 90 seconds apart. Every gift is paid once ever, also with REPLAY TUTORIAL. Whoever had finished or skipped the old tutorial hears none of it; whoever was in the middle keeps what they did.

## 69. The end of a meet: one thing at a time (a friend's phone, user 2027-01-01: "there is just so much information going on at once") [BUILT + STUDIO-TESTED on an emulated phone and PC, LIVE as version 3220]

- ONE results card: place, total, what each lift gained, coins, State points. DETAILS shows the rest, CONTINUE closes it. It says every gain once; the coin pop-up, the long MEET OVER list and the list of gains no longer come as well.
- A new rank, a title or a lesson waits until CONTINUE, then comes one after another. The MEETS list and the standings are away from the moment the card is on its way, and stay folded to their title bars afterwards, on every screen (one press opens them); NEXT MEET is the one big thing left.
- No stat was removed: the numbers were not too many, they were shown at the same time.

## 70. Your body stays yours, doors never block, nobody falls over (a friend's pictures, user 2027-01-01) [LIVE, version 3234]

- **Doors never collide with players**, open or shut (user: "do no collision on the doors it keeps blocking players"). They still slide and sound as before.
- **A player's real body is never taken away on a guess.** Only a body that is really lost on a screen gets a stand-in, and that is a plain blocky figure in the same colours.
- **While a body grows, the old one stays on, dressed, until the new one and its clothes are there.**
- **A player never falls flat or goes limp** getting off a bench or a rack.
- **At the start of a meet nobody stands between your camera and your lifter**: your coach fades out on your own screen while he is in the way.

## 71. Ten matching fits in the gear crates (user 2027-01-01: "Start the crates", "Yes, all ten") [LIVE, version 3243]

- **Ten fits, each a lever belt, singlet, knee sleeves and wrist wraps (40 pieces), only from crates.** Common: CHALK DUST, GYM CLASS, DENIM. Uncommon: WATERMELON, JUNGLE CAMO, PIT LANE. Rare: CHERRY BLOSSOM, KOI POND. Epic, with a soft glow: DEEP SPACE, STAINED GLASS.
- **Nothing else about crates changed:** price, chance per rarity and the stats of a rarity stay. Every look of a rarity is equally likely, so one exact piece takes longer to get. Lava stays the only Legendary in each crate.
- A fit brings its own shirt colour while the player still wears the plain grey tee; a shirt colour they picked stays.
- Computer lifters do not wear these fits: seeing one means somebody got it.
- **Legendaries may be silly (user 2027-01-01: "For legendaries we can start doing something ridiculous for these accessories, like a flambingo floaty for a belt or sum silly").** Direction approved, no piece designed yet. Each is modelled in Blender, shown as pictures first, and must stay out of the way of the bar, the bench and a deep squat.
