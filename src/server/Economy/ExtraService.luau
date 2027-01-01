--!strict
--[[
	ExtraService
	Server / Economy

	THE SMALL THINGS SOLD FOR ROBUX WHERE THEY ARE USED, not in the STORE (StoreConfig.Extras, user 2026-12-30): one more spin of
	the Wheel of Luck, on the wheel's own card, RESET DAILY QUESTS, on the quest page, and a COOK SKIP (user 2027-01-01), from the
	chef while something is cooking. Developer Products: they can be bought again and again.

		buy(player, key, pan)  what the button asks for (StoreService hands StoreRemotes.buy on). Checks, then opens Roblox's buying
		                       window: "Prompted", "Reset" (a reset paid for earlier was used: no Robux), or why not
		luckState(player)      whether a spin can be offered now: "Open", "NotHere", "Checking" or "Soon"
		test(player, key)      STUDIO ONLY: bought with a made-up receipt through the same code (also the admin panel's BUY TEST)

	A SPIN IS A PAID RANDOM ITEM (Roblox's rules): never offered to a player whose country doesn't allow it (PolicyCheck), and every
	result's chance is on the wheel's card before it is paid for.

	SECURITY BOUNDARY: the client only asks. What was paid for comes back as a receipt (ReceiptService); PurchaseOperations writes
	it down with the receipt in one step, so it is given once and never lost.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))

local PlayerDataFolder = script.Parent.Parent:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local PurchaseOperations = require(PlayerDataFolder:WaitForChild("PurchaseOperations"))
local QuestReset = require(PlayerDataFolder:WaitForChild("QuestReset"))
local PolicyCheck = require(script.Parent:WaitForChild("PolicyCheck"))
local ReceiptService = require(script.Parent:WaitForChild("ReceiptService"))

local ExtraService = {}

local started = false
-- The pan each player asked to have finished, until its receipt comes.
local panFor: { [Player]: number } = {}

local function testSale(player: Player): boolean
	return StoreConfig.testing(player)
end

function ExtraService.luckState(player: Player): string
	if not StoreConfig.onSale(StoreConfig.Extras.LuckSpin, player) then
		return "Soon"
	end
	local may = PolicyCheck.known(player)
	return if may == nil then "Checking" elseif may then "Open" else "NotHere"
end

-- Tells their screens what `key` changed.
local function tell(player: Player, key: string)
	if player.Parent == Players then
		StoreRemotes.createOnServer(ReplicatedStorage).extra:FireClient(player, key)
	end
end

function ExtraService.test(player: Player, key: string)
	local extra = StoreConfig.Extras[key]
	if extra and testSale(player) then
		task.spawn(ReceiptService.process, { PlayerId = player.UserId, ProductId = extra.testId, PurchaseId = "TEST-" .. HttpService:GenerateGUID(false) })
	end
end

function ExtraService.buy(player: Player, key: string, pan: number): string
	local extra = StoreConfig.Extras[key]
	local data = PlayerDataService.getData(player)
	if extra == nil or data == nil then
		return "Rejected"
	end
	if key == "QuestReset" then
		local state = QuestReset.state(data, os.time())
		if state == "Waiting" then
			local used = false
			PlayerDataService.update(player, function(live)
				used = QuestReset.use(live, os.time())
			end)
			if used then
				tell(player, key)
			end
			return if used then "Reset" else "Rejected"
		elseif state ~= "Open" then
			return state
		end
	elseif key == "CookSkip" then
		local kitchen = PlayerDataService.getKitchen(player)
		local cook: any = if kitchen and pan == 2 then kitchen.second else kitchen
		if kitchen == nil then
			return "Rejected"
		elseif kitchen.skips >= 1 then
			return "HaveSkip"
		elseif cook.steaks < 1 or cook.readyIn <= 0 then
			return "NotCooking"
		elseif cook.readyIn < KitchenConfig.SkipLeastSeconds then
			return "AlmostDone"
		end
		panFor[player] = pan
	else
		local luck = PlayerDataService.getLuck(player)
		if luck == nil then
			return "Rejected"
		elseif luck.freeSpin or luck.spins >= 1 then
			return "HaveSpin"
		elseif not require(script.Parent:WaitForChild("LuckService") :: any).inRoom(player) then
			return "TooFar"
		elseif not PolicyCheck.mayBuyRandom(player) then
			return "NotHere"
		end
	end
	if not StoreConfig.onSale(extra, player) then
		return "Soon"
	elseif testSale(player) then
		ExtraService.test(player, key)
		return "Prompted"
	end
	local ok, problem = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, extra.id)
	if not ok then
		warn("[ExtraService] the buying window didn't open: " .. tostring(problem))
	end
	return if ok then "Prompted" else "NoAnswer"
end

-- Before ReceiptService.start (StoreService calls it): a receipt can wait for a player from the moment they join.
function ExtraService.start()
	if started then
		return
	end
	started = true
	local gives = {
		LuckSpin = PurchaseOperations.giveLuckSpin,
		QuestReset = function(data: any, purchaseId: string): (boolean, boolean)
			return PurchaseOperations.giveQuestReset(data, purchaseId, os.time())
		end,
		CookSkip = function(data: any, purchaseId: string, player: Player): (boolean, boolean)
			local inTheSave, now = PurchaseOperations.giveCookSkip(data, purchaseId, os.time(), panFor[player])
			if now then
				panFor[player] = nil
			end
			return inTheSave, now
		end,
	} :: { [string]: (any, string, Player) -> (boolean, boolean) }
	for key, extra in pairs(StoreConfig.Extras) do
		local sold = {
			name = extra.name,
			give = gives[key],
			after = function(player: Player)
				if key == "CookSkip" and player.Parent == Players then
					-- (the food on their pan and its clock)
					(require(script.Parent:WaitForChild("KitchenPans")) :: any).refresh(player)
				end
				tell(player, key)
			end,
		}
		ReceiptService.sell(extra.id, sold)
		ReceiptService.sell(extra.testId, sold)
	end
	Players.PlayerRemoving:Connect(function(player)
		panFor[player] = nil
	end)
	-- (asked once on joining, so the wheel's card knows)
	Players.PlayerAdded:Connect(PolicyCheck.mayBuyRandom)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(PolicyCheck.mayBuyRandom, player)
	end
end

return ExtraService
