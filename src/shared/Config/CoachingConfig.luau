--!strict
--[[
	CoachingConfig
	Shared / Config

	Getting coached (GAME_DESIGN §40.5, the user's design 2026-11-19 to 2026-11-23). The numbers both the server and the
	coach dialogue use:

		- every new player has the GYM OWNER as their basic coach, free
		- the three lift coaches (Squatavious, Benchamin, Sumo: QuestConfig.Coaches) cost Price coins, paid when you ask
		- then TRIAL 1, in your Mock Meet room: Trial1.Lifts good lifts IN A ROW of the coach's lift at
		  Trial1.PercentOfCn of your Competition Number; one miss fails it, and a fail means paying again
		- then TRIAL 2, in a real meet (free retries): 3/3 of the coach's lift, the third at Trial2.ThirdAtLeast of your
		  Competition Number or more, AND a top-Trial2.TopPlacesWithPlayers lift in that meet when other real players lift
		  in it, or the best one of the meet when only computer lifters do
		- then they're your coach, and you can make them your active coach (one at a time)

	The approved trials were written for the squat coach; the bench and deadlift coaches use the same rules on their own
	lift (Claude's reading, 2026-11-24).
]]

local CoachingConfig = {}

-- What hiring a lift coach costs (user 2026-11-23: "Yea that works let's do 28000": 12 hours of Local meets; every coin
-- number times 10 on 2026-12-24, CoinConfig).
CoachingConfig.Price = 280000

-- The basic coach every player starts with (user 2026-11-23: "set all new players with a basic coach like the gym owner").
CoachingConfig.OwnerId = "Owner"
-- body: his own figure (ClothesConfig.Bodies.CoachOwner, CoachLookConfig; the user's own coach, 2026-12-01).
CoachingConfig.Owner = { name = "The Gym Owner", title = "GYM OWNER", body = "CoachOwner" }

-- The lift coaches, in the order the dialogue and admin panel list them (QuestConfig.Coaches has their names).
CoachingConfig.Lifts = { "Squat", "Bench", "Deadlift" }

-- ReplicatedStorage folder of one dressed figure per lift coach (named by lift), for a lifter's screen to copy: your
-- chosen coach at your meets, seen by you only (CoachingService builds them, MeetCoachLook copies them).
CoachingConfig.FiguresFolder = "CoachFigures"

CoachingConfig.Trial1 = {
	Lifts = 10, -- good lifts in a row
	PercentOfCn = 1.0, -- of the Competition Number
}

CoachingConfig.Trial2 = {
	ThirdAtLeast = 1.05, -- the third attempt, of the Competition Number
	TopPlacesWithPlayers = 3, -- with other real players in the meet; with computer lifters only it must be the best
}

--[[
	COACH BONDS (GAME_DESIGN §40.5 "COACH BONDS IN DEPTH"; levelling CHANGED by the user 2026-11-28: "I don't like the
	fact that your way of extending the coach bond to a week is having a limit, just make it where it takes a lot of
	meets ... depending on the coach you have to get 3/3 on the specific lift the coach coaches, to get 1 level bond, and
	have stuff like quest that gives bond points, just increase the bond levels to like 100"). No daily limit:
		- a real meet where you go 3/3 on the ACTIVE coach's lift gives that coach PerfectLiftPoints (one level);
		  the gym owner (no lift of his own): 3/3 on any lift
		- finishing that coach's daily quest gives QuestPoints
	MaxLevel levels of PointsPerLevel: about 100 meets with a clean lift for the coach, a week or more for a regular
	player. Each level gives (lift coaches) GainsPerLevel more gains on the coach's lift, kept for good, and, while that
	coach is the active one, TechniquePerLevel easier minigames on that lift at meets; the gym owner gives CoinsPerLevel
	more coins from meets instead. Titles at TitleLevels; Coach Sumo's SUMO deadlift at Sumo.Level; the signature singlet
	at SingletLevel and the coach's look at MaxLevel come later (Blender models).
]]
CoachingConfig.Bond = {
	PointsPerLevel = 100,
	MaxLevel = 100,
	PerfectLiftPoints = 100, -- 3/3 on the coach's lift at a meet: one level
	QuestPoints = 50, -- the coach's daily quest done: half a level
	GainsPerLevel = 0.001, -- +10% at level 100 (user: "yea lets just do the +10%")
	TechniquePerLevel = 0.0015, -- +15% at level 100 (approved default)
	CoinsPerLevel = 0.001, -- the gym owner: +10% at level 100 (user: "instead of stats, just a money boost")
	SingletLevel = 50,
	-- level -> the title's words, "%s" = the coach's name (RankConfig "Bond<coach><level>")
	TitleLevels = { [20] = "%s'S STUDENT", [70] = "%s'S PROTEGE", [100] = "%s'S RIGHT HAND" },
}

-- Every coach with a bond: the gym owner and the three lift coaches.
CoachingConfig.BondCoaches = { "Owner", "Squat", "Bench", "Deadlift" }

-- THE SUMO DEADLIFT (user 2026-11-28): unlocked at Coach Sumo's bond level Level (approved as level 3 of 10, so 30 of
-- 100); with it the deadlift's typing game is TypingEasier easier and its lockout game LockoutHarder harder (approved
-- defaults: about 20% each).
CoachingConfig.Sumo = {
	Coach = "Deadlift",
	Level = 30,
	TypingEasier = 0.20,
	LockoutHarder = 0.20,
}
CoachingConfig.DeadliftStyles = { "Conventional", "Sumo" }

-- The bond level for `points` (0 to MaxLevel).
function CoachingConfig.bondLevel(points: number): number
	local bond = CoachingConfig.Bond
	if typeof(points) ~= "number" or points ~= points or points <= 0 then
		return 0
	end
	return math.min(bond.MaxLevel, math.floor(points / bond.PointsPerLevel))
end

--[[
	Where each lift coach stands with a player (saved as text):
		"none"     not paid
		"trial1"   paid; trial 1 (the Mock Meet room) still to pass
		"trial2"   trial 1 passed; trial 2 (a real meet) still to pass
		"hired"    their coach: can be made the active coach
]]
CoachingConfig.Stages = { "none", "trial1", "trial2", "hired" }

function CoachingConfig.isStage(value: any): boolean
	return typeof(value) == "string" and table.find(CoachingConfig.Stages, value) ~= nil
end

function CoachingConfig.isLift(value: any): boolean
	return typeof(value) == "string" and table.find(CoachingConfig.Lifts, value) ~= nil
end

assert(CoachingConfig.Price >= 0 and CoachingConfig.Price == math.floor(CoachingConfig.Price),
	"[CoachingConfig] Price must be a whole number of coins")
assert(CoachingConfig.Trial1.Lifts >= 1, "[CoachingConfig] Trial1.Lifts must be at least 1")

return CoachingConfig
