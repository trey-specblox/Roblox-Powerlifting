--!strict
--[[
	StationAnimationConfig
	Shared / Config

	The station rep animations (GAME_DESIGN.md §34.12 decision 15: slow repeating
	reps). They are made by art/scripts/station_animations.py, exported to
	art/animations/Station_<Lift>.rbxmx, and published to Roblox from Studio
	(Insert from File -> right-click the KeyframeSequence -> Save to Roblox).

	Paste each published ID below as "rbxassetid://<number>". An empty ID means
	that lift has no animation yet: the lifter keeps the still station position
	and the bar stays where it rests. Visual only; nothing here affects training.
]]

local MuscleLiftAnimations = require(script.Parent:WaitForChild("MuscleLiftAnimations"))

local StationAnimationConfig = {}

-- Published 2026-10-19 from art/animations/Station_<Lift>.rbxmx under the GROUP
-- that owns the game (529442797). An animation owned by anyone else (even the
-- group's owner personally) will not play in this game.
StationAnimationConfig.AnimationIds = {
	Squat = "rbxassetid://93862678697152",
	Bench = "rbxassetid://126821600085932",
	Deadlift = "rbxassetid://121881660138525",
} :: { [string]: string }

--[[
	When the bar is in the lifter's hands, in seconds into the 6-second loop.
	A lift not listed holds the bar the whole time (squat: on the back; bench).
	Deadlift: gripped at 1.6 s, set down at 4.3 s (station_animations.py
	DEADLIFT_BAR_HELD); otherwise the bar lies on the floor.
]]
StationAnimationConfig.BarHeldWindows = {
	Deadlift = { { 1.6, 4.3 } },
} :: { [string]: { { number } } }

--[[
	THE MEET LIFTS (GAME_DESIGN §37.5, user 2026-11-01): a meet plays the same
	reps ONE STAGE AT A TIME instead of looping, so the lifter does the lift the
	minigame is playing. Seconds into the 6-second loop (station_animations.py
	SQUAT_PHASES, BENCH_PHASES, DEADLIFT_PHASES):
		setup     the pose on arriving (from, to: played once; equal = held still)
		phases    one stretch per minigame phase. A player's FIRST phase follows
		          that minigame's live progress (MeetLiftProgress, user
		          2026-11-02: the character moves only as the meter fills, and
		          stands still when it slips back); a computer lifter's moves over
		          its time. The second phase is the pause before the command (a
		          timing check has no progress).
		finish    after a good lift: standing up / pressing / lockout and lowering
	Squat: 0.6 standing, 1.9 at the bottom, 2.1 to 3.1 stand up. Bench: 0.6 at
	lockout, 2.0 on the chest (still until 2.2), 2.2 to 3.0 press. Deadlift: 0.5 to
	1.8 hinge down and set, 1.8 to 2.2 pull to mid-thigh, above the knees (NOT locked out:
	user 2026-11-02, "why am i even locked out before i do the lock out game?"),
	held there straining through the lockout game, then 2.2 to 4.2: lock out
	(2.9), hold, lower.
]]
export type MeetStages = {
	setup: { number },
	phases: { { number } },
	finish: { number },
}
--[[
	THE MEET SETUPS (GAME_DESIGN §37.5, user 2026-11-08: "On squat im basically teleporting inside the bar, no unrack
	animation either on squat and bench. No walk up animation, no sitting down animation"), made after the SBD
	Sheffield 2026 video by art/scripts/setup_animations.py. Each plays once from where the walk out ends
	(MeetLiftAnimation.approachFor) and ends on the meet's rep pose above (MeetStages[lift].setup), so the lift carries
	straight on:
		Squat     two steps up, grip the bar wide, duck under it, brace, stand it up, three steps back, set
		Bench     turn round, back up to the bench, sit on its end, lie back, slide up, grip, the hand-off to arms' length
		Deadlift  set the feet, stand tall and breathe, hinge down, grip (right hand, then left), set
	The root part stands at the lift's spot all along; the walking is in the animation. `barHeldAt`: when the bar
	leaves its rest and is in the hands (the J-cups for squat and bench; the deadlift's stays on the floor until the
	lift). An empty id: no setup, the lifter is put at the bar as before.
]]
export type Setup = { id: string, length: number, barHeldAt: number }
StationAnimationConfig.Setups = {
	Squat = { id = "rbxassetid://105312305574023", length = 6.7, barHeldAt = 3.1 },
	Bench = { id = "rbxassetid://73983066055996", length = 6.9, barHeldAt = 5.4 },
	Deadlift = { id = "rbxassetid://136288103219025", length = 3.3, barHeldAt = 3.3 },
} :: { [string]: Setup }

--[[
	QUICK SETUPS (user 2026-12-24: "its akward because its the basic animation but with a extra step in front"): an entrance
	can go straight into the lift with a set-up of its own (EntranceConfig `quickSetup`). It shows only these stretches of the
	set-up above, `from` to `to` of it in `seconds`; before each one the lifter is gone for QuickGapSeconds (the walk's own
	scene covers it: client Meet/EclipseWalk). ShadowStep: up out of the floor under the bar, stand it up; gone with the bar;
	up again in the squat stance.
]]
export type QuickPart = { from: number, to: number, seconds: number }
StationAnimationConfig.QuickGapSeconds = 0.36
StationAnimationConfig.QuickSetups = {
	ShadowStep = {
		Squat = { { from = 2.6, to = 3.9, seconds = 1.05 }, { from = 6.2, to = 6.7, seconds = 0.45 } },
		Bench = { { from = 4.9, to = 6.9, seconds = 1.8 } },
		Deadlift = { { from = 2.2, to = 3.3, seconds = 0.95 } },
	},
	-- (the Gold Gale set's: a puff of smoke, and there; client Meet/SenpuWalk)
	PuffIn = {
		Squat = { { from = 2.6, to = 3.9, seconds = 1.05 }, { from = 6.2, to = 6.7, seconds = 0.45 } },
		Bench = { { from = 4.9, to = 6.9, seconds = 1.8 } },
		Deadlift = { { from = 2.2, to = 3.3, seconds = 0.95 } },
	},
	-- (the Golden King set's: a curl of cloud snaps shut, and opens at the bar; client Meet/WukongWalk)
	LeapIn = {
		Squat = { { from = 2.6, to = 3.9, seconds = 1.05 }, { from = 6.2, to = 6.7, seconds = 0.45 } },
		Bench = { { from = 4.9, to = 6.9, seconds = 1.8 } },
		Deadlift = { { from = 2.2, to = 3.3, seconds = 0.95 } },
	},
} :: { [string]: { [string]: { QuickPart } } }
-- (the Warrior Queen set's: petals of flame shut round her, and open at the bar; client Meet/QueenWalk)
StationAnimationConfig.QuickSetups.FireIn = StationAnimationConfig.QuickSetups.LeapIn

--[[
	QUICK RE-RACKS (user 2026-12-24: "there is a lot of pauses"): the same entrance takes the bar back in one step instead of
	walking it in. In seconds from the start; each step hides the lifter for QuickGapSeconds from `off`: the squat goes with
	the bar (`bar`) to `jumpTo` of the re-rack below, just before the bar sits; the last one is out to the lift spot, clear
	of the bar. Drawn by client Meet/ShadowLeaves DarkRack.
]]
export type QuickRerack = { steps: { { off: number, bar: boolean? } }, jumpTo: number? }
StationAnimationConfig.QuickReracks = {
	ShadowStep = {
		Squat = { steps = { { off = 0.12, bar = true }, { off = 0.86 } }, jumpTo = 2.50 },
		Bench = { steps = { { off = 1.30 } } },
	},
	PuffIn = {
		Squat = { steps = { { off = 0.12, bar = true }, { off = 0.86 } }, jumpTo = 2.50 },
		Bench = { steps = { { off = 1.30 } } },
	},
	LeapIn = {
		Squat = { steps = { { off = 0.12, bar = true }, { off = 0.86 } }, jumpTo = 2.50 },
		Bench = { steps = { { off = 1.30 } } },
	},
} :: { [string]: { [string]: QuickRerack } }
StationAnimationConfig.QuickReracks.FireIn = StationAnimationConfig.QuickReracks.LeapIn

--[[
	THE RE-RACKS (user 2026-11-15: "the lifter HAS to unrack, and rack the bar themselves ... i should not be seeing the
	lifter magically lift the bar out the rack, making it look like the spotters are doing it for them"): after a good
	squat or bench the lifter puts the bar back himself, his own set-up played backwards (art/scripts/
	reverse_animation.py): squat, walk the bar forward into the rack, bend to set it in the J-cups, dip out from under it,
	hands off, step back; bench, press it back over the hooks and set it down, hands off, slide down, sit up, stand. It
	starts on the rep's finishing pose (= the set-up's end) and ends on the set-up's first pose, standing at the approach
	spot (MeetLiftAnimation.approachFor). `barRackedAt`: the bar sits in the rack and leaves the hands. An empty id: the
	old code-driven re-rack.
]]
export type Rerack = { id: string, length: number, barRackedAt: number }
StationAnimationConfig.Reracks = {
	Squat = { id = "rbxassetid://129712664822259", length = 5.36, barRackedAt = 2.88 },
	Bench = { id = "rbxassetid://86978827927727", length = 5.75, barRackedAt = 1.25 },
} :: { [string]: Rerack }

-- Where the squat bar sits on the upper back, in the UpperTorso's own space: this height (above its centre) on every
-- build, at the build's back depth (ClothesConfig.Bodies[build].squatBarRest), centred. From the torso rig's
-- SQUAT_BAR_REST (4.30 above the floor standing, UpperTorso centre at 3.62; station_animations.py). The bar is drawn
-- there whenever it is held on the back, not between the hands (whose small offsets left it floating or sinking).
StationAnimationConfig.SquatBarOnBackY = 0.68

StationAnimationConfig.MeetStages = {
	Squat = { setup = { 0.6, 0.6 }, phases = { { 0.6, 1.9 }, { 1.9, 2.1 } }, finish = { 2.1, 3.1 } },
	Bench = { setup = { 0.6, 0.6 }, phases = { { 0.6, 2.0 }, { 2.0, 2.2 } }, finish = { 2.2, 3.0 } },
	Deadlift = { setup = { 0.5, 1.8 }, phases = { { 1.8, 2.2 }, { 2.2, 2.2 } }, finish = { 2.2, 4.2 } },
} :: { [string]: MeetStages }

--[[
	THE FAIL ANIMATIONS (GAME_DESIGN §37.5 "The fail animations", 2026-11-02):
	one for each part of each lift (a lift's two parts are its two minigames).
	Made by art/scripts/fail_animations.py, exported to
	art/animations/Fail_<Lift>_<Part>.rbxmx, published from Studio under the
	group (as above; published by the user 2026-11-02), and pasted here as
	"rbxassetid://<number>". An empty ID plays nothing: the lifter holds where
	the lift stopped, and the spotters still take the bar.
		length   seconds, ending standing (bench: lying, relaxed)
		release  when the bar leaves the hands, seconds in (the spotters take it,
		         or the deadlift is set down); after it the bar goes back to its rest
		catch    when the spotters get their hands on the bar (nil: no catch)
	Keep these in step with fail_animations.py FAILS.
]]
export type Fail = { id: string, length: number, release: number, catch: number?, set: string? } -- (set: a SetFails id)
StationAnimationConfig.Fails = {
	Squat = {
		{ id = "rbxassetid://81669699419021", length = 5.0, release = 1.3, catch = 0.9 }, -- 1: "Lost it on the way down"
		{ id = "rbxassetid://127355917928131", length = 5.6, release = 2.6, catch = 2.1 }, -- 2: "Stuck in the hole"
	},
	Bench = {
		{ id = "rbxassetid://113355201928662", length = 4.4, release = 2.2, catch = 1.5 }, -- 1: "Crushed on the way down"
		{ id = "rbxassetid://97241625341159", length = 4.4, release = 2.8, catch = 2.2 }, -- 2: "Stalls on the press"
	},
	Deadlift = {
		-- Both remade and published 2026-11-03 with art/scripts/upload_animations.py.
		{ id = "rbxassetid://102994355971293", length = 4.8, release = 2.55, catch = nil }, -- 1: "Won't break the floor"
		{ id = "rbxassetid://117185101686132", length = 3.8, release = 1.45, catch = nil }, -- 2: "Can't lock out"
	},
} :: { [string]: { Fail } }

--[[
	THE FAIL STYLES (user 2026-11-11: "Replace the failure itself", three styles, played at every meet): each a full set
	of the six fails, made by art/scripts/fail_styles.py (Fail_<Style>_<Lift>_<Part>), won at the celebration NPC's spin
	(CelebrationSpinService, by `rarity`) and saved per player (ProfileOperations.getFailStyle). Same fields as Fails;
	"Default" is everyone's (the Fails above). Keep these in step with fail_styles.py STYLES.
]]
export type FailStyle = { name: string, rarity: string, description: string, fails: { [string]: { Fail } } }
StationAnimationConfig.FailStyles = {
	Bailout = {
		name = "BAIL-OUT",
		rarity = "Common",
		description = "Quick escapes: dumps the squat off the back, lets go at once on the bench, drops the deadlift fast.",
		fails = {
			Squat = {
				{ id = "rbxassetid://106850036812375", length = 3.4, release = 0.6, catch = 0.5 },
				{ id = "rbxassetid://72918566908918", length = 3.4, release = 0.55, catch = 0.45 },
			},
			Bench = {
				{ id = "rbxassetid://70593171958010", length = 3.0, release = 0.7, catch = 0.45 },
				{ id = "rbxassetid://93092191213960", length = 3.0, release = 0.8, catch = 0.55 },
			},
			Deadlift = {
				{ id = "rbxassetid://76480209643361", length = 3.4, release = 0.9, catch = nil },
				{ id = "rbxassetid://130968947204433", length = 3.0, release = 0.35, catch = nil },
			},
		},
	},
	Grinder = {
		name = "GRINDER",
		rarity = "Uncommon",
		description = "Long, shaking grinds that get so close, then give out at the last moment.",
		fails = {
			Squat = {
				{ id = "rbxassetid://111918538065548", length = 5.2, release = 3.6, catch = 3.2 },
				{ id = "rbxassetid://135544922972092", length = 5.6, release = 3.8, catch = 3.4 },
			},
			Bench = {
				{ id = "rbxassetid://111173022815442", length = 4.6, release = 3.4, catch = 3.1 },
				{ id = "rbxassetid://73984540733659", length = 4.6, release = 3.3, catch = 2.9 },
			},
			Deadlift = {
				{ id = "rbxassetid://76643900124672", length = 4.8, release = 2.9, catch = nil },
				{ id = "rbxassetid://72473494713818", length = 3.9, release = 2.7, catch = nil },
			},
		},
	},
	Dramatic = {
		name = "DRAMATIC",
		rarity = "Rare",
		description = "Big collapses and frustration: floor slaps, head in hands, flopped out on the bench.",
		fails = {
			Squat = {
				{ id = "rbxassetid://122838350921224", length = 5.6, release = 1.3, catch = 0.9 },
				{ id = "rbxassetid://113791706475144", length = 5.6, release = 2.6, catch = 2.1 },
			},
			Bench = {
				{ id = "rbxassetid://71385575314013", length = 4.6, release = 2.2, catch = 1.5 },
				{ id = "rbxassetid://121051068138432", length = 4.6, release = 2.8, catch = 2.2 },
			},
			Deadlift = {
				{ id = "rbxassetid://113427254731337", length = 4.8, release = 3.0, catch = nil },
				{ id = "rbxassetid://71949595917767", length = 3.9, release = 1.45, catch = nil },
			},
		},
	},
} :: { [string]: FailStyle }
StationAnimationConfig.FailStyleOrder = { "Default", "Bailout", "Grinder", "Dramatic" }
-- The default set's own card text (it isn't in FailStyles).
StationAnimationConfig.DefaultFailStyle = {
	name = "STANDARD",
	rarity = "Default",
	description = "The usual misses: lost on the way down, stuck in the hole, crushed, stalled, won't break the floor.",
}

--[[
	The gear sets' own fails (References/Last Ferry Set Design.md): the usual misses, with the set's scene acted over them on
	every player's screen (`acted`, client Meet/SetMoves). Won at Hype Man's spin, all Legendary (LoadoutConfig.spinPool); never on computer lifters.
]]
export type SetFail = { name: string, rarity: string, description: string, acted: string, from: string, picture: string?,
	soundtrack: string?, soundOut: number?, sounds: { [string]: string }?, crush: Crush? }
-- (crush: no fail animation at all. The lifter holds where the lift stopped, something comes down on them `release` seconds in, and
--  at `movesAt`, out of sight, they are stood clear of the bar; the scene is `length` long)
-- (`plays`: the usual fail does begin, and they are gone from under the bar as it leaves the hands: all three count from then)
export type Crush = { release: number, movesAt: number, length: number, plays: boolean? }
-- (soundtrack: one track for every lift, started so that its second `soundOut` falls on the release; sounds: short ones the
--  scene plays itself)
StationAnimationConfig.SetFails = {
	LampGoesOut = {
		name = "LAMP GOES OUT", rarity = "Legendary", acted = "LampFail", from = "Halden", picture = "rbxassetid://70903195188414",
		description = "A brass lantern stands at the corner of the platform. As the lift slips it gutters and dies. Wear the Otter Half Mask and it slides down over your face.",
		soundtrack = "rbxassetid://130535068767299", soundOut = 3.2,
		sounds = { mask = "rbxassetid://84517739888415", laugh = "rbxassetid://99339627475011" },
	},
	DroppedTheBeat = {
		name = "DROPPED THE BEAT", rarity = "Legendary", acted = "HoopFail", from = "Rorik", picture = "rbxassetid://73281819273507",
		description = "A brass drum hoop spins on its edge at the corner of the platform. As the lift slips it wobbles, rattles and falls flat. You slap the beat on your thigh: wrong. Then right.",
		soundtrack = "rbxassetid://103553494366500", soundOut = 3.2,
		sounds = { wrong = "rbxassetid://106612928747347", right = "rbxassetid://95718612138525" },
	},
	TheDarkLetsGo = {
		name = "THE DARK LETS GO", rarity = "Legendary", acted = "DarkFail", from = "Ryo", picture = "rbxassetid://70825829359418",
		description = "Black columns climb round the platform as you fight for it. The lift slips and they shatter into flakes. You look at your empty hand, and close it.",
		soundtrack = "rbxassetid://122283999305057", soundOut = 3.2,
	},
	OneMoreTime = {
		name = "ONE MORE TIME", rarity = "Legendary", acted = "GaleFail", from = "Senpu", picture = "rbxassetid://122339862630416", soundtrack = "rbxassetid://78569248465108", soundOut = 3.2,
		crush = { release = 0, movesAt = 0.35, length = 0.95, plays = true },
		description = "The gold round you flickers and goes out as the lift slips. A burst of smoke, and there is nobody under the bar: you are out in front of it, going down on your knees. A fist into the floor, the headband tied tight again, and you are gone.",
	},
	UnderTheMountain = {
		name = "UNDER THE MOUNTAIN", rarity = "Legendary", acted = "MountainFail", from = "Wukong", picture = "rbxassetid://123724188119541", soundtrack = "rbxassetid://116749690926227", soundOut = 3.95,
		crush = { release = 0.90, movesAt = 1.45, length = 4.70 },
		description = "Before you can even miss it, a mountain comes down on you, the bar and the spotters. Silence. Then a thread of gold in the rock, and it bursts, and you are very, very angry. The spotters are very, very flat.",
	},
	TheFireGoesOut = {
		name = "THE FIRE GOES OUT", rarity = "Legendary", acted = "FireFail", from = "Brunhild", picture = "rbxassetid://128355984432411", soundtrack = "rbxassetid://136210142964574", soundOut = 2.0,
		-- (server GearModes changes her into the plain singlet 0.72 after the release)
		crush = { release = 0, movesAt = 0.10, length = 2.30, plays = true },
		description = "The fire goes out and the dress falls to ash. You yawn, still frowning, and fall asleep standing up. The spotters catch your shield with you on it. They look at each other. They start running.",
	},
} :: { [string]: SetFail }
-- The crush of `fail`, if it is one of those.
function StationAnimationConfig.crushOf(fail: Fail?): Crush?
	local set = fail and fail.set and StationAnimationConfig.SetFails[fail.set]
	local crush = set and set.crush
	if crush and crush.plays and fail then
		return { release = fail.release, movesAt = fail.release + crush.movesAt, length = fail.release + crush.length, plays = true }
	end
	return crush
end
StationAnimationConfig.SetFailOrder = { "LampGoesOut", "DroppedTheBeat", "TheDarkLetsGo", "OneMoreTime", "UnderTheMountain", "TheFireGoesOut" }

-- A fail style of any kind by its id (its name, rarity, description), or nil.
function StationAnimationConfig.failStyle(id: string): any
	return if id == "Default" then StationAnimationConfig.DefaultFailStyle
		else StationAnimationConfig.FailStyles[id] or StationAnimationConfig.SetFails[id]
end

-- The fail animation for `lift` failed in part `part` (1 or 2; anything else counts as the nearest), in fail style
-- `style` (a FailStyles id; the default set for nil, "Default" or an unknown one).
function StationAnimationConfig.failFor(lift: string, part: number, style: string?): Fail?
	if style and StationAnimationConfig.SetFails[style] then
		local usual = StationAnimationConfig.failFor(lift, part)
		return if usual then { id = usual.id, length = usual.length, release = usual.release, catch = usual.catch, set = style } else nil
	end
	local chosen = if style then StationAnimationConfig.FailStyles[style] else nil
	local fails = if chosen then chosen.fails[lift] else StationAnimationConfig.Fails[lift]
	if fails == nil or #fails == 0 then
		return nil
	end
	return fails[math.clamp(part, 1, #fails)]
end

function StationAnimationConfig.isBarHeld(lift: string, timePosition: number): boolean
	local windows = StationAnimationConfig.BarHeldWindows[lift]
	if windows == nil then
		return true
	end
	for _, window in ipairs(windows) do
		if timePosition >= window[1] and timePosition < window[2] then
			return true
		end
	end
	return false
end

--[[
	THE SUMO DEADLIFT (GAME_DESIGN §40.5, user 2026-11-28; Coach Sumo's bond unlocks it, CoachingConfig.Sumo): made by
	art/scripts/sumo_animations.py from References/Meet Study/Sheffield V Study.md §7, uploaded 2026-11-28 with the user's
	OK. The rep has the SAME stage times as the conventional deadlift (MeetStages.Deadlift, BarHeldWindows.Deadlift), so a
	sumo lifter's meet plays it in place of AnimationIds.Deadlift; the setup is one of `setups` (A: belt tug and the
	"gunslinger" stance; B: steps straight in, grips, resets once), each ending on the rep's set pose. `fails`: the sumo
	fail animations, by fail style ("Default" and FailStyles' keys), each the same part as the conventional one.
]]
export type SumoSet = { animationId: string, setups: { Setup }, fails: { [string]: { Fail } } }
StationAnimationConfig.Sumo = {
	animationId = "rbxassetid://111141818622985",
	setups = {
		{ id = "rbxassetid://118531447667614", length = 6.6, barHeldAt = 6.6 },
		{ id = "rbxassetid://117222520951113", length = 6.8, barHeldAt = 6.8 },
	},
	-- (art/scripts/sumo_fails.py, from the Sheffield V misses; uploaded 2026-11-28 with the user's OK. Part 2 lowers the
	-- bar with the hands, so `release` is when it touches the floor: MeetSoundConfig.fallSeconds("DeadliftSumo") is 0.)
	fails = {
		Default = {
			{ id = "rbxassetid://93862613569064", length = 4.8, release = 2.55, catch = nil }, -- won't break the floor
			{ id = "rbxassetid://138420911149708", length = 3.8, release = 1.85, catch = nil }, -- an inch short, soft knees
		},
		Bailout = {
			{ id = "rbxassetid://79780734300613", length = 3.4, release = 0.9, catch = nil },
			{ id = "rbxassetid://129918483111551", length = 3.0, release = 0.5, catch = nil },
		},
		Grinder = {
			{ id = "rbxassetid://122655021654435", length = 4.8, release = 2.9, catch = nil },
			{ id = "rbxassetid://78016433000414", length = 3.9, release = 2.7, catch = nil },
		},
		Dramatic = {
			{ id = "rbxassetid://77574980123878", length = 4.8, release = 3.0, catch = nil },
			{ id = "rbxassetid://134669340905009", length = 3.9, release = 1.8, catch = nil },
		},
	},
} :: SumoSet

-- The sumo version of conventional deadlift fail `fail` (the same style and part), or `fail` itself until it is made.
function StationAnimationConfig.sumoFailFor(fail: Fail): Fail
	local function find(list: { Fail }?, style: string): Fail?
		for index, candidate in ipairs(list or {}) do
			if candidate.id == fail.id then
				local sumoList = StationAnimationConfig.Sumo.fails[style]
				local sumoFail = sumoList and sumoList[index]
				return if sumoFail and sumoFail.id ~= "" then sumoFail else nil
			end
		end
		return nil
	end
	local found = find(StationAnimationConfig.Fails.Deadlift, "Default")
	if found then
		return found
	end
	for key, style in pairs(StationAnimationConfig.FailStyles) do
		found = find(style.fails.Deadlift, key)
		if found then
			return found
		end
	end
	return fail
end

-- Which missed lift `fail` is, "<Style>_<Lift>_<part>" (Default_Squat_1, Grinder_DeadliftSumo_2), or nil when it is not
-- one of ours: a muscle body plays its own version of it (MuscleLiftAnimations.failFor).
function StationAnimationConfig.failKey(fail: Fail): string?
	local function find(list: { Fail }, name: string): string?
		for part, candidate in ipairs(list) do
			if candidate.id == fail.id then
				return string.format("%s_%d", name, part)
			end
		end
		return nil
	end
	for lift, list in pairs(StationAnimationConfig.Fails) do
		local key = find(list, "Default_" .. lift)
		if key then
			return key
		end
	end
	for style, set in pairs(StationAnimationConfig.FailStyles) do
		for lift, list in pairs(set.fails) do
			local key = find(list, style .. "_" .. lift)
			if key then
				return key
			end
		end
	end
	for style, list in pairs(StationAnimationConfig.Sumo.fails) do
		local key = find(list, style .. "_DeadliftSumo")
		if key then
			return key
		end
	end
	return nil
end

-- Every rep animation of `lift` (the deadlift's conventional and sumo ones, and the muscle bodies' own reps:
-- MuscleLiftAnimations, the same loop and bar windows), for telling which is playing.
function StationAnimationConfig.repIdsFor(lift: string): { string }
	local ids = {}
	local id = StationAnimationConfig.AnimationIds[lift]
	if id and id ~= "" then
		table.insert(ids, id)
	end
	if lift == "Deadlift" and StationAnimationConfig.Sumo.animationId ~= "" then
		table.insert(ids, StationAnimationConfig.Sumo.animationId)
	end
	for _, muscleId in ipairs(MuscleLiftAnimations.repIds(lift)) do
		table.insert(ids, muscleId)
	end
	return ids
end

return StationAnimationConfig
