--!strict
--[[
	DuffelShop
	Client / UI

	The rare strongman's shop: a look inside his big gym duffel bag (GAME_DESIGN §45; the user's reference picture:
	a full-screen black duffel seen from above, unzipped, with item cards inside). The bag itself is a Blender render
	(RareStrongmanConfig.BagImage once uploaded; until then a dark quilted panel with a zip edge drawn here). On it,
	from the UI kit (UIFancy: glossy buttons, outlined words, glows):

		the bag's patch (title)  "THE STRONGMAN'S BAG", his name, BOOSTERS LEFT and LEAVES IN, your coins
		three cards              SMALL / BIG / HUGE booster: the tub picture, +15/+30/+50% EVERY STAT GAIN, a row of
		                         lengths (10 / 20 / 30 / 60 MIN, longer costs more), how many (- / +, bulk buying up to
		                         the stock), the price for all of them, and BUY
		a line                   what just happened ("3 in your inventory", "Not enough coins")
		CLOSE
		TITAN FUEL               a golden tile under the coins (StoreConfig, user 2026-12-28: "only accessable when you talk to
		                         the strongman"): +50% to all stat gains for good, for Robux; it opens its own card (StoreOffer)

	Display only: the server checks he is here, that you stand by him, the stock, every price and your coins
	(RareStrongman.luau); this screen only asks.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RareStrongmanConfig = require(Shared:WaitForChild("Config"):WaitForChild("RareStrongmanConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local StoreConfig = require(Shared:WaitForChild("Config"):WaitForChild("StoreConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))
local RareStrongmanRemotes = require(Shared:WaitForChild("World"):WaitForChild("RareStrongmanRemotes"))

local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local StoreOffer = require(script.Parent:WaitForChild("StoreOffer"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))

local DuffelShop = {}

local make = UIFancy.make
local BLACK = Color3.fromRGB(18, 18, 22)
local LINING = Color3.fromRGB(38, 38, 44)
local RED = Color3.fromRGB(214, 40, 48)
local GREEN = Color3.fromRGB(110, 225, 90)
local YELLOW = Color3.fromRGB(250, 206, 36)
local GREY = Color3.fromRGB(150, 156, 172)

local remotes: RareStrongmanRemotes.RemoteSet? = nil
local gui: ScreenGui? = nil
local view: RareStrongmanRemotes.BagView? = nil
local busy = false
local sounds: { [string]: Sound } = {}
local refreshers: { () -> () } = {}
local stockText: TextLabel
local leavesText: TextLabel
local coinsText: TextLabel
local messageText: TextLabel

type Pick = { minutes: number, qty: number }
local picks: { [string]: Pick } = {}

-- TITAN FUEL's tile: its state for this player (StoreRemotes.View), asked for each time the bag opens.
local titanState = "Checking"
local drawTitan: () -> () = function() end
local function takeStore(states: any)
	if typeof(states) == "table" and typeof(states.TitanFuel) == "string" then
		titanState = states.TitanFuel
		drawTitan()
	end
end

local function play(name: string)
	local sound = sounds[name]
	if sound then
		sound:Play()
	end
end

local function say(text: string, good: boolean?)
	messageText.Text = text
	messageText.TextColor3 = if good == false then Color3.fromRGB(255, 110, 110) elseif good then GREEN else Color3.new(1, 1, 1)
end

local function priceOf(id: string, minutes: number): number
	local v = view
	if v then
		for _, b in ipairs(v.boosters) do
			if b.id == id then
				return b.prices[tostring(minutes)] or 0
			end
		end
	end
	return RareStrongmanConfig.price(id, minutes) or 0
end

local function coinText(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function refreshAll()
	for _, refresh in ipairs(refreshers) do
		refresh()
	end
	local v = view
	if v then
		stockText.Text = string.format("FLASKS LEFT: %d", v.stock)
		coinsText.Text = coinText(v.coins)
	end
end

local function close()
	local screen = gui
	if screen == nil or not screen.Enabled then
		return
	end
	screen.Enabled = false
	StoreOffer.close()
	MenuKeys.setTalking(false)
	PromptController.hide("DuffelShop", false)
end

local function buy(id: string)
	local set = remotes
	local pick = picks[id]
	if set == nil or pick == nil or busy then
		return
	end
	busy = true
	say("...")
	local ok, done, message, newView = pcall(function()
		return set.buy:InvokeServer(id, pick.minutes, pick.qty)
	end)
	busy = false
	if not ok then
		say("That didn't go through. Try again.", false)
		return
	end
	if typeof(newView) == "table" then
		view = newView
	end
	if done then
		play("Buy")
		pick.qty = 1
	end
	say(if typeof(message) == "string" then message else "", done == true)
	refreshAll()
end

-- One booster's card.
local function card(parent: Instance, index: number, spec: RareStrongmanConfig.Booster)
	picks[spec.id] = { minutes = RareStrongmanConfig.Durations[1], qty = 1 }
	local frame = make("Frame", {
		Name = spec.id, Position = UDim2.new((index - 1) / 3, 8, 0, 0), Size = UDim2.new(1 / 3, -16, 1, 0),
		BackgroundColor3 = BLACK, BackgroundTransparency = 0.05, Parent = parent,
	})
	UIFancy.corner(frame, UDim.new(0, 16))
	UIFancy.outline(frame, 3, spec.colour)
	UIFancy.glow(frame, spec.colour, 22, 0.65)
	-- stitching along the inside, like the bag
	local stitch = make("Frame", {
		Name = "Stitch", BackgroundTransparency = 1, Position = UDim2.fromOffset(7, 7), Size = UDim2.new(1, -14, 1, -14),
		Parent = frame,
	})
	UIFancy.corner(stitch, UDim.new(0, 12))
	make("UIStroke", { Thickness = 1.5, Color = RED, Transparency = 0.35, Parent = stitch })

	local family = UIFancy.words(frame, "Family", UDim2.new(0, 0, 0, 8), UDim2.new(1, 0, 0, 16), 14, 2, GREY, UIFancy.BodyFont)
	family.Text = spec.sizeName
	local name = UIFancy.words(frame, "Name", UDim2.new(0, 0, 0, 22), UDim2.new(1, 0, 0, 26), 24, 3)
	name.Text = spec.name
	local picture = make("Frame", {
		Name = "Picture", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44), Size = UDim2.fromOffset(120, 120),
		BackgroundTransparency = 1, Parent = frame,
	})
	local halo = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.9, 0.7),
		BackgroundColor3 = spec.colour, BackgroundTransparency = 0.6, Parent = picture,
	})
	UIFancy.corner(halo, UDim.new(0.5, 0))
	if spec.icon ~= "" then
		make("ImageLabel", { BackgroundTransparency = 1, Image = spec.icon, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(1, 1),
			Parent = picture })
	else
		local big = UIFancy.words(picture, "Percent", UDim2.fromScale(0, 0.2), UDim2.fromScale(1, 0.6), 44, 4, spec.colour)
		big.Text = "+" .. spec.percent .. "%"
	end
	local gain = UIFancy.words(frame, "Gain", UDim2.new(0, 0, 0, 168), UDim2.new(1, 0, 0, 26), 22, 2, spec.colour)
	gain.Text = string.format("+%d%% STATS, RACKS AND MEETS", spec.percent)
	-- (never cut on a small screen)
	gain.TextWrapped, gain.TextScaled = false, true
	make("UITextSizeConstraint", { MaxTextSize = 22, Parent = gain })

	-- How long: a chip per length.
	local lengths = make("Frame", { Name = "Lengths", Position = UDim2.new(0, 14, 0, 202), Size = UDim2.new(1, -28, 0, 34),
		BackgroundTransparency = 1, Parent = frame })
	local chips: { [number]: TextButton } = {}
	local count = #RareStrongmanConfig.Durations
	for k, minutes in ipairs(RareStrongmanConfig.Durations) do
		local chip = make("TextButton", {
			Name = "Min" .. minutes, Position = UDim2.new((k - 1) / count, 3, 0, 0), Size = UDim2.new(1 / count, -6, 1, 0),
			BackgroundColor3 = LINING, AutoButtonColor = false, Text = minutes // 60 .. " H", FontFace = UIFancy.TitleFont,
			TextSize = 16, TextColor3 = Color3.new(1, 1, 1), Parent = lengths,
		})
		UIFancy.corner(chip, UDim.new(0, 8))
		UIFancy.outline(chip, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- (the edge, not round the letters)
		chip.Activated:Connect(function()
			picks[spec.id].minutes = minutes
			play("Tick")
			refreshAll()
		end)
		chips[minutes] = chip
	end

	-- How many.
	local row = make("Frame", { Name = "Qty", Position = UDim2.new(0, 14, 0, 246), Size = UDim2.new(1, -28, 0, 38),
		BackgroundTransparency = 1, Parent = frame })
	local minus = make("TextButton", { Name = "Minus", Size = UDim2.fromOffset(38, 38), BackgroundColor3 = LINING, Text = "-",
		FontFace = UIFancy.TitleFont, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, Parent = row })
	UIFancy.corner(minus, UDim.new(0, 10))
	UIFancy.outline(minus, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local plus = make("TextButton", { Name = "Plus", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(38, 38), BackgroundColor3 = LINING, Text = "+", FontFace = UIFancy.TitleFont, TextSize = 26,
		TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, Parent = row })
	UIFancy.corner(plus, UDim.new(0, 10))
	UIFancy.outline(plus, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local qtyText = UIFancy.words(row, "Count", UDim2.new(0, 44, 0, 0), UDim2.new(1, -88, 1, 0), 22, 2)
	minus.Activated:Connect(function()
		local p = picks[spec.id]
		p.qty = math.max(1, p.qty - 1)
		play("Tick")
		refreshAll()
	end)
	plus.Activated:Connect(function()
		local p = picks[spec.id]
		local stock = if view then view.stock else 1
		p.qty = math.min(p.qty + 1, math.max(stock, 1), RareStrongmanConfig.MaxPerPurchase)
		play("Tick")
		refreshAll()
	end)

	local button, _, label = UIFancy.button(frame, "Buy", "BUY", UDim2.new(0, 14, 1, -62), UDim2.new(1, -28, 0, 48),
		Color3.fromRGB(120, 230, 90), Color3.fromRGB(40, 150, 40), 24, function()
			buy(spec.id)
		end)

	table.insert(refreshers, function()
		local p = picks[spec.id]
		local stock = if view then view.stock else 0
		if p.qty > math.max(stock, 1) then
			p.qty = math.max(stock, 1)
		end
		for minutes, chip in pairs(chips) do
			local on = minutes == p.minutes
			chip.BackgroundColor3 = if on then YELLOW else LINING
			chip.TextColor3 = if on then UIFancy.Ink else Color3.new(1, 1, 1)
		end
		qtyText.Text = string.format("%d  ×  %s", p.qty, RareStrongmanConfig.lengthText(p.minutes))
		local total = priceOf(spec.id, p.minutes) * p.qty
		label.Text = if stock < 1 then "SOLD OUT" else ("BUY  " .. coinText(total))
		button.Active = stock >= 1
	end)
end

local function build(): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "DuffelShop", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40,
		Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
	sounds.Tick = make("Sound", { SoundId = GearStatsConfig.Sounds.Tick, Volume = 0.35, Parent = screen })
	sounds.Buy = make("Sound", { SoundId = GearStatsConfig.Sounds.Big, Volume = 0.6, Parent = screen })
	sounds.Open = make("Sound", { SoundId = KitchenConfig.Sounds.BagThud, Volume = 0.7, Parent = screen })

	UIStyle.toTheGlass(make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35, Parent = screen }))
	-- The bag: 16:9, as big as fits.
	local bag = make("Frame", { Name = "Bag", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.94), BackgroundColor3 = BLACK, Parent = screen })
	make("UIAspectRatioConstraint", { AspectRatio = 16 / 9, Parent = bag })
	make("UISizeConstraint", { MaxSize = Vector2.new(1500, 844), Parent = bag })
	local image = (RareStrongmanConfig :: any).BagImage
	if typeof(image) == "string" and image ~= "" then
		bag.BackgroundTransparency = 1
		make("ImageLabel", { Name = "Render", BackgroundTransparency = 1, Image = image, Size = UDim2.fromScale(1, 1),
			ScaleType = Enum.ScaleType.Stretch, Parent = bag })
	else
		-- (until the Blender bag is uploaded) a dark quilted bag with a zip all round its opening
		UIFancy.corner(bag, UDim.new(0, 60))
		UIFancy.outline(bag, 4, Color3.fromRGB(8, 8, 10))
		local zip = make("Frame", { Name = "Zip", BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 26),
			Size = UDim2.new(1, -52, 1, -52), Parent = bag })
		UIFancy.corner(zip, UDim.new(0, 44))
		make("UIStroke", { Thickness = 8, Color = Color3.fromRGB(176, 180, 190), Parent = zip })
		local lining = make("Frame", { Name = "Lining", BackgroundColor3 = LINING, Position = UDim2.fromOffset(38, 38),
			Size = UDim2.new(1, -76, 1, -76), Parent = bag })
		UIFancy.corner(lining, UDim.new(0, 36))
		make("UIStroke", { Thickness = 2, Color = RED, Transparency = 0.3, Parent = lining })
	end

	-- Where everything sits, as shares of the bag. On the Blender bag: the info in its left column (the bag's own CENTRAL
	-- patch at the top stays clear), the cards in the lining's big middle, the line and CLOSE under them, all inside
	-- the zip; the mesh pocket (bottom left) stays clear. On the drawn stand-in bag: the patch at the top middle.
	local hasRender = typeof(image) == "string" and image ~= ""
	local L = if hasRender then {
		patch = { 0.098, 0.245, 0.124, 0.13 }, stock = { 0.098, 0.395, 0.124, 0.04 }, leaves = { 0.098, 0.44, 0.124, 0.035 },
		coins = { 0.098, 0.5, 0.124, 0.065 }, cards = { 0.235, 0.245, 0.66, 0.47 }, message = { 0.235, 0.735, 0.5, 0.04 },
		close = { 0.765, 0.728, 0.13, 0.055 }, titan = { 0.098, 0.58, 0.124, 0.2 },
	} else {
		patch = { 0.25, 0.07, 0.5, 0.12 }, stock = { 0.08, 0.08, 0.16, 0.05 }, leaves = { 0.08, 0.135, 0.16, 0.04 },
		coins = { 0.77, 0.08, 0.15, 0.07 }, cards = { 0.1, 0.23, 0.8, 0.6 }, message = { 0.1, 0.84, 0.8, 0.05 },
		close = { 0.42, 0.9, 0.16, 0.06 }, titan = { 0.77, 0.165, 0.15, 0.05 },
	}
	local function at(r: { number }): (UDim2, UDim2)
		return UDim2.fromScale(r[1], r[2]), UDim2.fromScale(r[3], r[4])
	end

	-- The title patch: what it is, what he sells.
	local pPos, pSize = at(L.patch)
	local patch = make("Frame", { Name = "Patch", Position = pPos, Size = pSize, BackgroundColor3 = BLACK, Parent = bag })
	UIFancy.corner(patch, UDim.new(0, 14))
	UIFancy.outline(patch, 3, RED)
	local title = UIFancy.words(patch, "Title", UDim2.fromScale(0.05, 0.06), UDim2.fromScale(0.9, 0.56), 34, 3)
	title.TextScaled = true
	title.Text = if hasRender then "THE STRONGMAN'S\nBAG" else "THE STRONGMAN'S BAG"
	local sub = UIFancy.words(patch, "Sub", UDim2.fromScale(0.05, 0.64), UDim2.fromScale(0.9, 0.28), 16, 2, GREY, UIFancy.BodyFont)
	sub.TextScaled = true
	sub.Text = "FLASKS FOR COINS"

	local sPos, sSize = at(L.stock)
	stockText = UIFancy.words(bag, "Stock", sPos, sSize, 20, 2, YELLOW)
	stockText.TextScaled = true
	stockText.TextXAlignment = Enum.TextXAlignment.Left
	local lPos, lSize = at(L.leaves)
	leavesText = UIFancy.words(bag, "Leaves", lPos, lSize, 16, 2, GREY, UIFancy.BodyFont)
	leavesText.TextScaled = true
	leavesText.TextXAlignment = Enum.TextXAlignment.Left
	local cPos, cSize = at(L.coins)
	local coinPill = make("Frame", { Name = "Coins", Position = cPos, Size = cSize, BackgroundColor3 = BLACK, Parent = bag })
	UIFancy.corner(coinPill, UDim.new(0.5, 0))
	UIFancy.outline(coinPill, 3, YELLOW)
	coinsText = UIFancy.words(coinPill, "Text", UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.8), 24, 2, YELLOW)
	coinsText.TextScaled = true

	-- TITAN FUEL: its picture, its name, what it gives and its price (or that they have it).
	local tPos, tSize = at(L.titan)
	local fuel = StoreConfig.find("TitanFuel") :: StoreConfig.Item
	local titan = make("TextButton", { Name = "TitanFuel", Position = tPos, Size = tSize, BackgroundColor3 = Color3.new(1, 1, 1), Text = "",
		AutoButtonColor = false, BorderSizePixel = 0, Parent = bag })
	UIFancy.corner(titan, UDim.new(0, 14))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(fuel.colour, fuel.deep), Parent = titan })
	make("UIStroke", { Color = YELLOW, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = titan })
	local titanName = UIFancy.words(titan, "Name", UDim2.fromScale(0.05, 0.04), UDim2.fromScale(0.9, 0.24), 28, 3)
	titanName.TextScaled, titanName.Text = true, fuel.name
	local titanGain = UIFancy.words(titan, "Gain", UDim2.fromScale(0.05, 0.29), UDim2.fromScale(0.9, 0.38), 18, 2)
	titanGain.TextScaled, titanGain.Text = true, "+50% STATS\nFOREVER"
	local titanPrice = UIFancy.words(titan, "Price", UDim2.fromScale(0.05, 0.71), UDim2.fromScale(0.9, 0.24), 24, 3, GREEN)
	titanPrice.TextScaled = true
	titan.Activated:Connect(function()
		play("Tick")
		StoreOffer.open(fuel, titanState)
	end)
	drawTitan = function()
		titanPrice.Text = StoreOffer.States[titanState] or "..."
		if titanState == "Open" then
			StoreOffer.price(fuel, function(text)
				titanPrice.Text = if titanState == "Open" then text or "..." else titanPrice.Text
			end)
		end
	end
	drawTitan()

	-- The three cards.
	local kPos, kSize = at(L.cards)
	local cards = make("Frame", { Name = "Cards", Position = kPos, Size = kSize, BackgroundTransparency = 1, Parent = bag })
	-- (the cards are laid out in pixels: scaled down together on small screens)
	local inner = make("Frame", { Name = "Inner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(960, 400), BackgroundTransparency = 1, Parent = cards })
	local scale = make("UIScale", { Parent = inner })
	local function fit()
		local size = cards.AbsoluteSize
		scale.Scale = math.min(size.X / 960, size.Y / 400, 1.4)
	end
	cards:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	task.defer(fit)
	for index, spec in ipairs(RareStrongmanConfig.Boosters) do
		card(inner, index, spec)
	end

	local mPos, mSize = at(L.message)
	messageText = UIFancy.words(bag, "Message", mPos, mSize, 20, 2)
	messageText.TextScaled = true
	messageText.TextXAlignment = if hasRender then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	local xPos, xSize = at(L.close)
	UIFancy.button(bag, "Close", "CLOSE", xPos, xSize, Color3.fromRGB(235, 70, 70), Color3.fromRGB(160, 30, 30), 22, close)
	return screen
end

-- Opens the bag (after the talk). Returns false when he has gone.
function DuffelShop.open(): boolean
	local set = remotes
	if set == nil then
		return false
	end
	local ok, answer = pcall(function()
		return set.getBag:InvokeServer()
	end)
	if not ok or typeof(answer) ~= "table" then
		return false
	end
	view = answer
	local screen = gui or build()
	gui = screen
	say(if answer.stock < 1 then "The flasks are sold out." else "Pick a flask, how long it lasts and how many. Longer costs more.")
	task.spawn(function()
		local ok, states = pcall(function()
			return StoreRemotes.waitForClient(ReplicatedStorage).get:InvokeServer()
		end)
		takeStore(if ok then states else nil)
	end)
	refreshAll()
	screen.Enabled = true
	MenuKeys.setTalking(true)
	PromptController.hide("DuffelShop", true)
	play("Open")
	local bag = screen:FindFirstChild("Bag")
	if bag and bag:IsA("GuiObject") then
		UIMotion.pop(bag)
	end
	return true
end

function DuffelShop.isOpen(): boolean
	return gui ~= nil and (gui :: ScreenGui).Enabled
end

DuffelShop.close = close

function DuffelShop.start()
	local set = RareStrongmanRemotes.waitOnClient(ReplicatedStorage)
	remotes = set
	task.spawn(function()
		StoreRemotes.waitForClient(ReplicatedStorage).changed.OnClientEvent:Connect(takeStore)
	end)
	set.stock.OnClientEvent:Connect(function(stock: any)
		if typeof(stock) == "number" and view then
			(view :: any).stock = stock
			refreshAll()
		end
	end)
	set.left.OnClientEvent:Connect(function()
		if DuffelShop.isOpen() then
			close()
		end
		view = nil
	end)
	-- The LEAVES IN clock, and walking away closes the bag.
	RunService.Heartbeat:Connect(function()
		local screen = gui
		local v = view
		if screen == nil or not screen.Enabled or v == nil then
			return
		end
		local left = math.max(0, v.leavesAt - Workspace:GetServerTimeNow())
		leavesText.Text = string.format("LEAVES IN %d:%02d", left // 60, math.floor(left % 60))
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local beach = Workspace:FindFirstChild("HerculesHold")
		local rig = beach and beach:FindFirstChild("HerculesRig_Npc")
		local him = rig and rig:FindFirstChild("RareStrongman")
		local his = him and him:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and his and (root.Position - his.Position).Magnitude > RareStrongmanConfig.TalkDistance + 6 then
			close()
		end
	end)
end

return DuffelShop
