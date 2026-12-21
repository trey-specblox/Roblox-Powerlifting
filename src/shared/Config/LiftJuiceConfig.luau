--!strict
--[[
	LiftJuiceConfig
	Shared / Config

	The numbers behind how a meet lift FEELS (user 2026-12-20: "meets are very anti climatic, like there is no signs of
	struggle"; plan approved 2026-12-20 from References/Game Feel Study, effects 1-4). Display only: nothing here decides a
	lift. Used by client Lifting/LiftJuice (the lifter's own screen) and Meet/LiftWorldFx (bursts everyone near sees).

	1  THE GRIND       while the lift is going badly right now, the screen's edges close in dark red and pulse like a
	                   heartbeat, the camera trembles a little, the bar rattles and the crowd yells harder; it eases off
	                   as the lifter recovers
	2  GRADES          every timing press gets a word in the ring's middle (PERFECT / GOOD / EARLY / LATE), a spark per mash
	                   press, a spark per typed letter and a red shake per wrong one, a tick when the squat marker locks on
	3  LOCKOUT HIT     a made lift ends with a short soft white flash, a small camera kick and chalk off the hands; a
	                   deadlift set down or a bar racked throws dust and a ring on the platform for everyone near
	4  VERDICT LADDER  GOOD LIFT pops in; what it did (NEW BEST!, TAKES THE LEAD!...) takes over the meet card's banner:
	                   it pops in gold for a best with the kg gained, purple for a record, with sparks and photographers'
	                   flashes; a gym record also pulses the hall's light gold for everyone near
]]

local LiftJuiceConfig = {}

-- Effects only while the character is lifting at a meet (its MeetLift attribute): the gym's training racks stay calm.
LiftJuiceConfig.OnlyAtMeets = true

-- 1. THE GRIND -----------------------------------------------------------------------------------------------------
LiftJuiceConfig.Grind = {
	-- How fast "trouble" (0..1) follows what the minigame is doing: up quickly, down more slowly (per second).
	RiseRate = 3.2,
	FallRate = 1.4,
	-- A heavy attempt feels heavy from the start: trouble never drops under this share of (intensity - 85%) / 15%.
	HeavyFloor = 0.25,
	-- The power ring or the typing bar losing ground this fast (share of the whole per second) counts as full trouble.
	SlipForFull = 0.12,
	-- Gaining less than this (share per second) while mashing / typing also counts as some trouble (a slow grind).
	SlowGain = 0.05,
	SlowTrouble = 0.45,
	-- The squat's marker off the bar.
	OffBarTrouble = 0.85,
	-- The edges at full trouble: how far in they reach (share of the screen) and how dark (0 = clear, 1 = solid).
	EdgeReach = 0.2,
	EdgeStrength = 0.6,
	EdgeColour = Color3.fromRGB(96, 0, 6),
	-- The heartbeat pulse: beats per minute from calm to full trouble, and how much the edges swell on a beat.
	BeatsPerMinute = { 72, 150 },
	BeatSwell = 0.25,
	-- The edges never vanish in one frame when the lift ends: they lose at most this much a second (1 = full trouble), so
	-- the last beat fades out (user 2026-12-21, a phone).
	EdgeFadePerSecond = 1.6,
	-- Phones: how far in the rounded corners reach (share of the screen's height, at full trouble).
	CornerReach = 0.5,
	-- The camera tremble at full trouble (studs, degrees), and how often it changes direction (per second).
	TrembleStuds = 0.06,
	TrembleDegrees = 0.35,
	TrembleRate = 22,
	-- The crowd yells harder: one more shout from the bank every this many seconds while trouble is over CrowdFrom.
	CrowdFrom = 0.55,
	CrowdEverySeconds = 1.1,
	-- The bar rattle (an existing cue, the Sonniss "Sounds Of Bodybuilding" shake) every this many seconds over RattleFrom.
	RattleFrom = 0.6,
	RattleEverySeconds = 1.6,
}

-- 2. GRADES --------------------------------------------------------------------------------------------------------
LiftJuiceConfig.Grades = {
	-- The timing ring: a press this close to the zone's middle (share of half the zone) is PERFECT, the rest of the zone GOOD.
	PerfectShare = 0.5,
	Words = {
		Perfect = { text = "PERFECT!", colour = Color3.fromRGB(255, 205, 64), size = 46 },
		Good = { text = "GOOD", colour = Color3.fromRGB(255, 255, 255), size = 38 },
		Early = { text = "EARLY", colour = Color3.fromRGB(255, 96, 96), size = 32 },
		Late = { text = "LATE", colour = Color3.fromRGB(255, 96, 96), size = 32 },
	},
	-- The squat marker on the bar this long without a break: a tick and a spark (once per hold).
	LockedInSeconds = 1.2,
	-- Mash sparks: at most one per this many seconds (a fast masher makes ~12 presses a second).
	SparkGapSeconds = 0.05,
	-- A PERFECT press flashes the whole screen this faintly in gold.
	PerfectFlash = 0.12,
}

-- 3. LOCKOUT HIT ---------------------------------------------------------------------------------------------------
LiftJuiceConfig.Hit = {
	-- The flash: how strong (0..1 of white) and how long it fades.
	Flash = 0.38,
	FlashSeconds = 0.18,
	-- The camera kick: the lens narrows this many degrees and comes back over KickSeconds.
	KickDegrees = 3,
	KickSeconds = 0.32,
	-- A no lift: the colour drains (saturation) for a moment and the red edges flash.
	MissDesaturate = -0.65,
	MissSeconds = 0.9,
	MissEdge = 0.6,
	-- The reward sting follows the lockout by this much (seconds), so the two don't land on top of each other.
	SuccessDelay = 0.3,
	-- Dust and rings on the platform: only this close to the camera (studs).
	WorldCullStuds = 220,
}

-- DANGER: how close the lift is to failing (user 2026-12-20: "a noise that lifters would want to escape that
-- drastically increases momentum or fear the closer the lifter gets to failure"). From the minigame's clock and meter:
-- danger = (1 - done) x (Base + ClockWeight x clockUsed^1.5), times HoldingShare while not losing ground.
LiftJuiceConfig.Danger = {
	Base = 0.3,
	ClockWeight = 1.3,
	HoldingShare = 0.55,
	RiseRate = 1.6,
	FallRate = 3,
	-- The edges take this share of danger (the grind's own trouble still drives them fully).
	EdgeShare = 0.85,
	-- The danger drone starts above this and is full at 1; its speed (pitch) climbs across this range.
	SoundFrom = 0.25,
	Speed = { 0.9, 1.3 },
	-- Tunnel vision: the view blurs up to BlurMax over the last stretch of danger.
	BlurFrom = 0.8,
	BlurMax = 3,
}

-- HURT: a missed lift whose bar comes down on the lifter (squat folding onto the safeties, bench pinned): blur, red flash,
-- the crash. A dropped deadlift gets a lighter version.
LiftJuiceConfig.Hurt = {
	Blur = 18,
	Seconds = 1.7,
	Flash = 0.45,
	FlashSeconds = 0.6,
	FlashColour = Color3.fromRGB(190, 20, 20),
	Edge = 0.9,
	DroppedStrength = 0.4,
	-- Only a bar that lands this soon after the player's own miss counts.
	AfterMissSeconds = 8,
}

-- 4. VERDICT LADDER ------------------------------------------------------------------------------------------------
LiftJuiceConfig.Ladder = {
	-- The GOOD LIFT / NO LIFT banner pops from this scale to full, with a little overshoot.
	PopFrom = 0.55,
	PopSeconds = 0.26,
	-- What a meet's "moment" becomes. Tier 3 = a record (purple, hall light), 2 = a best (gold), 1 = other big moments.
	MomentTiers = {
		["NEW GYM RECORD!"] = 3,
		["NEW BEST!"] = 2,
		["TAKES THE LEAD!"] = 1,
		["STILL IN THE MEET!"] = 1,
		["MADE IT!"] = 1,
	} :: { [string]: number },
	-- Any other moment ("UP TO 2ND!", "OVER THE LIMIT!") is tier 1.
	-- The card banner's look per tier: its slab, its text, and the sparks off it.
	TierLooks = {
		{ slab = Color3.fromRGB(255, 255, 255), text = Color3.fromRGB(16, 18, 30), spark = Color3.fromRGB(255, 255, 255) },
		{ slab = Color3.fromRGB(250, 206, 36), text = Color3.fromRGB(16, 18, 30), spark = Color3.fromRGB(255, 220, 90) },
		{ slab = Color3.fromRGB(118, 64, 206), text = Color3.fromRGB(255, 255, 255), spark = Color3.fromRGB(205, 170, 255) },
	},
	-- More "!" the bigger it is (Bee Swarm's ladder): the moment's own "!" is replaced by this many.
	Bangs = { 1, 2, 3 },
	-- The meet card shows once the minigame has cleared: the moment waits for it this long at most.
	WaitForCardSeconds = 6,
	-- Photographers' flashes from the crowd per tier (screen dots, lifter's own screen).
	PhotoFlashes = { 0, 7, 14 },
	-- A gym record: the hall's light pulses gold for everyone this close to the lifter (studs).
	RecordPulseStuds = 200,
	RecordTint = Color3.fromRGB(255, 214, 140),
	RecordPulseSeconds = 1.6,
}

--[[
	SOUNDS made for these effects (ElevenLabs Sound Effects, user-approved 2026-12-20). An empty id is skipped: the
	effects still show. The bar rattle and the crowd's shouts reuse MeetSoundConfig cues.
]]
LiftJuiceConfig.Sounds = {
	Heartbeat = { id = "rbxassetid://121873211966927", volume = 0.55 },
	Perfect = { id = "rbxassetid://123717438367501", volume = 0.6 },
	Good = { id = "rbxassetid://96568665641901", volume = 0.45 },
	Miss = { id = "rbxassetid://80479554662210", volume = 0.5 },
	Typed = { id = "rbxassetid://89485411541662", volume = 0.25 },
	Lockout = { id = "rbxassetid://115198716746517", volume = 0.7 },
	Photos = { id = "rbxassetid://100009448219083", volume = 0.5 },
	-- (made 2026-12-20, second batch: user's feedback round)
	DangerLoop = { id = "rbxassetid://138771956527518", volume = 0.7 },
	Rattle = { id = "rbxassetid://129313964034423", volume = 0.55 },
	Success = { id = "rbxassetid://121784300908637", volume = 0.75 },
	Fail = { id = "rbxassetid://92810443420635", volume = 0.7 },
	Hurt = { id = "rbxassetid://119443578456214", volume = 0.8 },
}

return LiftJuiceConfig
