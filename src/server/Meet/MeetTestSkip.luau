--!strict
--[[
	MeetTestSkip
	Server / Meet

	The admin panel's SKIP MY MEET TO THE END (user 2026-12-02: "if i wanted to get first place and see the cutscene,
	the meet automatically skips with me in first place and i get the cutscene"). LocalMeetService.adminSkipToEnd does
	the meet's side (it stops the rounds and runs the real end of the meet: the coach scene, the walk to the podium
	line, the medal ceremony); this module holds the parts that don't need the meet's insides:

		- a skip asked for before the meet has started (signed up, START A MEET NOW): kept here until its weigh-in
		- filling in every attempt still to come, so the admin finishes in the place they chose (1st, 2nd, 3rd, or 4
		  for off the podium) under the meet's real ranking. Everyone else's are lifted the way computer lifters lift
		  (ComputerLifters' weights and make chances); the admin's are 9/9 at weights scaled from their CN until the
		  ranking gives the place.

	A skipped meet SAVES NOTHING (LocalMeetService.finishMeet): no coins, bests, ranks, titles, medals or drops. It is a
	way to look at the end of a meet, not to win one. Only AdminService calls it, after its admin check.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local AttemptRules = require(MeetFolder:WaitForChild("AttemptRules"))
local MeetTotal = require(MeetFolder:WaitForChild("MeetTotal"))
local MeetPlacing = require(MeetFolder:WaitForChild("MeetPlacing"))
local ComputerLifters = require(script.Parent:WaitForChild("ComputerLifters"))

local MeetTestSkip = {}

-- The places the panel offers: 1st to 3rd, and 4 = off the podium.
MeetTestSkip.LowestPlace = 4
-- A skip asked for before the meet started is forgotten after this long (the meet never started, say).
local PENDING_SECONDS = 120
-- The admin's weights: their CN times a scale from here to here, in these steps; the one nearest their CN that gives the
-- place is used.
local SCALE_FROM, SCALE_TO, SCALE_STEP = 0.3, 4, 0.01
-- Their three attempts at each lift, as parts of the best (the third).
local ATTEMPT_SHARES = { 0.92, 0.96, 1 }

local pending: { [Player]: { place: number, at: number } } = {}

-- Keeps `player`'s skip until their meet's weigh-in.
function MeetTestSkip.setPending(player: Player, place: number)
	pending[player] = { place = place, at = os.clock() }
end

-- Whether `player` has a skip waiting for their meet.
function MeetTestSkip.hasPending(player: Player): boolean
	local entry = pending[player]
	if entry and os.clock() - entry.at > PENDING_SECONDS then
		pending[player] = nil
		return false
	end
	return entry ~= nil
end

-- The place of `player`'s waiting skip, forgotten as it is read (nil = none).
function MeetTestSkip.takePending(player: Player): number?
	if not MeetTestSkip.hasPending(player) then
		return nil
	end
	local entry = pending[player]
	pending[player] = nil
	return if entry then entry.place else nil
end

-- "1st", "4th".
function MeetTestSkip.placeText(place: number): string
	local last = place % 10
	local suffix = if place % 100 >= 11 and place % 100 <= 13 then "th"
		elseif last == 1 then "st" elseif last == 2 then "nd" elseif last == 3 then "rd" else "th"
	return tostring(place) .. suffix
end

local function roundToStep(kg: number): number
	local step = LocalMeetConfig.WeightStepKg
	return math.max(step, math.floor(kg / step + 0.5) * step)
end

local function attemptsOf(lifter: any): MeetTotal.MeetAttempts
	local all: MeetTotal.MeetAttempts = {}
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		all[lift] = lifter.lifts[lift].history
	end
	return all
end

local function goodLifts(lifter: any): number
	local good = 0
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		for _, attempt in ipairs(lifter.lifts[lift].history) do
			if attempt.result == "GoodLift" then
				good += 1
			end
		end
	end
	return good
end

-- Every attempt `lifter` still has, lifted as a computer lifter would (its weights and make chances).
local function liftTheRest(lifter: any, random: Random)
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		local record = lifter.lifts[lift]
		local cn = lifter.competitionNumber[lift] or 0
		for attemptNumber = #record.history + record.passed + 1, MeetConfig.AttemptsPerLift do
			local weightKg = if cn > 0 then ComputerLifters.nextWeight(cn, record.history, attemptNumber) else nil
			if weightKg == nil then
				record.passed += 1
			else
				local result: AttemptRules.AttemptResult = if ComputerLifters.makes(attemptNumber, random) then "GoodLift" else "NoLift"
				table.insert(record.history, { weightKg = weightKg, result = result })
			end
		end
	end
end

-- The admin's whole meet: 9/9, each lift's best their CN times `scale`.
local function setAdminLifts(lifter: any, scale: number)
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		local cn = math.max(lifter.competitionNumber[lift] or 0, 20)
		local best = roundToStep(cn * scale)
		local history: AttemptRules.AttemptHistory = {}
		local last = 0
		for _, share in ipairs(ATTEMPT_SHARES) do
			local kg = math.max(roundToStep(best * share), last + LocalMeetConfig.WeightStepKg)
			last = kg
			table.insert(history, { weightKg = kg, result = "GoodLift" })
		end
		lifter.lifts[lift].history = history
		lifter.lifts[lift].passed = 0
	end
end

--[[
	Fills in the rest of the meet for `lifters` (LocalMeetService's Lifter tables) so the one with `adminKey` finishes in
	`wantedPlace` under `rank` (the meet's own ranking: MeetPlacing entries -> placings). When the field is too small for
	that place, the nearest one it allows. Returns the place they got (nil if no place could be made at all).
]]
function MeetTestSkip.fill(lifters: { any }, adminKey: number, wantedPlace: number,
	rank: (entries: { MeetPlacing.Entry }) -> { MeetPlacing.Placing }, random: Random): number?
	local admin: any = nil
	for _, lifter in ipairs(lifters) do
		if lifter.key == adminKey then
			admin = lifter
		elseif not lifter.withdrawn then
			liftTheRest(lifter, random)
		end
	end
	if admin == nil then
		return nil
	end
	local function placeAt(scale: number): number?
		setAdminLifts(admin, scale)
		local entries: { MeetPlacing.Entry } = {}
		for _, lifter in ipairs(lifters) do
			local result = MeetTotal.resolve(attemptsOf(lifter))
			table.insert(entries, { key = lifter.key, bodyweightKg = lifter.bodyweightKg,
				totalKg = if lifter.withdrawn then nil else result.total, goodLifts = goodLifts(lifter), order = lifter.order })
		end
		for _, placing in ipairs(rank(entries)) do
			if placing.key == adminKey then
				return placing.place
			end
		end
		return nil
	end
	-- Every scale, keeping the one whose place is nearest the wanted one, then nearest their own CN.
	local bestScale, bestPlace, bestMiss = 1, nil :: number?, math.huge
	local steps = math.floor((SCALE_TO - SCALE_FROM) / SCALE_STEP + 0.5)
	for index = 0, steps do
		local scale = SCALE_FROM + index * SCALE_STEP
		local place = placeAt(scale)
		if place then
			local miss = math.abs(place - wantedPlace) * 1000 + math.abs(scale - 1)
			if miss < bestMiss then
				bestScale, bestPlace, bestMiss = scale, place, miss
			end
		end
	end
	setAdminLifts(admin, bestScale)
	return bestPlace
end

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil
end)

return MeetTestSkip
