--!strict
--[[
	CoachLesson
	Client / UI

	THE GYM OWNER EXPLAINS (user 2026-12-26: "this is a tutorial should be clarification not forcing the lifter to just do what
	you say"): a few short pages (TutorialConfig.Lessons). On each: his face, a heading, one or two sentences in his voice, the
	page's one fact in yellow, and NEXT, pressed when the player has read it. What he talks about stays bright inside a gold
	box; the rest of the screen is dimmed and takes no press meanwhile. Nothing moves on by itself.

	Used by the first day (UI/Tutorial), the first meet (Meet/FirstMeetLesson) and the chef's scene (World/ChefIntro).

	PERFORMANCE: built once, with the first lesson; one frame loop, only while a page is open.
]]

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local CoachingConfig = require(Config:WaitForChild("CoachingConfig"))
local CoachVoiceConfig = require(Config:WaitForChild("CoachVoiceConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local ProgressionConfig = require(Config:WaitForChild("ProgressionConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local PromptController = require(script.Parent:WaitForChild("PromptController"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local CoachVoice = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("CoachVoice"))
local TutorialGuide = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("TutorialGuide"))

local CoachLesson = {}

local make = UIFancy.make
local C = UIStyle.Colours
local BOX = Vector2.new(780, 214) -- (three full lines of words and NEXT under them: at 196 the button lay on the third line)
local FACE = 150
local PICTURE = 190
local TEXT_X = 176
local MARK_ROOM = 8 -- (between what is marked and its gold box)
local EDGE = 14 -- (between the box and the screen's edge)
local DIM = 0.42
local ACTION = "CoachLessonNext"
local FACE_WAIT = 60

type Page = TutorialConfig.Page
type Screen = {
	gui: ScreenGui, dims: { Frame }, mark: Frame, markEdge: UIStroke, box: Frame, scale: UIScale, head: TextLabel, text: TextLabel, fact: TextLabel,
	next: TextButton, nextLabel: TextLabel, leave: TextButton, dots: Frame, picture: ImageLabel, cards: { [string]: { card: Frame, show: () -> () } },
}
local screen: Screen? = nil
local token = 0
local open = false
local advance: (() -> ())? = nil
local tick: Sound? = nil

function CoachLesson.isOpen(): boolean
	return open
end

-- The Gym Owner's face in `view`, once his figure is dressed; `ready` is called then.
function CoachLesson.faceIn(view: ViewportFrame, ready: (() -> ())?)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(CoachingConfig.FiguresFolder, FACE_WAIT)
		local owner = folder and folder:WaitForChild(CoachingConfig.OwnerId, FACE_WAIT)
		local until_ = os.clock() + FACE_WAIT
		while owner and not TutorialGuide.isDressed(owner) and os.clock() < until_ do
			task.wait(0.5)
		end
		if owner == nil or not owner:IsA("Model") then
			return
		end
		local world = make("WorldModel", { Parent = view })
		local copy = owner:Clone()
		for _, d in ipairs(copy:GetDescendants()) do
			if d:IsA("BaseScript") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") then
				d:Destroy()
			end
		end
		copy:PivotTo(CFrame.identity)
		copy.Parent = world
		-- (a hidden screen draws nothing, so his pieces are asked for here)
		task.spawn(function()
			ContentProvider:PreloadAsync({ copy })
		end)
		local head = copy:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local camera = make("Camera", { FieldOfView = 24, Parent = view })
			view.CurrentCamera = camera
			-- (the copy's joints settle a moment later: aimed once, the picture was of his shirt, Studio 2026-12-26)
			for i = 1, 8 do
				local at = head.Position + Vector3.new(0, head.Size.Y * 0.02, 0)
				camera.CFrame = CFrame.lookAt(at + Vector3.new(0.9, 0.2, -5.2) * (head.Size.Y / 1.2), at)
				if i == 3 and ready then
					ready()
				end
				task.wait(0.15)
			end
		end
	end)
end

-- The steak's own model in `view` (or `name`'s, of KitchenModels); `near`: how far back the camera stands, in steaks.
function CoachLesson.steakIn(view: ViewportFrame, near: number?, name: string?)
	local models = ReplicatedStorage:FindFirstChild("KitchenModels")
	local source = models and models:FindFirstChild(name or "BigSteak")
	if source == nil or not source:IsA("Model") then
		return
	end
	view:ClearAllChildren()
	local copy = source:Clone()
	copy:PivotTo(CFrame.identity)
	copy.Parent = view
	local box, size = copy:GetBoundingBox()
	view.CurrentCamera = make("Camera", { FieldOfView = 30, Parent = view,
		CFrame = CFrame.lookAt(box.Position + Vector3.new(0.35, 0.75, -0.8).Unit * size.Magnitude * (near or 1.75), box.Position) })
end

-- Bars side by side in one picture (user 2026-12-26: "this little steak panel looks like just weird its just the steak on the
-- screen"). Returns the card and what makes its bars grow.
local BARS = Vector2.new(640, 262)
local TALLEST = 118
type Bar = { gain: string, name: string, share: number, model: string?, colour: Color3? } -- (`share`: of the tallest)
local BAR_COLOURS = { Color3.fromRGB(150, 158, 190), Color3.fromRGB(96, 206, 84), Color3.fromRGB(255, 176, 40) }
local function barCard(box: Frame, name: string, title: string, list: { Bar }): (Frame, () -> ())
	local card = make("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -16), Size = UDim2.fromOffset(BARS.X, BARS.Y),
		BackgroundColor3 = C.navy, BorderSizePixel = 0, Visible = false, ZIndex = 6, Parent = box })
	UIFancy.corner(card, UDim.new(0, 24))
	UIFancy.outline(card, 4)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 172, 210)), Parent = card })
	local head = UIFancy.words(card, "Head", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 30), 24, 2.5, C.yellow)
	head.Text, head.ZIndex = title, 7
	local width, floor = BARS.X / #list, BARS.Y - 64
	local bars: { { bar: Frame, tall: number } } = {}
	local views: { { view: ViewportFrame, model: string } } = {}
	for i, one in ipairs(list) do
		local tall = math.max(6, TALLEST * one.share)
		local middle = width * (i - 0.5)
		local colour = one.colour or BAR_COLOURS[i]
		local bar = make("Frame", { Name = "Bar" .. i, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(middle, floor), Size = UDim2.fromOffset(92, tall),
			BackgroundColor3 = colour, BorderSizePixel = 0, ZIndex = 7, Parent = card })
		UIFancy.corner(bar, UDim.new(0, 8))
		UIFancy.outline(bar, 2.5)
		local gain = UIFancy.words(bar, "Gain", UDim2.new(0.5, -90, 0, -36), UDim2.fromOffset(180, 34), if i == 1 then 24 else 30, 3, if i == 1 then UIFancy.White else colour)
		gain.Text, gain.ZIndex = one.gain, 8
		local inBar = #list > 3 -- (four bars: the picture stands in its bar, so the name has the whole width)
		local left = if one.model and not inBar then 62 else 0 -- (its picture)
		local label = UIFancy.words(card, "Count" .. i, UDim2.fromOffset(middle - width / 2 + 6 + left, floor + 10), UDim2.fromOffset(width - 12 - left, 44), 20, 2.5)
		label.Text, label.ZIndex = one.name, 7
		if one.model then
			label.TextXAlignment = if inBar then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			table.insert(views, { model = one.model, view = make("ViewportFrame", { Name = "Food" .. i, BackgroundTransparency = 1, Position = if inBar then UDim2.fromOffset(middle - 31, floor - 57) else UDim2.fromOffset(middle - width / 2 + 4, floor + 4),
				Size = UDim2.fromOffset(62, 54), Ambient = Color3.fromRGB(190, 190, 190), LightColor = UIFancy.White, LightDirection = Vector3.new(-0.5, -1, -0.4), ZIndex = if inBar then 8 else 7, Parent = card }) })
		end
		bars[i] = { bar = bar, tall = tall }
	end
	make("Frame", { Name = "Floor", Position = UDim2.fromOffset(24, floor), Size = UDim2.fromOffset(BARS.X - 48, 4), BackgroundColor3 = UIFancy.White, BackgroundTransparency = 0.4,
		BorderSizePixel = 0, ZIndex = 7, Parent = card })
	return card, function()
		for _, one in ipairs(views) do
			if one.view:FindFirstChildWhichIsA("Model") == nil then
				CoachLesson.steakIn(one.view, 1.2, one.model)
			end
		end
		for i, one in ipairs(bars) do
			one.bar.Size = UDim2.fromOffset(92, 6)
			TweenService:Create(one.bar, TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.25 + 0.3 * (i - 1)), { Size = UDim2.fromOffset(92, one.tall) }):Play()
		end
	end
end

-- What meet meals do: nothing, the free plate and the most.
local function mealBars(): { Bar }
	local free, most = KitchenConfig.boostPercent(TutorialConfig.FreeMeals, "Meal"), KitchenConfig.boostPercent(KitchenConfig.MaxSteaksPerCook, "Meal")
	return {
		{ gain = "NORMAL", name = "NO MEET MEAL", share = 0 },
		{ gain = KitchenConfig.percentText(free), name = string.format("%d MEET MEALS", TutorialConfig.FreeMeals), share = free / most, model = "MeetMeal" },
		{ gain = KitchenConfig.percentText(most), name = string.format("%d MEET MEALS", KitchenConfig.MaxSteaksPerCook), share = 1, model = "MeetMeal" },
	}
end
-- What a full day gives beside a day at the racks: with the free steaks, at meets, and at meets with the free plate (ProgressionConfig.DailyTraining.RackGain).
local function meetBars(): { Bar }
	local days = ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay / ProgressionConfig.DailyTraining.RackGain
	local fed = days * (1 + KitchenConfig.boostPercent(TutorialConfig.FreeMeals, "Meal") / 100)
	local steaks = 1 + KitchenConfig.boostPercent(TutorialConfig.FreeSteaks) / 100
	return {
		{ gain = "x1", name = "RACKS", share = 1 / fed },
		{ gain = string.format("x%.1f", steaks), name = string.format("RACKS + %d STEAKS", TutorialConfig.FreeSteaks), share = steaks / fed, model = "BigSteak", colour = Color3.fromRGB(255, 140, 90) },
		{ gain = string.format("x%.1f", days), name = "MEETS", share = days / fed, colour = BAR_COLOURS[2] },
		{ gain = string.format("x%.1f", fed), name = string.format("MEETS + %d MEALS", TutorialConfig.FreeMeals), share = 1, model = "MeetMeal", colour = BAR_COLOURS[3] },
	}
end

-- The two foods side by side: what each is for, when to eat it, what it gives. Returns the card and what fills its pictures.
local FOODS = {
	{ model = "BigSteak", name = "STEAK", use = "FOR RACK TRAINING", when = "EAT IT, THEN TRAIN AT A RACK", gives = "COMPETITION NUMBER AND TECHNIQUE GO UP FASTER", colour = Color3.fromRGB(255, 140, 90) },
	{ model = "MeetMeal", name = "MEET MEAL", use = "FOR MEETS", when = "EAT IT, THEN COMPETE", gives = "GOOD LIFTS RAISE YOUR COMPETITION NUMBER AND TECHNIQUE MORE", colour = Color3.fromRGB(110, 190, 255) },
}
local function foodCard(box: Frame): (Frame, () -> ())
	local card = make("Frame", { Name = "Foods", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -16), Size = UDim2.fromOffset(BOX.X - 40, BARS.Y),
		BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = box })
	local wide = (BOX.X - 40 - 20) / 2
	local views: { { view: ViewportFrame, model: string } } = {}
	for i, food in ipairs(FOODS) do
		local half = make("Frame", { Name = food.model, Position = UDim2.fromOffset((i - 1) * (wide + 20), 0), Size = UDim2.new(0, wide, 1, 0), BackgroundColor3 = C.navy,
			BorderSizePixel = 0, ZIndex = 6, Parent = card })
		UIFancy.corner(half, UDim.new(0, 24))
		UIFancy.outline(half, 4)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 172, 210)), Parent = half })
		local function line(name: string, y: number, tall: number, size: number, colour: Color3, words: string)
			local label = UIFancy.words(half, name, UDim2.fromOffset(6, y), UDim2.new(1, -12, 0, tall), size, 2.5, colour)
			label.Text, label.ZIndex = words, 8
		end
		line("Name", 8, 32, 28, UIFancy.White, food.name)
		views[i] = { model = food.model, view = make("ViewportFrame", { Name = "View", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 38),
			Size = UDim2.fromOffset(160, 98), Ambient = Color3.fromRGB(190, 190, 190), LightColor = UIFancy.White, LightDirection = Vector3.new(-0.5, -1, -0.4), ZIndex = 7, Parent = half }) }
		line("Use", 136, 34, 30, food.colour, food.use)
		line("When", 172, 24, 19, UIFancy.White, food.when)
		line("Gives", 198, 52, 19, food.colour, food.gives)
	end
	return card, function()
		for _, one in ipairs(views) do
			if one.view:FindFirstChildWhichIsA("Model") == nil then
				CoachLesson.steakIn(one.view, 1.2, one.model)
			end
		end
	end
end

local function build(): Screen
	local gui = make("ScreenGui", { Name = "CoachLesson", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 210, Enabled = false }) -- (over an open full menu, UIScreen)
	gui:SetAttribute("StaysInScenes", true)
	local dims: { Frame } = {}
	for i = 1, 4 do
		dims[i] = make("Frame", { Name = "Dim" .. i, BackgroundColor3 = C.navyDeep, BackgroundTransparency = DIM, BorderSizePixel = 0, Active = true,
			Parent = gui })
	end
	-- (what is marked is only looked at: a clear cover takes the presses)
	local mark = make("Frame", { Name = "Mark", BackgroundTransparency = 1, Active = true, ZIndex = 2, Parent = gui })
	UIFancy.corner(mark, UDim.new(0, 14))
	local markEdge = UIFancy.outline(mark, 5, C.yellow)

	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(BOX.X, BOX.Y), BackgroundColor3 = C.navy,
		BorderSizePixel = 0, Active = true, ZIndex = 5, Parent = gui })
	UIFancy.corner(box, UDim.new(0, 24))
	UIFancy.outline(box, 4)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 172, 210)), Parent = box })
	local scale = make("UIScale", { Parent = box })
	local face = make("Frame", { Name = "Face", Position = UDim2.fromOffset(12, (BOX.Y - FACE) / 2), Size = UDim2.fromOffset(FACE, FACE),
		BackgroundColor3 = Color3.fromRGB(70, 110, 190), BorderSizePixel = 0, ZIndex = 6, Parent = box })
	UIFancy.corner(face, UDim.new(0.5, 0))
	UIFancy.outline(face, 5, C.yellow)
	local view = make("ViewportFrame", { Name = "View", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(170, 170, 170),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.6, -1, 0.5), ZIndex = 7, Parent = face })
	UIFancy.corner(view, UDim.new(0.5, 0))
	CoachLesson.faceIn(view)

	local head = UIFancy.words(box, "Head", UDim2.fromOffset(TEXT_X, 12), UDim2.fromOffset(BOX.X - TEXT_X - 20, 36), 30, 3, C.yellow)
	head.TextXAlignment, head.TextWrapped, head.ZIndex = Enum.TextXAlignment.Left, false, 6
	local text = make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Position = UDim2.fromOffset(TEXT_X, 50), Size = UDim2.fromOffset(BOX.X - TEXT_X - 24, 88),
		FontFace = UIFancy.BodyFont, TextColor3 = UIFancy.White, TextSize = 24, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextScaled = true, Text = "", ZIndex = 6, Parent = box })
	make("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 16, Parent = text }) -- (a long page draws a little smaller, never cut)
	local fact = UIFancy.words(box, "Fact", UDim2.fromOffset(TEXT_X, BOX.Y - 52), UDim2.fromOffset(BOX.X - TEXT_X - 186, 36), 21, 2.5, C.yellow)
	fact.TextXAlignment, fact.TextScaled, fact.ZIndex = Enum.TextXAlignment.Left, true, 6
	make("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 12, Parent = fact })
	local nextButton, _, nextLabel = UIFancy.button(box, "Next", TutorialConfig.Words.Next, UDim2.fromOffset(BOX.X - 164, BOX.Y - 60), UDim2.fromOffset(148, 48),
		Color3.fromRGB(126, 226, 92), Color3.fromRGB(54, 158, 52), 26, function()
			if advance then
				advance()
			end
		end)
	nextButton.ZIndex = 8
	-- (only on a page that offers something: no thanks)
	local leaveButton = UIStyle.cornerX(box, function()
		CoachVoice.stop()
		CoachLesson.close()
	end)
	leaveButton.Visible = false
	local dots = make("Frame", { Name = "Dots", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BOX.X - 20, 24),
		Size = UDim2.fromOffset(140, 10), ZIndex = 6, Parent = box })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = dots })
	local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -10),
		Size = UDim2.fromOffset(PICTURE, PICTURE), ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 6, Parent = box })
	-- (what a page's `picture` can name besides an icon)
	local cards: { [string]: { card: Frame, show: () -> () } } = {}
	local function add(id: string, card: Frame, show: () -> ())
		cards[id] = { card = card, show = show }
	end
	add("Foods", foodCard(box))
	add("Meals", barCard(box, "Meals", "NUMBER AND TECHNIQUE YOU GAIN AT MEETS", mealBars()))
	add("Meets", barCard(box, "Meets", "COMPETITION NUMBER YOU CAN GAIN IN A DAY", meetBars()))
	tick = make("Sound", { Name = "Page", SoundId = GearStatsConfig.Sounds.Tick, Volume = 0.35, Parent = gui })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { gui = gui, dims = dims, mark = mark, markEdge = markEdge, box = box, scale = scale, head = head, text = text, fact = fact, next = nextButton,
		nextLabel = nextLabel, leave = leaveButton, dots = dots, picture = picture, cards = cards }
end

local function isShown(object: GuiObject): boolean
	local at: Instance? = object
	while at and at:IsA("GuiObject") do
		if not at.Visible then
			return false
		end
		at = at.Parent
	end
	return at ~= nil and (not at:IsA("ScreenGui") or at.Enabled)
end

-- Where the marked pieces ("Screen/Part+Part") are on the glass now: the corner and the size round all of them, or nil.
local function markedArea(where: string, own: ScreenGui): (Vector2?, Vector2?)
	local names = string.split(where, "/")
	local gui = Players.LocalPlayer.PlayerGui:FindFirstChild(names[1])
	if gui == nil then
		return nil, nil
	end
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, name in ipairs(string.split(names[2], "+")) do
		-- (two screens' worth may share a name, one of them folded away)
		for _, part in ipairs(gui:QueryDescendants("#" .. name)) do
			if part:IsA("GuiObject") and isShown(part) and part.AbsoluteSize.X > 1 then
				local at = part.AbsolutePosition - own.AbsolutePosition
				low, high = low:Min(at), high:Max(at + part.AbsoluteSize)
				break
			end
		end
	end
	if high.X < low.X then
		return nil, nil
	end
	local size = own.AbsoluteSize
	low = (low - Vector2.one * MARK_ROOM):Max(Vector2.one * 4)
	high = (high + Vector2.one * MARK_ROOM):Min(size - Vector2.one * 4)
	return low, high - low
end

local function scaleFor(size: Vector2): number
	local wanted = if size.Y < 520 then 0.66 else math.clamp(size.Y / 900, 0.8, 1.2)
	return math.min(wanted, (size.X - 2 * EDGE) / BOX.X)
end

-- The box's middle: the bottom of the screen, or wherever it covers the least of what is marked.
local function boxSpot(size: Vector2, box: Vector2, low: Vector2?, marked: Vector2?): Vector2
	local x = size.X / 2
	local bottom = Vector2.new(x, size.Y - EDGE - box.Y / 2)
	if low == nil or marked == nil then
		return bottom
	end
	local high = low + marked
	local spots = { bottom, Vector2.new(x, EDGE + box.Y / 2),
		Vector2.new(x, math.min(high.Y + EDGE + box.Y / 2, bottom.Y)), Vector2.new(x, math.max(low.Y - EDGE - box.Y / 2, EDGE + box.Y / 2)) }
	for _, side in ipairs({ low.X - EDGE - box.X / 2, high.X + EDGE + box.X / 2 }) do
		table.insert(spots, Vector2.new(math.clamp(side, EDGE + box.X / 2, size.X - EDGE - box.X / 2), math.clamp(low.Y + marked.Y / 2, EDGE + box.Y / 2, bottom.Y)))
	end
	local best, least = bottom, math.huge
	for _, spot in ipairs(spots) do
		local a, b = spot - box / 2, spot + box / 2
		local over = math.max(0, math.min(b.X, high.X) - math.max(a.X, low.X)) * math.max(0, math.min(b.Y, high.Y) - math.max(a.Y, low.Y))
		if over < least - 1 then
			best, least = spot, over
		end
	end
	return best
end

local function close()
	open = false
	PromptController.hide("CoachLesson", false)
	advance = nil
	ContextActionService:UnbindAction(ACTION)
	if screen then
		screen.gui.Enabled = false
	end
end

-- The box made ahead, his face loading in it: made with the first page, its circle stood empty for two pages (Studio
-- 2026-12-26). Called as the tutorial starts.
function CoachLesson.prepare()
	screen = screen or build()
end

-- What was not read to its end is told to whoever asked for it (`cut`), so that it is told again: nothing of the tutorial is
-- lost by accident (user 2026-12-28).
local waiting: { () -> () } = {}
local cutNow: (() -> ())? = nil
local cuts: { () -> () } = {}

-- Ends the lesson where it is, without its `done`.
function CoachLesson.close()
	token += 1
	if open then
		close()
	end
	local unread = cuts
	if cutNow then
		table.insert(unread, 1, cutNow)
	end
	cutNow, cuts = nil, {}
	table.clear(waiting)
	for _, cut in ipairs(unread) do
		cut()
	end
end

-- Tells `pages`, one after another; `done` once the last is read. `clear`: nothing is dimmed and nothing held off (the
-- player may walk, or a scene has the picture). `onPage` hears each page as it opens. `cut`: it was closed before its end.
-- A lesson asked for while another is open waits for it.
function CoachLesson.play(pages: { Page }, done: (() -> ())?, clear: boolean?, onPage: ((page: Page) -> ())?, cut: (() -> ())?)
	if open then
		table.insert(cuts, cut or function() end)
		table.insert(waiting, function()
			table.remove(cuts, 1)
			CoachLesson.play(pages, done, clear, onPage, cut)
		end)
		return
	end
	cutNow = cut
	token += 1
	local mine = token
	local s = screen or build()
	screen = s
	open = true
	PromptController.hide("CoachLesson", true) -- (E opened the chef's talk under his page, Studio 2027-01-01)
	local index = 0
	local page: Page = pages[1]
	local openedAt = 0
	for _, dot in ipairs(s.dots:GetChildren()) do
		if dot:IsA("Frame") then
			dot:Destroy()
		end
	end
	local marks: { Frame } = {}
	for i = 1, #pages do
		if #pages > 1 then
			local dot = make("Frame", { Name = "Dot" .. i, LayoutOrder = i, Size = UDim2.fromOffset(18, 8), BorderSizePixel = 0, ZIndex = 6, Parent = s.dots })
			UIFancy.corner(dot, UDim.new(1, 0))
			marks[i] = dot
		end
	end

	local loop: RBXScriptConnection
	local function turn()
		index += 1
		if index > #pages then
			loop:Disconnect()
			close()
			cutNow = nil
			if done then
				done()
			end
			local after = if open then nil else table.remove(waiting, 1)
			if after then
				after()
			end
			return
		end
		page = pages[index]
		openedAt = os.clock()
		local line = if page.says then CoachVoiceConfig.Lines.Owner[page.says] else nil
		s.text.Size = UDim2.fromOffset(BOX.X - TEXT_X - 24, if page.fact then 80 else 104) -- (room for a fourth line where no fact stands under it)
		s.head.Text, s.text.Text = page.head, if line then line.text else page.text
		s.fact.Text = page.fact or ""
		local shown = s.cards[page.picture or ""]
		for _, one in pairs(s.cards) do
			one.card.Visible = one == shown
		end
		s.picture.Visible = page.picture ~= nil and shown == nil
		if shown then
			shown.show()
		elseif page.picture then
			s.picture.Image = (BattlePassConfig.Icons :: any)[page.picture]
		end
		s.leave.Visible = page.leave == true
		s.nextLabel.Text = page.button or TutorialConfig.Words.Next
		for i, dot in ipairs(marks) do
			dot.BackgroundColor3 = if i <= index then C.yellow else C.empty
		end
		if line then
			CoachVoice.say(CoachingConfig.OwnerId, page.says :: string)
		end
		if tick then
			SoundService:PlayLocalSound(tick)
		end
		if onPage then
			onPage(page)
		end
	end
	local function draw()
		if mine ~= token then
			loop:Disconnect()
			return
		end
		local size = s.gui.AbsoluteSize
		if size.X < 1 then
			return
		end
		local low, marked = nil :: Vector2?, nil :: Vector2?
		if page.mark then
			low, marked = markedArea(page.mark, s.gui)
		end
		local a = low or Vector2.new(size.X / 2, size.Y)
		local m = marked or Vector2.zero
		-- (whole pixels: between two halves of one a bright line ran across the whole screen)
		local b = Vector2.new(math.ceil(a.X + m.X), math.ceil(a.Y + m.Y))
		a = Vector2.new(math.floor(a.X), math.floor(a.Y))
		m = b - a
		-- (above, below, left and right of what is marked; a little past the glass, for a phone's rounded corners)
		local areas = { { Vector2.new(-10, -10), Vector2.new(size.X + 20, a.Y + 10) }, { Vector2.new(-10, b.Y), Vector2.new(size.X + 20, size.Y - b.Y + 10) },
			{ Vector2.new(-10, a.Y), Vector2.new(a.X + 10, m.Y) }, { Vector2.new(b.X, a.Y), Vector2.new(size.X - b.X + 10, m.Y) } }
		for i, dim in ipairs(s.dims) do
			dim.Visible = not clear
			dim.Position, dim.Size = UDim2.fromOffset(areas[i][1].X, areas[i][1].Y), UDim2.fromOffset(areas[i][2].X, areas[i][2].Y)
		end
		s.mark.Visible = marked ~= nil
		s.mark.Position, s.mark.Size = UDim2.fromOffset(a.X, a.Y), UDim2.fromOffset(m.X, m.Y)
		s.markEdge.Thickness = 5 + math.sin(os.clock() * 5) * 1.5
		local pop = TweenService:GetValue(math.clamp((os.clock() - openedAt) / 0.28, 0, 1), Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local scale = scaleFor(size)
		s.scale.Scale = scale * (0.92 + 0.08 * pop)
		local spot = boxSpot(size, BOX * scale, low, marked)
		s.box.Position = UDim2.fromOffset(spot.X, spot.Y)
	end
	loop = RunService.RenderStepped:Connect(draw)
	advance = function()
		-- (a double click never skips a page unread)
		if mine == token and os.clock() - openedAt > 0.6 then
			turn()
		end
	end
	-- Enter turns the page too; while the screen is dimmed no other key does anything behind it.
	ContextActionService:UnbindAction(ACTION)
	local keys: { any } = { Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.ButtonA }
	if not clear then
		for _, key in ipairs({ "Space", "One", "Two", "Three", "KeypadOne", "KeypadTwo", "KeypadThree", "C", "Y", "T", "M", "B", "R", "P", "E" }) do
			table.insert(keys, (Enum.KeyCode :: any)[key])
		end
	end
	table.insert(keys, Enum.KeyCode.ButtonB)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state: Enum.UserInputState, input: InputObject)
		local key = input.KeyCode
		if state == Enum.UserInputState.Begin and advance and (key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or key == Enum.KeyCode.ButtonA) then
			advance()
		elseif key == Enum.KeyCode.ButtonB then
			if page.leave ~= true then
				return Enum.ContextActionResult.Pass
			elseif state == Enum.UserInputState.Begin then
				CoachVoice.stop()
				CoachLesson.close()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 5000, table.unpack(keys))
	turn()
	draw()
	s.gui.Enabled = true
end

-- Everything of it gone (the first day is over).
function CoachLesson.clear()
	CoachLesson.close()
	if screen then
		screen.gui:Destroy()
		screen = nil
	end
end

return CoachLesson
