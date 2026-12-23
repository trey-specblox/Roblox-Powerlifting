--!strict
--[[
	UIMotion
	Client / UI

	THE MOTION every screen shares (user 2026-11-29, overnight: "it is very important that we have the animated ui's and
	like i said the same style with different personalities like the medal clip i showed"; References/UI Study.md: in the
	Ken clip cards fly in one after another, buttons lift and glow under the mouse, a glass shine crosses things, tab labels
	"decode", a white wipe runs across a panel when its tab changes, notifications slide in with a sparkle; every motion is
	short, 0.1-0.4 s).

		pop(gui, delay, from)          grows in from `from` of its size with a little overshoot
		stagger(list, gap, from)       pops a list in, one after another
		hover(button)                  lifts (grows) and outlines under the mouse, springs when pressed
		hoverAll(root)                 hover() on every button under root, now and later (skips buttons with their own scale)
		shine(target, delay)           one glass shine across target
		decode(label, text, seconds)   the words scramble and settle into `text`
		wipe(area)                     a white wipe across area (a tab change)
		countUp(label, to, seconds, format)  a number counts up to `to`
		sparkle(parent, at, count)     a few four-point stars pop and fade at `at`
		slideIn(gui, offset, delay)    slides in from `offset` (pixels) to where it is

	Each animated piece gets its own UIScale named "Motion" (a piece that already has a UIScale is scaled through that one,
	relative to its own value). Looks only.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIMotion = {}

local WHITE = Color3.new(1, 1, 1)
local SCRAMBLE = "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&"

function UIMotion.tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?, delay: number?): Tween
	local made = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quart,
		direction or Enum.EasingDirection.Out, 0, false, delay or 0), goal)
	made:Play()
	return made
end
local tween = UIMotion.tween

-- The piece's scale and its resting value: its own UIScale if it has one, else a "Motion" one made for it.
local function scaleOf(gui: GuiObject): (UIScale, number)
	local scale = gui:FindFirstChildOfClass("UIScale")
	if scale == nil then
		local made = Instance.new("UIScale")
		made.Name = "Motion"
		made.Parent = gui
		scale = made
	end
	local s = scale :: UIScale
	local rest = s:GetAttribute("Rest")
	if typeof(rest) ~= "number" then
		rest = s.Scale
		s:SetAttribute("Rest", rest)
	end
	return s, rest :: number
end

function UIMotion.pop(gui: GuiObject, delay: number?, from: number?)
	local scale, rest = scaleOf(gui)
	scale.Scale = rest * (from or 0.6)
	tween(scale, 0.32, { Scale = rest }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, delay)
end

function UIMotion.stagger(list: { GuiObject }, gap: number?, from: number?)
	for index, gui in ipairs(list) do
		UIMotion.pop(gui, (index - 1) * (gap or 0.03), from)
	end
end

function UIMotion.slideIn(gui: GuiObject, offset: Vector2, delay: number?)
	-- (its first place is kept, so opening again mid-slide doesn't leave it shifted)
	local home = gui:GetAttribute("MotionHome")
	if typeof(home) ~= "UDim2" then
		home = gui.Position
		gui:SetAttribute("MotionHome", home)
	end
	gui.Position = home + UDim2.fromOffset(offset.X, offset.Y)
	tween(gui, 0.35, { Position = home }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, delay)
end

-- Lifts and outlines under the mouse; springs when pressed.
function UIMotion.hover(button: GuiButton)
	if button:GetAttribute("MotionHover") then
		return
	end
	button:SetAttribute("MotionHover", true)
	local scale, rest = scaleOf(button)
	-- (a button that already has an outline keeps it untouched and only lifts: a second UIStroke could take the first's
	-- place)
	local outline: UIStroke? = nil
	if button:FindFirstChildOfClass("UIStroke") == nil then
		local made = Instance.new("UIStroke")
		made.Name = "HoverLine"
		made.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		made.Color = WHITE
		made.Thickness = 2
		made.Transparency = 1
		made.Parent = button
		outline = made
	end
	-- (the Ken clip: a hovered card brightens with a warm glow round it; Roblox's own darkening on hover is switched off,
	-- it made a hovered yellow button go dull, Studio 2026-11-29)
	button.AutoButtonColor = false
	local glow = Instance.new("UIShadow")
	glow.Name = "HoverGlow"
	glow.Color = Color3.fromRGB(255, 214, 90)
	glow.Offset = UDim2.fromOffset(0, 0)
	glow.BlurRadius = UDim.new(0, 14)
	glow.Transparency = 1
	glow.Parent = button
	local over = false
	button.MouseEnter:Connect(function()
		over = true
		tween(scale, 0.14, { Scale = rest * 1.05 }, Enum.EasingStyle.Back)
		tween(glow, 0.14, { Transparency = 0.2 })
		if outline then
			tween(outline, 0.14, { Transparency = 0.3 })
		end
	end)
	button.MouseLeave:Connect(function()
		over = false
		tween(scale, 0.14, { Scale = rest })
		tween(glow, 0.14, { Transparency = 1 })
		if outline then
			tween(outline, 0.14, { Transparency = 1 })
		end
	end)
	button.Activated:Connect(function()
		scale.Scale = rest * 0.93
		tween(scale, 0.28, { Scale = if over then rest * 1.05 else rest }, Enum.EasingStyle.Back)
	end)
end

-- hover() on every button under `root`, now and as they are made. Buttons that already scale themselves (their own
-- UIScale, e.g. UIFancy.button) and hidden helper buttons (full-screen backdrops) are left alone.
function UIMotion.hoverAll(root: Instance)
	local function consider(d: Instance)
		-- (A button standing straight on the screen is shrunk to fit it by UIStyle.fitToScreen: a second scale here won over
		-- that one, and a meet's LEAVE button came out full size and cut off at a phone's edge, Studio 2026-12-23)
		if d.Parent and d.Parent:IsA("LayerCollector") then
			return
		end
		if d:IsA("GuiButton") and d:FindFirstChildOfClass("UIScale") == nil and d.BackgroundTransparency < 1 then
			UIMotion.hover(d)
		end
	end
	for _, d in ipairs(root:GetDescendants()) do
		consider(d)
	end
	root.DescendantAdded:Connect(function(d)
		task.defer(consider, d)
	end)
end

-- An overlay that clips to `target` (made once), for shines and wipes that must not spill out.
local function overlay(target: GuiObject): Frame
	local existing = target:FindFirstChild("MotionOverlay")
	if existing and existing:IsA("Frame") then
		return existing
	end
	local frame = Instance.new("Frame")
	frame.Name = "MotionOverlay"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ClipsDescendants = true
	frame.ZIndex = 50
	frame.Parent = target
	return frame
end

function UIMotion.shine(target: GuiObject, delay: number?)
	local layer = overlay(target)
	local bar = Instance.new("Frame")
	bar.Name = "Shine"
	bar.BackgroundColor3 = WHITE
	bar.BorderSizePixel = 0
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Size = UDim2.new(0.22, 0, 3, 0)
	bar.Position = UDim2.fromScale(-0.3, 0.5)
	bar.Rotation = 20
	bar.ZIndex = 50
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = bar
	bar.Parent = layer
	local run = tween(bar, 0.75, { Position = UDim2.fromScale(1.3, 0.5) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut,
		delay)
	run.Completed:Once(function()
		bar:Destroy()
	end)
end

-- The words scramble, then settle letter by letter into `text`.
function UIMotion.decode(label: TextLabel | TextButton, text: string, seconds: number?)
	local total = seconds or 0.35
	local token = (label:GetAttribute("DecodeToken") or 0) + 1
	label:SetAttribute("DecodeToken", token)
	local started = os.clock()
	task.spawn(function()
		while label:GetAttribute("DecodeToken") == token do
			local u = math.clamp((os.clock() - started) / total, 0, 1)
			local settled = math.floor(#text * u)
			local out = {}
			for i = 1, #text do
				local ch = string.sub(text, i, i)
				if i <= settled or ch == " " then
					out[i] = ch
				else
					local k = math.random(1, #SCRAMBLE)
					out[i] = string.sub(SCRAMBLE, k, k)
				end
			end
			label.Text = table.concat(out)
			if u >= 1 then
				label.Text = text
				break
			end
			task.wait(0.03)
		end
	end)
end

-- A soft glassy band of light sweeping across `area` (left to right), for a tab change (the Ken clip at 60 fps: a wide
-- translucent white band, about 0.35 s, the new page showing behind it).
function UIMotion.wipe(area: GuiObject)
	local layer = overlay(area)
	local band = Instance.new("Frame")
	band.Name = "Wipe"
	band.BackgroundColor3 = WHITE
	band.BorderSizePixel = 0
	band.Size = UDim2.fromScale(0.45, 1)
	band.Position = UDim2.fromScale(-0.45, 0)
	band.ZIndex = 50
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.55), NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = band
	band.Parent = layer
	local run = tween(band, 0.36, { Position = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	run.Completed:Once(function()
		band:Destroy()
	end)
end

function UIMotion.countUp(label: TextLabel, to: number, seconds: number?, format: ((number) -> string)?)
	local value = Instance.new("NumberValue")
	value.Value = 0
	local show = format or function(n: number): string
		return tostring(math.floor(n + 0.5))
	end
	value.Changed:Connect(function(n)
		label.Text = show(n)
	end)
	label.Text = show(0)
	local run = tween(value, seconds or 0.6, { Value = to }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	run.Completed:Once(function()
		label.Text = show(to)
		value:Destroy()
	end)
end

-- A four-point star (two thin crossed bars).
local function star(parent: Instance, at: UDim2, size: number, colour: Color3): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Sparkle"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = at
	holder.Size = UDim2.fromOffset(size, size)
	holder.ZIndex = 60
	for _, rot in ipairs({ 0, 90 }) do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = colour
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.new(1, 0, 0, math.max(2, size * 0.16))
		bar.Rotation = rot
		bar.ZIndex = 60
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = bar
		bar.Parent = holder
	end
	holder.Parent = parent
	return holder
end

function UIMotion.sparkle(parent: Instance, at: UDim2, count: number?, colour: Color3?)
	for index = 1, count or 4 do
		local offset = UDim2.fromOffset(math.random(-40, 40), math.random(-26, 26))
		local s = star(parent, at + offset, math.random(10, 20), colour or WHITE)
		local scale = Instance.new("UIScale")
		scale.Scale = 0
		scale.Parent = s
		local delay = (index - 1) * 0.06
		tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, delay)
		tween(s, 0.5, { Rotation = 90 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, delay)
		task.delay(delay + 0.3, function()
			local out = tween(scale, 0.22, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			out.Completed:Once(function()
				s:Destroy()
			end)
		end)
	end
end

-- Whether the player is on a touch screen with no keyboard (no hover there).
function UIMotion.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

return UIMotion
