--!strict
--[[
	EventBannerArt
	Server / World

	The printed art of an event banner, drawn on a banner's cloth: a championship graphic instead of a plain wall with
	a word on it (user 2026-12-08, with a design brief and reference event logos: "give these banners more design").
	The brief, kept to: an event-logo panel built round a large central emblem; the event's name the biggest word,
	CENTRAL above it as the supporting word, a small ribbon under it; real powerlifting imagery (a loaded bar with
	competition plates and collars across the whole banner, a plate behind the title); a framed shape (thick border,
	gold inset line, corner bolts); a subtle background (speed stripes, faint plates, a soft shade from top to
	bottom); the sides filled (the bar's plates, stars); purple, gold, white and near-black. An ORIGINAL CENTRAL
	design: the references were a real federation's event logos and were used for the style only.

	It is a SurfaceGui of plain frames and letters (no image to upload), lit by the hall's lights like printed cloth
	(LightInfluence 1), on the faces asked for. TWO LAYOUTS, picked by the cloth's shape: WIDE for a long hanging
	banner (drawn for 34 x 8 studs: 1700 x 400 in its own units) and TALL for a stage backdrop (drawn for 28 x 15
	studs: 1120 x 600). Either is fitted to the cloth's height and centred; the frame follows the cloth's real width.
]]

local EventBannerArt = {}

export type Spec = {
	title: string, -- the biggest word: "NATIONALS"
	top: string?, -- the supporting word above it (CENTRAL)
	ribbon: string?, -- the small line on the ribbon under it
	main: Color3?, -- the banner's colour (deep royal purple)
	deep: Color3?, -- its dark shade (panels behind the words)
}

local MAX_PIXELS_PER_STUD = 32
local MAX_LETTER_PIXELS = 96 -- (a letter may be 100 pixels high at most; the title's box sets the canvas's fineness)
local GOLD = Color3.fromRGB(244, 194, 52)
local GOLD_DARK = Color3.fromRGB(196, 144, 24)
local WHITE = Color3.fromRGB(250, 248, 242)
local INK = Color3.fromRGB(16, 12, 24)
local STEEL = Color3.fromRGB(170, 176, 188)
local PURPLE = Color3.fromRGB(88, 40, 150)
local PURPLE_DEEP = Color3.fromRGB(40, 16, 78)

local CONDENSED = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

--[[
	Draws `spec` on `face` of `cloth`. Returns the SurfaceGui. Anything this drew there before is replaced.
]]
function EventBannerArt.draw(cloth: BasePart, face: Enum.NormalId, spec: Spec): SurfaceGui
	local name = "EventBannerArt_" .. face.Name
	local old = cloth:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local main, deep = spec.main or PURPLE, spec.deep or PURPLE_DEEP

	-- the face's size in studs (Front / Back: X by Y; Left / Right: Z by Y; Top / Bottom: X by Z)
	local size = cloth.Size
	local wide, high = size.X, size.Y
	if face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		wide = size.Z
	elseif face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then
		high = size.Z
	end
	-- the layout: its own width and height, where its pieces go (x from its left edge, y from its top)
	local tall = wide / high < 3
	local L = if tall
		then {
			w = 1120, h = 600, midX = 560, midY = 300,
			faint = { 130, 990 }, faintRadii = { 260, 210, 160 },
			barHalf = 520, plateAt = 400, plateStep = 34, collarAt = 536, starsAt = nil :: { number }?,
			plates = { { GOLD, 150, 30 }, { GOLD, 150, 30 }, { WHITE, 128, 26 }, { Color3.fromRGB(60, 60, 70), 104, 20 } } :: { { any } },
			rings = { 250, 240, 216, 208, 132, 124, 117 }, dotsAt = 228, dot = 6,
			panel = { 200, 222, 920, 382 }, title = { 298, 670, 132 }, top = { 128, 360, 64 }, -- (the panel ends inside the plates)
			ribbon = { 240, 420, 880, 482 }, ribbonText = { 451, 600, 36 }, lowStars = { 500, 560, 620 } :: { number }?, lowStarsY = 530,
		}
		else {
			w = 1700, h = 400, midX = 850, midY = 200,
			faint = { 250, 1450 }, faintRadii = { 230, 190, 150, 60 },
			barHalf = 700, plateAt = 470, plateStep = 30, collarAt = 592, starsAt = { 712, 756, 800 } :: { number }?,
			plates = { { GOLD, 118, 26 }, { GOLD, 118, 26 }, { WHITE, 100, 22 }, { Color3.fromRGB(60, 60, 70), 82, 18 } } :: { { any } },
			rings = { 186, 178, 160, 154, 96, 90, 85 }, dotsAt = 168, dot = 4.5,
			panel = { 470, 128, 1230, 262 }, title = { 198, 720, 112 }, top = { 62, 330, 52 },
			ribbon = { 560, 288, 1140, 338 }, ribbonText = { 313, 550, 30 }, lowStars = nil :: { number }?, lowStarsY = 0,
		}
	local pixelsPerStud = math.floor(math.min(MAX_PIXELS_PER_STUD, MAX_LETTER_PIXELS / (L.title[3] / L.h * high)))
	local W, H = wide * pixelsPerStud, high * pixelsPerStud
	local k = H / L.h -- the layout's own units to pixels
	local left = (W - L.w * k) / 2 -- the layout is centred on the cloth

	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 1
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local function px(v: number): number
		return math.round(v * k)
	end
	-- A box by its corners in the layout's units (or in pixels of the whole face with `raw`).
	local function box(parent: Instance, x0: number, y0: number, x1: number, y1: number, colour: Color3, see: number?, raw: boolean?): Frame
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = colour
		f.BackgroundTransparency = see or 0
		if raw then
			f.Position = UDim2.fromOffset(x0, y0)
			f.Size = UDim2.fromOffset(x1 - x0, y1 - y0)
		else
			f.Position = UDim2.fromOffset(left + px(x0), px(y0))
			f.Size = UDim2.fromOffset(px(x1 - x0), px(y1 - y0))
		end
		f.Parent = parent
		return f
	end
	local function rounded(f: GuiObject, radius: number): GuiObject
		local c = Instance.new("UICorner")
		c.CornerRadius = if radius >= 1000 then UDim.new(0.5, 0) else UDim.new(0, px(radius))
		c.Parent = f
		return f
	end
	local function edged(f: GuiObject, colour: Color3, thick: number, see: number?): GuiObject
		local s = Instance.new("UIStroke")
		s.Color = colour
		s.Thickness = math.max(1, px(thick))
		s.Transparency = see or 0
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = f
		return f
	end
	local function disc(parent: Instance, cx: number, cy: number, r: number, colour: Color3, see: number?): Frame
		return rounded(box(parent, cx - r, cy - r, cx + r, cy + r, colour, see), 1000) :: Frame
	end
	local function words(parent: Instance, cx: number, cy: number, w: number, h: number, text: string, font: Font, colour: Color3,
		outline: Color3?, outlineThick: number?): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(left + px(cx - w / 2), px(cy - h / 2))
		t.Size = UDim2.fromOffset(px(w), px(h))
		t.Text = text
		t.FontFace = font
		t.TextColor3 = colour
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Center
		t.TextYAlignment = Enum.TextYAlignment.Center
		if outline then
			local s = Instance.new("UIStroke")
			s.Color = outline
			s.Thickness = math.max(1, px(outlineThick or 3))
			s.LineJoinMode = Enum.LineJoinMode.Round
			s.Parent = t
		end
		t.Parent = parent
		return t
	end

	-- the cloth: the banner's colour, lighter at the top
	local back = box(gui, 0, 0, W, H, Color3.new(1, 1, 1), 0, true)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(main:Lerp(Color3.new(1, 1, 1), 0.10), main:Lerp(Color3.new(0, 0, 0), 0.28))
	shade.Parent = back
	-- speed stripes and faint plates, hardly there
	local stripeStep = px(60)
	for i = -8, math.ceil(W / stripeStep) + 2 do
		local s = box(gui, i * stripeStep, -H * 0.3, i * stripeStep + px(22), H * 1.3, Color3.new(1, 1, 1), 0.965, true)
		s.Rotation = 29
	end
	for _, cx in ipairs(L.faint) do
		for _, r in ipairs(L.faintRadii) do
			local ring = disc(gui, cx, L.midY, r, Color3.new(1, 1, 1), 1)
			edged(ring, Color3.new(1, 1, 1), 10, 0.92)
		end
	end
	-- the frame: a thick dark border, a gold line inside it, a thin dark one inside that, a bolt in each corner
	local b1, b2, b3 = px(7), px(17), px(27)
	edged(box(gui, b1, b1, W - b1, H - b1, INK, 1, true), INK, 14)
	edged(box(gui, b2, b2, W - b2, H - b2, GOLD, 1, true), GOLD, 6)
	edged(box(gui, b3, b3, W - b3, H - b3, deep, 1, true), deep, 3)
	for _, corner in ipairs({ { px(40), px(40) }, { W - px(40), px(40) }, { px(40), H - px(40) }, { W - px(40), H - px(40) } }) do
		local r = px(11)
		local bolt = rounded(box(gui, corner[1] - r, corner[2] - r, corner[1] + r, corner[2] + r, GOLD, 0, true), 1000)
		edged(bolt, INK, 3)
		local r2 = px(4)
		rounded(box(gui, corner[1] - r2, corner[2] - r2, corner[1] + r2, corner[2] + r2, INK, 0, true), 1000)
	end
	-- the loaded bar across the banner: shaft, competition plates, collars, stars beyond them
	local mx, my = L.midX, L.midY
	edged(box(gui, mx - L.barHalf, my - 7, mx + L.barHalf, my + 7, STEEL), INK, 3)
	for _, side in ipairs({ -1, 1 }) do
		local x = mx + side * L.plateAt
		for i, plate in ipairs(L.plates) do
			local xa = x + side * (i - 1) * L.plateStep
			edged(rounded(box(gui, xa - plate[3] / 2, my - plate[2], xa + plate[3] / 2, my + plate[2], plate[1]), 6), INK, 4)
		end
		local xe = mx + side * L.collarAt
		edged(box(gui, xe - 10, my - 24, xe + 10, my + 24, STEEL), INK, 3)
		for n, off in ipairs(L.starsAt or {}) do
			local big = n == 2
			words(gui, mx + side * off, my - 2, if big then 44 else 32, if big then 44 else 32, "★", HEAVY, GOLD)
		end
	end
	-- the centre emblem: a competition plate behind the title
	local ringColours = { INK, GOLD, INK, deep, GOLD_DARK, INK, deep }
	for i, r in ipairs(L.rings) do
		disc(gui, mx, my, r, ringColours[i])
	end
	for n = 0, 15 do
		local a = math.rad(n * 22.5 + 11.25)
		disc(gui, mx + L.dotsAt * math.cos(a), my + L.dotsAt * math.sin(a), L.dot, INK)
	end
	-- the title's panel (a dark backing with a gold line), the supporting word above it, the title, the ribbon
	local p = L.panel
	rounded(box(gui, p[1], p[2], p[3], p[4], INK), 10)
	edged(rounded(box(gui, p[1] + 8, p[2] + 8, p[3] - 8, p[4] - 8, deep), 8), GOLD, 4)
	if spec.top and spec.top ~= "" then
		words(gui, mx, L.top[1], L.top[2], L.top[3], spec.top, HEAVY, GOLD, INK, 5)
	end
	words(gui, mx + 4, L.title[1] + 5, L.title[2], L.title[3], spec.title, CONDENSED, INK)
	words(gui, mx, L.title[1], L.title[2], L.title[3], spec.title, CONDENSED, WHITE, GOLD_DARK, 3)
	if spec.ribbon and spec.ribbon ~= "" then
		local r = L.ribbon
		for _, side in ipairs({ -1, 1 }) do
			local xe = if side < 0 then r[1] else r[3]
			edged(box(gui, math.min(xe, xe + side * 34), r[2] + 10, math.max(xe, xe + side * 34), r[4] + 10, GOLD_DARK), INK, 3)
		end
		edged(box(gui, r[1], r[2], r[3], r[4], GOLD), INK, 4)
		words(gui, mx, L.ribbonText[1], L.ribbonText[2], L.ribbonText[3], spec.ribbon, HEAVY, deep)
	end
	for n, x in ipairs(L.lowStars or {}) do
		local big = n == 2
		words(gui, x, L.lowStarsY, if big then 46 else 34, if big then 46 else 34, "★", HEAVY, GOLD)
	end

	gui.Parent = cloth
	return gui
end

return EventBannerArt
