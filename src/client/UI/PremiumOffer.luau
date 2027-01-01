--!strict
--[[
	PremiumOffer
	Client / UI

	BUYING THE BATTLE PASS'S PREMIUM (2026-12-27, GAME_DESIGN §35.3): what the pass's price buttons open. One card with
	everything premium holds this season, how much of it opens at once for this player, SEE CHANCES on everything random
	(Roblox's rule: every chance readable before paying) and the price. Its BUY asks the server, which checks and opens
	Roblox's own buying window; nothing is paid here.

		PremiumOffer.open(kind, view, buy)   kind "Premium" | "PremiumPlus"; buy(kind) -> the server's outcome
		PremiumOffer.close() / isOpen()
		PremiumOffer.price(kind, found)      found(text) once: "\u{E002} 399", or nil when Roblox doesn't say
		PremiumOffer.celebrate(kind, view)   premium has just come on: a big moment over the screen, once nothing else is up
		PremiumOffer.moment(moment, got)     that moment for anything bought, then the card that says where it all is (UI/PurchaseCard)
		PremiumOffer.priceOf(id, infoType, found)    the price of any pass or product, the same way
		PremiumOffer.window(up)              Roblox's buying window was asked for, or none came up

	The price is asked for here on the client, so a player sees their own (Roblox may show different ones).
	One panel for PC and phone, like CrateInside: its smallest words are 22 of its own pixels, about 10 on a phone.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local PlateDesignConfig = require(Config:WaitForChild("PlateDesignConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local BattlePassRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("BattlePassRemotes"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local GoldName = require(script.Parent:WaitForChild("GoldName"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local CrateInside = require(script.Parent:WaitForChild("CrateInside"))
local BigMoment = require(script.Parent:WaitForChild("BigMoment"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))
local CoachLesson = require(script.Parent:WaitForChild("CoachLesson"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local make = UIFancy.make

local PremiumOffer = {}

type View = BattlePassRemotes.PassView

local W, H = 1240, 760
local HERO_W = 372
local BODY = Color3.fromRGB(18, 20, 30)
local TILE = Color3.fromRGB(38, 41, 58)
local INK = Color3.fromRGB(12, 12, 16)
local WHITE = Color3.fromRGB(250, 250, 250)
local SOFT = Color3.fromRGB(200, 204, 220)
local YELLOW = UIStyle.Colours.yellow
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local BLUE, BLUE_DEEP = Color3.fromRGB(120, 190, 250), Color3.fromRGB(50, 110, 190)
-- Each kind's card: the gold one and the red one, as on the pass's two big cards.
local LOOKS = {
	Premium = { colour = Color3.fromRGB(204, 142, 18), deep = Color3.fromRGB(120, 76, 8), badge = BattlePassConfig.Icons.PremiumBadge },
	PremiumPlus = { colour = Color3.fromRGB(176, 28, 36), deep = Color3.fromRGB(84, 8, 14), badge = BattlePassConfig.Icons.PremiumPlusBadge },
} :: { [string]: { colour: Color3, deep: Color3, badge: string } }

local PROBLEMS = {
	Owned = "You have premium already.",
	NotHere = "Premium isn't available for your account.",
	Soon = "Premium isn't on sale yet.",
	Over = "This season is over.",
	TooHigh = "PREMIUM PLUS is only for the first half of the pass.",
	NoAnswer = "Roblox didn't answer. Try again in a moment.",
	Busy = "One moment, then try again.",
	Rejected = "That didn't work. Try again.",
} :: { [string]: string }

local gui: ScreenGui? = nil
local prices: { [string]: string } = {}

function PremiumOffer.isOpen(): boolean
	return gui ~= nil
end

function PremiumOffer.close()
	if gui then
		CrateInside.hide()
		gui:Destroy()
		gui = nil
	end
end

local function thousands(n: number): string
	local text = tostring(math.floor(n))
	while true do
		local out, changed = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = out
		if changed == 0 then
			return text
		end
	end
end

function PremiumOffer.priceOf(id: number, infoType: Enum.InfoType, found: (string?) -> ())
	local kind = infoType.Name .. id
	if StoreConfig.testing(Players.LocalPlayer) then
		found("TEST BUY")
		return
	elseif prices[kind] then
		found(prices[kind])
		return
	end
	if id == 0 then
		found(nil)
		return
	end
	task.spawn(function()
		for try = 1, 3 do
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, infoType)
			if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
				prices[kind] = utf8.char(0xE002) .. " " .. thousands(info.PriceInRobux)
				break
			end
			task.wait(try)
		end
		found(prices[kind])
	end)
end

function PremiumOffer.price(kind: string, found: (string?) -> ())
	local product = BattlePassConfig.Products[kind]
	if product.pass ~= 0 then
		PremiumOffer.priceOf(product.pass, Enum.InfoType.GamePass, found)
	else
		PremiumOffer.priceOf(product.id, Enum.InfoType.Product, found)
	end
end

-- "ENDS IN 44 DAYS", or how long the season lasts while it has no date.
local function seasonText(view: View): string
	local season = BattlePassConfig.Season
	local left = view.endsIn
	local ends = if left == nil then string.format("ENDS %d DAYS AFTER RELEASE", season.days)
		elseif left < 86400 then string.format("ENDS IN %d HOURS", math.ceil(left / 3600))
		else string.format("ENDS IN %d DAYS", math.ceil(left / 86400))
	return string.format("SEASON %d  ·  %s  ·  %s", season.number, season.name, ends)
end

local function play(id: string, volume: number)
	local sound = make("Sound", { SoundId = id, Volume = volume, Parent = SoundService })
	sound:Play()
	task.delay(12, function()
		sound:Destroy()
	end)
end

-- When Roblox's own buying window was asked for, until it is closed again (its "Purchase completed" too); nil: it is not up.
local windowSince: number? = nil
local WINDOW_AT_MOST = 30
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId)
	if userId == Players.LocalPlayer.UserId then
		windowSince = nil
	end
end)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who)
	if who == Players.LocalPlayer then
		windowSince = nil
	end
end)
function PremiumOffer.window(up: boolean)
	windowSince = if up then os.clock() else nil
end

function PremiumOffer.open(kind: string, view: View, buy: (string) -> string)
	PremiumOffer.close()
	local look = LOOKS[kind]
	local product = BattlePassConfig.Products[kind]
	local totals = BattlePassConfig.premiumTotals()
	local goldCrate = PlateDesignConfig.crate(BattlePassConfig.Season.goldCrate) :: PlateDesignConfig.Crate
	local freeCrate = PlateDesignConfig.crate(BattlePassConfig.Season.crate) :: PlateDesignConfig.Crate
	local last = BattlePassConfig.Track[BattlePassConfig.Tiers].premium

	local screen = make("ScreenGui", { Name = "PremiumOffer", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = screen
	local shade = make("TextButton", { Name = "Shade", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = screen })
	UIStyle.toTheGlass(shade)
	-- (a TextButton, so a tap on the panel itself does not close it)
	local panel = make("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundColor3 = BODY, BorderSizePixel = 0, Parent = shade })
	UIFancy.corner(panel, UDim.new(0, 18))
	UIFancy.outline(panel, 4, look.colour)
	local scale = make("UIScale", { Parent = panel })

	-- The head: the belt, the name, the season.
	local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 124), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = panel })
	UIFancy.corner(head, UDim.new(0, 18))
	make("UIGradient", { Rotation = 20, Color = ColorSequence.new(look.colour, look.deep), Parent = head })
	local belt = make("ImageLabel", { Name = "Belt", BackgroundTransparency = 1, Image = look.badge, ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(20, 2), Size = UDim2.fromOffset(170, 120), Parent = head })
	local title = UIFancy.words(head, "Title", UDim2.fromOffset(206, 14), UDim2.fromOffset(920, 60), 54, 3, WHITE, UIStyle.heading())
	title.Text, title.TextXAlignment = product.name, Enum.TextXAlignment.Left
	local when = UIFancy.words(head, "Season", UDim2.fromOffset(208, 76), UDim2.fromOffset(920, 34), 26, 2, WHITE)
	when.Text, when.TextXAlignment = seasonText(view), Enum.TextXAlignment.Left
	local close = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Color3.fromRGB(214, 40, 50), BorderSizePixel = 0,
		FontFace = UIStyle.font(Enum.FontWeight.Heavy), TextSize = 34, TextColor3 = WHITE, Text = "X", ZIndex = 3, Parent = panel })
	UIFancy.corner(close, UDim.new(0, 12))
	close.Activated:Connect(PremiumOffer.close)
	Gamepad.onBack(close, PremiumOffer.close)
	shade.Activated:Connect(PremiumOffer.close)

	-- The last reward, big.
	local TOP, TALL = 142, 450
	local heroWide = if product.levels > 0 then 300 else HERO_W
	local hero = make("Frame", { Name = "Last", Position = UDim2.fromOffset(20, TOP), Size = UDim2.fromOffset(heroWide, TALL),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = panel })
	UIFancy.corner(hero, UDim.new(0, 14))
	UIFancy.outline(hero, 3, YELLOW)
	local design = PlateDesignConfig.find(last.plates)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(if design then design.colour:Lerp(BODY, 0.35) else TILE, BODY), Parent = hero })
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = BattlePassConfig.icon(last) or "", ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 310), Parent = hero })
	local lastName = UIFancy.words(hero, "Name", UDim2.new(0, 10, 1, -126), UDim2.new(1, -20, 0, 50), 38, 3, WHITE, UIStyle.heading())
	lastName.Text, lastName.TextScaled = BattlePassConfig.describe(last), true
	make("UITextSizeConstraint", { MaxTextSize = 38, Parent = lastName })
	local lastWhere = UIFancy.words(hero, "Where", UDim2.new(0, 10, 1, -74), UDim2.new(1, -20, 0, 60), 24, 0, YELLOW)
	lastWhere.Text = string.format("At level %d. Only in premium.", BattlePassConfig.Tiers)

	-- What comes at once (PREMIUM PLUS), then everything else on the premium row, added up.
	local cells = {} :: { any }
	local plus = product.levels > 0
	if plus then
		table.insert(cells, { picture = look.badge, words = string.format("%d LEVELS", product.levels), small = "RIGHT AWAY", now = true })
		table.insert(cells, { picture = goldCrate.picture, words = string.format("%d %sS", product.crates, goldCrate.name), small = "RIGHT AWAY", now = true })
	end
	-- (`wide`: twice as wide as the rest)
	table.insert(cells, { picture = goldCrate.picture, words = string.format("%d %s%sS", totals.Golden, if plus then "MORE " else "", goldCrate.name), wide = true, chances = function()
		CrateInside.show(goldCrate, nil)
	end })
	table.insert(cells, { picture = BattlePassConfig.Icons.Coins, words = thousands(totals.Coins) .. " COINS", small = "" })
	if totals.Gear > 0 then
		table.insert(cells, { picture = BattlePassConfig.Icons.GearCrate, words = string.format("%d GEAR CRATES", totals.Gear), chances = function()
			CrateInside.showGear(nil)
		end })
	end
	table.insert(cells, { picture = BattlePassConfig.Icons.CookSkip, words = string.format("%d COOK SKIPS", totals.CookSkip), small = "" })
	for tier = 1, BattlePassConfig.Tiers do
		local reward = BattlePassConfig.Track[tier].premium
		if reward.kind == "Title" then
			table.insert(cells, { card = BattlePassConfig.titleName(reward), words = "A TITLE", small = string.format("At level %d", tier) })
			break
		end
	end
	-- (their own name the way everybody will see it)
	local nameLook = if plus then "Rainbow" else "Gold"
	table.insert(cells, { card = Players.LocalPlayer.DisplayName, look = nameLook, words = GoldName.Words[nameLook], small = "Everybody sees it. Yours for good", now = plus, wide = true })
	table.insert(cells, { picture = BattlePassConfig.Icons.Coins, words = "BONUS LEVELS", small = string.format("Past level %d", BattlePassConfig.Tiers) })
	local GAP = 14
	local columns = math.ceil((#cells + 1) / 2)
	local left = 20 + heroWide + GAP
	local wide, high = (W - 20 - left - (columns - 1) * GAP) // columns, (TALL - GAP) // 2
	local tiles: { GuiObject } = {}
	local at = 0
	for i, cell in ipairs(cells) do
		local tile = make("Frame", { Name = "Cell" .. i, Position = UDim2.fromOffset(left + at % columns * (wide + GAP), TOP + at // columns * (high + GAP)),
			Size = UDim2.fromOffset(if cell.wide then wide * 2 + GAP else wide, high), BackgroundColor3 = if cell.now then TILE:Lerp(look.colour, 0.45) else TILE, BorderSizePixel = 0, Parent = panel })
		at += if cell.wide then 2 else 1
		UIFancy.corner(tile, UDim.new(0, 12))
		if cell.now then
			UIFancy.outline(tile, 3, YELLOW)
		end
		table.insert(tiles, tile)
		if cell.card then
			local plate = make("Frame", { Name = "NameCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.new(1, -36, 0, 60),
				BackgroundColor3 = INK, BorderSizePixel = 0, Rotation = -4, Parent = tile })
			UIFancy.corner(plate, UDim.new(0, 8))
			UIFancy.outline(plate, 3, YELLOW)
			local name = UIFancy.words(plate, "Name", UDim2.fromOffset(12, 6), UDim2.new(1, -24, 1, -12), 28, 0, YELLOW, UIStyle.heading())
			name.Text, name.TextScaled = cell.card, true
			if cell.look then
				GoldName.paint(name, cell.look)
			end
		else
			-- (the wide tile: a row of them, the middle one in front)
			for _, side in ipairs(if cell.wide then { -1, 1, 0 } else { 0 }) do
				make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = cell.picture, ScaleType = Enum.ScaleType.Fit,
					Position = UDim2.new(0, 10 + side * 104, 0, if side == 0 then 8 else 16), Size = UDim2.new(1, -20, 0, if side ~= 0 then 92 elseif cell.chances then 104 else 124),
					Parent = tile })
			end
		end
		local words = UIFancy.words(tile, "Words", UDim2.new(0, 8, 0, if cell.chances then 116 else 138), UDim2.new(1, -16, 0, 36), 28, 2.5, WHITE)
		words.Text, words.TextScaled = cell.words, true
		make("UITextSizeConstraint", { MaxTextSize = if cell.wide then 34 else 28, Parent = words })
		if cell.chances then
			UIFancy.button(tile, "Chances", "SEE CHANCES", if cell.wide then UDim2.new(0.5, -120, 1, -60) else UDim2.new(0, 14, 1, -60),
				if cell.wide then UDim2.fromOffset(240, 48) else UDim2.new(1, -28, 0, 48), BLUE, BLUE_DEEP, 24, cell.chances)
		elseif cell.small ~= "" then
			local small = UIFancy.words(tile, "Small", UDim2.new(0, 8, 0, 174), UDim2.new(1, -16, 0, 30), 22, 0, if cell.now then YELLOW else SOFT)
			small.Text = cell.small
		end
	end

	-- What it means for this player, and the button.
	local reached = math.min(view.level + product.levels, BattlePassConfig.Tiers)
	local atOnce = UIFancy.words(panel, "AtOnce", UDim2.new(0, 24, 1, -150), UDim2.new(1, -440, 0, 44), 30, 2, YELLOW)
	atOnce.TextXAlignment = Enum.TextXAlignment.Left
	atOnce.Text = if reached == 0 then "Every level you reach opens its reward."
		elseif product.levels > 0 then string.format("You go to LEVEL %d: %d premium rewards open at once.", view.level + product.levels, reached)
		else string.format("You're LEVEL %d: %d premium reward%s at once.", view.level, reached, if reached == 1 then " opens" else "s open")
	atOnce.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 30, Parent = atOnce })
	local rules = UIFancy.words(panel, "Rules", UDim2.new(0, 24, 1, -100), UDim2.new(1, -440, 0, 76), 24, 0, SOFT)
	rules.TextXAlignment, rules.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	local plain = string.format("You keep every free reward too. For Season %d only, each reward at its level. Crates are random: a Golden Crate gives a Christmas MYTHIC %s of the time, a free Winter Crate %s.",
		BattlePassConfig.Season.number, PlateDesignConfig.percent(PlateDesignConfig.ownOdds(goldCrate)),
		PlateDesignConfig.percent(PlateDesignConfig.ownOdds(freeCrate)))
	rules.Text = plain

	local ready = false
	local busy = false
	local button, _, buttonWords = UIFancy.button(panel, "Buy", "...", UDim2.new(1, -390, 1, -138), UDim2.fromOffset(366, 104), GREEN, GREEN_DEEP, 46, function() end)
	local function rest()
		busy = false
		PremiumOffer.price(kind, function(text)
			if gui == screen and not busy then
				ready = text ~= nil
				buttonWords.Text = text or "TRY LATER"
			end
		end)
	end
	local function problem(text: string)
		rules.Text, rules.TextColor3 = text, YELLOW
		task.delay(5, function()
			if gui == screen then
				rules.Text, rules.TextColor3 = plain, SOFT
			end
		end)
	end
	button.Activated:Connect(function()
		if busy or not ready then
			return
		end
		busy = true
		buttonWords.Text = "..."
		windowSince = os.clock()
		local outcome = buy(kind)
		if outcome ~= "Prompted" or StoreConfig.testing(Players.LocalPlayer) then
			windowSince = nil -- (no window came up)
		end
		if gui == screen and outcome ~= "Prompted" then
			rest()
			problem(PROBLEMS[outcome] or PROBLEMS.Rejected)
		end
	end)
	-- Roblox's window closed: paid (premium comes with the receipt, and the pass closes this card), or not.
	local function finished(paid: boolean)
		if gui ~= screen then
			return
		elseif paid then
			buttonWords.Text = "UNLOCKING"
			-- (Roblox can be slow with the receipt: then say that it is on its way)
			task.delay(12, function()
				if gui == screen then
					problem("Roblox is still sending it. You'll get it, even if you leave and come back.")
				end
			end)
		else
			rest()
		end
	end
	local closed = MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, paid)
		if userId == Players.LocalPlayer.UserId and productId == product.id then
			finished(paid)
		end
	end)
	local passClosed = MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, passId, paid)
		if who == Players.LocalPlayer and passId == product.pass then
			finished(paid)
		end
	end)
	screen.Destroying:Connect(function()
		closed:Disconnect()
		passClosed:Disconnect()
	end)
	rest()

	local camera = Workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local full = math.clamp(math.min((space.X - 24) / W, (space.Y - 24) / H), 0.3, 1.15)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local clear = UIPhone.besideRobloxButtons(W, H, full)
	if clear > 20 then -- (a phone: the words start after Roblox's buttons, which cover the belt's place)
		belt.Visible = false
		local left = math.max(206, clear)
		title.Position, title.Size = UDim2.fromOffset(left, 14), UDim2.fromOffset(1126 - left, 60)
		when.Position, when.Size = UDim2.fromOffset(left + 2, 76), UDim2.fromOffset(1126 - left, 34)
	end
	scale.Scale = full * 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = full }):Play()
	UIMotion.stagger(tiles, 0.04, 0.7)
end

--[[
	IT IS YOURS (UI/BigMoment; bigger since 2026-12-30: "like buying a gamepass, give them the feeling that buying stuff makes them
	different"): their own lifter flexes, the word slams in, and strips say what they have now. It waits for a lift, a talk, a scene or
	Roblox's own window to end: it would play behind it (a purchase that came through late can arrive at any moment).
]]
function PremiumOffer.celebrate(kind: string, view: View)
	PremiumOffer.close()
	local product = BattlePassConfig.Products[kind]
	local has: { string } = {}
	if product.levels > 0 then
		table.insert(has, string.format("%d LEVELS", product.levels))
	elseif view.waiting > 0 then
		table.insert(has, if view.waiting == 1 then "1 REWARD TO CLAIM" else string.format("%d REWARDS TO CLAIM", view.waiting))
	else
		table.insert(has, "A REWARD EVERY LEVEL")
	end
	if product.crates > 0 then
		table.insert(has, string.format("%d GOLDEN CRATES", product.crates))
	end
	local nameLook = if kind == "PremiumPlus" then "Rainbow" else "Gold"
	table.insert(has, GoldName.Words[nameLook])
	local look = LOOKS[kind] or LOOKS.Premium
	local function openPass()
		HudBar.press("Pass")
	end
	local rows: { PurchaseCard.Row } = {}
	local claims = if view.waiting == 1 then "1 REWARD IS WAITING" else string.format("%d REWARDS ARE WAITING", view.waiting)
	table.insert(rows, { picture = look.badge, big = if view.waiting > 0 then claims else "A PREMIUM REWARD EVERY LEVEL",
		small = if view.waiting > 0 then "They are in the PASS. Open it and press CLAIM ALL." else "Training and meets raise your PASS level. Claim each reward in the PASS.",
		button = "OPEN THE PASS", press = openPass })
	if product.crates > 0 then
		local gold = PlateDesignConfig.crate(BattlePassConfig.Season.goldCrate) :: PlateDesignConfig.Crate
		table.insert(rows, { picture = gold.picture, big = string.format("%d GOLDEN CRATES", product.crates),
			small = if view.owed > 0 then "They come when your INVENTORY has room. Then open them there, page CRATES." else "They are in your INVENTORY, page CRATES. Open them there.",
			button = "OPEN INVENTORY", press = function()
				(require(script.Parent:WaitForChild("InventoryMenu")) :: any).openOn("CRATES")
			end })
	end
	PremiumOffer.moment({ style = "Premium", word = if product.levels > 0 then "PREMIUM PLUS" else "PREMIUM", name = table.concat(has, "  +  "),
		colour = look.colour, show = kind },
		{ title = if product.levels > 0 then "PREMIUM PLUS" else "PREMIUM", colour = look.colour, deep = look.deep, rows = rows, name = nameLook })
end

-- `got`: what they have now and where it is, once the moment is over.
function PremiumOffer.moment(moment: BigMoment.Moment, got: PurchaseCard.Got)
	task.spawn(function()
		local function inTheWay(): boolean
			local camera = Workspace.CurrentCamera
			-- (the coach's pages too: the card opened underneath them, and could not be closed)
			return MenuKeys.screenBusy() or CoachLesson.isOpen() or (camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable)
				or (windowSince ~= nil and os.clock() - windowSince < WINDOW_AT_MOST)
		end
		while inTheWay() do
			task.wait(0.5)
		end
		PurchaseCard.close()
		BigMoment.play(moment)
		while inTheWay() or MenuKeys.menuOpen() do
			task.wait(0.3)
		end
		PurchaseCard.open(got)
	end)
end

return PremiumOffer
