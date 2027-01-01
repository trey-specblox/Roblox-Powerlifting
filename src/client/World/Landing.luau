--!strict
--[[
	Landing
	Client / World

	The other half of server World/SafeArrival.put: after this player was moved somewhere (out of a meet, into a hall), the
	server holds their body still until this says that the floor is really here. So nobody falls before a slow connection
	has brought the place.

	It decides nothing but when the player's own body is let go, and the server lets go by itself after a few seconds.
	PERFORMANCE: a look down per frame, only while a landing waits.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SafeArrivalConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SafeArrivalConfig"))

local Landing = {}

local NEAR, DOWN = 6, 12 -- (studs: the body is at the spot; how far under it the floor is looked for)
local LOOKS = 3 -- in a row

function Landing.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild(SafeArrivalConfig.Remote) :: RemoteEvent
	local turn = 0
	local function check()
		turn += 1
		local mine = turn
		local seen = 0
		while turn == mine do
			local spot = player:GetAttribute(SafeArrivalConfig.Attribute)
			if typeof(spot) ~= "Vector3" then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local here = false
			if character and root and root:IsA("BasePart") and not player.GameplayPaused and (root.Position - spot).Magnitude < NEAR then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { character }
				params.RespectCanCollide = true
				here = Workspace:Raycast(root.Position, Vector3.yAxis * -DOWN, params) ~= nil
			end
			seen = if here then seen + 1 else 0
			if seen >= LOOKS then
				remote:FireServer()
				return
			end
			RunService.Heartbeat:Wait()
		end
	end
	player:GetAttributeChangedSignal(SafeArrivalConfig.Attribute):Connect(check)
	check()
end

return Landing
