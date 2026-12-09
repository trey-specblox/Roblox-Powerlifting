--!strict
--[[
	MuscleLiftAnimations
	Shared / Config

	THE MUSCLE BODY'S OWN LIFTS (user 2026-12-08: "all animations should be based off the muscle bodies"; 2026-12-09:
	"have the bodies for the game to be only muscle"; GAME_DESIGN.md 38.2). The muscle body stands on its own skeleton,
	a different one for each weight class, so the cartoon body's lift animations do not fit it (the bar ran through its
	hips). Its lifts are solved for each body by art/scripts/station_animations.py and setup_animations.py with
	LIFTER_RIG=v2, kept in art/animations/Muscle, and uploaded with the user's OK ("Yes upload them", 2026-12-09).

	One SET per solved body: "<kg>_plain" (untrained) and "<kg>_max" (fully trained). Each has the three reps (the same
	6-second loop, stage times and bar windows as StationAnimationConfig's), the three meet set-ups and the squat
	re-rack. A lifter gets the set of the NEAREST solved class, "max" when their three lift levels average a half or
	more. Looks only: nothing here affects training or results.

	WRITTEN BY art/scripts/make_muscle_lift_config.py from art/animations/Muscle/uploaded_ids.txt. Do not edit the ids
	by hand: append the new upload's line to that file and run the script again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local MuscleLiftAnimations = {}

export type Set = {
	reps: { [string]: string },
	setups: { [string]: string },
	reracks: { [string]: string },
	-- Where the racked BENCH bar sits for this body, studs above the rack's floor: just under its own lockout
	-- (station_animations.py BAR_REST_BENCH_Y). Nil = not known: StationVisuals keeps its own rule.
	benchBarRest: number?,
}

MuscleLiftAnimations.Sets = {
	["53_plain"] = {
		reps = { Squat = "rbxassetid://74894468538325", Bench = "rbxassetid://130017844713028", Deadlift = "rbxassetid://77274898549036" },
		setups = { Squat = "rbxassetid://129980502835559", Bench = "rbxassetid://82088665452268", Deadlift = "rbxassetid://123877023357294" },
		reracks = { Squat = "rbxassetid://122675453549741" },
		benchBarRest = 3.214,
	},
	["53_max"] = {
		reps = { Squat = "rbxassetid://133241695991332", Bench = "rbxassetid://94439675236151", Deadlift = "rbxassetid://99541202424000" },
		setups = { Squat = "rbxassetid://127724711636226", Bench = "rbxassetid://77538337457815", Deadlift = "rbxassetid://125394651336776" },
		reracks = { Squat = "rbxassetid://129201134416945" },
		benchBarRest = 3.271,
	},
	["59_plain"] = {
		reps = { Squat = "rbxassetid://126673000441853", Bench = "rbxassetid://121138898023549", Deadlift = "rbxassetid://130253535238560" },
		setups = { Squat = "rbxassetid://76058132938834", Bench = "rbxassetid://119306948155374", Deadlift = "rbxassetid://84140601594403" },
		reracks = { Squat = "rbxassetid://80522043017313" },
		benchBarRest = 3.416,
	},
	["59_max"] = {
		reps = { Squat = "rbxassetid://130203998638219", Bench = "rbxassetid://78529861555686", Deadlift = "rbxassetid://125350391305518" },
		setups = { Squat = "rbxassetid://125600286287300", Bench = "rbxassetid://114953863524851", Deadlift = "rbxassetid://122000733938934" },
		reracks = { Squat = "rbxassetid://122059965036453" },
		benchBarRest = 3.480,
	},
	["83_plain"] = {
		reps = { Squat = "rbxassetid://103961418454125", Bench = "rbxassetid://122829839557975", Deadlift = "rbxassetid://75007865526234" },
		setups = { Squat = "rbxassetid://77597090244799", Bench = "rbxassetid://127190435585265", Deadlift = "rbxassetid://85086650390964" },
		reracks = { Squat = "rbxassetid://120946428766893" },
		benchBarRest = 3.492,
	},
	["83_max"] = {
		reps = { Squat = "rbxassetid://87038438829266", Bench = "rbxassetid://133259607181220", Deadlift = "rbxassetid://126366897276576" },
		setups = { Squat = "rbxassetid://120384064149568", Bench = "rbxassetid://81857688142956", Deadlift = "rbxassetid://91302569613985" },
		reracks = { Squat = "rbxassetid://134872428085086" },
		benchBarRest = 3.660,
	},
	["120_plain"] = {
		reps = { Squat = "rbxassetid://103226033592284", Bench = "rbxassetid://105920944976761", Deadlift = "rbxassetid://105032331756879" },
		setups = { Squat = "rbxassetid://77475179819919", Bench = "rbxassetid://108776706062758", Deadlift = "rbxassetid://103175812055760" },
		reracks = { Squat = "rbxassetid://92204769656025" },
		benchBarRest = 3.603,
	},
	["120_max"] = {
		reps = { Squat = "rbxassetid://92313912658996", Bench = "rbxassetid://131619702473554", Deadlift = "rbxassetid://125014185219935" },
		setups = { Squat = "rbxassetid://73523827322423", Bench = "rbxassetid://107039152073496", Deadlift = "rbxassetid://75044208737982" },
		reracks = { Squat = "rbxassetid://129430797416729" },
		benchBarRest = 3.927,
	},
} :: { [string]: Set }

-- The weight classes that have a set, lightest first.
MuscleLiftAnimations.Classes = { 53, 59, 83, 120 }

-- The set for a weight class (its kg) and the three lift levels (each 0..1), or nil when none is uploaded: the
-- nearest solved class, "max" when the levels average a half or more (else "plain", or whichever of the two exists).
function MuscleLiftAnimations.setFor(classKg: number?, levels: Vector3?): Set?
	local kg: number = if classKg then classKg else 59
	local trained = levels ~= nil and (levels.X + levels.Y + levels.Z) / 3 >= 0.5
	local best: number? = nil
	for _, solved in ipairs(MuscleLiftAnimations.Classes) do
		if best == nil or math.abs(solved - kg) < math.abs(best - kg) then
			best = solved
		end
	end
	if best == nil then
		return nil
	end
	local first = if trained then "max" else "plain"
	local second = if trained then "plain" else "max"
	return MuscleLiftAnimations.Sets[string.format("%d_%s", best, first)]
		or MuscleLiftAnimations.Sets[string.format("%d_%s", best, second)]
end

-- The set for `character`, or nil when it is not a muscle body (or nothing is uploaded).
function MuscleLiftAnimations.forCharacter(character: Instance): Set?
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	return MuscleLiftAnimations.setFor(if typeof(kg) == "number" then kg else nil,
		if typeof(levels) == "Vector3" then levels else nil)
end

-- `character`'s own rep of `lift`, or nil (not a muscle body, or that rep is not uploaded).
function MuscleLiftAnimations.repFor(character: Instance, lift: string): string?
	local set = MuscleLiftAnimations.forCharacter(character)
	local id = set and set.reps[lift]
	return if id and id ~= "" then id else nil
end

-- Every muscle body rep of `lift`, for telling which animation is playing (StationAnimationConfig.repIdsFor).
function MuscleLiftAnimations.repIds(lift: string): { string }
	local ids = {}
	for _, set in pairs(MuscleLiftAnimations.Sets) do
		local id = set.reps[lift]
		if id and id ~= "" then
			table.insert(ids, id)
		end
	end
	return ids
end

return MuscleLiftAnimations
