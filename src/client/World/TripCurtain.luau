--!strict
--[[
	TripCurtain
	Client / World

	A short curtain over every trip: the TELEPORT menu, W Chews' doors, into the meet room and out of it (user 2027-01-01:
	"my friend also said ... the tp to W chew glitches"). Without one a phone showed everything a trip is made of: the place
	still coming in, the body held still in the air, the camera turning round.

	It closes as the server says that the trip begins (SafeArrivalConfig.Trip: where to; server World/SafeArrival.depart), or as
	the body is put down somewhere; and opens once the body is let go (client World/Landing), the camera looks where the lifter
	looks (ArrivalView.behind) and nothing big has come into the world for a moment. Never longer than LONGEST.

	It stays away from a cutscene's camera, the loading screen and the tutorial's dream: they have their own.
	PERFORMANCE: nothing at all between trips; during one, a look a frame.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local SafeArrivalConfig = require(Config:WaitForChild("SafeArrivalConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local ArrivalView = require(script.Parent:WaitForChild("ArrivalView"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local TripCurtain = {}

local CLOSE, OPEN = 0.16, 0.35 -- (seconds)
local SHORTEST, LONGEST = 0.45, 12
-- The place has come in: no part near the body for QUIET seconds, waited for SETTLE seconds at most.
local QUIET, SETTLE, NEAR = 0.25, 2, 220

local player = Players.LocalPlayer
local on = false

local function travelling(): boolean
	return player:GetAttribute(SafeArrivalConfig.Trip) ~= nil or player:GetAttribute(SafeArrivalConfig.Attribute) ~= nil
end

-- Somebody else has the screen or the camera.
local function notMine(): boolean
	local camera = Workspace.CurrentCamera
	return player:GetAttribute("LoadingScreen") == true or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil
		or (camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable and not ArrivalView.turning())
end

local function build(): (ScreenGui, Frame, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TripCurtain"
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 240
	local cloth = Instance.new("Frame")
	cloth.Name = "Cloth"
	cloth.Size = UDim2.fromScale(1, 1)
	cloth.BackgroundColor3 = UIStyle.Colours.ink
	cloth.BackgroundTransparency = 1
	cloth.BorderSizePixel = 0
	cloth.Active = true -- (a tap does not reach the buttons under it)
	cloth.Parent = gui
	local place = UIStyle.label(cloth, "Place", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.7, 0.1), UIStyle.Colours.white,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	place.AnchorPoint = Vector2.new(0.5, 0.5)
	place.TextTransparency = 1
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, cloth, place
end

local function fade(cloth: Frame, place: TextLabel, to: number, seconds: number)
	local how = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(cloth, how, { BackgroundTransparency = to }):Play()
	TweenService:Create(place, how, { TextTransparency = to }):Play()
end

local function trip()
	local began = os.clock()
	local gui, cloth, place = build()
	local name = player:GetAttribute(SafeArrivalConfig.Trip)
	place.Text = if typeof(name) == "string" then name else ""
	if player:GetAttribute(SafeArrivalConfig.Attribute) ~= nil then
		cloth.BackgroundTransparency, place.TextTransparency = 0, 0 -- (already there: nothing of it is seen)
	else
		fade(cloth, place, 0, CLOSE)
	end
	local lastPart = os.clock()
	local arriving = Workspace.DescendantAdded:Connect(function(new: Instance)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if new:IsA("BasePart") and root and root:IsA("BasePart") and (new.Position - root.Position).Magnitude < NEAR then
			lastPart = os.clock()
		end
	end)
	-- On the way, and held until the floor is there. The camera is turned as soon as the body stands there, so the place comes
	-- in for where it looks.
	local turned = false
	while travelling() and os.clock() - began < LONGEST and not notMine() do
		local spot = player:GetAttribute(SafeArrivalConfig.Attribute)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not turned and typeof(spot) == "Vector3" and root and root:IsA("BasePart") and (root.Position - spot).Magnitude < 6 then
			turned = true
			ArrivalView.behind()
		end
		RunService.Heartbeat:Wait()
	end
	local landed = os.clock()
	while not notMine() and os.clock() - landed < SETTLE
		and (os.clock() - began < SHORTEST or os.clock() - math.max(lastPart, landed) < QUIET) do
		RunService.Heartbeat:Wait()
	end
	arriving:Disconnect()
	if not notMine() then
		ArrivalView.behind()
	end
	fade(cloth, place, 1, OPEN)
	cloth.Active = false
	task.delay(OPEN + 0.1, function()
		gui:Destroy()
	end)
end

function TripCurtain.start()
	local function look()
		if on or not travelling() or notMine() then
			return
		end
		on = true
		local ok, problem = pcall(trip)
		if not ok then
			warn("[TripCurtain] " .. tostring(problem))
			local left = player:FindFirstChildOfClass("PlayerGui")
			local gui = left and left:FindFirstChild("TripCurtain")
			if gui then
				gui:Destroy()
			end
		end
		on = false
	end
	player:GetAttributeChangedSignal(SafeArrivalConfig.Trip):Connect(look)
	player:GetAttributeChangedSignal(SafeArrivalConfig.Attribute):Connect(look)
end

return TripCurtain
