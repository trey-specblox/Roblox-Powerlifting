--!strict
--[[
	StateArenaConfig
	Shared / Config

	The State Championship arena (GAME_DESIGN.md §36, user 2026-11-01): its own
	big domed venue, built from the user's reference photos (§36.1), with 4
	racks at most, a screen above each, and seats all round, and the State meet
	held in it (§36.4). Anyone may walk in and watch.

	All numbers [PROVISIONAL].
]]

local StateArenaConfig = {}

-- ------------------------------------------------ getting there and back

-- The invisible point in front of the entrance building's doors that carries the "Go to the State arena" prompt.
StateArenaConfig.EntranceTag = "StateArenaEntrance"
StateArenaConfig.PromptHoldSeconds = 0.5
StateArenaConfig.PromptDistanceStuds = 8

-- The entrance building on the campus (the round brick building with the dome; the arena inside does not change). It
-- stands on the campus ring (CampusConfig.Ring.centre) along EntranceAngleDegrees (the angle round the ring, as in
-- CampusConfig.Districts), its brick front (the doors, its front-most point) EntranceFrontStuds from the ring's middle,
-- facing the middle. 2026-12-07 (user: "Have every building fit in their designated triangle area ... i just want the
-- buildings to be big like the plaza or gym"; plan approved): the whole outside is the same model scaled up evenly by
-- EntranceScale (about 110 studs across -> about 138) and brought forward from 235 to 190. Same model: no new triangles.
StateArenaConfig.EntranceAngleDegrees = 135
StateArenaConfig.EntranceFrontStuds = 190
StateArenaConfig.EntranceScale = 1.25

-- Where the arena is built: far from the gym (about 2000 studs across round 0,0,0), the Local meet venue
-- (-X 4000) and the Mock Meet rooms (+X 4000), high up, so nobody walks in by accident.
StateArenaConfig.Origin = Vector3.new(0, 1000, 4000)

-- ------------------------------------------------ the arena

--[[
	The meet area (user 2026-11-01: spectators "cannot go any further" than its
	barricades; "only people who were actually competing in the meet should be
	able to go all around the meet"): hidden walls along the barricade lines and
	along the floor's wall behind the warm-up area, too high to jump over, in the
	collision group MeetBarrierGroup. A competing lifter's character is put in
	CompetitorGroup, which passes through them (StateArenaVenue.setCompetitor).
	The rest of the floor is open: spectators may hop the low wall from the stands.
]]
StateArenaConfig.MeetBarrierGroup = "StateMeetBarrier"
StateArenaConfig.CompetitorGroup = "StateMeetCompetitor"
StateArenaConfig.MeetBarrierHeightStuds = 60

-- The racks in a row across the floor (x), facing the main stand (-Z), and how far apart they are (a little over a banner's width and
-- a gap to walk through: user 2026-11-06, "separate the banners"). As many as a meet needs, up to this.
StateArenaConfig.MaxRacks = 4
StateArenaConfig.RackSpacingStuds = 34
-- One rack for every this many lifters signed up (user 2026-11-06).
StateArenaConfig.LiftersPerRack = 10

-- ------------------------------------------------ the State meet (§36.4)

-- The next meet is this long after the last one finished (user 2026-11-06), and when its sign-ups close before the start.
StateArenaConfig.CycleSeconds = 20 * 60
StateArenaConfig.SignUpClosesSeconds = 60
-- It needs this many qualified lifters. One is enough since 2027-01-01 (user: "I just don't have any players yea you can do
-- the computer lifters for state"): computer lifters fill the empty places, real players always come first, and beating
-- only computer lifters counts for less (GAME_DESIGN §37.2). Nationals never has them.
StateArenaConfig.MinimumLifters = 1
-- With fewer real lifters than this, computer lifters make up the number. Each has a rack of their own and lifts while the
-- players do (sharing the players' rack they made somebody alone sit 40 s a round, Studio 2027-01-01).
StateArenaConfig.FillToLifters = 4
-- In Studio, to test alone, without waiting. A lifter in Studio need not be qualified, unless the workspace attribute
-- StudioStateNeedsQualifying is on.
StateArenaConfig.StudioCycleSeconds = 120
StateArenaConfig.StudioSignUpClosesSeconds = 15
StateArenaConfig.StudioMinimumLifters = 1
-- The caller (user 2026-11-07): how a screen finds them, and what they say out loud (client MeetCallerVoice, Roblox's text to speech).
StateArenaConfig.CallerTag = "StateMeetCaller"
StateArenaConfig.CallerLineAttribute = "CallerLine"
StateArenaConfig.CallerVoiceId = "1"
StateArenaConfig.CallerVoiceSpeed = 1
StateArenaConfig.CallerVoiceVolume = 1
-- (A good lift's celebration on the platform: CelebrationConfig, each as long as its own animation.)
-- A lifter further than this from their rack when their turn comes is put back at once rather than walked.
StateArenaConfig.BringBackWalkStuds = 60

return StateArenaConfig
