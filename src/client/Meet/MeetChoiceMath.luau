--!strict
--[[
	MeetChoiceMath
	Client / Meet

	What the meet's panels say about a weight (user 2026-12-20: "telling the lifter what the user needs to win or get 2nd
	or get 3rd or what points u gain or how much you gain"), worked out from what the server sent (MeetState with its
	RaceView, Standings) and the shared rules. Pure sums for the screen: the server decides the place, the points and
	every payment.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local MeetFolder = Shared:WaitForChild("Meet")
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local MeetLevelConfig = require(ConfigFolder:WaitForChild("MeetLevelConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local MockMeetConfig = require(ConfigFolder:WaitForChild("MockMeetConfig"))
local LiftAttemptConfig = require(ConfigFolder:WaitForChild("LiftAttemptConfig"))
local AttemptChoice = require(MeetFolder:WaitForChild("AttemptChoice"))
local MeetPlacing = require(MeetFolder:WaitForChild("MeetPlacing"))
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))
local LocalMeetRemotes = require(MeetFolder:WaitForChild("LocalMeetRemotes"))
local HeavyBar = require(Shared:WaitForChild("Progression"):WaitForChild("HeavyBar"))
local IntensityCurve = require(Shared:WaitForChild("Difficulty"):WaitForChild("IntensityCurve"))

local Parts = require(script.Parent:WaitForChild("MeetPanelParts"))

type State = MockMeetRemotes.MeetState

local MeetChoiceMath = {}

local STEP = MockMeetConfig.WeightStepKg
local EPS = 1e-6

-- The best good lift of `lift` so far, and all three added up. `lift` with `kg`: as if that weight were made too.
function MeetChoiceMath.total(state: State, lift: string?, kg: number?): number
	local total = 0
	for _, name in ipairs(MeetConfig.LiftOrder) do
		local best = if name == lift then kg or 0 else 0
		for _, attempt in ipairs(state.attempts[name] or {}) do
			if attempt.result == "GoodLift" then
				best = math.max(best, attempt.weightKg)
			end
		end
		total += best
	end
	return total
end

function MeetChoiceMath.points(state: State, totalKg: number): number
	return if totalKg > 0 then MeetPlacing.points(state.bodyweightKg, totalKg) or 0 else 0
end

-- How hard a weight is for the lifter: 1 to 5 bars and a word, from the same curve as the lift's own difficulty.
local HARD = { { 35, 1, "EASY" }, { 50, 2, "OK" }, { 70, 3, "HARD" }, { 96, 4, "VERY HARD" } } :: { { any } }
-- (with `lift` and `classLabel`: what a heavy bar adds too, HeavyBar)
function MeetChoiceMath.hardness(kg: number, cn: number, lift: string?, classLabel: string?): (number, string)
	if cn <= 0 then
		return 0, ""
	end
	local difficulty = IntensityCurve.toBaseDifficulty(kg / cn) + HeavyBar.pointsFor(lift, classLabel, cn)
	for _, band in ipairs(HARD) do
		if difficulty <= band[1] then
			return band[2], band[3]
		end
	end
	return 5, "NEAR MAX"
end

-- What finishing in `place` pays, in words, or nil where nothing is paid (the Mock Meet).
function MeetChoiceMath.pays(state: State, place: number): string?
	local level = state.level
	local info = level and MeetLevelConfig.Levels[level]
	if level == nil or info == nil then
		return nil
	end
	local coins = (CoinConfig.LocalMeet.FinishBonus + (CoinConfig.LocalMeet.PlaceBonus[place] or 0)) * info.potMultiplier
	-- (a meet with only one real player pays ladder points for finishing, never for the place)
	local ladder = MeetLevelConfig.ladderPointsFor(level, if state.solo then nil else place, false)
	local words = CoinConfig.format(coins) .. " COINS"
	if ladder > 0 then
		words ..= string.format("  ·  %d STATE PT%s", ladder, if ladder == 1 then "" else "S")
	end
	return words
end

-- One row of WHAT YOU NEED: tap it and that weight is picked.
export type Row = {
	place: number?,
	-- On its tag when it isn't a place ("PR").
	tag: string?,
	-- Whose head it shows.
	who: string?,
	title: string,
	line: string,
	-- The weight it takes; nil: any weight does.
	kg: number?,
	-- Out of reach this attempt: shown, not pickable.
	locked: boolean?,
}

-- The rivals the lifter ends up behind after a miss, the hardest to pass first.
local function ahead(state: State): { MockMeetRemotes.RaceRival }
	local list: { MockMeetRemotes.RaceRival } = {}
	for _, rival in ipairs(if state.race then state.race.rivals else {}) do
		if rival.needKg > 0 then
			table.insert(list, rival)
		end
	end
	table.sort(list, function(a, b)
		return a.needKg > b.needKg
	end)
	return list
end

-- The place this attempt gives if `kg` is made (nil: missed), as things stand.
function MeetChoiceMath.placeAfter(state: State, kg: number?): number?
	local race = state.race
	if race == nil then
		return nil
	end
	if kg == nil then
		return if race.place == nil or race.mustMake then nil else 1 + #ahead(state)
	end
	local place = 1
	for _, rival in ipairs(ahead(state)) do
		if rival.needKg > kg + EPS then
			place += 1
		end
	end
	return place
end

--[[
	The (at most three) rows of WHAT YOU NEED: the places in reach with the weight each takes, the lead always first even
	when it is out of reach; places that take the same weight share the best one's row. What is left is filled with the
	safe weight, a new best, and going over the limit.
]]
function MeetChoiceMath.rows(state: State, me: string): { Row }
	local lift = state.lift or ""
	local cn = state.competitionNumber[lift] or 0
	local minKg, maxKg = state.minKg or 0, state.maxKg or 0
	local race = state.race
	local rows: { Row } = {}
	local function add(row: Row)
		if #rows >= 3 then
			return
		end
		for _, other in ipairs(rows) do
			if other.kg and row.kg and math.abs(other.kg - row.kg) < EPS then
				return
			end
		end
		table.insert(rows, row)
	end
	local list = ahead(state)
	if race and #list == 0 and #race.rivals > 0 then
		add({ place = 1, who = me, title = if race.lastAttempt then "YOU'VE WON IT" else "YOU'RE SAFE IN 1ST",
			line = MeetChoiceMath.pays(state, 1) or "" })
	elseif race then
		-- One group per weight: its best place, and who that place means passing.
		type Group = { place: number, kg: number, rivals: { MockMeetRemotes.RaceRival } }
		local groups: { Group } = {}
		for index, rival in ipairs(list) do
			local kg = math.max(rival.needKg, minKg)
			local last = groups[#groups]
			if last and math.abs(last.kg - kg) < EPS then
				table.insert(last.rivals, rival)
			else
				table.insert(groups, { place = index, kg = kg, rivals = { rival } })
			end
		end
		local chosen: { Group } = {}
		if #groups > 3 and groups[1].kg > maxKg + EPS then
			-- The lead is out of reach: it, then the best place that isn't and the one after.
			local from = #groups - 1
			for index, group in ipairs(groups) do
				if group.kg <= maxKg + EPS then
					from = math.min(index, #groups - 1)
					break
				end
			end
			chosen = { groups[1], groups[from], groups[from + 1] }
		else
			chosen = groups
		end
		for _, group in ipairs(chosen) do
			local first = group.rivals[1]
			local title = if #group.rivals == #list and #list > 1 then "BEAT EVERYONE"
				elseif #group.rivals > 1 then string.format("BEAT %s + %d MORE", Parts.shortName(first.name), #group.rivals - 1)
				else "BEAT " .. Parts.shortName(first.name)
			local locked = group.kg > maxKg + EPS
			add({ place = group.place, who = first.name, title = title,
				line = if locked then "OUT OF REACH THIS ATTEMPT" else MeetChoiceMath.pays(state, group.place) or "",
				kg = group.kg, locked = locked })
		end
	end
	local suggested = math.max(state.suggestedKg or minKg, minKg)
	if suggested > 0 then
		local place = MeetChoiceMath.placeAfter(state, suggested)
		add({ place = place, tag = "SAFE", who = me, title = if (state.attemptNumber or 1) == 1 then "SAFE START" else "KEEP IT SAFE",
			line = if place then MeetChoiceMath.pays(state, place) or "" else "GETS YOU A GOOD LIFT", kg = suggested })
	end
	-- The first weight past the lifter's max, and the first over the limit.
	local newBest = math.max((math.floor(cn / STEP + EPS) + 1) * STEP, minKg)
	if cn > 0 and newBest <= maxKg + EPS and not AttemptChoice.isOverLimit(cn, newBest) then
		add({ tag = "PR", who = me, title = "GO FOR A NEW BEST", line = string.format("BEATS YOUR %s KG MAX", Parts.kg(cn)),
			kg = newBest })
	end
	-- (still room: the next step up, for a bigger total)
	for _, kg in ipairs(AttemptChoice.quickPicks(cn, minKg, maxKg, STEP)) do
		if #rows < 3 and kg > newBest + EPS and not AttemptChoice.isOverLimit(cn, kg) then
			local up = MeetChoiceMath.points(state, MeetChoiceMath.total(state, lift, kg))
				- MeetChoiceMath.points(state, MeetChoiceMath.total(state))
			add({ tag = "UP", who = me, title = "GO HEAVIER", line = string.format("+%.2f POINTS IF YOU MAKE IT", up), kg = kg })
			-- (one such row: with the lead, the safe weight and the new best all on one weight, a second row stood empty)
			break
		end
	end
	-- (the weight past the limit: more coins, no records; GAME_DESIGN §37.5)
	local big = (math.floor(cn * LiftAttemptConfig.MaximumAttemptPercent / STEP + EPS) + 1) * STEP
	if cn > 0 and big >= minKg - EPS and big <= maxKg + EPS then
		local coins = if state.level then CoinConfig.overLimitCoins(big / cn) else 0
		add({ tag = "BIG", who = me, title = "GO OVER THE LIMIT",
			line = if coins > 0 then string.format("+%s COINS  ·  NO RECORDS", CoinConfig.format(coins)) else "TOTAL ONLY, NO RECORDS", kg = big })
	end
	return rows
end

--[[
	How many kg a good lift with `kg` adds to that lift's Competition Number (as shared/Progression/MeetCnAllowance.settle counts
	it: only above what is raised so far, never past the normal limit, and only while the day's room lasts), its meal and coach
	bonus included. Nil where nothing is raised (the Mock Meet).
]]
function MeetChoiceMath.statGain(state: State, kg: number): number?
	local lift = state.lift or ""
	local cn = state.competitionNumber[lift] or 0
	local percent = state.statRoom and state.statRoom[lift]
	if percent == nil or cn <= 0 then
		return nil
	end
	local room, raised = percent / 100 * cn, cn
	for _, attempt in ipairs(state.attempts[lift] or {}) do
		if attempt.result ~= nil and attempt.weightKg > raised + EPS and not AttemptChoice.isOverLimit(cn, attempt.weightKg) then
			local used = math.min(room, attempt.weightKg - raised)
			room -= used
			if attempt.result == "GoodLift" then
				raised += used
			end
		end
	end
	if kg <= raised + EPS or AttemptChoice.isOverLimit(cn, kg) then
		return 0
	end
	return math.min(room, kg - raised) * (1 + (state.statBonus or 0))
end

-- What picking `kg` means, for IF YOU MAKE IT and IF YOU MISS.
export type Outcome = {
	-- A tag beside IF YOU MAKE IT ("NUMBER +2.5 KG, TECHNIQUE +12"), whether it is the over-the-limit one, and whether it is only a hint.
	tag: string?,
	hint: boolean,
	overLimit: boolean,
	-- Where it takes them, and whether that is up.
	placeFrom: number?,
	placeTo: number?,
	pointsGain: number,
	totalGain: number,
	missTitle: string,
	missLine: string,
	-- "good", "bad" or "calm": how it is coloured.
	missLook: string,
}
function MeetChoiceMath.outcome(state: State, kg: number): Outcome
	local lift = state.lift or ""
	local cn = state.competitionNumber[lift] or 0
	local race = state.race
	local before = MeetChoiceMath.total(state)
	local after = MeetChoiceMath.total(state, lift, kg)
	local over = AttemptChoice.isOverLimit(cn, kg)
	local coins = if over and cn > 0 and state.level then CoinConfig.overLimitCoins(kg / cn) else 0
	local left = MeetConfig.AttemptsPerLift - (state.attemptNumber or 1)
	local leftLine = if left == 0 then "LAST ATTEMPT" elseif left == 1 then "1 ATTEMPT LEFT" else left .. " ATTEMPTS LEFT"
	local stat = MeetChoiceMath.statGain(state, kg)
	local missTitle, missLine, missLook = "NO LIFT", leftLine, "bad"
	if race then
		local place = MeetChoiceMath.placeAfter(state, nil)
		if race.mustMake then
			missTitle, missLine = "YOU'RE OUT", "NO TOTAL, NO COINS"
		elseif place == nil then
			missTitle = "NO POINTS YET"
		elseif place == 1 then
			missTitle, missLook = "STILL 1ST", "good"
			missLine = if race.lastAttempt then "YOU CAN'T LOSE IT" else leftLine
		elseif race.place == nil or place <= race.place then
			missTitle = "STAY " .. Parts.ordinal(place)
		else
			missTitle = "DROP TO " .. Parts.ordinal(place)
		end
	end
	-- What the good lift adds to this lift's stats: the number only above it, technique always (until the day's limit).
	local gives: { string } = {}
	if stat and stat >= 0.05 then
		table.insert(gives, string.format("NUMBER +%s KG", Parts.kg(math.floor(stat * 10 + 0.5) / 10)))
	end
	if not over and state.statTechnique and state.statTechnique >= 0.05 then
		table.insert(gives, string.format("TECHNIQUE +%s", Parts.kg(math.floor(state.statTechnique * 10 + 0.5) / 10)))
	end
	return {
		tag = if over then (if coins > 0 then string.format("+%s COINS, NO STATS", CoinConfig.format(coins)) else "OVER THE LIMIT")
			elseif #gives > 0 then table.concat(gives, ", ")
			elseif cn > 0 and kg > cn + EPS then "NEW BEST"
			elseif stat and cn > 0 then string.format("OVER %s KG ADDS STATS", Parts.kg(math.floor(cn * 10 + 0.5) / 10)) else nil,
		hint = not over and #gives == 0 and cn > 0 and kg <= cn + EPS,
		overLimit = over,
		placeFrom = if race then race.place else nil,
		placeTo = MeetChoiceMath.placeAfter(state, kg),
		pointsGain = MeetChoiceMath.points(state, after) - MeetChoiceMath.points(state, before),
		totalGain = after - before,
		missTitle = missTitle,
		missLine = missLine,
		missLook = missLook,
	}
end

------------------------------------------------------------------------------------------------------------------------
-- The standings

type StandingRow = LocalMeetRemotes.StandingRow

--[[
	The lifters the player is placed against, best first, and the player's own index among them. At Nationals (placed per
	weight class) several lifters are 1st, so only the player's own class counts.
]]
function MeetChoiceMath.field(standings: LocalMeetRemotes.Standings?, userId: number): ({ StandingRow }, number?)
	local rows: { StandingRow } = if standings then standings.rows else {}
	local mine: StandingRow? = nil
	local firsts = 0
	for _, row in ipairs(rows) do
		if row.userId == userId then
			mine = row
		end
		if row.place == 1 then
			firsts += 1
		end
	end
	if mine and firsts > 1 then
		local class = mine.classLabel
		local own = {}
		for _, row in ipairs(rows) do
			if row.classLabel == class then
				table.insert(own, row)
			end
		end
		rows = own
	end
	return rows, if mine then table.find(rows, mine) else nil
end

-- How many kg the player's total needs to pass `other`, on the meet's steps; nil when they are behind the player already.
function MeetChoiceMath.toPass(mine: StandingRow, other: StandingRow, byKg: boolean): number?
	if other.points == nil or (mine.place and other.place and mine.place < other.place) then
		return nil
	end
	local needTotal = if byKg then other.subtotalKg else MeetPlacing.totalForPoints(mine.bodyweightKg, other.points)
	local kg = (math.floor((needTotal - mine.subtotalKg) / STEP + EPS) + 1) * STEP
	return math.max(kg, STEP)
end

return MeetChoiceMath
