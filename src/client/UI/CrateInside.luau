--!strict
--[[
	CrateInside
	Client / UI

	WHAT'S INSIDE a season crate (user 2026-12-27: "add bar skins to the crate, and add Christmas's themed gear as well"):
	every plate design, bar and piece of gear of its own, then every ordinary piece the coin crates hold (user 2026-12-27: "for
	the normal gear area, just add all of the normal stuff"), each with its picture and its real chance, worked out from what
	the server rolls with (GearStats.crateLooks). It scrolls; the crate's own things come first, so they are seen at once.
	Opened from the pass (a season crate picked) and from the Inventory (an unopened one picked).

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
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local C = UIStyle.Colours
local make = UIFancy.make

local CrateInside = {}

local W, H = 1240, 790
local LABEL_W, TOP, FOOT, ROW_H, GAP = 170, 118, 48, 157, 10
-- (the list: as wide as the panel less its edges, and the scroll bar's own lane)
local LIST_W, LANE = W - 32, 18
local ODDS_H = 108
local BODY = Color3.fromRGB(18, 20, 30)
local GREEN = Color3.fromRGB(70, 214, 96)
local WHITE = Color3.fromRGB(250, 250, 250)
local SOFT = Color3.fromRGB(200, 204, 220)

-- The crate's own rows, top to bottom; the ordinary gear's follow, one for each coin crate.
local ROWS = {
	{ kind = "PLATES", words = "PLATES" },
	{ kind = "BAR", words = "BARS" },
	{ kind = "GEAR", words = "CHRISTMAS\nGEAR" },
}
local ORDINARY = { Belt = "BELTS", WristWraps = "WRIST\nWRAPS", Singlet = "SINGLETS", KneeSleeves = "KNEE\nSLEEVES", KneeWraps = "KNEE\nWRAPS" }
-- (the battle pass's gear crate picture)
local GEAR_CRATE = BattlePassConfig.Icons.GearCrate
local PLAIN = Color3.fromRGB(120, 140, 180)

local gui: ScreenGui? = nil

function CrateInside.hide()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

type Tile = { id: string, name: string, colour: Color3, picture: string, chance: string, have: boolean? }

local function tile(parent: Instance, x: number, y: number, wide: number, what: Tile)
	local card = make("Frame", { Name = what.id, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, ROW_H - GAP),
		BackgroundColor3 = BODY:Lerp(what.colour, 0.2), BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(card, UDim.new(0, 10))
	UIFancy.outline(card, 2, what.colour, 0.45)
	local long = #what.name > wide / 15 -- (two lines: on a phone one line of it was 8 pixels high, Studio 2026-12-27)
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = what.picture, ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(6, 4), Size = UDim2.new(0.5, -4, 1, if long then -58 else -38), Parent = card })
	-- (the chance big beside the picture, the name under both)
	local odds = UIFancy.words(card, "Chance", UDim2.new(0.5, 2, 0, if what.have then 12 else 22), UDim2.new(0.5, -8, 0, 40), 34, 2, C.yellow)
	odds.Text = what.chance
	odds.TextScaled, odds.TextWrapped = true, false
	make("UITextSizeConstraint", { MaxTextSize = if wide < 185 then 27 else 34, Parent = odds })
	if what.have then
		local have = UIFancy.words(card, "Have", UDim2.new(0.5, 2, 0, 50), UDim2.new(0.5, -8, 0, 26), 22, 2, GREEN)
		have.Text = "GOT IT"
	end
	local name = UIFancy.words(card, "Name", UDim2.new(0, 6, 1, if long then -54 else -34), UDim2.new(1, -12, 0, if long then 50 else 30), 22, 2, WHITE)
	name.TextWrapped = long
	name.Text = what.name
	name.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = name })
end

-- One row: what it is on the left, its things beside it, all as wide as each other.
local function row(parent: Instance, y: number, words: string, colour: Color3, tiles: { Tile })
	local head = make("Frame", { Name = "Head", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(LABEL_W - GAP, ROW_H - GAP),
		BackgroundColor3 = colour, BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(head, UDim.new(0, 10))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 160, 190)), Parent = head })
	local label = UIFancy.words(head, "Words", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 27, 3, WHITE, UIStyle.heading())
	label.Text = words
	local columns = math.max(5, #tiles)
	local wide = (LIST_W - LANE - LABEL_W - (columns - 1) * GAP) // columns
	for i, what in ipairs(tiles) do
		tile(parent, LABEL_W + (i - 1) * (wide + GAP), y, wide, what)
	end
end

type Normal = { { rarity: string, odds: number } }

-- The ordinary gear, one list for each of these coin crates (the server picks one of them first, each as likely), with each
-- look's whole chance: over every rarity it can come out as.
local function ordinary(normal: Normal, crates: { GearStatsConfig.Crate }): { { words: string, tiles: { Tile } } }
	local rows = {}
	for _, from in ipairs(crates) do
		local chances: { [string]: number } = {}
		local order: { string } = {}
		local only: { [string]: string } = {}
		for _, entry in ipairs(normal) do
			local looks = GearStats.crateLooks(from, entry.rarity)
			for _, look in ipairs(looks) do
				if chances[look] == nil then
					table.insert(order, look)
				end
				chances[look] = (chances[look] or 0) + entry.odds / #crates / #looks
			end
		end
		local tiles: { Tile } = {}
		for _, look in ipairs(order) do
			local item = ShopConfig.find(look)
			local rarity = if item and item.onlyRarity then GearStats.rarity(item.onlyRarity) else nil
			table.insert(tiles, { id = look, name = if item then string.upper(item.name) else look, colour = if rarity then rarity.colour else PLAIN,
				picture = ItemIconConfig.icon(look) or "", chance = PlateDesignConfig.exact(chances[look]) })
		end
		table.insert(rows, { words = ORDINARY[from.id] or from.button, tiles = tiles })
	end
	return rows
end

-- How often each rarity comes, then every ordinary piece. Returns where the next thing goes.
local function ordinaryPart(list: Instance, y: number, words: string, normal: Normal, crates: { GearStatsConfig.Crate }): number
	local title = UIFancy.words(list, "Normal", UDim2.fromOffset(4, y + 6), UDim2.fromOffset(300, 40), 34, 3, WHITE, UIStyle.heading())
	title.Text, title.TextXAlignment = words, Enum.TextXAlignment.Left
	local about = UIFancy.words(list, "About", UDim2.fromOffset(310, y + 8), UDim2.fromOffset(LIST_W - LANE - 310, 38), 24, 0, SOFT)
	about.Text, about.TextXAlignment = "Any piece can be Common up to Epic. Lava gear is always Legendary.", Enum.TextXAlignment.Left
	local chip = (LIST_W - LANE - (#normal - 1) * GAP) // #normal
	for i, entry in ipairs(normal) do
		local rarity = GearStats.rarity(entry.rarity)
		local colour = if rarity then rarity.colour else WHITE
		local card = make("Frame", { Name = entry.rarity, Position = UDim2.fromOffset((i - 1) * (chip + GAP), y + 52), Size = UDim2.fromOffset(chip, 42),
			BackgroundColor3 = BODY:Lerp(colour, 0.25), BorderSizePixel = 0, Parent = list })
		UIFancy.corner(card, UDim.new(0, 10))
		UIFancy.outline(card, 2, colour, 0.45)
		local odds = UIFancy.words(card, "Words", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 24, 2, WHITE)
		odds.RichText = true
		odds.Text = string.format('%s <font color="#%s">%s</font>', string.upper(entry.rarity), C.yellow:ToHex(), PlateDesignConfig.exact(entry.odds))
	end
	y += ODDS_H
	for _, one in ipairs(ordinary(normal, crates)) do
		row(list, y, one.words, PLAIN, one.tiles)
		y += ROW_H
	end
	return y
end

-- The panel itself: its picture, title, one line under it, one line at the foot. Returns the list to fill and what to call
-- with the list's height once it is full (it shows then; a short list makes a short panel).
type Look = { picture: string, title: string, colour: Color3, trim: Color3, note: string, foot: string }
local function shell(look: Look): (ScrollingFrame, (height: number) -> ())
	CrateInside.hide()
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

	make("ImageLabel", { Name = "Crate", BackgroundTransparency = 1, Image = look.picture, ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(136, 108), Parent = panel })
	local title = UIFancy.words(panel, "Title", UDim2.fromOffset(170, 12), UDim2.fromOffset(960, 54), 46, 3, look.trim, UIStyle.heading())
	title.Text, title.TextXAlignment = look.title, Enum.TextXAlignment.Left
	local note = UIFancy.words(panel, "Note", UDim2.fromOffset(170, 66), UDim2.fromOffset(960, 40), 24, 0, SOFT)
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.Text = look.note

	local list = make("ScrollingFrame", { Name = "List", Position = UDim2.fromOffset(16, TOP), Size = UDim2.fromOffset(LIST_W, H - TOP - FOOT),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, Parent = panel })

	local foot = UIFancy.words(panel, "Foot", UDim2.new(0, 16, 1, -42), UDim2.new(1, -32, 0, 34), 24, 0, SOFT)
	foot.Text = look.foot
	foot.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 24, Parent = foot })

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
		screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		scale.Scale = full * 0.85
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = full }):Play()
	end
end

-- (a chance like 1.8583% is rounded in its last digit: Roblox asks for this line then)
local ROUNDED = "Chances can be rounded: added up they may not be exactly 100%."

function CrateInside.show(crate: PlateDesignConfig.Crate, owned: { [string]: any }?)
	local list, done = shell({ picture = crate.picture, title = "INSIDE THE " .. crate.name, colour = crate.colour, trim = crate.trim,
		note = string.format("Mostly normal gear. %s of the time: a Christmas legendary. You can get the same one twice.",
			PlateDesignConfig.percent(PlateDesignConfig.ownOdds(crate))),
		foot = "The same plates or bar again pay " .. PlateDesignConfig.repeatText(crate) .. ". Chances can be rounded, so they may not add to 100%." })
	local y = 2
	for _, one in ipairs(ROWS) do
		local tiles: { Tile } = {}
		for _, entry in ipairs(crate.designs) do
			local design = PlateDesignConfig.find(entry.id)
			if design and PlateDesignConfig.kindWord(design) == one.kind then
				table.insert(tiles, { id = design.id, name = design.name, colour = design.colour, picture = PlateDesignConfig.pictureOf(design) or "",
					chance = PlateDesignConfig.exact(entry.odds), have = owned ~= nil and owned[entry.id] ~= nil })
			end
		end
		row(list, y, one.words, crate.colour, tiles)
		y += ROW_H
	end
	done(ordinaryPart(list, y, "NORMAL GEAR", crate.normal, GearStatsConfig.Crates))
end

function CrateInside.showGear(crate: GearStatsConfig.Crate?)
	local luck = LuckConfig.ofPlayer(Players.LocalPlayer, workspace:GetServerTimeNow())
	local odds = LuckConfig.rarityOdds(GearStatsConfig.Rarities, luck)
	local normal: Normal = {}
	for i, rarity in ipairs(GearStatsConfig.Rarities) do
		table.insert(normal, { rarity = rarity.id, odds = odds[i] })
	end
	local list, done = shell({ picture = GEAR_CRATE, title = "INSIDE THE " .. (if crate then crate.name else "GEAR CRATE"),
		colour = if crate then crate.colour else C.yellow, trim = C.yellow,
		note = (if crate then "One piece of gear." else "One piece of gear, from any of the Shop's crates.")
			.. (if luck ~= 1 then " Your luck now: " .. LuckConfig.multiplierText(luck) .. ". It counts when you open the crate."
				else " You can get the same one twice."),
		foot = ROUNDED })
	done(ordinaryPart(list, 2, "ALL THE GEAR", normal, if crate then { crate } else GearStatsConfig.Crates))
end

return CrateInside
