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
-- (the game's own smoother takes any scripted camera for a cutscene and glides back from it: World/CinemaSmoother)
local NO_SMOOTH = "CinemaSmoothOff"
local HOLD = 2 -- (frames)

local busy = false

-- Puts the camera behind the lifter, looking where they look.
local function turn(root: BasePart)
	local camera = Workspace.CurrentCamera
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if camera == nil or camera.CameraType ~= Enum.CameraType.Custom or look.Magnitude < 0.1 then
		return
	end
	local away = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	away = if away > 40 then 12.5 else math.clamp(away, 4, 16) -- (just moved: one of the two is still where they came from)
	local function behind(): CFrame
		local focus = root.Position + Vector3.new(0, UP, 0)
		return CFrame.lookAt(focus - (look.Unit - Vector3.new(0, DOWN, 0)).Unit * away, focus)
	end
	local function frames(count: number)
		for _ = 1, count do
			RunService.RenderStepped:Wait()
		end
	end
	-- On a touch screen Roblox's camera keeps its own side of the body, whatever it is told: it looks anew only when it gets the
	-- camera back from a script. And the smoother has to stay out of it: it took this for a cutscene and glided back, this turned
	-- again, and a phone's picture jumped to and fro for over a second after every trip (a friend's "glitch", 2027-01-01).
	if busy or camera:GetAttribute(NO_SMOOTH) == true then
		return
	end
	busy = true
	camera:SetAttribute(NO_SMOOTH, true)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = behind()
	camera.Focus = CFrame.new(root.Position + Vector3.new(0, UP, 0))
	frames(HOLD)
	-- (a cutscene may have begun meanwhile: it says so by moving the camera)
	if camera.CameraType == Enum.CameraType.Scriptable and (camera.CFrame.Position - behind().Position).Magnitude < 3 then
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame = behind()
		frames(HOLD)
	end
	camera:SetAttribute(NO_SMOOTH, nil)
	busy = false
end

-- Whether the camera is scripted just now only because it is being turned.
function ArrivalView.turning(): boolean
	return busy
end

-- Turns it now (World/TripCurtain, which covers the whole trip).
function ArrivalView.behind()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		turn(root)
	end
end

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
			turn(root)
		end)
	end
	return went, message
end

-- The same for a place the server takes the player to without being asked from here (the mock meet's room): once `there` says
-- the lifter stands in it.
function ArrivalView.whenIn(there: (at: Vector3) -> boolean)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local from = os.clock()
	while not there(root.Position) do
		if os.clock() - from > WAIT or root.Parent == nil then
			return
		end
		RunService.Heartbeat:Wait()
	end
	turn(root)
end

return ArrivalView
