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
local TURNED = 0.97 -- (cosine: within about 14 degrees of where the lifter looks)
-- How long it is looked after at most (seconds), and for how many frames it must have held.
local SETTLE, HELD = 1.2, 24

-- Puts the camera behind the lifter, looking where they look.
local function turn(root: BasePart)
	local camera = Workspace.CurrentCamera
	local look = root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if camera == nil or camera.CameraType ~= Enum.CameraType.Custom or look.Magnitude < 0.1 then
		return
	end
	local away = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, 4, 16)
	local function behind(): CFrame
		local focus = root.Position + Vector3.new(0, UP, 0)
		return CFrame.lookAt(focus - (look.Unit - Vector3.new(0, DOWN, 0)).Unit * away, focus)
	end
	local function turned(): boolean
		local now = camera.CFrame.LookVector
		return Vector3.new(now.X, 0, now.Z).Unit:Dot(look.Unit) >= TURNED
	end
	local function frames(count: number)
		for _ = 1, count do
			RunService.RenderStepped:Wait()
		end
	end
	camera.CFrame = behind()
	frames(2)
	-- (on a touch screen Roblox's camera keeps its own side of the body and throws that away: a new player arrived in
	-- the meet room looking past the join zones, play test 2027-01-01. Giving it its lifter anew makes it look again; now and
	-- then it turns back even so, just after the landing lets the body go, so it is looked at until it has held.)
	local from, held = os.clock(), 0
	while os.clock() - from < SETTLE and held < HELD and root.Parent do
		local subject = camera.CameraSubject
		if subject == nil or camera.CameraType ~= Enum.CameraType.Custom then
			return -- (a cutscene or a meet's own shot has it)
		elseif turned() then
			held += 1
			frames(1)
		else
			held = 0
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CameraSubject = nil
			camera.CFrame = behind()
			frames(2)
			-- (Roblox may have put the subject back by itself: the camera is given back whatever it says, or it would stay
			-- behind in the place the lifter left)
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				return
			end
			camera.CameraSubject = subject
			camera.CameraType = Enum.CameraType.Custom
			camera.CFrame = behind()
			frames(2)
		end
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
