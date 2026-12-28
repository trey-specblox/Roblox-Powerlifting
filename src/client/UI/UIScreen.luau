--!strict
--[[
	UIScreen
	Client / UI

	ONE STYLE, MANY PERSONALITIES for the full menus (user 2026-11-29, overnight: "the same style with different
	personalities like the medal clip i showed"; References/UI Study.md: in the Ken clip the phone is a phone, the ATM is
	an ATM, the store is a magazine cover, all in one look; big menus go full screen and the HUD steps aside; titles are
	big, cut-out "ransom" lettering; things pop, shine and sparkle as they open).

	UIScreen.adopt(gui, holder, options) takes a menu built with UIStyle.panel (its holder, with its "Tag" title and its
	"Back" button) and gives it, without touching the menu's own code:

		BACKDROP     a full-screen dark backdrop and a blur behind it (its own ScreenGui), tinted with the screen's accent,
		             with the screen's picture large and faint in a corner; the menu is raised above every other screen
		             while open, so the HUD, coins and banners don't show
		TITLE        the old title tag swapped for big cut-out lettering (each letter its own tilted white or black box) with
		             the screen's picture beside it
		PERSONALITY  a frame round the panel that makes it a thing: "locker" (steel, vents, handle, CENTRAL plate),
		             "card" (an athlete's ID card on a red lanyard), "board" (a gold championship board with stars),
		             "departures" (a black departures board with screws), "store" (a shop front: striped awning,
		             CENTRAL GEAR CO. sign, wooden counter), "map" (a paper map with a route, a pin and a compass),
	             "deck" (a black DJ deck casing with party lights and a CENTRAL SOUND plate)
		MOTION       on opening: the backdrop fades in, the panel springs up, the title's letters pop in one after another,
		             a shine crosses the panel and a few sparkles pop by the title (UIMotion); every button lifts under the
		             mouse; options.onOpen() lets the menu pop its own tiles in
		SOUND        options.sound (a MeetSoundConfig cue) plays as it opens (the locker's metal clank, the card's chalk clap)

	The menu still opens and closes itself (holder.Visible) and MenuKeys still switches its screen off on a lifter's turn:
	this follows both. Looks only.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local GuiService = game:GetService("GuiService")
local MeetSoundConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MeetSoundConfig"))
local C = UIStyle.Colours
local tween = UIMotion.tween

local UIScreen = {}

export type Options = {
	title: string,
	accent: Color3?,
	icon: string?, -- the screen's picture (the bottom bar's), beside the title and faint on the backdrop
	personality: string?, -- "locker" | "card" | "board" | "departures" | "store" | "map" | "deck" | "clipboard"
	sound: string?, -- a MeetSoundConfig cue
	button: string?, -- the bottom bar button it opens from (HudBar id): the panel grows out of it and shrinks back in
	-- The DEFAULT (nil or true): no full-screen backdrop or blur; the stripes and the faint big picture go INSIDE the
	-- panel, behind its contents, and the game stays in view round it (TELEPORT first, user 2026-11-29: "put the
	-- background behind the options ... the teleport panel is too small for the whole screen to be covered by the
	-- background"; then every menu: "do the same thing for the other ui's ... the background"). false: the old
	-- full-screen backdrop and blur.
	inPanel: boolean?,
	-- In the panel: where its faint big picture goes, in a CLEAR part of the panel (nothing of the menu's own over it):
	-- { at = UDim2, size = UDim2 } (centre and size, shares of the panel), or false for none. Default: middle right.
	picture: any?,
	-- In the panel: which two corners get the slash lines, clear of the menu's text: "topRight" (default: top right and
	-- bottom left, "\\" lines) or "topLeft" (top left and bottom right, "/" lines).
	corners: string?,
	onOpen: (() -> ())?,
}

local OPEN_ORDER = 40
local INK = Color3.fromRGB(12, 12, 16)
local WHITE = Color3.fromRGB(250, 250, 250)
local TITLE_H = 66
-- each letter's tilt and drop, repeating (a fixed pattern, so a title looks the same every time)
local TILTS = { -6, 4, -3, 7, -5, 2, -7, 5, -2, 6 }
local DROPS = { 0, 6, -4, 3, -6, 5, 0, -3, 4, -5 }

local function make(className: string, props: { [string]: any }): any
	local made = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			(made :: any)[key] = value
		end
	end
	made.Parent = props.Parent
	return made
end

local function corner(target: GuiObject, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius), Parent = target })
end

local function stroke(target: GuiObject, thickness: number, colour: Color3?)
	make("UIStroke", { Thickness = thickness, Color = colour or INK, Parent = target })
end

-- The cut-out title: each letter in its own tilted box, white on black and black on white in turn.
local function ransomTitle(parent: Instance, text: string, icon: string?, accent: Color3): (Frame, { GuiObject })
	local holder = make("Frame", { Name = "ScreenTitle", BackgroundTransparency = 1, Position = UDim2.fromOffset(-34, -92),
		Size = UDim2.fromOffset(10, TITLE_H + 30), ZIndex = 20, Parent = parent })
	local x = 0
	local pieces: { GuiObject } = {}
	if icon then
		local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = icon,
			ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(0, -6), Size = UDim2.fromOffset(TITLE_H + 34, TITLE_H + 34),
			ZIndex = 22, Parent = holder })
		table.insert(pieces, picture)
		x = TITLE_H + 26
	end
	local index = 0
	for i = 1, #text do
		local ch = string.sub(text, i, i)
		if ch == " " then
			x += 22
			continue
		end
		index += 1
		local big = index == 1
		local light = index % 2 == 1
		local h = if big then TITLE_H + 10 else TITLE_H - (if index % 3 == 0 then 8 else 0)
		local w = math.floor(h * (if ch == "I" then 0.48 elseif ch == "M" or ch == "W" then 0.9 else 0.72))
		local box = make("Frame", { Name = "Letter" .. index, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x + w / 2, TITLE_H / 2 + 14 + DROPS[(index - 1) % #DROPS + 1]),
			Size = UDim2.fromOffset(w, h), Rotation = TILTS[(index - 1) % #TILTS + 1],
			BackgroundColor3 = if light then WHITE else INK, BorderSizePixel = 0, ZIndex = 21, Parent = holder })
		stroke(box, 3, if light then INK else WHITE)
		make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(),
			Text = ch, TextScaled = true, TextColor3 = if light then INK else WHITE, ZIndex = 22, Parent = box })
		table.insert(pieces, box)
		x += w - 4
	end
	-- two accent slashes after the word
	for k = 0, 1 do
		local slash = make("Frame", { Name = "Slash", AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x + 22 + k * 18, TITLE_H / 2 + 14), Size = UDim2.fromOffset(10, TITLE_H - 6), Rotation = 20,
			BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 21, Parent = holder })
		stroke(slash, 2)
		table.insert(pieces, slash)
	end
	holder.Size = UDim2.fromOffset(x + 70, TITLE_H + 30)
	return holder, pieces
end

-- ---------------------------------------------------------------- the personalities (frames round the panel)
local function locker(holder: Frame, accent: Color3)
	local frame = make("Frame", { Name = "Locker", Position = UDim2.fromOffset(-24, -24), Size = UDim2.new(1, 48, 1, 48),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 10)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(196, 202, 212), Color3.fromRGB(104, 110, 122)),
		Parent = frame })
	-- vents along the top edge (right half) and the bottom edge (left half)
	for k = 0, 6 do
		local vent = make("Frame", { Name = "Vent", Position = UDim2.new(0.55, k * 34, 0, 7), Size = UDim2.fromOffset(26, 9),
			BackgroundColor3 = Color3.fromRGB(38, 40, 48), BorderSizePixel = 0, ZIndex = 0, Parent = frame })
		corner(vent, 4)
		local vent2 = vent:Clone()
		vent2.Position = UDim2.new(0.04, k * 34, 1, -16)
		vent2.Parent = frame
	end
	-- rivets in the corners
	for _, at in ipairs({ UDim2.fromOffset(9, 9), UDim2.new(1, -9, 0, 9), UDim2.new(0, 9, 1, -9), UDim2.new(1, -9, 1, -9) }) do
		local rivet = make("Frame", { Name = "Rivet", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = Color3.fromRGB(230, 232, 236), BorderSizePixel = 0, ZIndex = 0, Parent = frame })
		corner(rivet, 5)
		stroke(rivet, 1, Color3.fromRGB(70, 74, 84))
	end
	-- the handle on the right
	local handle = make("Frame", { Name = "Handle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 12, 0.5, 0),
		Size = UDim2.fromOffset(16, 120), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	corner(handle, 8)
	stroke(handle, 3)
	make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(240, 242, 246), Color3.fromRGB(120, 126, 138)), Parent = handle })
	-- the CENTRAL plate on the bottom edge
	local plate = make("Frame", { Name = "Plate", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(150, 22), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	corner(plate, 4)
	stroke(plate, 2, accent)
	make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(), Text = "CENTRAL",
		TextColor3 = accent, TextSize = 16, ZIndex = 0, Parent = plate })
end

local function card(holder: Frame, accent: Color3)
	-- the red lanyard up to the top of the screen and its metal clip
	for _, side in ipairs({ -1, 1 }) do
		local strap = make("Frame", { Name = "Lanyard", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.72, side * 46, 0, -8),
			Size = UDim2.fromOffset(34, 700), Rotation = side * 6, BackgroundColor3 = Color3.fromRGB(196, 28, 38), BorderSizePixel = 0,
			ZIndex = -1, Parent = holder })
		stroke(strap, 2)
		make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Rotation = 0, FontFace = UIStyle.heading(),
			Text = string.rep("C\nE\nN\nT\nR\nA\nL\n \n", 4), TextColor3 = WHITE, TextSize = 13, TextYAlignment = Enum.TextYAlignment.Bottom,
			ZIndex = -1, Parent = strap })
	end
	local clip = make("Frame", { Name = "Clip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.72, 0, 0, -20),
		Size = UDim2.fromOffset(120, 34), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 2, Parent = holder })
	corner(clip, 8)
	stroke(clip, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(236, 238, 242), Color3.fromRGB(130, 136, 148)), Parent = clip })
	local slot = make("Frame", { Name = "Slot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(70, 10), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2, Parent = clip })
	corner(slot, 5)
	-- the card itself: a white card edge round the panel
	local edge = make("Frame", { Name = "Card", Position = UDim2.fromOffset(-18, -18), Size = UDim2.new(1, 36, 1, 36),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(edge, 20)
	stroke(edge, 3)
	-- (a caption and a holo strip along the bottom edge were tried: hidden behind the panel's edge, Studio 2026-11-29)
	local _ = accent
end

local function board(holder: Frame, accent: Color3)
	local frame = make("Frame", { Name = "Board", Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 6)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 35, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 150, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 210, 90)) }), Parent = frame })
	-- stars at the corners and a ribbon along the bottom
	for _, at in ipairs({ UDim2.fromOffset(10, 10), UDim2.new(1, -10, 0, 10), UDim2.new(0, 10, 1, -10), UDim2.new(1, -10, 1, -10) }) do
		for _, rot in ipairs({ 0, 90 }) do
			local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(18, 4), Rotation = rot + 45,
				BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
			corner(bar, 2)
		end
	end
	local ribbon = make("Frame", { Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(260, 24), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	stroke(ribbon, 2)
	make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(),
		Text = "CENTRAL CHAMPIONSHIP SERIES", TextColor3 = INK, TextSize = 14, ZIndex = 0, Parent = ribbon })
end

local function departures(holder: Frame, _accent: Color3)
	local frame = make("Frame", { Name = "BoardFrame", Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40),
		BackgroundColor3 = Color3.fromRGB(34, 36, 42), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 8)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(70, 74, 84), Color3.fromRGB(22, 24, 30)), Parent = frame })
	for _, at in ipairs({ UDim2.fromOffset(10, 10), UDim2.new(1, -10, 0, 10), UDim2.new(0, 10, 1, -10), UDim2.new(1, -10, 1, -10) }) do
		local screw = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = Color3.fromRGB(170, 174, 184), BorderSizePixel = 0, ZIndex = 0, Parent = frame })
		corner(screw, 5)
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 2),
			Rotation = 35, BackgroundColor3 = Color3.fromRGB(70, 74, 84), BorderSizePixel = 0, ZIndex = 0, Parent = screw })
	end
end

-- A paper map (TELEPORT, user 2026-11-29): a cream map sheet with a faint grid and fold lines, a red dashed route along
-- the bottom edge ending at a pin, and a compass rose on the top-right corner.
local function map(holder: Frame, _accent: Color3)
	local frame = make("Frame", { Name = "Map", Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 8)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(244, 232, 200), Color3.fromRGB(212, 192, 146)),
		Parent = frame })
	local brown = Color3.fromRGB(120, 92, 52)
	for k = 1, 15 do
		make("Frame", { Name = "Grid", Position = UDim2.fromScale(k / 16, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = brown,
			BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	end
	for k = 1, 5 do
		make("Frame", { Name = "Grid", Position = UDim2.fromScale(0, k / 6), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = brown,
			BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	end
	for k = 1, 2 do
		make("Frame", { Name = "Fold", Position = UDim2.new(k / 3, -3, 0, 0), Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = brown,
			BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	end
	-- the route: red dashes along the bottom edge to a pin near the right
	local red = Color3.fromRGB(222, 44, 56)
	for k = 0, 23 do
		make("Frame", { Name = "Route", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.06 + k * 0.034, 0, 1, -10),
			Size = UDim2.fromOffset(14, 4), Rotation = if k % 2 == 0 then 4 else -4, BackgroundColor3 = red, BorderSizePixel = 0,
			ZIndex = 0, Parent = frame })
	end
	local pin = make("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.9, 0, 1, -10),
		Size = UDim2.fromOffset(16, 16), BackgroundColor3 = red, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = pin })
	stroke(pin, 2)
	-- the compass rose on the top-right corner
	local rose = make("Frame", { Name = "Compass", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(74, 74), BackgroundColor3 = Color3.fromRGB(250, 244, 226), BorderSizePixel = 0, ZIndex = 3,
		Parent = frame })
	make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = rose })
	stroke(rose, 3)
	for _, spec in ipairs({ { 0, red }, { 90, INK }, { 45, brown }, { 135, brown } }) do
		local long = spec[1] % 90 == 0
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(if long then 8 else 5, if long then 58 else 40), Rotation = spec[1], BackgroundColor3 = spec[2],
			BorderSizePixel = 0, ZIndex = 3, Parent = rose })
	end
	make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(30, 24), FontFace = UIStyle.heading(), Text = "N", TextColor3 = INK, TextSize = 22,
		TextStrokeColor3 = WHITE, TextStrokeTransparency = 0, ZIndex = 3, Parent = rose })
end

-- A shop front: a red and white striped awning along the top with a scalloped edge, and a dark wooden counter frame.
local function store(holder: Frame, accent: Color3)
	local frame = make("Frame", { Name = "Counter", Position = UDim2.fromOffset(-18, -10), Size = UDim2.new(1, 36, 1, 28),
		BackgroundColor3 = Color3.fromRGB(92, 58, 34), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 8)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(140, 92, 56), Color3.fromRGB(70, 42, 24)), Parent = frame })
	local awning = make("Frame", { Name = "Awning", Position = UDim2.fromOffset(-26, -46), Size = UDim2.new(1, 52, 0, 40),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = false, ZIndex = 2, Parent = holder })
	stroke(awning, 3)
	local stripes = 16
	for k = 0, stripes - 1 do
		local red = k % 2 == 0
		make("Frame", { Name = "Stripe", Position = UDim2.fromScale(k / stripes, 0), Size = UDim2.new(1 / stripes, 0, 1, 0),
			BackgroundColor3 = if red then Color3.fromRGB(214, 36, 46) else WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = awning })
		local scallop = make("Frame", { Name = "Scallop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((k + 0.5) / stripes, 0, 1, 0),
			Size = UDim2.new(1 / stripes, 0, 0, 22), BackgroundColor3 = if red then Color3.fromRGB(214, 36, 46) else WHITE,
			BorderSizePixel = 0, ZIndex = 2, Parent = awning })
		make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = scallop })
	end
	local sign = make("Frame", { Name = "Sign", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0, 20),
		Size = UDim2.fromOffset(210, 30), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 3, Parent = awning })
	corner(sign, 6)
	stroke(sign, 2, accent)
	make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(), Text = "CENTRAL GEAR CO.",
		TextColor3 = accent, TextSize = 17, ZIndex = 3, Parent = sign })
end

-- A DJ hype deck (EMOTES, user 2026-11-29: "in the style of the others, but with its own personality"): a glossy black
-- deck casing, a shine along its top edge, a row of party lights along the bottom edge, rubber feet, and a CENTRAL SOUND
-- plate. The speakers, the record and the pads are the menu's own (EmoteWheel).
local function deck(holder: Frame, accent: Color3)
	local frame = make("Frame", { Name = "Deck", Position = UDim2.fromOffset(-22, -22), Size = UDim2.new(1, 44, 1, 44),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 16)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(64, 64, 76), Color3.fromRGB(12, 12, 16)), Parent = frame })
	local gloss = make("Frame", { Name = "Gloss", Position = UDim2.fromOffset(16, 4), Size = UDim2.new(1, -32, 0, 10),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = frame })
	corner(gloss, 5)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1), Parent = gloss })
	-- party lights along the bottom edge, accent and pink in turn
	local pink = Color3.fromRGB(255, 96, 196)
	for k = 0, 21 do
		local light = make("Frame", { Name = "Light", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.04 + k * 0.0438, 0, 1, -11),
			Size = UDim2.fromOffset(10, 10), BackgroundColor3 = if k % 2 == 0 then accent else pink, BorderSizePixel = 0, ZIndex = 0,
			Parent = frame })
		make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = light })
		make("UIShadow", { Color = light.BackgroundColor3, BlurRadius = UDim.new(0, 8), Transparency = 0.4, Parent = light })
	end
	-- rubber feet
	for _, x in ipairs({ 0.08, 0.92 }) do
		local foot = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 1, -2),
			Size = UDim2.fromOffset(70, 12), BackgroundColor3 = Color3.fromRGB(26, 26, 30), BorderSizePixel = 0, ZIndex = -1, Parent = frame })
		corner(foot, 4)
		stroke(foot, 2)
	end
	-- the plate on the top edge, right of the title
	local plate = make("Frame", { Name = "Plate", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0, 0),
		Size = UDim2.fromOffset(200, 26), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2, Parent = frame })
	corner(plate, 6)
	stroke(plate, 2, accent)
	make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(), Text = "CENTRAL SOUND",
		TextColor3 = accent, TextSize = 16, ZIndex = 2, Parent = plate })
end

-- A coach's clipboard (QUESTS, user 2026-12-24): a brown board with worn edges and a big steel clip on its top edge.
local function clipboard(holder: Frame, _accent: Color3)
	local frame = make("Frame", { Name = "Clipboard", Position = UDim2.fromOffset(-22, -26), Size = UDim2.new(1, 44, 1, 50),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = holder })
	corner(frame, 18)
	stroke(frame, 3)
	make("UIGradient", { Rotation = 70, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(196, 142, 86)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(164, 110, 62)), ColorSequenceKeypoint.new(1, Color3.fromRGB(116, 72, 38)) }), Parent = frame })
	local steel = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 244, 248)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(176, 182, 194)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(104, 110, 124)) })
	-- the clip: the lever standing up behind, the wide jaw on the edge, two rivets
	local lever = make("Frame", { Name = "Lever", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -20), Size = UDim2.fromOffset(120, 34),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 1, Parent = holder })
	corner(lever, 16)
	stroke(lever, 3)
	make("UIGradient", { Rotation = 90, Color = steel, Parent = lever })
	local hole = make("Frame", { Name = "Hole", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2, Parent = lever })
	corner(hole, 9)
	local jaw = make("Frame", { Name = "Jaw", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(280, 34),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = holder })
	corner(jaw, 8)
	stroke(jaw, 3)
	make("UIGradient", { Rotation = 90, Color = steel, Parent = jaw })
	for _, x in ipairs({ 0.08, 0.92 }) do
		local rivet = make("Frame", { Name = "Rivet", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = Color3.fromRGB(120, 126, 140), BorderSizePixel = 0, ZIndex = 3, Parent = jaw })
		corner(rivet, 6)
		stroke(rivet, 2)
	end
	make("TextLabel", { Name = "Maker", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(), Text = "CENTRAL",
		TextColor3 = Color3.fromRGB(60, 64, 76), TextSize = 16, ZIndex = 3, Parent = jaw })
end

local PERSONALITIES: { [string]: (Frame, Color3) -> () } = {
	locker = locker, card = card, board = board, departures = departures, store = store, map = map, deck = deck,
	clipboard = clipboard,
}

--[[
	Gives the menu its full-screen look and its motion (see the top). `gui` is the menu's ScreenGui, `holder` its panel
	(UIStyle.panel's holder, with "Tag" and "Back").
]]
-- The full menu open now. Only one at a time (Studio 2026-12-21: E at the shop while Daily Rewards was open stacked the two).
local openHolder: Frame? = nil

-- A full menu with a look of its own (the battle pass) opened its `screen` frame: whatever full menu was open shuts, and
-- the next one to open shuts this one (`screen.Visible` goes off). Studio 2026-12-27: STATS opened over the pass.
function UIScreen.took(screen: Frame)
	local other = openHolder
	openHolder = screen
	if other and other ~= screen and other.Parent then
		other.Visible = false
	end
end

-- Closes the full menu that is open, if any (a meet's weight choice needs the screen).
function UIScreen.closeOpen()
	local holder = openHolder
	if holder and holder.Parent then
		holder.Visible = false
	end
end

function UIScreen.adopt(gui: ScreenGui, holder: Frame, options: Options)
	local accent = options.accent or C.yellow
	local player = Players.LocalPlayer
	local restOrder = gui.DisplayOrder
	-- (its personality is drawn round a plain box, not the cut-corner panel)
	UIStyle.plainPanel(holder)

	-- The backdrop, its own screen just under the menu.
	local back = make("ScreenGui", { Name = gui.Name .. "Backdrop", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = OPEN_ORDER - 1, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local shade = make("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0, BorderSizePixel = 0, Parent = back })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(26, 32, 70), Color3.fromRGB(6, 8, 18)), Parent = shade })
	UIStyle.toTheGlass(shade)
	local inPanel = options.inPanel ~= false
	if inPanel then
		-- the backdrop's screen stays (the growing box and the streaks are drawn on it), with nothing filling it
		shade.Visible = false
	end
	-- slanted bands in the accent colour
	for k = 0, 2 do
		local band = make("Frame", { Name = "Band", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.15 + k * 0.33, 0.5),
			Size = UDim2.new(0, 90 - k * 25, 2, 0), Rotation = 24, BackgroundColor3 = accent, BackgroundTransparency = 0.9,
			BorderSizePixel = 0, Parent = shade })
		band.ZIndex = 1
	end
	if options.icon then
		make("ImageLabel", { Name = "Watermark", BackgroundTransparency = 1, Image = options.icon, ImageTransparency = 0.88,
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 40, 1, 40), Size = UDim2.fromScale(0.45, 0.6),
			ScaleType = Enum.ScaleType.Fit, Rotation = -10, ZIndex = 2, Parent = shade })
	end
	back.Parent = player:WaitForChild("PlayerGui")
	--[[
		In the panel (References/UI Study.md, "Background lines", 2026-11-29; user: "you cant really see the items in the
		background, because of the lines ... study the opacity of the lines, and how the lines are animated"): in the Ken
		clip the lines live at the EDGES and fade to nothing toward the middle, the big faint picture sits in the clear
		middle with nothing drawn over it, and the lines streak in bright as a menu opens, then settle faint. So:
		  the panel's grid fades out toward the middle (each line fainter the nearer the centre it is, and along its length)
		  thin slash lines in two corner clusters (top-right, bottom-left), each fading out toward the middle
		  the big faint picture ABOVE the grid and the lines, below the menu's own contents
		  on opening the slashes slide in bright and settle; the picture fades up after them; while open the slashes drift
	]]
	local backdrop: { open: () -> (), close: () -> () }? = nil
	if inPanel then
		local body = holder:FindFirstChild("Body")
		if body and body:IsA("GuiObject") then
			local w = if holder.Size.X.Scale == 0 and holder.Size.X.Offset > 0 then holder.Size.X.Offset else 1000
			local h = if holder.Size.Y.Scale == 0 and holder.Size.Y.Offset > 0 then holder.Size.Y.Offset else 600
			-- the grid: under everything, gone in the middle
			local grid = body:FindFirstChild("Grid")
			if grid and grid:IsA("GuiObject") then
				grid.ZIndex = 0
				for _, line in ipairs(grid:GetChildren()) do
					if line:IsA("Frame") then
						local vertical = line.Name == "V"
						local at = if vertical then line.Position.X.Offset / w else line.Position.Y.Offset / h
						local edge = math.clamp(math.abs(at - 0.5) * 2, 0, 1)
						line.ZIndex = 0
						line.BackgroundTransparency = 1 - 0.2 * edge * edge
						make("UIGradient", { Rotation = if vertical then 90 else 0, Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(0.5, 1),
							NumberSequenceKeypoint.new(0.7, 0.7), NumberSequenceKeypoint.new(1, 0) }), Parent = line })
					end
				end
			end
			local pattern = make("Frame", { Name = "Pattern", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true, ZIndex = 0, Parent = body })
			-- the corner slashes, "\" lines cutting the top-right and bottom-left corners (titles and labels sit top left,
			-- Studio 2026-11-29: "/" lines in the top-left corner ran through "PICK A PLACE"): { x (share of the width,
			-- placed so the bright end lands just inside its corner; a line is 1.3 panel heights long), thickness, white?,
			-- resting transparency }
			type Slash = { frame: Frame, home: UDim2, rest: number, away: UDim2, drift: UDim2 }
			local slashes: { Slash } = {}
			-- "topLeft" mirrors it all left to right ("/" lines)
			local mirror = options.corners == "topLeft"
			local function mx(share: number): number
				return if mirror then 1 - share else share
			end
			local function cluster(corner: string)
				local top = corner == "topRight"
				local nudge = 58 + 0.27 * (h - 620) -- (keeps the bright end near the corner on taller or shorter panels)
				local specs = if top
					then { { 1.07, 3, true, 0.2 }, { 1.04, 16, false, 0.6 }, { 1.01, 2, true, 0.35 } }
					else { { -0.07, 3, true, 0.2 }, { -0.04, 16, false, 0.6 }, { -0.01, 2, true, 0.35 } }
				for _, spec in ipairs(specs) do
					local offset = if top then nudge - 58 else 58 - nudge
					local home = UDim2.new(mx(spec[1]), if mirror then -offset else offset, if top then 0.55 else 0.45, 0)
					local line = make("Frame", { Name = "Slash", AnchorPoint = Vector2.new(0.5, 0.5), Position = home,
						Size = UDim2.new(0, spec[2], 1.3, 0), Rotation = if mirror then 24 else -24,
						BackgroundColor3 = if spec[3] then WHITE else accent,
						BackgroundTransparency = spec[4], BorderSizePixel = 0, ZIndex = 0, Parent = pattern })
					-- bright at the corner end, gone before the middle (the gradient turns with the line)
					make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(if top
						then { NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.14, 0.45), NumberSequenceKeypoint.new(0.24, 1),
							NumberSequenceKeypoint.new(1, 1) }
						else { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.76, 1), NumberSequenceKeypoint.new(0.86, 0.45),
							NumberSequenceKeypoint.new(1, 0) }), Parent = line })
					table.insert(slashes, { frame = line, home = home, rest = spec[4],
						away = UDim2.fromOffset((if top then 120 else -120) * (if mirror then -1 else 1), if top then -60 else 60),
						drift = UDim2.fromOffset((if top then -10 else 10) * (if mirror then -1 else 1), if top then 5 else -5) })
				end
			end
			cluster("topRight")
			cluster("bottomLeft")
			-- the picture, in the clear middle-right, above the grid and the slashes
			local picture: ImageLabel? = nil
			local PICTURE_REST = 0.78
			local place = if type(options.picture) == "table" then options.picture else nil
			local pictureSize: UDim2 = if place and place.size then place.size else UDim2.fromScale(0.42, 0.85)
			if options.icon and options.picture ~= false then
				picture = make("ImageLabel", { Name = "Watermark", BackgroundTransparency = 1, Image = options.icon,
					ImageTransparency = PICTURE_REST, AnchorPoint = Vector2.new(0.5, 0.5),
					Position = if place and place.at then place.at else UDim2.fromScale(0.74, 0.55),
					Size = pictureSize, ScaleType = Enum.ScaleType.Fit, Rotation = -8, ZIndex = 0, Parent = pattern })
				make("UISizeConstraint", { MaxSize = Vector2.new(420, 420), Parent = picture })
			end
			local drifts: { Tween } = {}
			backdrop = {
				open = function()
					for _, d in ipairs(drifts) do
						d:Cancel()
					end
					table.clear(drifts)
					for index, slash in ipairs(slashes) do
						-- in from beyond its corner, bright, then settling faint (0.55 s), then drifting along itself
						slash.frame.Position = slash.home + slash.away
						slash.frame.BackgroundTransparency = 0
						local delay = 0.04 + (index % 3) * 0.05
						tween(slash.frame, 0.3, { Position = slash.home }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, delay)
						tween(slash.frame, 0.7, { BackgroundTransparency = slash.rest }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out,
							delay + 0.15)
						task.delay(delay + 0.35, function()
							if not holder.Visible then
								return
							end
							local drift = TweenService:Create(slash.frame, TweenInfo.new(3 + (index % 3) * 0.6, Enum.EasingStyle.Sine,
								Enum.EasingDirection.InOut, -1, true), { Position = slash.home + slash.drift })
							drift:Play()
							table.insert(drifts, drift)
						end)
					end
					if picture then
						-- the picture comes up as the lines settle, a little larger than it starts
						picture.ImageTransparency = 1
						picture.Size = UDim2.fromScale(pictureSize.X.Scale * 0.9, pictureSize.Y.Scale * 0.9)
						tween(picture, 0.6, { ImageTransparency = PICTURE_REST, Size = pictureSize }, Enum.EasingStyle.Quad,
							Enum.EasingDirection.Out, 0.3)
					end
				end,
				close = function()
					for _, d in ipairs(drifts) do
						d:Cancel()
					end
					table.clear(drifts)
				end,
			}
		end
	end

	-- The title.
	local oldTag = holder:FindFirstChild("Tag")
	if oldTag and oldTag:IsA("GuiObject") then
		oldTag.Visible = false
	end
	local title, pieces = ransomTitle(holder, options.title, options.icon, accent)

	-- The personality.
	local skin = PERSONALITIES[options.personality or ""]
	if skin then
		skin(holder, accent)
	end

	-- Every button lifts under the mouse.
	UIMotion.hoverAll(holder)

	local opener: Sound? = nil
	local cue = options.sound and MeetSoundConfig.Cues[options.sound]
	if cue then
		opener = make("Sound", { Name = "Open", SoundId = cue.id, Volume = 0.35, Parent = back })
	end

	--[[
		From the Ken clip at 60 fps (References/UI Study.md, "Frame by frame"): a menu grows OUT of the hotbar button that
		opened it (0.17 s) and shrinks back INTO it when it closes (0.1 s); diagonal white and yellow streaks fly across as
		it opens and a thin light line runs across the panel; sparkles keep twinkling while it is open; the yellow (buy)
		buttons get a shine every few seconds. The growing box is a "ghost" drawn on the backdrop's screen (the panel itself
		keeps its fit-to-screen place).
	]]
	local function rectOf(item: GuiObject): (Vector2, Vector2)
		local screen = item:FindFirstAncestorOfClass("ScreenGui")
		local inset = if screen and not screen.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero
		return item.AbsolutePosition + inset, item.AbsoluteSize
	end
	local function buttonRect(): (Vector2?, Vector2?)
		if options.button == nil then
			return nil, nil
		end
		local HudBar = require(script.Parent:WaitForChild("HudBar")) :: any
		local button = HudBar.button(options.button)
		if button and button:IsA("GuiObject") and button.AbsoluteSize.X > 0 then
			return rectOf(button)
		end
		return nil, nil
	end
	local function ghost(fromPos: Vector2, fromSize: Vector2, toPos: Vector2, toSize: Vector2, seconds: number, fadeAfter: boolean)
		local box = make("Frame", { Name = "Ghost", Position = UDim2.fromOffset(fromPos.X, fromPos.Y),
			Size = UDim2.fromOffset(fromSize.X, fromSize.Y), BackgroundColor3 = C.navy, BorderSizePixel = 0, ZIndex = 30, Parent = back })
		corner(box, 10)
		local edge = make("UIStroke", { Thickness = 3, Color = accent, Parent = box })
		make("UIShadow", { Color = accent, Offset = UDim2.fromOffset(0, 0), BlurRadius = UDim.new(0, 18), Transparency = 0.4, Parent = box })
		local run = tween(box, seconds, { Position = UDim2.fromOffset(toPos.X, toPos.Y), Size = UDim2.fromOffset(toSize.X, toSize.Y) },
			Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		run.Completed:Once(function()
			if fadeAfter then
				local out = tween(box, 0.14, { BackgroundTransparency = 1 })
				tween(edge, 0.14, { Transparency = 1 })
				out.Completed:Once(function()
					box:Destroy()
				end)
			else
				box:Destroy()
			end
		end)
	end
	-- Speed streaks: thin white and accent bars flying diagonally across the screen.
	local function streaks()
		for k = 1, 6 do
			local white = k % 2 == 1
			local start = UDim2.new(0.75 + math.random() * 0.4, 0, 0.6 + math.random() * 0.5, 0)
			local bar = make("Frame", { Name = "Streak", AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0,
				BackgroundColor3 = if white then WHITE else accent, Rotation = -35,
				Size = UDim2.fromOffset(math.random(160, 320), math.random(3, 7)), Position = start, ZIndex = 25, Parent = back })
			make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0),
				NumberSequenceKeypoint.new(1, 1) }), Parent = bar })
			local fly = tween(bar, 0.32, { Position = start - UDim2.fromScale(0.9, 0.95) }, Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out, (k - 1) * 0.025)
			fly.Completed:Once(function()
				bar:Destroy()
			end)
		end
	end
	-- A thin bright line that runs across the panel once.
	local function lightLine(body: GuiObject)
		-- (in a clipping layer: on the panel itself it ran on past the panel's edge, Studio 2026-11-29)
		local clip = body:FindFirstChild("LightClip")
		if clip == nil then
			clip = make("Frame", { Name = "LightClip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true,
				ZIndex = 49, Parent = body })
		end
		local line = make("Frame", { Name = "LightLine", BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(-0.6, 0, 0.12, 0), Size = UDim2.new(0.6, 0, 0, 2), ZIndex = 49, Parent = clip })
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.85, 0),
			NumberSequenceKeypoint.new(1, 1) }), Parent = line })
		local run = tween(line, 0.3, { Position = UDim2.new(1, 0, 0.12, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.12)
		run.Completed:Once(function()
			line:Destroy()
		end)
	end
	-- While open: a sparkle every so often round the title and the panel's edge, and a shine on each yellow button.
	local openToken = 0
	local function idle(token: number)
		task.spawn(function()
			local tick = 0
			while openToken == token and holder.Visible do
				task.wait(0.55)
				if openToken ~= token or not holder.Visible then
					break
				end
				tick += 1
				if math.random() < 0.5 then
					UIMotion.sparkle(title, UDim2.new(math.random(), 0, 0.5, math.random(-30, 30)), 1,
						if math.random() < 0.5 then WHITE else accent)
				else
					local edgeX = if math.random() < 0.5 then 0 else 1
					UIMotion.sparkle(holder, UDim2.new(edgeX, 0, math.random(), 0), 1, accent)
				end
				if tick % 7 == 0 then
					for _, d in ipairs(holder:GetDescendants()) do
						if d:IsA("GuiButton") and d.Visible and d.BackgroundTransparency < 0.5 and d.BackgroundColor3 == C.yellow then
							UIMotion.shine(d)
						end
					end
				end
			end
		end)
	end

	-- In the panel, the game shows round the menu, so the news lines at the top (RecordNews: meet calls, records) would run
	-- over its title (Studio 2026-11-29): they step aside while it is open and come back as they were.
	local newsHidden: ScreenGui? = nil
	local function hideNews(hide: boolean)
		if not inPanel then
			return
		end
		if hide then
			local news = player:FindFirstChildOfClass("PlayerGui") and player.PlayerGui:FindFirstChild("RecordNews")
			if news and news:IsA("ScreenGui") and news.Enabled then
				news.Enabled = false
				newsHidden = news
			end
		elseif newsHidden then
			newsHidden.Enabled = true
			newsHidden = nil
		end
	end

	local blur: BlurEffect? = nil
	local wasOpen = false
	local fitRest = 1
	local lastRect: { pos: Vector2, size: Vector2 }? = nil
	local function sync()
		local open = holder.Visible and gui.Enabled
		if open then
			back.Enabled = true
		end
		if open == wasOpen then
			return
		end
		wasOpen = open
		openToken += 1
		-- (one full menu at a time, and no "E ..." tile of the world behind it)
		if open then
			local other = openHolder
			openHolder = holder
			if other and other ~= holder and other.Parent then
				other.Visible = false
			end
		elseif openHolder == holder then
			openHolder = nil
		end
		PromptController.hide("Menu " .. gui.Name, open)
		hideNews(open)
		-- the bottom bar steps aside for every full menu (the SHOP is not on the bar)
		local HudBar = require(script.Parent:WaitForChild("HudBar")) :: any
		HudBar.setMenuOpen(gui.Name, open)
		if open then
			gui.DisplayOrder = OPEN_ORDER
			shade.BackgroundTransparency = 1
			-- (solid: at 0.08 the coins and banners still ghosted through, Studio 2026-11-29)
			tween(shade, 0.22, { BackgroundTransparency = 0 })
			if blur == nil and not inPanel then
				blur = make("BlurEffect", { Name = gui.Name .. "Blur", Size = 0, Parent = Lighting })
			end
			if blur then
				tween(blur, 0.25, { Size = 14 })
			end
			-- the panel springs up (through its own fit-to-screen scale, back to the value it has now)
			local fit = holder:FindFirstChild("FitToScreen")
			if fit and fit:IsA("UIScale") then
				local rest = fit.Scale
				fitRest = rest
				fit.Scale = rest * 0.9
				tween(fit, 0.3, { Scale = rest }, Enum.EasingStyle.Back)
			end
			-- the title's letters pop in one after another
			for index, piece in ipairs(pieces) do
				UIMotion.pop(piece, 0.05 + index * 0.035, 0.2)
			end
			local body = holder:FindFirstChild("Body")
			if body and body:IsA("GuiObject") then
				UIMotion.shine(body, 0.25)
			end
			if backdrop then
				backdrop.open()
			end
			UIMotion.sparkle(title, UDim2.new(1, -40, 0.5, 0), 4, accent)
			streaks()
			if body and body:IsA("GuiObject") then
				lightLine(body)
			end
			idle(openToken)
			-- the box growing out of its button (measured once the panel is laid out at its resting size)
			task.delay(0.02, function()
				local fromPos, fromSize = buttonRect()
				local fit = holder:FindFirstChild("FitToScreen")
				local ratio = if fit and fit:IsA("UIScale") and fit.Scale > 0 then fitRest / fit.Scale else 1
				local size = holder.AbsoluteSize * ratio
				local pos, now = rectOf(holder)
				local centre = pos + now / 2
				local toPos = centre - size / 2
				lastRect = { pos = toPos, size = size }
				if fromPos and fromSize then
					ghost(fromPos, fromSize, toPos, size, 0.17, true)
				end
			end)
			if opener then
				SoundService:PlayLocalSound(opener)
			end
			if options.onOpen then
				task.spawn(options.onOpen)
			end
		else
			gui.DisplayOrder = restOrder
			if backdrop then
				backdrop.close()
			end
			if blur then
				blur:Destroy()
				blur = nil
			end
			-- shrinks back into its button (0.1 s) while the backdrop fades
			local toPos, toSize = buttonRect()
			if lastRect and toPos and toSize and gui.Enabled then
				ghost(lastRect.pos, lastRect.size, toPos, toSize, 0.12, false)
			end
			local fade = tween(shade, 0.14, { BackgroundTransparency = 1 })
			fade.Completed:Once(function()
				if not wasOpen then
					back.Enabled = false
				end
			end)
		end
	end
	holder:GetPropertyChangedSignal("Visible"):Connect(sync)
	gui:GetPropertyChangedSignal("Enabled"):Connect(sync)
	sync()
end

return UIScreen
