--!strict
--[[
	PolicyCheck
	Server / Economy

	ROBLOX'S RULES FOR PAID RANDOM ITEMS: in some countries, and for some players, nothing random may be sold for Robux, or for
	coins that came with Robux. Roblox knows which players (PolicyService). The battle pass's premium holds crates and coins, so
	it is never offered to them.

		PolicyCheck.known(player)          true (may), false (may not) or nil (not asked yet, or Roblox didn't answer)
		PolicyCheck.mayBuyRandom(player)   the same, asking first when it isn't known. Yields. FALSE WHEN NOBODY ANSWERS:
		                                   better not to sell than to sell to someone who may not buy

	Studio only: the workspace attribute StudioRestricted = true answers "may not", to see that screen.
]]

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PolicyCheck = {}

local TRIES = 3

local allowed: { [Player]: boolean } = {}
local asking: { [Player]: boolean } = {}

function PolicyCheck.known(player: Player): boolean?
	if RunService:IsStudio() and Workspace:GetAttribute("StudioRestricted") == true then
		return false
	end
	return allowed[player]
end

function PolicyCheck.mayBuyRandom(player: Player): boolean
	-- (someone else is asking for the same player: wait for their answer)
	while asking[player] do
		task.wait(0.1)
	end
	if PolicyCheck.known(player) == nil then
		asking[player] = true
		for try = 1, TRIES do
			local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
			if player.Parent ~= Players then
				break
			elseif ok and typeof(policy) == "table" and typeof(policy.ArePaidRandomItemsRestricted) == "boolean" then
				allowed[player] = not policy.ArePaidRandomItemsRestricted
				break
			end
			if try == TRIES then
				warn(string.format("[PolicyCheck] Roblox didn't say what %s may buy", player.Name))
			else
				task.wait(try)
			end
		end
		asking[player] = nil
	end
	return PolicyCheck.known(player) == true
end

Players.PlayerRemoving:Connect(function(player)
	allowed[player] = nil
end)

return PolicyCheck
