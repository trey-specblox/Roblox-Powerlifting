# UI Study (2026-11-28)

The user's verdict on our screens: "very basic and boxy", they "can lead to confusion and overwhelm players", "not
lined up, some stuff is not filled in all the way, small text, some text are being slightly hidden under bigger text".
References sent: a Fortnite-style battle pass from another Roblox game (2 screenshots), the Ken game's STORE and BANK
ATM (2 screenshots), 3 SBD lever-belt photos, and a Medal clip of the Ken game (the original reference for our current
UI style), plus 8 screenshots of our own screens.

**Coverage of the clip:** all 47.8 s, a frame every 0.2 s (239 frames on 20 contact sheets), plus key frames at full
size (the store at 10.4 s, the macros panel at 16.8 s, the phone at 2.6 s). The video had no useful sound for this.
Frames: `D:\ClaudeScratch\uistudy\frames`, sheets: `D:\ClaudeScratch\uistudy\sheets`.

## What the Ken clip does (second by second, in short)

| Time | What happens |
|---|---|
| 0-7 s | The phone (hot key Y) slides up from the bottom right with a diagonal **glass shine** sweeping across it. Lock screen with the time, swipe up, home screen with widgets and app icons. The JOBS app opens with its own big slanted title; the list slides in. Closing: a shine, then it slides down. |
| 7-13 s | The STORE opens full screen. **The HUD disappears.** A white side bar slides in from the left, the logo pops, STORE and the banner slide in, then the product cards **fly in one after another**. Tab labels **"decode"** (scrambled letters turning into CURRENCY / PRODUCTS). Hovering a card makes it **lift, tilt, glow and sparkle**, and a small tooltip follows the mouse ("Style Reset / Owned x6"). Closing brings the HUD back piece by piece. |
| 14-18 s | MACROS: a dark navy panel with a gold frame and a big tilted title graphic. Left column of tabs (the picked one yellow), content in labelled sections (icon, name, slashes, a line), buttons in a tidy grid, an info box. Switching tabs runs a white wipe across the content. |
| 18-23 s | Phone again: the bank card app (a gold card that flips, decoding text). |
| 23-27 s | STOCKS: a slanted panel, the graph line draws itself, a yellow ladder of tickers. It shrinks away when closed. |
| 27-38 s | Phone apps: DAILY ERRANDS, YOUR ORGANIZATION, SETTINGS (rows of toggles and sliders, decoding labels). Every app keeps the same frame (the phone) but has its own title art: same style, different personalities. |
| 39-48 s | Slim notification banners slide in from the top with a sparkle and stack ("This app is still a work in progress"). The GPS draws a glowing route on the ground and labels places in the world. |

## The lessons

1. **One way in, not a wall of buttons.** Ken's HUD is small and sits on the edges (portrait and bars top left, quest
   text, a hot bar at the bottom). Menus open from the hot bar or from inside one phone. Our left column stacks 8 boxes
   (ADMIN, MEETS, coins, STATS, TELEPORT, INVENTORY, EMOTES, RANKS) with tiny key hints that collide with the next box.
2. **Big menus go full screen and the HUD gets out of the way.** No panels over panels.
3. **Every screen has a personality inside one style:** the phone is a phone, the ATM is an ATM, the store is a magazine
   cover. Our screens are all the same navy grid box.
4. **Pictures carry the screen.** Big, crisp item art (renders), not small 3D views or drawn icons.
5. **Motion explains what happened:** pop-ins in order, hover lifts, wipes between tabs, a shine on the thing to buy,
   decoding text. Every motion is short (0.1-0.4 s).
6. **Clarity:** few words, big type, everything on a grid, nothing overlapping, nothing half filled.

## The battle pass reference (Fortnite-style)

Level box with the big number; a white speech bubble saying how to level; the XP bar with the next level in it; page
arrows (white when usable, grey when not). FREE row with a white badge tile, PREMIUM row with a yellow badge tile.
Each reward is a big render standing out of the top of a dark tile with a coloured foot, the name in bold outlined
type. Level numbers under the tiles, each with its own little bar. Picking a reward shows it huge at the top with its
name and what it is; "Unlock now" with a price on the right. Bundles as big cards below.

## Our screens (the user's screenshots) and what's wrong

| Screen | Problems |
|---|---|
| Left HUD column | 8 stacked boxes; key hints `[M]` `[C]` under each box run into the next one; mixed marks (slashes, chevrons, stars); the coin count looks like a button; the dev text covers RANKS. |
| Inventory | The INVENTORY title tag sits on the FOOD (0) label; the empty message wraps into a thin column; tiny slot labels (WRIST WRAPS, KNEE SLEEVES) touch the slots; a crude grey body outline; big empty dark areas. |
| Stats | Mostly clear, but many sizes of small text; tiny radar labels; grey UNPROVEN rows. |
| Meet (world panels) | The LEAVE tag covers "Hold to leave the meet"; panels overlap each other; the PASS tab covered the SCORECARD (fixed: hidden in meet venues). |
| Attempt choice | The PASS tab covered the quick picks (fixed); 6 blocks of text (YOUR CNs, YOUR OPENER, ALLOWED, THE RACE...) on one card is a lot to read with a timer running. |
| Battle pass | Remade 2026-11-28 from the reference (see `src/client/UI/BattlePassMenu.luau`). |

## Suggested order for the rest

1. HUD: one compact menu bar (or a phone-style menu like Ken's) instead of the 8-box column; key hints inside the buttons. **DONE 2026-11-29** (src/client/UI/HudBar.luau: a bottom hotbar; coins top-left; the bar hides while a menu is open).
2. Inventory: full screen, big item renders in a grid, a real character preview, no thin columns. **Partly DONE 2026-11-29** (a CENTRAL locker via UIScreen; thin column fixed; one silhouette; Ken tabs; motion). Big item renders per gear piece still to do.
3. Attempt card: the weight and CONFIRM big; the rest one short line; the race as a small strip.
4. Meet world panels: no overlaps; LEAVE separate from its hint. **LEAVE DONE 2026-11-29** (StyledScreen one-line boards).
5. Stats and Ranks: same treatment as the pass (big numbers, clear rows, motion). **DONE 2026-11-29** (ID card and championship board personalities, count-up, pop-ins, wipe). Teleport rebuilt as a departures board, Shop as a shop front. (Later 2026-11-29 the user disliked the board's font on Teleport: Teleport became picture tiles on a paper map, and the departures board moved to the MEETS sign-up list, where meets, countdowns and statuses suit it.)

## The kit (2026-11-29)

`src/client/UI/UIScreen.luau` + `UIMotion.luau`: any menu built with `UIStyle.panel` joins with one call,
`UIScreen.adopt(gui, holder, { title, accent, icon, personality, sound, onOpen })`. Personalities so far: locker
(Inventory), card (Stats), board (Ranks), map (Teleport), store (Shop); the departures board lives on the MEETS list. Same style everywhere: navy grid panel,
yellow/white/black, cut-out titles, the same motion; different personality: the frame, the picture, the sound.

## Frame by frame at 60 fps (2026-11-29)

The user pointed out the clip is the full reference for animation, lighting and effects. On top of the 5-a-second pass,
seven moments were extracted at every frame (60 fps; 1,243 frames: phone 0-2.4 s, store open 6.8-9.6 s, store hover
9.6-12.4 s, store close + macros open 12.4-15 s, tab change 15-18 s, stocks 23-26 s, notices 38.5-42.5 s) and read on
sheets (`D:\ClaudeScratch\uistudy\full`, `fsheets`). Times below are frames at 60 fps.

| Moment | Frame by frame |
|---|---|
| Store opens (f417-461, 0.73 s) | f419 a white side bar starts growing up from the bottom (white, yellow gradient at its foot); f425 white and yellow knife-like slash streaks fly in diagonally; f428 the hero banner shoots in from the top right, small and growing, overshoots (f433) and settles (f436); f433 a thin white light line streaks across; f434-461 the cards grow in one by one from about 60 % size, each in about 5 frames, about 2 frames apart, top row then bottom; f437-444 STORE is revealed letter by letter; f434-464 the tab words and the coin count scramble into place. Everything overlaps; the HUD is gone. |
| Store hover | the hovered card brightens with a warm gold glow and its art grows a little; small four-point sparkles twinkle round the cards all the time; a dark tooltip follows the mouse (name, "Owned x6"); a white shine sweeps across a BUY button now and then. |
| Store closes (f774-780) | about 6 frames: everything shrinks and fades; f780-796 nothing; f798 the HUD comes back all at once. |
| Macros opens (f847-869, 0.37 s) | the panel grows OUT of its hotbar button: a small dark box above the button (f849) growing up and out to full size by f857 (0.17 s); the tilted title grows from small and flies to the top-left corner (f855-867); the contents fade in from f863. The world stays visible behind it. |
| Tab change (f956-976, 0.35 s) | a wide, soft, translucent white band sweeps left to right across the content; the new page is there behind it. |
| Panel closes (f1076) | it shrinks back down into its button in about 5 frames. |
| Notice (f2368-2389) | a thin dark bar appears (f2368), unrolls sideways (f2371), a four-point star pops at its left end and gold edges draw in (f2374), white diagonal glints sweep across (f2377-2383), the icon, then the text (f2389). |
| Phone (f53-121) | the Y button flashes; the phone rises from the bottom right tilted about 20 degrees and see-through like glass (f57-69, 0.2 s), straightens and turns solid, a wide glass shine crosses it, the wallpaper fades in (f81). |
| Lighting | white and gold edges glow softly (bloom); the backgrounds are dark gradients; the world is darkened behind full menus. |

**Built from this (UIScreen / UIMotion, 2026-11-29):** each menu grows out of its bottom-bar button in 0.17 s and
shrinks back into it in 0.12 s (a glowing "ghost" box; measured in Studio: 68x63 at the button to 609x377 at the panel);
six white and accent streaks fly diagonally as it opens (0.4 s); a thin light line runs across the panel; sparkles keep
twinkling round the title and the edges while it is open; yellow buttons get a shine every few seconds; a hovered
button lifts and glows warm instead of darkening; the tab wipe is now a soft glassy band (0.36 s); the backdrop fades out
on close. **Not copied (a choice for the user):** the notice banner (the Ken notice is a dark bar with gold edges; ours
stay plain outlined text by the user's 2026-10-30 rule); the world showing behind full menus (ours stay solid, because
the coins and banners showed through).

## Background lines (2026-11-29)

User: "you cant really see the items in the background, because of the lines ... study the opacity of the lines, and how
the lines are animated ... the lines increasingly fade away, to highlight the items". Full-size frames of the store,
Macros and Stocks screens (`D:/ClaudeScratch/uistudy/lines`):

| What the clip does | Ours before | Built |
|---|---|---|
| Lines only at the EDGES: thin white and yellow slashes in the screen's corners, bright there, gone well before the middle | an even grid over the whole panel and wide stripes right across it | the panel grid fades out toward the middle (each line fainter the nearer the centre, and along its length); thin slash lines in two corners only, bright at the corner end, gone by a quarter of their length |
| Nothing crosses the hero item: Macros' big faint KEN logo sits in the middle, showing through the content panel | the grid was drawn on top of the faint picture; the head sat behind the radar chart, the backpack behind the body figure | the picture is drawn above the grid and the lines, below the menu's own things, in a clear place per menu (Inventory: through the item box; Shop: through the reveal box below its text; Ranks and Teleport: middle right; Stats: none, the card already shows the headshot) |
| Lines streak in bright as a menu opens, then settle faint; the item comes up | lines static | slashes slide in from beyond the corner (0.2 s) at full brightness, fade to rest (about 0.9 s), then drift slowly; the picture fades up as they settle (measured in Studio) |
| Lines keep clear of text | | slashes take the corners free of text: top right + bottom left by default, top left + bottom right for the Shop (`corners`) |
