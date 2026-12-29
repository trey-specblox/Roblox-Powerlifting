--!strict
--[[
	ArrivalView
	Client / World

	A teleport turns your lifter the right way, but Roblox's camera keeps looking the way it looked before: GO to the
	strongman showed the empty beach with him behind you, and TELEPORT to the Shop a side wall (overnight play test
	2026-12-29). So every teleport button asks through here: once you have arrived, the camera is put behind you, looking
	where your lifter looks.

	Display only (the server decides whether you may go: World/TeleportService). It never touches a scripted camera (a
	cutscene, a meet's own shots).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArrivalView = {}

-- How far a move counts as having arrived (studs), and how long to wait for it to show here (seconds).
local ARRIVED, WAIT = 6, 1.5
local UP, DOWN = 1.5, 0.22

-- Asks the server to teleport (`remote` is the teleport RemoteFunction); returns what it answered.
function ArrivalView.ask(remote: RemoteFunction, ...: any): (any, any)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local before = if root and root:IsA("BasePart") then root.Position else nil
	local went, message = remote:InvokeServer(...)
	if went and before and root and root:IsA("BasePart") then
		task.spawn(function()
			local from = os.clock()
			while (root.Position - before).Magnitude < ARRIVED do
				if os.clock() - from > WAIT or root.Parent == nil then
					return
				end
				RunService.Heartbeat:Wait()
			end
			local camera = Workspace.CurrentCamera
			local look = root.CFrame.LookVector
			look = Vector3.new(look.X, 0, look.Z)
			if camera and camera.CameraType == Enum.CameraType.Custom and look.Magnitude > 0.1 then
				local focus = root.Position + Vector3.new(0, UP, 0)
				local away = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, 4, 16)
				camera.CFrame = CFrame.lookAt(focus - (look.Unit - Vector3.new(0, DOWN, 0)).Unit * away, focus)
			end
		end)
	end
	return went, message
end

return ArrivalView
