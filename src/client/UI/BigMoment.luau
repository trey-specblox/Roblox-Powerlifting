--!strict
--[[
	BigMoment
	Client / UI

	THE BIGGEST THINGS THAT HAPPEN TO A PLAYER (user 2026-12-30: "make it more crazy like give players emotion on unlocking insane
	stuff like mythics, and like buying a gamepass"): a MYTHIC out of a crate, MYTHIC LUCK on the wheel, and anything bought.
	EACH ONE IS ITS OWN SCENE (user the same day, on one flex and one lettering for all: "Now it all just looks the same ... why would a
	player feel accomplished after buying premium just to have a icon be on the left of their screen"):

		a pack, premium, Titan Fuel    their own body does it (StoreConfig.Shows; server Economy/PurchaseShow, so everybody near sees it):
		                               a pack's own celebration with its music, the gold belt, a loaded bar in one hand
		the wheel                      a flex, the camera going round them (the small passes have no scene: UI/PurchaseCard)
		a mythic                       on the unlock's own camera (LegendaryReveal)

	and its name is written in its own hand (UI/MomentTitles) with one line under it: what they have now, only what is true.

		BigMoment.play(moment)     yields until it is over; a second one waits for the first
		BigMoment.isOn()

	A tap or a key ends the words sooner. In a meet's hall, on a seat or posed at a rack there is no scene and no camera, only the words.
	PERFORMANCE: the words are at most about 60 flat frames; the scenes have their own notes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local MuscleMoveAnimations = require(Config:WaitForChild("MuscleMoveAnimations"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local StoreRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("StoreRemotes"))
local LifterSwing = require(script.Parent:WaitForChild("LifterSwing"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local MomentTitles = require(script.Parent:WaitForChild("MomentTitles"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local make = UIFancy.make

local BigMoment = {}

export type Moment = {
	style: string, -- the hand it is written in (UI/MomentTitles)
	word: string, -- "MYTHIC"
	name: string, -- the line under it: "SANTA HAT"
	colour: Color3,
	-- what was bought (StoreConfig.Shows): its scene on their own body
	show: string?,
	-- the flex when there is no scene (EmoteConfig)
	flex: string?,
	-- the caller's camera is already on their lifter (LegendaryReveal)
	ownCamera: boolean?,
}

local FLEX = "MostMuscular"
-- The screen it is drawn for; the whole of it grows and shrinks with the real one.
local SCREEN = Vector2.new(1280, 720)
local HOLD_SECONDS, WORDS_ONLY_SECONDS = 2.3, 2.6
-- (the words are gone this long before a scene's last frame)
local BEFORE_END = 0.55
local SKIP_AFTER = 1.2

local player = Players.LocalPlayer
local on = false

function BigMoment.isOn(): boolean
	return on
end

local function sound(id: string, volume: number, speed: number?, group: string?)
	local made = make("Sound", { SoundId = id, Volume = volume, PlaybackSpeed = speed or 1, Parent = SoundService })
	if group then
		PlayerSettings.put(made, group)
	end
	made:Play()
	task.delay(10, function()
		made:Destroy()
	end)
end

local function setControls(enabled: boolean)
	pcall(function()
		local scripts = player:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module and module:IsA("ModuleScript") then
			local controls = (require(module) :: any):GetControls()
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end)
end

-- Whether their body is free to stand and flex.
local function isFree(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Health > 0 and not humanoid.Sit and root ~= nil and root:IsA("BasePart") and not root.Anchored
		and character:GetAttribute("StationPose") == nil and not MenuKeys.isInMeet()
end

-- The flex, on its way (a muscle body's own version); nil when this body can't.
local function flexOf(character: Model, id: string): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local emote = EmoteConfig.byId[id]
	if animator == nil or emote == nil then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.Name = "Emote"
	animation.AnimationId = MuscleMoveAnimations.swap(character, emote.animationId)
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	local flex = track :: AnimationTrack
	flex.Priority, flex.Looped = Enum.AnimationPriority.Action, false
	return flex
end

local function show(moment: Moment)
	local character = player.Character
	local free = character ~= nil and (moment.ownCamera == true or isFree(character))
	local wanted = if moment.show then StoreConfig.Shows[moment.show] else nil

	-- Its scene on their own body: the server plays it, for everybody near.
	local began, seconds = os.clock(), 0
	if wanted and free then
		MenuKeys.setScene("BigMoment", true)
		setControls(false)
		local ok, answer = pcall(function()
			return StoreRemotes.waitForClient(ReplicatedStorage).show:InvokeServer(moment.show)
		end)
		seconds = if ok and typeof(answer) == "number" then answer else 0
		began = os.clock()
	end
	local acted = seconds > 0

	MenuKeys.setScene("BigMoment", true)
	-- (made after the scene's film look came on, which puts away every screen there was)
	if acted and wanted then
		task.wait(math.max(wanted.titleAt - 0.1, 0))
	end
	local gui = make("ScreenGui", { Name = "BigMoment", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 210, ScreenInsets = Enum.ScreenInsets.None,
		ClipToDeviceSafeArea = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.Parent = player:WaitForChild("PlayerGui")
	-- (its own size: on a phone the camera's leaves out the strips beside the camera hole and the round corners)
	local view = gui.AbsoluteSize
	if view.X < 1 or view.Y < 1 then
		view = SCREEN
	end
	local scale = math.max(math.min(view.X / SCREEN.X, view.Y / SCREEN.Y), 0.3)
	local wide, high = view.X / scale, view.Y / scale
	-- (a phone: the words keep clear of its camera and round corners)
	local side = if UIStyle.isTouchOnly() then 62 / scale else 0
	local stage: Frame = make("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromOffset(wide, high), Parent = gui })
	make("UIScale", { Scale = scale, Parent = stage })

	local id = moment.flex or FLEX
	local flex = if free and not acted and character then flexOf(character, id) else nil
	local away: (() -> ())? = nil
	local held = free and not acted and not moment.ownCamera

	-- (a phone's stick and jump button: they do nothing now, so they are put away)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local thumbs = playerGui and playerGui:FindFirstChild("TouchGui") :: ScreenGui?
	local thumbsShown = thumbs ~= nil and thumbs.Enabled
	if thumbs then
		thumbs.Enabled = false
	end

	-- A tap or a key ends it, once it has said what it is.
	local since, skipped = os.clock(), false
	local press = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if os.clock() - since > SKIP_AFTER and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
			or kind == Enum.UserInputType.Gamepad1 or (kind == Enum.UserInputType.Keyboard and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return))) then
			skipped = true
		end
	end)

	local ok, problem = pcall(function()
		if held then
			setControls(false)
			away = LifterSwing.start(nil)
		elseif not free then
			make("Frame", { Name = "Shade", BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = stage })
		end
		if flex then
			flex:Play(0.15)
			local emote = EmoteConfig.byId[id]
			if emote and emote.soundtrack then
				sound(emote.soundtrack, 0.6, 1, "Celebrations")
			end
		end
		local leave = MomentTitles.show(moment.style, {
			stage = stage, wide = wide, high = high, side = side, word = moment.word, name = moment.name, colour = moment.colour, character = character,
			tick = function(index: number)
				if not acted then
					LifterSwing.kick(0.4)
				end
				sound(GearStatsConfig.Sounds.Tick, if acted then 0.35 else 0.7, 0.7 + index * 0.05)
			end,
			-- (a scene has its own hits, its own music and its own crowd)
			slam = function()
				if not acted then
					LifterSwing.kick(1)
					sound(GearStatsConfig.Sounds.Drop, 0.9)
					sound(GearStatsConfig.Sounds.Big, 0.9)
					sound(MeetSoundConfig.Cues.CrowdCheer.id, 1, 1, "Crowd")
				end
			end,
		})
		local ends = if wanted and wanted.titleTo then wanted.titleTo else seconds - BEFORE_END
		local till = if acted then began + ends else os.clock() + (if free then HOLD_SECONDS else WORDS_ONLY_SECONDS)
		while os.clock() < till and not skipped do
			task.wait()
		end
		leave()
		if acted then
			task.wait(math.max(began + seconds - os.clock(), 0))
		end
	end)
	press:Disconnect()
	if thumbs and thumbsShown then
		thumbs.Enabled = true
	end
	if flex then
		flex:Stop(0.25)
		task.delay(0.5, function()
			flex:Destroy()
		end)
	end
	if away then
		away()
	end
	if held or acted or (wanted and free) then
		setControls(true)
	end
	MenuKeys.setScene("BigMoment", false)
	gui:Destroy()
	if not ok then
		warn("[BigMoment] " .. tostring(problem))
	end
end

-- Bought on Roblox's own page before they joined: not under the loading screen, nor in a new player's dream (that body is their
-- future self's), nor while they wake up from it.
local SETTLE = 1.5
local function waitForGame()
	local since = os.clock()
	while os.clock() - since < SETTLE do
		if player:GetAttribute("LoadingScreen") == true or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or MenuKeys.inScene("Dream") then
			since = os.clock()
		end
		task.wait(0.1)
	end
end
local joined, started = false, os.clock()

function BigMoment.play(moment: Moment)
	while on do
		task.wait(0.2)
	end
	on = true
	if moment.show and not joined then
		if os.clock() - started < 45 or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil then
			waitForGame()
		end
		joined = true
	end
	local ok, problem = pcall(show, moment)
	on = false
	if not ok then
		warn("[BigMoment] " .. tostring(problem))
	end
end

return BigMoment
