--!strict
--[[
	DailyRewardService
	Server / Economy

	The DAILY LOGIN REWARDS and PLAYTIME REWARDS (GAME_DESIGN §47, DailyRewardConfig, user 2026-12-19):

		- GetRewards: today's view (the day to claim, the streak, the reset countdown, today's playtime and tiers)
		- ClaimDaily: claims today's calendar day; the server picks the day (ProfileOperations.dailyRewardDay) and gives
		  that day's grants from config
		- ClaimPlay: claims a playtime tier once today's connected time reaches it
		- the playtime tick: every DailyRewardConfig.PlayTickSeconds, each player with a loaded save gets the seconds
		  since their last tick added (by the server's clock, never the client's), then a Changed push when a tier has
		  just become ready
		- push(player): a fresh view to that player's screen (the admin's skips and day setter call it)

	SECURITY BOUNDARY: a client only asks to claim. The day, the time played, the grants and a "Random" crate are all
	decided here. Never Competition Number (GAME_DESIGN §34.2).

	PERFORMANCE: one loop for all players, one small save write each 30 s per player (in memory; ProfileStore saves on
	its own schedule).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DailyRewardConfig = require(Shared:WaitForChild("Config"):WaitForChild("DailyRewardConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local DailyRewardRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("DailyRewardRemotes"))

local PlayerDataFolder = script.Parent.Parent:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local ProfileOperations = require(PlayerDataFolder:WaitForChild("ProfileOperations"))
local InventoryService = require(PlayerDataFolder:WaitForChild("InventoryService"))
local BattlePassService = require(script.Parent:WaitForChild("BattlePassService"))

local DailyRewardService = {}

local MIN_SECONDS_BETWEEN_ASKS = 0.4

local started = false
local remotes: DailyRewardRemotes.RemoteSet? = nil
local lastAsked: { [Player]: number } = {}
local lastTick: { [Player]: number } = {}
local random = Random.new()

-- The player's view now, or nil.
local function viewFor(player: Player): DailyRewardRemotes.DailyRewardView?
	local data = PlayerDataService.getData(player)
	if data == nil then
		return nil
	end
	return ProfileOperations.getDailyRewards(data, os.time())
end

-- One grant from a mystery pool, by weight (a "Coins" entry with `max` rolls its amount). nil for an unknown pool.
local function rollMystery(pool: any): DailyRewardConfig.Grant?
	local entries = DailyRewardConfig.MysteryPools[pool]
	if entries == nil then
		return nil
	end
	local total = 0
	for _, entry in ipairs(entries) do
		total += entry.weight
	end
	local pick = random:NextNumber() * total
	for _, entry in ipairs(entries) do
		pick -= entry.weight
		if pick <= 0 then
			local grant = table.clone(entry.grant)
			if grant.kind == "Coins" and typeof(grant.max) == "number" then
				grant.amount = random:NextInteger(grant.amount, grant.max)
				grant.max = nil
			end
			return grant
		end
	end
	return table.clone(entries[#entries].grant)
end

-- A copy of `grants` with every mystery rolled, every "Random" crate picked here (from GearStatsConfig.Crates), and a
-- gear look the player already owns (`data`) swapped for DailyRewardConfig.ReleaseSinglet.FallbackCoins.
local function resolve(grants: { DailyRewardConfig.Grant }, data: any?): { DailyRewardConfig.Grant }
	local out: { DailyRewardConfig.Grant } = {}
	for _, grant in ipairs(grants) do
		local copy = table.clone(grant)
		if copy.kind == "Item" and data and ProfileOperations.ownsItem(data, copy.item :: string) then
			copy = { kind = "Coins", amount = DailyRewardConfig.ReleaseSinglet.FallbackCoins }
		end
		if copy.kind == "Mystery" then
			local rolled = rollMystery(copy.pool)
			if rolled == nil then
				continue
			end
			copy = rolled
		end
		if copy.kind == "Crate" and copy.crate == "Random" then
			local crates = GearStatsConfig.Crates
			copy.crate = crates[random:NextInteger(1, #crates)].id
		end
		table.insert(out, copy)
	end
	return out
end

-- After a claim: the Inventory screen shows new crates and boosters at once.
local function tellItems(player: Player, grants: { DailyRewardConfig.Grant })
	for _, grant in ipairs(grants) do
		if grant.kind == "Crate" or grant.kind == "Booster" then
			InventoryService.changed(player)
			return
		end
	end
end

-- Whether `player` may ask again (a light rate limit shared by all three remotes).
local function mayAsk(player: Player): boolean
	local now = os.clock()
	if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
		return false
	end
	lastAsked[player] = now
	return true
end

function DailyRewardService.push(player: Player)
	local set = remotes
	local view = viewFor(player)
	if set and view and player.Parent == Players then
		set.changed:FireClient(player, view)
	end
end

-- Whether a playtime tier unclaimed today became reachable between `before` and `after` seconds.
local function tierCrossed(before: number, after: number): boolean
	for _, tier in ipairs(DailyRewardConfig.Playtime) do
		local at = tier.minutes * 60
		if before < at and after >= at then
			return true
		end
	end
	return false
end

local function tick()
	local now = os.clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local last = lastTick[player]
		lastTick[player] = now
		if last ~= nil and PlayerDataService.getData(player) ~= nil then
			local before = viewFor(player)
			local total = PlayerDataService.addPlaySeconds(player, now - last, os.time())
			if total and before and tierCrossed(before.playSeconds, total) then
				DailyRewardService.push(player)
			end
		end
	end
end

function DailyRewardService.start()
	if started then
		return
	end
	started = true
	local set = DailyRewardRemotes.createOnServer(ReplicatedStorage)
	remotes = set

	set.get.OnServerInvoke = function(player: Player): DailyRewardRemotes.DailyRewardView?
		if not mayAsk(player) then
			return nil
		end
		return viewFor(player)
	end

	set.claimDaily.OnServerInvoke = function(player: Player): any
		if not mayAsk(player) then
			return { outcome = "Busy" }
		end
		local data = PlayerDataService.getData(player)
		local day = data and ProfileOperations.dailyRewardDay(data, os.time())
		local spec = DailyRewardConfig.day(day)
		if spec == nil then
			return { outcome = "Rejected" }
		end
		local grants = resolve(spec.grants, data)
		local outcome, claimed = PlayerDataService.claimDailyReward(player, grants, os.time())
		if outcome == "Claimed" then
			tellItems(player, grants)
			BattlePassService.earn(player, { Daily = 1 })
		end
		return { outcome = outcome or "Rejected", day = claimed, view = viewFor(player),
			got = if outcome == "Claimed" then grants else nil }
	end

	set.claimPlay.OnServerInvoke = function(player: Player, tierId: any): any
		if not mayAsk(player) then
			return { outcome = "Busy" }
		end
		local tier = DailyRewardConfig.tier(tierId)
		if tier == nil then
			return { outcome = "Rejected" }
		end
		local grants = resolve(tier.grants)
		local outcome = PlayerDataService.claimPlaytimeReward(player, tier.id, grants, os.time())
		if outcome == "Claimed" then
			tellItems(player, grants)
		end
		return { outcome = outcome or "Rejected", view = viewFor(player), got = if outcome == "Claimed" then grants else nil }
	end

	-- Playtime counts from the moment the save is there; the first tick only starts the clock.
	for _, player in ipairs(Players:GetPlayers()) do
		lastTick[player] = os.clock()
	end
	Players.PlayerAdded:Connect(function(player)
		lastTick[player] = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(player)
		-- (The last part-tick, under PlayTickSeconds, isn't added: the save may already be closing.)
		lastTick[player] = nil
		lastAsked[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(DailyRewardConfig.PlayTickSeconds)
			tick()
		end
	end)
end

return DailyRewardService
