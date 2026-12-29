--!strict
--[[
	StoreMenu
	Client / UI

	THE STORE (user 2026-12-28: "i want to add a store button"): everything sold for Robux on one screen, with its own button on
	the bottom bar and the K key. On top the character packs with their celebration's picture; under them the battle pass's
	PREMIUM and PREMIUM PLUS and the other game passes. A tile shows its price, or OWNED; pressing one opens its card
	(StoreOffer; premium's own PremiumOffer). It never opens by itself.

	The same two rows on PC and phone; a phone's panel is wider and its words bigger (UIPhone).
	Display only: the server says what this player owns (StoreRemotes), Roblox what it costs. TITAN FUEL is not here: it is only
	in the strongman's bag.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local SIZE = if PHONE then UIPhone.PANEL else Vector2.new(1240, 660)
local SMALL = if PHONE then 26 else 19 -- the tiles' small words
local NAME = if PHONE then 32 else 26
local PILL = if PHONE then 48 else 40
local MARGIN, GAP, TOP = 20, 14, 24
local ACCENT = Color3.fromRGB(70, 214, 96)
local BODY = Color3.fromRGB(18, 20, 30)
local WHITE = Color3.fromRGB(250, 250, 250)
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local GREY, GREY_DEEP = Color3.fromRGB(96, 100, 118), Color3.fromRGB(62, 66, 82)

-- The battle pass's two, drawn like the rest.
type Tile = { key: string, name: string, short: string, picture: string, colour: Color3, deep: Color3, item: StoreConfig.Item? }
local PREMIUM: { Tile } = {
	{ key = "Premium", name = "PREMIUM PASS", short = "Every premium reward this season", picture = BattlePassConfig.Icons.PremiumBadge,
		colour = Color3.fromRGB(204, 142, 18), deep = Color3.fromRGB(110, 70, 8) },
	{ key = "PremiumPlus", name = "PREMIUM PLUS", short = string.format("Premium, %d levels, %d golden crates", BattlePassConfig.Products.PremiumPlus.levels, BattlePassConfig.Products.PremiumPlus.crates),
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
	gui.DisplayOrder = 5
	UIStyle.fitToScreen(gui)
	-- (the button the bottom bar takes over)
	local tab = make("TextButton", { Name = "Tab", Text = "", Visible = true, Size = UDim2.fromOffset(150, 44), Parent = gui })

	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(SIZE.X, SIZE.Y))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "STORE", UDim2.fromOffset(-18, -30), UDim2.fromOffset(220, 52), nil, "star")
	local status = UIStyle.text(body, "Status", UDim2.new(0, MARGIN + 4, 1, -40), UDim2.new(1, -230, 0, 32), if PHONE then UIPhone.TEXT else 18, C.muted)
	status.TextYAlignment = Enum.TextYAlignment.Center
	local PLAIN = "Pictures show what you get. Prices are in Robux."
	status.Text = PLAIN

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
	UIScreen.adopt(gui, holder, { title = "STORE", accent = ACCENT, icon = HudBar.icon("Store"), personality = "store", button = "Store",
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
	end
	tab.Activated:Connect(toggle)
	HudBar.add(tab, { id = "Store", label = "STORE", key = OPEN_KEY, order = 8, accent = ACCENT, onPress = toggle, isOpen = function()
		return holder.Visible
	end })
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if input.KeyCode == OPEN_KEY and MenuKeys.allowed(gameProcessed) then
			toggle()
		end
	end)
	-- (not in a meet's venue, like the PASS)
	local function placeTab()
		local inVenue = player:GetAttribute(LocalMeetConfig.VenueAttribute) == true or player:GetAttribute(NationalsConfig.InHallAttribute) == true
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
