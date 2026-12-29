--!strict
--[[
	LoadingScreen
	ReplicatedFirst

	The first thing a player sees (user 2026-12-26: "loading screen next"): the game's thumbnails full screen with a slow
	drift, a barbell that fills with red plates, empties and starts again like a loading circle (user 2026-12-26: smooth, no
	noises), and one tip at a time.

	WHAT IT COVERS. On a fresh server the player's lifter takes 12 to 13 seconds to be built and dressed (measured in
	Studio, 2026-12-23) and stays out of sight until then. The screen goes when the game has arrived AND the lifter is
	dressed and showing (MuscleWearGate's mark on the outfit) AND so is everybody near them (its mark WorldDressed; user 2026-12-28:
	"i dont want players looking at bugs while they are first joining"), after at least LeastSeconds. PLAY NOW comes up on a very
	slow join, and MostSeconds ends it whatever is missing.

	While it is up the player carries the attribute LoadingScreen = true: screens that open by themselves (Daily Rewards)
	and the menus' keys wait for it (UI/MenuKeys). Roblox's own chat and player list are away, and keys do nothing.

	STUDIO: workspace attribute SkipLoadingScreen = true leaves it out, for tests that start over and over;
	LoadingScreenHold = true keeps it up, to look at every picture.

	PERFORMANCE: at most two pictures and the bar's one exist at a time (about 25 MB while it is up); everything is destroyed when it ends.
	Display only.
]]

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("LoadingScreenConfig"))
local Bar, Words = Config.Bar, Config.Words

local player = Players.LocalPlayer
-- (read again and again: the workspace's attributes may arrive after this script has started)
local function leftOut(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("SkipLoadingScreen") == true
end
local function held(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("LoadingScreenHold") == true
end

local ATTRIBUTE = "LoadingScreen"
local SINK = "LoadingScreenKeys"
-- (ClothesConfig.FolderName's outfit carries this once MuscleWearGate has shown it on this screen)
local DRESSED = "MuscleWearShown"
local NAVY, INK = Color3.fromRGB(7, 11, 30), Color3.fromRGB(10, 10, 12)
local WHITE, YELLOW = Color3.fromRGB(248, 248, 244), Color3.fromRGB(250, 206, 36)
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

player:SetAttribute(ATTRIBUTE, true)
local startedAt = os.clock()
local random = Random.new()

-- Roblox's own chat, player list and so on: away now, back as they were.
local core: { [Enum.CoreGuiType]: boolean } = {}
for _, kind in ipairs(Enum.CoreGuiType:GetEnumItems()) do
	-- (the backpack bar stays off all game: init.client.luau)
	if kind ~= Enum.CoreGuiType.All and kind ~= Enum.CoreGuiType.Backpack then
		pcall(function()
			core[kind] = StarterGui:GetCoreGuiEnabled(kind)
			StarterGui:SetCoreGuiEnabled(kind, false)
		end)
	end
end
ContextActionService:BindActionAtPriority(SINK, function()
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 100, Enum.UserInputType.Keyboard, Enum.UserInputType.Gamepad1)

local function make(class: string, parent: Instance?, values: { [string]: any }): any
	local made = Instance.new(class)
	for name, value in pairs(values) do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

local gui = make("ScreenGui", nil, { Name = "LoadingScreen", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000000,
	ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
-- (a CanvasGroup, so the whole screen fades as one; Active: no tap reaches the game under it)
local screen = make("CanvasGroup", gui, { Name = "Screen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NAVY, BorderSizePixel = 0,
	Active = true })
-- (as wide as the screen or as high, whichever fills it: `fit`. What sticks out is cut off below, never the heads)
local pictures = make("Frame", screen, { Name = "Pictures", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
	BackgroundTransparency = 1 })

-- The dark at the bottom that the bar and the tip are read on, and a little behind the title.
local function shade(name: string, position: UDim2, size: UDim2, rotation: number, from: number, to: number)
	local dark = make("Frame", screen, { Name = name, Position = position, Size = size, BackgroundColor3 = NAVY, BorderSizePixel = 0, ZIndex = 2 })
	make("UIGradient", dark, { Rotation = rotation, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.45, if from > to then 0.2 else 0.7), NumberSequenceKeypoint.new(1, to) }) })
end
shade("Bottom", UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.45), 90, 1, 0)
shade("Top", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.26), 90, 0.35, 1)

local function words(parent: Instance, name: string, text: string, position: UDim2, size: UDim2, height: number, colour: Color3, font: Font,
	align: Enum.TextXAlignment): TextLabel
	local label = make("TextLabel", parent, { Name = name, Text = text, Position = position, Size = size, BackgroundTransparency = 1,
		TextSize = height, TextColor3 = colour, FontFace = font, TextXAlignment = align, ZIndex = 5 })
	make("UIStroke", label, { Color = INK, Thickness = math.max(2, height * 0.06), LineJoinMode = Enum.LineJoinMode.Round })
	return label
end

local LEFT, CENTRE = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center

-- Two pieces, each drawn for a 1920 x 1080 screen and scaled: the title at the top left, the bar and the tip at the bottom.
local title = make("Frame", screen, { Name = "Title", Size = UDim2.fromOffset(700, 130), BackgroundTransparency = 1, ZIndex = 5 })
words(title, "Name", Words.Title, UDim2.fromOffset(0, 0), UDim2.fromOffset(700, 76), 74, WHITE, HEAVY, LEFT)
words(title, "Sub", Words.Subtitle, UDim2.fromOffset(4, 76), UDim2.fromOffset(700, 44), 40, YELLOW, HEAVY, LEFT)
local titleScale = make("UIScale", title, {})

local foot = make("Frame", screen, { Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
	Size = UDim2.fromOffset(1500, 316), BackgroundTransparency = 1, ZIndex = 5 })
local footScale = make("UIScale", foot, {})
local barHolder = make("Frame", foot, { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(750, 116),
	Size = UDim2.fromOffset(1024, 200), BackgroundTransparency = 1, ZIndex = 5 })
-- Back to front: the bar, then every plate with the bar again over it, cut off where it goes into that plate: a right plate
-- shows its outer face (the bar sticks out in front of it), a left one its inner face.
type Side = { plates: { ImageLabel }, windows: { Frame }, bars: { ImageLabel } }
local function barPicture(parent: Instance, name: string, z: number): ImageLabel
	return make("ImageLabel", parent, { Name = name, Size = UDim2.fromOffset(Bar.Size.X, Bar.Size.Y), BackgroundTransparency = 1,
		Image = Bar.Image, ImageRectSize = Bar.Size, ZIndex = z })
end
local barImage = barPicture(barHolder, "Steel", 5)
local function side(name: string, part: any, inFront: number): Side
	local made: Side = { plates = {}, windows = {}, bars = {} }
	for index = 1, Bar.Pairs do
		local z = 30 + inFront * index * 2
		made.plates[index] = make("ImageLabel", barHolder, { Name = name .. index, Size = UDim2.fromOffset(part.size.X, part.size.Y),
			BackgroundTransparency = 1, Image = Bar.Image, ImageRectOffset = part.from, ImageRectSize = part.size,
			ImageTransparency = 1, ZIndex = z })
		local window = make("Frame", barHolder, { Name = name .. index .. "Front", BackgroundTransparency = 1, ClipsDescendants = true,
			Visible = false, ZIndex = z + 1 })
		made.windows[index], made.bars[index] = window, barPicture(window, "Steel", z + 1)
	end
	return made
end
local left, right = side("Left", Bar.Left, -1), side("Right", Bar.Right, 1)
local status = words(foot, "Status", Words.Download, UDim2.fromOffset(350, 30), UDim2.fromOffset(800, 44), 38, YELLOW, BOLD, CENTRE)
local tip = words(foot, "Tip", "", UDim2.fromOffset(0, 234), UDim2.fromOffset(1500, 44), 36, WHITE, BOLD, CENTRE)
local skip = make("TextButton", screen, { Name = "Skip", AnchorPoint = Vector2.new(1, 0), Text = Words.Skip, TextSize = 34, TextColor3 = INK,
	FontFace = HEAVY, BackgroundColor3 = YELLOW, BorderSizePixel = 0, Size = UDim2.fromOffset(260, 72), Visible = false, ZIndex = 6 })
make("UICorner", skip, { CornerRadius = UDim.new(0, 10) })
make("UIStroke", skip, { Color = INK, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local skipScale = make("UIScale", skip, {})

-- A phone gets everything bigger for its screen, or the tip would be about 11 points high; long tips then take two lines.
local function fit()
	local size = gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	local scale = math.min(size.X / 1920, size.Y / 1080)
	local small = size.Y < 520
	if small then
		scale = math.min(scale * 1.4, size.X / 1540)
	end
	-- (held upright: the bar as wide as the screen)
	if size.X < size.Y then
		scale = size.X / 1100
	end
	local cover = math.max(size.X / 16, size.Y / 9)
	pictures.Size = UDim2.fromOffset(cover * 16, cover * 9)
	titleScale.Scale, footScale.Scale, skipScale.Scale = if small then scale * 0.72 else scale, scale, scale
	local wide = math.min(1500, size.X / scale - 60)
	tip.Position, tip.Size = UDim2.fromOffset(750 - wide / 2, 226), UDim2.fromOffset(wide, if wide < 1300 then 88 else 60)
	tip.TextWrapped = true
	-- (below Roblox's own buttons, and clear of a phone's rounded corners)
	local side = math.max(48 * scale, if small then 58 else 0)
	title.Position = UDim2.fromOffset(side, math.max(64, 72 * scale))
	skip.Position = UDim2.new(1, -side, 0, math.max(64, 72 * scale))
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
gui.Parent = player:WaitForChild("PlayerGui")
fit()

local over = false

-- THE LOOP. `out`: how far a plate is from its place (1 = away and unseen, 0 = in place) at `t` seconds into it.
local LOADED = Bar.On * (Bar.Pairs - 1) + Bar.Slide + Bar.Full
local LOOP = LOADED + Bar.Off * (Bar.Pairs - 1) + Bar.SlideOff + Bar.Empty
local function outOf(index: number, t: number): number
	if t < LOADED then
		local u = math.clamp((t - (index - 1) * Bar.On) / Bar.Slide, 0, 1)
		return (1 - u) ^ 3 -- (slows down into its place)
	end
	-- (the last one on comes off first)
	local u = math.clamp((t - LOADED - (Bar.Pairs - index) * Bar.Off) / Bar.SlideOff, 0, 1)
	return u * u * u
end
local function drawBar(t: number)
	for index = 1, Bar.Pairs do
		local out = outOf(index, t)
		local slid = (index - 1) * Bar.Step + out * Bar.Travel
		-- (it fades in and out over the outer part of its way, clear of the bar's end)
		local seen = math.clamp((1 - out) / 0.35, 0, 1)
		left.plates[index].Position = UDim2.fromOffset(Bar.Left.at.X - slid, 0)
		right.plates[index].Position = UDim2.fromOffset(Bar.Right.at.X + slid, 0)
		left.plates[index].ImageTransparency, right.plates[index].ImageTransparency = 1 - seen, 1 - seen
		local leftFace, rightFace = Bar.Left.hub - slid, Bar.Right.hub + slid
		local leftWindow, rightWindow = left.windows[index], right.windows[index]
		leftWindow.Visible, rightWindow.Visible = seen > 0, seen > 0 and rightFace < Bar.Size.X
		leftWindow.Position, leftWindow.Size = UDim2.fromOffset(leftFace, 0), UDim2.fromOffset(Bar.Size.X / 2 - leftFace, Bar.Size.Y)
		rightWindow.Position, rightWindow.Size = UDim2.fromOffset(rightFace, 0), UDim2.fromOffset(math.max(0, Bar.Size.X - rightFace), Bar.Size.Y)
		left.bars[index].Position, right.bars[index].Position = UDim2.fromOffset(-leftFace, 0), UDim2.fromOffset(-rightFace, 0)
	end
end
drawBar(0)
local turning = 0
local spin = RunService.RenderStepped:Connect(function(dt: number)
	-- (a frame that took long, while the game arrives: the plates wait with it instead of jumping)
	turning = (turning + math.min(dt, 1 / 30)) % LOOP
	drawBar(turning)
end)

-- The pictures: a random first one, each drifting slowly, one fading into the next.
local order = table.clone(Config.Pictures)
random:Shuffle(order)
local function newPicture(index: number): ImageLabel
	return make("ImageLabel", pictures, { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1.08, 1.08), BackgroundTransparency = 1, Image = order[(index - 1) % #order + 1], ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 1000 - index })
end
local function drift(picture: ImageLabel)
	TweenService:Create(picture, TweenInfo.new(Config.PictureSeconds + 3, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
end
local function load(...: ImageLabel)
	local list = { ... }
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
end
pictures.ZIndex = 1
-- A picture is only made ready once it is drawn (Studio 2026-12-26: the new one was black for a moment, and the bar gone
-- between two sheets). So the coming picture already lies UNDER the one on show, which then fades away.
local firstUp = false
task.spawn(function()
	local current = newPicture(1)
	-- (the bar too, or its words stand there without it)
	load(current, barImage)
	drift(current)
	task.wait(0.2)
	firstUp = true
	local index = 1
	while not over do
		index += 1
		local coming = newPicture(index)
		local from = os.clock()
		load(coming)
		-- (a slow download: the one on show simply stays longer)
		task.wait(math.max(1, Config.PictureSeconds - (os.clock() - from)))
		if over then
			return
		end
		drift(coming)
		local old = current
		current = coming
		local fade = TweenService:Create(old, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { ImageTransparency = 1 })
		fade:Play()
		fade.Completed:Once(function()
			old:Destroy()
		end)
	end
end)

-- The tips, one after another.
task.spawn(function()
	local tips = table.clone(Config.Tips)
	random:Shuffle(tips)
	local index = 0
	local stroke = tip:FindFirstChildOfClass("UIStroke") :: UIStroke
	while not over do
		index = index % #tips + 1
		tip.Text = "TIP:  " .. tips[index]
		tip.TextTransparency, stroke.Transparency = 1, 1
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 0 }):Play()
		task.wait(Config.PictureSeconds)
	end
end)

-- Roblox's own loading picture stays until ours is there (4 seconds at most): never an empty screen between them.
task.spawn(function()
	local from = os.clock()
	while not firstUp and os.clock() - from < 4 do
		task.wait()
	end
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

-- Whether the player's lifter stands there, dressed and to be seen.
local function lifterReady(): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:GetAttribute(DRESSED) == true then
			for _, piece in ipairs(child:GetChildren()) do
				if piece:IsA("BasePart") and piece.Transparency < 1 then
					return true
				end
			end
		end
	end
	return false
end

-- Until everything is there. The bar only says "still coming", like a loading circle; it never promises how long.
local skipped = false
skip.Activated:Connect(function()
	skipped = true
end)
-- A brand-new player's game opens on their dream (server World/TutorialDream): the screen stays until its hall and their future
-- self stand there and the Gym Owner is drawn (client World/DreamScene's mark DreamDrawn), and has no way past it meanwhile (behind it is only a half-made lifter in an empty hall).
local function dreamComing(): boolean
	local dream = player:GetAttribute("TutorialDream")
	return (dream == "Coming" or (dream == "Ready" and player:GetAttribute("DreamDrawn") ~= true)) and os.clock() - startedAt < Config.DreamMostSeconds
end
while true do
	local waited = os.clock() - startedAt
	local loaded = game:IsLoaded()
	local lifter = loaded and lifterReady()
	local world = player:GetAttribute("WorldDressed") == true or waited > Config.WorldMostSeconds
	if ((lifter and world and waited >= Config.LeastSeconds) or skipped or leftOut() or waited > Config.MostSeconds) and not held() and not dreamComing() then
		break
	end
	status.Text = if lifter then Words.World elseif loaded then Words.Lifter else Words.Download
	skip.Visible = waited > Config.SkipAfter and not dreamComing()
	task.wait(0.1)
end

skip.Visible = false
over = true
player:SetAttribute(ATTRIBUTE, nil)
ContextActionService:UnbindAction(SINK)
for kind, was in pairs(core) do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(kind, was)
	end)
end
local away = TweenService:Create(screen, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
away:Play()
away.Completed:Wait()
spin:Disconnect()
gui:Destroy()
