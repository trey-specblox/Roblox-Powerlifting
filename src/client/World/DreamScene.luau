--!strict
--[[
	DreamScene
	Client / World

	What a brand-new player sees of the dream their game opens on (TutorialConfig.Dream, GAME_DESIGN §52; the server's
	World/TutorialDream runs it and says which `phase` it is in):

	  Intro    one long shot: over the Nationals crowd, down to the platform, and their huge future self walks out through the
	           curtain to the bar, the Gym Owner yelling behind them;
	  Ready    the hero shot from the front, the Owner over their shoulder telling them how THIS lift is played, its moving
	           picture (UI/TutorialDemo) and one big LIFT button;
	  Lifting  the real minigame, the meet's own shot of that lift, slowly closer;
	  Result   the lights, the crowd;
		  Celebrate  in front of the bar, stage fire on both sides, his yell;
		  Power    before the last lift: the hall goes dark, gold comes off them, a white flash, and they stand there as the
		           Golden King, at the bar;
	  Won      NATIONAL CHAMPION, confetti, the giant behind them (Meet/WukongMoves);
	  Wake     white; an alarm; eyes blinking open on the poster over the bed; upright with a gasp, a look at those small
	           hands, at the clock, the blanket flies, out of the door;
	  Gym      in front of the gym, the Owner waving them in. From there they play.

	The meets' music runs under it until they change, then the Golden King's (Meet/SetTheme) until the flash: never silence. SKIP asks first (UI/SkipWarning), then goes to waking up; in the bedroom it goes straight to the gym. Everything here is on
	this screen only; the lifts themselves are the server's.

	PERFORMANCE: the bedroom is 13 meshes, there only while it is on; confetti is 70 small parts for six seconds.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local EntranceConfig = require(Config:WaitForChild("EntranceConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local MuscleMoveAnimations = require(Config:WaitForChild("MuscleMoveAnimations"))
local MusicConfig = require(Config:WaitForChild("MusicConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local ClientFolder = script.Parent.Parent
local UIFolder = ClientFolder:WaitForChild("UI")
local MenuKeys = require(UIFolder:WaitForChild("MenuKeys"))
local TutorialDemo = require(UIFolder:WaitForChild("TutorialDemo"))
local SkipWarning = require(UIFolder:WaitForChild("SkipWarning"))
local TouchControls = require(UIFolder:WaitForChild("TouchControls"))
local UIFancy = require(UIFolder:WaitForChild("UIFancy"))
local Gamepad = require(UIFolder:WaitForChild("Gamepad"))
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local ActedMoves = require(ClientFolder:WaitForChild("Meet"):WaitForChild("ActedMoves"))
local SetTheme = require(ClientFolder:WaitForChild("Meet"):WaitForChild("SetTheme"))
local SceneCamera = require(script.Parent:WaitForChild("SceneCamera"))
local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local MuscleWearGate = require(script.Parent:WaitForChild("MuscleWearGate"))
local MuscleWearGate = require(script.Parent:WaitForChild("MuscleWearGate"))
local SceneFigure = require(script.Parent:WaitForChild("SceneFigure"))
local StageClear = require(script.Parent:WaitForChild("StageClear"))
local TutorialGuide = require(script.Parent:WaitForChild("TutorialGuide"))

local DreamScene = {}

local D = TutorialConfig.Dream
local make = UIFancy.make
local C = UIStyle.Colours
local WHITE = UIFancy.White
local SCENE = "Dream"
local PANEL = Vector2.new(600, 236)

-- The opening sweep's length, when the walk out starts in it, and the lens it ends on.
local SWEEP_SECONDS, WALK_STARTS = 8.5, 3.6
-- The hero shots before each lift, from the lifter's spot (-Z in front of them, +X on the picture's left): them right of the
-- middle, the Gym Owner behind their shoulder, the panel on the left. The bench's bar is at their chin: from over it.
local HERO: { [string]: { eye: Vector3, look: Vector3, lens: number, drift: Vector3?, cut: boolean? } } = {
	Squat = { eye = Vector3.new(-0.4, 1.8, -12), look = Vector3.new(2.3, 3.3, 0), lens = 48 },
	-- (from between the bench's spotter and the lifter: from behind the spotter his back was all there was to see, for as long as
	-- they read, Studio 2026-12-28. A cut: the glide there went through him.)
	Bench = { eye = Vector3.new(0.6, 3.6, -5.7), look = Vector3.new(1.9, 4.45, 0), lens = 74, drift = Vector3.new(0.3, 0, 0.3), cut = true },
	Deadlift = { eye = Vector3.new(-0.4, 2.6, -13), look = Vector3.new(2.5, 3.2, 0), lens = 48 },
}
-- Photographers' flashes in the crowd, so many a second in each phase, and how many there are to go round.
-- So many pieces so near the bar: the hall is on this screen (the platform alone is more than this).
local HALL_STUDS, HALL_PARTS = 25, 8
local FLASHES: { [string]: number } = { Intro = 9, Ready = 3, Result = 12, Celebrate = 20, Won = 22 }
local FLASH_POOL = 10
-- A celebration: low in front, looking up at them, then slowly round and closer. (The bar is out of the picture meanwhile.)
local CHEER: { [string]: { eye: Vector3, look: Vector3, lens: number, drift: Vector3 } } = {
	Squat = { eye = Vector3.new(-3.4, 1.5, -11.5), look = Vector3.new(0, 4.3, 0), lens = 52, drift = Vector3.new(5.4, 0.6, 2.2) },
	Bench = { eye = Vector3.new(3.6, 1.5, -12), look = Vector3.new(0, 4.5, 0), lens = 52, drift = Vector3.new(-5.8, 0.8, 2.6) },
}
local POWER = { eye = Vector3.new(-1.6, 1.7, -11), look = Vector3.new(0, 4.3, 0), lens = 50, drift = Vector3.new(1.2, 0.5, 3.4) }
local GOLD = Color3.fromRGB(255, 196, 60)
local WIN = { eye = Vector3.new(2.6, 4.6, -12.5), look = Vector3.new(-0.4, 4.4, 0), lens = 44 }
local EYES_SECONDS = 2.1 -- in bed, looking up (5.2 and more until 2026-12-28: "too long and akward shorten that")
local EYES_MOST = 10 -- (a dream skipped at once: so long the eyes stay shut while who they really are is still being made)
local VISIT_SECONDS = 0.45
local FIGURE_DRAW_SECONDS = 1.0 -- (a figure's clothes are drawn a little after it comes: it waits behind the shut eyes)
local BED_SECONDS = 5.6
local GYM_SECONDS = 3.6

local CANT_TELL = 20 -- seconds
local STAFF_MOST = 30 -- seconds the loading screen waits for everybody on the platform at most (then World/UnderBody stands in for them)
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function between(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end

type View = () -> (Vector3, Vector3, number)
type Hands = { giveBack: (number, number?) -> (), to: (View, number) -> () }

-- One camera for the whole of it: `to` goes over to another shot in so many seconds (0: a cut).
local function camera(first: View): Hands
	local shot, from, since, over = first, nil :: { any }?, 0, 0
	local eye, look, lens = first()
	local giveBack = SceneCamera.take(function()
		eye, look, lens = shot()
		if from then
			local u = smooth((os.clock() - since) / over)
			if u >= 1 then
				from = nil
			else
				eye, look, lens = (from[1] :: Vector3):Lerp(eye, u), (from[2] :: Vector3):Lerp(look, u), from[3] + (lens - from[3]) * u
			end
		end
		return eye, look, lens
	end)
	return {
		giveBack = giveBack,
		to = function(view: View, seconds: number)
			from = if seconds > 0 then { eye, look, lens } else nil
			shot, since, over = view, os.clock(), seconds
		end,
	}
end

-- A smooth way through `points` (Catmull-Rom), u 0..1.
local function through(points: { Vector3 }, u: number): Vector3
	local n = #points - 1
	local at = math.clamp(u, 0, 1) * n
	local i = math.min(math.floor(at), n - 1)
	local t = at - i
	local p0, p1, p2, p3 = points[math.max(i, 1)], points[i + 1], points[i + 2], points[math.min(i + 3, #points)]
	return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
end

-- ----------------------------------------------------------------------------------------------------------- the screen

type Screen = {
	gui: ScreenGui,
	flash: Frame,
	subtitle: (string?) -> (),
	title: (string, string, number, number?, number?) -> (),
	panel: (lift: string?, kg: number?, missed: number?) -> (),
	lids: (number) -> (),
	bars: (boolean) -> (),
	skip: (boolean) -> (),
}

local SPILL = 200
local function build(onLift: () -> (), onSkip: () -> ()): Screen
	local touch = UIStyle.isTouchOnly()
	local gui = make("ScreenGui", { Name = "Dream", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30,
		ClipToDeviceSafeArea = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui:SetAttribute("StaysInScenes", true) -- (SKIP and his words, while the Golden King's scenes clear the screen)
	local bars: { Frame } = {}
	for i, y in ipairs({ 0, 1 }) do
		bars[i] = make("Frame", { Name = if i == 1 then "TopBar" else "BottomBar", AnchorPoint = Vector2.new(0, 1 - y), Position = UDim2.fromScale(0, y),
			Size = UDim2.new(1, 0, 0.09, 0), BackgroundTransparency = 1, BackgroundColor3 = Color3.new(), BorderSizePixel = 0, Parent = gui })
		-- (past the edges: a phone keeps this screen clear of its notch)
		make("Frame", { Name = "Black", Position = UDim2.fromOffset(-SPILL, 0), Size = UDim2.new(1, SPILL * 2, 1, 0), BackgroundColor3 = Color3.new(), BorderSizePixel = 0,
			Parent = bars[i] })
	end
	local said = UIFancy.words(gui, "Subtitle", UDim2.new(0.5, 0, 0.955, 0), UDim2.new(0.74, 0, 0.075, 0), 26, 2)
	said.AnchorPoint = Vector2.new(0.5, 0.5)
	said.TextScaled, said.ZIndex = true, 5
	make("UITextSizeConstraint", { MaxTextSize = 27, MinTextSize = 12, Parent = said })

	local big = make("Frame", { Name = "Title", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromScale(0.86, 0.26), Visible = false, ZIndex = 6, Parent = gui })
	local bigScale = make("UIScale", { Parent = big })
	local small = UIFancy.words(big, "Small", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.26), 30, 2.5)
	local main = UIFancy.words(big, "Main", UDim2.fromScale(0, 0.26), UDim2.fromScale(1, 0.74), 90, 5, C.yellow)
	for _, line in ipairs({ small, main }) do
		line.TextScaled = true
	end

	-- (the bedroom's two pictures, as good as unseen: a picture is only fetched once it is drawn, and the wall's was blank at first)
	for i, image in ipairs({ TutorialConfig.Dream.CeilingPicture, TutorialConfig.Dream.WallPicture }) do
		make("ImageLabel", { Name = "Early" .. i, BackgroundTransparency = 1, ImageTransparency = 0.98, Image = image, Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(4, 4), ZIndex = 1, Parent = gui })
	end

	-- how this lift is played
	local panel = make("Frame", { Name = "LiftPanel", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 48, 0.9, -12),
		Size = UDim2.fromOffset(PANEL.X, PANEL.Y), BackgroundColor3 = C.navy, BackgroundTransparency = 0.08, BorderSizePixel = 0, Visible = false, ZIndex = 8, Parent = gui })
	UIFancy.corner(panel, UDim.new(0, 20))
	local edge = UIFancy.outline(panel, 4)
	local panelScale = make("UIScale", { Parent = panel })
	local picture = make("Frame", { Name = "Picture", Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(TutorialDemo.Width + 8, TutorialDemo.Height + 8),
		BackgroundColor3 = Color3.fromRGB(34, 48, 98), BorderSizePixel = 0, ClipsDescendants = true, Parent = panel })
	UIFancy.corner(picture, UDim.new(0, 14))
	local textX = 14 + TutorialDemo.Width + 8 + 18
	local textW = PANEL.X - textX - 14
	local liftName = UIFancy.words(panel, "Lift", UDim2.fromOffset(textX, 10), UDim2.fromOffset(textW, 40), 36, 3)
	local how = UIFancy.words(panel, "How", UDim2.fromOffset(textX, 54), UDim2.fromOffset(textW, 118), 21, 0)
	liftName.TextXAlignment, how.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
	how.TextYAlignment, how.LineHeight = Enum.TextYAlignment.Top, 1.1
	local button, _, buttonWords = UIFancy.button(panel, "LiftButton", "LIFT!", UDim2.fromOffset(14, 178), UDim2.fromOffset(PANEL.X - 28, 46),
		Color3.fromRGB(255, 226, 96), Color3.fromRGB(240, 160, 24), 30, function()
			panel.Visible = false
			onLift()
		end)
	local pulse = make("UIStroke", { Name = "Pulse", Color = WHITE, Thickness = 0, Transparency = 0.2, Parent = button:FindFirstChild("Fill") })

	local skipHolder = make("Frame", { Name = "SkipHolder", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 10),
		Size = UDim2.fromOffset(92, 40), Visible = false, ZIndex = 9, Parent = gui })
	local skip = UIFancy.button(skipHolder, "Skip", TutorialConfig.Words.Skip, UDim2.fromOffset(0, 0), UDim2.fromOffset(92, 40), Color3.fromRGB(120, 130, 170),
		Color3.fromRGB(74, 82, 122), 19, onSkip)
	Gamepad.onSkip(skip, onSkip) -- (it asks first: UI/SkipWarning)

	-- eyelids: two dark circles, 3.4 screens tall, that meet
	local lids: { Frame } = {}
	for i = 1, 2 do
		local lid = make("Frame", { Name = "Lid" .. i, AnchorPoint = Vector2.new(0.5, 2 - i), Position = UDim2.fromScale(0.5, i - 1),
			Size = UDim2.fromScale(3.4, 3.4), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = Color3.new(), BorderSizePixel = 0, Visible = false, ZIndex = 4, Parent = gui })
		UIFancy.corner(lid, UDim.new(0.5, 0))
		lids[i] = lid
	end
	local flash = make("Frame", { Name = "Flash", Position = UDim2.fromOffset(-SPILL, -SPILL), Size = UDim2.new(1, SPILL * 2, 1, SPILL * 2), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20,
		Parent = gui })

	local function fit()
		local size = gui.AbsoluteSize
		if size.X > 1 then
			local scale = if size.Y < 520 then 0.7 else math.clamp(size.Y / 860, 0.9, 1.25)
			panelScale.Scale = math.min(scale, (size.X - 24) / PANEL.X, size.Y * 0.62 / PANEL.Y)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()

	local stopDemo: (() -> ())? = nil
	local beating = RunService.RenderStepped:Connect(function()
		if panel.Visible then
			pulse.Thickness = 1 + 2 * (math.sin(os.clock() * 5) + 1)
		end
	end)
	gui.Destroying:Connect(function()
		beating:Disconnect()
		if stopDemo then
			stopDemo()
		end
	end)
	local screen = { gui = gui, flash = flash } :: Screen
	function screen.subtitle(line)
		said.Text = if line then "GYM OWNER:  " .. line else ""
	end
	-- (`height`: how far down the screen, 0..1; the hall's name stands high, the champion's under their face)
	-- (`size`: smaller, where it stands under somebody)
	function screen.title(over, words, seconds, height, size)
		big.Position = UDim2.fromScale(0.5, height or 0.24)
		small.Text, main.Text, big.Visible, bigScale.Scale = over, words, true, 1.35 * (size or 1)
		TweenService:Create(bigScale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = size or 1 }):Play()
		task.delay(seconds, function()
			if main.Text == words then
				big.Visible = false
			end
		end)
	end
	-- (`missed`: which part of this lift they just missed, 1 the game or 2 the press at the end: then a tip for it)
	-- A lesson's line for what is in the player's hands.
	local function told(line: { [string]: string }): string
		return if Gamepad.active() then Gamepad.say(line.pad) elseif touch then line.touch else line.key
	end
	function screen.panel(lift, kg, missed)
		if stopDemo then
			stopDemo()
			stopDemo = nil
		end
		panel.Visible = lift ~= nil
		if lift then
			local colour = UIStyle.LiftColours[lift] or C.yellow
			liftName.Text, liftName.TextColor3, edge.Color = string.upper(lift) .. "  " .. tostring(kg) .. " KG", colour, colour
			local lines, ends = TutorialConfig.How[lift], TutorialConfig.HowEnds
			if missed then
				local tip = TutorialConfig.MissTips[lift][missed] or TutorialConfig.MissTips.End
				how.Text = told(tip) .. "\n" .. TutorialConfig.Words.Again.easier
			else
				how.Text = told(lines) .. "\n" .. told(ends)
			end
			buttonWords.Text = if missed then TutorialConfig.Words.Again.button else "LIFT!"
			stopDemo = TutorialDemo.play(picture, lift)
		end
	end
	-- (0 open .. 1 shut)
	function screen.lids(shut)
		for _, lid in ipairs(lids) do
			lid.Visible = shut > 0.001
			-- (shut, they reach well past each other: they are round)
			lid.Position = UDim2.fromScale(0.5, if lid == lids[1] then 1.02 * shut else 1 - 1.02 * shut)
		end
	end
	function screen.bars(on)
		for i, one in ipairs(bars) do
			TweenService:Create(one, TweenInfo.new(0.4, Enum.EasingStyle.Quart), { AnchorPoint = Vector2.new(0, if on then i - 1 else 2 - i) }):Play()
		end
	end
	function screen.skip(on)
		skipHolder.Visible = on
	end
	return screen
end

-- ------------------------------------------------------------------------------------------------------------ the bedroom

-- Blender's plan (art/scripts/build_dream_bedroom_01.py: x to the right, y to the bed's head, z up) in the world.
local bedroomAt = Vector3.zero
local function plan(x: number, y: number, z: number): Vector3
	return bedroomAt + Vector3.new(-x, z, y)
end

type Bedroom = { folder: Folder, props: { [string]: Model }, base: { [Model]: CFrame } }
local function bedroom(): Bedroom?
	local source = ReplicatedStorage:FindFirstChild("SetSceneProps")
	if source == nil then
		return nil
	end
	local folder = make("Folder", { Name = "DreamBedroom" })
	local room = { folder = folder, props = {}, base = {} } :: Bedroom
	for name, at in pairs({ Bedroom = plan(0, 0, 0), BedBlanket = plan(-3, -0.95, 2.3), BedHeap = plan(-1.2, -4.2, 0), BedClock = plan(1.35, 6.3, 2.75),
		BedPhone = plan(2.2, 6.2, 2.75), BedDoor = plan(10.1, -3.16, 0) }) do
		local found = source:WaitForChild(name, 10)
		if found == nil then
			folder:Destroy()
			return nil
		end
		local copy = found:Clone() :: Model
		copy:PivotTo(CFrame.new(at))
		copy.Parent = folder
		room.props[name], room.base[copy] = copy, CFrame.new(at)
	end
	local function flat(name: string, size: Vector3, frame: CFrame, image: string, words: string?)
		local part = make("Part", { Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = size, CFrame = frame,
			Color = Color3.fromRGB(240, 238, 230), Material = Enum.Material.SmoothPlastic, Parent = folder })
		local gui = make("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 90, LightInfluence = 0.8, Parent = part })
		make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = image, ScaleType = Enum.ScaleType.Crop, Parent = gui })
		if words then
			local line = UIFancy.words(gui, "Words", UDim2.fromScale(0.04, 0.7), UDim2.fromScale(0.92, 0.27), 90, 6, C.yellow)
			line.TextScaled, line.Text = true, words
		end
	end
	flat("CeilingPicture", Vector3.new(5, 2.81, 0.04), CFrame.lookAt(plan(-3, 3.7, 10.42), plan(-3, 3.7, 0), plan(0, 1, 0) - plan(0, 0, 0)), D.CeilingPicture, "NATIONALS")
	flat("WallPicture", Vector3.new(2.7, 1.75, 0.04), CFrame.lookAt(plan(5.05, 7.86, 6.125), plan(5.05, 0, 6.125)), D.WallPicture)
	-- the morning: the sun through the window, the room's own soft light, bright day behind the door
	local sun = make("Part", { Name = "Sun", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, Parent = folder })
	sun.CFrame = CFrame.lookAt(plan(-9.7, 2.7, 6.6), plan(-1, 1.4, 1.5))
	make("SpotLight", { Face = Enum.NormalId.Front, Angle = 95, Range = 26, Brightness = 5, Color = Color3.fromRGB(255, 226, 170), Shadows = true, Parent = sun })
	local fill = make("Part", { Name = "Fill", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one,
		CFrame = CFrame.new(plan(0, -2, 8.6)), Parent = folder })
	make("PointLight", { Range = 26, Brightness = 0.9, Color = Color3.fromRGB(214, 228, 255), Parent = fill })
	make("Part", { Name = "Day", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 246, 220), Size = Vector3.new(0.2, 9, 8), CFrame = CFrame.new(plan(14.5, -5, 4)), Parent = folder })
	folder:AddTag("ShadowScene") -- (its window lamp throws shadows: FigureShadows leaves everybody's on)
	folder.Parent = Workspace
	return room
end

-- Out of bed: `t` seconds after the shot begins (the sound's own moments: the gasp at once, the blanket at 3.4 s).
local HANDS = SceneFigure.pose({ ["*Shoulder"] = { 62, 12, 4 }, ["*Elbow"] = { 62, 0, 0 }, Neck = { -24, 0, 0 } })
local CLOCK = SceneFigure.pose({ ["*Shoulder"] = { 22, 0, 10 }, ["*Elbow"] = { 24, 0, 0 }, Neck = { 0, -62, 0 }, Waist = { 0, -22, 0 } })
local LYING = SceneFigure.pose({ ["*Shoulder"] = { 4, 0, 14 }, ["*Elbow"] = { 14, 0, 0 }, Neck = { 0, 0, 0 }, Waist = { 0, 0, 0 } })
local BEND_LENGTH = 9.9 -- (studs of the bend: the same speed all the way)
local STAND = SceneFigure.pose({ ["*Shoulder"] = { 0, 0, 6 }, ["*Elbow"] = { 70, 0, 0 }, Neck = { 0, 0, 0 }, Waist = { 0, 0, 0 } })
local function outOfBed(room: Bedroom, figure: SceneFigure.Figure, sole: number, hip: number, t: number)
	local props = room.props
	local up = between(t, 0.25, 0.5)
	local tilt = 90 - 96 * up -- (90 lying on their back .. a little forward)
	local leap = between(t, 3.4, 3.85)
	local hips = plan(-3, 4.25, 2.3 + 0.55)
	local drop = sole - hip -- (how far the hips are under the root)
	local sitting = CFrame.Angles(math.rad(tilt), 0, 0)
	local sit = CFrame.new(hips) * sitting * CFrame.new(0, drop, 0)
	SceneFigure.blend(figure, LYING, 1)
	SceneFigure.blend(figure, HANDS, between(t, 0.45, 0.85))
	SceneFigure.blend(figure, CLOCK, between(t, 1.95, 2.25))
	SceneFigure.blend(figure, STAND, leap)
	for _, side in ipairs({ "Left", "Right" }) do
		SceneFigure.set(figure, side .. "Hip", (90 - tilt) * (1 - leap))
		SceneFigure.set(figure, side .. "Knee", -8 * (1 - leap))
		SceneFigure.set(figure, side .. "Ankle", 0)
	end
	-- to the door: over the bed's edge in a hop, then flat out: round in a bend, then straight through the middle of the
	-- doorway (it runs from y -6.9 to -3.1; a straight line from the bed went through the wall beside it, user 2026-12-26)
	local runs = math.max(0, t - 3.85)
	local land, bend, sill = plan(1.4, 1.6, 0), plan(4.6, -5, 0), plan(8.4, -5, 0)
	local u = runs * 15 / BEND_LENGTH
	local at, way
	if u < 1 then
		at = land:Lerp(bend, u):Lerp(bend:Lerp(sill, u), u)
		way = (bend:Lerp(sill, u) - land:Lerp(bend, u)).Unit
	else
		way = (plan(1, 0, 0) - plan(0, 0, 0)).Unit
		at = sill + way * ((u - 1) * BEND_LENGTH)
	end
	local stand = CFrame.lookAt(at, at + way) * CFrame.Angles(math.rad(-10), 0, 0) + Vector3.new(0, sole + math.abs(math.sin(runs * 15)) * 0.25, 0)
	if runs > 0 then
		local swing = math.sin(runs * 15)
		for i, side in ipairs({ "Left", "Right" }) do
			local s = if i == 1 then swing else -swing
			SceneFigure.set(figure, side .. "Hip", 18 + 52 * s)
			SceneFigure.set(figure, side .. "Knee", -(38 - 34 * s))
			SceneFigure.set(figure, side .. "Shoulder", -50 * s)
		end
	end
	figure.root.CFrame = if leap >= 1 then stand else sit:Lerp(stand, leap) + Vector3.new(0, math.sin(leap * math.pi) * 1.1, 0)
	SceneFigure.face(figure, if t < 0.3 then "asleep" elseif t < 1.9 then "gasp" else "worried", if t < 0.3 then "gasp" elseif t < 1.9 then "gasp" else "gasp",
		if t < 0.3 then between(t, 0.2, 0.3) else 0.4)

	-- the blanket: thrown over the bed's foot, then a heap on the floor
	local thrown = between(t, 3.35, 3.75)
	local blanket, heap = props.BedBlanket, props.BedHeap
	local base = room.base[blanket]
	blanket:PivotTo((base + Vector3.new(0, math.sin(thrown * math.pi) * 2.6 - 1.6 * thrown, -3.6 * thrown)) * CFrame.Angles(math.rad(-150 * thrown), 0, 0))
	heap:PivotTo(if t >= 3.75 then room.base[heap] else room.base[heap] - Vector3.new(0, 40, 0))
	if t >= 3.75 then
		blanket:PivotTo(base - Vector3.new(0, 40, 0))
	end
	local open = between(t, 4.2, 4.42)
	props.BedDoor:PivotTo(room.base[props.BedDoor] * CFrame.Angles(0, math.rad(-105 * open), 0))
end

-- ------------------------------------------------------------------------------------------------------------ the whole of it

function DreamScene.start()
	local player = Players.LocalPlayer
	-- (someone who knows the game never builds any of this)
	while player:GetAttribute(TutorialConfig.DreamAttribute) == nil do
		player:GetAttributeChangedSignal(TutorialConfig.DreamAttribute):Wait()
	end
	local remote = ReplicatedStorage:WaitForChild(TutorialConfig.DreamRemoteName) :: RemoteEvent
	local request = ReplicatedStorage:WaitForChild(TutorialConfig.RemoteName) :: RemoteEvent

	local screen: Screen? = nil
	local hands: Hands? = nil
	local info: { [string]: any } = {}
	local song: Sound? = nil
	local chant: Sound? = nil
	local tracks: { AnimationTrack } = {}
	local phase, phaseAt = "", 0
	local running = 0
	local asked: string? = nil -- (the lift the panel is up for)
	local liftView: (string) -> View

	local function sound(id: string, volume: number, looped: boolean?): Sound
		local s = make("Sound", { Name = "DreamSound", SoundId = id, Volume = volume, Looped = looped == true, Parent = if screen then screen.gui else player.PlayerGui })
		s:Play()
		if not looped then
			Debris:AddItem(s, 12)
		end
		return s
	end
	local function crowd(volume: number)
		sound(MeetSoundConfig.Cues.CrowdCheer.id, volume)
	end
	local function own(id: string): AnimationTrack?
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator == nil or id == "" then
			return nil
		end
		local ok, track = pcall(animator.LoadAnimation, animator, make("Animation", { AnimationId = id }))
		if not ok then
			return nil
		end
		track.Priority = Enum.AnimationPriority.Action4
		table.insert(tracks, track)
		return track
	end
	local function still()
		for _, track in ipairs(tracks) do
			track:Stop(0.25)
		end
		table.clear(tracks)
	end
	local saying = 0
	local function say(key: string)
		local words, seconds = TutorialGuide.say(key, true)
		saying += 1
		local mine = saying
		if screen then
			screen.subtitle(words)
		end
		task.delay(seconds + 0.4, function()
			if mine == saying and screen then
				screen.subtitle(nil)
			end
		end)
	end
	local function enter(name: string): number
		phase, phaseAt = name, os.clock()
		running += 1
		return running
	end
	-- The crowd's cameras: small white blinks among the stands.
	local function photographers()
		local mine = screen
		local stands: { BasePart } = {}
		for _, part in ipairs((info.hall :: Instance):GetDescendants()) do
			if part:IsA("BasePart") and string.match(part.Name, "^NatCrowd") then
				table.insert(stands, part)
			end
		end
		if #stands == 0 then
			return
		end
		local folder = make("Folder", { Name = "DreamFlashes", Parent = Workspace })
		local holder = make("Part", { Name = "Holder", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one,
			CFrame = CFrame.new((info.liftSpot :: CFrame).Position), Parent = folder })
		local pool: { { spot: Attachment, glow: BillboardGui } } = {}
		for k = 1, FLASH_POOL do
			local spot = make("Attachment", { Parent = holder })
			local glow = make("BillboardGui", { Enabled = false, Size = UDim2.fromScale(2.4, 2.4), LightInfluence = 0, Brightness = 3, Parent = spot })
			local round = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.5, 0.5), Parent = glow })
			UIFancy.corner(round, UDim.new(0.5, 0))
			local halo = make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.7, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = glow })
			UIFancy.corner(halo, UDim.new(0.5, 0))
			pool[k] = { spot = spot, glow = glow }
		end
		local k = 0
		while screen == mine and mine and phase ~= "Wake" and phase ~= "Gym" do
			local rate = FLASHES[phase] or 1.5
			task.wait((0.4 + math.random() * 1.2) / rate)
			k = k % FLASH_POOL + 1
			local one, stand = pool[k], stands[math.random(#stands)]
			local size = stand.Size
			one.spot.WorldPosition = stand.CFrame * Vector3.new((math.random() - 0.5) * 0.9 * size.X, (math.random() - 0.5) * 0.8 * size.Y, (math.random() - 0.5) * 0.8 * size.Z)
			one.glow.Enabled = true
			task.delay(0.07, function()
				one.glow.Enabled = false
			end)
		end
		folder:Destroy()
	end
	-- Stage fire: two fountains of gold sparks beside them and a warm light, for so many seconds.
	local function fire(seconds: number)
		local spot = info.liftSpot :: CFrame
		local folder = make("Folder", { Name = "DreamFire", Parent = Workspace })
		for _, x in ipairs({ -8.5, 8.5 }) do
			local holder = make("Part", { Name = "Jet", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.6, 0.2, 0.6),
				CFrame = spot * CFrame.new(x, 0.2, 3), Parent = folder })
			local jet = make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 244, 200), Color3.fromRGB(255, 150, 40)),
				LightEmission = 1, LightInfluence = 0, Brightness = 3, Rate = 190, Speed = NumberRange.new(24, 38), Lifetime = NumberRange.new(0.5, 0.95), SpreadAngle = Vector2.new(7, 7),
				Acceleration = Vector3.new(0, -34, 0), EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }), Parent = holder })
			local lamp = make("PointLight", { Color = Color3.fromRGB(255, 180, 80), Range = 26, Brightness = 4, Parent = holder })
			task.delay(seconds, function()
				jet.Enabled = false
				TweenService:Create(lamp, TweenInfo.new(0.5), { Brightness = 0 }):Play()
			end)
		end
		sound(D.Sounds.Fire.id, D.Sounds.Fire.volume)
		Debris:AddItem(folder, seconds + 1.5)
	end
	-- What was taken out of the picture for a scene (the rack), put back.
	local putBack: (() -> ())? = nil
	local function clearRack(on: boolean)
		if putBack then
			putBack()
			putBack = nil
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if on and root and root:IsA("BasePart") then
			putBack = StageClear.rack(root)
		end
	end
	local powered = false -- (they are the Golden King)
	local core: { [Enum.CoreGuiType]: boolean } = {}
	local function begin(first: View)
		local made = build(function()
			-- (the walk to the bar is already the lift's own shot)
			local lift = asked
			asked = nil
			request:FireServer(TutorialConfig.Requests.DreamNext)
			if hands and screen and lift then
				screen.bars(false)
				-- (a cut to the other lifts: their shots lie on the other side of the bar)
				hands.to(liftView(lift), if lift == "Squat" then 1.4 else 0)
			end
		end, function()
			local function leave()
				if screen then
					screen.skip(false)
					screen.panel(nil)
				end
				-- (in the middle of a set's scene: its picture stands still until the white, it takes its camera away with it)
				local character = player.Character
				local eye, look, lens
				if character then
					eye, look, lens = ActedMoves.view(character)
				end
				if eye and look then
					hands = camera(function()
						return eye :: Vector3, look :: Vector3, lens or 55
					end)
				end
				request:FireServer(TutorialConfig.Requests.DreamSkip)
			end
			if phase == "Wake" then
				-- (the bedroom's last seconds: nothing is missed, so nothing is asked, and its own loop ends)
				if screen then
					screen.skip(false)
				end
				phaseAt = -1
			else
				SkipWarning.open("Dream", "Dream", leave)
			end
		end)
		screen = made
		MenuKeys.setScene(SCENE, true, SCENE)
		for _, kind in ipairs({ Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu }) do
			core[kind] = StarterGui:GetCoreGuiEnabled(kind)
			StarterGui:SetCoreGuiEnabled(kind, false)
		end
		TouchControls.hide("Dream", true)
		-- (the curtain opens for them, and no hall chant of its own: only `true` plays it)
		player:SetAttribute(NationalsConfig.InHallAttribute, "Dream")
		hands = camera(first)
	end
	local function finish()
		SkipWarning.close()
		still()
		clearRack(false)
		if screen then
			screen.gui:Destroy()
			screen = nil
		end
		for _, music in ipairs({ song, chant } :: { Sound }) do
			music:Destroy()
		end
		song, chant = nil, nil
		for kind, was in pairs(core) do
			StarterGui:SetCoreGuiEnabled(kind, was)
		end
		table.clear(core)
		TouchControls.hide("Dream", false)
		player:SetAttribute("DreamShownKg", nil)
		if player:GetAttribute(NationalsConfig.InHallAttribute) == "Dream" then
			player:SetAttribute(NationalsConfig.InHallAttribute, nil)
		end
		MenuKeys.setScene(SCENE, false)
		hands = nil
	end

	function liftView(lift: string): View
		local rack = info.rack :: Model
		local shot = LocalMeetConfig.LiftMoment.Shots[lift]
		local from = os.clock()
		return function()
			local frame = rack:GetPivot()
			local eye, look = frame:PointToWorldSpace(shot.eye), frame:PointToWorldSpace(shot.look)
			-- (the hall trembles more and more with the crowd while they push)
			if phase == "Lifting" then
				SceneCamera.rumble(0.05 + 0.16 * smooth((os.clock() - phaseAt) / 6))
			end
			-- (room for the Golden King's hair at lockout)
			if lift == "Deadlift" and powered then
				eye, look = eye:Lerp(look, -0.12), look + Vector3.new(0, 1.1, 0)
			end
			-- (the bench is walked round right in front of its shot: from higher up until they lie down)
			-- (they sit up and walk round right in front of it afterwards: back and up again for that)
			if lift == "Bench" and phase == "Result" then
				local back = smooth((os.clock() - phaseAt - 0.4) / 2)
				eye = eye:Lerp(look, -0.55 * back) + Vector3.new(0, 2.6 * back, 0)
			end
			local up = if lift == "Bench" then 3.4 * (1 - smooth((os.clock() - from - 2) / 4)) else 0
			return eye:Lerp(look, 0.16 * smooth((os.clock() - from) / 14)) + Vector3.new(0, up, 0), look, 60
		end
	end
	local function fromSpot(shot: { eye: Vector3, look: Vector3, lens: number }, drift: Vector3): View
		local spot = info.liftSpot :: CFrame
		local from = os.clock()
		return function()
			local u = 1 - math.exp(-(os.clock() - from) / 9)
			return spot * (shot.eye + drift * u), spot * shot.look, shot.lens
		end
	end

	-- ---------------------------------------------------------------------------------------------------------- the phases
	local phases: { [string]: (any) -> () } = {}

	-- Is the hall on this screen yet? The server asks before anything of the dream begins, and asks again until it is.
	function phases.Fetch(message)
		local spot = message.spot
		if typeof(spot) ~= "Vector3" then
			return
		end
		local params = OverlapParams.new()
		params.MaxParts = HALL_PARTS
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local from = os.clock()
		while os.clock() - from < 6 do
			if #Workspace:GetPartBoundsInRadius(spot, HALL_STUDS, params) >= HALL_PARTS then
				request:FireServer(TutorialConfig.Requests.DreamNext)
				return
			end
			task.wait(0.1)
		end
	end

	function phases.Intro(message)
		info = message
		local mine = enter("Intro")
		local eyes, looks = {}, {}
		for k, point in ipairs(message.tour) do
			eyes[k], looks[k] = point.eye, point.look
		end
		local from = os.clock() + 1e6 -- (it waits at its first picture until the loading screen goes)
		local owner = message.owner :: CFrame
		-- Behind the loading screen: first on the Gym Owner, then on each of the platform's staff for a moment, from close in front.
		-- Clothes are only drawn once somebody has looked at them, and the back spotter came round the rack with half of his missing.
		-- (each as soon as they are dressed: waiting for the last one first cost a new player 5 seconds more, Studio 2026-12-28)
		local visits: { CFrame } = {}
		local seen: { [Model]: boolean } = {}
		local now_, nowUntil = 0, 0
		-- NOBODY IS INVISIBLE HERE (user 2026-12-30, on a phone): dressed is not enough, their body has to have come to this screen.
		-- A game that has not got one single body after CANT_TELL seconds may be one that cannot tell: it goes on, and the simple
		-- figures of World/UnderBody stand in for whoever is missing.
		local began_ = os.clock()
		local function hasCome(figure: Instance): boolean
			local whole, can = MuscleWearGate.isWhole(figure)
			return whole or (not can and os.clock() - began_ > CANT_TELL)
		end
		local function staffSeen(): boolean
			local undressed = 0
			local me = player.Character
			if me == nil or not hasCome(me) then
				undressed += 1
			end
			do
				-- (the staff of their own platform: whose folder stands beside the rack's)
				local at: Instance? = message.rack
				while at and at:FindFirstChild("Staff") == nil do
					at = at.Parent
				end
				local staff = at and at:FindFirstChild("Staff")
				for _, d in ipairs(if staff then staff:GetDescendants() else {}) do
					local figure = d.Parent
					if d:IsA("Humanoid") and figure and figure:IsA("Model") and not seen[figure] then
						if SceneFigure.isDressed(figure) and hasCome(figure) then
							seen[figure] = true
							table.insert(visits, figure:GetPivot())
						else
							undressed += 1
						end
					end
				end
				if staff == nil then
					undressed = 1 -- (not here yet)
				end
			end
			if os.clock() >= nowUntil and now_ < #visits then
				now_ += 1
				nowUntil = os.clock() + VISIT_SECONDS
			end
			return undressed == 0 and now_ >= #visits and os.clock() >= nowUntil
		end
		begin(function()
			if os.clock() < from - 100 then
				local at = if os.clock() < nowUntil then visits[now_] else nil
				if at then
					return (at * CFrame.new(0, 0.5, -7)).Position, at.Position, 60
				end
				return (owner * CFrame.new(1, 4, -9)).Position, owner.Position + Vector3.new(0, 3, 0), 60
			end
			local u = smooth((os.clock() - from) / SWEEP_SECONDS)
			return through(eyes, u), through(looks, u), 62 - 6 * u
		end)
		task.spawn(photographers)
		TutorialGuide.preload()
		TutorialGuide.showCoachAt(owner)
		-- (the meets' own music, and the crowd's chant under it)
		local music, mix = MusicConfig.Songs[D.Music], MeetSoundConfig.NationalsChant.Mixes[D.Song]
		song = sound(music.id, 0, true)
		chant = sound(mix.id, 0, true)
		local asked_ = os.clock()
		while player:GetAttribute("LoadingScreen") == true and running == mine do
			-- (the loading screen goes once he is really there: first/LoadingScreen)
			local staffDone = staffSeen()
			if (TutorialGuide.coachDrawn() and staffDone) or os.clock() - asked_ > STAFF_MOST then
				if player:GetAttribute("DreamDrawn") ~= true then
					print(string.format("[DreamScene] ready to be seen after %.1f s: coach %s, staff %s (%d looked at)", os.clock() - asked_,
						tostring(TutorialGuide.coachDrawn()), tostring(staffDone), #visits))
				end
				player:SetAttribute("DreamDrawn", true)
			end
			task.wait()
		end
		if running ~= mine or screen == nil then
			return
		end
		from = os.clock()
		TweenService:Create(song :: Sound, TweenInfo.new(1.5), { Volume = D.MusicVolume }):Play()
		TweenService:Create(chant :: Sound, TweenInfo.new(1.5), { Volume = mix.volume * D.ChantShare }):Play()
		screen.skip(true)
		crowd(0.6)
		screen.title("CENTRAL  ·  THE FINAL", "NATIONALS", 3.4)
		task.delay(0.9, function()
			if running == mine then
				say(D.Says.Open)
			end
		end)
		-- the walk out: this screen moves them (the server put them behind the curtain and holds them there)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local way = message.way :: { Vector3 }
		local entrance = EntranceConfig.Entrances[D.Walk]
		local id, speed = MuscleMoveAnimations.walk(character, entrance.walkAnimationId or "", entrance.walkSpeed)
		local pace = (speed or 4.5) * 1.12
		local lengths, whole = {}, 0
		for k = 2, #way do
			lengths[k] = (way[k] - way[k - 1]).Magnitude
			whole += lengths[k]
		end
		local starts = math.max(WALK_STARTS, SWEEP_SECONDS + 0.4 - whole / pace)
		local walk: AnimationTrack? = nil
		while running == mine and character and root and root:IsA("BasePart") and humanoid do
			local t = os.clock() - from
			local gone = math.max(0, t - starts) * pace
			if gone > 0 and walk == nil then
				walk = own(id)
				if walk then
					walk.Looped = true
					walk:Play(0.2, 1, 1.12)
				end
			end
			local k = 2
			local left = math.min(gone, whole)
			while k < #way and left > lengths[k] do
				left -= lengths[k]
				k += 1
			end
			local at = way[k - 1]:Lerp(way[k], if lengths[k] > 0 then left / lengths[k] else 1)
			local ahead = Vector3.new(way[k].X - way[k - 1].X, 0, way[k].Z - way[k - 1].Z)
			local facing = if gone >= whole then (message.liftSpot :: CFrame).Rotation elseif ahead.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, ahead).Rotation
				else root.CFrame.Rotation
			local turn = root.CFrame.Rotation:Lerp(facing, 1 - math.exp(-7 * RunService.RenderStepped:Wait()))
			if running ~= mine then
				break -- (the server has put them at the bar meanwhile)
			end
			character:PivotTo(CFrame.new(at + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)) * turn)
			if gone >= whole and t > SWEEP_SECONDS - 0.5 then
				break
			end
		end
		if running == mine then
			request:FireServer(TutorialConfig.Requests.DreamNext)
		end
	end

	function phases.Ready(message)
		local mine = enter("Ready")
		if hands == nil or screen == nil then
			return
		end
		still()
		clearRack(false)
		local shot = HERO[message.lift]
		hands.to(fromSpot(shot, shot.drift or Vector3.new(0.6, 0.1, 1.2)), if shot.cut then 0 elseif message.number == 1 and not message.again then 1.3 else 1)
		screen.bars(true)
		screen.skip(true)
		-- at the first bar: a flex for the crowd while he yells
		if message.number == 1 and not message.again then
			local flex = own(MuscleMoveAnimations.swap(player.Character, EntranceConfig.Entrances[D.Walk].hypeAnimationId))
			if flex then
				flex.Looped = false
				flex:Play(0.2)
			end
			crowd(0.7)
		end
		say(if message.again then D.Says.Miss else message.says)
		if message.again then
			local again = TutorialConfig.Words.Again
			screen.title(again.over, again.words, 2.6, 0.26, 0.8)
		end
		asked = message.lift
		player:SetAttribute("DreamShownKg", message.shownKg)
		task.delay(0.5, function()
			if running == mine and screen then
				screen.panel(message.lift, message.shownKg, if message.again then message.missed or 1 else nil)
			end
		end)
	end

	function phases.Lifting(message)
		enter("Lifting")
		if hands and screen then
			screen.panel(nil)
			screen.bars(false)
			screen.subtitle(nil)
		end
	end

	function phases.Result(message)
		enter("Result")
		if screen == nil then
			return
		end
		sound(if message.good then MeetSoundConfig.Cues.LightsGood.id else MeetSoundConfig.Cues.LightsBad.id, 0.5)
		if message.good then
			crowd(1)
			TutorialGuide.cheer()
			SceneCamera.shake(0.8, 0.5)
		else
			sound(MeetSoundConfig.Cues.CrowdGroan.id, 0.5)
		end
	end

	local function confetti(spot: CFrame, mine: number)
		local folder = make("Folder", { Name = "DreamConfetti", Parent = Workspace })
		local colours = { Color3.fromRGB(255, 206, 60), Color3.fromRGB(46, 84, 200), Color3.fromRGB(245, 245, 245), Color3.fromRGB(220, 40, 48) }
		local parts, at, turn, speeds = {}, {}, {}, {}
		for k = 1, 70 do
			parts[k] = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = Vector3.new(0.34, 0.22, 0.03),
				Color = colours[k % #colours + 1], Material = Enum.Material.SmoothPlastic, Parent = folder })
			at[k] = (spot * CFrame.new(math.random(-90, 90) / 10, 11 + math.random() * 12, math.random(-90, 60) / 10)).Position
			turn[k], speeds[k] = Vector3.new(math.random() * 6, math.random() * 6, math.random() * 6), 3 + math.random() * 2.5
		end
		local floor = spot.Position.Y + 0.1
		local from = os.clock()
		local frames = table.create(70)
		while running == mine and os.clock() - from < 7 do
			local dt = RunService.RenderStepped:Wait()
			local now = os.clock()
			for k, p in ipairs(at) do
				if p.Y > floor then
					at[k] = p + Vector3.new(math.sin(now * 2 + k) * 0.8, -speeds[k], math.cos(now * 1.7 + k) * 0.8) * dt
				end
				local spin = if at[k].Y > floor then now else 0
				frames[k] = CFrame.new(at[k]) * CFrame.Angles(turn[k].X + spin * 5, turn[k].Y, turn[k].Z + spin * 3)
			end
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		folder:Destroy()
	end

	-- (the move itself is the server's, Meet/CelebrationService: its animation, its roar and its dust)
	function phases.Celebrate(message)
		local mine = enter("Celebrate")
		local celebration = CelebrationConfig.get(message.id)
		local shot = CHEER[message.lift]
		if hands == nil or screen == nil or celebration == nil or shot == nil then
			return
		end
		clearRack(true)
		hands.to(fromSpot(shot, shot.drift), 0)
		screen.bars(true)
		screen.title(TutorialConfig.Words.CelebrationHead, string.upper(celebration.name), celebration.seconds - 0.4, 0.83, 0.68)
		say(if message.lift == D.Lifts[1].lift then D.Says.Good else D.Says.TwoDown)
		crowd(1.2)
		fire(1.4)
		for _, effect in ipairs(celebration.fx) do
			if effect.kind == "Shout" or effect.kind == "Jump" then
				task.delay(effect.at, function()
					if running == mine then
						SceneCamera.shake(if effect.kind == "Jump" then 0.7 else 1, 0.7)
					end
				end)
			end
		end
		task.wait(celebration.seconds * 0.62)
		if running == mine and screen then
			crowd(1)
			fire(1.1)
			TutorialGuide.cheer()
		end
	end

	-- Into the Golden King: dark, a tremble that grows, gold streaming up behind them, white, and there he is.
	function phases.Power()
		local mine = enter("Power")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if hands == nil or screen == nil or character == nil or root == nil or not root:IsA("BasePart") then
			request:FireServer(TutorialConfig.Requests.DreamNext)
			return
		end
		local here = screen
		still()
		clearRack(true)
		hands.to(fromSpot(POWER, POWER.drift), 0)
		here.bars(true)
		here.subtitle(nil)
		local before = character:FindFirstChild(ClothesConfig.FolderName)
		-- (his own song takes over in the white: this one only sinks till then, so it is never quiet)
		for _, music in ipairs({ song, chant } :: { Sound }) do
			TweenService:Create(music, TweenInfo.new(D.PowerCharge), { Volume = music.Volume * 0.3 }):Play()
		end
		sound(D.Sounds.Power.id, D.Sounds.Power.volume)
		local dark = make("ColorCorrectionEffect", { Name = "DreamDark", Parent = Lighting })
		TweenService:Create(dark, TweenInfo.new(D.PowerCharge * 0.8), { Brightness = -0.16, Contrast = 0.2, Saturation = -0.35 }):Play()
		local rise = CelebrationConfig.get("GorillaRoar")
		local roar = if rise then own(MuscleMoveAnimations.swap(character, rise.animationId)) else nil
		if roar then
			roar.Looped = false
			roar:Play(0.25, 1, 0.8)
		end
		local folder = make("Folder", { Name = "DreamPower", Parent = Workspace })
		local feet = make("Part", { Name = "Feet", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(5, 0.2, 4),
			CFrame = (info.liftSpot :: CFrame) * CFrame.new(0, 0.2, 0.8), Parent = folder })
		local streams = make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 236, 160), GOLD), LightEmission = 1,
			LightInfluence = 0, Brightness = 3, Rate = 20, Speed = NumberRange.new(9, 16), Lifetime = NumberRange.new(0.6, 1), EmissionDirection = Enum.NormalId.Top, ZOffset = -2,
			Size = NumberSequence.new(0.55, 0.05), Squash = NumberSequence.new(1.6), Parent = feet })
		local lamp = make("PointLight", { Color = GOLD, Range = 30, Brightness = 0, Parent = feet })
		-- (the new gear is on him already, out of sight: the charge grows until every piece of it can be drawn, then the white)
		local function here_(mark: string): boolean
			local now = character:FindFirstChild(ClothesConfig.FolderName)
			return now ~= nil and now ~= before and now:GetAttribute(mark) == true
		end
		local from = os.clock()
		local charged, last = 0, from
		while running == mine and charged < 1 do
			local now = os.clock()
			local ready = here_(MuscleWearGate.READY) or now - from > 9
			charged = math.min(charged + (now - last) / D.PowerCharge, if ready then 1 else 0.86)
			last = now
			-- (shown in the white, not before: server TutorialDream)
			character:SetAttribute(GearSkinConfig.NotBeforeAttribute, Workspace:GetServerTimeNow() + (if charged < 0.99 then 5 else 0))
			local u = charged
			streams.Rate = 20 + 220 * u * u
			lamp.Brightness = 9 * u * u
			SceneCamera.rumble(0.1 + 0.7 * u * u)
			here.flash.BackgroundTransparency = 1 - between(u, 0.88, 1)
			RunService.RenderStepped:Wait()
		end
		character:SetAttribute(GearSkinConfig.NotBeforeAttribute, nil)
		while running == mine and not here_("MuscleWearShown") and os.clock() - from < D.PowerCharge + 10 do
			RunService.RenderStepped:Wait()
		end
		dark:Destroy()
		if running == mine then
			powered = true
			here.flash.BackgroundTransparency = 0
			TweenService:Create(here.flash, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			for _, music in ipairs({ song, chant } :: { Sound }) do
				TweenService:Create(music, TweenInfo.new(0.6), { Volume = 0 }):Play()
			end
			SetTheme.keep(character, D.PowerTheme, Workspace:GetServerTimeNow(), 6)
			streams.Rate = 90
			streams:Emit(70)
			SceneCamera.shake(1.8, 1.1)
			fire(1.8)
			crowd(1.3)
			TutorialGuide.cheer()
			here.title(D.PowerTitle.over, D.PowerTitle.words, 3.2, 0.82, 0.8)
			say(D.Says.Power)
			TweenService:Create(lamp, TweenInfo.new(1.6), { Brightness = 1.5 }):Play()
			task.wait(D.PowerHold)
			if running == mine then
				request:FireServer(TutorialConfig.Requests.DreamNext)
			end
		end
		streams.Enabled = false
		Debris:AddItem(folder, 1.2)
	end

	function phases.Won()
		local mine = enter("Won")
		if hands == nil or screen == nil then
			return
		end
		clearRack(true)
		local spare = fromSpot(WIN, Vector3.new(-3.2, -0.6, 1.4))
		local last: { any }? = nil
		hands.to(function()
			local eye, look, lens
			if player.Character then
				eye, look, lens = ActedMoves.view(player.Character)
			end
			if eye and look then
				last = { eye, look, lens or 50 }
			end
			if last then
				return last[1], last[2], last[3]
			end
			return spare()
		end, 0)
		screen.bars(true)
		fire(1.5)
		screen.title(string.upper(player.DisplayName), "NATIONAL CHAMPION", 5, 0.83, 0.75)
		say(D.Says.Won)
		crowd(1.2)
		TutorialGuide.cheer()
		task.delay(1.6, crowd, 1)
		task.delay(2.4, function()
			if running == mine then
				fire(1.6)
			end
		end)
		confetti(info.liftSpot, mine)
	end

	function phases.Awake()
	end

	-- Who they really are, made while they dreamed (server LifterBodyService.ownFigure), once it can be copied whole.
	local function ownFigure(): Model?
		local holder = player.PlayerGui:FindFirstChild(D.SelfName)
		local figure = holder and holder:FindFirstChildWhichIsA("Model")
		return if figure and figure:FindFirstChild(ClothesConfig.FolderName) and SceneFigure.isDressed(figure) then figure else nil
	end

	function phases.Wake()
		local mine = enter("Wake")
		if screen == nil or hands == nil then
			return
		end
		local here, eyes = screen, hands
		SkipWarning.close()
		here.skip(false)
		here.panel(nil)
		saying += 1
		here.subtitle(nil)
		sound(D.Sounds.Flash.id, D.Sounds.Flash.volume)
		TweenService:Create(here.flash, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
		for _, music in ipairs({ song, chant } :: { Sound }) do
			TweenService:Create(music, TweenInfo.new(0.5), { Volume = 0 }):Play()
		end
		-- (the lobby's own music comes up while they wake: never quiet, client World/MusicPlayer)
		here.gui:SetAttribute("WokenUp", true)
		task.wait(0.45)
		-- behind the white: the hall's dark lets go, the bedroom stands
		if typeof(info.hall) == "Instance" then
			CollectionService:RemoveTag(info.hall, NationalsConfig.HallTag)
		end
		TutorialGuide.hideCoach()
		still()
		clearRack(false)
		powered = false
		bedroomAt = (info.liftSpot :: CFrame).Position + D.BedroomOver
		local room = bedroom()
		if room == nil then
			request:FireServer(TutorialConfig.Requests.DreamNext)
			return
		end
		room.props.BedHeap:PivotTo(room.base[room.props.BedHeap] - Vector3.new(0, 40, 0))
		local blur = make("BlurEffect", { Name = "DreamBlur", Size = 30, Parent = Lighting })
		eyes.to(function()
			local t = os.clock()
			return plan(-3 + 0.05 * math.sin(t * 0.9), 6.3, 3.2 + 0.04 * math.sin(t * 1.4)), plan(-3 + 0.12 * math.sin(t * 0.7), 3.75, 10.4), 64
		end, 0)
		here.lids(1)
		task.wait(0.25)
		TweenService:Create(here.flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		local alarm = sound(D.Sounds.Alarm.id, 0, true)
		TweenService:Create(alarm, TweenInfo.new(0.5), { Volume = D.Sounds.Alarm.volume }):Play()
		task.wait(0.15)
		say(D.Says.Wake)
		here.skip(true)

		local from = os.clock()
		phaseAt = from
		local function rattle()
			-- the alarm clock and the phone dance on the nightstand
			local t = os.clock()
			for _, name in ipairs({ "BedClock", "BedPhone" }) do
				local prop = room.props[name]
				prop:PivotTo(room.base[prop] * CFrame.new(math.sin(t * 61) * 0.02, math.abs(math.sin(t * 47)) * (if name == "BedClock" then 0.05 else 0.015), 0)
					* CFrame.Angles(0, math.sin(t * 53) * 0.05, if name == "BedClock" then math.sin(t * 71) * 0.07 else 0))
			end
		end
		-- Behind the shut eyes their own body comes and is drawn, a few steps in front of the view; then it lies in the bed. Only a dream
		-- skipped in its first seconds has to wait for it, and then with the eyes shut, the alarm and his voice going: never on the ceiling.
		local figure: SceneFigure.Figure? = nil
		local came = math.huge
		while running == mine and phaseAt > 0 and os.clock() - came < FIGURE_DRAW_SECONDS and os.clock() - from < EYES_MOST do
			local source = if figure == nil then ownFigure() else nil
			if source then
				figure = SceneFigure.copy(source, 1, room.folder)
				came = os.clock()
				;(figure :: SceneFigure.Figure).root.CFrame = CFrame.new(plan(-3, 3.8, 8))
			end
			rattle()
			RunService.RenderStepped:Wait()
		end
		local sole, hip = 3, 2
		if figure then
			sole, hip = SceneFigure.rootHeight(figure), SceneFigure.hipHeight(figure)
			figure.root.CFrame = CFrame.new(plan(-3, 3.8, -30)) -- (his own head would stand in his view)
		end
		-- eyes: a crack, shut, open
		local opened = os.clock()
		while running == mine and phaseAt > 0 and figure do
			local t = os.clock() - opened
			here.lids(math.clamp(1 - 0.45 * between(t, 0, 0.3) + 0.45 * between(t, 0.4, 0.55) - between(t, 0.6, 0.95), 0, 1))
			blur.Size = 30 * (1 - between(t, 0.5, 1.4))
			rattle()
			RunService.RenderStepped:Wait()
			if t > EYES_SECONDS then
				break
			end
		end
		here.lids(if figure then 0 else 1)
		blur:Destroy()

		-- up!
		if running == mine and phaseAt > 0 and figure then
			SceneFigure.show(figure.model)
			local start = os.clock()
			eyes.to(function()
				local t = os.clock() - start
				local wide = between(t, 2.9, 3.7)
				return plan(-7.9, -6.0, 5.3):Lerp(plan(-8.5, -6.7, 6), wide), plan(-2.6, 4.2, 3.6):Lerp(plan(2.2, 1.6, 3.0), wide), 46 - 3 * between(t, 0.5, 2.6) + 23 * wide
			end, 0)
			sound(D.Sounds.Wake.id, D.Sounds.Wake.volume)
			while running == mine and phaseAt > 0 and os.clock() - start < BED_SECONDS do
				rattle()
				outOfBed(room, figure, sole, hip, os.clock() - start)
				RunService.RenderStepped:Wait()
			end
		end
		if running ~= mine then
			alarm:Destroy()
			room.folder:Destroy()
			return
		end
		here.skip(false)
		here.flash.BackgroundColor3 = Color3.new()
		TweenService:Create(here.flash, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
		TweenService:Create(alarm, TweenInfo.new(0.4), { Volume = 0 }):Play()
		task.wait(0.3)
		here.flash.BackgroundTransparency = 0
		request:FireServer(TutorialConfig.Requests.DreamNext)
		RunService.RenderStepped:Wait()
		here.subtitle(nil)
		room.folder:Destroy()
		Debris:AddItem(alarm, 1)
	end

	function phases.Gym()
		local mine = enter("Gym")
		if screen == nil or hands == nil then
			return
		end
		local here, eyes = screen, hands
		-- (a dream cut short without its bedroom: black over the change of place)
		if here.flash.BackgroundTransparency > 0.5 then
			here.flash.BackgroundColor3, here.flash.BackgroundTransparency = Color3.new(), 0
		end
		local character = player.Character
		local root = character and character:WaitForChild("HumanoidRootPart", 5)
		local until_ = os.clock() + 4
		while root and root:IsA("BasePart") and (root.Position - D.GymFront).Magnitude > 25 and os.clock() < until_ do
			task.wait()
		end
		-- (and in their own body and clothes: never an empty place in front of the gym)
		local dressedBy = os.clock() + 8
		while character and character.Parent and os.clock() < dressedBy
			and (character:FindFirstChild(ClothesConfig.FolderName) == nil or not SceneFigure.isDressed(character)) do
			task.wait()
		end
		local feet = if root and root:IsA("BasePart") then root.Position.Y - 3 else D.GymFront.Y - 3
		TutorialGuide.showCoachAt(CFrame.lookAt(Vector3.new(D.OwnerFront.X, feet, D.OwnerFront.Z), Vector3.new(D.GymFront.X, feet, D.GymFront.Z)))
		local from = os.clock()
		eyes.to(function()
			local at = if root and root:IsA("BasePart") then root.Position else D.GymFront
			local u = smooth((os.clock() - from) / (GYM_SECONDS + 1))
			return at + Vector3.new(6.5 - 1.5 * u, -0.6 + 1.6 * u, -12 + 1.5 * u), at + Vector3.new(1.5, 3.6 - 1.2 * u, 14), 62
		end, 0)
		local camera_ = Workspace.CurrentCamera
		if camera_ and root and root:IsA("BasePart") then
			camera_.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 5, -12), root.Position + Vector3.new(0, 1.5, 0))
		end
		task.wait(0.5)
		here.bars(true)
		TweenService:Create(here.flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		say(D.Says.Gym)
		TutorialGuide.cheer()
		task.wait(GYM_SECONDS)
		if running ~= mine then
			return
		end
		here.bars(false)
		eyes.giveBack(1.1)
		task.wait(1.2)
		if running == mine then
			finish()
		end
	end

	local setLift = phases.Lifting
	phases.Lifting = function(message)
		setLift(message)
		if hands then
			if asked then -- (nobody pressed: the server went on by itself)
				hands.to(liftView(message.lift), 1.2)
			end
			asked = nil
		end
	end

	-- A replay (no loading screen in front): black while the hall and the big body are made.
	local function coming()
		if player:GetAttribute(TutorialConfig.DreamAttribute) == "Coming" and player:GetAttribute("LoadingScreen") ~= true and screen == nil then
			SceneCamera.black(1)
			MenuKeys.setScene(SCENE, true, SCENE)
			local gone = false
			while not gone and player:GetAttribute(TutorialConfig.DreamAttribute) == "Coming" do
				task.wait()
				gone = screen ~= nil
			end
			if screen == nil and player:GetAttribute(TutorialConfig.DreamAttribute) == nil then
				MenuKeys.setScene(SCENE, false)
			end
			task.wait(0.4)
			local from = os.clock()
			while os.clock() - from < 0.8 do
				SceneCamera.black(1 - (os.clock() - from) / 0.8)
				RunService.RenderStepped:Wait()
			end
			SceneCamera.black(0)
		end
	end
	-- WHATEVER HAPPENS, the camera and the menus come back. A new character while the first shot was still on ended the dream
	-- without its last scene: the camera stayed up at the hall, the hall was taken down, and the player saw blue sky with every
	-- menu hidden, for good (user 2026-12-28: "he got teleported to a blue sky and coudnt do shit"; seen in Studio).
	local function letGo()
		if screen == nil and hands == nil then
			return
		end
		running += 1
		if hands then
			hands.giveBack(0.1)
		end
		local ok, problem = pcall(finish)
		if not ok then
			warn("[DreamScene] " .. tostring(problem))
			screen, hands = nil, nil
			MenuKeys.setScene(SCENE, false)
		end
	end
	task.spawn(function()
		local since: number? = nil
		while true do
			task.wait(0.5)
			if (screen or hands) and player:GetAttribute(TutorialConfig.DreamAttribute) == nil then
				since = since or os.clock()
				-- (the last scene, in front of the gym, comes with the end of the dream and lets go by itself)
				if os.clock() - (since :: number) > (if phase == "Gym" then 24 else 5) then
					since = nil
					letGo()
				end
			else
				since = nil
			end
		end
	end)
	player:GetAttributeChangedSignal(TutorialConfig.DreamAttribute):Connect(function()
		if player:GetAttribute(TutorialConfig.DreamAttribute) == "Coming" then
			letGo() -- (it begins again: a reset in the middle of it)
		end
		coming()
	end)
	remote.OnClientEvent:Connect(function(message)
		local run = typeof(message) == "table" and phases[message.phase]
		if run then
			local ok, problem = xpcall(run, debug.traceback, message)
			if not ok then
				warn("[DreamScene] " .. tostring(message.phase) .. ": " .. tostring(problem))
				if message.phase ~= "Lifting" and message.phase ~= "Result" then
					request:FireServer(TutorialConfig.Requests.DreamNext)
				end
			end
		end
	end)
	task.spawn(coming)
end

return DreamScene
