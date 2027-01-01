# 1,000 pretend players (2027-01-01)

`python sim_players.py [how picky: 1] [seed] [log.csv]`. Prices, pay, odds, looks per crate, points and measured times are the game's own.
How people BEHAVE (kinds of players, how long they stay, what bores them, who comes back) is ASSUMED: see `TYPES` and `FUN`. The game had no
real players yet, so session length and return rates are guesses. Replace them with the real funnel numbers once people play.

What holds in all four runs (two seeds, less and more picky players):
- Two of three crates give a look the player already has. All four gear crates together hold 21 looks. After 10 crates 37% of the next ones are
  new, after 30 about 15%. (Pure arithmetic, no behaviour needed.)
- Racks are where most bored time comes from; cardio machines are dullest per visit.
- The tutorial with its first meet takes about 14 minutes: longer than a player who only looks around stays.
- Lift coach, 280,000 coins: about 4.5 hours of meets with nothing else bought.
