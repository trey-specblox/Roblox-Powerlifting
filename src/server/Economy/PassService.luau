--!strict
--[[
	PassService
	Server / Economy

	GAME PASSES: who owns which (2026-12-28, StoreConfig). Roblox is always asked; nothing about owning one is saved by us.

		PassService.add(key, { id, name, give?, after? })   before start(). `give(data)` puts what is KEPT FOR GOOD in the save
		                                                    and says whether it was new now (a character's moves, premium)
		PassService.owns(player, key)       may yield. False when Roblox doesn't answer: asked again the next time
		PassService.onSale(key)             the pass exists on Roblox (or the Studio test sale is on)
		PassService.prompt(player, key)     opens Roblox's buying window. False when it couldn't
		PassService.changed(function(player, key, boughtNow) end)
		PassService.start()                 after every add(): everyone who joins gets what their passes give

	SECURITY BOUNDARY: "the window closed, they bought it" can be faked by a cheater, and a free trial looks the same, so it only
	makes us ask Roblox again: UserOwnsGamePassAsync for what works while they own it, GetPassOwnershipAsync's `Owned` before
	anything is kept for good.

	STUDIO ONLY, the workspace attribute StudioTestSale = true (the admin panel's BUY TEST sets it): buying gives the pass at once
	until they leave, no Robux, and what they own on Roblox doesn't count.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StoreConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StoreConfig"))
local GearService = require(script.Parent:WaitForChild("GearService"))
local PlayerDataService = require(script.Parent.Parent:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))

export type Pass = { id: number, name: string, give: ((data: any) -> boolean)?, after: ((player: Player) -> ())? }

local PassService = {}

local WAIT_FOR_SAVE_SECONDS = 120
-- After Roblox's window closed: how often it is asked, a second longer apart each time (a new purchase can take a moment).
local ASK_AFTER_BUYING = 5

local passes: { [string]: Pass } = {}
local listeners: { (player: Player, key: string, boughtNow: boolean) -> () } = {}
-- Bought in this visit and confirmed (Roblox may still answer with its older "no"), and the Studio test sale's.
local confirmed: { [Player]: { [string]: boolean } } = {}
local started = false

local function testSale(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("StudioTestSale") == true
end

function PassService.add(key: string, pass: Pass)
	assert(passes[key] == nil and not started, "[PassService] added twice or too late")
	passes[key] = pass
end

function PassService.changed(listener: (player: Player, key: string, boughtNow: boolean) -> ())
	table.insert(listeners, listener)
end

function PassService.onSale(key: string): boolean
	local pass = passes[key]
	return pass ~= nil and (pass.id ~= 0 or testSale())
end

-- true, false, or nil when Roblox didn't answer. `forGood`: really bought, not a free trial.
local function ask(player: Player, pass: Pass, forGood: boolean): boolean?
	if pass.id == 0 or testSale() then
		return false -- (the test sale: only what was test-bought is theirs, or the owner of the game could never buy anything)
	end
	local ok, answer = pcall(function(): any
		if forGood then
			return (MarketplaceService :: any):GetPassOwnershipAsync(player, pass.id)
		end
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
	end)
	if not ok then
		warn(string.format("[PassService] Roblox didn't say whether %s owns %s: %s", player.Name, pass.name, tostring(answer)))
		return nil
	elseif forGood then
		return typeof(answer) == "table" and answer.Owned == true
	end
	return answer == true
end

function PassService.owns(player: Player, key: string): boolean
	local pass = passes[key]
	if pass == nil then
		return false
	elseif confirmed[player] and confirmed[player][key] then
		return true
	end
	return ask(player, pass, false) == true
end

-- What a pass gives for good, once they really own it. Returns whether it was given now.
local function giveKept(player: Player, pass: Pass): boolean
	local give = pass.give
	if give == nil or PlayerDataService.waitForData(player, WAIT_FOR_SAVE_SECONDS) == nil then
		return false
	end
	local new = false
	PlayerDataService.update(player, function(data)
		new = give(data)
	end)
	if new then
		print(string.format("[PassService] %s got what %s gives", player.Name, pass.name))
		if pass.after then
			task.spawn(pass.after, player)
		end
	end
	return new
end

-- Their coloured name: gold with PREMIUM, rainbow with PREMIUM PLUS. Once bought it is theirs for good, not for one season: the save
-- counts the premiums they bought (`purchases`).
function PassService.nameLook(player: Player)
	local data = PlayerDataService.getData(player) :: any
	local bought = data and data.purchases
	local function has(kind: string, count: any): boolean
		return player:GetAttribute(StoreConfig.attribute(kind)) == true or (typeof(count) == "number" and count >= 1)
	end
	player:SetAttribute(StoreConfig.GoldName, if has("PremiumPlus", bought and bought.plus) then "Rainbow"
		elseif has("Premium", bought and bought.premium) then "Gold" else nil)
end

local function tell(player: Player, key: string, owned: boolean, boughtNow: boolean)
	if player.Parent == Players then
		player:SetAttribute(StoreConfig.attribute(key), if owned then true else nil)
		PassService.nameLook(player)
		if boughtNow and passes[key] then
			GearService.announceLegendary(player, passes[key].name, "Bought")
		end
		for _, listener in ipairs(listeners) do
			task.spawn(listener, player, key, boughtNow)
		end
	end
end

local function isTheirs(player: Player, key: string)
	confirmed[player] = confirmed[player] or {}
	confirmed[player][key] = true
	giveKept(player, passes[key])
	tell(player, key, true, true)
end

function PassService.prompt(player: Player, key: string): boolean
	local pass = passes[key]
	if pass == nil or not PassService.onSale(key) then
		return false
	elseif testSale() then
		print(string.format("[PassService] Studio test sale: %s bought %s", player.Name, pass.name))
		task.spawn(isTheirs, player, key)
		return true
	end
	local ok, problem = pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, pass.id)
	if not ok then
		warn("[PassService] the buying window didn't open: " .. tostring(problem))
	end
	return ok
end

-- STUDIO ONLY, in the test sale: as if they never bought it (Admin/AdminBuy, which takes what it gave out of the save).
function PassService.testForget(player: Player, key: string)
	if testSale() and passes[key] then
		if confirmed[player] then
			confirmed[player][key] = nil
		end
		tell(player, key, false, false)
	end
end

local function joined(player: Player)
	for key, pass in pairs(passes) do
		if pass.id ~= 0 then
			task.spawn(function()
				local owned: boolean? = nil
				for try = 1, 3 do
					owned = ask(player, pass, pass.give ~= nil)
					if owned ~= nil or player.Parent ~= Players then
						break
					end
					task.wait(try * 2)
				end
				if owned and not testSale() then
					giveKept(player, pass)
					tell(player, key, true, false)
				end
			end)
		end
	end
end

function PassService.start()
	if started then
		return
	end
	started = true
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: any, passId: number, bought: boolean)
		if not bought or typeof(player) ~= "Instance" or not player:IsA("Player") then
			return
		end
		for key, pass in pairs(passes) do
			if pass.id == passId and passId ~= 0 then
				for try = 1, ASK_AFTER_BUYING do
					if ask(player, pass, pass.give ~= nil) then
						isTheirs(player, key)
						return
					end
					task.wait(try)
				end
				-- (a free trial: it works while the trial runs, and nothing is kept)
				if ask(player, pass, false) then
					tell(player, key, true, true)
				end
				return
			end
		end
	end)
	Players.PlayerAdded:Connect(joined)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(joined, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		confirmed[player] = nil
	end)
end

return PassService
