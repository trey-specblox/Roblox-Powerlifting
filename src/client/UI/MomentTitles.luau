--!strict
--[[
	MomentTitles
	Client / UI

	The words of a big moment (UI/BigMoment), EACH IN ITS OWN HAND (user 2026-12-30, on one lettering for all of them: "Now it all just
	looks the same, like add sum style to it, u dont need to use the same font"). No tile, no strips, no picture: the lifter is the
	picture, the words belong to what was won or bought.

		Senpu      a wet brush: an orange stroke dries across the screen and the name is written on it
		Wukong     a comic's yell: letters fly at the glass, focus lines round them
		Ryo        black, one white cut, and the name lies in two halves that slide together
		Brunhild   a royal name: letters rise one by one between two gold lines
		Premium    gold foil: stamped in once, and a light runs over it
		Titan      empty letters that fill with fuel from the bottom
		Mythic     so big it stands in the gym BEHIND the lifter
		Luck       a number that counts up, bigger with every step
		SkipSpin, ExtraPan, StrongmanAlert   the small passes: spun in, tossed in a pan, an alarm

		MomentTitles.show(style, context) -> leave      `leave` yields until it is off the screen (a third of a second)

	PERFORMANCE: at most about 60 flat frames and labels while it is on.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local make = UIFancy.make

local MomentTitles = {}

export type Context = {
	stage: Frame,
	wide: number,
	high: number,
	side: number, -- (kept clear at both ends: a phone's camera hole and round corners)
	word: string,
	name: string, -- the line under it
	colour: Color3,
	tick: (index: number) -> (), -- a letter lands
	slam: () -> (), -- the whole of it is there
	character: Model?,
}
type Leave = () -> ()

local rgb = Color3.fromRGB
local WHITE, INK, GOLD = rgb(250, 250, 250), rgb(10, 10, 12), rgb(240, 186, 58)
local E, D = Enum.EasingStyle, Enum.EasingDirection

local function face(family: string, weight: Enum.FontWeight?, italic: boolean?): Font
	return Font.new("rbxasset://fonts/families/" .. family .. ".json", weight or Enum.FontWeight.Regular, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

local function mix(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, way: Enum.EasingDirection?): Tween
	local made = TweenService:Create(target, TweenInfo.new(seconds, style or E.Quart, way or D.Out), goal)
	made:Play()
	return made
end

local function box(parent: Instance, name: string, x: number, y: number, w: number, h: number, colour: Color3?, z: number?): Frame
	return make("Frame", { Name = name, BackgroundColor3 = colour or WHITE, BackgroundTransparency = if colour then 0 else 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = z or 5, Parent = parent })
end

local function label(parent: Instance, name: string, text: string, font: Font, size: number, colour: Color3, x: number, y: number, w: number, h: number, z: number?): TextLabel
	return make("TextLabel", { Name = name, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		FontFace = font, TextSize = size, TextColor3 = colour, Text = text, TextWrapped = false, ZIndex = z or 10, Parent = parent })
end

local function widthOf(text: string, font: Font, size: number): number
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font, params.Size, params.Width = text, font, math.min(size, 100), 10000
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	return if ok then bounds.X * size / math.min(size, 100) else #text * size * 0.6
end

-- (TextSize stops at 100: bigger words are drawn at 100 and grown)
local BIGGEST = 100

type Letter = { box: Frame, scale: UIScale, at: Vector2 }
-- The word letter by letter round the middle `x`, `y`; no wider than `most`. `gap` = extra room between letters (of the size).
local function letters(context: Context, font: Font, size: number, most: number, x: number, y: number, gap: number, draw: (Frame, string, number, number) -> ()): ({ Letter }, number, number)
	local widths, total = {}, 0
	for i = 1, #context.word do
		local ch = string.sub(context.word, i, i)
		widths[i] = if ch == " " then size * 0.32 else widthOf(ch, font, size)
		total += widths[i] + (if i < #context.word then gap * size else 0)
	end
	local fit = math.min(1, most / total)
	size, total = size * fit, total * fit
	local made: { Letter } = {}
	local left = x - total / 2
	for i = 1, #context.word do
		local ch = string.sub(context.word, i, i)
		local w = widths[i] * fit
		if ch ~= " " then
			local holder = box(context.stage, "Letter" .. i, left + w / 2, y, w, size, nil, 10)
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			draw(holder, ch, w, size)
			local scale = make("UIScale", { Scale = 1, Parent = holder })
			table.insert(made, { box = holder, scale = scale, at = Vector2.new(left + w / 2, y) })
		end
		left += w + gap * size
	end
	return made, total, size
end

-- One character filling its holder, whatever its size (drawn at 100 and grown).
local function glyph(holder: Instance, ch: string, font: Font, size: number, colour: Color3, dx: number, dy: number, z: number): TextLabel
	local text = label(holder, "Glyph", ch, font, math.min(size, BIGGEST), colour, 0, 0, 400, 400, z)
	text.Position = UDim2.new(0.5, dx, 0.5, dy)
	if size > BIGGEST then
		make("UIScale", { Scale = size / BIGGEST, Parent = text })
	end
	return text
end

local function whole(parent: Instance, text: string, font: Font, size: number, colour: Color3, x: number, y: number, z: number): (TextLabel, UIScale)
	local made = label(parent, "Word", text, font, math.min(size, BIGGEST), colour, x, y, 2000, 300, z)
	local scale = make("UIScale", { Scale = math.max(size / BIGGEST, 1), Parent = made })
	return made, scale
end

-- The line under the word: small, in the style's own hand, always at the same height: the middle of the scene's black bar.
local function under(context: Context, font: Font, size: number, colour: Color3, back: Color3?): TextLabel
	local y = context.high * 0.957
	if context.side > 0 then
		size *= 1.25 -- (a phone)
	end
	local w = widthOf(context.name, font, size)
	local most = context.wide - 2 * context.side - 80
	local fit = math.min(size, size * most / w)
	if back then
		local plate = box(context.stage, "Under", context.wide / 2, y, w * fit / size + 44, fit * 1.5, back, 9)
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	local text = label(context.stage, "Name", context.name, font, fit, colour, context.wide / 2, y, most, fit * 1.6, 12)
	if not back then
		make("UIStroke", { Color = INK, Thickness = 2.5, Transparency = 0.15, Parent = text })
	end
	return text
end

local function fadeAll(stage: Frame, seconds: number)
	for _, d in ipairs(stage:GetDescendants()) do
		if d:IsA("TextLabel") then
			tween(d, seconds, { TextTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, seconds, { Transparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, seconds, { BackgroundTransparency = 1 })
		end
	end
	task.wait(seconds)
end

local STYLES: { [string]: (Context) -> Leave } = {}

-- A wet brush
function STYLES.Senpu(c: Context): Leave
	local font = face("PermanentMarker")
	local size, y = 150, c.high * 0.74
	local w = widthOf(c.word, font, size)
	local fit = math.min(1, (c.wide - 2 * c.side - 200) / w)
	size, w = size * fit, w * fit
	local random = Random.new(5)
	local slats = {}
	local COUNT, tall = 11, size * 1.25
	for i = 1, COUNT do
		local edge = math.abs((i - 0.5) / COUNT * 2 - 1)
		local from = c.wide / 2 - w / 2 - 70 + random:NextNumber(-26, 34) + 40 * edge
		local long = w + 140 + random:NextNumber(-20, 90) - 110 * edge
		local slat = box(c.stage, "Stroke" .. i, from, y - tall / 2 + (i - 1) * tall / COUNT, 0, tall / COUNT + (if i % 4 == 0 then -2 else 1), if i == 1 or i == COUNT then rgb(214, 84, 10) else c.colour, 6)
		tween(slat, 0.30 + random:NextNumber(0, 0.14), { Size = UDim2.fromOffset(long, slat.Size.Y.Offset) }, E.Quad)
		table.insert(slats, slat)
	end
	c.slam()
	task.wait(0.16)
	local clip = box(c.stage, "Written", c.wide / 2 - w / 2 - 20, y - tall / 2 - 20, 0, tall + 40, nil, 10)
	clip.ClipsDescendants = true
	whole(clip, c.word, font, size, INK, w / 2 + 20, tall / 2 + 20, 11)
	tween(clip, 0.55, { Size = UDim2.fromOffset(w + 60, tall + 40) }, E.Sine, D.InOut)
	for i = 1, 4 do
		c.tick(i)
		task.wait(0.13)
	end
	under(c, font, 34, WHITE)
	return function()
		for i, slat in ipairs(slats) do
			local right = slat.Position.X.Offset + slat.Size.X.Offset
			tween(slat, 0.22 + 0.01 * i, { Position = UDim2.fromOffset(right, slat.Position.Y.Offset), Size = UDim2.fromOffset(0, slat.Size.Y.Offset) }, E.Quad, D.In)
		end
		clip:Destroy()
		task.wait(0.34)
	end
end

-- A comic's yell
function STYLES.Wukong(c: Context): Leave
	local font = face("Bangers")
	local y = c.high * 0.76
	local middle = Vector2.new(c.wide / 2, c.high * 0.45)
	local lines = {}
	local random = Random.new(3)
	for i = 1, 30 do
		local a = i / 30 * math.pi * 2 + random:NextNumber(-0.06, 0.06)
		local way = Vector2.new(math.cos(a), math.sin(a))
		local far = c.wide * 0.62
		local long = random:NextNumber(150, 330)
		local at = middle + way * (far - long * 0.1)
		local line = box(c.stage, "Focus", at.X, at.Y, long, random:NextNumber(4, 13), if i % 3 == 0 then c.colour else INK, 4)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = math.deg(a)
		table.insert(lines, line)
	end
	local flick = task.spawn(function()
		while true do
			task.wait(0.09)
			for _, line in ipairs(lines) do
				line.Visible = random:NextNumber() < 0.7
			end
		end
	end)
	local made, _, size = letters(c, font, 210, c.wide - 2 * c.side - 160, c.wide / 2, y, 0.02, function(holder, ch, _, high)
		glyph(holder, ch, font, high, rgb(150, 14, 22), 9, 10, 10)
		local front = glyph(holder, ch, font, high, c.colour, 0, 0, 11)
		make("UIStroke", { Color = INK, Thickness = 4, Parent = front })
	end)
	for _, one in ipairs(made) do
		one.box.Visible = false
	end
	for i, one in ipairs(made) do
		one.box.Visible = true
		one.scale.Scale = 5
		one.box.Rotation = if i % 2 == 0 then 5 else -5
		one.box.Position = UDim2.fromOffset(one.at.X, one.at.Y + (if i % 2 == 0 then -10 else 8))
		tween(one.scale, 0.12, { Scale = 1 }, E.Quad, D.In)
		c.tick(i)
		task.wait(0.045)
	end
	task.wait(0.1)
	c.slam()
	under(c, font, 40, WHITE)
	local shakes = RunService.RenderStepped:Connect(function()
		for i, one in ipairs(made) do
			one.box.Position = UDim2.fromOffset(one.at.X + math.sin(os.clock() * 47 + i * 2) * 2.2, one.at.Y + (if i % 2 == 0 then -10 else 8) + math.cos(os.clock() * 53 + i) * 2.2)
		end
	end)
	return function()
		task.cancel(flick)
		shakes:Disconnect()
		for _, one in ipairs(made) do
			local out = (one.at - middle).Unit * c.wide
			tween(one.box, 0.28, { Position = UDim2.fromOffset(one.at.X + out.X, one.at.Y + out.Y) }, E.Quad, D.In)
		end
		for _, line in ipairs(lines) do
			line:Destroy()
		end
		task.wait(0.28)
	end
end

-- One cut
function STYLES.Ryo(c: Context): Leave
	local font = face("GrenzeGotisch", Enum.FontWeight.Bold)
	local y = c.high * 0.73
	local size = 230
	local w = widthOf(c.word, font, size)
	local fit = math.min(1, (c.wide - 2 * c.side - 180) / w)
	size, w = size * fit, w * fit
	local tall = size * 1.1
	local halves = {}
	for i, shift in ipairs({ -150, 150 }) do
		local clip = box(c.stage, "Half" .. i, c.wide / 2 - w / 2 - 60 + shift, if i == 1 then y - tall / 2 else y, w + 120, tall / 2, nil, 10)
		clip.ClipsDescendants = true
		whole(clip, c.word, font, size, INK, w / 2 + 64, (if i == 1 then tall / 2 else 0) + 5, 10)
		whole(clip, c.word, font, size, WHITE, w / 2 + 60, if i == 1 then tall / 2 else 0, 11)
		clip.Visible = false
		table.insert(halves, clip)
	end
	local cut = box(c.stage, "Cut", -40, y, 0, 5, WHITE, 14)
	tween(cut, 0.10, { Size = UDim2.fromOffset(c.wide + 80, 5) }, E.Linear)
	c.tick(1)
	task.wait(0.11)
	c.slam()
	for i, clip in ipairs(halves) do
		clip.Visible = true
		tween(clip, 0.42, { Position = UDim2.fromOffset(c.wide / 2 - w / 2 - 60 + (if i == 1 then -3 else 3), clip.Position.Y.Offset) }, E.Quint)
	end
	tween(cut, 0.5, { Size = UDim2.fromOffset(c.wide + 80, 0), Position = UDim2.fromOffset(-40, y + 2) }, E.Quad)
	task.wait(0.3)
	under(c, face("GrenzeGotisch", Enum.FontWeight.Medium), 40, rgb(190, 200, 255))
	return function()
		c.tick(1)
		for i, clip in ipairs(halves) do
			tween(clip, 0.32, { Position = UDim2.fromOffset(clip.Position.X.Offset + (if i == 1 then -c.wide else c.wide), clip.Position.Y.Offset) }, E.Quad, D.In)
		end
		task.wait(0.32)
	end
end

-- A royal name
function STYLES.Brunhild(c: Context): Leave
	local font = face("RomanAntique")
	local y = c.high * 0.77
	local cream = rgb(255, 238, 214)
	local made, total, size = letters(c, font, 140, c.wide - 2 * c.side - 320, c.wide / 2, y, 0.16, function(holder, ch, _, high)
		glyph(holder, ch, font, high, rgb(96, 12, 40), 4, 5, 10)
		glyph(holder, ch, font, high, cream, 0, 0, 11)
	end)
	for _, sign in ipairs({ -1, 1 }) do
		local reach = math.min(280, c.wide / 2 - total / 2 - c.side - 50)
		for k = 0, 1 do
			local line = box(c.stage, "Line", c.wide / 2 + sign * (total / 2 + 34), y - 4 + k * 9, 0, if k == 0 then 4 else 2, GOLD, 8)
			line.AnchorPoint = Vector2.new(if sign > 0 then 0 else 1, 0.5)
			tween(line, 0.8, { Size = UDim2.fromOffset(reach * (1 - 0.25 * k), line.Size.Y.Offset) }, E.Quint)
		end
		local gem = box(c.stage, "Gem", c.wide / 2 + sign * (total / 2 + 24), y, 15, 15, c.colour, 9)
		gem.AnchorPoint, gem.Rotation = Vector2.new(0.5, 0.5), 45
	end
	for _, one in ipairs(made) do
		one.box.Position = UDim2.fromOffset(one.at.X, one.at.Y + 60)
		for _, d in ipairs(one.box:GetChildren()) do
			if d:IsA("TextLabel") then
				d.TextTransparency = 1
			end
		end
	end
	for i, one in ipairs(made) do
		tween(one.box, 0.45, { Position = UDim2.fromOffset(one.at.X, one.at.Y) }, E.Quint)
		for _, d in ipairs(one.box:GetChildren()) do
			if d:IsA("TextLabel") then
				tween(d, 0.3, { TextTransparency = 0 })
			end
		end
		c.tick(i)
		task.wait(0.07)
	end
	c.slam()
	under(c, font, 34, GOLD)
	return function()
		fadeAll(c.stage, 0.34)
	end
end

-- Gold foil
function STYLES.Premium(c: Context): Leave
	local font = face("BuilderExtended", Enum.FontWeight.Heavy)
	local y = c.high * 0.78
	local size = 150
	local w = widthOf(c.word, font, size)
	local fit = math.min(1, (c.wide - 2 * c.side - 140) / w)
	size, w = size * fit, w * fit
	local holder = box(c.stage, "Foil", c.wide / 2, y, w + 80, size * 1.3, nil, 10)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	whole(holder, c.word, font, size, rgb(70, 40, 4), w / 2 + 40 + 5, size * 0.65 + 6, 10)
	local front = whole(holder, c.word, font, size, WHITE, w / 2 + 40, size * 0.65, 11)
	-- (the light on the foil: one bright band running over flat gold)
	local shine = make("UIGradient", { Rotation = 18, Offset = Vector2.new(-0.4, 0), Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.46, GOLD),
		ColorSequenceKeypoint.new(0.5, rgb(255, 250, 226)), ColorSequenceKeypoint.new(0.54, GOLD), ColorSequenceKeypoint.new(1, GOLD) }), Parent = front })
	local scale = make("UIScale", { Scale = 2.4, Parent = holder })
	tween(scale, 0.16, { Scale = 1 }, E.Quad, D.In)
	task.wait(0.16)
	c.slam()
	for _, sign in ipairs({ -1, 1 }) do
		local rule = box(c.stage, "Rule", c.wide / 2, y + sign * size * 0.60, 0, 4, GOLD, 9)
		rule.AnchorPoint = Vector2.new(0.5, 0.5)
		tween(rule, 0.4, { Size = UDim2.fromOffset(w + 60, 4) }, E.Quint)
	end
	local running = task.spawn(function()
		while true do
			-- (the whole label is far wider than the word: the band only has to cross the word's own part of it)
			local half = (w / math.max(size / BIGGEST, 1)) / 2000 / 2 + 0.06
			shine.Offset = Vector2.new(-half, 0)
			tween(shine, 0.7, { Offset = Vector2.new(half, 0) }, E.Sine, D.InOut)
			task.wait(1.35)
		end
	end)
	task.wait(0.2)
	under(c, face("BuilderExtended", Enum.FontWeight.SemiBold), 27, WHITE)
	return function()
		task.cancel(running)
		tween(scale, 0.3, { Scale = 0.86 }, E.Quad, D.In)
		fadeAll(c.stage, 0.3)
	end
end

-- Letters that fill with fuel
function STYLES.Titan(c: Context): Leave
	local font = face("LuckiestGuy")
	local y = c.high * 0.79
	local size = 150
	local w = widthOf(c.word, font, size)
	local fit = math.min(1, (c.wide - 2 * c.side - 140) / w)
	size, w = size * fit, w * fit
	local tall = size * 1.15
	local back = whole(c.stage, c.word, font, size, rgb(34, 26, 20), c.wide / 2, y, 10)
	make("UIStroke", { Color = WHITE, Thickness = 4, Parent = back })
	c.tick(1)
	-- (the level: a window from the bottom of the letters that grows, the same word held still in it)
	local LEVELS = { { rgb(255, 214, 90), 0 }, { c.colour, 12 }, { rgb(238, 120, 12), tall * 0.34 } }
	local clips = {}
	for i, level in ipairs(LEVELS) do
		local clip = box(c.stage, "Level" .. i, c.wide / 2 - w / 2 - 20, y + tall / 2, w + 40, 0, nil, 10 + i)
		clip.AnchorPoint = Vector2.new(0, 1)
		clip.ClipsDescendants = true
		local text = whole(clip, c.word, font, size, level[1], w / 2 + 20, 0, 10 + i)
		text.Position = UDim2.new(0, w / 2 + 20, 1, -tall / 2)
		table.insert(clips, { clip = clip, below = level[2] })
	end
	local began = os.clock()
	local fills = RunService.RenderStepped:Connect(function()
		local t = os.clock() - began
		local u = math.clamp(t / 0.95, 0, 1)
		local level = tall * (1 - (1 - u) ^ 2) + 5 * math.sin(t * 9) * (1 - u)
		for _, one in ipairs(clips) do
			one.clip.Size = UDim2.fromOffset(w + 40, math.max(level - one.below, 0))
		end
	end)
	for i = 2, 7 do
		task.wait(0.15)
		c.tick(i)
	end
	c.slam()
	under(c, font, 36, WHITE)
	return function()
		fills:Disconnect()
		for _, one in ipairs(clips) do
			tween(one.clip, 0.8, { Size = UDim2.fromOffset(w + 40, 0) }, E.Quad, D.In) -- (the letters run empty as the giant does)
		end
		task.wait(0.65)
		fadeAll(c.stage, 0.24)
	end
end

-- Behind the lifter, as wide as the screen, the gym's light going down so that only the two of them are left
function STYLES.Mythic(c: Context): Leave
	local font = face("Oswald", Enum.FontWeight.Bold)
	local character = c.character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local wall: Part? = nil
	local follows: RBXScriptConnection? = nil
	local shown: { { frame: Frame, scale: UIScale } } = {}
	local DARK, CANVAS = 2.2, Vector2.new(1800, 620)
	local usual = Lighting.ExposureCompensation
	if root and root:IsA("BasePart") then
		local sheet = Instance.new("Part")
		sheet.Name = "MythicWord"
		sheet.Anchored, sheet.CanCollide, sheet.CanQuery, sheet.CanTouch, sheet.CastShadow, sheet.Transparency = true, false, false, false, false, 1
		sheet.Size = Vector3.new(10, 3.4, 0.05)
		local surface = make("SurfaceGui", { Name = "MythicWord", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = CANVAS, LightInfluence = 0,
			Brightness = 2 ^ DARK, ClipsDescendants = false, Parent = sheet })
		-- (letters of different widths, set as one word)
		local size = CANVAS.Y * 0.86
		local widths, total = {}, 0
		for i = 1, #c.word do
			widths[i] = widthOf(string.sub(c.word, i, i), font, size)
			total += widths[i]
		end
		local gap = (CANVAS.X * 0.98 - total) / math.max(#c.word - 1, 1)
		local left = CANVAS.X * 0.01
		for i = 1, #c.word do
			local holder = box(surface, "L" .. i, left + widths[i] / 2, CANVAS.Y / 2, widths[i], size, nil, 2)
			holder.AnchorPoint = Vector2.new(0.5, 0.5)
			glyph(holder, string.sub(c.word, i, i), font, size, INK, 14, 14, 2)
			glyph(holder, string.sub(c.word, i, i), font, size, c.colour, 0, 0, 3)
			holder.Visible = false
			table.insert(shown, { frame = holder, scale = make("UIScale", { Parent = holder }) })
			left += widths[i] + gap
		end
		-- (what light is left is on the lifter, from the camera's side)
		local lamp = Instance.new("PointLight")
		lamp.Brightness, lamp.Range, lamp.Shadows, lamp.Color = 0, 11, false, rgb(255, 236, 226)
		local bulb = Instance.new("Attachment")
		bulb.Parent = sheet
		lamp.Parent = bulb
		tween(lamp, 0.4, { Brightness = 7 })
		local function place()
			local camera = Workspace.CurrentCamera
			local eye = camera.CFrame.Position
			local flat = Vector3.new(root.Position.X - eye.X, 0, root.Position.Z - eye.Z)
			if flat.Magnitude < 0.1 then
				return
			end
			local at = root.Position + flat.Unit * 2.2 + Vector3.new(0, 1.0, 0)
			local across = 2 * (at - eye):Dot(camera.CFrame.LookVector) * math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
			sheet.Size = Vector3.new(across * 0.94, across * 0.94 * CANVAS.Y / CANVAS.X, 0.05)
			sheet.CFrame = CFrame.lookAt(at, at - flat.Unit)
			bulb.WorldPosition = root.Position - flat.Unit * 4.5 + Vector3.new(0, 3, 0)
		end
		place()
		sheet.Parent = Workspace
		follows = RunService.RenderStepped:Connect(place)
		wall = sheet
		tween(Lighting, 0.35, { ExposureCompensation = usual - DARK })
	end
	for i, one in ipairs(shown) do
		one.frame.Visible = true
		one.scale.Scale = 2.2
		tween(one.scale, 0.1, { Scale = 1 }, E.Quad, D.In)
		c.tick(i)
		task.wait(0.09)
	end
	c.slam()
	if wall == nil then
		whole(c.stage, c.word, font, 200, c.colour, c.wide / 2, c.high * 0.6, 10)
	end
	under(c, face("Oswald", Enum.FontWeight.SemiBold), 50, WHITE, INK)
	return function()
		for _, one in ipairs(shown) do
			tween(one.scale, 0.28, { Scale = 0 }, E.Quad, D.In)
		end
		if wall then
			tween(Lighting, 0.3, { ExposureCompensation = usual })
		end
		fadeAll(c.stage, 0.3)
		Lighting.ExposureCompensation = usual
		if follows then
			follows:Disconnect()
		end
		if wall then
			wall:Destroy()
		end
	end
end

-- A number that counts up
function STYLES.Luck(c: Context): Leave
	local font = face("Sarpanch", Enum.FontWeight.Heavy)
	-- (beside them, on the left: the lifter stays in full view)
	local x, y = c.side + (c.wide / 2 - c.side) * 0.48, c.high * 0.52
	local biggest = math.min(4.6, (c.wide / 2 - c.side) * 0.80 / widthOf(c.word, font, 100))
	local last = tonumber(string.match(c.word, "[%d%.]+")) or 5
	local text, scale = whole(c.stage, "1x", font, 200, WHITE, x, y, 11)
	local shadow, shadowScale = whole(c.stage, "1x", font, 200, INK, x + 9, y + 10, 10)
	local steps = math.floor(last)
	for i = 1, steps do
		local value = if i == steps then c.word else i .. "x"
		text.Text, shadow.Text = value, value
		local u = i / steps
		text.TextColor3 = WHITE:Lerp(c.colour, u)
		local size = biggest * (0.3 + 0.7 * u)
		for _, one in ipairs({ scale, shadowScale }) do
			one.Scale = size * 1.28
			tween(one, 0.13, { Scale = size }, E.Quad)
		end
		c.tick(i)
		task.wait(mix(0.10, 0.26, u * u))
	end
	c.slam()
	under(c, face("Sarpanch", Enum.FontWeight.Bold), 38, WHITE, INK)
	return function()
		for _, one in ipairs({ scale, shadowScale }) do
			tween(one, 0.3, { Scale = 9 }, E.Quad, D.In)
		end
		fadeAll(c.stage, 0.3)
	end
end

-- The small passes: letters in one after another, each in its own way
local function small(c: Context, font: Font, size: number, gap: number, colours: { Color3 }, enter: (Letter, number) -> (), wait: number): Leave
	local y = c.high * 0.78
	local made, _, real = letters(c, font, size, c.wide - 2 * c.side - 160, c.wide / 2, y, gap, function(holder, ch, _, high)
		glyph(holder, ch, font, high, INK, 6, 7, 10)
		glyph(holder, ch, font, high, colours[(#c.stage:GetChildren() % #colours) + 1], 0, 0, 11)
	end)
	for _, one in ipairs(made) do
		one.box.Visible = false
	end
	for i, one in ipairs(made) do
		one.box.Visible = true
		enter(one, i)
		c.tick(i)
		task.wait(wait)
	end
	c.slam()
	under(c, font, 32, WHITE, INK)
	return function()
		fadeAll(c.stage, 0.3)
	end
end

function STYLES.SkipSpin(c: Context): Leave
	return small(c, face("TitilliumWeb", Enum.FontWeight.Heavy, true), 170, 0.01, { c.colour, WHITE }, function(one)
		one.box.Rotation = -540
		one.scale.Scale = 0.1
		tween(one.box, 0.34, { Rotation = 0 }, E.Quad)
		tween(one.scale, 0.3, { Scale = 1 }, E.Back)
	end, 0.04)
end

function STYLES.ExtraPan(c: Context): Leave
	return small(c, face("FredokaOne"), 170, 0.02, { c.colour, rgb(255, 214, 120) }, function(one, i)
		-- (tossed: up, over and down, as out of a pan)
		one.box.Position = UDim2.fromOffset(one.at.X, c.high + 100)
		one.box.Rotation = -200
		tween(one.box, 0.26, { Position = UDim2.fromOffset(one.at.X, one.at.Y - 150 - 12 * (i % 3)), Rotation = -40 }, E.Quad)
		task.delay(0.26, function()
			tween(one.box, 0.42, { Position = UDim2.fromOffset(one.at.X, one.at.Y), Rotation = 0 }, E.Bounce)
		end)
	end, 0.06)
end

function STYLES.StrongmanAlert(c: Context): Leave
	-- (two slow swells of colour, like an alarm lamp turning; never a flicker)
	local lamp = box(c.stage, "Lamp", 0, 0, c.wide, c.high, c.colour, 2)
	lamp.BackgroundTransparency = 1
	task.spawn(function()
		for _ = 1, 3 do
			tween(lamp, 0.3, { BackgroundTransparency = 0.55 }, E.Sine).Completed:Wait()
			tween(lamp, 0.4, { BackgroundTransparency = 1 }, E.Sine).Completed:Wait()
		end
	end)
	return small(c, face("SpecialElite"), 120, 0.02, { WHITE }, function(one)
		one.scale.Scale = 1.5
		tween(one.scale, 0.06, { Scale = 1 }, E.Linear)
	end, 0.055)
end

function MomentTitles.has(style: string): boolean
	return STYLES[style] ~= nil
end

-- Yields until the word is there; `leave` until it is gone again.
function MomentTitles.show(style: string, context: Context): Leave
	return (STYLES[style] or STYLES.Premium)(context)
end

return MomentTitles
