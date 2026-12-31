--!strict
--[[
	StoreOffer
	Client / UI

	ONE THING FROM THE STORE, BIG (2026-12-28, StoreConfig): what a tile of the STORE opens, and TITAN FUEL in the strongman's
	bag. A character pack shows its three moves; anything else its picture and three facts. Then the price: its button asks the
	server, which checks and opens Roblox's own buying window. The battle pass's premium has its own card (PremiumOffer), which
	also knows the prices and plays the big moment after buying.

		StoreOffer.open(item, state)   state: StoreRemotes.View ("Open": it can be bought)
		StoreOffer.close() / isOpen()

	One panel for PC and phone: its smallest words are 24 of its own pixels, about 10 on a phone.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local GymQuestConfig = require(Config:WaitForChild("GymQuestConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local StoreRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("StoreRemotes"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local PremiumOffer = require(script.Parent:WaitForChild("PremiumOffer"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))
local make = UIFancy.make

local StoreOffer = {}

local W, H = 1240, 700
local BODY = Color3.fromRGB(18, 20, 30)
local TILE = Color3.fromRGB(38, 41, 58)
local WHITE = Color3.fromRGB(250, 250, 250)
local SOFT = Color3.fromRGB(205, 209, 224)
local YELLOW = UIStyle.Colours.yellow
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local GREY, GREY_DEEP = Color3.fromRGB(120, 124, 140), Color3.fromRGB(70, 74, 90)
local MOVE_WORDS = { Entrance = "WALK-OUT", Celebration = "CELEBRATION", Fail = "FAIL" } :: { [string]: string }

-- What a price button says when the thing can't be bought (the STORE's tiles use it too).
StoreOffer.States = { Owned = "OWNED", Have = "YOU HAVE IT", Soon = "SOON" } :: { [string]: string }

local PROBLEMS = {
	Owned = "You own it already.",
	Have = "You have these three moves already.",
	Soon = "This isn't on sale yet.",
	TooFar = "Stand next to the strongman to buy this.",
	NoAnswer = "Roblox didn't answer. Try again in a moment.",
	Busy = "One moment, then try again.",
} :: { [string]: string }

local gui: ScreenGui? = nil
local shown: StoreConfig.Item? = nil

function StoreOffer.isOpen(): boolean
	return gui ~= nil
end

function StoreOffer.close()
	if gui then
		gui:Destroy()
		gui, shown = nil, nil
	end
end

function StoreOffer.price(item: StoreConfig.Item, found: (string?) -> ())
	PremiumOffer.priceOf(item.id, if item.kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product, found)
end

local function scaled(label: TextLabel, most: number)
	label.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = most, Parent = label })
end

local function tileAt(panel: Instance, name: string, x: number, y: number, wide: number, high: number, colour: Color3, deep: Color3): Frame
	local tile = make("Frame", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, high), BackgroundColor3 = WHITE,
		BorderSizePixel = 0, ClipsDescendants = true, Parent = panel })
	UIFancy.corner(tile, UDim.new(0, 14))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(colour, deep), Parent = tile })
	return tile
end

function StoreOffer.open(item: StoreConfig.Item, state: string)
	StoreOffer.close()
	local screen = make("ScreenGui", { Name = "StoreOffer", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui, shown = screen, item
	local shade = make("TextButton", { Name = "Shade", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = screen })
	UIStyle.toTheGlass(shade)
	-- (a TextButton, so a tap on the panel itself does not close it)
	local panel = make("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundColor3 = BODY, BorderSizePixel = 0, Parent = shade })
	UIFancy.corner(panel, UDim.new(0, 18))
	UIFancy.outline(panel, 4, item.colour)
	local scale = make("UIScale", { Parent = panel })

	local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 100), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = panel })
	UIFancy.corner(head, UDim.new(0, 18))
	make("UIGradient", { Rotation = 20, Color = ColorSequence.new(item.colour:Lerp(item.deep, 0.25), item.deep), Parent = head })
	local title = UIFancy.words(head, "Title", UDim2.fromOffset(28, 16), UDim2.fromOffset(1080, 68), 58, 3, WHITE, UIStyle.heading())
	title.Text, title.TextXAlignment = item.name, Enum.TextXAlignment.Left
	scaled(title, 58)
	local close = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(214, 40, 50), BorderSizePixel = 0,
		FontFace = UIStyle.font(Enum.FontWeight.Heavy), TextSize = 34, TextColor3 = WHITE, Text = "X", ZIndex = 3, Parent = panel })
	UIFancy.corner(close, UDim.new(0, 12))
	close.Activated:Connect(StoreOffer.close)
	Gamepad.onBack(close, StoreOffer.close)
	shade.Activated:Connect(StoreOffer.close)

	local TOP, TALL, GAP = 120, 400, 18
	local tiles: { GuiObject } = {}
	local line = if item.person then GymQuestConfig.Lines[item.person] else nil
	local more = ""
	if line then
		-- the three moves, each in its own picture
		local wide = (W - 40 - 2 * GAP) // 3
		for index, move in ipairs(line.rolls) do
			local tile = tileAt(panel, "Move" .. index, 20 + (index - 1) * (wide + GAP), TOP, wide, TALL, item.colour, item.deep)
			make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = LoadoutConfig.pictureOf(move.kind, move.id) or "",
				ScaleType = Enum.ScaleType.Crop, Size = UDim2.new(1, 0, 1, -106), Parent = tile })
			local foot = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 106),
				BackgroundColor3 = BODY, BackgroundTransparency = 0.12, BorderSizePixel = 0, Parent = tile })
			local kind = UIFancy.words(foot, "Kind", UDim2.fromOffset(10, 10), UDim2.new(1, -20, 0, 30), 26, 0, YELLOW)
			kind.Text = MOVE_WORDS[move.kind]
			local name = UIFancy.words(foot, "Name", UDim2.fromOffset(10, 44), UDim2.new(1, -20, 0, 50), 40, 2.5, WHITE, UIStyle.heading())
			name.Text = move.name
			scaled(name, 40)
			UIFancy.outline(tile, 3, item.colour)
			table.insert(tiles, tile)
		end
		-- (what the gear takes is said before anybody pays)
		more = string.format(" It starts with %d State Championships and %d Nationals.", GymQuestConfig.StateMeets, GymQuestConfig.NationalsMeets)
	else
		local hero = tileAt(panel, "Hero", 20, TOP, 460, TALL, item.colour, item.deep)
		UIFancy.outline(hero, 3, item.colour)
		make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = item.picture, ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(40, 24), Size = UDim2.new(1, -80, 1, -48), Parent = hero })
		table.insert(tiles, hero)
		local high = (TALL - 2 * GAP) // 3
		for index, point in ipairs(item.points or {}) do
			local tile = make("Frame", { Name = "Point" .. index, Position = UDim2.fromOffset(20 + 460 + GAP, TOP + (index - 1) * (high + GAP)),
				Size = UDim2.fromOffset(W - 40 - 460 - GAP, high), BackgroundColor3 = TILE, BorderSizePixel = 0, Parent = panel })
			UIFancy.corner(tile, UDim.new(0, 14))
			local big = UIFancy.words(tile, "Big", UDim2.fromOffset(26, 14), UDim2.new(1, -52, 0, 54), 44, 2.5, item.colour:Lerp(WHITE, 0.25), UIStyle.heading())
			big.Text, big.TextXAlignment = point[1], Enum.TextXAlignment.Left
			scaled(big, 44)
			local small = UIFancy.words(tile, "Small", UDim2.fromOffset(26, 72), UDim2.new(1, -52, 0, 36), 28, 0, SOFT)
			small.Text, small.TextXAlignment = point[2], Enum.TextXAlignment.Left
			table.insert(tiles, tile)
		end
	end

	local about = UIFancy.words(panel, "About", UDim2.new(0, 26, 1, -164), UDim2.new(1, -450, 0, 144), 30, 0, SOFT)
	about.TextXAlignment = Enum.TextXAlignment.Left
	scaled(about, 30)
	local plain = item.about .. more
	about.Text = plain

	local open = state == "Open"
	local ready, busy = false, false
	local button, _, buttonWords = UIFancy.button(panel, "Buy", StoreOffer.States[state] or "...", UDim2.new(1, -390, 1, -144), UDim2.fromOffset(366, 108),
		if open then GREEN else GREY, if open then GREEN_DEEP else GREY_DEEP, 44, function() end)
	local function rest()
		busy = false
		StoreOffer.price(item, function(text)
			if gui == screen and not busy then
				ready = text ~= nil
				buttonWords.Text = text or "TRY LATER"
			end
		end)
	end
	local function problem(text: string)
		about.Text, about.TextColor3 = text, YELLOW
		task.delay(5, function()
			if gui == screen then
				about.Text, about.TextColor3 = plain, SOFT
			end
		end)
	end
	local test = RunService:IsStudio() and Workspace:GetAttribute("StudioTestSale") == true
	button.Activated:Connect(function()
		if busy then
			return
		elseif not open then
			problem(PROBLEMS[state] or "One moment, then try again.")
			return
		elseif not ready then
			return
		end
		busy = true
		buttonWords.Text = "..."
		PremiumOffer.window(true)
		local ok, outcome = pcall(function()
			return StoreRemotes.waitForClient(ReplicatedStorage).buy:InvokeServer(item.key)
		end)
		if not ok or outcome ~= "Prompted" or test then
			PremiumOffer.window(false) -- (no window came up)
		end
		if gui == screen and not (ok and outcome == "Prompted") then
			rest()
			problem(PROBLEMS[outcome] or "That didn't work. Try again.")
		end
	end)
	-- Roblox's window closed: paid (the server says so in a moment, and the STORE plays the big moment), or not.
	local function finished(id: number, paid: boolean)
		if gui ~= screen or id ~= item.id then
			return
		elseif paid then
			buttonWords.Text = "UNLOCKING"
			task.delay(12, function()
				if gui == screen then
					problem("Roblox is still sending it. You'll get it, even if you leave and come back.")
				end
			end)
		else
			rest()
		end
	end
	local signals = {
		MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, paid)
			if item.kind == "Product" and userId == Players.LocalPlayer.UserId then
				finished(productId, paid)
			end
		end),
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, passId, paid)
			if item.kind == "Pass" and who == Players.LocalPlayer then
				finished(passId, paid)
			end
		end),
	}
	screen.Destroying:Connect(function()
		for _, signal in ipairs(signals) do
			signal:Disconnect()
		end
	end)
	if open then
		rest()
	end

	local camera = Workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local full = math.clamp(math.min((space.X - 24) / W, (space.Y - 24) / H), 0.3, 1.15)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local left = math.max(28, UIPhone.besideRobloxButtons(W, H, full))
	title.Position, title.Size = UDim2.fromOffset(left, 16), UDim2.fromOffset(1108 - left, 68)
	scale.Scale = full * 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = full }):Play()
	UIMotion.stagger(tiles, 0.06, 0.7)
end

-- It is theirs now: the card goes and its scene plays (once nothing else has the screen), then what they got and where it is.
-- The small passes have no scene (user 2026-12-30: "these three do not need a cutscene ... just let them know they bought it").
function StoreOffer.bought(key: string)
	local item = StoreConfig.find(key)
	if item == nil then
		return
	end
	if shown == item then
		StoreOffer.close()
	end
	local scene = StoreConfig.Shows[key]
	if scene == nil then
		PurchaseCard.note(item.name, item.picture, item.colour, item.deep, item.thanks or item.short)
		return
	end
	local word = string.gsub(item.name, "^DLC %d+: ", "")
	-- (what they are called, not "3 new moves")
	local gives: { string } = {}
	local quest = if item.person then GymQuestConfig.Lines[item.person] else nil
	if quest then
		for _, move in ipairs(quest.rolls) do
			table.insert(gives, string.upper(move.name))
		end
	else
		table.insert(gives, string.upper(item.short))
	end
	PremiumOffer.moment({ style = scene.style, word = word, colour = item.colour, name = table.concat(gives, "  +  "), show = key },
		{ title = item.name, colour = item.colour, deep = item.deep, person = item.person,
			rows = { { picture = item.picture, big = string.upper(item.short), small = item.thanks or "" } } })
end

MenuKeys.onCloseMenus(StoreOffer.close)

return StoreOffer
