--!strict
--[[
	CrateInside
	Client / UI

	WHAT'S INSIDE a crate, BY RARITY (user 2026-12-30: "make these odds make sense. its just a bunch of random numbers and
	colors. Match them you have common uncommon rare epic legendary odds"): the five rarities and their chances in one line at
	the top, then one block for each, the rarest first, all in that rarity's colour: how often it comes, the chance of each
	thing in it (the same for all of them), and the things with their pictures. It scrolls.
	Every number is the real one, worked out from what the server rolls with (GearStats.crateLooks, PlateDesignConfig.Crates).
	A season crate's own things are Legendary (user 2026-12-27). Opened from the pass (a season crate picked) and from the
	Inventory (an unopened one picked).

	THE ORDINARY GEAR CRATES TOO (2026-12-27: premium is sold for Robux and holds gear crates, and coins, which buy them; so
	every piece with its chance must be readable before paying, Roblox's rule for paid random items), with the player's luck
	from the cow's wheel in the numbers, as the server rolls them. From the pass's offer and the Shop.

	CrateInside.show(crate, owned): `owned` = the designs the player has (ticked; they can come again).
	CrateInside.showGear(crate?): one coin crate, or (nil) the pass's GEAR CRATE, which is any of them. One panel for PC and phone: its smallest words are 22 of its own pixels,
	about 10 on a phone.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlateDesignConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlateDesignConfig"))
local ItemIconConfig = require(Shared:WaitForChild("Config"):WaitForChild("ItemIconConfig"))
local BattlePassConfig = require(Shared:WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local LuckConfig = require(Shared:WaitForChild("Config"):WaitForChild("LuckConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local ShopConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShopConfig"))
local GearStats = require(Shared:WaitForChild("Economy"):WaitForChild("GearStats"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local C = UIStyle.Colours
local make = UIFancy.make

local CrateInside = {}

local W, H = 1240, 790
local HEAD_W, COLUMNS, TOP, FOOT, GAP = 214, 6, 118, 48, 10
local TALL, LOW = 154, 116 -- a row's height; low when every rarity is one row (a coin crate), so all five are seen at once
-- (the list: as wide as the panel less its edges, and the scroll bar's own lane)
local LIST_W, LANE = W - 32, 18
local BLOCK_GAP = 8 -- (more room between two rarities than between two rows of one)
local BODY = Color3.fromRGB(18, 20, 30)
local GREEN = Color3.fromRGB(70, 214, 96)
local WHITE = Color3.fromRGB(250, 250, 250)
local SOFT = Color3.fromRGB(200, 204, 220)

-- (the battle pass's gear crate picture)
local GEAR_CRATE = BattlePassConfig.Icons.GearCrate

local gui: ScreenGui? = nil

function CrateInside.hide()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

type Thing = { id: string, name: string, picture: string, odds: number, have: boolean? }
type Block = { rarity: { id: string, colour: Color3 }, odds: number, things: { Thing }, theme: string? }

-- What DETAILS shows: the chance of every single thing. (Off at first, user 2026-12-30: "remove the each stuff". Roblox asks that
-- each thing's own chance can be read before paying, and lets it wait behind a button that says so in a word.)
local details: { GuiObject } = {}

local function tile(parent: Instance, x: number, y: number, wide: number, rowH: number, colour: Color3, what: Thing, chance: string)
	local card = make("Frame", { Name = what.id, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, rowH - GAP),
		BackgroundColor3 = BODY:Lerp(colour, 0.2), BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(card, UDim.new(0, 10))
	UIFancy.outline(card, 2, colour, 0.35)
	local long = #what.name > wide / 15 -- (two lines: on a phone one line of it was 8 pixels high, Studio 2026-12-27)
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = what.picture, ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 1, if long then -62 else -40), Parent = card })
	if what.have then
		local have = UIFancy.words(card, "Have", UDim2.fromOffset(6, 2), UDim2.new(1, -12, 0, 26), 22, 2.5, GREEN)
		have.Text, have.TextXAlignment = "GOT IT", Enum.TextXAlignment.Right
	end
	local name = UIFancy.words(card, "Name", UDim2.new(0, 5, 1, if long then -54 else -34), UDim2.new(1, -10, 0, if long then 50 else 30), 22, 2, WHITE)
	name.TextWrapped = long
	name.Text = what.name
	name.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = name })
	local odds = make("TextLabel", { Name = "Chance", BackgroundColor3 = Color3.fromRGB(8, 9, 14), BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 4,
		Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 0, 32), FontFace = UIStyle.heading(), TextColor3 = C.yellow, TextSize = 24, Text = chance,
		Visible = false, Parent = card })
	UIFancy.corner(odds, UDim.new(0, 8))
	table.insert(details, odds)
end

-- One rarity: its name and how often it comes on the left, the things beside it. Returns where the
-- next one goes.
local function block(parent: Instance, y: number, what: Block, rowH: number): number
	local colour = what.rarity.colour
	local rows = math.max(1, math.ceil(#what.things / COLUMNS))
	local head = make("Frame", { Name = what.rarity.id, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(HEAD_W, rows * rowH - GAP),
		BackgroundColor3 = colour, BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(head, UDim.new(0, 10))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(225, 225, 225), Color3.fromRGB(120, 126, 150)), Parent = head })
	local function line(name: string, at: number, high: number, size: number, text: string, tint: Color3)
		local label = UIFancy.words(head, name, UDim2.new(0, 8, 0.5, at), UDim2.new(1, -16, 0, high), size, 3, tint, UIStyle.heading())
		label.Text, label.TextScaled, label.TextWrapped = text, true, false
		make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
	end
	local low = rowH == LOW
	local up = if what.theme then 0 else if low then 12 else 14 -- (nothing under the number: the two stand in the middle)
	line("Rarity", (if low then -51 else -66) + up, if low then 32 else 38, 32, string.upper(what.rarity.id), WHITE)
	line("Odds", (if low then -21 else -30) + up, if low then 42 else 52, 48, PlateDesignConfig.exact(what.odds), WHITE)
	if what.theme then
		line("Theme", if low then 20 else 26, if low then 30 else 36, 26, what.theme, Color3.fromRGB(255, 226, 230))
	end
	local wide = (LIST_W - LANE - HEAD_W - COLUMNS * GAP) // COLUMNS
	for i, thing in ipairs(what.things) do
		tile(parent, HEAD_W + GAP + (i - 1) % COLUMNS * (wide + GAP), y + (i - 1) // COLUMNS * rowH, wide, rowH, colour, thing,
			PlateDesignConfig.exact(thing.odds))
	end
	return y + rows * rowH + (if low then 2 else BLOCK_GAP)
end

type Normal = { { rarity: string, odds: number } }

-- The ordinary gear of one rarity out of these coin crates, each with its whole chance. `evenly`: every look as likely (a
-- season crate, GearStats.rollAny); else one of the crates is picked first (the pass's GEAR CRATE).
local function ordinary(rarity: string, odds: number, crates: { GearStatsConfig.Crate }, evenly: boolean): { Thing }
	local things: { Thing } = {}
	for _, from in ipairs(crates) do
		local looks = GearStats.crateLooks(from, rarity)
		for _, look in ipairs(looks) do
			local item = ShopConfig.find(look)
			table.insert(things, { id = look, name = if item then string.upper(item.name) else look, picture = ItemIconConfig.icon(look) or "",
				odds = odds / #crates / #looks })
		end
	end
	if evenly then
		for _, thing in ipairs(things) do
			thing.odds = odds / #things
		end
	end
	return things
end

-- The rarities, the rarest first.
local function blocksOf(normal: Normal, crates: { GearStatsConfig.Crate }, evenly: boolean): { Block }
	local blocks: { Block } = {}
	for i = #GearStatsConfig.Rarities, 1, -1 do
		local rarity = GearStatsConfig.Rarities[i]
		local things: { Thing } = {}
		for _, entry in ipairs(normal) do
			if entry.rarity == rarity.id then
				for _, thing in ipairs(ordinary(rarity.id, entry.odds, crates, evenly)) do
					table.insert(things, thing)
				end
			end
		end
		local odds = 0
		for _, thing in ipairs(things) do
			odds += thing.odds
		end
		table.insert(blocks, { rarity = rarity, odds = odds, things = things })
	end
	return blocks
end

-- "LEGENDARY 6.8%   EPIC 7.2% ...", each in its colour.
local function inOneLine(blocks: { Block }): string
	local parts = {}
	for _, one in ipairs(blocks) do
		table.insert(parts, string.format('<font color="#%s">%s %s</font>', one.rarity.colour:ToHex(), string.upper(one.rarity.id),
			PlateDesignConfig.exact(one.odds)))
	end
	return table.concat(parts, "     ")
end

local function fill(list: Instance, blocks: { Block }): number
	local rowH = LOW
	for _, one in ipairs(blocks) do
		if #one.things > COLUMNS then
			rowH = TALL
		end
	end
	local y = 2
	for _, one in ipairs(blocks) do
		y = block(list, y, one, rowH)
	end
	return y
end

-- The panel itself: its picture, title, one line under it, one line at the foot. Returns the list to fill and what to call
-- with the list's height once it is full (it shows then; a short list makes a short panel).
type Look = { picture: string, title: string, colour: Color3, trim: Color3, note: string, foot: string }
local function shell(look: Look): (ScrollingFrame, (height: number) -> ())
	CrateInside.hide()
	table.clear(details)
	local screen = make("ScreenGui", { Name = "CrateInside", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 205,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = screen
	local shade = make("TextButton", { Name = "Shade", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.4, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = screen })
	UIStyle.toTheGlass(shade)
	-- (a TextButton, so a tap on the panel itself does not close it)
	local panel = make("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundColor3 = BODY, BorderSizePixel = 0, Parent = shade })
	UIFancy.corner(panel, UDim.new(0, 16))
	UIFancy.outline(panel, 4, look.colour)
	local scale = make("UIScale", { Parent = panel })
	local camera = workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)

	local crate = make("ImageLabel", { Name = "Crate", BackgroundTransparency = 1, Image = look.picture, ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(136, 108), Parent = panel })
	local title = UIFancy.words(panel, "Title", UDim2.fromOffset(170, 12), UDim2.fromOffset(960, 54), 46, 3, look.trim, UIStyle.heading())
	title.Text, title.TextXAlignment = look.title, Enum.TextXAlignment.Left
	local note = UIFancy.words(panel, "Note", UDim2.fromOffset(170, 68), UDim2.fromOffset(970, 38), 27, 2, WHITE, UIStyle.heading())
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.RichText, note.TextScaled, note.TextWrapped = true, true, false
	make("UITextSizeConstraint", { MaxTextSize = 27, Parent = note })
	note.Text = look.note
	-- (a season crate has six rarities: on a computer their line ran under the X, Studio 2027-01-01. 24 is 900 of the 970 pixels, measured)
	if select(2, string.gsub(look.note, "<font", "")) > 5 then
		note.Text = string.gsub(look.note, "     ", "   ")
		note.TextScaled = false
		note.TextSize = 24
	end

	local list = make("ScrollingFrame", { Name = "List", Position = UDim2.fromOffset(16, TOP), Size = UDim2.fromOffset(LIST_W, H - TOP - FOOT),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, Parent = panel })

	local foot = UIFancy.words(panel, "Foot", UDim2.new(0, 16, 1, -42), UDim2.new(1, -236, 0, 34), 24, 0, SOFT)
	foot.Text = look.foot
	foot.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = foot })

	local more = make("TextButton", { Name = "Details", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -6), Size = UDim2.fromOffset(188, 38),
		BackgroundColor3 = Color3.fromRGB(44, 48, 66), BorderSizePixel = 0, FontFace = UIStyle.heading(), TextSize = 24, TextColor3 = WHITE, Text = "DETAILS",
		Parent = panel })
	UIFancy.corner(more, UDim.new(0, 10))
	local open = false
	more.Activated:Connect(function()
		open = not open
		for _, label in ipairs(details) do
			label.Visible = open
		end
		more.BackgroundColor3, more.TextColor3 = if open then C.yellow else Color3.fromRGB(44, 48, 66), if open then C.ink else WHITE
		foot.Text = if open then "The chance of each thing. Rounded, so they may not add up to exactly 100%." else look.foot
	end)

	local close = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(214, 40, 50), BorderSizePixel = 0,
		FontFace = UIStyle.font(Enum.FontWeight.Heavy), TextSize = 34, TextColor3 = WHITE, Text = "X", Parent = panel })
	UIFancy.corner(close, UDim.new(0, 12))
	close.Activated:Connect(CrateInside.hide)
	Gamepad.onBack(close, CrateInside.hide)
	shade.Activated:Connect(CrateInside.hide)

	return list, function(height: number)
		list.CanvasSize = UDim2.fromOffset(0, height)
		local tall = math.min(H, TOP + height + FOOT)
		panel.Size = UDim2.fromOffset(W, tall)
		list.Size = UDim2.fromOffset(LIST_W, tall - TOP - FOOT)
		local full = math.clamp(math.min((space.X - 24) / W, (space.Y - 24) / tall), 0.3, 1.15)
		-- (on a phone the title and the odds start after Roblox's buttons, and the crate's picture gives them its place)
		local clear = UIPhone.besideRobloxButtons(W, tall, full)
		if clear > 20 then
			crate.Visible = clear < 60
			local left = math.max(170, clear)
			for _, label in ipairs({ title, note }) do
				label.Position = UDim2.fromOffset(left, label.Position.Y.Offset)
				label.Size = UDim2.fromOffset(W - 100 - left, label.Size.Y.Offset)
			end
			-- (less room: all five chances stay on the one line, before the X)
			note.Text = string.gsub(note.Text, "     ", "   ")
			-- (a plain size: scaled text on one line doesn't get smaller than a phone's minimum. 22 fits 859 pixels, measured.)
			note.TextScaled = false
			-- (a season crate's line has one name more)
			local named = select(2, string.gsub(note.Text, "<font", ""))
			note.TextSize = math.clamp(math.floor((if named > 5 then 19 else 22) * (W - 100 - left) / 859), 14, 27)
		end
		screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		scale.Scale = full * 0.85
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = full }):Play()
	end
end

function CrateInside.show(crate: PlateDesignConfig.Crate, owned: { [string]: any }?)
	local own: { Thing } = {}
	for _, entry in ipairs(crate.designs) do
		local design = PlateDesignConfig.find(entry.id)
		if design then
			table.insert(own, { id = design.id, name = PlateDesignConfig.fullName(design), picture = PlateDesignConfig.pictureOf(design) or "",
				odds = entry.odds, have = owned ~= nil and owned[entry.id] ~= nil })
		end
	end
	local blocks = blocksOf(crate.normal, GearStatsConfig.Crates, true)
	-- (its own things first: MYTHIC, the season's word under it)
	table.insert(blocks, 1, { theme = crate.section.theme, rarity = { id = crate.section.name, colour = crate.section.colour }, odds = PlateDesignConfig.ownOdds(crate), things = own })
	local list, done = shell({ picture = crate.picture, title = "INSIDE THE " .. crate.name, colour = crate.colour, trim = crate.trim,
		note = inOneLine(blocks),
		foot = "You can get the same one twice. The same plates or bar again pay " .. PlateDesignConfig.repeatText(crate) .. "." })
	done(fill(list, blocks))
end

function CrateInside.showGear(crate: GearStatsConfig.Crate?)
	local luck = LuckConfig.ofPlayer(Players.LocalPlayer, workspace:GetServerTimeNow())
	local odds = LuckConfig.rarityOdds(GearStatsConfig.Rarities, luck)
	local normal: Normal = {}
	for i, rarity in ipairs(GearStatsConfig.Rarities) do
		table.insert(normal, { rarity = rarity.id, odds = odds[i] })
	end
	local blocks = blocksOf(normal, if crate then { crate } else GearStatsConfig.Crates, false)
	-- (a chance like 1.8583% is rounded in its last digit: Roblox asks for that line then)
	local list, done = shell({ picture = GEAR_CRATE, title = "INSIDE THE " .. (if crate then crate.name else "GEAR CRATE"),
		colour = if crate then crate.colour else C.yellow, trim = C.yellow, note = inOneLine(blocks),
		foot = (if crate then "One piece of gear." else "One piece of gear, from any of the Shop's crates.")
			.. (if luck ~= 1 then " Your luck now: " .. LuckConfig.multiplierText(luck) .. ". It counts when you open the crate. Chances can be rounded, so they may not add to 100%."
				else " You can get the same one twice.") })
	done(fill(list, blocks))
end

return CrateInside
