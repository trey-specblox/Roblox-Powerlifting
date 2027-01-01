--!strict
--[[
	PurchaseOperations
	Server / PlayerData

	What was bought with Robux, on one save (`purchases`, PlayerProfileSchema version 48). Pure rules, no yields: a receipt
	and what it bought are written in the same step, so a save always holds both or neither.

		has(data, purchaseId)            whether this purchase was already given
		give(data, purchaseId, kind)     writes it down with what it bought ("Premium" | "PremiumPlus" of the battle pass).
		                                 True when it is in the save after the call, given now or before; the second answer
		                                 says whether it was given now
		givePass(data, passId, kind)     the same for a season's premium bought as a GAME PASS: each pass once, for ever
		giveTitan(data, purchaseId)      TITAN FUEL (StoreConfig): +50% to all stat gains for good
		giveLuckSpin(data, purchaseId)   one more spin of the Wheel of Luck: it waits in `purchases.spins` until it is used
		giveQuestReset(data, purchaseId, nowUnix)   RESET DAILY QUESTS: used at once when it can be, else it waits (QuestReset)
		giveCookSkip(data, purchaseId, nowUnix, pan)   one cook skip, used at once on `pan` (1 or 2); it waits in `kitchen.skips`
		                                 when that pan is done or empty by then, or when `pan` is nil
		usePass(data, running)           turns a paid premium into this season's premium (PassOperations.setPremium), with
		                                 its levels, and writes its crates down as owed. One paid for while premium is already on, or after the season's end,
		                                 waits for the next season: money is never taken for nothing
		kept(data)                       how many are waiting like that
		handOver(data, nowUnix)          puts the owed crates in the inventory, as many as fit; the rest stay owed
		owed(data)                       how many crates are still owed

	SECURITY BOUNDARY: only ReceiptService calls give, giveTitan, giveLuckSpin, giveQuestReset and giveCookSkip, with a receipt Roblox sent, and only PassService givePass,
	once Roblox says they own it. No client value reaches here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePassConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local PlayerProfileSchema = require(script.Parent:WaitForChild("PlayerProfileSchema"))
local PassOperations = require(script.Parent:WaitForChild("PassOperations"))
local ProfileOperations = require(script.Parent:WaitForChild("ProfileOperations"))
local QuestReset = require(script.Parent:WaitForChild("QuestReset"))

type ProfileData = PlayerProfileSchema.ProfileData

local PurchaseOperations = {}

-- Roblox only sends a purchase again while it isn't settled, so the newest ones are enough.
local MAX_RECEIPTS = 100
local FIELDS = { Premium = "premium", PremiumPlus = "plus" } :: { [string]: string }

local function usable(data: any): any?
	local bought = if typeof(data) == "table" then data.purchases else nil
	return if typeof(bought) == "table" and typeof(bought.receipts) == "table" and typeof(bought.premium) == "number"
		and typeof(bought.plus) == "number" and typeof(bought.crates) == "table" then bought else nil
end

function PurchaseOperations.has(data: any, purchaseId: string): boolean
	local bought = usable(data)
	return bought ~= nil and table.find(bought.receipts, purchaseId) ~= nil
end

local function writeDown(bought: any, purchaseId: string)
	table.insert(bought.receipts, purchaseId)
	while #bought.receipts > MAX_RECEIPTS do
		table.remove(bought.receipts, 1)
	end
end

-- The levels and golden crates that come with a kind of premium.
local function plusExtras(data: ProfileData, bought: any, kind: string)
	local product = BattlePassConfig.Products[kind]
	if product.levels > 0 then
		PassOperations.addLevels(data, product.levels)
	end
	if product.crates > 0 then
		local crate = BattlePassConfig.Season.goldCrate
		bought.crates[crate] = (bought.crates[crate] or 0) + product.crates
	end
end

function PurchaseOperations.give(data: ProfileData, purchaseId: string, kind: string): (boolean, boolean)
	local bought = usable(data)
	local field = FIELDS[kind]
	if bought == nil or field == nil or purchaseId == "" then
		return false, false
	elseif PurchaseOperations.has(data, purchaseId) then
		return true, false
	end
	bought[field] += 1
	writeDown(bought, purchaseId)
	return true, true
end

-- A season's game pass. PREMIUM PLUS bought by somebody who has premium already (Roblox's own page can't refuse it) gives its
-- levels and crates now; premium itself they have. `running`: the season is on.
function PurchaseOperations.givePass(data: ProfileData, passId: number, kind: string, running: boolean): boolean
	local bought = usable(data)
	local field = FIELDS[kind]
	if bought == nil or field == nil or typeof(bought.passes) ~= "table" or bought.passes[tostring(passId)] == true then
		return false
	end
	bought.passes[tostring(passId)] = true
	local pass = (data :: any).battlePass
	if kind == "PremiumPlus" and running and typeof(pass) == "table" and pass.season == BattlePassConfig.Season.number and pass.premium == true then
		plusExtras(data, bought, kind)
	else
		bought[field] += 1
	end
	return true
end

function PurchaseOperations.giveTitan(data: ProfileData, purchaseId: string): (boolean, boolean)
	local bought, boosts = usable(data), (data :: any).boosts
	if bought == nil or typeof(boosts) ~= "table" or purchaseId == "" then
		return false, false
	elseif PurchaseOperations.has(data, purchaseId) then
		return true, false
	end
	boosts.titan = true
	writeDown(bought, purchaseId)
	return true, true
end

-- One more of something that is bought again and again (`field` of `purchases`).
local function giveOne(data: ProfileData, purchaseId: string, field: string): (boolean, boolean)
	local bought = usable(data)
	if bought == nil or typeof(bought[field]) ~= "number" or purchaseId == "" then
		return false, false
	elseif PurchaseOperations.has(data, purchaseId) then
		return true, false
	end
	bought[field] += 1
	writeDown(bought, purchaseId)
	return true, true
end

function PurchaseOperations.giveLuckSpin(data: ProfileData, purchaseId: string): (boolean, boolean)
	return giveOne(data, purchaseId, "spins")
end

function PurchaseOperations.giveQuestReset(data: ProfileData, purchaseId: string, nowUnix: number): (boolean, boolean)
	local inTheSave, now = giveOne(data, purchaseId, "questResets")
	if now then
		QuestReset.use(data, nowUnix)
	end
	return inTheSave, now
end

function PurchaseOperations.giveCookSkip(data: ProfileData, purchaseId: string, nowUnix: number, pan: number?): (boolean, boolean)
	local bought, kitchen = usable(data), (data :: any).kitchen
	if bought == nil or typeof(kitchen) ~= "table" or typeof(kitchen.skips) ~= "number" or purchaseId == "" then
		return false, false
	elseif PurchaseOperations.has(data, purchaseId) then
		return true, false
	end
	kitchen.skips += 1
	writeDown(bought, purchaseId)
	if pan then
		ProfileOperations.useCookSkip(data, nowUnix, pan)
	end
	return true, true
end

function PurchaseOperations.kept(data: any): number
	local bought = usable(data)
	return if bought then bought.premium + bought.plus else 0
end

-- Returns what was used ("Premium" | "PremiumPlus"), or nil. `running`: the season is on.
function PurchaseOperations.usePass(data: ProfileData, running: boolean): string?
	local bought = usable(data)
	local pass = (data :: any).battlePass
	if bought == nil or not running or typeof(pass) ~= "table" or pass.season ~= BattlePassConfig.Season.number
		or pass.premium == true then
		return nil
	end
	for _, kind in ipairs({ "PremiumPlus", "Premium" }) do
		local field = FIELDS[kind]
		if bought[field] >= 1 and PassOperations.setPremium(data, true) then
			bought[field] -= 1
			plusExtras(data, bought, kind)
			return kind
		end
	end
	return nil
end

function PurchaseOperations.handOver(data: ProfileData, nowUnix: number)
	local bought = usable(data)
	if bought == nil then
		return
	end
	for crate, left in pairs(table.clone(bought.crates)) do
		while left >= 1 and ProfileOperations.giveRewards(data, { { kind = "Crate", crate = crate } :: any }, nowUnix) == "Given" do
			left -= 1
		end
		bought.crates[crate] = if left >= 1 then left else nil
	end
end

function PurchaseOperations.owed(data: any): number
	local bought = usable(data)
	local total = 0
	for _, left in pairs(if bought then bought.crates else {}) do
		total += left
	end
	return total
end

return PurchaseOperations
