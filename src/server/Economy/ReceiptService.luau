--!strict
--[[
	ReceiptService
	Server / Economy

	EVERYTHING SOLD FOR ROBUX (Developer Products) is given here, and only here: Roblox allows one ProcessReceipt for the whole
	game (built 2026-12-27 for the battle pass's premium; LuckService's SPIN NOW will be the next one).

		ReceiptService.sell(productId, {
			name = "PREMIUM PASS",
			give = function(data, purchaseId) -> (inTheSave, givenNow)   -- PurchaseOperations: no yields
			after = function(player)                                      -- once, when it was given now (the screen)
		})
		ReceiptService.start()                                            -- after every sell()

	WHOEVER PAYS ALWAYS GETS IT:
		- the purchase's id and what it bought go into the save in one step, so the same one is never given twice
		- Roblox is told "given" only once that save is really in the DataStore. Until then it stays unsettled on Roblox's side
		  and comes back when they join again
		- a purchase that arrives while the save is still loading waits for it
		- one for a product this server doesn't know (a newer version sells it) is left for a server that does

	Which products a player may be offered is not decided here (BattlePassService asks PolicyCheck before the prompt).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local PlayerDataFolder = script.Parent.Parent:WaitForChild("PlayerData")
local PlayerDataService = require(PlayerDataFolder:WaitForChild("PlayerDataService"))
local PurchaseOperations = require(PlayerDataFolder:WaitForChild("PurchaseOperations"))

export type Product = {
	name: string,
	give: (data: any, purchaseId: string, player: Player) -> (boolean, boolean),
	after: (player: Player) -> (),
}

local ReceiptService = {}

local WAIT_FOR_SAVE_SECONDS = 120

local products: { [number]: Product } = {}
local started = false

function ReceiptService.sell(productId: number, product: Product)
	-- (0: not made on Roblox yet)
	if productId ~= 0 then
		assert(products[productId] == nil, "[ReceiptService] two things with the same product id")
		products[productId] = product
	end
end

-- One receipt. Also called for the admin's BUY TEST.
function ReceiptService.process(receipt: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local product = products[receipt.ProductId]
	local purchaseId = receipt.PurchaseId
	if product == nil or typeof(purchaseId) ~= "string" then
		warn(string.format("[ReceiptService] a purchase of product %s, which this server doesn't sell", tostring(receipt.ProductId)))
		return later
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil or PlayerDataService.waitForData(player, WAIT_FOR_SAVE_SECONDS) == nil then
		return later
	end
	-- (paid with real Robux while they practise on a copy: given on their next visit. Test purchases have ids below 0.)
	if PlayerDataService.isPractising(player) and receipt.ProductId > 0 then
		return later
	end
	local inTheSave, givenNow = false, false
	PlayerDataService.update(player, function(data)
		inTheSave, givenNow = product.give(data, purchaseId, player)
	end)
	if not inTheSave then
		warn(string.format("[ReceiptService] %s's %s could not be given yet", player.Name, product.name))
		return later
	end
	if givenNow then
		print(string.format("[ReceiptService] %s bought %s", player.Name, product.name))
		task.spawn(product.after, player)
	end
	local saved = PlayerDataService.savedWith(player, function(data)
		return PurchaseOperations.has(data, purchaseId)
	end)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function ReceiptService.start()
	if started then
		return
	end
	started = true
	MarketplaceService.ProcessReceipt = function(receipt)
		return ReceiptService.process(receipt)
	end
end

return ReceiptService
