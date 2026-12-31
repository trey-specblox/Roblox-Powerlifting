--!strict
--[[
	BattlePassService
	Server / Economy

	THE BATTLE PASS (GAME_DESIGN §35.3, BattlePassConfig; built 2026-12-27):

		earn(player, { FirstMeet = 1, GoodLift = 7, ... })   adds pass XP where the game knows something was really done
			(LocalMeetService's saved result, QuestService, GymQuestService, DailyRewardService) and tells the player's
			screen. Returns the XP added
		- the training tick: each whole minute at a rack or a cardio machine (TrainingStationService.trainingLift,
		  CardioMachineService.ridingKind: the server's own records), up to the day's cap
		- GetPass, ClaimPass and ClaimAll for the screen (BattlePassRemotes)
		- togglePremium, addLevels, setLevel: the admin panel's tests

		- BuyPass: premium for Robux. The server checks that it may be offered (on sale, the season running, not owned, and
		  Roblox's rules for paid random items: PolicyCheck), then opens Roblox's buying window. What was paid for comes back as
		  a receipt (ReceiptService), never from the client; PurchaseOperations gives it

	SECURITY BOUNDARY: the client never sends an amount, a reward or its level. Every number is PassOperations' and
	BattlePassConfig's. A cheater can open Roblox's buying window themselves, but only a real payment makes a receipt.

	STUDIO ONLY, the workspace attribute StudioTestSale = true: the products count as made, and buying gives premium at once
	with a made-up receipt through the same code, no Robux and no window.

	OFF for players until BattlePassConfig.open(): then nothing starts, nothing is earned and there are no remotes.

	PERFORMANCE: one loop for all players, two table reads each a second; a save is written once a minute of training.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattlePassConfig = require(Shared:WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local BattlePassRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("BattlePassRemotes"))

local ServerRoot = script.Parent.Parent
local PlayerDataFolder = ServerRoot:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local PassOperations = require(PlayerDataFolder:WaitForChild("PassOperations"))
local PurchaseOperations = require(PlayerDataFolder:WaitForChild("PurchaseOperations"))
local ReceiptService = require(script.Parent:WaitForChild("ReceiptService"))
local PolicyCheck = require(script.Parent:WaitForChild("PolicyCheck"))
local PassService = require(script.Parent:WaitForChild("PassService"))
local InventoryService = require(PlayerDataFolder:WaitForChild("InventoryService"))
local PurchaseShow = require(script.Parent:WaitForChild("PurchaseShow"))
local RankService = require(PlayerDataFolder:WaitForChild("RankService"))
local TrainingStationService = require(ServerRoot:WaitForChild("Training"):WaitForChild("TrainingStationService"))
local CardioMachineService = require(ServerRoot:WaitForChild("World"):WaitForChild("CardioMachineService"))
local GameFunnels = require(ServerRoot:WaitForChild("World"):WaitForChild("GameFunnels"))

local BattlePassService = {}

local MIN_SECONDS_BETWEEN_ASKS = 0.2
-- The Studio test sale's product ids (never real ones).
local TEST_IDS = { Premium = -1, PremiumPlus = -2 } :: { [string]: number }

local started = false
local remotes: BattlePassRemotes.RemoteSet? = nil
local lastAsked: { [Player]: number } = {}
-- Seconds of training not turned into XP yet.
local trained: { [Player]: number } = {}
local random = Random.new()

-- Seconds until the season ends, or nil while it has no start date.
local function endsIn(): number?
	return BattlePassConfig.endsIn(os.time())
end

local function running(): boolean
	return (endsIn() or 1) > 0
end

local function testSale(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("StudioTestSale") == true
end

-- The product id something is sold with now (0: not on sale).
local function productId(kind: string): number
	return if testSale() then TEST_IDS[kind] else BattlePassConfig.Products[kind].id
end

-- Whether premium can be bought by this player now (BattlePassRemotes.PassView.sale).
local function saleFor(player: Player): string
	if productId("Premium") == 0 and BattlePassConfig.Products.Premium.pass == 0 then
		return "Soon"
	elseif not running() then
		return "Over"
	end
	local may = PolicyCheck.known(player)
	return if may == nil then "Checking" elseif may then "Open" else "NotHere"
end

-- A save still on last season starts this one (what was left unclaimed pays coins), and a premium already paid for is used, and
-- crates still owed go into the inventory.
-- Returns those coins.
local function settle(data: any): number
	local leftover = PassOperations.startSeason(data)
	PurchaseOperations.usePass(data, running())
	PurchaseOperations.handOver(data, os.time())
	return leftover
end

local function viewFor(player: Player): BattlePassRemotes.PassView?
	local data = PlayerDataService.getData(player)
	local view = if data then PassOperations.view(data, os.time()) else nil
	if view == nil then
		return nil
	end
	local out = view :: any
	out.endsIn = endsIn()
	out.sale = saleFor(player)
	out.kept = PurchaseOperations.kept(data)
	out.owed = PurchaseOperations.owed(data)
	return out
end

local function tell(player: Player, news: BattlePassRemotes.News?)
	local set = remotes
	local view = viewFor(player)
	if set and view and player.Parent == Players then
		set.changed:FireClient(player, view, news)
	end
end

function BattlePassService.push(player: Player)
	tell(player, nil)
end

--[[
	Adds pass XP for what was done: BattlePassConfig.Xp name -> how many times. Call it only where the server itself saved
	that thing. Returns the XP added (0 while the pass is off, over or the save isn't there).
]]
function BattlePassService.earn(player: Player, done: { [string]: number }): number
	if not started or not running() or PlayerDataService.getData(player) == nil then
		return 0
	end
	local gained, before, after, leftover = 0, 0, 0, 0
	PlayerDataService.update(player, function(data)
		leftover = settle(data)
		local now = os.time()
		local was = PassOperations.view(data, now)
		for what, times in pairs(done) do
			if times > 0 then
				gained += PassOperations.earn(data, what, times, now)
			end
		end
		local is = PassOperations.view(data, now)
		before, after = if was then was.level + was.bonus else 0, if is then is.level + is.bonus else 0
	end)
	if leftover > 0 then
		PlayerDataService.coinsShown(player, leftover, "Last season's pass")
	end
	if gained > 0 then
		tell(player, { gained = gained, before = before, after = after })
	end
	return gained
end

local function mayAsk(player: Player): boolean
	local now = os.clock()
	if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
		return false
	end
	lastAsked[player] = now
	return true
end

local function pickCrate(): string
	local crates = GearStatsConfig.Crates
	return crates[random:NextInteger(1, #crates)].id
end

-- After a claim: the coins, the Inventory's new crates and the name tag's new title show at once.
local function show(player: Player, reward: BattlePassConfig.Reward, grants: { any })
	local crates = false
	for _, grant in ipairs(grants) do
		if grant.kind == "Coins" then
			PlayerDataService.coinsShown(player, grant.amount, "Battle pass")
		elseif grant.kind == "Crate" then
			crates = true
		end
	end
	if crates or reward.kind == "Plates" then
		InventoryService.changed(player)
	end
	if reward.kind == "Title" and reward.title then
		RankService.titleEarned(player, reward.title)
	end
end

local function claimOne(player: Player, track: any, tier: any): (string, { any })
	local outcome: string, reward: BattlePassConfig.Reward?, grants: { any } = "Rejected", nil, {}
	PlayerDataService.update(player, function(data)
		if track == "Bonus" then
			outcome, reward, grants = PassOperations.claimBonus(data, os.time(), pickCrate)
		else
			outcome, reward, grants = PassOperations.claim(data, track, tier, os.time(), pickCrate)
		end
	end)
	if outcome == "Claimed" and reward then
		print(string.format("[BattlePassService] %s claimed %s %s: %s", player.Name, tostring(track), tostring(tier),
			BattlePassConfig.describe(reward)))
		show(player, reward, grants)
	end
	return outcome, grants
end

local function claimAll(player: Player): (string, number)
	local count = 0
	local view = viewFor(player)
	if view == nil then
		return "Rejected", 0
	end
	for tier = 1, view.level do
		for _, track in ipairs({ "Free", "Premium" }) do
			local reward = BattlePassConfig.reward(track, tier)
			local claimed = if track == "Free" then view.free else view.paid
			if reward and BattlePassConfig.ready(reward) and claimed[tostring(tier)] ~= true and (track == "Free" or view.premium) then
				local outcome = claimOne(player, track, tier)
				if outcome == "Claimed" then
					count += 1
				elseif outcome == "Full" then
					return "Full", count
				end
			end
		end
	end
	if view.premium then
		for _ = view.bonusClaimed + 1, view.bonus do
			local outcome = claimOne(player, "Bonus", 0)
			if outcome ~= "Claimed" then
				return outcome, count
			end
			count += 1
		end
	end
	return if count > 0 then "Claimed" else "Nothing", count
end

-- One second of training for everyone at a rack or on a machine.
local function countSecond()
	for _, player in ipairs(Players:GetPlayers()) do
		if TrainingStationService.trainingLift(player) or CardioMachineService.ridingKind(player) then
			local seconds = (trained[player] or 0) + 1
			if seconds >= 60 then
				seconds = 0
				BattlePassService.earn(player, { TrainMinute = 1 })
			end
			trained[player] = seconds
		end
	end
end

-- The admin panel, for testing: premium on or off, more levels, or this season's level set with nothing claimed.
function BattlePassService.togglePremium(player: Player): boolean
	local view = viewFor(player)
	local ok = false
	if view then
		PlayerDataService.update(player, function(data)
			ok = PassOperations.setPremium(data, not view.premium)
		end)
		tell(player, nil)
	end
	return ok
end

function BattlePassService.addLevels(player: Player, levels: number): boolean
	local ok = false
	local before = viewFor(player)
	PlayerDataService.update(player, function(data)
		ok = PassOperations.addLevels(data, levels)
	end)
	local after = viewFor(player)
	if before and after then
		tell(player, { gained = after.xp - before.xp, before = before.level + before.bonus, after = after.level + after.bonus })
	end
	return ok
end

function BattlePassService.setLevel(player: Player, level: number): boolean
	local ok = false
	PlayerDataService.update(player, function(data)
		ok = PassOperations.setLevel(data, level)
	end)
	tell(player, nil)
	return ok
end

-- After a paid receipt is in the save: premium goes on (or waits for the next season) and their screen says so.
local function bought(player: Player, kind: string)
	GameFunnels.passBought(player)
	local before = viewFor(player)
	PlayerDataService.update(player, function(data)
		settle(data)
	end)
	local after = viewFor(player)
	if before and after then
		if after.premium and not before.premium then
			PurchaseShow.grant(player, kind)
		end
		tell(player, { gained = after.xp - before.xp, before = before.level + before.bonus, after = after.level + after.bonus,
			bought = if after.premium and not before.premium then kind else "Kept" })
	end
end

local function buy(player: Player, kind: any): string
	if typeof(kind) ~= "string" or BattlePassConfig.Products[kind] == nil then
		return "Rejected"
	end
	local view = viewFor(player)
	if view == nil then
		return "Rejected"
	elseif productId(kind) == 0 and BattlePassConfig.Products[kind].pass == 0 then
		return "Soon"
	elseif not running() then
		return "Over"
	elseif view.premium then
		return "Owned"
	elseif not BattlePassConfig.levelsFit(kind, view.level) then
		return "TooHigh"
	elseif not PolicyCheck.mayBuyRandom(player) then
		return if PolicyCheck.known(player) == nil then "NoAnswer" else "NotHere"
	end
	-- (with a game pass made, the test sale goes through PassService below, like a paid one)
	if testSale() and BattlePassConfig.Products[kind].pass == 0 then
		GameFunnels.passPriced(player)
		task.spawn(ReceiptService.process, { PlayerId = player.UserId, ProductId = TEST_IDS[kind], PurchaseId = "TEST-" .. HttpService:GenerateGUID(false) })
		return "Prompted"
	end
	-- (sold as this season's game pass: the same one as on the Store page, so nobody can pay twice)
	if BattlePassConfig.Products[kind].pass ~= 0 then
		local up = PassService.prompt(player, kind)
		if up then
			GameFunnels.passPriced(player)
		end
		return if up then "Prompted" else "NoAnswer"
	end
	local ok, problem = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, productId(kind))
	if not ok then
		warn("[BattlePassService] the buying window didn't open: " .. tostring(problem))
		return "NoAnswer"
	end
	GameFunnels.passPriced(player)
	return "Prompted"
end

function BattlePassService.start()
	-- (before the check: what was paid for is given even on a server where the pass is off)
	if not started then
		for kind, product in pairs(BattlePassConfig.Products) do
			local sold = {
				name = product.name,
				give = function(data: any, purchaseId: string): (boolean, boolean)
					return PurchaseOperations.give(data, purchaseId, kind)
				end,
				after = function(player: Player)
					bought(player, kind)
				end,
			}
			ReceiptService.sell(product.id, sold)
			if RunService:IsStudio() then
				ReceiptService.sell(TEST_IDS[kind], sold)
			end
			PassService.add(kind, {
				id = product.pass, name = product.name,
				give = function(data: any): boolean
					return PurchaseOperations.givePass(data, product.pass, kind, running())
				end,
				after = sold.after,
			})
		end
	end
	if started or not BattlePassConfig.open() then
		return
	end
	started = true
	local set = BattlePassRemotes.createOnServer(ReplicatedStorage)
	remotes = set

	set.get.OnServerInvoke = function(player: Player): BattlePassRemotes.PassView?
		if not mayAsk(player) or PlayerDataService.getData(player) == nil then
			return nil
		end
		local leftover = 0
		PlayerDataService.update(player, function(data)
			leftover = settle(data)
		end)
		-- (what they may buy isn't known yet: ask Roblox, and tell their screen when it answers)
		if saleFor(player) == "Checking" then
			task.spawn(function()
				PolicyCheck.mayBuyRandom(player)
				if saleFor(player) ~= "Checking" then
					tell(player, nil)
				end
			end)
		end
		if leftover > 0 then
			PlayerDataService.coinsShown(player, leftover, "Last season's pass")
		end
		return viewFor(player)
	end

	set.claim.OnServerInvoke = function(player: Player, track: any, tier: any): any
		if not mayAsk(player) then
			return { outcome = "Busy" }
		elseif (track ~= "Free" and track ~= "Premium" and track ~= "Bonus") or typeof(tier) ~= "number"
			or PlayerDataService.getData(player) == nil then
			return { outcome = "Rejected" }
		end
		local outcome, grants = claimOne(player, track, tier)
		return { outcome = outcome, view = viewFor(player), got = if outcome == "Claimed" then grants else nil }
	end

	set.claimAll.OnServerInvoke = function(player: Player): any
		if not mayAsk(player) then
			return { outcome = "Busy", count = 0 }
		elseif PlayerDataService.getData(player) == nil then
			return { outcome = "Rejected", count = 0 }
		end
		local outcome, count = claimAll(player)
		return { outcome = outcome, count = count, view = viewFor(player) }
	end

	set.buy.OnServerInvoke = function(player: Player, kind: any): string
		return if mayAsk(player) then buy(player, kind) else "Busy"
	end

	Players.PlayerRemoving:Connect(function(player)
		lastAsked[player] = nil
		trained[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			countSecond()
		end
	end)
end

return BattlePassService
