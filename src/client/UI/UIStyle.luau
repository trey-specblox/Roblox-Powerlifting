--!strict
--[[
	UIStyle
	Client / UI

	The ONE look of every screen in the game (GAME_DESIGN.md "One UI style for
	the whole game", user 2026-10-28: "MAKE SURE everything that requires a ui
	has the same style"; picked: yellow, white and dark navy with a faint grid).
	Every screen builds from these pieces instead of making its own frames, so a
	change here changes the whole game.

	The pieces:
		panel        a dark navy panel with two cut corners in a gold frame
		             (user 2026-12-20: every panel in the meet's new style;
		             before: a grid, a white frame and a yellow slab behind,
		             which plainPanel still draws for the full menus)
		titleTag     a slanted black tag with a yellow edge and heavy italic
		             text (a panel's heading)
		sectionHead  a small heading inside a panel: text, yellow slashes and a
		             thin white line running on
		button       "outline" (navy, white edge), "primary" (yellow, black
		             text, slashes) or "danger" (red)
		exitButton   a black bar with a white circle and "<": LEAVE, BACK, EXIT
		ring         a target with an outer and an inner ring and a four-point
		             star in the middle, in one colour (the timing checks)
		label        text in the game's typeface

	Colours: the lifts each have one (squat yellow, bench red, deadlift blue);
	a GOOD lift is WHITE and a NO LIFT is RED, like a meet's lights.
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local UIShapes = require(script.Parent:WaitForChild("UIShapes"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))

local UIStyle = {}

UIStyle.Colours = {
	navy = Color3.fromRGB(14, 22, 54),
	navyDeep = Color3.fromRGB(7, 11, 30),
	grid = Color3.fromRGB(70, 96, 170),
	yellow = Color3.fromRGB(250, 206, 36),
	white = Color3.fromRGB(248, 248, 244),
	ink = Color3.fromRGB(10, 10, 12),
	muted = Color3.fromRGB(150, 160, 192),
	red = Color3.fromRGB(226, 46, 56),
	blue = Color3.fromRGB(70, 146, 255),
	empty = Color3.fromRGB(28, 36, 70),
}
local C = UIStyle.Colours

-- Each lift's colour: its timing ring, its tags.
UIStyle.LiftColours = {
	Squat = C.yellow,
	Bench = C.red,
	Deadlift = C.blue,
} :: { [string]: Color3 }

local FAMILY = "rbxasset://fonts/families/Montserrat.json"

-- The typeface: Montserrat; headings heavy italic.
function UIStyle.font(weight: Enum.FontWeight?, italic: boolean?): Font
	return Font.new(FAMILY, weight or Enum.FontWeight.Bold, if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
end

function UIStyle.heading(): Font
	return UIStyle.font(Enum.FontWeight.Heavy, true)
end

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3, rotation: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = position
	f.Size = size
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	f.Rotation = rotation or 0
	f.Parent = parent
	return f
end
UIStyle.frame = frame

function UIStyle.label(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3?, font: Font?,
	align: Enum.TextXAlignment?): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Position = position
	text.Size = size
	text.Text = ""
	text.TextColor3 = colour or C.white
	text.TextScaled = true
	text.FontFace = font or UIStyle.font()
	text.TextXAlignment = align or Enum.TextXAlignment.Left
	text.Parent = parent
	return text
end

local function stroke(parent: Instance, colour: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = colour
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end
UIStyle.stroke = stroke

-- Two short yellow slashes, as after a heading ("SCORECARD //").
local function slashes(parent: Instance, position: UDim2, height: number, colour: Color3?)
	for index = 0, 1 do
		local bar = frame(parent, "Slash_" .. index, position + UDim2.fromOffset(index * (height * 0.45), 0),
			UDim2.fromOffset(math.max(3, height * 0.22), height), colour or C.yellow, 25)
		bar.ZIndex = (parent :: any).ZIndex or 1
	end
end
UIStyle.slashes = slashes

--[[
	The small mark after a heading. User 2026-10-28: "Not every title needs a
	double line. Change it up sometimes with different cues." So headings pick
	one of these (each fits a box about 26 px wide and `height` tall, starting at
	`position`):
		"slashes"  two slanted bars //
		"star"     a four-point star
		"chevron"  two arrow tips >>
		"bar"      a thick bar and a small square
		"corner"   an L-shaped bracket in the top right
		"dots"     three dots getting smaller
		"none"     nothing
]]
export type Cue = "slashes" | "star" | "chevron" | "bar" | "corner" | "dots" | "none"

local function cue(parent: Instance, kind: Cue?, position: UDim2, height: number, colour: Color3?)
	local tint = colour or C.yellow
	local z = (parent :: any).ZIndex or 1
	local function piece(name: string, offset: Vector2, size: Vector2, rotation: number?): Frame
		local made = frame(parent, name, position + UDim2.fromOffset(offset.X, offset.Y), UDim2.fromOffset(size.X, size.Y), tint,
			rotation)
		made.ZIndex = z
		return made
	end
	local k = kind or "slashes"
	local h = height
	if k == "slashes" then
		slashes(parent, position, h, colour)
	elseif k == "star" then
		for index, rotation in ipairs({ 0, 90 }) do
			local ray = piece("Star_" .. index, Vector2.new(h * 0.5, h * 0.5), Vector2.new(h * 0.24, h), rotation)
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			local taper = Instance.new("UIGradient")
			taper.Rotation = 90
			taper.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
			})
			taper.Parent = ray
		end
	elseif k == "chevron" then
		for index = 0, 1 do
			local x = index * h * 0.5
			local upper = piece("Chevron_" .. index .. "_A", Vector2.new(x + h * 0.22, h * 0.32), Vector2.new(h * 0.5, h * 0.16), 45)
			upper.AnchorPoint = Vector2.new(0.5, 0.5)
			local lower = piece("Chevron_" .. index .. "_B", Vector2.new(x + h * 0.22, h * 0.68), Vector2.new(h * 0.5, h * 0.16), -45)
			lower.AnchorPoint = Vector2.new(0.5, 0.5)
		end
	elseif k == "bar" then
		piece("Bar", Vector2.new(0, h * 0.38), Vector2.new(h * 0.8, h * 0.24))
		piece("BarDot", Vector2.new(h * 0.95, h * 0.38), Vector2.new(h * 0.24, h * 0.24))
	elseif k == "corner" then
		piece("Corner_Top", Vector2.new(0, 0), Vector2.new(h * 0.9, h * 0.16))
		piece("Corner_Side", Vector2.new(h * 0.74, 0), Vector2.new(h * 0.16, h * 0.9))
	elseif k == "dots" then
		for index, scale in ipairs({ 0.36, 0.26, 0.18 }) do
			local d = h * scale
			local dot = piece("Dot_" .. index, Vector2.new((index - 1) * h * 0.42, (h - d) / 2), Vector2.new(d, d))
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = dot
		end
	end
end
UIStyle.cue = cue

--[[
	A panel: returns the holder (place and size it; nothing is drawn on it) and
	the body (put the content in it). Its shape follows its size, so either may
	be resized later ("Body" and "Back" together).
]]
function UIStyle.panel(parent: Instance, name: string, position: UDim2, size: UDim2): (Frame, Frame)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Position = position
	holder.Size = size
	holder.Parent = parent
	-- (the gold frame is its own piece behind the content, so a caller can hide or resize it with the body)
	local back = frame(holder, "Back", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.yellow)
	back.BackgroundTransparency = 1
	UIShapes.goldFrame(back, UIShapes.Cut, UIShapes.FrameThick)
	local body = frame(holder, "Body", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.navy)
	body.BackgroundTransparency = 1
	local fill = UIShapes.cutFill(body, UIShapes.FrameThick - 1, UIShapes.Cut - 2, UIShapes.Navy[1], UIShapes.Navy[2])
	fill.ZIndex = 0
	return holder, body
end

--[[
	Turns a panel (UIStyle.panel's holder) back into the plain box under a full
	menu: a square navy body with a faint grid, a white frame and a yellow slab
	behind. The full menus have their own personalities drawn round that box
	(UIScreen.adopt: the locker, the shop front, the board...), which the cut
	corners don't fit. The grid is drawn over the panel's size as it is now.
]]
local GRID = 22
function UIStyle.plainPanel(holder: Frame)
	local back, body = holder:FindFirstChild("Back"), holder:FindFirstChild("Body")
	if not (back and back:IsA("Frame") and body and body:IsA("Frame")) then
		return
	end
	local gold, fill = back:FindFirstChild("GoldFrame"), body:FindFirstChild("Fill")
	if gold then
		gold:Destroy()
	end
	if fill then
		fill:Destroy()
	end
	back.Position = UDim2.fromOffset(7, 7)
	back.BackgroundTransparency = 0
	body.BackgroundTransparency = 0
	stroke(body, C.white, 2)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(C.navy, C.navyDeep)
	shade.Parent = body
	-- The faint grid, under everything already in the body.
	local size = holder.Size
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 1)
	grid.ClipsDescendants = true
	grid.ZIndex = 0
	grid.Parent = body
	local width = if size.X.Scale == 0 then size.X.Offset else 1200
	local height = if size.Y.Scale == 0 then size.Y.Offset else 800
	for x = GRID, width, GRID do
		frame(grid, "V", UDim2.fromOffset(x, 0), UDim2.new(0, 1, 1, 0), C.grid).BackgroundTransparency = 0.82
	end
	for y = GRID, height, GRID do
		frame(grid, "H", UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, 1), C.grid).BackgroundTransparency = 0.82
	end
	-- A thin inner line.
	local inner = frame(body, "Inner", UDim2.fromOffset(5, 5), UDim2.new(1, -10, 1, -10), C.white)
	inner.BackgroundTransparency = 1
	inner.ZIndex = 0
	stroke(inner, C.white, 1, 0.65)
end

--[[
	Makes a panel (UIStyle.panel's holder) see-through, so the world behind it
	still shows (user 2026-11-01: the lift minigames hid the lift itself).
	`amount` is the background's transparency, 0 (solid) to 1 (clear). The gold
	frame stays: it only runs round the edge.
]]
function UIStyle.seeThrough(holder: Frame, amount: number)
	local body = holder:FindFirstChild("Body")
	local fill = body and body:FindFirstChild("Fill")
	if fill then
		UIShapes.seeThrough(fill, amount)
	end
end

-- How see-through the lift minigames' panels are (0 solid, 1 clear).
UIStyle.MinigameTransparency = 0.45

--[[
	A slanted black tag with a yellow edge: a panel's heading. `accent` colours
	the edge. (`mark` is from the older look, which had a small mark after the
	words; it is not drawn.) A tag that hung out over its panel's left side now
	stands on its top edge.
]]
function UIStyle.titleTag(parent: Instance, name: string, text: string, position: UDim2, size: UDim2,
	accent: Color3?, _mark: Cue?): TextLabel
	local w, h = size.X.Offset, size.Y.Offset
	local spot = if position.X.Scale == 0 and position.X.Offset < 0
		then UDim2.new(0, 24, position.Y.Scale, position.Y.Offset) else position
	local tag = frame(parent, name, spot, size, C.ink)
	tag.BackgroundTransparency = 1
	tag.ZIndex = 5
	-- (one frame holds the drawn pieces: recolour the tag's edge with its BackgroundColor3)
	local look = frame(tag, "Look", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), accent or C.yellow)
	look.BackgroundTransparency = 1
	look.ZIndex = 5
	local lean = math.floor(h * 0.3)
	local edge = UIShapes.slant(look, "Edge", UDim2.fromOffset(0, 0), w, h, accent or C.yellow, lean)
	edge.ZIndex = 1
	local fill = UIShapes.slant(look, "Fill", UDim2.fromOffset(3, 2.5), w - 6, h - 5, C.ink, lean - 1)
	fill.ZIndex = 2
	look:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		edge.BackgroundColor3 = look.BackgroundColor3
	end)
	local label = UIStyle.label(tag, "Text", UDim2.new(0, lean + 4, 0.15, 0), UDim2.new(1, -2 * lean - 8, 0.7, 0), C.white,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	label.ZIndex = 6
	label.Text = text
	return label
end

-- A small heading inside a panel: text, its mark (Cue), then a thin line running to `lineTo` pixels.
function UIStyle.sectionHead(parent: Instance, name: string, text: string, position: UDim2, textWidth: number,
	lineTo: number?, mark: Cue?): TextLabel
	local label = UIStyle.label(parent, name, position, UDim2.fromOffset(textWidth, 20), C.white, UIStyle.heading())
	label.Text = text
	cue(parent, mark, position + UDim2.fromOffset(textWidth + 6, 1), 18)
	if lineTo then
		frame(parent, name .. "_Line", position + UDim2.fromOffset(textWidth + 30, 10),
			UDim2.fromOffset(math.max(0, lineTo - textWidth - 30), 2), C.white)
	end
	return label
end

export type ButtonKind = "outline" | "primary" | "danger"

function UIStyle.button(parent: Instance, name: string, text: string, position: UDim2, size: UDim2, kind: ButtonKind,
	onClick: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = size
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Text = text
	button.TextScaled = true
	button.FontFace = if kind == "outline" then UIStyle.font(Enum.FontWeight.Bold) else UIStyle.heading()
	if kind == "primary" then
		button.BackgroundColor3, button.TextColor3 = C.yellow, C.ink
	elseif kind == "danger" then
		button.BackgroundColor3, button.TextColor3 = C.red, C.white
	else
		button.BackgroundColor3, button.TextColor3 = C.navyDeep, C.white
		stroke(button, C.white, 1, 0.3)
	end
	button.Parent = parent
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.2, 0)
	padding.PaddingBottom = UDim.new(0.2, 0)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, if kind == "outline" then 10 else 34)
	padding.Parent = button
	if kind ~= "outline" then
		-- Slashes at the right end, outside the padding.
		local holder = Instance.new("Frame")
		holder.Name = "Slashes"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = Vector2.new(1, 0.5)
		holder.Position = UDim2.new(1, 30, 0.5, 0)
		holder.Size = UDim2.fromOffset(24, size.Y.Offset * 0.6)
		holder.Parent = button
		-- Chevrons say "go" on an action button.
		cue(holder, "chevron", UDim2.fromOffset(0, 0), size.Y.Offset * 0.6, if kind == "primary" then C.ink else C.white)
	end
	if name == "Close" or name == "Back" then
		Gamepad.onBack(button, onClick)
	end
	button.Activated:Connect(onClick)
	return button
end

--[[
	THE RED X in a panel's top right corner (user 2027-01-01: "add a x button to the corner as well, players are just used to
	pressing corners to back out"). Every panel with a BACK button gets one by itself (exitButton, below) and both do the same.
	A controller uses B, so it never stops on this. `position`: where its middle goes.
]]
function UIStyle.cornerX(parent: Instance, onClick: () -> (), position: UDim2?): TextButton
	local size = if UIStyle.isTouchOnly() then 84 else 54
	local button = Instance.new("TextButton")
	button.Name = "CornerX"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position or UDim2.new(1, 2, 0, -2)
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = Color3.fromRGB(222, 42, 50)
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Selectable = false
	button.FontFace = UIStyle.heading()
	button.Text = "X"
	button.TextColor3 = C.white
	button.TextSize = math.floor(size * 0.62)
	button.ZIndex = 40
	button.Parent = parent
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.26, 0)
	round.Parent = button
	stroke(button, C.white, 3)
	button.Activated:Connect(onClick)
	return button
end

--[[
	LEAVE / BACK / EXIT: a black bar with the word and a white circle holding "<", or a controller's B, which presses it.
	`notOnB`: a way out of a whole meet, which one slip on B must not press (a controller's View button highlights it, A presses).
]]
function UIStyle.exitButton(parent: Instance, name: string, text: string, position: UDim2, onClick: () -> (), notOnB: boolean?): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = UDim2.fromOffset(170, 40)
	button.BackgroundColor3 = C.ink
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Text = ""
	button.Parent = parent
	slashes(button, UDim2.fromOffset(-20, 6), 28, C.ink)
	local label = UIStyle.label(button, "Text", UDim2.fromOffset(14, 8), UDim2.new(1, -66, 1, -16), C.white, UIStyle.heading(),
		Enum.TextXAlignment.Right)
	label.Text = text
	local circle = frame(button, "Circle", UDim2.new(1, -44, 0.5, -15), UDim2.fromOffset(30, 30), C.white)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = circle
	local arrow = UIStyle.label(circle, "Arrow", UDim2.fromScale(0.12, 0.1), UDim2.fromScale(0.76, 0.8), C.ink,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	arrow.Text = "<"
	button.Activated:Connect(onClick)
	-- (a controller's B goes back, its View button finds a meet's way out: the circle shows it)
	local key = if notOnB then Enum.KeyCode.ButtonSelect else Enum.KeyCode.ButtonB
	local pad = Instance.new("ImageLabel")
	pad.Name = "Pad"
	pad.BackgroundTransparency = 1
	pad.Size = UDim2.fromScale(1, 1)
	pad.Image = Gamepad.picture(key)
	pad.ZIndex = arrow.ZIndex
	pad.Parent = circle
	Gamepad.follow(function(active)
		pad.Visible, arrow.Visible = active, not active
		circle.BackgroundTransparency = if active then 1 else 0
		if active then
			pad.Image = Gamepad.picture(key)
		end
	end)
	if notOnB then
		Gamepad.onLeave(button)
	else
		Gamepad.onBack(button, onClick)
	end
	if not notOnB and text == "BACK" then
		local x = UIStyle.cornerX(parent, onClick)
		button:GetPropertyChangedSignal("Visible"):Connect(function()
			x.Visible = button.Visible
		end)
	end
	return button
end

local function round(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = target
end

-- A round gold coin with an inner ring (the money system's coins, GAME_DESIGN 30.6), `size` pixels across.
local COIN_EDGE = Color3.fromRGB(176, 128, 10)
function UIStyle.coin(parent: Instance, position: UDim2, size: number): Frame
	local disc = frame(parent, "Coin", position, UDim2.fromOffset(size, size), C.yellow)
	round(disc)
	stroke(disc, COIN_EDGE, 2)
	local inner = frame(disc, "Ring", UDim2.fromScale(0.22, 0.22), UDim2.fromScale(0.56, 0.56), C.yellow)
	inner.BackgroundTransparency = 1
	round(inner)
	stroke(inner, COIN_EDGE, 2)
	return disc
end

export type Ring = {
	holder: Frame,
	-- How far the outer ring has closed in: 0 = wide open, 1 = on the target.
	setClosing: (amount: number) -> (),
	setColour: (colour: Color3) -> (),
	-- A short flash of the whole target (a press landed).
	flash: () -> (),
}

--[[
	A timing target in one colour: a soft disc, an inner ring and a white
	four-point star at the centre, and an outer ring that closes in on them
	(setClosing). `size` is the target's diameter in pixels; the outer ring
	starts at OUTER_START times that.
]]
--[[
	Readability rules (user 2026-10-28: "centered, Bigger, Easier to read"):
	text the player must read is at least TextSizes.body; headings at least
	TextSizes.heading; nothing smaller than TextSizes.small. Testing readouts
	("[dev]" lines, raw progress numbers) are hidden unless ShowDevReadouts is
	switched on here.
]]
UIStyle.TextSizes = {
	big = 44, -- a verdict, the weight, the current letter
	heading = 26,
	body = 20,
	small = 16,
}
UIStyle.ShowDevReadouts = false

--[[
	SMALL PRINT ON A PHONE (Studio 2026-12-21: a phone shrinks the menus to under half size, and Stats and Ranks came out at
	5 to 7 points). A small label grows up to PHONE_GROWTH, but only as far as the whole text really fits the box it has,
	with no word broken; never smaller than its set size. Measured, not TextScaled with a UITextSizeConstraint: those limits
	don't shrink with a UIScale, so the text ran over its neighbours. Worked out again when the box or the text's length
	changes, or its words do (a running clock keeps its size: digits count as the same).
]]
local SMALL_PRINT, PHONE_GROWTH = 20, 1.4 -- (20 too, Studio 2026-12-28: it came out 8 to 9 points high)
local SMALL_PRINT_MAX = 25 -- (never bigger than a heading)
local function growSmallPrint(label: TextLabel, base: number)
	local fittedFor = ""
	local waiting = false
	local function boundsAt(words: string, size: number, width: number): Vector2?
		local params = Instance.new("GetTextBoundsParams")
		params.Text = words
		params.Font = label.FontFace
		params.Size = size
		params.Width = width
		params.RichText = label.RichText
		local ok, bounds = pcall(function()
			return TextService:GetTextBoundsAsync(params)
		end)
		return if ok then bounds else nil
	end
	local function refit()
		waiting = false
		-- (KeepSmall: words standing free beside other things, where a bigger one would run into them)
		if label.Text == "" or label.AbsoluteSize.X < 4 or label.TextScaled or label:GetAttribute("KeepSmall") == true then
			return
		end
		local scale = 1
		local at: Instance? = label
		while at and at:IsA("GuiObject") do
			local own = at:FindFirstChildOfClass("UIScale")
			scale *= if own then math.max(own.Scale, 0.01) else 1
			at = at.Parent
		end
		local box = label.AbsoluteSize / scale
		local key = string.format("%s %.0f %.0f", string.gsub(label.Text, "%d", "0"), box.X, box.Y)
		if key == fittedFor then
			return
		end
		fittedFor = key
		-- (the longest word must fit across, or it would be broken in two)
		local longest = ""
		for word in string.gmatch(if label.RichText then label.ContentText else label.Text, "%S+") do
			longest = if #word > #longest then word else longest
		end
		for size = math.min(math.floor(base * PHONE_GROWTH), SMALL_PRINT_MAX), base + 1, -1 do
			local whole = boundsAt(label.Text, size, if label.TextWrapped then box.X else 100000)
			local word = boundsAt(longest, size, 100000)
			if whole and word and whole.Y <= box.Y + 1 and whole.X <= box.X + 1 and word.X <= box.X then
				label.TextSize = size
				return
			end
		end
		label.TextSize = base
	end
	local function ask()
		if not waiting then
			waiting = true
			task.defer(refit)
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(ask)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(ask)
	ask()
end

-- A label with a FIXED text size (wrapping), for text that must stay readable rather than shrink to fit.
function UIStyle.text(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, colour: Color3?,
	font: Font?, align: Enum.TextXAlignment?): TextLabel
	local label = UIStyle.label(parent, name, position, size, colour, font, align)
	label.TextScaled = false
	label.TextSize = textSize
	label.TextWrapped = true
	if textSize <= SMALL_PRINT and UIStyle.isTouchOnly() then
		growSmallPrint(label, textSize)
	end
	return label
end

--[[
	Shrinks every panel of `gui` on short screens (user 2026-10-28: "UIs overlap
	... a BIG no", then "centered, Bigger"). Screens are designed for
	DESIGN_HEIGHT pixels of height; on a shorter screen each top-level piece
	gets a UIScale of (height / DESIGN_HEIGHT), never below MIN_SCALE.

	A UIScale shrinks a piece about its AnchorPoint, so a piece placed by its
	top-left corner would drift up and left when shrunk (it did: "they need to
	be centered"). So a top-level piece placed by its top-left corner (the
	default AnchorPoint) is first re-anchored at its own centre, without moving
	it: its Position moves by half its Size. A piece with any other AnchorPoint
	keeps it. Code that moves a top-level piece after building must give it its
	own AnchorPoint (and place it by that). Pieces added later get the same,
	and a resized window updates them all.

	The scale also applies to a piece's pixel Position, not just its size, so the
	whole screen shrinks together: otherwise pieces shrink where they stand and
	keep their full-size distances. Code still writes full-size positions; they are
	scaled as they are written. A phone in landscape is about 390 tall, so MIN_SCALE
	allows that (user 2026-11-05: "Mobile UIs are overlapping").
]]
local DESIGN_HEIGHT = 860
local MIN_SCALE = 0.42

--[[
	Where every lift minigame sits: the middle of the screen, nudged down a
	little so its top stays clear of the lift banner and status line at the
	top (LiftAttemptController). Each minigame is one group anchored at its
	centre and placed here.
]]
UIStyle.MinigameCentre = UDim2.new(0.5, 0, 0.5, 40)
local FIT_SCALE_NAME = "FitToScreen"
local fitScale: (GuiObject) -> number

-- The weight in a lift's panel, the same words in all four games: "22.5 KG  ·  90% OF YOUR MAX".
function UIStyle.attemptLine(weightKg: number, percent: number): string
	return string.format("%s KG  ·  %.0f%% OF YOUR MAX", (string.gsub(string.format("%.1f", weightKg), "%.0$", "")), percent)
end

local function anchorAtCentre(piece: GuiObject)
	-- Only pieces placed by their top-left corner: any other anchor was chosen on purpose and is kept.
	local anchor = piece.AnchorPoint
	if anchor ~= Vector2.zero then
		return
	end
	local position, size = piece.Position, piece.Size
	local dx, dy = 0.5 - anchor.X, 0.5 - anchor.Y
	piece.Position = UDim2.new(position.X.Scale + size.X.Scale * dx, position.X.Offset + size.X.Offset * dx,
		position.Y.Scale + size.Y.Scale * dy, position.Y.Offset + size.Y.Offset * dy)
	piece.AnchorPoint = Vector2.new(0.5, 0.5)
end
-- A TV is watched from across the room (user 2026-12-28, consoles: "its gonna probably need a new scaling as well"): there the
-- screens grow with the picture, up to this; on a computer they stop at the size they were drawn.
local TV_MAX_SCALE = 1.3
function UIStyle.onTV(): boolean
	return GuiService:IsTenFootInterface()
end

function UIStyle.screenScale(): number
	local camera = workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else DESIGN_HEIGHT
	return math.clamp(height / DESIGN_HEIGHT, MIN_SCALE, if UIStyle.onTV() then TV_MAX_SCALE else 1)
end

--[[
	Makes a full-screen backdrop reach the glass. A phone keeps every screen inside its safe area (clear of the camera notch
	and the round corners), so a dark backdrop of size 1 x 1 stopped short on both sides with the game bright beside it
	(Studio 2026-12-21, as the red pulse and the cutscene's bars before it). It reaches past the edges on every device;
	what is past them is simply off the screen. Its own screen's other pieces stay where they are.
]]
local PAST_THE_GLASS = 160 -- (pixels each way: the widest phone notch is about 62)
function UIStyle.toTheGlass(backdrop: GuiObject)
	local gui = backdrop:FindFirstAncestorOfClass("ScreenGui")
	if gui then
		gui.ClipToDeviceSafeArea = false
	end
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Position = UDim2.fromScale(0.5, 0.5)
	backdrop.Size = UDim2.new(1, PAST_THE_GLASS * 2, 1, PAST_THE_GLASS * 2)
end

--[[
	A phone or tablet with no keyboard attached: its prompts say TAP, and it has no key hints.
	In Studio only, the workspace attribute ForcePhoneScreens (set before pressing Play) shows
	the phone screens, because Studio can't pretend to be a touch device from a script.
]]
function UIStyle.isTouchOnly(): boolean
	if RunService:IsStudio() and workspace:GetAttribute("ForcePhoneScreens") == true then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

--[[
	Gives a panel (UIStyle.panel's holder, after its title tag) a − / + button, the same on every device (user
	2026-11-05: "for every platform make sure they can close out any menu they want and open it back up the same
	way"). Closed, only the title tag and the + stay. `startOpen` defaults to true; `rightRoom` leaves pixels free at
	the panel's top right for something else there. Returns a function that opens or closes it from code.
]]
function UIStyle.collapsible(holder: Frame, startOpen: boolean?, rightRoom: number?): (open: boolean) -> ()
	local size = if UIStyle.isTouchOnly() then 62 else 40
	local tag = holder:FindFirstChild("Tag")
	local button = Instance.new("TextButton")
	button.Name = "Collapse"
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = C.yellow
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.FontFace = UIStyle.heading()
	button.TextColor3 = C.ink
	button.TextScaled = true
	button.ZIndex = 6
	button.Parent = holder
	stroke(button, C.white, 2)
	-- (left of the panel's cut corner)
	local openAt = UDim2.new(1, -size - math.max(rightRoom or 0, UIShapes.Cut + 8), 0, -size * 0.6)
	local closedAt = if tag and tag:IsA("GuiObject")
		then UDim2.new(tag.Position.X.Scale, tag.Position.X.Offset + tag.Size.X.Offset + 10, 0, -size * 0.6)
		else openAt
	local function setOpen(open: boolean)
		for _, name in ipairs({ "Body", "Back" }) do
			local piece = holder:FindFirstChild(name)
			if piece and piece:IsA("GuiObject") then
				piece.Visible = open
			end
		end
		button.Text = if open then "−" else "+"
		button.Position = if open then openAt else closedAt
		button:SetAttribute("Open", open)
	end
	button.Activated:Connect(function()
		setOpen(button:GetAttribute("Open") ~= true)
	end)
	setOpen(startOpen ~= false)
	return setOpen
end

-- Each piece's position at full size, and the one last written for it (weak: a piece goes when it is destroyed).
local fullSizePositions: { [GuiObject]: UDim2 } = setmetatable({}, { __mode = "k" }) :: any
local writtenPositions: { [GuiObject]: UDim2 } = setmetatable({}, { __mode = "k" }) :: any
-- Pieces kept above something at the bottom of the screen (keepAboveBottom): how many pixels up from the screen's bottom
-- edge they must stay, and how far up a piece was moved so its top stays put while it shrinks.
local bottomReserves: { [GuiObject]: () -> number } = setmetatable({}, { __mode = "k" }) :: any
local KEEP_ABOVE_TOP = 56 -- the highest such a piece's top goes (pixels under the top bar: the coins sit above it)
local KEEP_ABOVE_FLOOR = 0.22 -- and the smallest it may get
local upShifts: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any

local function placeScaled(piece: GuiObject)
	local full = fullSizePositions[piece]
	local scale = UIStyle.screenScale()
	local placed = UDim2.new(full.X.Scale, full.X.Offset * scale, full.Y.Scale, full.Y.Offset * scale - (upShifts[piece] or 0))
	writtenPositions[piece] = placed
	piece.Position = placed
end

--[[
	The scale for one top-level piece: the screen's scale, and smaller still when the piece (a panel, with room for its
	title tag above and its BACK button below) would not fit the screen's height or width at that scale (user
	2026-11-24, a phone: the admin panel's bottom was off the screen). Never below FIT_FLOOR.
]]
local FIT_FLOOR = 0.3
local PANEL_EXTRA_HEIGHT = 96 -- the title tag above a panel and the exit button below it
local SCREEN_MARGIN = 12
fitScale = function(piece: GuiObject): number
	local scale = UIStyle.screenScale()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return scale
	end
	local inset = game:GetService("GuiService"):GetGuiInset()
	local size = piece.Size
	-- PhoneGrow: a card with nothing sticking out above or below it may be drawn this much bigger on a phone, as far as
	-- the screen has room (its words came out 7 to 8 points high, Studio 2026-12-28).
	local grow = piece:GetAttribute("PhoneGrow")
	local extra = PANEL_EXTRA_HEIGHT
	if type(grow) == "number" and UIStyle.isTouchOnly() then
		scale *= grow
		extra = 0
	end
	if size.Y.Scale == 0 and size.Y.Offset > 0 then
		local room = camera.ViewportSize.Y - inset.Y - SCREEN_MARGIN * 2
		scale = math.min(scale, room / (size.Y.Offset + extra))
	end
	if size.X.Scale == 0 and size.X.Offset > 0 then
		local room = camera.ViewportSize.X - SCREEN_MARGIN * 2
		scale = math.min(scale, room / size.X.Offset)
	end
	scale = math.max(scale, FIT_FLOOR)
	-- Kept above the bottom bar (keepAboveBottom): smaller still if its bottom edge would reach the bar, its top edge
	-- staying where it was (user 2026-11-29, a phone: the MEETS list ran under the bottom buttons).
	upShifts[piece] = nil
	local reserve = bottomReserves[piece]
	local screen = piece:FindFirstAncestorOfClass("ScreenGui")
	if reserve and screen and size.Y.Scale == 0 and size.Y.Offset > 0 then
		local keep = reserve()
		if keep > 0 then
			local full = fullSizePositions[piece] or piece.Position
			local area = screen.AbsoluteSize.Y
			local centre = full.Y.Scale * area + full.Y.Offset * UIStyle.screenScale()
			local height = size.Y.Offset
			local anchor = piece.AnchorPoint.Y
			local top = centre - height * anchor * scale
			local limit = area - keep - SCREEN_MARGIN
			local over = top + height * scale - limit
			if over > 0 then
				-- First up into the room above (no higher than KEEP_ABOVE_TOP, under the coins, with room for its title
				-- tag), then smaller if that isn't enough (on a small phone the list is already at FIT_FLOOR there).
				local newTop = math.max(math.min(top, KEEP_ABOVE_TOP), top - over)
				local fitted = math.clamp((limit - newTop) / height, KEEP_ABOVE_FLOOR, scale)
				upShifts[piece] = (centre - height * anchor * scale) - newTop + height * anchor * (scale - fitted)
				scale = fitted
			end
		end
	end
	return scale
end

--[[
	Keeps a top-level piece of a fitToScreen screen above something at the bottom of the screen: `reserve` says how many
	pixels up from the screen's bottom edge it must stay clear of (0: nothing there). Call UIStyle.refit(piece) when that
	changes.
]]
function UIStyle.keepAboveBottom(piece: GuiObject, reserve: () -> number)
	bottomReserves[piece] = reserve
	UIStyle.refit(piece)
end

-- Sizes and places one top-level piece of a fitToScreen screen again (after what it depends on changed).
function UIStyle.refit(piece: GuiObject)
	local scale = piece:FindFirstChild(FIT_SCALE_NAME)
	if scale and scale:IsA("UIScale") and fullSizePositions[piece] then
		scale.Scale = fitScale(piece)
		placeScaled(piece)
	end
end

function UIStyle.fitToScreen(gui: ScreenGui)
	local function apply(child: Instance)
		if not child:IsA("GuiObject") then
			return
		end
		local scale = child:FindFirstChild(FIT_SCALE_NAME) :: UIScale?
		if scale == nil then
			anchorAtCentre(child)
			local made = Instance.new("UIScale")
			made.Name = FIT_SCALE_NAME
			made.Parent = child
			scale = made
			fullSizePositions[child] = child.Position
			-- Code placing the piece later writes a full-size position.
			child:GetPropertyChangedSignal("Position"):Connect(function()
				if child.Position ~= writtenPositions[child] then
					fullSizePositions[child] = child.Position
					placeScaled(child)
				end
			end)
		end
		(scale :: UIScale).Scale = fitScale(child)
		placeScaled(child)
	end
	local function applyAll()
		for _, child in ipairs(gui:GetChildren()) do
			apply(child)
		end
	end
	applyAll()
	-- Deferred: a piece is often parented before its Position and Size are set.
	gui.ChildAdded:Connect(function(child)
		task.defer(apply, child)
	end)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyAll)
	end
end

local OUTER_START = 2.6
function UIStyle.ring(parent: Instance, name: string, position: UDim2, size: number, colour: Color3): Ring
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = position
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local disc = frame(holder, "Disc", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), colour)
	disc.BackgroundTransparency = 0.55
	round(disc)
	local discStroke = stroke(disc, C.white, 3, 0.15)
	local inner = frame(holder, "Inner", UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.64, 0.64), colour)
	inner.BackgroundTransparency = 1
	round(inner)
	local innerStroke = stroke(inner, colour, 3)
	-- The star: two thin diamonds crossed.
	for index, rotation in ipairs({ 0, 90 }) do
		local ray = frame(holder, "Star_" .. index, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.08, 0.34), C.white, rotation)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		local taper = Instance.new("UIGradient")
		taper.Rotation = 90
		taper.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
		})
		taper.Parent = ray
	end
	local outer = frame(holder, "Outer", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(OUTER_START, OUTER_START), colour)
	outer.AnchorPoint = Vector2.new(0.5, 0.5)
	outer.BackgroundTransparency = 1
	round(outer)
	local outerStroke = stroke(outer, colour, 4)

	local ring = {} :: Ring
	ring.holder = holder
	ring.setClosing = function(amount: number)
		local scale = OUTER_START + (1 - OUTER_START) * math.clamp(amount, 0, 1.2)
		outer.Size = UDim2.fromScale(scale, scale)
	end
	ring.setColour = function(newColour: Color3)
		disc.BackgroundColor3 = newColour
		inner.BackgroundColor3 = newColour
		innerStroke.Color = newColour
		outer.BackgroundColor3 = newColour
		outerStroke.Color = newColour
	end
	ring.flash = function()
		discStroke.Transparency = 0
		disc.BackgroundTransparency = 0.2
		task.delay(0.15, function()
			discStroke.Transparency = 0.15
			disc.BackgroundTransparency = 0.55
		end)
	end
	return ring
end

return UIStyle
