--!strict
--[[
	PurchaseShow
	Server / Economy

	The scene a player's own body plays when something they bought is theirs (StoreConfig.Shows; user 2026-12-30: "why would a player
	feel accomplished after buying premium just to have a icon be on the left of their screen"). Everybody near sees it.

		PurchaseShow.grant(player, key)     bought just now: they may play it, once
		PurchaseShow.start()

	The player's own game asks for it (ShowPurchase) once their screen is free: Roblox's window closed, no lift and no talk.

	SECURITY BOUNDARY: only for what the server itself saw paid, once each. It gives nothing: a scene is all it is.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CelebrationConfig = require(Shared:WaitForChild("Config"):WaitForChild("CelebrationConfig"))
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))
local TitanBody = require(script.Parent:WaitForChild("TitanBody"))
local CelebrationService = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("CelebrationService"))

local PurchaseShow = {}

local TITAN = "TitanFuel"
local TITAN_WAIT = 9 -- seconds its giant may still take when it is bought: the buying window was open meanwhile
local KIND = "ShowKind" -- (read by client Meet/ShowMoves and Meet/CelebrationCinema)
local granted: { [Player]: { [string]: boolean } } = {}

function PurchaseShow.grant(player: Player, key: string)
	if StoreConfig.Shows[key] and player.Parent == Players then
		local mine = granted[player] or {}
		mine[key] = true
		granted[player] = mine
	end
end

local waiting: { [Player]: boolean } = {}

-- Seconds it takes, or 0: not theirs to play, or their body can't now.
local function play(player: Player, key: any): number
	local show = if typeof(key) == "string" then StoreConfig.Shows[key] else nil
	local mine = granted[player]
	if show == nil or waiting[player] or not ((mine and mine[key]) or RunService:IsStudio() or StoreConfig.testing(player)) then
		return 0
	end
	if key == TITAN then
		waiting[player] = true
		TitanBody.wait(player, TITAN_WAIT)
		waiting[player] = nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") or humanoid.Health <= 0 or humanoid.Sit or root.Anchored
		or character:GetAttribute("StationPose") ~= nil or character:GetAttribute("ActedMove") ~= nil or CelebrationService.isPlaying(character) then
		return 0
	end
	local celebration = CelebrationConfig.get(show.move)
	if celebration == nil then
		return 0
	end
	if mine then
		mine[key] = nil
	end
	character:SetAttribute(KIND, key)
	local began = os.clock()
	local seconds = CelebrationService.play(character, celebration.id, player, true)
	task.delay(celebration.seconds + 1, function()
		if key == TITAN then
			TitanBody.clear(player, began)
		end
		if character:GetAttribute(KIND) == key then
			character:SetAttribute(KIND, nil)
		end
	end)
	return seconds
end

function PurchaseShow.start()
	StoreRemotes.createOnServer(ReplicatedStorage).show.OnServerInvoke = play
	Players.PlayerRemoving:Connect(function(player)
		granted[player], waiting[player] = nil, nil
	end)
end

return PurchaseShow
