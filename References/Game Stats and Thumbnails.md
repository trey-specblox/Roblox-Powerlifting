# Game stats and thumbnails

Written 2026-12-26 from three videos the user sent. All words read, frames checked every 2-4 seconds.
- "How to Improve EVERY Metric in Your Roblox Game", Zyonic (Dodge or Die), youtube IBt7nGXE3hk
- "How to Improve Your Roblox Game Stats FAST", Tizzy RBLX (Hack a Business), youtube HFcegpPPvpI
- "How my Roblox Game hit 10%+ CTR [Making Good Thumbnails]", Tap (Run a Bakery), youtube dgMlDAYesQw

These are creators' own experiences, not Roblox rules. Roblox's rules are in part 3. The first video is
sponsored by ForgeGUI, so its tool advice is an advert.

## 1. The stats, and where our game stands

| Stat | Plain meaning | What the videos say moves it | Our game today (code checked 2026-12-26) |
|---|---|---|---|
| CTR | saw the picture and clicked | thumbnail | no thumbnail made yet |
| PTR / QPTR | saw it, joined / joined and really played | thumbnail + title that match the game, a gameplay video on the page, good like ratio, right genre | no page video |
| Average playtime | minutes per visit | satisfying core loop: every small action has a sound and an effect; a next goal always 30-60 seconds away; not everything open at once | sounds and effects are strong; next small goal is not always on screen |
| Day 1 | came back tomorrow | tutorial that SHOWS (arrows, do it once, see the result), short, no paragraphs; a reason to return tomorrow | no tutorial; daily calendar is built |
| Day 7 / Day 30 | came back later | showing off (ranks, titles, boards), enough content, events, battle pass, group and update notifications. Zyonic says day 30 now counts for more | boards, ranks, legendary sets yes; battle pass not live; no event sign-up |
| Payer conversion | how many buy anything | cheap starter pack; cheap thing you can buy again; NEVER a shop pop-up on joining | no Robux products sold yet |
| Revenue per payer | how much buyers spend | three sizes (starter, pro, top), clear descriptions, limited items, gifting | same |

**Missing in our code:** funnels (Roblox's step-by-step count of where new players leave), a page video, an
invite button on the main screen (only the Local meet room has one), a friend bonus, event sign-up, and a
"come back tomorrow" line when the Roblox menu opens.

**How to change things after release** (Tizzy): pick ONE stat. Look at three places: what players say and do
(watch them play), the numbers, and what the big games in the genre do. Write "if I change X, stat Y improves".
Ship it, check, keep it or undo it. The drop-off graph shows the minute people leave: play that minute yourself.

**What this means for our release features**
- Tutorial: one real squat within the first minute, arrows not text, each step logged as a funnel step.
- Battle pass: small daily and weekly goals, always one nearly finished.
- Loading screen: short; same picture as the thumbnail, so people know they are in the right game.

## 2. What makes a thumbnail work (Tap)

His own games went from about 1-2.5% clicks to 5-10%.
1. It matches the game's name. His farming picture for a bakery game got 1.9%.
2. It tells one story at once: who, doing what, what happens next.
3. The main thing is big, in the middle and looks REAL; the hands, body and background stay cartoon or blurred.
   That contrast is his main trick. First person (your own Roblox hands) worked best for him.
4. Bright, strong contrast, readable when tiny.
5. Make several, let Roblox test them, copy what your best rivals do right, set the right genre.
6. He also says to use famous faces (MrBeast, McGregor). We do not: see part 4.

## 3. Roblox's rules (create.roblox.com docs, updated 2026-12-18)
- 1920 x 1080, under 3 MB. Up to 10 per game page. With 2-5 active, Roblox shows each player the one that
  suits them and reports results after a few hours. Keep several on, do not crown one winner.
- Nothing important at the bottom: the player count covers it.
- No blood, violent contact, gambling. No misleading pictures. Community rules: no steroids, no shaming bodies.
- Page videos: real gameplay only, no real-life footage, no songs with words, no voice-over.
- No Roblox rule was found that names celebrities or athletes. That is not the same as permission.

## 4. Our thumbnails (decided 2026-12-26)
- The user chose my three ideas (grinding squat, your own hands, the miss) PLUS thumbnails of Austin Perkins "just for
  the powerlifters", in the same style as the Local / State / Nationals cards.
- Drawn: `art/ui/thumbnails/thumb_grinding_squat_01.png` (ElevenLabs gpt-image-2.5-sunburst, 190 credits, flow
  n7g0dKkgv3rweWDwbkWF; fake Adidas stripes painted out). Not approved yet, not uploaded. 1280 x 720: enlarge to
  1920 x 1080 before upload.
- User's notes on 01 (2026-12-26): too plain, "just squatting"; wants it MORE POWERLIFTING: the rack, a dangerously strong,
  serious lifter, all red plates, two side spotters each side plus a back spotter, all SCREAMING to cheer (not scared).
  Redrawn as `thumb_grinding_squat_02.png` (190 credits; shorts smoothed, picture brightened). Use this grit for the rest.
- User's notes on 02: people "don't look roblox enough" (sent four thumbnails of Roblox fighting games: R6 blocks, square
  fists), "the bar looks like its already snapped", the rack is nothing like a powerlifting rack; then "give the lifter the
  look of struggle". `thumb_grinding_squat_03.png` answers all of it = the STYLE MASTER (flow n7g0dKkgv3rweWDwbkWF, node
  RFpEJrfdZoExAB17PDxG). What worked in the prompt: "ROBLOX R6 avatar built from six simple blocks", each arm ONE box as
  wide as its square fist, no wrist, no fingers, no neck, muscles only painted on the flat faces; ONE almost straight bar with a slight even
  curve; the combo rack described part by part (References/Combo Rack Study.md). Fix faults with an edit of that node.
- All six drawn 2026-12-26 (user: "You can draw all five"), in `art/ui/thumbnails/`: `thumb_grinding_squat_03`,
  `thumb_own_hands_01` (node llyTl7BzS9D5IueVmfYA), `thumb_the_miss_01` (aNSwFZv8xlZ1NzdlzT8N), `thumb_austin_arms_wide_01`
  (zkZP6QJlbDT0ZXJVyPgD), `thumb_austin_squat_01` (I6YLeN6EusmEIiw9fvAF), `thumb_austin_roar_01` (03iY7tKZbK6pjN06tMYj).
  Shown to the user, not approved yet, not uploaded. Faults fixed on the way: arms like wooden planks, then too human;
  a spotter in the lifter's singlet; a wavy bar.
- User's verdict 2026-12-26: own hands 01 rejected ("why is the lifter just laying on the floor": the view was too low; wanted:
  the lifter STANDING, chalked hands, looking at the refs, the crowd and the huge weight on the floor); the miss 01 "is just
  bad" (diving spotters and a chalk explosion make no sense): dropped; Austin arms wide "alright" but must look like the
  WORLDS card, where the face keeps the real person's features on a block body; Austin squat "alright" but he has a
  CONFIDENT SMILE, never puffed cheeks or held breath; Austin roar = GOOD.
- Real lifters: block body, but a painted portrait face (natural head and neck, reference photo connected), never a cube head.
- Austin squat, final word 2026-12-26: the smirk "doesnt look like austin perkins, just give him a struggle face" (with his
  squat photo): brows down hard, eyes to slits, lips pressed to a thin level line, chin bunched, neck cords; no smile, no puffed cheeks.
- Likeness needs a PHOTO on the ElevenLabs flow, words are not enough (three squat faces failed 2026-12-26). The library only had
  the roaring Austin photo; `References/Thumbnail/austin_squat_face.png` is the crop for the squat, the user uploads it in the picker.
- Files now: own hands 02 (standing over the bar), Austin arms wide 02 (portrait face); shown to the user, not approved yet.
- Austin squat 02 = done from the uploaded photo (photo node `ZQrsdDJl2ds9ViLuDkgV`, result node `WYzJI7ioohG6MBJ83CWT`). What worked:
  start from the ORIGINAL drawing, only ONE photo with the same angle and expression, prompt "trace the photo, no generic cartoon
  face, no caricature". Long word descriptions of a face make it worse. Waiting for the user's look.
- The Wukong thumbnail, user 2026-12-26: "based on our game", players must know they can have it: gone super, FLYING ON THE CLOUD TO THE RACK,
  "portray the fantasy of powerlifting imagination". Drawn from our own ONE LEAP walk-out and THE KING WAKES look (white hair straight
  up, fire aura, king armour). Guides: style node `RFpEJrfdZoExAB17PDxG` + armour sheet node `E329LwEvZBi7T0poiKu7` (panel 2). Never gold hair or an orange suit.
  Drawn: `art/ui/thumbnails/thumb_wukong_cloud_01.png` (node `B722i3Azx6qqKyHsKvQO`), reads best of all six at tiny size. Waiting for the user's look.
- User's next idea: a thumbnail that shows WHAT PLAYERS CAN GET, "like sun wukong lifting". My advice: yes, with Sun Wukong
  (the old legend, our own red and gold king's armour with jade), drawn to match the set in the game; not Ryo or Haruki,
  who are close to real anime characters. Waiting for the user's answer.
- `art/scripts/render_thumbnail_guide_01.py` renders our own rack + bar + block bodies as a pose guide
  (`art/ui/thumbnails/pose_guide_squat_01.png`; stored as a private group picture, so ElevenLabs cannot open it by link).
- Austin is already the Sheffield card: drawing = node wPTMeNY8LgqQbgw2qLkZ, photo = aHpsTBOWqfitGMipuS4g, both in flow
  cME8VgCmSHu8OIeQhoxI (its prompt is the style recipe). Poses wanted: arms wide with eyes closed after a deadlift;
  the squat with cheeks puffed and three spotters; the roar with one knee up behind the bar. Black and grey singlet.
- 28 gym games compared: `Thumbnail/gym_games_2026-12-26.jpg`. Most show the bacon-hair boy, green grass and
  blue sky, "+1" or before/after. None shows a real meet: judges, lights, spotters, a grinding lift. Open space.
- The user confirmed the lifters' permission for the meet cards (2026-12-11). Whether it covers adverts was raised
  2026-12-26. He is for powerlifting fans; the general thumbnails stay the main ones.
- No anime characters in the icon, title, thumbnail or adverts (`Anime Games Study.md`).
- Style: blocky Roblox body, thick outlines, calm effects, CENTRAL the only brand.
- **The set of six since 2026-12-26 (evening).** The user turned down the grinding squat 03 and Austin arms wide 02 ("not different"),
  asked for a bench and a physique one. Now: `thumb_wukong_cloud_01`, `thumb_physique_mirror_01` (skinny beginner, the gym mirror shows
  what he will become; node `o04z9o7EkILOSwuVtdcc`), `thumb_bench_03` (from the foot end; node `QTX8BhvXkuCcFDyU2B7v`), `thumb_own_hands_02`, `thumb_austin_squat_02`, `thumb_austin_roar_01`. Bench and physique wait for the user's look.
- Bench 01 from straight above was turned down: arm angles wrong, bar looked like it touched the belly, the rack "not like a bench rack at
  all". A bench picture needs: view from the foot end, forearms vertical under the bar, clear air between bar and chest, low posts ending
  in open forks, a safety arm each side, one narrow pad, black base frame. Never from above.
- Bench 02 was turned down too: "there is no where the bar goes after the lifter no where to rack". Its forks were turned sideways. A rest
  seen from the feet = a J-hook: front lip higher than the roller, roller in the slot, tall padded back plate, open left and right, just
  above and behind the bar, between fist and plates, not hidden. Check it against our own rack first:
  `art/scripts/render_thumbnail_guide_bench_01.py` (block lifter in ComboRack_02 at bench height).
- Rule: every thumbnail needs its own idea, camera and colours; not another squat rack in a dark arena.
- ElevenLabs price, from its own estimate: 866 credits = 17.3 US cents, so 1,000 credits are about 20 cents.
