--!strict
--[[
	HudBar
	Client / UI

	ONE MENU BAR (user 2026-11-28: our screens are "very basic and boxy" and "can lead to confusion and overwhelm players";
	References/UI Study.md, from the user's Ken clip: menus open from one tidy hotbar at the bottom, not a wall of side
	boxes whose key hints run into the next box). Every side menu's old left-edge tab (MEETS, STATS, TELEPORT, INVENTORY,
	EMOTES, RANKS, PASS, ADMIN) becomes a square button on this bar, bottom centre, in a fixed order:

		- a dark tile with the menu's name in bold upright type and a coloured foot (its own colour);
		- its key in a small white badge on the top edge (computer only; with a controller the whole bar shows one Y, the way
		  up to it, UI/GamepadMenus);
		- it lifts and outlines under the mouse, springs when pressed, and stays outlined in yellow while its menu is open.

	How a menu joins: HudBar.add(tab, options) with the menu's existing tab button and its own toggle. The old tab is kept
	hidden (anything that later shows or hides it, e.g. PASS in a meet venue, shows or hides its button here instead), and
	the button hides whenever the tab's screen is switched off (MenuKeys on a lifter's turn and during lifts, the meet's
	film look, MEETS outside the venues). The bar's own screen is "HudBar" (in MenuKeys' hidden list).

	HudBar.button(id) gives a button (PodiumFloatSpin flies the trophy into "Inventory").

	Display only; the menus' own code does everything else.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local C = UIStyle.Colours
local make = UIFancy.make

local HudBar = {}

-- Full menus off the bar that are open now (HudBar.setMenuOpen), by name.
local menusOpen: { [string]: boolean } = {}
local changedCallbacks: { () -> () } = {}

export type Options = {
	id: string,
	label: string,
	key: Enum.KeyCode?,
	order: number,
	accent: Color3?,
	onPress: () -> (),
	isOpen: (() -> boolean)?,
	-- A bigger button standing taller than the rest (MEET, in the middle of the bar: user 2026-12-11, GAME_DESIGN §46).
	big: boolean?,
}

-- (wide enough for INVENTORY and TELEPORT at the same type size as the rest: shrunk to fit, they were tiny, 2026-11-29;
-- taller for each button's picture above its name)
local WIDTH, SIZE, GAP = 112, 104, 8
local BIG_WIDTH, BIG_SIZE = 150, 136
local LABEL_SIZE = 16
-- The little tally over a button (HudBar.setTally); a phone's bar is so small that it is drawn bigger there.
local TALLY_WIDTH, TALLY_HEIGHT, TALLY_GAP, TALLY_PHONE = 196, 34, 6, 1.7
local LABEL_H = 26

--[[
	Each button's picture (user 2026-11-29: "You need to add photos for the bottom buttons"): Blender renders of the game's
	own models (art/scripts/render_ui_icons_01.py icon_hud_*; files in art/ui/hudbar) or flat drawings
	(art/scripts/draw_ui_icons_01.py). Then (user 2026-11-29): STATS = the player's own Roblox headshot, INVENTORY = a
	CENTRAL backpack (build_hud_backpack_01.py), TELEPORT = a flat 2D pin over a portal ring (the 3D pin "looks weird like
	a diamond"), EMOTES = a silhouette of a lifter roaring over his deadlift (the user's photo), RANKS = the trophy front on
	and fitting inside its tile so CENTRAL shows. MEETS the referee lights, PASS the gold lever belt, ADMIN a spanner.
	Uploaded 2026-11-29 (user: "Yes, upload") as images owned by the game's group; files and ids in
	art/ui/hudbar/hud_bar_icons.json.
]]
local ICONS: { [string]: string } = {
	Meets = "rbxassetid://78930299721731", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://106990624717305)
	Stats = "rbxthumb://type=AvatarHeadShot&id=" .. Players.LocalPlayer.UserId .. "&w=150&h=150",
	Inventory = "rbxassetid://87422007101247", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://120055669939218)
	Teleport = "rbxassetid://84121912808497", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://111639036913770)
	Emotes = "rbxassetid://73839760053258", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://104791090944925)
	Ranks = "rbxassetid://98771804403064", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://95632793186163)
	Pass = "rbxassetid://90074925330562", -- (the battle pass's gold belt; 2026-12-19 ElevenLabs set, was rbxassetid://93860473456801)
	Admin = "rbxassetid://102469214618321", -- (2026-12-19 ElevenLabs set, art/ui/hudbar/hud_bar_icons.json GenHud*; was rbxassetid://95930422265104)
}
-- Pictures drawn bigger than the rest; they stand out of the top of their tile (the reference pass's look).
-- (user 2026-11-29: the trophy stuck out over its box even at 1.15x: "make it fit into the box". Every picture now stays
-- inside its tile.)
local PICTURE_SCALE: { [string]: number } = {}
local OVERFLOW = 0 -- how far a picture may stand out above its tile (none)
local LIFT = 6
local DESIGN_HEIGHT = 860
local INK = Color3.fromRGB(12, 12, 16)
local TILE = Color3.fromRGB(18, 20, 30)
local WHITE = Color3.fromRGB(250, 250, 250)
local HEAVY = UIStyle.font(Enum.FontWeight.Heavy, false)

type Entry = {
	options: Options,
	tab: GuiButton,
	gui: ScreenGui?,
	wanted: boolean,
	button: TextButton,
	outline: UIStroke,
	scale: UIScale,
	inner: Frame,
}

local entries: { Entry } = {}
-- Buttons that stand elsewhere on the screen (HudBar.own): the STORE's, on the left.
local owned: { [string]: GuiButton } = {}
local gui: ScreenGui? = nil
local bar: Frame? = nil
local barScale: UIScale? = nil

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), goal):Play()
end

-- Lays the shown buttons out in order, centred. Not while the bar's own screen is off (the meet's film look switches
-- every screen off, one after another: the bar keeps its last layout, so the trophy flight's copy of it still has
-- INVENTORY where it was). Deferred, so a run of screens switching on or off is laid out once, at the end.
local layoutQueued = false
-- Buttons left out for now (a new player's first day: FirstDayButtons).
local heldBack: ((id: string) -> boolean)? = nil
-- Room over the tiles for a tally, when a shown button has one.
local tallyRoom = 0
local function layoutNow()
	layoutQueued = false
	local holder = bar
	if holder == nil or (gui and not gui.Enabled) then
		return
	end
	table.sort(entries, function(a, b)
		return a.options.order < b.options.order
	end)
	local shown = {}
	for _, entry in ipairs(entries) do
		local on = entry.wanted and (entry.gui == nil or entry.gui.Enabled) and not (heldBack and heldBack(entry.options.id))
		entry.button.Visible = on
		if on then
			table.insert(shown, entry)
		end
	end
	-- (the big MEET button stands taller; every button's foot is on one line)
	local tallest = SIZE
	for _, entry in ipairs(shown) do
		tallest = math.max(tallest, entry.button.Size.Y.Offset)
	end
	tallyRoom = 0
	for _, entry in ipairs(shown) do
		if entry.inner:FindFirstChild("Tally") then
			tallyRoom = math.ceil((TALLY_HEIGHT + TALLY_GAP) * (if UIStyle.isTouchOnly() then TALLY_PHONE else 1))
		end
	end
	local x = 0
	for _, entry in ipairs(shown) do
		local size = entry.button.Size
		entry.button.Position = UDim2.fromOffset(x, tallyRoom + 24 + tallest - size.Y.Offset)
		x += size.X.Offset + GAP
	end
	holder.Size = UDim2.fromOffset(math.max(x - GAP, 1), tallyRoom + tallest + 24)
	local hint = holder:FindFirstChild("PadHint")
	if hint and hint:IsA("GuiObject") then
		hint.Position = UDim2.new(0, -14, 1, -SIZE / 2)
	end
end
local fit: () -> ()
local function layout()
	if not layoutQueued then
		layoutQueued = true
		task.defer(function()
			layoutNow()
			fit()
		end)
	end
end

-- The bar's size for this screen: the game's screen scale, bigger on a touch screen (fingers), never wider than 92% of it.
function fit()
	local scale = barScale
	local holder = bar
	local camera = Workspace.CurrentCamera
	if scale == nil or holder == nil or camera == nil then
		return
	end
	local view = camera.ViewportSize
	local width = math.max(holder.Size.X.Offset, 1)
	local base
	if UIStyle.isTouchOnly() then
		-- A phone or tablet (user 2026-11-29: the bar was "huge on screen" and its buttons lay over the jump button and
		-- the movement stick): only the room BETWEEN those two controls (Roblox's touch controls: on a small screen,
		-- shortest side 500 or less, the jump button sits about 95-165 px in from the right and the stick about as far
		-- from the left; bigger screens about 230), and never taller than 17% of the screen.
		local small = math.min(view.X, view.Y) <= 500
		local reserve = if small then 165 else 235
		local room = math.max(view.X - 2 * reserve, view.X * 0.4)
		base = math.min(room / width, view.Y * 0.17 / math.max(holder.Size.Y.Offset - tallyRoom - 24, SIZE), 1)
	else
		base = math.max(math.min(view.Y / DESIGN_HEIGHT, UIStyle.screenScale()), 0.45)
		base = math.min(base, view.X * 0.92 / width)
	end
	scale.Scale = base
	holder.Position = UDim2.new(0.5, 0, 1, if UIStyle.isTouchOnly() then -6 else -10)
end

local function ensure(): (ScreenGui, Frame)
	if gui and bar then
		return gui, bar
	end
	local made = make("ScreenGui", { Name = "HudBar", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5 })
	local holder = make("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(1, SIZE + 24), Parent = made })
	barScale = make("UIScale", { Parent = holder })
	-- (left of the bar: which button of the controller goes up to it)
	local hint = make("ImageLabel", { Name = "PadHint", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(54, 54),
		ScaleType = Enum.ScaleType.Fit, Visible = false, Parent = holder })
	Gamepad.follow(function(active)
		hint.Visible = active
		if active then
			hint.Image = Gamepad.picture(Enum.KeyCode.ButtonY)
		end
	end)
	gui, bar = made, holder
	-- Screens that keep clear of the bar hear when it moves, resizes, shows or hides (HudBar.onChanged); once a frame.
	local changeQueued = false
	local function changed()
		if changeQueued then
			return
		end
		changeQueued = true
		task.defer(function()
			changeQueued = false
			for _, callback in ipairs(changedCallbacks) do
				task.spawn(callback)
			end
		end)
	end
	for _, property in ipairs({ "AbsolutePosition", "AbsoluteSize", "Visible" }) do
		holder:GetPropertyChangedSignal(property):Connect(changed)
	end
	made:GetPropertyChangedSignal("Enabled"):Connect(changed)
	made:GetPropertyChangedSignal("Enabled"):Connect(layout)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	-- While a menu is open the bar steps out of the way (Studio 2026-11-29: the STATS panel's BACK button sat on the
	-- bar; the reference game hides its hotbar behind a full menu); each menu closes with its own BACK or its key. The
	-- open menu's button is outlined in yellow for the moment it shows. (Checked a few times a second; a handful of
	-- buttons.)
	task.spawn(function()
		while true do
			task.wait(0.12)
			local anyOpen = next(menusOpen) ~= nil
			for _, entry in ipairs(entries) do
				local open = entry.options.isOpen and entry.options.isOpen() or false
				anyOpen = anyOpen or open
				entry.button:SetAttribute("Open", open)
				if open then
					entry.outline.Color = C.yellow
					entry.outline.Transparency = 0
				elseif entry.button:GetAttribute("Hover") ~= true then
					entry.outline.Transparency = 1
				end
			end
			if holder.Visible == anyOpen then
				holder.Visible = not anyOpen
				if holder.Visible then
					-- (it comes back with a small rise)
					holder.Position = UDim2.new(0.5, 0, 1, 10)
					tween(holder, 0.25, { Position = UDim2.new(0.5, 0, 1, if UIStyle.isTouchOnly() then -6 else -10) })
				end
			end
		end
	end)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return made, holder
end

local function makeButton(holder: Frame, options: Options): (TextButton, UIStroke, UIScale, Frame)
	local width, height = if options.big then BIG_WIDTH else WIDTH, if options.big then BIG_SIZE else SIZE
	local button = make("TextButton", { Name = options.id, Size = UDim2.fromOffset(width, height), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, Parent = holder })
	local scale = make("UIScale", { Parent = button })
	local inner = make("Frame", { Name = "Tile", Size = UDim2.fromScale(1, 1), BackgroundColor3 = TILE,
		BackgroundTransparency = 0.08, BorderSizePixel = 0, Parent = button })
	UIFancy.corner(inner, UDim.new(0, 10))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(80, 84, 108), Color3.new(1, 1, 1)), Parent = inner })
	local outline = make("UIStroke", { Thickness = 3, Color = WHITE, Transparency = 1, Parent = inner })
	-- the coloured foot
	local accent = options.accent or C.yellow
	local foot = make("Frame", { Name = "Foot", Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10),
		BackgroundColor3 = accent, BorderSizePixel = 0, Parent = inner })
	UIFancy.corner(foot, UDim.new(0, 10))
	make("Frame", { Name = "FootTop", Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = accent,
		BorderSizePixel = 0, Parent = inner })
	-- (the big button glows in its colour, so the way into the meets is the first thing a player sees)
	if options.big then
		UIFancy.glow(inner, accent, 22, 0.3)
	end
	-- the picture, then the name under it (a button without a picture puts its name in the middle)
	local icon = ICONS[options.id]
	if icon then
		-- standing on the name, reaching up out of the tile (bigger for PICTURE_SCALE ones)
		-- (a touch screen shows pictures only, bigger: at phone size the names were too small to read, Studio 2026-11-29)
		local touch = UIStyle.isTouchOnly()
		local labelRoom = if touch then 0 else LABEL_H
		local grow = PICTURE_SCALE[options.id] or 1
		local pictureHeight = (height - labelRoom - 18 + OVERFLOW) * grow
		local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = icon,
			ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -(labelRoom + if touch then 14 else 8)),
			Size = UDim2.new(0, (width - 14) * math.min(grow, 1.15), 0, pictureHeight), ZIndex = 2, Parent = inner })
		-- (STATS: just the headshot, no round frame round it: user 2026-11-29)
	end
	local words = make("TextLabel", { Name = "Label", BackgroundTransparency = 1,
		Position = if icon then UDim2.new(0, 4, 1, -(LABEL_H + 10)) else UDim2.fromOffset(4, 6),
		Size = if icon then UDim2.new(1, -8, 0, LABEL_H) else UDim2.new(1, -8, 1, -20), FontFace = HEAVY,
		Text = options.label, TextColor3 = WHITE, TextSize = if options.big then LABEL_SIZE + 6 else LABEL_SIZE, TextWrapped = true,
		ZIndex = 3, Parent = inner })
	UIFancy.outline(words, 1.5, INK)
	-- on a touch screen the name only shows while it says something else (MEETS' countdown)
	words.Visible = not (icon and UIStyle.isTouchOnly())
	-- the key badge on the top-left corner (computer only; the picture stands out of the top middle)
	if options.key and not UIStyle.isTouchOnly() then
		local badge = make("Frame", { Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(12, 8),
			Size = UDim2.fromOffset(26, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3, Parent = button })
		UIFancy.corner(badge, UDim.new(0, 6))
		UIFancy.outline(badge, 2, INK)
		make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = HEAVY,
			Text = options.key.Name, TextColor3 = INK, TextSize = 15, ZIndex = 3, Parent = badge })
		Gamepad.follow(function(active)
			badge.Visible = not active
		end)
	end
	button.MouseEnter:Connect(function()
		button:SetAttribute("Hover", true)
		tween(scale, 0.15, { Scale = 1.07 }, Enum.EasingStyle.Back)
		tween(inner, 0.15, { Position = UDim2.fromOffset(0, -LIFT) })
		if button:GetAttribute("Open") ~= true then
			outline.Color = WHITE
			outline.Transparency = 0.35
		end
	end)
	button.MouseLeave:Connect(function()
		button:SetAttribute("Hover", false)
		tween(scale, 0.15, { Scale = 1 })
		tween(inner, 0.15, { Position = UDim2.fromOffset(0, 0) })
		if button:GetAttribute("Open") ~= true then
			outline.Transparency = 1
		end
	end)
	button.Activated:Connect(function()
		scale.Scale = 0.9
		tween(scale, 0.3, { Scale = if button:GetAttribute("Hover") == true then 1.07 else 1 }, Enum.EasingStyle.Back)
		options.onPress()
	end)
	return button, outline, scale, inner
end

--[[
	Puts a menu on the bar. `tab` is the menu's old side tab (kept hidden; its screen's Enabled and anything that shows or
	hides it are followed), `options.onPress` its toggle, `options.isOpen` whether its screen is open.
]]
function HudBar.add(tab: GuiButton, options: Options)
	local _, holder = ensure()
	local button, outline, scale, inner = makeButton(holder, options)
	local screen = tab:FindFirstAncestorOfClass("ScreenGui")
	local entry: Entry = { options = options, tab = tab, gui = screen, wanted = tab.Visible, button = button,
		outline = outline, scale = scale, inner = inner }
	table.insert(entries, entry)
	-- The old tab goes into a hidden holder in its own screen, so it never draws but keeps its own Visible: what its code
	-- wants (shown or not) goes to the button. (Setting the tab's Visible off and back read its own change back as
	-- "hidden": signals here are deferred, Studio 2026-11-29.)
	if screen then
		local stash = screen:FindFirstChild("HudBarHidden")
		if stash == nil then
			stash = make("Frame", { Name = "HudBarHidden", Visible = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				Parent = screen })
		end
		tab.Parent = stash
	end
	tab:GetPropertyChangedSignal("Visible"):Connect(function()
		entry.wanted = tab.Visible
		layout()
	end)
	if screen then
		screen:GetPropertyChangedSignal("Enabled"):Connect(function()
			layout()
			fit()
		end)
		-- (a menu's screen is parented after this call: follow it once it is)
		screen.AncestryChanged:Connect(function()
			layout()
		end)
	end
	layout()
	fit()
end

-- The picture of menu `id` (the same one its button shows; the menus' own titles use it too), or nil.
--[[
	A full menu that isn't on the bar (the SHOP, opened at its counter) says it is open or shut, so the bar steps aside
	for it too (UIScreen calls this for every menu it dresses; Studio 2026-11-29: with the full-screen backdrop gone, the
	bar sat over the SHOP's bottom edge and its BACK button).
]]
function HudBar.setMenuOpen(name: string, open: boolean)
	menusOpen[name] = if open then true else nil
end

-- Leaves out every button `held` says true for; nil: none.
function HudBar.hold(held: ((id: string) -> boolean)?)
	if held or heldBack then
		heldBack = held
		layout()
	end
end

function HudBar.icon(id: string): string?
	return ICONS[id]
end

-- Menu `id` has a button of its own off the bar: HudBar.button finds it too (its panel grows out of it, UIScreen).
function HudBar.own(id: string, button: GuiButton)
	owned[id] = button
end

-- Opens menu `id` as its button does (never shuts it).
function HudBar.press(id: string)
	for _, entry in ipairs(entries) do
		if entry.options.id == id and not (entry.options.isOpen and entry.options.isOpen()) then
			entry.options.onPress()
		end
	end
end

-- The button for menu `id` (e.g. "Inventory"), or nil.
function HudBar.button(id: string): GuiButton?
	for _, entry in ipairs(entries) do
		if entry.options.id == id then
			return entry.button
		end
	end
	return owned[id]
end

-- Changes a button's words and their colour (MEETS shows its countdown: "MEET 3 0:45"); nil puts its own name back.
function HudBar.setLabel(id: string, text: string?, colour: Color3?)
	for _, entry in ipairs(entries) do
		if entry.options.id == id then
			local label = entry.inner:FindFirstChild("Label")
			if label and label:IsA("TextLabel") then
				label.Text = text or entry.options.label
				label.TextColor3 = colour or WHITE
				if ICONS[id] and UIStyle.isTouchOnly() then
					label.Visible = text ~= nil
				end
			end
		end
	end
end

--[[
	A small dark plate over a button with words and a bar (the MEET button in a meet hall: "5 / 10 STATE POINTS", user
	2027-01-01); nil takes it away. `share`: how full the bar is, 0 to 1.
]]
function HudBar.setTally(id: string, text: string?, share: number?)
	for _, entry in ipairs(entries) do
		if entry.options.id == id then
			local plate = entry.inner:FindFirstChild("Tally")
			if text == nil then
				if plate then
					plate:Destroy()
					layout()
				end
				continue
			end
			if plate == nil then
				local grow = if UIStyle.isTouchOnly() then TALLY_PHONE else 1
				plate = make("Frame", { Name = "Tally", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -TALLY_GAP * grow),
					Size = UDim2.fromOffset(TALLY_WIDTH * grow, TALLY_HEIGHT * grow), BackgroundColor3 = TILE, BackgroundTransparency = 0.08,
					BorderSizePixel = 0, ZIndex = 3, Parent = entry.inner })
				UIFancy.corner(plate, UDim.new(0, 8 * grow))
				local words = make("TextLabel", { Name = "Words", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 3 * grow),
					Size = UDim2.new(1, 0, 0, 18 * grow), FontFace = HEAVY, Text = "", TextColor3 = WHITE, TextSize = 15 * grow, ZIndex = 4,
					Parent = plate })
				UIFancy.outline(words, 1.5, INK)
				local track = make("Frame", { Name = "Track", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5 * grow),
					Size = UDim2.new(1, -20 * grow, 0, 6 * grow), BackgroundColor3 = Color3.fromRGB(64, 68, 88), BorderSizePixel = 0, ZIndex = 4,
					Parent = plate })
				UIFancy.corner(track, UDim.new(0.5, 0))
				local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.yellow, BorderSizePixel = 0,
					ZIndex = 5, Parent = track })
				UIFancy.corner(fill, UDim.new(0.5, 0))
				layout()
			end
			(plate :: any).Words.Text = text;
			(plate :: any).Track.Fill.Size = UDim2.fromScale(math.clamp(share or 0, 0, 1), 1)
		end
	end
end

-- A small red count on a button's top right corner (rewards waiting to be claimed), or none (0).
function HudBar.setBadge(id: string, count: number)
	for _, entry in ipairs(entries) do
		if entry.options.id == id then
			local badge = entry.button:FindFirstChild("Count")
			if badge == nil and count > 0 then
				badge = make("Frame", { Name = "Count", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 6),
					Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.fromRGB(224, 40, 48), BorderSizePixel = 0, ZIndex = 4,
					Parent = entry.button })
				UIFancy.corner(badge, UDim.new(0.5, 0))
				UIFancy.outline(badge, 2, INK)
				make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = HEAVY,
					Text = "", TextColor3 = WHITE, TextSize = 18, ZIndex = 5, Parent = badge })
			end
			if badge then
				(badge :: any).Visible = count > 0;
				(badge :: any).Text.Text = if count > 99 then "99" else tostring(count)
			end
		end
	end
end

--[[
	Where the bar's buttons are on the screen, for a screen keeping clear of them: the top of the tiles in pixels from the
	screen's top edge (whatever the screen's inset), and their left and right edges; nil while the bar isn't showing.
]]
function HudBar.top(): (number?, number?, number?)
	local holder, scale = bar, barScale
	if holder == nil or scale == nil or gui == nil or not gui.Enabled or not holder.Visible or holder.AbsoluteSize.X <= 1 then
		return nil, nil, nil
	end
	local inset = if gui.IgnoreGuiInset then 0 else game:GetService("GuiService"):GetGuiInset().Y
	local top = holder.AbsolutePosition.Y + inset + 18 * scale.Scale -- (the bar's frame has room above the tiles)
	return top, holder.AbsolutePosition.X, holder.AbsolutePosition.X + holder.AbsoluteSize.X
end

-- `callback` runs whenever the bar moves, resizes, shows or hides.
function HudBar.onChanged(callback: () -> ())
	table.insert(changedCallbacks, callback)
end

-- The bar's screen (for code that lines something up with a button), or nil before any menu joined.
function HudBar.screen(): ScreenGui?
	return gui
end

return HudBar
