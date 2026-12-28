--!strict
--[[
	DreamBody
	Server / Economy

	Who a brand-new player is while they dream of their future self at Nationals (TutorialConfig.Dream, GAME_DESIGN §52,
	user 2026-12-26: "Future self, that exact idea"): the biggest body there is, in meet gear. Only the look, and only until
	they wake up (World/TutorialDream calls wake): nothing here is saved, owned or counted.

	LifterBodyService asks for the body, GearService for the clothes, so the very first body a new player gets is this one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("TutorialConfig"))
local PlayerDataService = require(script.Parent.Parent:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))

local DreamBody = {}

local awake: { [Player]: boolean } = {}
-- (the last lift: the same body in the Golden King's gear)
local powered: { [Player]: boolean } = {}
local POWER: TutorialConfig.DreamLook = table.clone(TutorialConfig.Dream.Look)
POWER.worn = TutorialConfig.Dream.PowerWorn
Players.PlayerRemoving:Connect(function(player)
	awake[player], powered[player] = nil, nil
end)

-- The future self's look while `player` dreams, else nil.
function DreamBody.of(player: Player): TutorialConfig.DreamLook?
	if awake[player] or PlayerDataService.getTutorialStep(player) ~= 1 then
		return nil
	end
	return if powered[player] then POWER else TutorialConfig.Dream.Look
end

-- In the Golden King's gear until they wake up (GearService.redress puts it on).
function DreamBody.power(player: Player)
	powered[player] = true
end

-- Their own body again from now on (`dreaming` true: the dream's, for a replay).
function DreamBody.wake(player: Player, dreaming: boolean?)
	awake[player] = if dreaming then nil else true
	powered[player] = nil
end

return DreamBody
