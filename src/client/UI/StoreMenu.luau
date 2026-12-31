--!strict
--[[
	StoreMenu
	Client / UI

	THE STORE (user 2026-12-28: "i want to add a store button"): everything sold for Robux on one screen, with its own gold
	button on the LEFT, under INVITE, and the K key (user 2026-12-29: "put the store on the left side of the screen this is paid
	stuff so dont use the same icon": it had the coin SHOP's bag, on the bottom bar). The button carries the Robux sign. On top the character packs with their own icon (2026-12-29); under them the battle pass's
	PREMIUM and PREMIUM PLUS and the other game passes. A tile shows its price, or OWNED; pressing one opens its card
	(StoreOffer; premium's own PremiumOffer). It never opens by itself.

	The same two rows on PC and phone; a phone's panel is wider and its words bigger (UIPhone).
	Display only: the server says what this player owns (StoreRemotes), Roblox what it costs. TITAN FUEL is not here: it is only
	in the strongman's bag.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local PremiumOffer = require(script.Parent:WaitForChild("PremiumOffer"))
local BattlePassMenu = require(script.Parent:WaitForChild("BattlePassMenu"))
local StoreOffer = require(script.Parent:WaitForChild("StoreOffer"))
local make, words = UIFancy.make, UIFancy.words
local C = UIStyle.Colours

local StoreMenu = {}

local OPEN_KEY = Enum.KeyCode.K
local PHONE = UIStyle.isTouchOnly()
local SMALL = if PHONE then 26 else 19 -- the tiles' small words
local NAME = if PHONE then 32 else 26
local PILL = if PHONE then 48 else 40
-- (the line over everything, user 2026-12-30: "add a disclamer at the top saying ALL DLC'S CAN BE UNLOCKED FOR FREE THROUGH RUSS
-- SWOLE": his spins win each character's three moves, and their quests give the gear; 2026-12-31: "put the disclaimer on top the shop
-- thing": over the whole shop, above its awning)
local FREE_LINE = "ALL DLC'S CAN BE UNLOCKED FOR FREE THROUGH RUSS SWOLE"
local LINE_H = if PHONE then 54 else 42
local LINE_UP = LINE_H + 104 -- its top over the panel's: clear of the awning and the STORE letters
local MARGIN, GAP = 20, 14
local TOP = 24
local SIZE = (if PHONE then UIPhone.PANEL else Vector2.new(1240, 710)) - Vector2.new(0, LINE_H + 10)
local ACCENT = Color3.fromRGB(70, 214, 96)
local GOLD_TOP, GOLD_BOTTOM = Color3.fromRGB(255, 214, 74), Color3.fromRGB(222, 134, 14) -- the button's
local INK = Color3.fromRGB(24, 20, 12)
local BODY = Color3.fromRGB(18, 20, 30)
local WHITE = Color3.fromRGB(250, 250, 250)
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local GREY, GREY_DEEP = Color3.fromRGB(96, 100, 118), Color3.fromRGB(62, 66, 82)

-- The battle pass's two, drawn like the rest.
local ICON = 1024 -- a character icon's size in pixels (art/ui/store/passes)
local CHIN = 0.63 -- how far down in it the faces end

type Tile = { key: string, name: string, short: string, picture: string, colour: Color3, deep: Color3, item: StoreConfig.Item? }
local PREMIUM: { Tile } = {
	{ key = "Premium", name = "PREMIUM PASS", short = "Every premium reward, and a gold name", picture = BattlePassConfig.Icons.PremiumBadge,
		colour = Color3.fromRGB(204, 142, 18), deep = Color3.fromRGB(110, 70, 8) },
	{ key = "PremiumPlus", name = "PREMIUM PLUS", short = string.format("Premium, %d levels, %d crates, rainbow name", BattlePassConfig.Products.PremiumPlus.levels, BattlePassConfig.Products.PremiumPlus.crates),
		picture = BattlePassConfig.Icons.PremiumPlusBadge, colour = Color3.fromRGB(196, 36, 44), deep = Color3.fromRGB(90, 10, 16) },
}

local started = false

function StoreMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "Store"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	UIStyle.fitToScreen(gui)

	-- THE BUTTON: the last of the left column (REWARDS, QUESTS, INVITE), the same size and make, in gold, with the Robux sign.
	local tab = make("TextButton", { Name = "Tab", Position = UDim2.fromOffset(12, 276), Size = UDim2.fromOffset(150, 52),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = gui })
	local face = make("Frame", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = tab })
	UIFancy.corner(face, UDim.new(0, 12))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(GOLD_TOP, GOLD_BOTTOM), Parent = face })
	UIFancy.outline(face, 3)
	local faceScale = make("UIScale", { Parent = face })
	local disc = make("Frame", { Name = "Disc", Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = INK,
		BorderSizePixel = 0, Parent = face })
	UIFancy.corner(disc, UDim.new(0.5, 0))
	make("TextLabel", { Name = "Robux", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.font(Enum.FontWeight.Heavy, false),
		Text = utf8.char(0xE002), TextColor3 = Color3.fromRGB(255, 226, 92), TextSize = 36, Parent = disc })
	local tabWords = UIFancy.words(face, "Words", UDim2.fromOffset(52, 0), UDim2.new(1, -56, 1, 0), 22, 2.5)
	tabWords.Text = "STORE"
	if not PHONE then
		local badge = make("Frame", { Name = "Key", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 22),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3, Parent = face })
		UIFancy.corner(badge, UDim.new(0, 6))
		UIFancy.outline(badge, 2)
		make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UIStyle.heading(),
			Text = OPEN_KEY.Name, TextColor3 = INK, TextSize = 15, ZIndex = 4, Parent = badge })
		Gamepad.follow(function(active)
			badge.Visible = not active
		end)
	end
	local function swell(size: number)
		TweenService:Create(faceScale, TweenInfo.new(0.12), { Scale = size }):Play()
	end
	tab.MouseEnter:Connect(function()
		swell(1.05)
	end)
	tab.MouseLeave:Connect(function()
		swell(1)
	end)

	local holder, body = UIStyle.panel(gui, "Panel", UDim2.new(0.5, 0, 0.5, (LINE_H + 10) // 2), UDim2.fromOffset(SIZE.X, SIZE.Y))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "STORE", UDim2.fromOffset(-18, -30), UDim2.fromOffset(220, 52), nil, "star")
	local status = UIStyle.text(body, "Status", UDim2.new(0, MARGIN + 4, 1, -40), UDim2.new(1, -230, 0, 32), if PHONE then UIPhone.TEXT else 18, C.muted)
	status.TextYAlignment = Enum.TextYAlignment.Center
	local PLAIN = "Pictures show what you get. Prices are in Robux."
	status.Text = PLAIN

	local band = make("Frame", { Name = "FreeLine", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -LINE_UP),
		Size = UDim2.new(1, -2 * MARGIN, 0, LINE_H), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = holder })
	UIFancy.corner(band, UDim.new(0, 12))
	UIFancy.outline(band, 2.5)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(GREEN, GREEN_DEEP), Parent = band })
	local free = words(band, "Words", UDim2.fromOffset(16, 0), UDim2.new(1, -32, 1, 0), if PHONE then 34 else 25, 2.5, WHITE, UIStyle.heading())
	free.Text, free.TextScaled = FREE_LINE, true
	make("UITextSizeConstraint", { MaxTextSize = if PHONE then 34 else 25, Parent = free })

	local states: StoreRemotes.View = {}
	local pressables: { GuiObject } = {}
	local redraws: { () -> () } = {}
	local function stateOf(tile: Tile): string
		return if tile.item then states[tile.key] or "Checking" else BattlePassMenu.premiumState(tile.key)
	end

	local function draw(tile: Tile, x: number, y: number, wide: number, high: number, crop: boolean)
		local item = tile.item
		local button = make("TextButton", { Name = tile.key, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(wide, high), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = body })
		UIFancy.corner(button, UDim.new(0, 14))
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(tile.colour, tile.deep), Parent = button })
		make("UIStroke", { Color = tile.colour:Lerp(WHITE, 0.3), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = button })
		-- the foot: the name, one line, the price
		-- (a pack on a phone has no line: its picture needs the room)
		local lines = if not crop then 2 elseif PHONE then 0 else 1
		local foot = PILL + NAME + 28 + lines * (SMALL + 2)
		local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = tile.picture,
			ScaleType = if crop then Enum.ScaleType.Crop else Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(if crop then 0 else 8, if crop then 0 else 6), Size = UDim2.new(1, if crop then 0 else -16, 1, -foot - (if crop then 0 else 6)), Parent = button })
		if crop and high - foot < wide then
			-- a character's icon is square: show its full width, from the top edge, or on a low card (a phone's) the strip that
			-- ends under the chin, so the face always shows
			local share = (high - foot) / wide
			picture.ScaleType = Enum.ScaleType.Stretch
			picture.ImageRectOffset = Vector2.new(0, math.floor(ICON * math.max(0, CHIN - share)))
			picture.ImageRectSize = Vector2.new(ICON, math.floor(ICON * share))
		end
		UIFancy.corner(picture, UDim.new(0, 14))
		local plate = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot),
			BackgroundColor3 = BODY, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = button })
		UIFancy.corner(plate, UDim.new(0, 14))
		local name = words(plate, "Name", UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, NAME + 4), NAME, 2, WHITE, UIStyle.heading())
		name.Text, name.TextScaled = tile.name, true
		make("UITextSizeConstraint", { MaxTextSize = NAME, Parent = name })
		local short = words(plate, "Short", UDim2.fromOffset(8, NAME + 12), UDim2.new(1, -16, 0, lines * (SMALL + 2)), SMALL, 0, Color3.fromRGB(214, 218, 232))
		short.Text, short.TextScaled, short.Visible = tile.short, true, lines > 0
		make("UITextSizeConstraint", { MaxTextSize = SMALL, Parent = short })
		local pill = make("Frame", { Name = "Price", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -24, 0, PILL),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = plate })
		UIFancy.corner(pill, UDim.new(0, 10))
		local fill = make("UIGradient", { Rotation = 90, Color = ColorSequence.new(GREY, GREY_DEEP), Parent = pill })
		local price = words(pill, "Text", UDim2.fromOffset(6, 3), UDim2.new(1, -12, 1, -6), PILL - 12, 2.5, WHITE)
		price.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = PILL - 14, Parent = price })
		local function redraw()
			local state = stateOf(tile)
			button.Visible = state ~= "NotHere"
			fill.Color = if state == "Open" then ColorSequence.new(GREEN, GREEN_DEEP) else ColorSequence.new(GREY, GREY_DEEP)
			if state == "Open" then
				price.Text = "..."
				local function found(text: string?)
					if stateOf(tile) == "Open" then
						price.Text = text or "..."
					end
				end
				if item then
					StoreOffer.price(item, found)
				else
					PremiumOffer.price(tile.key, found)
				end
			else
				price.Text = StoreOffer.States[state] or (if state == "TooHigh" then "LEVEL 50 OR LESS" elseif state == "Over" then "SEASON OVER" else "...")
			end
		end
		table.insert(redraws, redraw)
		table.insert(pressables, button)
		button.Activated:Connect(function()
			local state = stateOf(tile)
			if item then
				StoreOffer.open(item, state)
			elseif state == "Open" then
				BattlePassMenu.openOffer(tile.key)
			else
				status.TextColor3 = C.yellow
				status.Text = if state == "Owned" then "You have premium this season. See it on the PASS."
					elseif state == "TooHigh" then "PREMIUM PLUS is only for the first half of the pass."
					elseif state == "Over" then "This season is over." else "One moment, then try again."
			end
		end)
	end

	local packs, rest = {} :: { Tile }, table.clone(PREMIUM)
	for _, item in ipairs(StoreConfig.Items) do
		if item.where == "Store" then
			table.insert(if item.person then packs else rest, { key = item.key, name = item.name, short = item.short, picture = item.picture,
				colour = item.colour, deep = item.deep, item = item } :: Tile)
		end
	end
	local room = SIZE.Y - TOP - 46 - GAP
	local upper = math.floor(room * (if PHONE then 0.5 else 0.52))
	for index, tile in ipairs(packs) do
		local wide = (SIZE.X - 2 * MARGIN - (#packs - 1) * GAP) // #packs
		draw(tile, MARGIN + (index - 1) * (wide + GAP), TOP, wide, upper, true)
	end
	for index, tile in ipairs(rest) do
		local wide = (SIZE.X - 2 * MARGIN - (#rest - 1) * GAP) // #rest
		draw(tile, MARGIN + (index - 1) * (wide + GAP), TOP + upper + GAP, wide, room - upper, false)
	end

	local function redrawAll()
		for _, redraw in ipairs(redraws) do
			redraw()
		end
	end
	BattlePassMenu.onView = redrawAll
	-- While premium's answer isn't there the screen keeps asking, so nobody who wants to buy looks at "..." for long.
	local askingPass = false
	local function askPass()
		if askingPass then
			return
		end
		askingPass = true
		while holder.Visible and BattlePassMenu.premiumState("Premium") == "Checking" do
			BattlePassMenu.refresh()
			task.wait(2)
		end
		askingPass = false
	end
	local remotes: StoreRemotes.RemoteSet? = nil
	local function ask()
		local set = remotes
		if set == nil then
			return
		end
		local ok, view = pcall(function()
			return set.get:InvokeServer()
		end)
		if ok and typeof(view) == "table" then
			states = view
			redrawAll()
		end
	end

	local function shut()
		holder.Visible = false
		StoreOffer.close()
		PremiumOffer.close()
	end
	holder:GetPropertyChangedSignal("Visible"):Connect(function()
		PromptController.hide("Store", holder.Visible)
	end)
	if PHONE then
		UIPhone.sides(gui, holder)
	end
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), shut)
	UIScreen.adopt(gui, holder, { title = "STORE", accent = ACCENT, personality = "store", button = "Store",
		inPanel = true, picture = false, onOpen = function()
			UIMotion.stagger(pressables, 0.035, 0.7)
		end })
	MenuKeys.onCloseMenus(shut)

	local function toggle()
		if holder.Visible then
			shut()
			return
		end
		status.Text, status.TextColor3 = PLAIN, C.muted
		redrawAll()
		holder.Visible = true
		task.spawn(ask)
		task.spawn(askPass)
	end
	tab.Activated:Connect(toggle)
	HudBar.own("Store", tab)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if input.KeyCode == OPEN_KEY and MenuKeys.allowed(gameProcessed) then
			toggle()
		end
	end)
	-- (not in a meet's venue, like the PASS)
	local function placeTab()
		local inVenue = player:GetAttribute(LocalMeetConfig.VenueAttribute) == true or player:GetAttribute(NationalsConfig.InHallAttribute) == true
		tab:SetAttribute("Away", inVenue) -- (a phone's menus put the button back when they shut: not here, UIPhone)
		tab.Visible = not inVenue
		if inVenue then
			shut()
		end
	end
	player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(placeTab)
	player:GetAttributeChangedSignal(NationalsConfig.InHallAttribute):Connect(placeTab)
	placeTab()
	gui.Parent = player:WaitForChild("PlayerGui")

	local set = StoreRemotes.waitForClient(ReplicatedStorage)
	remotes = set
	set.changed.OnClientEvent:Connect(function(view: any, bought: any)
		if typeof(view) == "table" then
			states = view
			redrawAll()
		end
		if typeof(bought) == "string" then
			StoreOffer.bought(bought)
		end
	end)
	while next(states) == nil do
		ask()
		task.wait(3)
	end
end

return StoreMenu
