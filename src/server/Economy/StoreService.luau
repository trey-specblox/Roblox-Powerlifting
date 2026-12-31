--!strict
--[[
	StoreService
	Server / Economy

	THE STORE (StoreConfig, user 2026-12-28): registers everything it sells, tells each player what they own and what can be
	bought, and opens Roblox's buying window when it may. What was paid for comes back through PassService (game passes) or
	ReceiptService (TITAN FUEL), never from the client.

	What each one does lives where it works: a pack's moves here, SKIP SPIN in the client's CrateOpening and CelebrationSpinner
	(it only skips pictures; the server has already rolled), SECOND PAN in KitchenService, STRONGMAN ALERT in RareStrongman and
	TeleportService, TITAN FUEL in GainBoosts (boosts.titan).

	SECURITY BOUNDARY: the client sends one key. Titan Fuel also needs the player to stand by the strongman.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))

local ServerRoot = script.Parent.Parent
local PlayerDataFolder = ServerRoot:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local ProfileOperations = require(PlayerDataFolder:WaitForChild("ProfileOperations"))
local PurchaseOperations = require(PlayerDataFolder:WaitForChild("PurchaseOperations"))
local PassService = require(script.Parent:WaitForChild("PassService"))
local PurchaseShow = require(script.Parent:WaitForChild("PurchaseShow"))
local TitanBody = require(script.Parent:WaitForChild("TitanBody"))
local ReceiptService = require(script.Parent:WaitForChild("ReceiptService"))
local ExtraService = require(script.Parent:WaitForChild("ExtraService"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local RareStrongman = require(ServerRoot:WaitForChild("World"):WaitForChild("RareStrongman"))

local StoreService = {}

local MIN_SECONDS_BETWEEN_ASKS = 0.3
-- The Studio test sale's id for Titan Fuel (never a real one; BattlePassService has -1 and -2).
local TEST_TITAN_ID = -3

local started = false
local remotes: StoreRemotes.RemoteSet? = nil
local lastAsked: { [Player]: number } = {}

local function testSale(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("StudioTestSale") == true
end

local function hasMoves(data: any, person: string): boolean
	for _, move in ipairs(GymQuestConfig.Lines[person].rolls) do
		if not ProfileOperations.ownsLoadoutItem(data, move.kind, move.id) then
			return false
		end
	end
	return true
end

-- One item's state for this player (StoreRemotes.View). May yield (it asks Roblox).
local function stateOf(player: Player, item: StoreConfig.Item): string
	local data = PlayerDataService.getData(player)
	if item.key == "TitanFuel" then
		if data and (data :: any).boosts.titan == true then
			return "Owned"
		end
		return if item.id ~= 0 or testSale() then "Open" else "Soon"
	elseif not PassService.onSale(item.key) then
		return "Soon"
	elseif PassService.owns(player, item.key) then
		return "Owned"
	elseif item.person and data and hasMoves(data, item.person) then
		return "Have"
	end
	return "Open"
end

local function viewFor(player: Player): StoreRemotes.View
	local view: StoreRemotes.View = {}
	local waiting = 0
	for _, item in ipairs(StoreConfig.Items) do
		waiting += 1
		task.spawn(function()
			local ok, state = pcall(stateOf, player, item)
			view[item.key] = if ok then state else "Soon"
			waiting -= 1
		end)
	end
	local since = os.clock()
	while waiting > 0 and os.clock() - since < 10 do
		task.wait()
	end
	if player.Parent == Players then
		PassService.nameLook(player) -- (their save is loaded now)
	end
	return view
end

local function tell(player: Player, bought: string?)
	local set = remotes
	if set and player.Parent == Players then
		if bought then
			PurchaseShow.grant(player, bought)
		end
		set.changed:FireClient(player, viewFor(player), bought)
	end
end

-- STUDIO ONLY: Titan Fuel with a made-up receipt, through the same code as a paid one (also the admin panel's BUY TEST).
function StoreService.testTitan(player: Player)
	if testSale() then
		TitanBody.prepare(player)
		task.spawn(ReceiptService.process, { PlayerId = player.UserId, ProductId = TEST_TITAN_ID, PurchaseId = "TEST-" .. HttpService:GenerateGUID(false) })
	end
end

-- Their STORE again, as it is now.
function StoreService.push(player: Player)
	tell(player, nil)
end

local function buy(player: Player, key: any): string
	if typeof(key) == "string" and StoreConfig.Extras[key] then
		return ExtraService.buy(player, key)
	end
	local item = StoreConfig.find(key)
	if item == nil or PlayerDataService.getData(player) == nil then
		return "Rejected"
	end
	local state = stateOf(player, item)
	if state ~= "Open" then
		return state
	elseif item.kind == "Pass" then
		return if PassService.prompt(player, item.key) then "Prompted" else "NoAnswer"
	elseif not RareStrongman.isNear(player) then
		return "TooFar"
	end
	-- (the giant they become when they drink it takes some seconds to make: begun while Roblox asks them)
	TitanBody.prepare(player)
	if testSale() then
		StoreService.testTitan(player)
		return "Prompted"
	end
	local ok, problem = pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, item.id)
	if not ok then
		warn("[StoreService] the buying window didn't open: " .. tostring(problem))
	end
	return if ok then "Prompted" else "NoAnswer"
end

function StoreService.start()
	if started then
		return
	end
	started = true
	ExtraService.start()
	for _, item in ipairs(StoreConfig.Items) do
		if item.kind == "Pass" then
			local person = item.person
			PassService.add(item.key, {
				id = item.id, name = item.name,
				-- (the three moves are theirs for good, and each goes in the first slot still on the Default)
				give = if person then function(data: any): boolean
					if hasMoves(data, person) then
						return false
					end
					for _, move in ipairs(GymQuestConfig.Lines[person].rolls) do
						ProfileOperations.giveLoadoutItem(data, move.kind, move.id)
					end
					return true
				end else nil,
			})
		else
			local sold = {
				name = item.name,
				give = PurchaseOperations.giveTitan,
				after = function(player: Player)
					tell(player, item.key)
					GearService.announceLegendary(player, item.name, "Bought")
				end,
			}
			ReceiptService.sell(item.id, sold)
			if RunService:IsStudio() then
				ReceiptService.sell(TEST_TITAN_ID, sold)
			end
		end
	end
	PassService.changed(function(player, key, boughtNow)
		if boughtNow and StoreConfig.find(key) then
			tell(player, key)
		end
	end)

	PurchaseShow.start()
	local set = StoreRemotes.createOnServer(ReplicatedStorage)
	remotes = set
	local function mayAsk(player: Player): boolean
		local now = os.clock()
		if now - (lastAsked[player] or -math.huge) < MIN_SECONDS_BETWEEN_ASKS then
			return false
		end
		lastAsked[player] = now
		return true
	end
	set.get.OnServerInvoke = function(player: Player): StoreRemotes.View?
		return if mayAsk(player) and PlayerDataService.getData(player) then viewFor(player) else nil
	end
	set.buy.OnServerInvoke = function(player: Player, key: any): string
		return if mayAsk(player) then buy(player, key) else "Busy"
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAsked[player] = nil
	end)
end

return StoreService
