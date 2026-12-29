--!strict
--[[
	MeetSkipBack
	Client / Meet

	SKIP after the lights at a Local meet (user 2026-12-29: "i think local meets do need to be quick"): from a moment
	after the verdict until the lifter is back at the chalk stand, a button cuts straight there, past the celebration and
	the walk back.

	The server says when it may be pressed (LocalMeetConfig.Quick.SkipAttribute on the player, LocalMeetService) and moves
	the lifter; this only shows the button and the dark cut (MeetCut). On a controller it is B, as every other SKIP.
	PERFORMANCE: one small button, made once.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalMeetConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MeetCut = require(script.Parent:WaitForChild("MeetCut"))
local MeetLiftMoment = require(script.Parent:WaitForChild("MeetLiftMoment"))
local UI = script.Parent.Parent:WaitForChild("UI")
local Gamepad = require(UI:WaitForChild("Gamepad"))
local UIStyle = require(UI:WaitForChild("UIStyle"))

local MeetSkipBack = {}

local QUICK = LocalMeetConfig.Quick
-- The body has been moved once its root is this far from where it was (studs).
local MOVED_STUDS = 3
-- The next weight usually opens right away: dark a moment longer for it, so there is one cut and not two.
local NEXT_SECONDS = 0.6
-- After the meet's last attempt your coach's scene comes instead: dark until it has the camera (an empty chalk stand showed
-- for a moment before it, Studio 2026-12-29).
local END_SECONDS = 2
-- Dark until the camera is with them too (studs from them): after a gear set's own miss its scene still had the camera, and
-- the empty platform showed for a moment (Studio 2026-12-29). The choosing shots stand 7 to 14 studs away.
local CAMERA_NEAR = 18

local phase: string? = nil
local pressed = false

-- (what the meet shows now: LocalMeetController's state)
function MeetSkipBack.onState(state: any)
	phase = if typeof(state) == "table" then state.phase else nil
end

local function rootAt(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

function MeetSkipBack.start(remote: RemoteEvent)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeetSkipBack"
	gui.DisplayOrder = 30
	gui.ResetOnSpawn = false
	-- (a gear set's own way back hides every other screen: SKIP went away with them, phone in Studio 2026-12-29)
	gui:SetAttribute("StaysInScenes", true)
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local touch = UIStyle.isTouchOnly()

	local function skip()
		if pressed or player:GetAttribute(QUICK.SkipAttribute) == nil then
			return
		end
		pressed = true
		local last = player:GetAttribute(QUICK.SkipAttribute) == "End"
		gui.Enabled = false
		local from: Vector3? = nil
		local movedAt: number? = nil
		MeetCut.play(function()
			from = rootAt()
			remote:FireServer(QUICK.SkipMessage)
		end, function()
			local at = rootAt()
			if movedAt == nil then
				if at and from and (at - from :: Vector3).Magnitude > MOVED_STUDS then
					movedAt = os.clock()
					MeetLiftMoment.homeNow()
				end
				return false
			end
			if last then
				return (phase == "Done" and not MeetLiftMoment.isRunning()) or os.clock() - (movedAt :: number) > END_SECONDS
			end
			local camera = Workspace.CurrentCamera
			if at and camera and (camera.CFrame.Position - at).Magnitude > CAMERA_NEAR then
				return false
			end
			return phase ~= "Result" or os.clock() - (movedAt :: number) > NEXT_SECONDS
		end)
	end
	local button = UIStyle.button(gui, "Skip", "SKIP", UDim2.new(1, -20, 1, -16),
		if touch then UDim2.fromOffset(92, 40) else UDim2.fromOffset(112, 38), "outline", skip)
	button.AnchorPoint = Vector2.new(1, 1)
	Gamepad.onSkip(button, skip)

	local function show()
		local may = player:GetAttribute(QUICK.SkipAttribute) ~= nil
		if not may then
			pressed = false
		end
		gui.Enabled = may and not pressed
	end
	player:GetAttributeChangedSignal(QUICK.SkipAttribute):Connect(show)
	show()
end

return MeetSkipBack
