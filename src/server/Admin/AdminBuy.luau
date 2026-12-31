--!strict
--[[
	AdminBuy
	Server / Admin

	The admin panel's BUY TEST page (user 2026-12-30: "add a robux buy test to the admin panel so i can test buying stuff, i gotta
	be able to test them in studio"). STUDIO ONLY, and only while Studio saves nothing: outside Studio every call is refused, and no real save is ever touched.

		fresh(player)             turns the test sale on (workspace StudioTestSale) and makes them own nothing, so the STORE, the PASS
		                          and the strongman's bag sell everything the way a player sees it, for TEST BUY instead of Robux
		run(player, { id, value })  id = a key below, value "Buy" (taken away first, then bought like a real one) or "Take"
		view(player)              what they own now, or nil outside Studio

	The owner owns every pass of their own game on Roblox, so without this nothing can ever be bought by them. A test purchase goes
	through the same code as a paid one (PassService for the passes, ReceiptService for Titan Fuel); only Roblox's window is left out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local ServerRoot = script.Parent.Parent
local PlayerDataFolder = ServerRoot:WaitForChild("PlayerData")
local PassOperations = require(PlayerDataFolder:WaitForChild("PassOperations"))
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local ProfileOperations = require(PlayerDataFolder:WaitForChild("ProfileOperations"))

local AdminBuy = {}

-- Why it can't be done here, or nil. (With "Studio access to API services" on, Studio uses the REAL saves: then it is refused too.)
local function whyNot(player: Player): string?
	if not RunService:IsStudio() then
		return "Only in Studio."
	elseif not PlayerDataService.nothingIsSaved() then
		return "Studio is using your real save, so test buying is off. Turn off Studio access to API services in the game's settings."
	elseif PlayerDataService.getData(player) == nil then
		return "Your save hasn't loaded."
	end
	return nil
end

local TITAN = "TitanFuel"

-- (asked for when used: some of these need AdminService themselves)
local function economy(name: string): any
	return require(ServerRoot:WaitForChild("Economy"):WaitForChild(name) :: any)
end

local function isOn(): boolean
	return Workspace:GetAttribute("StudioTestSale") == true
end

local function nameOf(key: any): string?
	local item = StoreConfig.find(key)
	local premium = if typeof(key) == "string" then BattlePassConfig.Products[key] else nil
	local extra = if typeof(key) == "string" then StoreConfig.Extras[key] else nil
	return if item then item.name elseif premium then premium.name elseif extra then extra.name else nil
end

-- What buying `key` put in the save, out again.
local function takeSaved(player: Player, key: string)
	local item = StoreConfig.find(key)
	PlayerDataService.update(player, function(data: any)
		if key == TITAN then
			data.boosts.titan = false
		elseif key == "LuckSpin" then
			data.purchases.spins = 0
		elseif key == "QuestReset" then
			data.purchases.questResets = 0
			data.dailyQuests.paidResetDayKey = ""
		elseif item and item.person then
			ProfileOperations.adminResetSet(data, item.person)
		elseif BattlePassConfig.Products[key] then
			-- (the pass from level 0: PREMIUM PLUS can't be bought past level 50)
			PassOperations.setLevel(data, 0)
			PassOperations.setPremium(data, false)
			local bought = data.purchases
			bought.premium, bought.plus = 0, 0
			for _, product in pairs(BattlePassConfig.Products) do
				bought.passes[tostring(product.pass)] = nil
			end
		end
	end)
end

local function take(player: Player, key: string)
	takeSaved(player, key)
	local passes = economy("PassService")
	if BattlePassConfig.Products[key] then
		-- (either of the two is premium, so they go together)
		for kind in pairs(BattlePassConfig.Products) do
			passes.testForget(player, kind)
		end
	elseif key ~= TITAN and StoreConfig.Extras[key] == nil then
		passes.testForget(player, key)
	end
end

local function owned(player: Player): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, item in ipairs(StoreConfig.Items) do
		out[item.key] = player:GetAttribute(StoreConfig.attribute(item.key)) == true
	end
	for kind in pairs(BattlePassConfig.Products) do
		out[kind] = player:GetAttribute(StoreConfig.attribute(kind)) == true
	end
	local data = PlayerDataService.getData(player) :: any
	out[TITAN] = data ~= nil and data.boosts.titan == true
	out.LuckSpin = data ~= nil and data.purchases.spins >= 1
	out.QuestReset = data ~= nil and data.purchases.questResets >= 1
	return out
end

-- Their screens show it at once: the STORE, the PASS and their name's colour.
local function show(player: Player)
	economy("PassService").nameLook(player)
	economy("StoreService").push(player)
	economy("BattlePassService").push(player)
end

local function takeAll(player: Player)
	Workspace:SetAttribute("StudioTestSale", true)
	for _, item in ipairs(StoreConfig.Items) do
		take(player, item.key)
	end
	take(player, "Premium")
	for key in pairs(StoreConfig.Extras) do
		take(player, key)
	end
end

function AdminBuy.view(player: Player): { [string]: boolean }?
	return if RunService:IsStudio() then owned(player) else nil
end

function AdminBuy.fresh(player: Player, _value: any): (boolean, string)
	local problem = whyNot(player)
	if problem then
		return false, problem
	end
	takeAll(player)
	show(player)
	return true, "You own nothing now. Everything is for sale as TEST BUY."
end

function AdminBuy.run(player: Player, value: any): (boolean, string)
	local key = if typeof(value) == "table" then value.id else nil
	local name = nameOf(key)
	local problem = whyNot(player)
	if problem then
		return false, problem
	elseif name == nil then
		return false, "That isn't for sale."
	end
	if isOn() then
		take(player, key)
	else
		takeAll(player)
	end
	show(player)
	if value.value ~= "Buy" then
		return true, name .. " taken back."
	end
	if key == TITAN then
		economy("StoreService").testTitan(player)
	elseif StoreConfig.Extras[key] then
		economy("ExtraService").test(player, key)
	elseif not economy("PassService").prompt(player, key) then
		return false, name .. " couldn't be bought."
	end
	return true, name .. " bought. No Robux used."
end

return AdminBuy
