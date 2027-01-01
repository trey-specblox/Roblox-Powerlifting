--!strict
--[[
	ExtraBuy
	Client / UI

	The buying buttons that stand where the thing is used (StoreConfig.Extras): one more spin on the Wheel of Luck's card (LuckMenu)
	RESET DAILY QUESTS on the quest page (QuestsMenu) and a COOK SKIP from the chef (KitchenMenu).

		ExtraBuy.price(key, found)     its price in Robux from Roblox, or nil (found is called again when it is known)
		ExtraBuy.ask(key, closed, pan) asks the server; Roblox's buying window comes up. Returns nil when it did, else words that say why
		                               not ("" when there was nothing to pay: a reset that was waiting). `closed(paid)` when the window is gone
		ExtraBuy.onBought(key, seen)   it is theirs. `seen()` returns true when its own screen is open and shows it; else a small note
		                               comes up (PurchaseCard.note)

	Display only: the server decides (Economy/ExtraService) and the receipt gives it.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))

local PremiumOffer = require(script.Parent:WaitForChild("PremiumOffer"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))

local ExtraBuy = {}

local WHY_NOT = {
	NotHere = "Roblox doesn't allow this where you are.",
	TooFar = "Come closer to the wheel.",
	HaveSpin = "You still have a spin. Use that one first.",
	Nothing = "Finish a quest first.",
	Used = "You did this today already. Again tomorrow.",
	Soon = "Not for sale yet.",
	HaveSkip = "You still have a cook skip. Use that one first.",
	NotCooking = "That one is done already.",
	AlmostDone = "That one is almost done. Keep your Robux.",
	NoAnswer = "Roblox didn't answer. Try again.",
}

local waiting: { [number]: (boolean) -> () } = {}

function ExtraBuy.price(key: string, found: (string?) -> ())
	PremiumOffer.priceOf(StoreConfig.Extras[key].id, Enum.InfoType.Product, found)
end

function ExtraBuy.ask(key: string, closed: (boolean) -> (), pan: number?): string?
	local id = StoreConfig.Extras[key].id
	waiting[id] = closed
	PremiumOffer.window(true)
	local ok, outcome = pcall(function()
		return StoreRemotes.waitForClient(ReplicatedStorage).buy:InvokeServer(key, pan)
	end)
	if ok and outcome == "Prompted" then
		return nil
	end
	waiting[id] = nil
	PremiumOffer.window(false) -- (no window came up)
	return if ok and outcome == "Reset" then "" else WHY_NOT[outcome] or "That didn't work. Try again."
end

function ExtraBuy.onBought(key: string, seen: () -> boolean)
	StoreRemotes.waitForClient(ReplicatedStorage).extra.OnClientEvent:Connect(function(which: any)
		if which ~= key then
			return
		end
		PremiumOffer.window(false)
		if not seen() then
			local extra = StoreConfig.Extras[key]
			PurchaseCard.note(extra.name, extra.picture, extra.colour, extra.deep, extra.thanks)
		end
	end)
end

MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, paid)
	local closed = waiting[productId]
	if closed and userId == Players.LocalPlayer.UserId then
		waiting[productId] = nil
		closed(paid)
	end
end)

return ExtraBuy
