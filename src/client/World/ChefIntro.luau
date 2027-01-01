--!strict
--[[
	ChefIntro
	Client / World

	THE GYM OWNER INTRODUCES THE CHEF (user 2026-12-26: "i wanted you to do introduce him to the chef ... you didnt explain the
	steaks, or how cooking works either"): a new player who comes up to the counter of W Chews on their first day finds the Gym
	Owner waiting there. A short scene on their own screen: he and the chef in one picture, the pans, the chef, and him again,
	each held while he explains it (TutorialConfig.Lessons.Chef, the pages of UI/CoachLesson: the player turns them).

	It only shows: the server gives the steaks once the client says the lesson was read, and checks the distance itself.
	PERFORMANCE: one extra figure (World/TutorialGuide's), one camera; both gone after it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local ClientFolder = script.Parent.Parent
local CoachLesson = require(ClientFolder:WaitForChild("UI"):WaitForChild("CoachLesson"))
local MenuKeys = require(ClientFolder:WaitForChild("UI"):WaitForChild("MenuKeys"))
local PromptController = require(ClientFolder:WaitForChild("UI"):WaitForChild("PromptController"))
local SceneCamera = require(script.Parent:WaitForChild("SceneCamera"))
local TutorialGuide = require(script.Parent:WaitForChild("TutorialGuide"))

local ChefIntro = {}

local SCENE = "ChefIntro"
local GLIDE_SECONDS = 1.6
local TALK_SECONDS = 4
-- From the chef, in the hall's own space (he faces -Z, over his counter): where they stand, and each picture (from, at, lens).
local OWNER, PLAYER = Vector3.new(-4.6, 0, -9.6), Vector3.new(3.4, 0, -11.4)
local SHOTS: { [string]: { any } } = {
	Both = { Vector3.new(-0.8, 6.8, -21.5), Vector3.new(-0.6, 4.4, -4), 48 },
	Pans = { Vector3.new(8, 7.6, 1.5), Vector3.new(24, 3, 32), 60 }, -- (under the lamps over the counter)
	Chef = { Vector3.new(3.2, 5.6, -9.5), Vector3.new(-0.4, 4.7, 0), 46 },
	Owner = { Vector3.new(0.2, 6.2, -18.6), Vector3.new(-4.4, 5, -9.4), 46 },
}

local playing = false

function ChefIntro.isPlaying(): boolean
	return playing
end

local function spot(offset: Vector3): Vector3
	return ((KitchenConfig.HallOrigin * KitchenConfig.ChefSpot) * CFrame.new(offset)).Position
end

-- The Gym Owner at the counter, looking at the doors (called as they come in: his clothes take a moment to be drawn).
function ChefIntro.ready()
	local at = spot(OWNER)
	TutorialGuide.showCoachAt(CFrame.lookAt(at, spot(Vector3.new(0, 0, -40)) * Vector3.new(1, 0, 1) + Vector3.new(0, at.Y, 0)))
end

-- Plays it; `done` once the last page is read.
-- Returns whether it began; `cut`: it broke off before its last page.
function ChefIntro.play(pages: { TutorialConfig.Page }, done: () -> (), cut: () -> ()): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if playing or character == nil or root == nil or not root:IsA("BasePart") or humanoid == nil then
		return false
	end
	playing = true
	MenuKeys.setScene(SCENE, true)
	PromptController.hide(SCENE, true)
	local walk, jump, height = humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight
	humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
	-- in front of the counter, facing it, the Gym Owner beside them
	local stand, face = spot(PLAYER), spot(Vector3.new(0.5, 0, 0))
	character:PivotTo(CFrame.lookAt(Vector3.new(stand.X, root.Position.Y, stand.Z), Vector3.new(face.X, root.Position.Y, face.Z)))
	local owner = spot(OWNER)
	-- (half towards them, half towards the camera)
	local looks = spot(Vector3.new(2, 0, -17))
	TutorialGuide.showCoachAt(CFrame.lookAt(owner, Vector3.new(looks.X, owner.Y, looks.Z)))

	-- one smooth move from each picture to the next
	local from: { any }? = nil
	local to: { any } = SHOTS.Both
	local since = os.clock()
	local function now(): (Vector3, Vector3, number)
		if from == nil then
			return to[1], to[2], to[3]
		end
		local u = math.clamp((os.clock() - since) / GLIDE_SECONDS, 0, 1)
		u = u * u * u * (u * (u * 6 - 15) + 10)
		return from[1]:Lerp(to[1], u), from[2]:Lerp(to[2], u), from[3] + (to[3] - from[3]) * u
	end
	local giveBack = SceneCamera.take(function(): (Vector3, Vector3, number?)
		local eye, look, lens = now()
		-- (always drifting in a little: a held picture that stands still looks stuck)
		eye = eye:Lerp(look, math.min((os.clock() - since) * 0.006, 0.05))
		return spot(eye), spot(look), lens
	end)

	local ended = false
	local gone: RBXScriptConnection
	local function finish(read: boolean)
		if ended then
			return
		end
		ended = true
		gone:Disconnect()
		giveBack(1.1)
		if humanoid.Parent then
			humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = walk, jump, height
		end
		MenuKeys.setScene(SCENE, false)
		PromptController.hide(SCENE, false)
		playing = false
		if read then
			TutorialGuide.cheer()
			done()
		else
			cut()
		end
	end
	gone = humanoid.Died:Connect(function()
		CoachLesson.close()
	end)
	CoachLesson.play(pages, function()
		finish(true)
	end, true, function(page)
		local shot = page.shot and SHOTS[page.shot]
		if shot and shot ~= to then
			local eye, look, lens = now()
			from, to, since = { eye, look, lens }, shot, os.clock()
		end
		TutorialGuide.talk(TALK_SECONDS)
	end, function()
		finish(false)
	end)
	return true
end

return ChefIntro
