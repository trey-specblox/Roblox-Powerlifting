--!strict
--[[
	ShopMenu
	Client / UI

	The Shop's menu. Opens when the server says the player held E at the Shop's
	counter (ShopRemotes.OPEN). Built from UIStyle. Crates are the only thing it sells
	(user 2026-11-06: gear is unlocked through crates, never bought; GAME_DESIGN §35.12):

		SHOP (tag)                                   [coin] 1,250 COINS
		one button per crate (belt, wraps, singlet, sleeves), then the chosen
		crate: its price, every rarity's odds and stats, the lifts it helps, BUY CRATE
		(press again to CONFIRM)   |   the crate itself, in its colour
		a status line                                            BACK

	BUYING (user 2026-11-29: "When a player buys a crate I want them to have to go to
	inventory, and press on the crate to open it ... The left section is the crate options,
	and the right section can just be the photo of a crate"): a bought crate goes into the
	INVENTORY unopened; opening it there plays its opening and reel (CrateOpening). A free
	rank crate is claimed here the same way (CLAIM FREE CRATE), into the Inventory.

	It only asks (GetShop, BuyCrate, and RankRemotes' OpenFreeCrate, which claims) and shows
	what the server answers; the server decides the price. Walking away from the counter
	closes it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local LuckConfig = require(ConfigFolder:WaitForChild("LuckConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local ShopRemotes = require(EconomyFolder:WaitForChild("ShopRemotes"))
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local RankRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("RankRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local CrateInside = require(script.Parent:WaitForChild("CrateInside"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local RankMoment = require(script.Parent:WaitForChild("RankMoment"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local ShopMenu = {}

-- (a phone gets a wide panel over the whole screen with bigger rows: they came out 7 to 9 points high, Studio 2026-12-28)
local PHONE = UIStyle.isTouchOnly()
local PANEL_WIDTH, PANEL_HEIGHT = if PHONE then UIPhone.PANEL.X else 940, if PHONE then UIPhone.PANEL.Y else 560
local INFO_W = if PHONE then 840 else 430
local ROWS_Y, ROW_STEP, ROW_H = if PHONE then 136 else 116, if PHONE then 40 else 27, if PHONE then 36 else 24
local ROW_TEXT, SMALL_TEXT = if PHONE then 27 else SIZES.body, if PHONE then UIPhone.TEXT else SIZES.small
local CONFIRM_SECONDS = 3
-- The menu closes when the player walks this far from where they opened it (studs).
local CLOSE_DISTANCE = 20
-- The right half's picture: the gear crate render (the battle pass's uploaded one; art/ui/battlepass/icon_gear_crate.png).
local CRATE_PICTURE = "rbxassetid://95599503509689" -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://83647025798504)

local started = false
-- Set by start(): opens the shop from the RANKS menu to open free rank crates (GAME_DESIGN §41), anywhere.
local openForFree: (() -> ())? = nil

function ShopMenu.openFree()
	if openForFree then
		task.spawn(openForFree)
	end
end

function ShopMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = ShopRemotes.waitForClient(ReplicatedStorage)
	local rankRemotes = RankRemotes.waitForClient(ReplicatedStorage)
	-- Free crates from rank-ups (GAME_DESIGN §41): while any are left, OPEN uses one instead of coins.
	local freeCrates = 0

	local gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 8
	UIStyle.fitToScreen(gui)

	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	-- No "E" prompt tiles over the open shop (user 2026-11-21).
	holder:GetPropertyChangedSignal("Visible"):Connect(function()
		PromptController.hide("Shop", holder.Visible)
	end)
	UIStyle.titleTag(holder, "Tag", "SHOP", UDim2.fromOffset(-18, -30), UDim2.fromOffset(220, 52), nil, "star")

	-- The player's coins, top right.
	UIStyle.coin(body, UDim2.new(1, -236, 0, 22), 26)
	local coinsText = UIStyle.text(body, "Coins", UDim2.new(1, -202, 0, 20), UDim2.fromOffset(186, 30), SIZES.heading, C.yellow,
		UIStyle.heading())
	coinsText.TextWrapped = false

	local status = UIStyle.text(body, "Status", UDim2.new(0, 24, 1, -46), UDim2.new(1, -230, 0, 36), SIZES.body, C.muted)
	status.TextYAlignment = Enum.TextYAlignment.Center

	local coins = 0
	local built = false

	-- Set when the crate is built: redraws its button for the new coins.
	local onCoinsChanged: (() -> ())? = nil

	local function apply(view: ShopRemotes.ShopView?)
		if view == nil then
			return
		end
		coins = view.coins
		coinsText.Text = string.format("%s %s", CoinConfig.format(coins), CoinConfig.Name)
		if onCoinsChanged then
			onCoinsChanged()
		end
	end
	-- (coins that come in while the shop is open: two purses on one screen said two things, play test 2026-12-29)
	player:GetAttributeChangedSignal(CoinConfig.BalanceAttribute):Connect(function()
		local now = player:GetAttribute(CoinConfig.BalanceAttribute)
		if typeof(now) == "number" and now ~= coins then
			apply({ coins = now } :: any)
		end
	end)

	-- ------------------------------------------------ the crates
	-- (user 2026-11-29: "When a player buys a crate I want them to have to go to inventory, and press on the crate to open
	-- it ... The left section is the crate options, and the right section can just be the photo of a crate": a bought
	-- crate goes into the INVENTORY unopened; opening it there plays its opening and its reel, CrateOpening)
	local function buildCrates()
		local panel = Instance.new("Frame")
		panel.Name = "Crates"
		panel.BackgroundTransparency = 1
		panel.Position = UDim2.fromOffset(20, 66)
		panel.Size = UDim2.new(1, -30, 1, -120)
		panel.Parent = body

		-- The left: the crate, its price and every rarity's odds and stats.
		local info = UIStyle.frame(panel, "Info", UDim2.fromOffset(4, 4), UDim2.new(0, INFO_W, 1, -8), C.navyDeep)
		UIStyle.stroke(info, C.yellow, 2, 0)
		local selected: GearStatsConfig.Crate = GearStatsConfig.Crates[1]
		local title = UIStyle.text(info, "Title", UDim2.fromOffset(14, if PHONE then 64 else 50), UDim2.new(1, -28, 0, 30), SIZES.heading, C.white, UIStyle.heading())
		UIStyle.coin(info, UDim2.fromOffset(14, if PHONE then 102 else 86), 22)
		local price = UIStyle.text(info, "Price", UDim2.fromOffset(42, if PHONE then 98 else 82), UDim2.new(1, -56, 0, 28), SIZES.heading, C.yellow, UIStyle.heading())
		for index, rarity in ipairs(GearStatsConfig.Rarities) do
			local y = ROWS_Y + (index - 1) * ROW_STEP
			-- (wider, and shrinking to fit: UNCOMMON and LEGENDARY ran into their odds, the UI overhaul 2026-11-29)
			local name = UIStyle.text(info, "Name_" .. rarity.id, UDim2.fromOffset(14, y), UDim2.fromOffset(if PHONE then 230 else 136, ROW_H), ROW_TEXT, rarity.colour, UIStyle.heading())
			name.Text = string.upper(rarity.id)
			name.TextScaled = true
			local nameLimit = Instance.new("UITextSizeConstraint")
			nameLimit.MaxTextSize = ROW_TEXT
			nameLimit.Parent = name
			local odds = UIStyle.text(info, "Odds_" .. rarity.id, UDim2.fromOffset(if PHONE then 256 else 156, y), UDim2.fromOffset(if PHONE then 90 else 46, ROW_H), ROW_TEXT, C.white)
			odds.Text = string.format("%d%%", math.floor(rarity.odds * 100 + 0.5))
			odds.TextScaled = true
			local oddsLimit = Instance.new("UITextSizeConstraint")
			oddsLimit.MaxTextSize = ROW_TEXT
			oddsLimit.Parent = odds
			local stats = UIStyle.text(info, "Stats_" .. rarity.id, UDim2.fromOffset(if PHONE then 360 else 206, y), UDim2.fromOffset(if PHONE then 466 else 212, ROW_H), SMALL_TEXT, C.muted)
			stats.Text = GearStats.statText(rarity.id)
			stats.TextScaled = true
			if PHONE then
				local statsLimit = Instance.new("UITextSizeConstraint")
				statsLimit.MaxTextSize = SMALL_TEXT
				statsLimit.Parent = stats
			end
		end
		-- The odds shown are the odds rolled: with this player's luck from the cow's wheel applied (GAME_DESIGN §40.7),
		-- and a note beside the price while they have any. (Luck counts when the crate is OPENED.)
		local luckNote = UIStyle.text(info, "Luck", UDim2.fromOffset(if PHONE then 480 else 220, if PHONE then 98 else 86), UDim2.fromOffset(if PHONE then 346 else 196, if PHONE then 30 else 22), SMALL_TEXT, C.yellow, UIStyle.heading())
		luckNote.TextXAlignment = Enum.TextXAlignment.Right
		local function showOdds()
			local luck = LuckConfig.ofPlayer(player, workspace:GetServerTimeNow())
			local real = LuckConfig.rarityOdds(GearStatsConfig.Rarities, luck)
			for index, rarity in ipairs(GearStatsConfig.Rarities) do
				local label = info:FindFirstChild("Odds_" .. rarity.id)
				if label and label:IsA("TextLabel") then
					label.Text = LuckConfig.percentText(real[index])
				end
			end
			luckNote.Text = if luck ~= 1 then "YOUR LUCK: " .. LuckConfig.multiplierText(luck) else ""
		end
		showOdds()
		player:GetAttributeChangedSignal(LuckConfig.MultiplierAttribute):Connect(showOdds)
		player:GetAttributeChangedSignal(LuckConfig.EndsAtAttribute):Connect(showOdds)
		holder:GetPropertyChangedSignal("Visible"):Connect(showOdds)
		local helps = UIStyle.text(info, "Helps", UDim2.fromOffset(14, if PHONE then 342 else 256), UDim2.new(1, -28, 0, if PHONE then 32 else 24), SMALL_TEXT, C.white)
		local buyButton: TextButton
		local confirmUntil = 0
		local function drawBuy()
			if freeCrates > 0 then
				buyButton.Text = string.format("CLAIM FREE CRATE (%d LEFT)", freeCrates)
				buyButton.BackgroundColor3, buyButton.TextColor3 = Color3.fromRGB(110, 225, 90), C.ink
				return
			end
			if os.clock() < confirmUntil then
				buyButton.Text = "CONFIRM " .. CoinConfig.format(selected.price) .. "?"
				buyButton.BackgroundColor3, buyButton.TextColor3 = C.white, C.ink
			else
				local afford = coins >= selected.price
				buyButton.Text = "BUY CRATE"
				buyButton.BackgroundColor3, buyButton.TextColor3 = if afford then C.yellow else C.empty, if afford then C.ink else C.muted
			end
		end
		buyButton = Instance.new("TextButton")
		buyButton.Name = "Buy"
		buyButton:SetAttribute("PadFirst", true) -- (a controller starts on it: UI/GamepadMenus)
		buyButton.Position = UDim2.new(0, 14, 1, if PHONE then -66 else -52)
		buyButton.Size = UDim2.new(1, -28, 0, if PHONE then 54 else 40)
		buyButton.BorderSizePixel = 0
		buyButton.FontFace = UIStyle.heading()
		buyButton.TextSize = if PHONE then 30 else SIZES.body
		buyButton.Parent = info

		-- The right: the crate itself, in this crate's colour, and where it goes.
		local show = UIStyle.frame(panel, "Crate", UDim2.new(0, INFO_W + 16, 0, 4), UDim2.new(1, -INFO_W - 26, 1, -8), C.navyDeep)
		show.BackgroundTransparency = 0.5
		local showEdge = UIStyle.stroke(show, C.white, 2, 0.4)
		local glow = Instance.new("Frame")
		glow.Name = "Glow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.46)
		glow.Size = UDim2.fromScale(0.78, 0.5)
		glow.BackgroundTransparency = 0.45
		glow.BorderSizePixel = 0
		glow.Parent = show
		local glowRound = Instance.new("UICorner")
		glowRound.CornerRadius = UDim.new(0.5, 0)
		glowRound.Parent = glow
		local picture = Instance.new("ImageLabel")
		picture.Name = "Picture"
		picture.BackgroundTransparency = 1
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.44)
		picture.Size = UDim2.fromScale(0.86, 0.66)
		picture.ScaleType = Enum.ScaleType.Fit
		picture.Image = CRATE_PICTURE
		picture.Parent = show
		local crateName = UIStyle.text(show, "Name", UDim2.new(0, 14, 1, -84), UDim2.new(1, -28, 0, 32), SIZES.heading, C.white, UIStyle.heading())
		crateName.TextXAlignment = Enum.TextXAlignment.Center
		local where = UIStyle.text(show, "Where", UDim2.new(0, 14, 1, -48), UDim2.new(1, -28, 0, if PHONE then 32 else 24), SMALL_TEXT, C.muted)
		where.Text = "Goes to your INVENTORY. Open it there."
		where.TextXAlignment = Enum.TextXAlignment.Center

		-- Every piece with its chance, before any coins are spent (premium's coins come with Robux: Roblox's rule).
		local inside = Instance.new("TextButton")
		inside.Name = "Inside"
		inside.AnchorPoint = Vector2.new(0.5, 0)
		inside.Position = UDim2.new(0.5, 0, 0, 12)
		inside.Size = UDim2.new(1, -60, 0, 40)
		inside.BackgroundColor3 = C.navy
		inside.BorderSizePixel = 0
		inside.FontFace = UIStyle.heading()
		inside.TextSize = ROW_TEXT
		inside.TextColor3 = C.white
		inside.Text = "WHAT'S INSIDE"
		inside.Parent = show
		UIStyle.stroke(inside, C.yellow, 2, 0)
		inside.Activated:Connect(function()
			CrateInside.showGear(selected)
		end)
		holder:GetPropertyChangedSignal("Visible"):Connect(function()
			if not holder.Visible then
				CrateInside.hide()
			end
		end)

		local busy = false

		-- Choosing a crate: one button each, the chosen one in yellow.
		local crateButtons: { [string]: TextButton } = {}
		local function drawCrate()
			title.Text = selected.name
			price.Text = CoinConfig.format(selected.price)
			helps.Text = "HELPS " .. GearStats.liftsText(selected.slot)
			crateName.Text = selected.name
			glow.BackgroundColor3 = selected.colour
			showEdge.Color = selected.colour:Lerp(Color3.new(1, 1, 1), 0.35)
			for id, button in pairs(crateButtons) do
				local chosen = id == selected.id
				button.BackgroundColor3 = if chosen then C.yellow else C.navy
				button.TextColor3 = if chosen then C.ink else C.white
			end
			UIMotion.pop(picture, 0, 0.85)
		end
		local crateCount = #GearStatsConfig.Crates
		for index, crate in ipairs(GearStatsConfig.Crates) do
			local button = Instance.new("TextButton")
			button.Name = "Crate_" .. crate.id
			button.Position = UDim2.new((index - 1) / crateCount, 14 - 28 * (index - 1) / crateCount, 0, 10)
			button.Size = UDim2.new(1 / crateCount, -28 / crateCount - 4, 0, if PHONE then 46 else 34)
			button.BorderSizePixel = 0
			button.FontFace = UIStyle.heading()
			button.TextSize = SMALL_TEXT
			button.Text = crate.button
			button.Parent = info
			UIStyle.stroke(button, C.yellow, 1, 0.4)
			button.Activated:Connect(function()
				if busy then
					return
				end
				selected = crate
				confirmUntil = 0
				drawCrate()
				drawBuy()
			end)
			crateButtons[crate.id] = button
		end
		drawCrate()

		buyButton.Activated:Connect(function()
			if busy then
				return
			end
			-- A free rank crate is claimed at once (nothing to confirm: no coins are spent).
			local free = freeCrates > 0
			if not free and os.clock() >= confirmUntil then
				confirmUntil = os.clock() + CONFIRM_SECONDS
				drawBuy()
				task.delay(CONFIRM_SECONDS + 0.05, drawBuy)
				return
			end
			confirmUntil = 0
			busy = true
			status.TextColor3, status.Text = C.muted, "Buying..."
			buyButton.Text = "..."
			local crate = selected
			local ok, done, message, view = pcall(function()
				if free then
					local answer = rankRemotes.openFreeCrate:InvokeServer(crate.id)
					if typeof(answer) ~= "table" then
						return false, "That crate couldn't be claimed. Try again.", nil
					end
					local rankView = answer.view
					freeCrates = if typeof(rankView) == "table" and typeof(rankView.freeCrates) == "number"
						then rankView.freeCrates else math.max(0, freeCrates - 1)
					-- (the RANKS tab's red dot follows)
					RankMoment.refresh()
					return answer.ok == true, answer.message, nil
				end
				return remotes.crate:InvokeServer(crate.id)
			end)
			if ok then
				apply(view)
				status.TextColor3 = if done then C.yellow else C.red
				status.Text = if typeof(message) == "string" then message else ""
				if done then
					-- the crate drops toward the INVENTORY button
					UIMotion.pop(picture, 0, 1.2)
					UIMotion.sparkle(show, UDim2.fromScale(0.5, 0.4), 5, selected.colour:Lerp(Color3.new(1, 1, 1), 0.4))
				end
			else
				status.TextColor3, status.Text = C.red, "The shop didn't answer. Try again."
			end
			busy = false
			drawBuy()
		end)
		onCoinsChanged = drawBuy
		drawBuy()
	end

	local function build()
		if built then
			return
		end
		built = true
		buildCrates()
	end

	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)
	-- (the UI overhaul, user 2026-11-29: one style, a personality per screen) the Shop is a shop front with an awning;
	-- its picture is the gear crate (the battle pass's uploaded render)
	if PHONE then
		UIPhone.sides(gui, holder)
	end
	UIScreen.adopt(gui, holder, { title = "SHOP", accent = C.yellow, icon = CRATE_PICTURE, personality = "store",
		sound = "BarRack",
		-- (no faint crate behind: the right half shows the crate itself now) and the slash lines in the top-left and
		-- bottom-right corners (top right is the coin count, bottom left the hint line)
		picture = false, corners = "topLeft" })

	local openedAt: Vector3? = nil
	local function readFreeCrates()
		local ok, view = pcall(function()
			return rankRemotes.get:InvokeServer()
		end)
		if ok and typeof(view) == "table" and typeof(view.freeCrates) == "number" then
			freeCrates = view.freeCrates
		end
	end
	local function open()
		build()
		readFreeCrates()
		holder.Visible = true
		status.TextColor3, status.Text = C.muted, if freeCrates > 0
			then string.format("You have %d free crate%s from ranking up! Pick one and claim it.", freeCrates,
				if freeCrates == 1 then "" else "s")
			else "Gear comes from crates. Buy one, then open it in your INVENTORY."
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		openedAt = if rootPart and rootPart:IsA("BasePart") then rootPart.Position else nil
		local ok, view = pcall(function()
			return remotes.get:InvokeServer()
		end)
		if ok then
			apply(view)
		end
	end
	remotes.open.OnClientEvent:Connect(function()
		task.spawn(open)
	end)
	-- From the RANKS menu: the same shop, anywhere (walking does not close it), to open free crates.
	openForFree = function()
		open()
		openedAt = nil
	end

	-- Walking away from the counter closes the menu.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if holder.Visible and openedAt then
				local character = player.Character
				local rootPart = character and character:FindFirstChild("HumanoidRootPart")
				if rootPart == nil or not rootPart:IsA("BasePart")
					or (rootPart.Position - (openedAt :: Vector3)).Magnitude > CLOSE_DISTANCE then
					holder.Visible = false
				end
			end
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return ShopMenu
