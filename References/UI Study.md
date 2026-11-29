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
2. Inventory: full screen, big item renders in a grid, a real character preview, no thin columns.
3. Attempt card: the weight and CONFIRM big; the rest one short line; the race as a small strip.
4. Meet world panels: no overlaps; LEAVE separate from its hint.
5. Stats and Ranks: same treatment as the pass (big numbers, clear rows, motion).
