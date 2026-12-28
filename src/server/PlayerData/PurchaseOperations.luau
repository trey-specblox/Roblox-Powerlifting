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
		usePass(data, running)           turns a paid premium into this season's premium (PassOperations.setPremium), with
		                                 its levels, and writes its crates down as owed. One paid for while premium is already on, or after the season's end,
		                                 waits for the next season: money is never taken for nothing
		kept(data)                       how many are waiting like that
		handOver(data, nowUnix)          puts the owed crates in the inventory, as many as fit; the rest stay owed
		owed(data)                       how many crates are still owed

	SECURITY BOUNDARY: only ReceiptService calls give, with a receipt Roblox sent. No client value reaches here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePassConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local PlayerProfileSchema = require(script.Parent:WaitForChild("PlayerProfileSchema"))
local PassOperations = require(script.Parent:WaitForChild("PassOperations"))
local ProfileOperations = require(script.Parent:WaitForChild("ProfileOperations"))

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

function PurchaseOperations.give(data: ProfileData, purchaseId: string, kind: string): (boolean, boolean)
	local bought = usable(data)
	local field = FIELDS[kind]
	if bought == nil or field == nil or purchaseId == "" then
		return false, false
	elseif PurchaseOperations.has(data, purchaseId) then
		return true, false
	end
	bought[field] += 1
	table.insert(bought.receipts, purchaseId)
	while #bought.receipts > MAX_RECEIPTS do
		table.remove(bought.receipts, 1)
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
			local product = BattlePassConfig.Products[kind]
			if product.levels > 0 then
				PassOperations.addLevels(data, product.levels)
			end
			if product.crates > 0 then
				local crate = BattlePassConfig.Season.goldCrate
				bought.crates[crate] = (bought.crates[crate] or 0) + product.crates
			end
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
