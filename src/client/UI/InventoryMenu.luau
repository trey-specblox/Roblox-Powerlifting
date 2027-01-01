--!strict
--[[
	InventoryMenu
	Client / UI

	THE INVENTORY (GAME_DESIGN §42, user 2026-11-24, from a reference screenshot of another game's inventory): it replaces
	the MY GEAR menu (GearMenu, retired: nothing starts it) with one screen for everything the lifter owns. The INVENTORY
	tab sits where GEAR was (key WornGearConfig.OpenKey); the ScreenGui keeps the name "Gear" so MenuKeys hides it on a
	lifter's turn as before.

		LEFT    categories: ALL, GEAR, FOOD, TROPHIES, MISC, CLOTHES, and the GEAR: ON / OFF toggle
		MIDDLE  the items in a grid, each framed in its rarity's colour (gear) or its kind's (food, trophies), with
		        "x2" for stacks; CLOTHES shows the clothes rows (a piece, then a colour) here instead
		RIGHT   EQUIPMENT: a lifter outline with a slot for each worn piece (singlet, bench shirt, belt, wrist wraps, knee
		        sleeves); tapping a slot shows that slot's gear
		CRATES  unopened gear crates bought at the Shop (or free rank crates claimed there): OPEN plays the crate's
		        opening and its reel (CrateOpening; user 2026-11-29)
		BOTTOM  the chosen item: a big preview, its name in its colour, what it does, and its buttons (WEAR / TAKE OFF /
		        SCRAP / TEST for gear, EAT for food)

	Built from the game's UI pieces (UIStyle, UIFancy, from the user's UI kit; the layout follows the user's reference,
	never its artwork). It only asks (GearRemotes, ClothesRemotes, InventoryRemotes) and shows the server's answers; the
	server checks every request.

	PERFORMANCE: one small ViewportFrame per tile (like MY GEAR's cards); tiles are rebuilt only when the items change or
	the category changes.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))
local WornGearConfig = require(ConfigFolder:WaitForChild("WornGearConfig"))
local KitchenConfig = require(ConfigFolder:WaitForChild("KitchenConfig"))
local RareStrongmanConfig = require(ConfigFolder:WaitForChild("RareStrongmanConfig"))
local ClothesConfig = require(ConfigFolder:WaitForChild("ClothesConfig"))
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local BattlePassConfig = require(ConfigFolder:WaitForChild("BattlePassConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local GearRemotes = require(EconomyFolder:WaitForChild("GearRemotes"))
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local ClothesRemotes = require(EconomyFolder:WaitForChild("ClothesRemotes"))
local InventoryRemotes = require(EconomyFolder:WaitForChild("InventoryRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local GearPreview = require(script.Parent:WaitForChild("GearPreview"))
local CrateInside = require(script.Parent:WaitForChild("CrateInside"))
local CrateOpening = require(script.Parent:WaitForChild("CrateOpening"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local LegendaryReveal = require(script.Parent:WaitForChild("LegendaryReveal"))
local ShopRemotes = require(EconomyFolder:WaitForChild("ShopRemotes"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local BoostBar = require(script.Parent:WaitForChild("BoostBar"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes
local make = UIFancy.make

local InventoryMenu = {}

-- ON A PHONE (Studio 2026-12-28: its slot names came out 6 points high) the panel fills the screen (UIPhone), the tabs and
-- the names are bigger, the grid has four a row and the equipment figure takes the whole right side.
local PHONE = UIStyle.isTouchOnly()
local PANEL_WIDTH, PANEL_HEIGHT = if PHONE then UIPhone.PANEL.X else 1000, if PHONE then UIPhone.PANEL.Y else 620
-- Under the TELEPORT tab, where GEAR was.
local TAB_OFFSET_Y = 144
local LEFT_W = if PHONE then 206 else 150
local TAB_TOP, TAB_PITCH, TAB_H = if PHONE then 28 else 40, if PHONE then 55 else 50, if PHONE then 47 else 42
local GRID_X, GRID_W, GRID_TOP, GRID_H = if PHONE then 230 else 172, if PHONE then 886 else 474, 40, if PHONE then 352 else 362
-- (three a row, big enough for the item pictures: ItemIconConfig, user 2026-11-29 "inventory item renders")
local TILE_W, TILE_H, TILE_GAP = if PHONE then 208 else 146, if PHONE then 163 else 164, 10
local NAME_H = if PHONE then 48 else 24 -- (two lines on a phone: a long name on one came out 5 points high)
local RIGHT_X = if PHONE then 1136 else 660
local DESC_Y = if PHONE then 402 else 414
local DESC_W = if PHONE then GRID_W else PANEL_WIDTH - GRID_X - 20
local CONFIRM_SECONDS = 3
local FOOD_COLOUR = Color3.fromRGB(255, 150, 90)
local AWARD_COLOURS = { Color3.fromRGB(255, 205, 60), Color3.fromRGB(205, 214, 226), Color3.fromRGB(214, 138, 74) }
-- (CRATES in MISC's place, user 2026-11-29: bought crates wait here to be opened; MISC held nothing)
local CATEGORIES = { "ALL", "GEAR", "CRATES", "FOOD", "BOOSTS", "TROPHIES", "CLOTHES" }
-- (the plate designs' and bar skins' tab, once there is a way to get one: they come from the battle pass)
if PlateDesignConfig.any() and BattlePassConfig.open() then
	table.insert(CATEGORIES, #CATEGORIES, "SKINS")
end
-- The crate tiles' picture: the gear crate render (the battle pass's uploaded one; art/ui/battlepass/icon_gear_crate.png).
local CRATE_PICTURE = "rbxassetid://95599503509689" -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://83647025798504)
-- The equipment figure (art/scripts/draw_inventory_body_01.py; uploaded, art/ui/hudbar/hud_bar_icons.json).
local BODY_IMAGE = "rbxassetid://118373603881865" -- art/ui/hudbar/icon_inventory_body.png (hud_bar_icons.json)

local started = false

-- One thing in the grid: a stat piece, a Shop item, or an inventory item.
type Entry = {
	key: string, -- "piece:12", "shop:belt_black", "item:3"
	category: string, -- GEAR / CRATES / FOOD / TROPHIES / MISC (MISC: shown under ALL only)
	slot: string?, -- gear's slot id
	name: string,
	colour: Color3,
	qty: number,
	piece: any?,
	pieceId: string?,
	shop: any?,
	item: any?,
	itemId: string?,
	plates: PlateDesignConfig.Design?,
	rank: number, -- for sorting: best first
}

local function placeText(place: number): string
	return if place == 1 then "GOLD" elseif place == 2 then "SILVER" else "BRONZE"
end

InventoryMenu._openOn = nil :: ((string) -> ())?

-- Opens it on one of its groups, "CRATES" (UI/PurchaseCard).
function InventoryMenu.openOn(category: string)
	local open = InventoryMenu._openOn
	if open then
		open(category)
	end
end

function InventoryMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gearRemotes = GearRemotes.waitForClient(ReplicatedStorage)
	local clothesRemotes = ClothesRemotes.waitForClient(ReplicatedStorage)
	local itemRemotes = InventoryRemotes.waitForClient(ReplicatedStorage)
	local shopRemotes = ShopRemotes.waitForClient(ReplicatedStorage)

	local gui = make("ScreenGui", { Name = "Gear", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 })
	UIStyle.fitToScreen(gui)

	-- The INVENTORY tab on the left edge (where GEAR was).
	local tab = make("TextButton", {
		Name = "Tab", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, TAB_OFFSET_Y), Size = UDim2.fromOffset(150, 44),
		BackgroundColor3 = C.ink, BorderSizePixel = 0, AutoButtonColor = true, Text = "", Parent = gui,
	})
	UIStyle.stroke(tab, C.yellow, 2)
	local tabText = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -40, 1, 0), SIZES.body, C.white, UIStyle.heading())
	tabText.Text = "INVENTORY"
	tabText.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = SIZES.body, Parent = tabText })
	UIStyle.cue(tab, "star", UDim2.new(1, -30, 0, 10), 24)
	local keyHint = UIStyle.text(tab, "Key", UDim2.new(0, 10, 1, 2), UDim2.fromOffset(100, 16), SIZES.small, C.muted)
	keyHint.Text = "[" .. WornGearConfig.OpenKey.Name .. "]"
	keyHint.Visible = not UIStyle.isTouchOnly()

	-- The panel.
	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	if PHONE then
		UIPhone.sides(gui, holder)
	end
	UIStyle.titleTag(holder, "Tag", "INVENTORY", UDim2.fromOffset(-18, -30), UDim2.fromOffset(260, 52), nil, "star")
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)
	-- (the UI overhaul, user 2026-11-29: one style, a personality per screen) the Inventory is a CENTRAL gym locker; its
	-- tiles pop in as it opens (popTiles, below)
	local popOnOpen: () -> () = function() end
	UIScreen.adopt(gui, holder, { title = "INVENTORY", accent = Color3.fromRGB(255, 150, 40), icon = HudBar.icon("Inventory"),
		personality = "locker", sound = "BarRack", button = "Inventory",
		-- the faint backpack in the middle of the item box, showing through it as the KEN logo shows through the Ken clip's
		-- Macros panel (behind the body figure it crowded the slots; under the tabs it hid behind GEAR: ON)
		picture = { at = UDim2.fromScale((GRID_X + GRID_W / 2) / PANEL_WIDTH, (GRID_TOP + GRID_H / 2) / PANEL_HEIGHT),
			size = UDim2.fromScale(0.3, 0.5) }, onOpen = function()
			task.wait(0.15)
			popOnOpen()
		end })

	local gearView: GearRemotes.GearView? = nil
	local clothesView: ClothesRemotes.ClothesView? = nil
	local itemsView: InventoryRemotes.InventoryView? = nil
	local category = "ALL"
	local slotFilter: string? = nil
	local selectedKey: string? = nil
	local asking = false

	------------------------------------------------------------------ LEFT: categories and the gear toggle
	local categoryButtons: { [string]: TextButton } = {}
	for index, name in ipairs(CATEGORIES) do
		local button = make("TextButton", {
			Name = "Cat_" .. name, Position = UDim2.fromOffset(16, TAB_TOP + (index - 1) * TAB_PITCH), Size = UDim2.fromOffset(LEFT_W - 14, TAB_H),
			BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(),
			TextSize = if PHONE then UIPhone.TEXT else SIZES.body,
			TextColor3 = C.white, Text = name, Parent = body,
		})
		UIStyle.stroke(button, C.ink, 2, 0)
		-- the picked tab's slash mark, at its right end (inside it: outside, it ran onto the item grid)
		local picked = make("Frame", { Name = "Picked", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -5, 0.5, 0), Size = UDim2.fromOffset(11, 16), Visible = false, Parent = button })
		-- (small: at 30 high it covered the last letter of TROPHIES)
		UIStyle.cue(picked, "slashes", UDim2.fromOffset(0, 0), 16, C.ink)
		categoryButtons[name] = button
	end
	local gearToggle = make("TextButton", {
		Name = "GearToggle", Position = UDim2.fromOffset(16, TAB_TOP + #CATEGORIES * TAB_PITCH + (if PHONE then 8 else 12)),
		Size = UDim2.fromOffset(LEFT_W - (if PHONE then 14 else 6), if PHONE then 44 else 36),
		BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(),
		TextSize = if PHONE then UIPhone.TEXT else SIZES.small,
		TextColor3 = C.white, Text = "GEAR: ON", Parent = body,
	})
	UIStyle.stroke(gearToggle, C.yellow, 1, 0.3)

	------------------------------------------------------------------ MIDDLE: the grid (and the clothes rows)
	local gridHead = UIStyle.text(body, "GridHead", UDim2.fromOffset(GRID_X, 8), UDim2.fromOffset(GRID_W, 28),
		if PHONE then UIPhone.TEXT else SIZES.body, C.white, UIStyle.heading())
	local grid = make("ScrollingFrame", {
		Name = "ItemGrid", Position = UDim2.fromOffset(GRID_X, GRID_TOP), Size = UDim2.fromOffset(GRID_W, GRID_H), BackgroundColor3 = C.navyDeep,
		-- (see-through enough for the faint backpack behind it, UIScreen picture)
		BackgroundTransparency = 0.55, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
	})
	UIStyle.stroke(grid, C.white, 1, 0.7)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = grid })
	make("UIGridLayout", { CellSize = UDim2.fromOffset(TILE_W, TILE_H), CellPadding = UDim2.fromOffset(TILE_GAP, TILE_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	-- (outside the grid: inside its UIGridLayout the message was squeezed into one tile's width, a thin column; UI study)
	local noneLabel = UIStyle.text(body, "None", UDim2.fromOffset(GRID_X + 18, GRID_TOP + 18), UDim2.fromOffset(GRID_W - 36, 80), SIZES.body,
		C.muted, UIStyle.heading())
	noneLabel.TextWrapped = true
	noneLabel.Visible = false
	noneLabel.ZIndex = 3
	local clothesList = make("ScrollingFrame", {
		Name = "Clothes", Position = UDim2.fromOffset(GRID_X, GRID_TOP), Size = UDim2.fromOffset(PANEL_WIDTH - GRID_X - 20, GRID_H + 170),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, Parent = body,
	})

	------------------------------------------------------------------ RIGHT: equipment
	local equip = make("Frame", { Name = "Equipment", BackgroundTransparency = 1, Position = UDim2.fromOffset(RIGHT_X, 8),
		Size = UDim2.fromOffset(PANEL_WIDTH - RIGHT_X - 20, if PHONE then PANEL_HEIGHT - 20 else DESC_Y - 16), Parent = body })
	local equipHead = UIStyle.text(equip, "Head", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 28), if PHONE then UIPhone.TEXT else SIZES.body, C.white, UIStyle.heading())
	equipHead.Text = "EQUIPMENT"
	-- A lifter outline: head, torso, arms, legs, in a soft white line; broad like a powerlifter and as big as the space
	-- allows (user 2026-11-24: the slots sit on the body, so the body has to be big enough to hold them).
	local BODY = if PHONE then 1.4 else 1
	local OUTLINE_W, OUTLINE_H = 200 * BODY, 350 * BODY
	local outlineLeft = (PANEL_WIDTH - RIGHT_X - 20) / 2 - OUTLINE_W / 2
	local outlineTop = 34
	local outline = make("Frame", { Name = "Outline", BackgroundTransparency = 1, Position = UDim2.fromOffset(outlineLeft, outlineTop),
		Size = UDim2.fromOffset(OUTLINE_W, OUTLINE_H), Parent = equip })
	-- (the UI overhaul, user 2026-11-29: the figure was six boxes each with its own outline, "a crude grey body
	-- outline" in the UI study) one smooth lifter silhouette in the same place, so the slots still sit on the body
	-- (art/scripts/draw_inventory_body_01.py)
	make("ImageLabel", { Name = "Figure", BackgroundTransparency = 1, Image = BODY_IMAGE, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch, Parent = outline })
	-- The slots sit ON the body where each piece is worn (user 2026-11-24: "the singlet box can be on the top of the chest
	-- area, belts on the waist area, wrist wraps on the wrist area, knee sleeves on the knee area"); the bench shirt, the
	-- piece with sleeves, on the upper arm. Centres in the outline's own pixels; each label goes above or below its box
	-- so no two labels touch.
	local SLOT_SIZE = if PHONE then 76 else 60
	local SLOT_SPOTS: { [string]: { centre: Vector2, labelAbove: boolean } } = {
		Singlet = { centre = Vector2.new(100, 100), labelAbove = true }, -- the chest
		BenchShirt = { centre = Vector2.new(176, 104), labelAbove = false }, -- the right upper arm
		WristWraps = { centre = Vector2.new(24, 172), labelAbove = true }, -- the left wrist
		Belt = { centre = Vector2.new(100, 172), labelAbove = false }, -- the waist
		KneeSleeves = { centre = Vector2.new(100, 268), labelAbove = false }, -- the knees
		Accessory = { centre = Vector2.new(24, 62), labelAbove = true }, -- beside the head
		Outfit = { centre = Vector2.new(176, 214), labelAbove = false }, -- over the hip
	}
	local slotBoxes: { [string]: Frame } = {}
	for _, slot in ipairs(WornGearConfig.Slots) do
		local spot = SLOT_SPOTS[slot.id] or { centre = Vector2.new(100, 300), labelAbove = false }
		local centre = spot.centre * BODY
		if PHONE and spot.centre.X ~= 100 then
			-- (a little farther out: their names are wider there)
			centre += Vector2.new(if spot.centre.X < 100 then -20 else 20, 0)
		end
		local box = make("TextButton", { Name = "Slot_" .. slot.id,
			Position = UDim2.fromOffset(outlineLeft + centre.X - SLOT_SIZE / 2, outlineTop + centre.Y - SLOT_SIZE / 2),
			Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE), ZIndex = 3,
			BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, AutoButtonColor = true, Text = "", Parent = equip })
		box:SetAttribute("PadLast", true)
		UIFancy.corner(box, UDim.new(0, 10))
		UIStyle.stroke(box, C.white, 1.5, 0.4)
		-- (bigger: the slot names were tiny and touched the boxes, UI study)
		local wide, high = if PHONE then 38 else 18, if PHONE then 26 else 18
		local label = UIStyle.text(box, "Label", UDim2.new(0, -wide, if spot.labelAbove then 0 else 1, if spot.labelAbove then -high - 3 else 3),
			UDim2.new(1, wide * 2, 0, high), SIZES.small, C.white, UIStyle.heading())
		label.Text = slot.label
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextScaled = true
		label.ZIndex = 4
		make("UIStroke", { Thickness = 1.5, Color = C.ink, Parent = label })
		slotBoxes[slot.id] = box :: any
		box.Activated:Connect(function()
			category, slotFilter = "GEAR", slot.id
			InventoryMenu._refreshAll()
		end)
	end

	------------------------------------------------------------------ BOTTOM: the chosen item
	local desc = make("Frame", { Name = "Description", Position = UDim2.fromOffset(GRID_X, DESC_Y), Size = UDim2.fromOffset(DESC_W, 166),
		BackgroundColor3 = C.navyDeep, BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = body })
	UIStyle.stroke(desc, C.yellow, 1.5, 0.3)
	local descPreview = make("Frame", { Name = "Preview", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(146, 146),
		BackgroundColor3 = C.navy, BorderSizePixel = 0, Parent = desc })
	local descPreviewEdge = UIStyle.stroke(descPreview, C.white, 2, 0.4)
	local descName = UIStyle.text(desc, "Name", UDim2.fromOffset(170, 10), UDim2.fromOffset(440, 34), SIZES.heading, C.white, UIStyle.heading())
	descName.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = SIZES.heading, Parent = descName })
	local descSub = UIStyle.text(desc, "Sub", UDim2.fromOffset(170, 46), UDim2.fromOffset(440, 22), SIZES.small, C.yellow, UIStyle.heading())
	local descBody = UIStyle.text(desc, "Body", UDim2.fromOffset(170, 70), UDim2.fromOffset(440, 54), SIZES.small, C.white)
	descBody.TextWrapped = true
	descBody.RichText = true
	descBody.TextYAlignment = Enum.TextYAlignment.Top
	local status = UIStyle.text(desc, "Status", UDim2.fromOffset(170, 128), UDim2.fromOffset(440, 28), SIZES.small, C.muted)
	if not UIStyle.isTouchOnly() then
		-- (a long message gets two smaller lines: its end was cut off)
		status.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = SIZES.small, Parent = status })
	end
	local primary = make("TextButton", { Name = "Primary", Position = UDim2.new(1, -196, 0, 10), Size = UDim2.fromOffset(180, 46),
		BackgroundColor3 = C.yellow, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(), TextSize = SIZES.heading,
		TextColor3 = C.ink, Text = "", Visible = false, Parent = desc })
	UIFancy.corner(primary, UDim.new(0, 10))
	local secondary = make("TextButton", { Name = "Secondary", Position = UDim2.new(1, -196, 0, 62), Size = UDim2.fromOffset(180, 40),
		BackgroundColor3 = C.empty, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(), TextSize = SIZES.body,
		TextColor3 = C.white, Text = "", Visible = false, Parent = desc })
	UIFancy.corner(secondary, UDim.new(0, 10))
	--[[
		HOW MANY of a plate's steaks or meals to eat (user 2027-01-01: "make it where players can pick how much steaks or meat
		meals to eat ... just add that option"): all of them unless they pick fewer. Tap or hold - and +, or type a number; past
		either end it goes round, so + on all of them is 1. The server counts again and keeps the rest (ProfileOperations.useItem).
	]]
	-- (a phone's menu is drawn at under half size: taller and wider buttons there, for a thumb)
	local pickHigh, stepWide = if PHONE then 58 else 40, if PHONE then 58 else 42
	local picker = make("Frame", { Name = "Amount", Position = UDim2.new(1, -196, 0, if PHONE then 59 else 62), Size = UDim2.fromOffset(180, pickHigh),
		BackgroundTransparency = 1, Visible = false, Parent = desc })
	local amountKey: string? = nil
	local amount, amountMost = 1, 1
	local onAmount: (() -> ())? = nil
	local number = make("TextBox", { Name = "Number", Position = UDim2.fromOffset(stepWide + 4, 0), Size = UDim2.fromOffset(172 - 2 * stepWide, pickHigh), BackgroundColor3 = C.ink,
		BorderSizePixel = 0, FontFace = UIStyle.heading(), TextSize = SIZES.body, TextColor3 = C.white, Text = "1", ClearTextOnFocus = true,
		Selectable = false, Parent = picker })
	UIFancy.corner(number, UDim.new(0, 8))
	UIStyle.stroke(number, C.yellow, 1.5, 0.2)
	number.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = SIZES.body, Parent = number })
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = number })
	local function setAmount(to: number)
		amount = math.clamp(math.floor(to), 1, amountMost)
		number.Text = if PHONE then tostring(amount) else string.format("%d / %d", amount, amountMost)
		if onAmount then
			onAmount()
		end
	end
	number.FocusLost:Connect(function()
		setAmount(tonumber(string.match(number.Text, "%d+")) or amount)
	end)
	for index, by in ipairs({ -1, 1 }) do
		local step = make("TextButton", { Name = if by < 0 then "Less" else "More", Position = UDim2.fromOffset((index - 1) * (180 - stepWide), 0), Size = UDim2.fromOffset(stepWide, pickHigh),
			BackgroundColor3 = C.yellow, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(), TextSize = SIZES.heading,
			TextColor3 = C.ink, Text = if by < 0 then "−" else "+", Parent = picker })
		UIFancy.corner(step, UDim.new(0, 8))
		local holding = 0
		step.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch
				and input.KeyCode ~= Enum.KeyCode.ButtonA then
				return
			end
			holding += 1
			local mine = holding
			setAmount(if by > 0 and amount >= amountMost then 1 elseif by < 0 and amount <= 1 then amountMost else amount + by)
			task.wait(0.4)
			local steps = 0
			while holding == mine and picker.Visible and picker:IsDescendantOf(gui) do
				local next = amount + by * (if steps > 30 then 5 elseif steps > 12 then 2 else 1)
				if math.clamp(next, 1, amountMost) == amount then
					return
				end
				setAmount(next)
				steps += 1
				task.wait(0.06)
			end
		end)
		step.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
				or input.KeyCode == Enum.KeyCode.ButtonA or input.UserInputType == Enum.UserInputType.MouseMovement then
				holding += 1
			end
		end)
	end
	-- HOLD / PUT AWAY (GAME_DESIGN §42): any item, held out in the hand like a Roblox gear (HoldService).
	local holdButton = make("TextButton", { Name = "Hold", Position = UDim2.new(1, -196, 0, 108), Size = UDim2.fromOffset(180, 40),
		BackgroundColor3 = C.navy, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(), TextSize = SIZES.body,
		TextColor3 = C.white, Text = "HOLD", Visible = false, Parent = desc })
	UIFancy.corner(holdButton, UDim.new(0, 10))
	UIStyle.stroke(holdButton, C.yellow, 1.5, 0.2)
	-- REPLAY, on a Legendary's picture: its cutscene again (GAME_DESIGN §40.3).
	local replayButton = make("TextButton", { Name = "Replay", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, 83, 0, 152),
		Size = UDim2.fromOffset(130, 34), BackgroundColor3 = C.ink, BorderSizePixel = 0, AutoButtonColor = true, FontFace = UIStyle.heading(),
		TextSize = SIZES.small, TextColor3 = C.white, Text = "REPLAY SCENE", ZIndex = 5, Visible = false, Parent = desc })
	UIFancy.corner(replayButton, UDim.new(0, 8))
	UIStyle.stroke(replayButton, C.yellow, 1.5, 0.2)
	-- On a phone the menu is under half size and these words came out 7 pixels high (Studio 2026-12-27; a crate's chances
	-- must be readable). There they are bigger and start where the picture was: the picked tile right above shows it too.
	-- A Legendary keeps its picture, for the REPLAY button on it.
	if UIStyle.isTouchOnly() then
		for _, label in ipairs({ descSub, descBody, status }) do
			label.TextScaled = true
			make("UITextSizeConstraint", { MaxTextSize = 26, Parent = label })
		end
		local function layOut()
			local left = if replayButton.Visible then 170 else 14
			local width = DESC_W - 210 - left
			descPreview.Visible = replayButton.Visible
			descName.Position, descName.Size = UDim2.fromOffset(left, 6), UDim2.fromOffset(width, 34)
			descSub.Position, descSub.Size = UDim2.fromOffset(left, 40), UDim2.fromOffset(width, 26)
			descBody.Position = UDim2.fromOffset(left, 68)
			descBody.Size = UDim2.fromOffset(width, if status.Text == "" then 92 else 64)
			status.Position, status.Size = UDim2.fromOffset(left, 134), UDim2.fromOffset(width, 28)
		end
		replayButton:GetPropertyChangedSignal("Visible"):Connect(layOut)
		status:GetPropertyChangedSignal("Text"):Connect(layOut)
		layOut()
	end
	local replayPiece: GearStats.Piece? = nil
	local holdKey: string? = nil
	local primaryAction: (() -> ())? = nil
	local secondaryAction: (() -> ())? = nil
	primary.Activated:Connect(function()
		if primaryAction then
			task.spawn(primaryAction :: () -> ())
		end
	end)
	secondary.Activated:Connect(function()
		if secondaryAction then
			task.spawn(secondaryAction :: () -> ())
		end
	end)

	------------------------------------------------------------------ previews
	-- A 3D model preview in a ViewportFrame (food, trophies), turned a little.
	local function modelPreview(parent: GuiObject, modelName: string): ViewportFrame?
		local models = ReplicatedStorage:FindFirstChild("KitchenModels")
		local source = models and models:FindFirstChild(modelName)
		local viewport = make("ViewportFrame", { Name = "Preview", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(170, 160, 150), LightColor = Color3.fromRGB(255, 245, 230), LightDirection = Vector3.new(-0.4, -1, 0.3),
			Parent = parent })
		if source == nil or not source:IsA("Model") then
			return viewport
		end
		local model = source:Clone()
		model:PivotTo(CFrame.Angles(0, math.rad(25), 0))
		model.Parent = viewport
		local size = model:GetExtentsSize()
		local reach = math.max(size.X, size.Y, size.Z)
		local camera = make("Camera", { FieldOfView = 30, Parent = viewport })
		camera.CFrame = CFrame.lookAt(Vector3.new(0, reach * 0.9, -reach * 1.7), Vector3.new(0, size.Y * 0.1, 0))
		viewport.CurrentCamera = camera
		return viewport
	end

	-- The trophy or medal the server put in ReplicatedStorage.ItemModels, in this one's metal.
	local function awardPreview(parent: GuiObject, kind: string, colour: Color3): ViewportFrame?
		local models = ReplicatedStorage:FindFirstChild("ItemModels")
		local source = models and models:FindFirstChild(kind)
		if source == nil or not source:IsA("Model") then
			return nil
		end
		local viewport = make("ViewportFrame", { Name = "Preview", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(170, 160, 150), LightColor = Color3.fromRGB(255, 245, 230), LightDirection = Vector3.new(-0.4, -1, 0.3),
			Parent = parent })
		local model = source:Clone()
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and (part.Name == "Trophy_Metal" or string.find(part.Name, "Disc") ~= nil) then
				part.Color = colour
			end
		end
		model:PivotTo(CFrame.Angles(0, math.rad(20), 0))
		model.Parent = viewport
		local size = model:GetExtentsSize()
		local reach = math.max(size.X, size.Y, size.Z)
		local camera = make("Camera", { FieldOfView = 30, Parent = viewport })
		local cf = model:GetBoundingBox()
		camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, reach * 0.25, -reach * 2.1), cf.Position)
		viewport.CurrentCamera = camera
		return viewport
	end

	local function previewFor(parent: GuiObject, entry: Entry)
		if entry.plates then
			if entry.plates.picture then
				make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = entry.plates.picture, ScaleType = Enum.ScaleType.Fit,
					Position = UDim2.fromScale(0.04, 0.02), Size = UDim2.fromScale(0.92, 0.94), Parent = parent })
			else
				local label = UIStyle.text(parent, "Plates", UDim2.fromScale(0.05, 0.2), UDim2.fromScale(0.9, 0.6), SIZES.heading, entry.colour,
					UIStyle.heading())
				label.Text = "PLATES"
				label.TextXAlignment = Enum.TextXAlignment.Center
				label.TextScaled = true
			end
		elseif entry.piece or entry.shop then
			local look = if entry.piece then ShopConfig.find(entry.piece.look) else entry.shop
			if look then
				GearPreview.build(parent, look, UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, -4))
			end
		elseif entry.item and entry.item.type == "Crate" then
			-- the crate picture on a glow of the crate's own colour (a season crate has its own picture)
			local season = PlateDesignConfig.crate(entry.item.crate)
			local glow = make("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55),
				Size = UDim2.fromScale(0.8, 0.6), BackgroundColor3 = entry.colour, BackgroundTransparency = 0.55, BorderSizePixel = 0,
				Parent = parent })
			UIFancy.corner(glow, UDim.new(0.5, 0))
			make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = if season then season.picture else CRATE_PICTURE, ScaleType = Enum.ScaleType.Fit,
				Position = UDim2.fromScale(0.06, 0.04), Size = UDim2.fromScale(0.88, 0.92), Parent = parent })
		elseif entry.item and entry.item.type == "Food" then
			modelPreview(parent, if entry.item.food == "Meal" then "MeetMeal" else "BigSteak")
		elseif entry.item and entry.item.type == "Booster" then
			local spec = RareStrongmanConfig.booster(entry.item.booster)
			local glow = make("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55),
				Size = UDim2.fromScale(0.8, 0.6), BackgroundColor3 = entry.colour, BackgroundTransparency = 0.55, BorderSizePixel = 0,
				Parent = parent })
			UIFancy.corner(glow, UDim.new(0.5, 0))
			if spec and spec.icon ~= "" then
				make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = spec.icon, ScaleType = Enum.ScaleType.Fit,
					Position = UDim2.fromScale(0.06, 0.04), Size = UDim2.fromScale(0.88, 0.92), Parent = parent })
			else
				local label = UIStyle.text(parent, "Percent", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SIZES.heading, entry.colour,
					UIStyle.heading())
				label.Text = if spec then "+" .. spec.percent .. "%" else "BOOST"
				label.TextXAlignment = Enum.TextXAlignment.Center
				label.TextScaled = true
			end
		elseif entry.item and (entry.item.type == "Trophy" or entry.item.type == "Medal") then
			local viewport = awardPreview(parent, entry.item.type, entry.colour)
			if viewport == nil then
				local letter = UIStyle.text(parent, "Place", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SIZES.heading, entry.colour, UIStyle.heading())
				letter.Text = string.format("%s\n%s", if entry.item.type == "Trophy" then "TROPHY" else "MEDAL", placeText(entry.item.place or 3))
				letter.TextXAlignment = Enum.TextXAlignment.Center
				letter.TextScaled = true
			end
		end
	end

	------------------------------------------------------------------ the entries
	local function entries(): { Entry }
		local list: { Entry } = {}
		local gear = gearView
		if gear then
			local owned: { [string]: boolean } = {}
			for _, id in ipairs(gear.owned) do
				owned[id] = true
			end
			for id, piece in pairs(gear.pieces) do
				local rarity = GearStats.rarity(piece.rarity)
				local mythic = PlateDesignConfig.sectionOfGear(piece.look)
				if rarity then
					table.insert(list, { key = "piece:" .. id, category = "GEAR", slot = piece.slot, name = GearStats.pieceName(piece),
						colour = if mythic then mythic.colour else rarity.colour, qty = 1, piece = piece, pieceId = id, rank = 1000 + GearStats.rank(piece.rarity) * 10 })
				end
			end
			for _, item in ipairs(ShopConfig.Items) do
				if owned[item.id] then
					local slotId: string? = nil
					for _, slot in ipairs(WornGearConfig.Slots) do
						if slot.category == item.category then
							slotId = slot.id
						end
					end
					table.insert(list, { key = "shop:" .. item.id, category = "GEAR", slot = slotId, name = string.upper(item.name),
						colour = C.white, qty = 1, shop = item, rank = 500 })
				end
			end
		end
		local plates = itemsView and itemsView.plates
		if plates then
			for index, design in ipairs(PlateDesignConfig.Designs) do
				-- (a season crate's gear is a piece in GEAR)
				if plates.owned[design.id] and design.kind ~= "Gear" then
					table.insert(list, { key = "plates:" .. design.id, category = "SKINS", name = if design.kind == "Bar" then PlateDesignConfig.fullName(design) else design.name, colour = design.colour,
						qty = 1, plates = design, rank = 900 - index })
				end
			end
		end
		for id, item in pairs(if itemsView then itemsView.items else {}) do
			if item.type == "Food" then
				local meal = item.food == "Meal"
				table.insert(list, { key = "item:" .. id, category = "FOOD", name = string.format("%d %s", item.count or 0,
					if meal then (if item.count == 1 then "MEET MEAL" else "MEET MEALS") else (if item.count == 1 then "STEAK" else "STEAKS")), colour = FOOD_COLOUR, qty = item.qty, item = item, itemId = id,
					rank = 2000 + (item.count or 0) })
			elseif item.type == "Crate" then
				local crate: { name: string, colour: Color3 }? = PlateDesignConfig.crate(item.crate) or GearStats.crate(item.crate)
				if crate then
					table.insert(list, { key = "item:" .. id, category = "CRATES", name = crate.name,
						colour = crate.colour:Lerp(Color3.new(1, 1, 1), 0.75), qty = item.qty, item = item, itemId = id, rank = 4000 })
				end
			elseif item.type == "Booster" then
				-- the rare strongman's Stat Gain Boosters (GAME_DESIGN §45)
				local spec = RareStrongmanConfig.booster(item.booster)
				if spec then
					table.insert(list, { key = "item:" .. id, category = "BOOSTS", name = string.format("%s  %s", spec.name,
						RareStrongmanConfig.lengthText(item.minutes)), colour = spec.colour, qty = item.qty, item = item, itemId = id,
						rank = 2500 + spec.percent + (item.minutes or 0) / 100 })
				end
			elseif item.type == "Medal" or item.type == "Trophy" then
				local place = item.place or 3
				table.insert(list, { key = "item:" .. id, category = "TROPHIES", name = string.format("%s %s %s", string.upper(item.level or ""),
					placeText(place), string.upper(item.type)), colour = AWARD_COLOURS[place] or C.white, qty = item.qty, item = item,
					itemId = id, rank = 3000 + (4 - place) * 10 + (if item.type == "Trophy" then 100 else 0) })
			else
				table.insert(list, { key = "item:" .. id, category = "MISC", name = string.upper(item.type), colour = C.white, qty = item.qty,
					item = item, itemId = id, rank = 0 })
			end
		end
		table.sort(list, function(a, b)
			if a.rank ~= b.rank then
				return a.rank > b.rank
			end
			return a.key < b.key
		end)
		return list
	end

	local function find(key: string?): Entry?
		if key == nil then
			return nil
		end
		for _, entry in ipairs(entries()) do
			if entry.key == key then
				return entry
			end
		end
		return nil
	end

	------------------------------------------------------------------ asking the server
	local refreshAll: () -> ()

	local function say(text: string, good: boolean?)
		status.TextColor3 = if good == true then C.yellow elseif good == false then C.red else C.muted
		status.Text = text
	end

	local function askGear(remote: RemoteFunction, ...: any)
		if asking then
			return
		end
		asking = true
		say("Changing...")
		local args = table.pack(...)
		local ok, done, message, newView = pcall(function()
			return remote:InvokeServer(table.unpack(args, 1, args.n))
		end)
		asking = false
		if ok then
			say(if typeof(message) == "string" then message else "", done == true)
			if typeof(newView) == "table" then
				gearView = newView
				refreshAll()
			end
		else
			say("That didn't go through. Try again.", false)
		end
	end

	local function askClothes(remote: RemoteFunction, ...: any)
		if asking then
			return
		end
		asking = true
		local args = table.pack(...)
		local ok, done, message, newView = pcall(function()
			return remote:InvokeServer(table.unpack(args, 1, args.n))
		end)
		asking = false
		if ok then
			say(if typeof(message) == "string" then message else "", done == true)
			if typeof(newView) == "table" then
				clothesView = newView
				refreshAll()
			end
		end
	end

	-- Whether these plates or this bar skin are on the player's own bar.
	local function onTheBar(design: PlateDesignConfig.Design): boolean
		local plates = itemsView and itemsView.plates
		return plates ~= nil and (if design.kind == "Bar" then plates.bar else plates.worn) == design.id
	end

	-- Puts a plate design or a bar skin on the player's own bar ("" = the CENTRAL plates back, PlainBar = the plain bar).
	local function wearPlates(id: string)
		if asking then
			return
		end
		asking = true
		local ok, worn, message, view = pcall(function()
			return itemRemotes.wearPlates:InvokeServer(id)
		end)
		asking = false
		if ok then
			if typeof(view) == "table" then
				itemsView = view
			end
			say(if typeof(message) == "string" then message else "", worn == true)
			refreshAll()
		else
			say("That didn't go through. Try again.", false)
		end
	end

	local function eat(itemId: string, many: number?)
		if asking then
			return
		end
		asking = true
		local ok, answer = pcall(function()
			return itemRemotes.use:InvokeServer(itemId, many)
		end)
		asking = false
		if ok and typeof(answer) == "table" then
			if typeof(answer.view) == "table" then
				itemsView = answer.view
			end
			if typeof(answer.kitchen) == "table" then
				BoostBar.show(answer.kitchen)
			end
			if answer.outcome == "Eaten" and typeof(answer.percent) == "number" then
				local left = if typeof(answer.kitchen) == "table"
					then (if answer.kind == "Meal" then answer.kitchen.mealLeft else answer.kitchen.boostLeft) else nil
				local chomp = make("Sound", { SoundId = KitchenConfig.Sounds.Eat, Volume = 0.9, Parent = gui })
				chomp:Play()
				task.delay(3, function()
					chomp:Destroy()
				end)
				BoostBar.celebrate(string.format("%s %s FOR %s", KitchenConfig.percentText(answer.percent),
					if answer.kind == "Meal" then "STATS FROM MEETS" else "STATS FROM RACKS", if typeof(left) == "number" then KitchenConfig.clockText(left) else ""),
					if answer.kind == "Meal" then "MEAL EATEN!" else "STEAK EATEN!")
				say(if answer.kind == "Meal" then "Eaten! Meets now give you " .. KitchenConfig.percentText(answer.percent) .. " stats."
					else "Eaten! Racks now give you " .. KitchenConfig.percentText(answer.percent) .. " stats.", true)
			elseif answer.outcome == "Boosted" and typeof(answer.percent) == "number" then
				BoostBar.celebrate(string.format("+%d%% STATS FROM RACKS AND MEETS", answer.percent), "EXPERIMENT ON!")
				say(string.format("It's working! Racks and meets give you +%d%% stats.", answer.percent), true)
			elseif answer.outcome == "Full" then
				say("No room in your inventory for the rest. Eat all of them, or make room first.", false)
			elseif answer.outcome == "BiggerRunning" then
				say("A bigger flask is already working. Drink this one when it ends.", false)
			else
				say("That didn't go through. Try again.", false)
			end
			refreshAll()
		end
	end

	-- An unopened crate of this kind they still have, and how many of them.
	local function crateLike(kind: string?): (string?, number)
		local id: string?, count = nil, 0
		for itemId, item in pairs(if itemsView then itemsView.items else {}) do
			if item.type == "Crate" and item.crate == kind then
				id, count = itemId, count + (item.qty or 1)
			end
		end
		return id, count
	end

	-- Opens one crate: the server rolls and saves the piece, then the screen closes for the opening and its reel
	-- (CrateOpening), and the lists are read again meanwhile. True = OPEN NEXT was pressed. A crate that didn't open: why.
	local lastOpened = -math.huge
	local function openOne(itemId: string, kind: string?): (boolean, string?)
		-- (the server takes one ask every 0.4 seconds, ShopService)
		task.wait(math.max(0, 0.45 - (os.clock() - lastOpened)))
		lastOpened = os.clock()
		local _, count = crateLike(kind)
		asking = true
		say("Opening...")
		-- (their first ever: its reel shows what a legendary looks like)
		local first = player:GetAttribute(TutorialConfig.StepAttribute) == "Crate" or (gearView ~= nil and next(gearView.pieces) == nil)
		local ok, done, message, pieceId, piece, crateId, prize = pcall(function()
			return shopRemotes.openItem:InvokeServer(itemId)
		end)
		asking = false
		local season = if ok and done and typeof(prize) == "table" then PlateDesignConfig.crate(crateId) else nil
		local crate = if ok then GearStats.crate(crateId) else nil
		if season == nil and not (ok and done and typeof(pieceId) == "string" and typeof(piece) == "table" and crate) then
			return false, if ok and typeof(message) == "string" then message else "That crate didn't open. Try again."
		end
		say("")
		holder.Visible = false
		-- (the list from before this crate: whether they had a piece like it, so its cutscene was seen)
		local won: any = if season then (prize :: any).piece else piece
		local had = false
		for _, old in pairs(if gearView then gearView.pieces else {}) do
			had = had or (won ~= nil and old.look == won.look and old.rarity == won.rarity)
		end
		-- (read again while it plays: the crate is used up and the piece is new)
		local fresh = false
		task.spawn(function()
			pcall(function()
				itemsView = itemRemotes.get:InvokeServer() or itemsView
			end)
			pcall(function()
				gearView = gearRemotes.get:InvokeServer() or gearView
			end)
			fresh = true
		end)
		local onward
		if season then
			onward = CrateOpening.playSeason(season, prize :: any, had, count - 1)
		else
			onward = CrateOpening.play(crate :: any, pieceId :: any, piece :: any, first, had, count - 1)
		end
		local waited = os.clock()
		while not fresh and os.clock() - waited < 3 do
			task.wait()
		end
		return onward, nil
	end

	--[[
		OPEN on a crate, and OPEN NEXT on its card for as long as there are more of the same. Then this screen is back, with the
		next one like it picked already (user 2026-12-30: "when someone is opening a crate, their inventory stays open so they
		can just keep clicking open"). Not in the tutorial: its next step starts there.
	]]
	local function openCrate(itemId: string)
		if asking or CrateOpening.isBusy() then
			return
		end
		local item = if itemsView then itemsView.items[itemId] else nil
		local kind = if item then item.crate else nil
		local teaching = player:GetAttribute(TutorialConfig.StepAttribute) == "Crate"
		local id: string?, why = itemId, nil :: string?
		while id do
			local onward
			onward, why = openOne(id, kind)
			id = if onward then crateLike(kind) else nil
		end
		CrateOpening.finish()
		local like = crateLike(kind)
		selectedKey = if like then "item:" .. like else nil
		if teaching or MenuKeys.isOnTurn() then
			return
		end
		holder.Visible = true
		-- (SCRAP or WEAR on the card changed the gear after it was read)
		pcall(function()
			gearView = gearRemotes.get:InvokeServer() or gearView
		end)
		if holder.Visible then
			refreshAll()
			say(why or "", if why then false else nil)
		end
	end

	------------------------------------------------------------------ drawing
	local function showDescription(entry: Entry?)
		for _, child in ipairs(descPreview:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		primary.Visible, secondary.Visible = false, false
		picker.Visible, onAmount = false, nil
		holdButton.Position = UDim2.new(1, -196, 0, 108)
		primaryAction, secondaryAction = nil, nil
		replayPiece = if entry then entry.piece else nil
		replayButton.Visible = replayPiece ~= nil and LegendaryReveal.canReplay(replayPiece)
		holdButton.Visible = entry ~= nil and entry.plates == nil and not (entry.item and (entry.item.type == "Crate" or entry.item.type == "Booster"))
		holdKey = if entry then entry.key else nil
		if entry then
			local holding = player:GetAttribute("HeldItem") == entry.key
			holdButton.Text = if holding then "PUT AWAY" else "HOLD"
			holdButton.BackgroundColor3 = if holding then C.yellow else C.navy
			holdButton.TextColor3 = if holding then C.ink else C.white
		end
		if entry == nil then
			descName.Text, descSub.Text = "", ""
			descBody.Text = "Pick an item to see it here."
			descPreviewEdge.Color = C.white
			return
		end
		descPreviewEdge.Color = entry.colour
		previewFor(descPreview, entry)
		descName.Text = entry.name .. (if entry.qty > 1 then string.format("  x%d", entry.qty) else "")
		descName.TextColor3 = entry.colour
		local gear = gearView
		if entry.plates then
			local design = entry.plates
			local bar = design.kind == "Bar"
			descSub.Text = if bar then "BAR SKIN" else "PLATE DESIGN"
			descBody.Text = design.blurb .. (if bar then "\nThe bar you lift, in the gym and at meets. Everyone sees it. Looks only."
				else "\nThe plates on your bar, in the gym and at meets. Everyone sees them. Looks only.")
			primary.Visible = true
			if onTheBar(design) then
				primary.Text, primary.BackgroundColor3 = "IN USE", C.empty
				secondary.Visible = true
				secondary.Text = "TAKE OFF"
				secondaryAction = function()
					wearPlates(if bar then PlateDesignConfig.PlainBar else "")
				end
			else
				primary.Text, primary.BackgroundColor3 = "USE", C.yellow
				primaryAction = function()
					wearPlates(design.id)
				end
			end
		elseif entry.piece and entry.pieceId and gear then
			local piece = entry.piece
			local rarity = GearStats.rarity(piece.rarity)
			local slotLabel = ""
			for _, slot in ipairs(WornGearConfig.Slots) do
				if slot.id == piece.slot then
					slotLabel = slot.label
				end
			end
			local mythic = PlateDesignConfig.sectionOfGear(piece.look)
			descSub.Text = string.format("%s  ·  %s", if mythic then mythic.name else string.upper(piece.rarity), slotLabel)
			-- What it gives, big and gold; what that means under it, small.
			local gives, means = GearStats.pieceText(piece)
			descBody.Text = string.format('<font size="20" color="#%s"><b>%s</b></font>\n%s', C.yellow:ToHex(), string.upper(gives), means)
			-- (a set's piece: how much of the set is on, and what all of it gives)
			local set = GearStats.setOf(piece.look)
			if set then
				local looks: { [string]: string } = {}
				for slotId, id in pairs(gear.wearingPieces) do
					local one = gear.pieces[id]
					if one then
						looks[slotId] = one.look
					end
				end
				descBody.Text ..= string.format("\n%s %d / %d worn. All %d: +%s technique on every lift.", set.name, GearStats.setCount(set, looks),
					#set.slots, #set.slots, GearStats.shown(set.technique))
			end
			local isWorn = gear.wearingPieces[piece.slot] == entry.pieceId
			local test = gear.suitTests[piece.rarity]
			local locked = GearStats.suit(piece.rarity) ~= nil and not (test and test.passed)
			primary.Visible = true
			if isWorn then
				primary.Text, primary.BackgroundColor3 = "WORN", C.empty
			elseif locked and test and test.waitSeconds > 0 then
				primary.Text, primary.BackgroundColor3 = GearStats.waitText(test.waitSeconds), C.empty
			elseif locked then
				primary.Text, primary.BackgroundColor3 = "TEST", C.yellow
				primaryAction = function()
					askGear(gearRemotes.startTest, entry.pieceId)
					holder.Visible = false
				end
			else
				primary.Text, primary.BackgroundColor3 = "WEAR", C.yellow
				primaryAction = function()
					askGear(gearRemotes.setPiece, entry.pieceId)
				end
			end
			if isWorn then
				secondary.Visible = true
				secondary.Text = "TAKE OFF"
				secondaryAction = function()
					askGear(gearRemotes.set, piece.slot, false)
				end
			elseif rarity and GearStats.canScrap(piece) then
				secondary.Visible = true
				secondary.Text = "SCRAP +" .. rarity.scrap
				local sureUntil = 0
				secondaryAction = function()
					if os.clock() >= sureUntil then
						sureUntil = os.clock() + CONFIRM_SECONDS
						secondary.Text = "SURE? +" .. rarity.scrap
						task.delay(CONFIRM_SECONDS + 0.05, function()
							if os.clock() >= sureUntil and secondary.Parent then
								secondary.Text = "SCRAP +" .. rarity.scrap
							end
						end)
						return
					end
					askGear(gearRemotes.scrap, entry.pieceId)
					selectedKey = nil
				end
			end
		elseif entry.shop and gear then
			local item = entry.shop
			descSub.Text = string.format("COSMETIC  ·  %s", item.category)
			descBody.Text = "Looks only. Gear from crates has stats."
			local isWorn = entry.slot ~= nil and gear.wearing[entry.slot :: string] == item.id and gear.wearingPieces[entry.slot :: string] == nil
			primary.Visible = true
			if isWorn then
				primary.Text, primary.BackgroundColor3 = "WORN", C.empty
				secondary.Visible = true
				secondary.Text = "TAKE OFF"
				secondaryAction = function()
					askGear(gearRemotes.set, entry.slot, false)
				end
			else
				primary.Text, primary.BackgroundColor3 = "WEAR", C.yellow
				primaryAction = function()
					askGear(gearRemotes.set, entry.slot, item.id)
				end
			end
		elseif entry.item and entry.item.type == "Food" and entry.itemId then
			local item = entry.item
			local meal = item.food == "Meal"
			local most = item.count or 1
			primary.Visible = true
			primary.BackgroundColor3 = Color3.fromRGB(120, 230, 90)
			-- (said again at every - and +: what that many give, and a boost they would lose by it)
			onAmount = function()
				local percent = KitchenConfig.boostPercent(amount, item.food)
				descSub.Text = string.format("%s %s  ·  %s", KitchenConfig.percentText(percent), if meal then "STATS FROM MEETS" else "STATS FROM RACKS",
					KitchenConfig.hoursText(item.hours or KitchenConfig.BoostHours))
				local now, left = BoostBar.running(item.food :: string)
				if now and left and math.abs(now - percent) > 1e-6 then
					descBody.Text = string.format('<font color="#FF8C82"><b>This takes the place of your %s</b></font> (%s left). Only the same amount adds its hours.',
						KitchenConfig.percentText(now), KitchenConfig.clockText(left))
				else
					descBody.Text = (if meal then "Eat, then compete: good lifts raise your Competition Number and technique more while it lasts."
						else "Eat, then train at a rack: your Competition Number and technique go up faster while it lasts.")
						.. " The same amount again adds its hours (up to 24)."
				end
				primary.Text = if most < 2 then "EAT" elseif amount >= most then "EAT ALL" else string.format("EAT %d", amount)
			end
			if amountKey ~= entry.key then
				amountKey, amount = entry.key, most
			end
			amountMost = most
			picker.Visible = most > 1
			holdButton.Position = UDim2.new(1, -196, 0, if PHONE and most > 1 then 121 else 108)
			setAmount(amount)
			primaryAction = function()
				local many = amount
				-- (the plate that is left starts at all of it again)
				amountKey = nil
				eat(entry.itemId :: string, if many < most then many else nil)
			end
		elseif entry.item and entry.item.type == "Booster" and entry.itemId then
			local spec = RareStrongmanConfig.booster(entry.item.booster)
			descSub.Text = string.format("+%d%% STATS FROM RACKS AND MEETS  ·  %s", if spec then spec.percent else 0,
				RareStrongmanConfig.lengthText(entry.item.minutes))
			descBody.Text = "From the rare strongman's bag. Drink it, then train or compete: your Competition Number and technique go up faster "
				.. "while it runs. One at a time: the same size adds its time, a bigger one replaces a smaller."
			primary.Visible = true
			primary.Text, primary.BackgroundColor3 = "DRINK", Color3.fromRGB(255, 196, 60)
			primaryAction = function()
				eat(entry.itemId :: string)
			end
		elseif entry.item and entry.item.type == "Crate" and entry.itemId then
			local crate = GearStats.crate(entry.item.crate)
			local season = PlateDesignConfig.crate(entry.item.crate)
			local owned = if itemsView and itemsView.plates then itemsView.plates.owned else {}
			local pieces = 0
			if gear then
				for _ in pairs(gear.pieces) do
					pieces += 1
				end
			end
			descSub.Text = "UNOPENED CRATE  ·  HELPS " .. (if crate then GearStats.liftsText(crate.slot) else "")
			descBody.Text = string.format("Open it to see what you get: any rarity from Common to Legendary. Your gear: %d / %d.",
				pieces, GearStatsConfig.MaxPieces)
			if season then
				-- (the real chances now, before it is opened)
				local have = 0
				for _, entry in ipairs(season.designs) do
					have += if owned[entry.id] then 1 else 0
				end
				descSub.Text = "UNOPENED CRATE  ·  GEAR, PLATES AND BARS"
				descBody.Text = string.format("Gear, Common to Legendary. %s of the time: a MYTHIC, Christmas only. You have %d of %d. Your gear: %d / %d.",
					PlateDesignConfig.percent(PlateDesignConfig.ownOdds(season)), have, #season.designs, pieces, GearStatsConfig.MaxPieces)
				secondary.Visible = true
				secondary.Text = "WHAT'S INSIDE"
				secondaryAction = function()
					CrateInside.show(season, owned)
				end
			end
			primary.Visible = true
			primary.Text, primary.BackgroundColor3 = "OPEN", Color3.fromRGB(120, 230, 90)
			primaryAction = function()
				openCrate(entry.itemId :: string)
			end
		elseif entry.item then
			local item = entry.item
			descSub.Text = string.format("%d WON", item.qty or 1)
			descBody.Text = (if item.type == "Trophy" then "Won on the podium at a Regional, State or National meet."
				else "Won on a Local meet podium.") .. " HOLD it and everyone nearby sees how many you've won."
		end
	end

	-- (the UI overhaul, user 2026-11-29: the Ken clip's tabs) white bars with black words; the picked one turns yellow,
	-- slides out a little with a slash mark, and its word flips in
	local paintedCategory: string? = nil
	local function paintCategories()
		for index, name in ipairs(CATEGORIES) do
			local button = categoryButtons[name]
			local on = name == category
			button.BackgroundColor3 = if on then C.yellow else C.white
			button.TextColor3 = C.ink
			UIMotion.tween(button, 0.18, { Position = UDim2.fromOffset(if on then 22 else 16, 40 + (index - 1) * 50) })
			local slash = button:FindFirstChild("Picked")
			if slash and slash:IsA("GuiObject") then
				slash.Visible = on
			end
			if on and paintedCategory ~= name then
				UIMotion.decode(button, name, 0.25)
			end
		end
		paintedCategory = category
		local clothes = clothesView
		gearToggle.Text = if clothes and clothes.gearOn then "GEAR: ON" else "GEAR: OFF"
		gearToggle.BackgroundColor3 = if clothes and clothes.gearOn then C.yellow else C.navyDeep
		gearToggle.TextColor3 = if clothes and clothes.gearOn then C.ink else C.white
	end

	local function drawSlots()
		local gear = gearView
		for _, slot in ipairs(WornGearConfig.Slots) do
			local box = slotBoxes[slot.id]
			for _, child in ipairs(box:GetChildren()) do
				if child:IsA("ViewportFrame") then
					child:Destroy()
				end
			end
			local edge = box:FindFirstChildOfClass("UIStroke")
			local pieceId = gear and gear.wearingPieces[slot.id]
			local piece = gear and pieceId and gear.pieces[pieceId]
			local shopId = gear and gear.wearing[slot.id]
			local look = if piece then ShopConfig.find(piece.look) elseif shopId then ShopConfig.find(shopId) else nil
			if look then
				GearPreview.build(box, look, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6))
			end
			local rarity = piece and GearStats.rarity(piece.rarity)
			if edge then
				local mythic = piece and PlateDesignConfig.sectionOfGear(piece.look)
				edge.Color = if mythic then mythic.colour elseif rarity then rarity.colour else C.white
				edge.Transparency = if look then 0 else 0.5
				edge.Thickness = if slotFilter == slot.id then 3 else 1.5
			end
		end
	end

	-- A phone shrinks the menu to under half size, and the colour dots came out 11 pixels wide, too small for a thumb
	-- (Studio 2026-12-23): there the colours are wide chips in two rows, and the pieces' buttons are taller.
	local thumb = UIStyle.isTouchOnly()
	local ROW_H, ITEM_W, PIECE_H = if thumb then 172 else 112, if thumb then 186 else 150, if thumb then 40 else 30
	local ACROSS = math.ceil(#ClothesConfig.Colours / 2)
	local CHIP = (PANEL_WIDTH - GRID_X - 20 - 24) / ACROSS
	local function colourPlace(index: number): (UDim2, UDim2)
		if thumb then
			return UDim2.fromOffset((index - 1) % ACROSS * CHIP + 2, 78 + (index - 1) // ACROSS * 46), UDim2.fromOffset(CHIP - 8, 38)
		end
		return UDim2.fromOffset((index - 1) * 38 + 2, 72), UDim2.fromOffset(30, 30)
	end

	local function drawClothes()
		for _, child in ipairs(clothesList:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local current = clothesView
		if current == nil then
			return
		end
		local owned: { [string]: boolean } = {}
		for _, id in ipairs(current.owned) do
			owned[id] = true
		end
		local y = 0
		for _, kind in ipairs(ClothesConfig.Kinds) do
			local choice = current.outfit[kind]
			local row = make("Frame", { Name = "Row_" .. kind, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, y),
				Size = UDim2.new(1, -12, 0, ROW_H), Parent = clothesList })
			local rowHead = UIStyle.sectionHead(row, "Head", ClothesConfig.KindLabels[kind], UDim2.fromOffset(0, 2), 230, nil, "bar")
			if thumb then
				rowHead.Size = UDim2.fromOffset(230, 26)
				rowHead.TextScaled = false
				rowHead.TextSize = UIPhone.TEXT
			end
			local x = 0
			for _, item in ipairs(ClothesConfig.itemsOf(kind)) do
				if owned[item.id] then
					local on = choice ~= nil and choice.item == item.id
					local button = make("TextButton", { Name = "Item_" .. item.id, Position = UDim2.fromOffset(x, 32), Size = UDim2.fromOffset(ITEM_W, PIECE_H),
						BackgroundColor3 = if on then C.yellow else C.navyDeep, BorderSizePixel = 0, FontFace = UIStyle.heading(),
						TextSize = if thumb then UIPhone.TEXT else SIZES.small, TextColor3 = if on then C.ink else C.white, Text = item.label, Parent = row })
					button.Activated:Connect(function()
						task.spawn(askClothes, clothesRemotes.set, kind, item.id, if choice then choice.colour else "Black")
					end)
					x += ITEM_W + 8
				end
			end
			for index, colour in ipairs(ClothesConfig.Colours) do
				local at, size = colourPlace(index)
				local swatch = make("TextButton", { Name = "Colour_" .. colour.id, Text = "", AutoButtonColor = true, BorderSizePixel = 0,
					BackgroundColor3 = colour.colour, Position = at, Size = size, Parent = row })
				UIFancy.corner(swatch, if thumb then UDim.new(0, 10) else UDim.new(1, 0))
				local picked = choice ~= nil and choice.colour == colour.id
				UIStyle.stroke(swatch, if picked then C.yellow else C.white, if picked then 3 else 1, if picked then 0 else 0.6)
				swatch.Activated:Connect(function()
					task.spawn(askClothes, clothesRemotes.set, kind, if choice then choice.item else ClothesConfig.Default[kind].item, colour.id)
				end)
			end
			y += ROW_H
		end
		clothesList.CanvasSize = UDim2.fromOffset(0, y)
	end

	local function drawGrid()
		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local shown = 0
		for order, entry in ipairs(entries()) do
			local fits = (category == "ALL" or entry.category == category) and (slotFilter == nil or entry.slot == slotFilter)
			if fits then
				shown += 1
				local selected = entry.key == selectedKey
				local tile = make("TextButton", { Name = entry.key, Text = "", AutoButtonColor = true, BackgroundColor3 = C.navy,
					BorderSizePixel = 0, LayoutOrder = order, Parent = grid })
				UIFancy.corner(tile, UDim.new(0, 8))
				tile:SetAttribute("Category", entry.category) -- (UI/Tutorial points at the free crate and meet meals)
				tile:SetAttribute("Food", entry.item and entry.item.food)
				UIStyle.stroke(tile, entry.colour, if selected then 4 else 2, 0)
				make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.navy, C.navyDeep), Parent = tile })
				local art = make("Frame", { Name = "Art", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4),
					Size = UDim2.new(1, -8, 0, TILE_H - 10 - NAME_H), Parent = tile })
				previewFor(art, entry)
				local name = UIStyle.text(tile, "Name", UDim2.new(0, 4, 1, -4 - NAME_H), UDim2.new(1, -8, 0, NAME_H), SIZES.small, entry.colour, UIStyle.heading())
				name.Text = entry.name
				name.TextScaled = true
				if PHONE then
					name.TextWrapped = true
					make("UITextSizeConstraint", { MaxTextSize = UIPhone.TEXT, Parent = name })
				end
				name.TextXAlignment = Enum.TextXAlignment.Center
				if entry.qty > 1 then
					local qty = UIStyle.text(tile, "Qty", UDim2.new(1, -66, 0, 2), UDim2.fromOffset(62, if PHONE then 26 else 20), if PHONE then UIPhone.TEXT else SIZES.small, C.white, UIStyle.heading())
					qty.Text = "x" .. entry.qty
					qty.TextXAlignment = Enum.TextXAlignment.Right
				end
				local gear = gearView
				local worn = gear ~= nil and ((entry.pieceId ~= nil and entry.slot ~= nil and gear.wearingPieces[entry.slot :: string] == entry.pieceId)
					or (entry.shop ~= nil and entry.slot ~= nil and gear.wearing[entry.slot :: string] == entry.shop.id
						and gear.wearingPieces[entry.slot :: string] == nil))
				local onBar = entry.plates ~= nil and onTheBar(entry.plates)
				if worn or onBar then
					local badge = UIStyle.text(tile, "Worn", UDim2.fromOffset(6, 2), UDim2.new(1, -10, 0, if PHONE then 26 else 20), if PHONE then UIPhone.TEXT else SIZES.small, C.yellow, UIStyle.heading())
					badge.Text = if onBar then "ON YOUR BAR" else "WORN"
				end
				tile.Activated:Connect(function()
					selectedKey = entry.key
					refreshAll()
					-- (a controller: on to what can be done with it, OPEN or WEAR, whose button is far from the tile)
					if Gamepad.active() and primary.Visible then
						GuiService.SelectedObject = primary
					end
				end)
			end
		end
		grid:SetAttribute("Page", if slotFilter then slotFilter else category) -- (the tutorial's arrow looks: on another page than ALL its thing may be hidden)
		gridHead.Text = (if slotFilter then category .. " · " .. slotFilter else category) .. string.format("  (%d)", shown)
		noneLabel.Visible = shown == 0
		if shown == 0 then
			noneLabel.Text = if category == "FOOD" then "No food yet. Cook some at W Chews, then ask the chef for it."
				elseif category == "BOOSTS" then "No experiments yet. The rare strongman sells them on the beach, when he shows up."
				elseif category == "TROPHIES" then "No medals or trophies yet. Finish top 3 at a meet."
				elseif category == "GEAR" then "No gear yet. Open a crate at the Shop."
				elseif category == "SKINS" then "No plates or bars yet. The battle pass has them."
				else "Nothing here yet. Gear from crates, food from W Chews and your medals all land here."
		end
	end

	local shownCategory: string? = nil
	local function popTiles()
		local tiles = {}
		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiButton") then
				table.insert(tiles, child)
			end
		end
		table.sort(tiles, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		UIMotion.stagger(tiles, 0.025, 0.5)
	end
	refreshAll = function()
		paintCategories()
		local clothes = category == "CLOTHES"
		local changed = shownCategory ~= nil and shownCategory ~= category
		shownCategory = category
		if changed then
			UIMotion.wipe(if clothes then clothesList else grid)
			task.defer(popTiles)
		end
		noneLabel.Visible = false
		grid.Visible, gridHead.Visible = not clothes, not clothes
		clothesList.Visible = clothes
		equip.Visible, desc.Visible = not clothes, not clothes
		if clothes then
			drawClothes()
			return
		end
		drawGrid()
		drawSlots()
		showDescription(find(selectedKey))
	end
	popOnOpen = popTiles
	InventoryMenu._refreshAll = function()
		refreshAll()
	end

	-- (dark words on the dark "WORN" button couldn't be read, Studio 2026-12-27)
	local function primaryWords()
		primary.TextColor3 = if primary.BackgroundColor3 == C.empty then C.white else C.ink
	end
	primary:GetPropertyChangedSignal("BackgroundColor3"):Connect(primaryWords)
	primaryWords()

	for name, button in pairs(categoryButtons) do
		button.Activated:Connect(function()
			category, slotFilter = name, nil
			refreshAll()
		end)
	end
	gearToggle.Activated:Connect(function()
		task.spawn(askClothes, clothesRemotes.gear, not (clothesView and clothesView.gearOn))
	end)

	replayButton.Activated:Connect(function()
		local piece = replayPiece
		if piece and not asking and not CrateOpening.isBusy() then
			holder.Visible = false
			CrateOpening.replay(piece)
		end
	end)

	-- (connected down here, not next to the button: it calls `say`, which is defined after the button is made)
	holdButton.Activated:Connect(function()
		local key = holdKey
		if key == nil or asking then
			return
		end
		asking = true
		local ok, holding, message = pcall(function()
			return itemRemotes.hold:InvokeServer(key)
		end)
		asking = false
		if ok then
			say(if typeof(message) == "string" then message else "", holding == true)
			if holding == true then
				holder.Visible = false -- close the screen so the lifter sees what they hold
			end
		end
	end)

	player:GetAttributeChangedSignal("HeldItem"):Connect(function()
		if holder.Visible then
			refreshAll()
		end
	end)
	-- On their turn at a meet nothing is held (the server also puts it away during any lift).
	task.spawn(function()
		while true do
			task.wait(0.5)
			local heldKey = player:GetAttribute("HeldItem")
			if MenuKeys.isOnTurn() and typeof(heldKey) == "string" and heldKey ~= "" then
				pcall(function()
					return itemRemotes.hold:InvokeServer(false)
				end)
			end
		end
	end)

	itemRemotes.changed.OnClientEvent:Connect(function(view: any)
		if typeof(view) == "table" then
			itemsView = view
			if holder.Visible then
				-- (a reward can bring a gear look as well, the TTT singlet from Daily Rewards 2026-12-20: re-read the gear
				--  too, so an open Inventory shows it without closing)
				task.spawn(function()
					local ok, newGear = pcall(function()
						return gearRemotes.get:InvokeServer()
					end)
					if ok and newGear then
						gearView = newGear
					end
					if holder.Visible then
						refreshAll()
					end
				end)
			end
		end
	end)

	local function open()
		holder.Visible = true
		say("Loading...")
		local okGear, newGear = pcall(function()
			return gearRemotes.get:InvokeServer()
		end)
		local okClothes, newClothes = pcall(function()
			return clothesRemotes.get:InvokeServer()
		end)
		local okItems, newItems = pcall(function()
			return itemRemotes.get:InvokeServer()
		end)
		if okGear and newGear then
			gearView = newGear
		end
		if okClothes and newClothes then
			clothesView = newClothes
		end
		if okItems and newItems then
			itemsView = newItems
		end
		say(if okGear then "" else "Your gear didn't load. Close and try again.", if okGear then nil else false)
		refreshAll()
	end
	local function toggle()
		if holder.Visible then
			holder.Visible = false
		else
			task.spawn(open)
		end
	end
	InventoryMenu._openOn = function(name: string)
		category, slotFilter = name, nil
		if not holder.Visible then
			task.spawn(open)
		end
	end
	tab.Activated:Connect(toggle)
	HudBar.add(tab, { id = "Inventory", label = "INVENTORY", key = WornGearConfig.OpenKey, order = 3,
		accent = Color3.fromRGB(255, 150, 40), onPress = toggle, isOpen = function()
			return holder.Visible
		end })
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if MenuKeys.allowed(gameProcessed) and input.KeyCode == WornGearConfig.OpenKey then
			toggle()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

-- (set by start: redraws everything; the equipment slots call it)
InventoryMenu._refreshAll = function() end

return InventoryMenu
