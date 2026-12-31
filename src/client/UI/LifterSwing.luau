--!strict
--[[
	LifterSwing
	Client / UI

	The camera swinging slowly round the player's own lifter, who stays in the middle, from the side with the most room. For an
	unlock (UI/LegendaryReveal) and for a big moment (UI/BigMoment).

		LifterSwing.start(crate) -> release     `crate`: the crate that throws them out first (UI/CrateBurst), or nil
		LifterSwing.kick(amount)                a jolt of the camera while it swings (1 = the hardest), gone in a third of a second
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CrateBurst = require(script.Parent:WaitForChild("CrateBurst"))

local LifterSwing = {}

local CAMERA_NAME = "LifterSwingCamera"
local NO_SMOOTH = "CinemaSmoothOff"
-- How far round, how long, and how far off the camera is (times the lifter's height).
local SWING_DEGREES, SWING_SECONDS, AWAY = 45, 9, 1.75

local player = Players.LocalPlayer
local jolt = 0

function LifterSwing.kick(amount: number)
	jolt = math.max(jolt, amount)
end

-- The way round the lifter with the most room: its starting angle (0 = straight in front) and how far off the camera can be.
local function clearSwing(root: BasePart, height: number): (number, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local want = height * AWAY
	local bestAt, bestRoom = -SWING_DEGREES / 2, -1
	for _, middle in ipairs({ 0, 30, -30, 60, -60, 100, -100, 180 }) do
		local room = want
		for step = -2, 2 do
			local way = (root.CFrame * CFrame.Angles(0, math.rad(middle + step * SWING_DEGREES / 4), 0)).LookVector
			local hit = Workspace:Raycast(root.Position, (way + Vector3.new(0, 0.12, 0)) * (want + 1), params)
			if hit then
				room = math.min(room, hit.Distance - 1)
			end
		end
		if room > bestRoom + 0.5 then
			bestAt, bestRoom = middle - SWING_DEGREES / 2, room
		end
		if bestRoom >= want then
			break
		end
	end
	return bestAt, math.max(bestRoom, 4)
end

-- The camera, slowly round the lifter, who stays in the middle; returns what lets go of it. `crate` = the crate that throws
-- them out first: the camera is already on its way round, and goes along with them.
function LifterSwing.start(crate: CrateBurst.Crate?): () -> ()
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		return function() end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local foot = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
	local head = character:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position.Y + head.Size.Y / 2 else root.Position.Y + 3
	local height = top - foot
	local from, away = clearSwing(root, height)
	local thrown = Vector3.zero -- (how far from their place they still are)
	if crate then
		CrateBurst.throwOut(crate, character, function(where: Vector3)
			thrown = where - root.Position
		end)
	end
	local lead = thrown
	local front = root.CFrame
	local wasLens = camera.FieldOfView
	local began = os.clock()
	camera:SetAttribute(NO_SMOOTH, true)
	jolt = 0
	RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		jolt *= math.exp(-dt * 11)
		local u = math.clamp((os.clock() - began) / SWING_SECONDS, 0, 1)
		local round = from + SWING_DEGREES * (1 - (1 - u) ^ 3)
		lead = lead:Lerp(thrown * 0.55, 0.16)
		local middle = Vector3.new(root.Position.X, foot + height * 0.52, root.Position.Z) + lead
		local way = (front * CFrame.Angles(0, math.rad(round), 0)).LookVector
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 44 - 3 * jolt
		camera.CFrame = CFrame.lookAt(middle + way * away + Vector3.new(0, height * 0.1, 0), middle)
			* CFrame.Angles(0.012 * jolt * math.sin(os.clock() * 61), 0.01 * jolt * math.sin(os.clock() * 53), 0.012 * jolt * math.sin(os.clock() * 47))
		camera.Focus = CFrame.new(middle)
	end)
	return function()
		RunService:UnbindFromRenderStep(CAMERA_NAME)
		camera.FieldOfView = wasLens
		camera:SetAttribute(NO_SMOOTH, nil) -- (from here the game's smoother brings it back to the player)
		camera.CameraType = Enum.CameraType.Custom
	end
end

return LifterSwing
