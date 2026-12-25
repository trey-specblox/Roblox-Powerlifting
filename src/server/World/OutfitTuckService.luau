--!strict
--[[
	OutfitTuckService
	Server / World

	Says when a worn outfit (a long coat, an oar on the back, a lantern: ShopConfig OUTFITS) must be out of sight: while
	its wearer trains at a rack, attempts a lift, sits or rides a machine. It would hang through the bar, the bench or
	the seat. Only a mark on the character (TUCKED); every player's own game fades the pieces out and in (client
	World/OutfitTuck).

	PERFORMANCE: a few attribute reads per player, four times a second.
]]

local Players = game:GetService("Players")

local ServerFolder = script.Parent.Parent
local LiftAttemptService = require(ServerFolder:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))

local OutfitTuckService = {}

local TUCKED = "OutfitTucked"
local EVERY = 0.25

local started = false

local function busy(player: Player, character: Model): boolean
	-- (at a meet it is worn out of sight the whole time: only the set's own celebration shows it, LifterBodyService)
	if character:GetAttribute("OutfitAway") == true then
		return true
	end
	if LiftAttemptService.isAttemptActive(player) or character:GetAttribute("StationPose") ~= nil then
		return true
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Sit or (root ~= nil and root:IsA("BasePart") and root.Anchored)
end

function OutfitTuckService.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				if character then
					local want = if busy(player, character) then true else nil
					if character:GetAttribute(TUCKED) ~= want then
						character:SetAttribute(TUCKED, want)
					end
				end
			end
		end
	end)
end

return OutfitTuckService
