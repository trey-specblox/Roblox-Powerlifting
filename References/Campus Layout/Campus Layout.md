# Campus Layout

2026-12-02: user said "Yes, start it now" (before release). Claude's game-coordinate plan from this picture:
D:\ClaudeScratch\campus\layout_v1.py -> Campus_Layout_Game_v2.png (flipped front-to-back, not rotated, so the gym's
entrance faces the plaza; real measured footprints; the Local Meet hall and the Strongman Shed can't turn, so their
doors face south onto paths). Waiting for the user's OK on that plan before anything moves.

`Campus_Layout_v1_ChatGPT.webp`: the user's ChatGPT site plan (2026-12-02), made from Claude's prompt: buildings spread
out with gaps, a Central Plaza (brick paving, a stage), a Trading Center "market zone" with stalls and a pavilion north
of the plaza, light concrete walkways, lawns and trees. Matches the GAME_DESIGN §27 sketch (Central Plaza, Retail
Center with the trading area).

User, 2026-12-02: the map will be updated later "once we start building worlds, and sheffield"; probably release the
game first and make this part of the first update.

User, 2026-12-02: make the Central Plaza "pretty big", with even more leaderboards there: most donated, most meets,
most wins, etc. (A design item for when the plaza is built: which boards, all-time vs weekly, how each stat is
counted and saved; "most donated" needs a donation feature to exist first.)
User, 2026-12-02: "the players are gonna have statues of themselves" in the plaza (to design: presumably the top
players of each board as statues of their own avatar/lifter, updated as the boards change; how many, what pose,
what material, performance with many statues).

Notes from Claude's review of the picture (fix these when it is built):
- The plan has the gym at (0, -170) with its entrance facing NORTH. The real gym's entrance faces south (-Z) and its
  whole inside is built that way: turn the PLAN round 180 degrees instead of the gym (negate every x and z).
- The ground list and the picture disagree in places (the Central Plaza and the Market Zone overlap; several ground
  areas run under buildings: W Chews Court, the State Arena and Local Meet areas). Use the picture for zones and
  style; work out clean, non-overlapping coordinates when building.
- The Strongman Shed is built by the gym builder next to the gym and moves with it.
- Moving the Local Meet, State Arena, Nationals and W Chews entrance buildings is config-level, but every entrance
  teleport, floating name sign and cutscene spot must be retested.
- The trading SYSTEM (server-authoritative, GAME_DESIGN §26) is its own job with its own design approval; the Trading
  Center PLACE can be built first.
