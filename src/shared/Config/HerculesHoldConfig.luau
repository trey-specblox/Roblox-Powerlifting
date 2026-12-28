--!strict
--[[
	HerculesHoldConfig
	Shared / Config

	The Hercules Hold on the strongman beach (user 2026-12-07, GAME_DESIGN §45; study References/Hercules Hold
	Study.md). Two rigs FACE EACH OTHER across the sand: the players' rig, and the rare NPC's bigger, darker rig with
	chalk on the floor, a heap of chain and spotlights (user: "Not side by side, But facing each other. The one he
	spawns at is just laying down on the floor ... more indicators that its special ... chalk on the floor, or chains,
	or just overall bigger and has the spotlight"). When nobody holds a rig its columns lie fallen on the sandbags.

	The run: one very hard timing check after another, always at 105%, with NO pause and NO "good lift" screen between
	them; it lasts as long as the player keeps hitting them. The longest time is the best run (saved board, no rewards:
	user "Leaderboard only"). The server builds every check, judges every press and keeps the time.
]]

local HerculesHoldConfig = {}

-- Where on the strongman beach (CampusConfig.StrongmanBeach): (across, out) from the bay's middle, like its
-- equipment list. Each rig's FRONT (where its lifter faces) points at the other rig.
HerculesHoldConfig.Rigs = {
	Player = { across = 0, out = 34, faceOut = true, colourway = 1, scale = 1 }, -- faces the sea, toward his rig
	Npc = { across = 0, out = 66, faceOut = false, colourway = 2, scale = 1.25 }, -- faces back at it, across the sand
}

-- The model (HerculesHold_01) in studs at scale 1; HerculesHoldRigs and the server both read these.
HerculesHoldConfig.Model = {
	deckHeight = 0.9, -- the stage's top
	hingeX = 7.8, -- each column's hinge knuckle from the middle, along the stage
	hingeUp = 0.12, -- the knuckle's centre above the stage
	plinthHalf = 1.08, -- from the column's middle to its hinge edge (half the plinth + the shoe)
	eyeUp = 5.55, -- the chain's eye above the column's foot
	columnHeight = 8.3,
	-- How far the fallen columns are turned out: they rest on the sandbags (0.84 tall, on the stage).
	fallenDegrees = 83,
	-- The lean during the hold (the video: a slight V, kept from going further).
	holdLeanDegrees = 5,
	wobbleDegrees = 1.2, -- grows with the run (see wobbleGrowSeconds)
	wobbleGrowSeconds = 60,
	chainLength = 3.6, -- the chain mesh's own length along its X
}

-- Where the lifter stands: the middle of the mat, facing the rig's front.
HerculesHoldConfig.StandUp = 0.05

-- The run.
HerculesHoldConfig.IntensityPercent = 105 -- always (user: "always at 105%")
HerculesHoldConfig.TechniqueStat = 0 -- every player gets the same check, so the board is fair
HerculesHoldConfig.PhaseName = "DeadliftLockout" -- the timing check whose profile it borrows (same feel as every check)
HerculesHoldConfig.DisplayName = "HOLD"
HerculesHoldConfig.AheadCount = 2 -- checks sent before they are needed, so the next one starts the instant one is hit
HerculesHoldConfig.PressToleranceSeconds = 1.0 -- as SkillCheckConfig.PressTimeToleranceSeconds
HerculesHoldConfig.RiseSeconds = 1.4 -- the columns swing up and the chains go taut before the first check
HerculesHoldConfig.FallSeconds = 0.6
HerculesHoldConfig.ResultSeconds = 2.6 -- the time on screen after the columns fall, then the lifter steps off
HerculesHoldConfig.MaxRunSeconds = 3600 -- a cap for the board
HerculesHoldConfig.PromptDistance = 10

-- The saved board (TimedLeaderboard: one ordered store, key = UserId, value = tenths of a second).
-- CHANGING THE STORE NAME STARTS THE BOARD FROM EMPTY.
HerculesHoldConfig.Leaderboard = {
	AllTimeStore = "HerculesHold_AllTime_2", -- (reset 2026-12-27 with every save: PlayerDataService)
	WeeklyStorePrefix = "HerculesHold_2_Week_",
	StudioPrefix = "Studio_",
	TopCount = 10,
	TicksPerSecond = 10,
	MinSecondsToSave = 1,
	SaveRetries = 3,
	RefreshSeconds = 60,
	-- The board (a Champions Walk ClassBoard) stands at the players' rig's end, facing the gap between the rigs.
	across = 24, out = 50,
	header = "HERCULES HOLD",
	-- (the board's small lines, LeaderboardScreen; the footer goes with RefreshSeconds)
	subtitle = "LONGEST HOLDS OF ALL TIME",
	footer = "UPDATES EVERY MINUTE",
	-- The number 1's own character dances on a one-person podium beside the board (ChampionStatue): `aside` studs
	-- along the board from its middle (the board's post ends at 5.15 and a dancer reaches 3.3 sideways, so 9.0 leaves
	-- 0.55 clear), `forward` toward the viewer, the podium's top `top` studs up.
	champion = { aside = 9.0, forward = 0, top = 2.9 },
}

-- Sounds (ElevenLabs, art/sounds/hercules_sounds.json).
HerculesHoldConfig.Sounds = {
	Fall = { id = "rbxassetid://74603260758975", volume = 1.0 },
	Chain = { id = "rbxassetid://115509070185035", volume = 0.8 },
	Strain = { id = "rbxassetid://81158327426974", volume = 0.55 },
}

-- Animations (art/scripts/hercules_animations.py, uploaded 2026-12-07 with the user's OK).
HerculesHoldConfig.Animations = {
	Hold = "rbxassetid://108506480953829",
	Drop = "rbxassetid://125521696798080",
}

HerculesHoldConfig.RigTag = "HerculesRig"

return HerculesHoldConfig
