--!strict
--[[
	AdminService
	Server / Admin

	The admin panel's server side (user 2026-11-06: "give myself coins in the live game and
	other stuff"; testing on a phone means joining the real game). It works in the live game
	and changes REAL saves, so:

		- only the accounts in AdminAccounts may use it, checked on every call. This list
		  is on the server, where no client can read or change it
		- a client sends which button, never a coin amount: amounts come from AdminConfig. A
		  typed stat is clamped to AdminConfig.StatLimits
		- the first page changes only the admin's own account. The PLAYER STATS page (user
		  2026-11-08: "fully control anyones stats", to playtest with an alt) changes any
		  player in the same server: their stats, State ladder, daily training and coins
		- START A MEET NOW (user 2026-11-08) starts any meet early, with whoever signed up
		- the CELEBRATIONS viewer's PLAY ON ME (user 2026-11-11) plays one on the admin's own character, so it can
		  be watched for real, cinematic and all; it changes no save
		- SKIP COOLDOWNS (user 2026-11-23) ends every wait a player has: cooking, training limits, meet allowance, the
		  cow's daily spin and tries, daily quests, suit test waits, the Mock Meet's wait. EVERY NEW COOLDOWN MUST ADD
		  ITS SKIP TO IT
		- TEST A MEET'S END (user 2026-12-02: "a skip button all the way to the cutscene"): SKIP MY MEET TO THE END finishes
	  the admin's own Local/Regional/State meet now in a chosen place, so the coach scene and the medal ceremony play
	  (LocalMeetService.adminSkipToEnd; the skipped meet saves nothing). STUDIO ONLY: EVERY LIFT PASSES / FAILS sets the
	  workspace attribute StudioForcePhaseResult that LiftAttemptService reads only in Studio
	- DEV TOOLS (user 2026-12-14: trailers and messing around after release): FLY sets the admin's own player attribute
	  AdminFly, which the client's AdminFly reads (no attribute, no flying); SPAWN / UNDO / CLEAR SPAWNED place props
	  where the admin looks (AdminSpawner). The free camera is client-only (AdminFreecam): it moves only the admin's view
	- GO TO and SETS (user 2026-12-24): to anyone in the gym; every gear set and move given, worn and watched (AdminSets)
	- CINEMATIC (user 2026-12-29): actors and a full State arena to film (FilmStudio); saves and pays nothing
	- every use is in the server's log, with whose save it changed

	To add a tool: a new action in `actions` here, and its buttons in client AdminPanel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AdminConfig = require(Shared:WaitForChild("Config"):WaitForChild("AdminConfig"))
local AdminRemotes = require(Shared:WaitForChild("Admin"):WaitForChild("AdminRemotes"))
local GearStats = require(Shared:WaitForChild("Economy"):WaitForChild("GearStats"))
local TechniqueCurve = require(Shared:WaitForChild("Difficulty"):WaitForChild("TechniqueCurve"))

local ServerRoot = script.Parent.Parent
local PlayerDataService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local ShopService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("ShopService"))
local GearService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("GearService"))
local ProfileOperations = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("ProfileOperations"))
local LocalMeetService = require(ServerRoot:WaitForChild("Meet"):WaitForChild("LocalMeetService"))
local CelebrationService = require(ServerRoot:WaitForChild("Meet"):WaitForChild("CelebrationService"))
local CelebrationConfig = require(Shared:WaitForChild("Config"):WaitForChild("CelebrationConfig"))
local MockMeetService = require(ServerRoot:WaitForChild("Meet"):WaitForChild("MockMeetService"))
local KitchenPans = require(ServerRoot:WaitForChild("Economy"):WaitForChild("KitchenPans"))
local RankService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("RankService"))
local InventoryService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("InventoryService"))
local HoldService = require(ServerRoot:WaitForChild("PlayerData"):WaitForChild("HoldService"))
local RankConfig = require(Shared:WaitForChild("Config"):WaitForChild("RankConfig"))
local MeetLevelConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetLevelConfig"))
local CoachingConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachingConfig"))
local AdminSpawner = require(script.Parent:WaitForChild("AdminSpawner"))
local AdminSets = require(script.Parent:WaitForChild("AdminSets"))
local AdminAccounts = require(script.Parent:WaitForChild("AdminAccounts"))
local AdminBuy = require(script.Parent:WaitForChild("AdminBuy"))
local FilmStudio = require(script.Parent:WaitForChild("FilmStudio"))
local LifterBodyService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local BodyRefreshService = require(ServerRoot:WaitForChild("Economy"):WaitForChild("BodyRefreshService"))

local AdminService = {}

local MIN_SECONDS_BETWEEN_ACTIONS = 0.2

local started = false
local lastAction: { [Player]: number } = {}
local warned: { [Player]: boolean } = {}

local function isAdmin(player: Player): boolean
	-- Studio only: the workspace attribute StudioNotAdmin takes the rights away, to test being refused. It can never grant them.
	if RunService:IsStudio() and Workspace:GetAttribute("StudioNotAdmin") == true then
		return false
	end
	-- Studio only: the test players of a multi-client test (Test > Clients and Servers) have made-up UserIds of 0 or below,
	-- so each can use the panel there (user 2026-11-10: "I cant run two clients because i dont have the admin panel"). No
	-- real account has such an id, and outside Studio this never applies.
	if RunService:IsStudio() and player.UserId <= 0 then
		return true
	end
	return AdminAccounts.isListed(player.UserId)
end

-- Whether `player` is on the admin list (for systems open only to admins while being tested live, e.g. Nationals).
AdminService.isAdmin = isAdmin

-- START NATIONALS NOW's work, handed over by NationalsService when it starts (it requires this module, so this one can't
-- require it back). Returns whether it starts and what to tell the admin.
local nationalsStarter: (() -> (boolean, string))? = nil
local nationalsAlone: ((player: Player) -> (boolean, string))? = nil
function AdminService.setNationalsStarter(starter: () -> (boolean, string), alone: (player: Player) -> (boolean, string))
	nationalsStarter, nationalsAlone = starter, alone
end
-- SPAWN STRONGMAN's work (GAME_DESIGN §45), handed over by RareStrongman when it starts (it requires this module).
local strongmanSpawner: (() -> (boolean, string))? = nil
function AdminService.setStrongmanSpawner(spawner: () -> (boolean, string))
	strongmanSpawner = spawner
end
-- TEST LIFT-OFF SCENE's work (Studio only), handed over by NationalsService the same way.
local nationalsLiftOffTester: ((player: Player) -> (boolean, string))? = nil
function AdminService.setNationalsLiftOffTester(tester: (player: Player) -> (boolean, string))
	nationalsLiftOffTester = tester
end

-- The player in this server with this UserId, or nil. Safe with anything a client sends.
local function playerFor(userId: any): Player?
	if typeof(userId) ~= "number" or userId ~= userId then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

-- A player's stats for the PLAYER STATS page, or nil when their save hasn't loaded.
local function targetViewFor(target: Player): AdminRemotes.TargetView?
	local data = PlayerDataService.getData(target)
	local classKey = data and ProfileOperations.getActiveClassKey(data)
	local build = data and ProfileOperations.getActiveBuild(data)
	if data == nil or classKey == nil or build == nil then
		return nil
	end
	local profile = data :: any
	local values: { [string]: number } = {}
	local effective: { [string]: number } = {}
	local ladder = ProfileOperations.getLadder(data, classKey, os.time())
	for _, field in ipairs(AdminConfig.StatFields) do
		local value: any = nil
		if field.kind == "Bodyweight" then
			value = profile.bodyweight and profile.bodyweight.currentKg
		elseif field.kind == "Ladder" then
			value = ladder.points
		elseif field.kind == "Nationals" then
			value = ProfileOperations.getNationals(data, classKey, os.time()).placings
		elseif field.kind == "DailyDay" then
			local daily = ProfileOperations.getDailyRewards(data, os.time())
			value = daily and daily.day
		elseif field.kind == "CompetitionNumber" and field.lift then
			value = (build.competitionNumber :: any)[field.lift]
		elseif field.kind == "Scale" and field.lift then
			value = (build.competitionScale :: any)[field.lift]
		elseif field.kind == "Technique" and field.stat then
			value = profile.technique and profile.technique[field.stat]
			if ProfileOperations.isFiniteNumber(value) and value >= 0 then
				local ok, curved = pcall(TechniqueCurve.toEffective, value)
				if ok then
					effective[field.id] = curved
				end
			end
		end
		values[field.id] = if ProfileOperations.isFiniteNumber(value) then value else 0
	end
	return { userId = target.UserId, name = target.Name, classKey = classKey, ladderTarget = ladder.target,
		qualified = ladder.qualified, coins = ProfileOperations.getCoins(data), values = values, effective = effective }
end

-- STUDIO ONLY (LiftAttemptService): "Pass" or "Fail" when every lift's minigame result is forced, else nil.
local FORCED_RESULT_ATTRIBUTE = "StudioForcePhaseResult"
local function forcedLiftResult(): string?
	local value = if RunService:IsStudio() then Workspace:GetAttribute(FORCED_RESULT_ATTRIBUTE) else nil
	return if value == "Pass" or value == "Fail" then value else nil
end

-- The player attribute the client's fly controller obeys (set only here, for admins).
local FLY_ATTRIBUTE = "AdminFly"

-- The BODY page: the class and levels the admin's body is shown at, or (preview = false) their own body's.
local function bodyPreviewView(player: Player): AdminRemotes.BodyPreviewView
	local shown = LifterBodyService.getPreview(player)
	local squat, deadlift, bench = LifterBodyService.muscleLevels(player)
	return { preview = shown ~= nil, classKg = LifterBodyService.muscleClass(player), squat = squat, deadlift = deadlift,
		bench = bench }
end

-- `withCatalog`: the spawn list too (only on opening the panel; it doesn't change).
local function viewFor(player: Player, targetUserId: any?, withCatalog: boolean?): AdminRemotes.AdminView
	local list = {}
	for _, other in ipairs(Players:GetPlayers()) do
		table.insert(list, { userId = other.UserId, name = other.Name })
	end
	table.sort(list, function(a, b)
		return a.name:lower() < b.name:lower()
	end)
	local target = if targetUserId == nil then player else playerFor(targetUserId)
	return { coins = PlayerDataService.getCoins(player) or 0, crateRarity = ShopService.getForcedRarity(player),
		forcedDrop = GearService.getForcedDrop(player), players = list, target = if target then targetViewFor(target) else nil,
		meets = LocalMeetService.adminMeets(), forcedLiftResult = forcedLiftResult(),
		flying = player:GetAttribute(FLY_ATTRIBUTE) == true, spawnedCount = AdminSpawner.count(),
		spawnables = if withCatalog then AdminSpawner.catalog() else nil, bodyPreview = bodyPreviewView(player),
		film = FilmStudio.names(), bought = AdminBuy.view(player) }
end

-- The PLAYER STATS page's target: the player in this server named by `value.userId`, or nil and why not.
local function targetOf(value: any): (Player?, string)
	local target = if typeof(value) == "table" then playerFor(value.userId) else nil
	if target == nil then
		return nil, "That player isn't in this server."
	end
	return target, ""
end

-- Each returns whether it worked and what to tell the admin. `value` comes from a client: check it before using it.
local actions: { [string]: (Player, any) -> (boolean, string) } = {
	Coins = function(player: Player, value: any): (boolean, string)
		for _, button in ipairs(AdminConfig.CoinButtons) do
			if button.id == value then
				local outcome = PlayerDataService.addCoins(player, button.amount, "Admin panel")
				if outcome == "Added" then
					return true, button.label .. " coins."
				end
				return false, "No coins added: your save hasn't loaded, or you're at the coin limit."
			end
		end
		return false, "That isn't a coin button."
	end,
	-- A rare suit with no server-wide news, to test wearing it.
	GiveSuit = function(player: Player, value: any): (boolean, string)
		local suit = GearStats.suit(value)
		if suit == nil then
			return false, "That isn't a suit."
		end
		if GearService.giveSuit(player, suit.id, false) then
			return true, suit.name .. " added. Wear it from GEAR."
		end
		return false, "No suit added: your save hasn't loaded."
	end,
	-- Forgets the admin's own suit tests, passed or waiting, to take them again.
	ResetSuitTests = function(player: Player, _value: any): (boolean, string)
		PlayerDataService.resetSuitTests(player, function(rarity: string): boolean
			return GearStats.suit(rarity) ~= nil
		end)
		GearService.redress(player)
		return true, "Your suit tests are reset, and your suits are locked again."
	end,
	-- A real drop at the admin's next meet with a total, with the server-wide news, to test all of it.
	ForceDrop = function(player: Player, value: any): (boolean, string)
		if value == nil then
			GearService.setForcedDrop(player, nil)
			return true, "Your next meet has the normal chance."
		end
		local suit = GearStats.suit(value)
		if suit == nil then
			return false, "That isn't a suit."
		end
		GearService.setForcedDrop(player, suit.id)
		return true, "Finish a meet with a total to get the " .. suit.name .. "."
	end,
	-- Starts meet `value` (its number, the State meet last) now, with whoever has signed up.
	StartMeet = function(_player: Player, value: any): (boolean, string)
		return LocalMeetService.adminStartNow(value)
	end,
	-- LIFT ALONE (user 2026-12-30): State or Nationals for the admin alone, no qualifying and no minimum.
	StartAlone = function(player: Player, value: any): (boolean, string)
		if value == "State" then
			return LocalMeetService.adminStartSolo(player)
		elseif value == "Nationals" and nationalsAlone then
			return nationalsAlone(player)
		end
		return false, "That isn't running in this server."
	end,
	-- START NATIONALS NOW (GAME_DESIGN §39): NationalsService hands over how (setNationalsStarter), as it requires this module.
	StartNationals = function(_player: Player, _value: any): (boolean, string)
		if nationalsStarter == nil then
			return false, "Nationals isn't running in this server."
		end
		return nationalsStarter()
	end,
	-- SPAWN STRONGMAN (GAME_DESIGN §45): the rare strongman comes to the beach now (for testing; he still leaves after
	-- his 10 minutes, with his usual stock).
	SpawnStrongman = function(_player: Player, _value: any): (boolean, string)
		if strongmanSpawner == nil then
			return false, "The rare strongman isn't running in this server."
		end
		return strongmanSpawner()
	end,
	-- TEST LIFT-OFF SCENE (Studio only): signs this player up, starts Nationals now, and plays the lift-off's judge right
	-- after the weigh-in (NationalsService.adminTestLiftOff), to look at the cinematic without tying a whole meet.
	TestLiftOff = function(player: Player, _value: any): (boolean, string)
		if nationalsLiftOffTester == nil then
			return false, "Nationals isn't running in this server."
		end
		return nationalsLiftOffTester(player)
	end,
	-- SKIP MY MEET TO THE END (user 2026-12-02): the admin's own meet ends now with them in place `value` (1-3, 4 = off the
	-- podium), and its real end plays: coach scene, walk to the podium line, ceremony. The skipped meet saves nothing.
	SkipMeetToEnd = function(player: Player, value: any): (boolean, string)
		if typeof(value) ~= "number" or value ~= value or value < 1 or value > 4 or math.floor(value) ~= value then
			return false, "That isn't a place."
		end
		return LocalMeetService.adminSkipToEnd(player, value)
	end,
	-- STUDIO ONLY: every lift's minigame result forced to "Pass" or "Fail" (nil = play it), for everyone in the test.
	ForceLiftResult = function(_player: Player, value: any): (boolean, string)
		if not RunService:IsStudio() then
			return false, "Studio only."
		end
		if value ~= nil and value ~= "Pass" and value ~= "Fail" then
			return false, "That isn't a choice."
		end
		Workspace:SetAttribute(FORCED_RESULT_ATTRIBUTE, value)
		return true, if value == "Pass" then "Every lift passes (you still play the minigames)."
			elseif value == "Fail" then "Every lift fails (you still play the minigames)."
			else "Lifts are played for real again."
	end,
	-- BODY page (user 2026-12-16, "a build selector, or a slider"): the admin's own muscle body shown as weight class
	-- `value.classKg` (AdminConfig.BodyPreviewClasses) trained `value.squat` / `value.deadlift` / `value.bench` (0..1).
	-- nil = back to their own body. Only the look: nothing is saved (LifterBodyService.setPreview).
	SetBodyPreview = function(player: Player, value: any): (boolean, string)
		if value == nil then
			LifterBodyService.setPreview(player, nil, nil)
			BodyRefreshService.refreshNow(player)
			return true, "Back to your own body (from your bodyweight and lifts)."
		end
		if typeof(value) ~= "table" or not table.find(AdminConfig.BodyPreviewClasses, value.classKg) then
			return false, "That isn't a weight class."
		end
		local levels = {}
		for index, lift in ipairs({ "squat", "deadlift", "bench" }) do
			local level = value[lift]
			if typeof(level) ~= "number" or level ~= level then
				return false, "That isn't a training level."
			end
			levels[index] = math.clamp(level, 0, 1)
		end
		if not LifterBodyService.muscleEnabled() then
			return false, "The muscle body is off in this server."
		end
		LifterBodyService.setPreview(player, value.classKg, Vector3.new(levels[1], levels[2], levels[3]))
		BodyRefreshService.refreshNow(player)
		return true, string.format("Showing %d kg, trained %d%%. Close the panel to look.",
			value.classKg, math.floor((levels[1] + levels[2] + levels[3]) / 3 * 100 + 0.5))
	end,
	-- DEV TOOLS: FLY on (true) or off (false) for the admin's own character. The client flies only while this is set.
	SetFly = function(player: Player, value: any): (boolean, string)
		if typeof(value) ~= "boolean" then
			return false, "That isn't on or off."
		end
		player:SetAttribute(FLY_ATTRIBUTE, if value then true else nil)
		return true, if value then "Fly ON: WASD, E up, Q down, Shift faster. Shift+X lands." else "Fly OFF."
	end,
	-- DEV TOOLS: a copy of a spawn-list item ({ id, origin, direction }: where the admin's camera is and looks).
	Spawn = function(player: Player, value: any): (boolean, string)
		if typeof(value) ~= "table" then
			return false, "Pick something to spawn."
		end
		return AdminSpawner.spawn(player, value.id, value.origin, value.direction)
	end,
	UndoSpawn = function(_player: Player, _value: any): (boolean, string)
		return AdminSpawner.undo()
	end,
	ClearSpawned = function(_player: Player, _value: any): (boolean, string)
		return AdminSpawner.clear()
	end,
	-- PLAYER STATS: one typed stat for any player here.
	SetStat = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local number = tonumber(value.value)
		if number == nil then
			return false, "Type a number."
		end
		local ok, message = PlayerDataService.adminSetStat(target, value.id, number)
		if ok and value.id == "DailyDay" then
			-- The Daily Rewards screen and button show the new day at once.
			require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("DailyRewardService") :: any).push(target)
		end
		return ok, target.Name .. ": " .. message
	end,
	QualifyState = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local ok, message = PlayerDataService.adminQualifyForState(target)
		return ok, target.Name .. ": " .. message
	end,
	RefillDaily = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local ok, message = PlayerDataService.adminRefillDaily(target)
		return ok, target.Name .. ": " .. message
	end,
	-- REPLAY TUTORIAL (2026-12-26, for testing): the player's first day from the start (each gift is paid once ever).
	ReplayTutorial = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local service = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("TutorialService") :: any)
		if not service.restart(target) then
			return false, target.Name .. ": their save hasn't loaded, or they are in the dream right now."
		end
		return true, target.Name .. ": the tutorial starts again."
	end,
	-- THE BATTLE PASS (2026-12-27, for testing): { userId, what = "Premium" (on or off) | "Levels" (five more) |
	-- "Reset" (level 0, nothing claimed) }.
	BattlePass = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local service = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("BattlePassService") :: any)
		local ok
		if value.what == "Premium" then
			ok = service.togglePremium(target)
		elseif value.what == "Levels" then
			ok = service.addLevels(target, 5)
		elseif value.what == "Reset" then
			ok = service.setLevel(target, 0)
		end
		return ok == true, target.Name .. (if ok then ": battle pass changed." else ": the battle pass wasn't changed.")
	end,
	-- SKIP ALL COOLDOWNS (user 2026-11-23): every wait the player has, at once (ProfileOperations.adminSkipCooldowns lists
	-- the save's; the Mock Meet's wait is kept by its service). Every new cooldown adds its skip here.
	SkipCooldowns = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local ok, skipped = PlayerDataService.adminSkipCooldowns(target)
		if not ok then
			return false, target.Name .. ": that player's save hasn't loaded."
		end
		MockMeetService.adminClearCooldown(target)
		table.insert(skipped, "Mock Meet wait")
		-- The pan's clock and the cooking timers show the cook as ready at once.
		KitchenPans.refresh(target)
		-- The Daily Rewards screen and button show the day and the playtime tiers as ready at once.
		require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("DailyRewardService") :: any).push(target)
		return true, target.Name .. ": skipped " .. table.concat(skipped, ", ") .. "."
	end,
	-- COACH BOND POINTS (GAME_DESIGN §40.5, 2026-11-28, for testing): sets a coach's bond points ({ userId, coach =
	-- "Owner" | "Squat" | "Bench" | "Deadlift", points }), titles granted as a level would.
	BondPoints = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local coach, points = value.coach, value.points
		if typeof(coach) ~= "string" or typeof(points) ~= "number" then
			return false, "Needs a coach and points."
		end
		if not PlayerDataService.adminSetBondPoints(target, coach, points) then
			return false, target.Name .. ": not set (unknown coach, or the save hasn't loaded)."
		end
		return true, string.format("%s: %s bond = %d points.", target.Name, coach, math.floor(points))
	end,
	-- RANK UP (GAME_DESIGN §41): the player's next rank, through the same path a real meet takes (the moment, the
	-- rewards waiting and the name tag all behave as after a meet).
	RankUp = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local result, points = PlayerDataService.adminRankUp(target)
		if result == nil then
			return false, target.Name .. ": already at the top rank, or the save hasn't loaded."
		end
		RankService.meetRecorded(target, result, points)
		local rank = RankConfig.Ranks[result.rankAfter]
		return true, string.format("%s: now %s (%.1f GL).", target.Name, if rank then rank.label else "?", points or 0)
	end,
	-- RESET RANK (user 2026-11-23): the rank back to the start, to test the ladder again. Titles and coins stay.
	ResetRank = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		if not PlayerDataService.adminResetRank(target) then
			return false, target.Name .. ": that player's save hasn't loaded."
		end
		RankService.refresh(target)
		return true, target.Name .. ": rank reset to Unranked (titles and coins kept)."
	end,
	-- GIVE AWARD (GAME_DESIGN §42, for testing): a medal or trophy, as a meet podium would give it.
	GiveAward = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local kind, level, place = value.kind, value.level, value.place
		if (kind ~= "Medal" and kind ~= "Trophy") or typeof(level) ~= "string" or MeetLevelConfig.Levels[level] == nil
			or typeof(place) ~= "number" or place < 1 or place > 3 then
			return false, "That isn't a medal or trophy."
		end
		local id = PlayerDataService.addAward(target, kind, level, math.floor(place))
		if id == nil then
			return false, target.Name .. ": that player's save hasn't loaded, or the inventory is full."
		end
		InventoryService.changed(target)
		return true, string.format("%s: %s given.", target.Name, HoldService.awardLabel(kind, level, math.floor(place)))
	end,
	-- COACH: NEXT STEP (GAME_DESIGN §40.5, for testing): moves one coach to the next stage (none -> paid -> trial 1 passed
	-- -> hired -> none again), without paying or lifting.
	CoachStep = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		local lift = value.lift
		if not CoachingConfig.isLift(lift) then
			return false, "That isn't a coach."
		end
		local coaching = PlayerDataService.getCoaching(target)
		if coaching == nil then
			return false, target.Name .. ": that player's save hasn't loaded."
		end
		local stages = CoachingConfig.Stages
		local now = table.find(stages, coaching.coaches[lift].stage) or 1
		local nextStage = stages[now % #stages + 1]
		PlayerDataService.adminSetCoachStage(target, lift, nextStage)
		if nextStage == "hired" then
			PlayerDataService.setActiveCoach(target, lift)
		end
		local words = { none = "not paid", trial1 = "paid, trial 1 next", trial2 = "trial 1 passed, trial 2 next", hired = "hired (active)" }
		return true, string.format("%s: %s coach %s.", target.Name, lift, words[nextStage] or nextStage)
	end,
	-- RESET COACHES (for testing): every lift coach back to "not paid", the gym owner coaching again.
	CoachReset = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		for _, lift in ipairs(CoachingConfig.Lifts) do
			PlayerDataService.adminSetCoachStage(target, lift, "none")
		end
		PlayerDataService.setActiveCoach(target, CoachingConfig.OwnerId)
		return true, target.Name .. ": coaches reset, the gym owner coaches them."
	end,
	-- GIVE TITLE (GAME_DESIGN §41): a title by its RankConfig id, shown with the same TITLE UNLOCKED card a meet gives.
	GiveTitle = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		if typeof(value.id) ~= "string" or RankConfig.TitleById[value.id] == nil then
			return false, "That isn't a title."
		end
		local new = PlayerDataService.adminGiveTitle(target, value.id)
		if new == nil then
			return false, target.Name .. ": that player's save hasn't loaded."
		end
		local rank = ProfileOperations.getRank(PlayerDataService.getData(target) :: any)
		if RankConfig.isFeat(value.id) then
			RankService.meetRecorded(target, { rankBefore = rank, rankAfter = rank, newBest = false,
				newFeats = if new then { value.id } else {}, streakDays = 0 }, nil)
		else
			RankService.titleEarned(target, value.id)
		end
		return true, string.format("%s: %s %s.", target.Name, RankConfig.TitleById[value.id].name, if new then "given" else "already owned")
	end,
	-- Gives an entrance (EntranceConfig id) and puts it on: only the admin panel hands them out until crates do (§36.4).
	GiveEntrance = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		if typeof(value.id) ~= "string" then
			return false, "That isn't an entrance."
		end
		local ok, message = PlayerDataService.adminGiveEntrance(target, value.id)
		return ok, target.Name .. ": " .. message
	end,
	GiveCoinsTo = function(_player: Player, value: any): (boolean, string)
		local target, problem = targetOf(value)
		if target == nil then
			return false, problem
		end
		for _, button in ipairs(AdminConfig.CoinButtons) do
			if button.id == value.id then
				local outcome = PlayerDataService.addCoins(target, button.amount, "Admin panel")
				if outcome == "Added" then
					return true, string.format("%s: %s coins.", target.Name, button.label)
				end
				return false, target.Name .. ": no coins added (save not loaded, or at the coin limit)."
			end
		end
		return false, "That isn't a coin button."
	end,
	CrateRarity = function(player: Player, value: any): (boolean, string)
		if value == nil then
			ShopService.setForcedRarity(player, nil)
			return true, "Crates roll normally."
		end
		if typeof(value) ~= "string" or GearStats.rarity(value) == nil then
			return false, "That isn't a rarity."
		end
		ShopService.setForcedRarity(player, value)
		return true, "Your crates now give " .. string.upper(value) .. ", until you turn this off or leave."
	end,
	-- Plays a celebration (CelebrationConfig id) on the admin's own character, for everyone to see. Saves nothing.
	PlayCelebration = function(player: Player, value: any): (boolean, string)
		local celebration = if typeof(value) == "string" then CelebrationConfig.byId[value] else nil
		if celebration == nil then
			return false, "That isn't a celebration."
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character == nil or humanoid == nil or humanoid.Health <= 0 then
			return false, "No character to play it on."
		end
		CelebrationService.play(character, celebration.id, player, true)
		return true, "Playing " .. string.upper(celebration.name) .. "."
	end,
	-- GO TO and SETS (user 2026-12-24, testing on a phone): AdminSets.
	GoTo = AdminSets.goTo,
	WearSet = AdminSets.wearSet,
	WearLook = AdminSets.wearLook,
	UseMoves = AdminSets.useMoves,
	PlayMove = AdminSets.playMove,
	FinishSetQuest = AdminSets.finishQuest,
	StartSetOver = AdminSets.startOver,
	SureSpins = AdminSets.sureSpins,
	-- CINEMATIC (user 2026-12-29, for videos): actors to film and a State meet full of computer lifters (FilmStudio).
	-- (BUY TEST, user 2026-12-30, Studio only: buy everything sold for Robux without Robux, AdminBuy)
	BuyTest = AdminBuy.run,
	BuyTestFresh = AdminBuy.fresh,
	FilmAdd = FilmStudio.add,
	FilmAct = FilmStudio.act,
	FilmMark = FilmStudio.mark,
	FilmRemove = FilmStudio.remove,
	FilmClear = function(_player: Player, _value: any): (boolean, string)
		return FilmStudio.clear()
	end,
	FilmState = FilmStudio.state,
	FilmStateStop = function(_player: Player, _value: any): (boolean, string)
		return FilmStudio.stopState()
	end,
	-- Makes a celebration (CelebrationConfig id) the admin's own, for free, to test it at a meet without spinning.
	SetCelebration = function(player: Player, value: any): (boolean, string)
		if typeof(value) ~= "string" or CelebrationConfig.byId[value] == nil then
			return false, "That isn't a celebration."
		end
		return PlayerDataService.adminSetCelebration(player, value)
	end,
}

function AdminService.start()
	if started then
		return
	end
	started = true
	local remotes = AdminRemotes.createOnServer(ReplicatedStorage)
	remotes.get.OnServerInvoke = function(player: Player, targetUserId: any): AdminRemotes.AdminView?
		-- Everyone asks once on joining, so a refusal here isn't suspicious.
		if not isAdmin(player) then
			return nil
		end
		-- The first ask (no player chosen yet) carries the spawn list.
		return viewFor(player, targetUserId, targetUserId == nil)
	end
	remotes.action.OnServerInvoke = function(player: Player, action: any, value: any): (boolean, string, AdminRemotes.AdminView?)
		if not isAdmin(player) then
			if not warned[player] then
				warned[player] = true
				warn(string.format("[AdminService] refused %s (%d): not an admin", player.Name, player.UserId))
			end
			return false, "", nil
		end
		local now = os.clock()
		-- The PLAYER STATS page's player, so the answer shows them.
		local targetUserId = if typeof(value) == "table" then value.userId else nil
		if now - (lastAction[player] or -math.huge) < MIN_SECONDS_BETWEEN_ACTIONS then
			return false, "One moment...", viewFor(player, targetUserId)
		end
		lastAction[player] = now
		local run = if typeof(action) == "string" then actions[action] else nil
		if run == nil then
			return false, "Unknown tool.", viewFor(player, targetUserId)
		end
		local ok, message = run(player, value)
		local shown = if typeof(value) == "table"
			then string.format("user %s, %s = %s", tostring(value.userId), tostring(value.id), tostring(value.value))
			else tostring(value)
		print(string.format("[AdminService] %s used %s (%s): %s", player.Name, tostring(action), shown, message))
		return ok, message, viewFor(player, targetUserId)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAction[player] = nil
		warned[player] = nil
		AdminSets.left(player)
	end)
end

return AdminService
