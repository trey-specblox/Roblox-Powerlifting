--!strict
--[[
	AdminPanel
	Client / UI

	The admin panel on an admin's screen (user 2026-11-06). The server says on joining whether
	this player is an admin; for anyone else nothing is built. It only asks: the server checks
	the account on every press (AdminService), so this code being on every player's device
	gives nobody anything.

		an ADMIN tab on the left edge, above MEETS, usable by touch
		GO TO A PERSON and SETS AND MOVES pages (user 2026-12-24): client AdminSetsPages
		MY TOOLS page (the admin's own account):
			GIVE COINS      +1,000  +10,000  +100,000
			CRATES GIVE     NORMAL ODDS, or one rarity every time
			GIVE A SUIT     each rare suit (no server-wide news)
			NEXT MEET DROPS the normal chance, or a chosen suit: a real drop at your next meet with a total
			START A MEET NOW each meet: starts it now with whoever signed up (user 2026-11-08)
			TEST A MEET'S END (user 2026-12-02): SKIP MY MEET TO THE END in 1st, 2nd, 3rd or off the podium (signed up,
			                or lifting: the coach scene and the ceremony play; nothing is saved), and in Studio EVERY
			                LIFT: PLAY IT / AUTO-PASS / AUTO-FAIL (StudioForcePhaseResult)
		DEV TOOLS page (user 2026-12-14: trailers, and "spawn stuff, fly around, anything I want" after release):
			FREE CAMERA     on / off (also Shift+F), HIDE UI, speed (client AdminFreecam: only this player's view)
		BUY TEST: everything sold for Robux, without Robux (AdminBuyPage)
		CINEMATIC: for videos (AdminFilmPage; M opens it from the free camera)
			FLY             on / off (also Shift+X), speed: the server sets the AdminFly attribute (client AdminFly obeys)
			SPAWN           a searchable list of the game's props: a copy where the middle of the screen points (server
			                AdminSpawner); UNDO LAST, CLEAR ALL
		BODY page (user 2026-12-16: "how do i check all builds can you build me a build selector, or a slider"): your
		                own muscle body shown as any WEIGHT CLASS (8 buttons) and TRAINED level (a slider, 0-100% in the
		                body's 5% steps, and quick picks); PREV / NEXT step through every class x 0/25/50/75/100%; MY OWN
		                BODY goes back. Only the look: nothing is saved (server LifterBodyService.setPreview)
		CELEBRATIONS tab: opens the celebration viewer (client CelebrationViewer, user 2026-11-11)
		PLAYER STATS page (user 2026-11-08: "fully control anyones stats"), any player in the server:
			< NAME >        pick the player
			a box per stat  (AdminConfig.StatFields) showing their value now: type a new one and press
			                Enter or tap away to set it; the server clamps it
			QUALIFY FOR STATE, REFILL DAILY LIMITS, SKIP COOLDOWNS (every wait at once, 2026-11-23), and coins for them

	PERFORMANCE: nothing for other players; a few buttons for the admin.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local AdminConfig = require(ConfigFolder:WaitForChild("AdminConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local EntranceConfig = require(ConfigFolder:WaitForChild("EntranceConfig"))
local CoachingConfig = require(ConfigFolder:WaitForChild("CoachingConfig"))
local BattlePassConfig = require(ConfigFolder:WaitForChild("BattlePassConfig"))
local AdminRemotes = require(Shared:WaitForChild("Admin"):WaitForChild("AdminRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local CelebrationViewer = require(script.Parent:WaitForChild("CelebrationViewer"))
local AdminSetsPages = require(script.Parent:WaitForChild("AdminSetsPages"))
local AdminFilmPage = require(script.Parent:WaitForChild("AdminFilmPage"))
local AdminBuyPage = require(script.Parent:WaitForChild("AdminBuyPage"))
local AdminFolder = script.Parent.Parent:WaitForChild("Admin")
local AdminFreecam = require(AdminFolder:WaitForChild("AdminFreecam"))
local AdminFly = require(AdminFolder:WaitForChild("AdminFly"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local AdminPanel = {}

-- (760 tall until 2026-11-24: too tall for a phone; the pages scroll instead)
local PANEL_WIDTH, PANEL_HEIGHT = 640, 640
-- On a phone the panel is lower and so drawn bigger (user 2026-12-24: tested on a phone; the pages scroll).
local PHONE_HEIGHT = 470
local PHONE_SCALE = 1.4
-- (and wider: a phone lies on its side, and the page buttons' words get room)
local PHONE_WIDTH = 900
-- The page buttons take two rows.
local TAB_ROW = 48
local MARGIN = 24
local GAP = 10
local BUTTON_HEIGHT = 50
-- Where each page's content starts, under the page buttons.
local PAGE_TOP = 104
-- The PLAYER STATS grid: a label over a box, three to a row.
local STATS_ROW_HEIGHT = 66
local LABEL_HEIGHT = 20
local BOX_HEIGHT = 38

local started = false

-- "53", "122.5".
local function numberText(value: number): string
	if math.floor(value) == value then
		return string.format("%d", value)
	end
	return string.format("%.1f", value)
end

function AdminPanel.start()
	if started then
		return
	end
	started = true
	local localPlayer = Players.LocalPlayer
	local remotes = AdminRemotes.waitForClient(ReplicatedStorage)
	local gotPanel, firstView = pcall(function()
		return remotes.get:InvokeServer()
	end)
	if not gotPanel or firstView == nil then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AdminPanel"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	UIStyle.fitToScreen(gui)

	local tab = Instance.new("TextButton")
	tab.Name = "Tab"
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.new(0, 0, 0.5, AdminConfig.TabOffsetY)
	tab.Size = UDim2.fromOffset(150, 44)
	tab.BackgroundColor3 = C.ink
	tab.BorderSizePixel = 0
	tab.Text = ""
	tab.Parent = gui
	UIStyle.stroke(tab, C.red, 2)
	local tabText = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), SIZES.body, C.white, UIStyle.heading())
	tabText.Text = "ADMIN"

	-- On a phone everything in the panel is drawn bigger, for thumbs: it sits in a clear frame that is what fitToScreen sizes.
	local room: Instance = gui
	if UIStyle.isTouchOnly() then
		local wrap = Instance.new("Frame")
		wrap.Name = "PhoneRoom"
		wrap.BackgroundTransparency = 1
		wrap.AnchorPoint = Vector2.new(0.5, 0.5)
		wrap.Position = UDim2.fromScale(0.5, 0.5)
		wrap.Size = UDim2.fromOffset(PHONE_WIDTH * PHONE_SCALE, (PHONE_HEIGHT + 40) * PHONE_SCALE)
		wrap.Parent = gui
		room = wrap
	end
	local holder, body = UIStyle.panel(room, "Panel", UDim2.fromScale(0.5, 0.5), if UIStyle.isTouchOnly() then UDim2.fromOffset(PHONE_WIDTH, PHONE_HEIGHT) else UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	if room ~= gui then
		local bigger = Instance.new("UIScale")
		bigger.Name = "PhoneScale"
		bigger.Scale = PHONE_SCALE
		bigger.Parent = holder
	end
	UIStyle.titleTag(holder, "Tag", "ADMIN", UDim2.fromOffset(-18, -30), UDim2.fromOffset(220, 52), nil, "star")

	UIStyle.coin(body, UDim2.new(1, -236, 0, 22), 26)
	local coinsText = UIStyle.text(body, "Coins", UDim2.new(1, -202, 0, 20), UDim2.fromOffset(186, 30), SIZES.heading, C.yellow, UIStyle.heading())
	coinsText.TextWrapped = false

	local status = UIStyle.text(body, "Status", UDim2.new(0, MARGIN, 1, -46), UDim2.new(1, -2 * MARGIN, 0, 36), SIZES.body, C.muted)
	status.TextYAlignment = Enum.TextYAlignment.Center

	-- Evenly spaced pieces along a row: `count` across, the `index`th, `height` tall (a button's by default).
	local function cell(index: number, count: number, y: number, height: number?): (UDim2, UDim2)
		local share = 1 / count
		local inner = 2 * MARGIN + GAP * (count - 1)
		return UDim2.new((index - 1) * share, MARGIN + (index - 1) * (GAP - inner * share), 0, y),
			UDim2.new(share, -inner * share, 0, height or BUTTON_HEIGHT)
	end

	-- A page SCROLLS (user 2026-11-24: on a phone the panel's bottom was cut off): pieces keep their positions from the
	-- body's top, a clipping strip under the page buttons shows them, and the page scrolls as far as its pieces go.
	local function page(name: string): ScrollingFrame
		local top = PAGE_TOP - 8
		local clip = Instance.new("Frame")
		clip.Name = name .. "Clip"
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Position = UDim2.fromOffset(0, top + TAB_ROW)
		clip.Size = UDim2.new(1, 0, 1, -top - TAB_ROW - 52)
		clip.Parent = body
		local frame = Instance.new("ScrollingFrame")
		frame.Name = name
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(0, -top)
		frame.Size = UDim2.new(1, 0, 1, top)
		frame.CanvasSize = UDim2.new()
		frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		frame.ScrollingDirection = Enum.ScrollingDirection.Y
		frame.ScrollBarThickness = 8
		frame.ScrollBarImageColor3 = C.yellow
		frame.Parent = clip
		return frame
	end
	local toolsPage = page("ToolsPage")
	local statsPage = page("StatsPage")
	local devPage = page("DevPage")
	local bodyPage = page("BodyPage")
	local goToPage = page("GoToPage")
	local setsPage = page("SetsPage")
	local filmPage = page("FilmPage")
	local buyPage = page("BuyPage")

	local rarityButtons: { [string]: TextButton } = {}
	-- START A MEET NOW: each meet's button, by its number, made when the meets list first arrives (a server just started may
	-- not have built its meets yet when the panel first asks).
	local meetButtons: { [number]: TextButton } = {}
	local makeMeetButtons: (meets: { { index: number, label: string, signedUp: number, running: boolean } }) -> ()
	local dropButtons: { [string]: TextButton } = {}
	-- EVERY LIFT (Studio only): PLAY IT / AUTO-PASS / AUTO-FAIL, by the forced result ("Pass", "Fail", or NORMAL).
	local forcedButtons: { [string]: TextButton } = {}
	-- TEST A MEET'S END, under the meet buttons (moved down when the meets list has more rows).
	local testSection: Frame
	local pageButtons: { [string]: TextButton } = {}
	local NORMAL = "Normal"
	-- DEV TOOLS: set by the page's code below, called with each answer from the server.
	local applyDev: (view: AdminRemotes.AdminView) -> () = function() end
	-- BODY: likewise.
	local applyBody: (view: AdminRemotes.AdminView) -> () = function() end
	-- CINEMATIC: the actors out now.
	local applyFilm: (names: { string }) -> () = function() end
	-- BUY TEST: what is theirs.
	local applyBuy: (owned: { [string]: boolean }) -> () = function() end

	local function highlight(buttons: { [string]: TextButton }, chosen: string)
		for id, button in pairs(buttons) do
			local isChosen = id == chosen
			button.BackgroundColor3 = if isChosen then C.yellow else C.navyDeep
			button.TextColor3 = if isChosen then C.ink else C.white
		end
	end

	-- The PLAYER STATS page's state: who is chosen, everyone here, and each box with the value it shows.
	local targetUserId = localPlayer.UserId
	local playerList: { { userId: number, name: string } } = {}
	local boxes: { [string]: TextBox } = {}
	local boxLabels: { [string]: TextLabel } = {}
	local shownValues: { [string]: number } = {}
	local pickerName: TextLabel
	local summary: TextLabel

	local function applyTarget(view: AdminRemotes.AdminView)
		playerList = view.players or {}
		local target = view.target
		if target == nil then
			pickerName.Text = "PLAYER LEFT, OR THEIR SAVE HASN'T LOADED"
			summary.Text = ""
			table.clear(shownValues)
			return
		end
		targetUserId = target.userId
		pickerName.Text = string.upper(target.name) .. (if target.userId == localPlayer.UserId then "  (YOU)" else "")
		summary.Text = string.format("%s CLASS  ·  LADDER %s/%d  ·  %s  ·  %s COINS", target.classKey,
			numberText(target.values.Ladder or 0), target.ladderTarget, if target.qualified then "STATE: QUALIFIED" else "STATE: NOT YET",
			CoinConfig.format(target.coins))
		summary.TextColor3 = if target.qualified then C.yellow else C.white
		for _, field in ipairs(AdminConfig.StatFields) do
			local value = target.values[field.id] or 0
			shownValues[field.id] = value
			local box = boxes[field.id]
			if box and not box:IsFocused() then
				box.Text = numberText(value)
			end
			local label = boxLabels[field.id]
			local curved = target.effective[field.id]
			if label then
				label.Text = if curved then string.format("%s  (%d)", field.label, math.floor(curved + 0.5)) else field.label
			end
		end
	end

	local function apply(view: AdminRemotes.AdminView?)
		if view == nil then
			return
		end
		coinsText.Text = string.format("%s %s", CoinConfig.format(view.coins), CoinConfig.Name)
		highlight(rarityButtons, view.crateRarity or NORMAL)
		highlight(dropButtons, view.forcedDrop or NORMAL)
		highlight(forcedButtons, view.forcedLiftResult or NORMAL)
		if next(meetButtons) == nil then
			makeMeetButtons(view.meets or {})
		end
		for _, meet in ipairs(view.meets or {}) do
			local button = meetButtons[meet.index]
			if button then
				button.Text = if meet.running then meet.label .. ": ON" else string.format("%s (%d)", meet.label, meet.signedUp)
			end
		end
		applyTarget(view)
		applyDev(view)
		applyBody(view)
		applyFilm(view.film or {})
		applyBuy(view.bought or {})
	end

	local busy = false
	-- `watch`: something to see in the world, so the panel steps aside once it is done.
	local function ask(action: string, value: any, watch: boolean?)
		if busy then
			return
		end
		busy = true
		status.TextColor3, status.Text = C.muted, if action == "FilmState" then "Getting the lifters ready, up to a minute..." else "..."
		local ok, done, message, view = pcall(function()
			return remotes.action:InvokeServer(action, value)
		end)
		busy = false
		if ok then
			status.TextColor3 = if done then C.yellow else C.red
			status.Text = if typeof(message) == "string" then message else ""
			apply(view)
			if done and watch then
				holder.Visible = false
				AdminFreecam.takeMouse()
				-- (the camera behind them, looking where they were turned)
				task.delay(0.1, function()
					local camera, character = Workspace.CurrentCamera, localPlayer.Character
					if camera and character and camera.CameraType == Enum.CameraType.Custom then
						local at = character:GetPivot()
						camera.CFrame = CFrame.lookAt(at.Position - at.LookVector * 11 + Vector3.new(0, 5, 0), at.Position + Vector3.new(0, 1.5, 0))
					end
				end)
			end
		else
			status.TextColor3, status.Text = C.red, "The server didn't answer."
		end
	end

	-- Asks again for the chosen player's stats.
	local function refresh()
		local ok, view = pcall(function()
			return remotes.get:InvokeServer(targetUserId)
		end)
		if ok then
			apply(view)
		end
	end

	local function showPage(name: string)
		toolsPage.Visible = name == "Tools"
		statsPage.Visible = name == "Stats"
		devPage.Visible = name == "Dev"
		bodyPage.Visible = name == "Body"
		goToPage.Visible = name == "GoTo"
		setsPage.Visible = name == "Sets"
		filmPage.Visible = name == "Film"
		buyPage.Visible = name == "Buy"
		highlight(pageButtons, name)
		status.Text = ""
	end
	do
		local position, size = cell(1, 5, 52 + TAB_ROW, 42)
		pageButtons.Tools = UIStyle.button(body, "ToolsPageButton", "MY TOOLS", position, size, "outline", function()
			showPage("Tools")
		end)
		position, size = cell(2, 5, 52 + TAB_ROW, 42)
		pageButtons.Stats = UIStyle.button(body, "StatsPageButton", "PLAYER STATS", position, size, "outline", function()
			showPage("Stats")
			refresh()
		end)
		position, size = cell(3, 5, 52 + TAB_ROW, 42)
		pageButtons.Dev = UIStyle.button(body, "DevPageButton", "DEV TOOLS", position, size, "outline", function()
			showPage("Dev")
		end)
		position, size = cell(4, 5, 52 + TAB_ROW, 42)
		pageButtons.Body = UIStyle.button(body, "BodyPageButton", "BODY", position, size, "outline", function()
			showPage("Body")
			refresh()
		end)
		-- CELEBRATIONS (user 2026-11-11): the celebration viewer, over the panel (which steps aside).
		position, size = cell(5, 5, 52 + TAB_ROW, 42)
		UIStyle.button(body, "CelebrationsButton", "CELEBRATIONS", position, size, "outline", function()
			holder.Visible = false
			CelebrationViewer.open()
		end)
		-- GO TO and SETS (user 2026-12-24): on their own row, first.
		local first = 4
		position, size = cell(1, first, 52, 42)
		pageButtons.GoTo = UIStyle.button(body, "GoToPageButton", "GO TO", position, size, "outline", function()
			showPage("GoTo")
		end)
		position, size = cell(2, first, 52, 42)
		pageButtons.Sets = UIStyle.button(body, "SetsPageButton", "SETS AND MOVES", position, size, "outline", function()
			showPage("Sets")
		end)
		-- CINEMATIC (user 2026-12-29).
		position, size = cell(3, first, 52, 42)
		pageButtons.Film = UIStyle.button(body, "FilmPageButton", "CINEMATIC", position, size, "outline", function()
			showPage("Film")
			refresh()
		end)
		-- BUY TEST (user 2026-12-30), in the live game too.
		position, size = cell(4, first, 52, 42)
		pageButtons.Buy = UIStyle.button(body, "BuyPageButton", "BUY TEST", position, size, "outline", function()
			showPage("Buy")
			refresh()
		end)
	end
	AdminSetsPages.goTo(goToPage, PAGE_TOP, cell, ask)
	AdminSetsPages.sets(setsPage, PAGE_TOP, cell, ask)
	applyFilm = AdminFilmPage.build(filmPage, PAGE_TOP, cell, ask)
	applyBuy = AdminBuyPage.build(buyPage, PAGE_TOP, cell, ask)

	-- ------------------------------------------------------------ MY TOOLS
	local note = UIStyle.text(toolsPage, "Note", UDim2.fromOffset(MARGIN, PAGE_TOP), UDim2.new(1, -2 * MARGIN, 0, 24), SIZES.small, C.muted)
	note.Text = "Only your account can use this. What you give yourself is saved. Your stats are not: they start new every time you join."

	local coinsTitle = UIStyle.text(toolsPage, "CoinsTitle", UDim2.fromOffset(MARGIN, 138), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	coinsTitle.Text = "GIVE COINS"
	for index, coinButton in ipairs(AdminConfig.CoinButtons) do
		local position, size = cell(index, #AdminConfig.CoinButtons, 168)
		UIStyle.button(toolsPage, coinButton.id, coinButton.label, position, size, "outline", function()
			ask("Coins", coinButton.id)
		end)
	end

	local cratesTitle = UIStyle.text(toolsPage, "CratesTitle", UDim2.fromOffset(MARGIN, 224), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	cratesTitle.Text = "YOUR CRATES GIVE"
	local choices: { string } = { NORMAL }
	for _, rarity in ipairs(GearStatsConfig.Rarities) do
		table.insert(choices, rarity.id)
	end
	for index, id in ipairs(choices) do
		-- Three to a row.
		local column = (index - 1) % 3 + 1
		local row = math.floor((index - 1) / 3)
		local position, size = cell(column, 3, 254 + row * (BUTTON_HEIGHT + GAP))
		local text = if id == NORMAL then "NORMAL ODDS" else string.upper(id)
		rarityButtons[id] = UIStyle.button(toolsPage, "Rarity_" .. id, text, position, size, "outline", function()
			ask("CrateRarity", if id == NORMAL then nil else id)
		end)
	end

	local suitsTitle = UIStyle.text(toolsPage, "SuitsTitle", UDim2.fromOffset(MARGIN, 370), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	suitsTitle.Text = "GIVE A SUIT"
	for index, suit in ipairs(GearStatsConfig.Suits) do
		local position, size = cell(index, #GearStatsConfig.Suits, 400)
		UIStyle.button(toolsPage, "Suit_" .. suit.id, suit.name, position, size, "outline", function()
			ask("GiveSuit", suit.id)
		end)
	end

	UIStyle.button(toolsPage, "ResetTests", "RESET SUIT TESTS", UDim2.new(1, -MARGIN - 230, 0, 368), UDim2.fromOffset(230, 28), "outline", function()
		ask("ResetSuitTests", nil)
	end)

	local dropsTitle = UIStyle.text(toolsPage, "DropsTitle", UDim2.fromOffset(MARGIN, 456), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	dropsTitle.Text = "YOUR NEXT MEET DROPS"
	local drops: { { id: string, text: string } } = { { id = NORMAL, text = "NORMAL" } }
	for _, suit in ipairs(GearStatsConfig.Suits) do
		table.insert(drops, { id = suit.id, text = suit.name })
	end
	for index, drop in ipairs(drops) do
		local position, size = cell(index, #drops, 486)
		dropButtons[drop.id] = UIStyle.button(toolsPage, "Drop_" .. drop.id, drop.text, position, size, "outline", function()
			ask("ForceDrop", if drop.id == NORMAL then nil else drop.id)
		end)
	end

	local meetsTitle = UIStyle.text(toolsPage, "MeetsTitle", UDim2.fromOffset(MARGIN, 548), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	meetsTitle.Text = "START A MEET NOW  (SIGNED UP)"
	-- Nationals (GAME_DESIGN §39): starts the next one soon, for everyone signed up in every server.
	UIStyle.button(toolsPage, "StartNationals", "START NATIONALS NOW", UDim2.new(1, -MARGIN - 230, 0, 546),
		UDim2.fromOffset(230, 28), "outline", function()
			ask("StartNationals", nil)
		end)
	-- STUDIO ONLY: the lift-off's judge (the tie cinematic) without tying a whole meet: signs you up, starts Nationals
	-- and plays it right after the weigh-in.
	if RunService:IsStudio() then
		-- (the title shortened to make room for it)
		meetsTitle.Text = "START A MEET NOW"
		UIStyle.button(toolsPage, "TestLiftOff", "TEST LIFT-OFF SCENE", UDim2.new(1, -MARGIN - 230 - 6 - 172, 0, 546),
			UDim2.fromOffset(172, 28), "outline", function()
				ask("TestLiftOff", nil)
			end)
	end
	makeMeetButtons = function(meets)
		for index, meet in ipairs(meets) do
			-- Three to a row.
			local column = (index - 1) % 3 + 1
			local row = math.floor((index - 1) / 3)
			local position, size = cell(column, 3, 578 + row * (BUTTON_HEIGHT + GAP))
			meetButtons[meet.index] = UIStyle.button(toolsPage, "StartMeet_" .. meet.index, meet.label, position, size, "outline", function()
				ask("StartMeet", meet.index)
			end)
		end
		testSection.Position = UDim2.fromOffset(0, 578 + math.max(2, math.ceil(#meets / 3)) * (BUTTON_HEIGHT + GAP) + 6)
	end

	-- TEST A MEET'S END (user 2026-12-02: "a skip button all the way to the cutscene"): signed up for a meet, or lifting in
	-- one, the meet ends now with you in that place and its real end plays (AdminService SkipMeetToEnd). Saves nothing.
	testSection = Instance.new("Frame")
	testSection.Name = "TestSection"
	testSection.BackgroundTransparency = 1
	testSection.Position = UDim2.fromOffset(0, 578 + 2 * (BUTTON_HEIGHT + GAP) + 6)
	testSection.Parent = toolsPage
	local testTitle = UIStyle.text(testSection, "TestTitle", UDim2.fromOffset(MARGIN, 0), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body,
		C.white, UIStyle.heading())
	testTitle.Text = "SKIP MY MEET TO THE END  (SAVES NOTHING)"
	local places = { { 1, "1ST PLACE" }, { 2, "2ND PLACE" }, { 3, "3RD PLACE" }, { 4, "OFF PODIUM" } }
	for index, entry in ipairs(places) do
		local position, size = cell(index, #places, 30)
		UIStyle.button(testSection, "SkipToEnd_" .. entry[1], entry[2], position, size, "outline", function()
			ask("SkipMeetToEnd", entry[1])
		end)
	end
	-- LIFT ALONE (user 2026-12-30).
	local aloneTitle = UIStyle.text(testSection, "AloneTitle", UDim2.fromOffset(MARGIN, 92), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body,
		C.white, UIStyle.heading())
	aloneTitle.Text = "LIFT ALONE NOW  (NO QUALIFYING)"
	for index, entry in ipairs({ { "State", "STATE, JUST ME" }, { "Nationals", "NATIONALS, JUST ME" } }) do
		local position, size = cell(index, 2, 122)
		UIStyle.button(testSection, "Alone_" .. entry[1], entry[2], position, size, "outline", function()
			ask("StartAlone", entry[1])
		end)
	end
	local sectionHeight = 122 + BUTTON_HEIGHT + 16
	-- STUDIO ONLY: every lift's minigame result forced (the minigames are still played), or played for real.
	if RunService:IsStudio() then
		local liftTitle = UIStyle.text(testSection, "LiftTitle", UDim2.fromOffset(MARGIN, 184), UDim2.new(1, -2 * MARGIN, 0, 28),
			SIZES.body, C.white, UIStyle.heading())
		liftTitle.Text = "EVERY LIFT  (STUDIO)"
		local choices = { { NORMAL, "PLAY IT" }, { "Pass", "AUTO-PASS" }, { "Fail", "AUTO-FAIL" } }
		for index, entry in ipairs(choices) do
			local position, size = cell(index, #choices, 214)
			forcedButtons[entry[1]] = UIStyle.button(testSection, "Lifts_" .. entry[1], entry[2], position, size, "outline", function()
				ask("ForceLiftResult", if entry[1] == NORMAL then nil else entry[1])
			end)
		end
		sectionHeight = 214 + BUTTON_HEIGHT + 16
	end
	testSection.Size = UDim2.new(1, 0, 0, sectionHeight)

	-- ------------------------------------------------------------ PLAYER STATS
	-- The picker: < NAME >, through everyone in the server.
	local function step(by: number)
		if #playerList == 0 then
			return
		end
		local at = 1
		for index, entry in ipairs(playerList) do
			if entry.userId == targetUserId then
				at = index
			end
		end
		targetUserId = playerList[(at - 1 + by) % #playerList + 1].userId
		status.Text = ""
		refresh()
	end
	UIStyle.button(statsPage, "Previous", "<", UDim2.fromOffset(MARGIN, PAGE_TOP), UDim2.fromOffset(56, 44), "outline", function()
		step(-1)
	end)
	UIStyle.button(statsPage, "Next", ">", UDim2.new(1, -MARGIN - 56, 0, PAGE_TOP), UDim2.fromOffset(56, 44), "outline", function()
		step(1)
	end)
	pickerName = UIStyle.text(statsPage, "Name", UDim2.fromOffset(MARGIN + 66, PAGE_TOP + 6), UDim2.new(1, -2 * MARGIN - 132, 0, 32),
		SIZES.heading, C.white, UIStyle.heading(), Enum.TextXAlignment.Center)
	pickerName.TextWrapped = false
	pickerName.TextScaled = true
	summary = UIStyle.text(statsPage, "Summary", UDim2.fromOffset(MARGIN, PAGE_TOP + 52), UDim2.new(1, -2 * MARGIN, 0, 24), SIZES.small,
		C.white, UIStyle.font(Enum.FontWeight.Bold), Enum.TextXAlignment.Center)

	-- The grid: rows of three, each a label over a box, with the page's buttons in the gaps.
	local gridTop = PAGE_TOP + 88
	local slot = 0
	local function nextCell(): (UDim2, UDim2, number)
		slot += 1
		local column = (slot - 1) % 3 + 1
		local y = gridTop + math.floor((slot - 1) / 3) * STATS_ROW_HEIGHT
		local position, size = cell(column, 3, y, LABEL_HEIGHT + 4 + BOX_HEIGHT)
		return position, size, y
	end
	local function statBox(field: AdminConfig.StatField)
		local position, size = nextCell()
		local frame = Instance.new("Frame")
		frame.Name = "Stat_" .. field.id
		frame.BackgroundTransparency = 1
		frame.Position = position
		frame.Size = size
		frame.Parent = statsPage
		local label = UIStyle.text(frame, "Label", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, LABEL_HEIGHT), SIZES.small, C.muted,
			UIStyle.font(Enum.FontWeight.Bold))
		label.TextWrapped = false
		label.Text = field.label
		boxLabels[field.id] = label
		local box = Instance.new("TextBox")
		box.Name = "Box"
		box.Position = UDim2.fromOffset(0, LABEL_HEIGHT + 4)
		box.Size = UDim2.new(1, 0, 0, BOX_HEIGHT)
		box.BackgroundColor3 = C.navyDeep
		box.BorderSizePixel = 0
		box.TextColor3 = C.white
		box.FontFace = UIStyle.heading()
		box.TextSize = SIZES.body
		box.ClearTextOnFocus = false
		box.Text = ""
		box.Parent = frame
		UIStyle.stroke(box, C.white, 1, 0.3)
		boxes[field.id] = box
		-- Enter, or tapping away on a phone: send it if it changed.
		box.FocusLost:Connect(function()
			local typed = tonumber(box.Text)
			local was = shownValues[field.id]
			if typed == nil or was == nil or math.abs(typed - was) < 1e-9 then
				box.Text = if was then numberText(was) else ""
				return
			end
			ask("SetStat", { userId = targetUserId, id = field.id, value = typed })
		end)
	end
	local function pageButton(name: string, text: string, onClick: () -> ())
		local position, size = nextCell()
		UIStyle.button(statsPage, name, text, position + UDim2.fromOffset(0, LABEL_HEIGHT + 4), UDim2.new(size.X.Scale, size.X.Offset, 0, BOX_HEIGHT),
			"primary", onClick)
	end
	for index, field in ipairs(AdminConfig.StatFields) do
		statBox(field)
		-- After bodyweight and ladder points: the one-tap State qualification.
		if index == 2 then
			pageButton("Qualify", "QUALIFY FOR STATE", function()
				ask("QualifyState", { userId = targetUserId })
			end)
		end
	end
	pageButton("Refill", "REFILL DAILY", function()
		ask("RefillDaily", { userId = targetUserId })
	end)
	-- Every wait at once (user 2026-11-23): cooking, training, meet allowance, the cow's spin and tries, quests, suit
	-- tests, the Mock Meet (AdminService SkipCooldowns). New cooldowns add themselves there.
	pageButton("SkipCooldowns", "SKIP COOLDOWNS", function()
		ask("SkipCooldowns", { userId = targetUserId })
	end)
	-- A new player's first day again (GAME_DESIGN §52), for testing it.
	pageButton("ReplayTutorial", "REPLAY TUTORIAL", function()
		ask("ReplayTutorial", { userId = targetUserId })
	end)
	-- The rare strongman on the beach now (GAME_DESIGN §45), for testing his shop.
	pageButton("SpawnStrongman", "SPAWN STRONGMAN", function()
		ask("SpawnStrongman", nil)
	end)
	-- The next rank (GAME_DESIGN §41), as if a meet had just given it.
	pageButton("RankUp", "RANK UP", function()
		ask("RankUp", { userId = targetUserId })
	end)
	-- Back to Unranked, to test the whole ladder again (titles and coins stay).
	pageButton("ResetRank", "RESET RANK", function()
		ask("ResetRank", { userId = targetUserId })
	end)
	-- (2026-12-11, user: "how do i activate sumo") Coach Sumo's bond to the level that unlocks the sumo deadlift
	-- (AdminService BondPoints); then pick it in Coach Sumo's talk screen, "Deadlift stance".
	pageButton("UnlockSumo", "UNLOCK SUMO", function()
		ask("BondPoints", { userId = targetUserId, coach = CoachingConfig.Sumo.Coach,
			points = CoachingConfig.Sumo.Level * CoachingConfig.Bond.PointsPerLevel })
	end)
	-- The battle pass (GAME_DESIGN §35.3), for testing: premium on or off, five more levels, back to level 0.
	if BattlePassConfig.open() then
		for _, button in ipairs({ { "Premium", "PASS PREMIUM ON/OFF" }, { "Levels", "PASS +5 LEVELS" }, { "Reset", "PASS RESET" } }) do
			pageButton("Pass" .. button[1], button[2], function()
				ask("BattlePass", { userId = targetUserId, what = button[1] })
			end)
		end
	end
	-- Their coins, on a row of their own.
	local coinsY = gridTop + math.ceil(slot / 3) * STATS_ROW_HEIGHT + 4
	for index, coinButton in ipairs(AdminConfig.CoinButtons) do
		local position, size = cell(index, #AdminConfig.CoinButtons, coinsY, 44)
		UIStyle.button(statsPage, "GiveTo_" .. coinButton.id, coinButton.label .. " COINS", position, size, "outline", function()
			ask("GiveCoinsTo", { userId = targetUserId, id = coinButton.id })
		end)
	end
	-- Their entrance at meets (§36.4): gives it and puts it on. Only the panel hands them out until crates do.
	local entranceY = coinsY + 44 + GAP
	local entranceTitle = UIStyle.text(statsPage, "EntranceTitle", UDim2.fromOffset(MARGIN, entranceY), UDim2.new(1, -2 * MARGIN, 0, 22),
		SIZES.small, C.muted, UIStyle.font(Enum.FontWeight.Bold))
	entranceTitle.Text = "MEET ENTRANCE (GIVES IT AND PUTS IT ON)"
	-- Two rows of five (ten walk-outs since 2026-11-11).
	local perRow = math.ceil(#EntranceConfig.Order / 2)
	for index, id in ipairs(EntranceConfig.Order) do
		local row = math.floor((index - 1) / perRow)
		local position, size = cell((index - 1) % perRow + 1, perRow, entranceY + 26 + row * 42, 36)
		UIStyle.button(statsPage, "Entrance_" .. id, EntranceConfig.Entrances[id].name, position, size, "outline", function()
			ask("GiveEntrance", { userId = targetUserId, id = id })
		end)
	end
	-- Medals and trophies (GAME_DESIGN §42), as a meet podium gives them (AdminService GiveAward): a row of medals, a row of
	-- trophies. Each tap adds one more to the count.
	local awardY = entranceY + 26 + math.ceil(#EntranceConfig.Order / perRow) * 42 + GAP
	local awardTitle = UIStyle.text(statsPage, "AwardTitle", UDim2.fromOffset(MARGIN, awardY), UDim2.new(1, -2 * MARGIN, 0, 22),
		SIZES.small, C.muted, UIStyle.font(Enum.FontWeight.Bold))
	awardTitle.Text = "GIVE A MEDAL OR TROPHY (ADDS ONE TO THE COUNT)"
	local awards = {
		{ { "Medal", "Local", 1, "LOCAL GOLD" }, { "Medal", "Local", 2, "LOCAL SILVER" }, { "Medal", "Local", 3, "LOCAL BRONZE" } },
		{ { "Trophy", "Regional", 1, "REGIONAL 1ST" }, { "Trophy", "State", 1, "STATE 1ST" }, { "Trophy", "Nationals", 1, "NATIONALS 1ST" } },
	}
	for row, list in ipairs(awards) do
		for index, award in ipairs(list) do
			local position, size = cell(index, #list, awardY + 26 + (row - 1) * 42, 36)
			UIStyle.button(statsPage, string.format("Award_%s_%s_%d", award[1], award[2], award[3]), award[4], position, size,
				"outline", function()
					ask("GiveAward", { userId = targetUserId, kind = award[1], level = award[2], place = award[3] })
				end)
		end
	end
	-- Coaches (GAME_DESIGN §40.5), for testing: each coach one step on (not paid -> paid -> trial 1 passed -> hired), and
	-- a reset. No coins are paid and no lifts are needed.
	local coachY = awardY + 26 + #awards * 42 + GAP
	local coachTitle = UIStyle.text(statsPage, "CoachTitle", UDim2.fromOffset(MARGIN, coachY), UDim2.new(1, -2 * MARGIN, 0, 22),
		SIZES.small, C.muted, UIStyle.font(Enum.FontWeight.Bold))
	coachTitle.Text = "COACHES: NEXT STEP (NOT PAID > PAID > TRIAL 1 PASSED > HIRED)"
	local coachButtons = { { "Squat", "SQUAT COACH" }, { "Bench", "BENCH COACH" }, { "Deadlift", "DEADLIFT COACH" }, { "Reset", "RESET" } }
	for index, entry in ipairs(coachButtons) do
		local position, size = cell(index, #coachButtons, coachY + 26, 36)
		UIStyle.button(statsPage, "Coach_" .. entry[1], entry[2], position, size, "outline", function()
			if entry[1] == "Reset" then
				ask("CoachReset", { userId = targetUserId })
			else
				ask("CoachStep", { userId = targetUserId, lift = entry[1] })
			end
		end)
	end
	-- Room under the last row so it scrolls fully into view (it sat on the bottom edge).
	local spacer = Instance.new("Frame")
	spacer.Name = "BottomSpace"
	spacer.BackgroundTransparency = 1
	spacer.Position = UDim2.fromOffset(0, coachY + 26 + 42)
	spacer.Size = UDim2.new(1, 0, 0, 16)
	spacer.Parent = statsPage


	-- ------------------------------------------------------------ DEV TOOLS
	-- (user 2026-12-14) Free camera and fly for trailers, and spawning the game's props. Pieces keep their places from the
	-- body's top, like the other pages.
	local devNote = UIStyle.text(devPage, "Note", UDim2.fromOffset(MARGIN, PAGE_TOP), UDim2.new(1, -2 * MARGIN, 0, 38), SIZES.small, C.muted)
	devNote.Text = "The camera is only on your screen. Flying and spawns are seen by everyone; spawns are never saved."
	devNote.TextWrapped = true

	-- A yes/no button: yellow when on.
	local function setToggle(button: TextButton, label: string, isOn: boolean)
		button.Text = label .. (if isOn then ": ON" else ": OFF")
		button.BackgroundColor3 = if isOn then C.yellow else C.navyDeep
		button.TextColor3 = if isOn then C.ink else C.white
	end

	local camTitle = UIStyle.text(devPage, "CamTitle", UDim2.fromOffset(MARGIN, 146), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	camTitle.Text = "FREE CAMERA  (SHIFT+F)"
	local camHelp = UIStyle.text(devPage, "CamHelp", UDim2.fromOffset(MARGIN, 174), UDim2.new(1, -2 * MARGIN, 0, 38), SIZES.small, C.muted)
	camHelp.Text = "WASD move, E/Q up/down, mouse look, wheel speed, Shift fast, Ctrl slow, -/= zoom, Z frees the mouse."
	camHelp.TextWrapped = true
	local position, size = cell(1, 2, 216)
	local camButton = UIStyle.button(devPage, "Freecam", "", position, size, "outline", function()
		holder.Visible = false
		AdminFreecam.toggle()
	end)
	position, size = cell(2, 2, 216)
	local hideButton: TextButton
	hideButton = UIStyle.button(devPage, "HideUi", "", position, size, "outline", function()
		AdminFreecam.setHideUi(not AdminFreecam.getHideUi())
		setToggle(hideButton, "HIDE ALL UI", AdminFreecam.getHideUi())
	end)
	setToggle(camButton, "FREE CAMERA", false)
	setToggle(hideButton, "HIDE ALL UI", false)
	AdminFreecam.onChanged(function(isOn)
		setToggle(camButton, "FREE CAMERA", isOn)
		setToggle(hideButton, "HIDE ALL UI", AdminFreecam.getHideUi())
	end)
	-- M while flying: the CINEMATIC page, and M again back to flying.
	AdminFreecam.setPanel(function(show)
		holder.Visible = show
		if show then
			showPage("Film")
			refresh()
		end
	end)
	local camSpeeds = { 0.25, 0.5, 1, 2, 4 }
	local camSpeedButtons: { [string]: TextButton } = {}
	for index, value in ipairs(camSpeeds) do
		position, size = cell(index, #camSpeeds, 276, 36)
		camSpeedButtons[tostring(value)] = UIStyle.button(devPage, "CamSpeed_" .. index, string.format("%gx", value), position, size,
			"outline", function()
				AdminFreecam.setSpeed(value)
				highlight(camSpeedButtons, tostring(value))
			end)
	end
	highlight(camSpeedButtons, tostring(AdminFreecam.getSpeed()))

	local flyTitle = UIStyle.text(devPage, "FlyTitle", UDim2.fromOffset(MARGIN, 326), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	flyTitle.Text = "FLY  (SHIFT+X)"
	local flyHelp = UIStyle.text(devPage, "FlyHelp", UDim2.fromOffset(MARGIN, 354), UDim2.new(1, -2 * MARGIN, 0, 38), SIZES.small, C.muted)
	flyHelp.Text = "WASD where the camera looks, E or Space up, Q or Ctrl down, Shift fast. Off: you fall and land."
	flyHelp.TextWrapped = true
	local flying = false
	position, size = cell(1, 2, 396)
	local flyButton = UIStyle.button(devPage, "Fly", "", position, size, "outline", function()
		ask("SetFly", not flying)
	end)
	setToggle(flyButton, "FLY", false)
	local flySpeeds = { 30, 60, 120, 250 }
	local flySpeedButtons: { [string]: TextButton } = {}
	for index, value in ipairs(flySpeeds) do
		-- Two to a row in the right half.
		local column = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local half = ((if UIStyle.isTouchOnly() then PHONE_WIDTH else PANEL_WIDTH) - 2 * MARGIN - GAP) / 2
		local chip = (half - GAP) / 2
		flySpeedButtons[tostring(value)] = UIStyle.button(devPage, "FlySpeed_" .. index, string.format("%d STUDS/S", value),
			UDim2.fromOffset(MARGIN + half + GAP + column * (chip + GAP), 396 + row * 27), UDim2.fromOffset(chip, 23), "outline", function()
				AdminFly.setSpeed(value)
				highlight(flySpeedButtons, tostring(value))
			end)
	end
	highlight(flySpeedButtons, tostring(AdminFly.getSpeed()))

	local spawnTitle = UIStyle.text(devPage, "SpawnTitle", UDim2.fromOffset(MARGIN, 462), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	spawnTitle.Text = "SPAWN  (WHERE THE MIDDLE OF YOUR SCREEN POINTS)"
	local search = Instance.new("TextBox")
	search.Name = "Search"
	position, size = cell(1, 3, 494, 40)
	search.Position = position
	search.Size = size
	search.BackgroundColor3 = C.navyDeep
	search.BorderSizePixel = 0
	search.TextColor3 = C.white
	search.PlaceholderText = "SEARCH..."
	search.PlaceholderColor3 = C.muted
	search.FontFace = UIStyle.font(Enum.FontWeight.Bold)
	search.TextSize = SIZES.small
	search.ClearTextOnFocus = false
	search.Text = ""
	search.Parent = devPage
	UIStyle.stroke(search, C.white, 1, 0.3)
	position, size = cell(2, 3, 494, 40)
	UIStyle.button(devPage, "UndoSpawn", "UNDO LAST", position, size, "outline", function()
		ask("UndoSpawn", nil)
	end)
	position, size = cell(3, 3, 494, 40)
	local clearButton = UIStyle.button(devPage, "ClearSpawned", "CLEAR ALL", position, size, "danger", function()
		ask("ClearSpawned", nil)
	end)

	-- The list, three to a row, filtered by the search box.
	local SPAWN_TOP = 546
	local SPAWN_ROW = 44
	local spawnButtons: { { button: TextButton, label: string } } = {}
	local spawnEmpty = UIStyle.text(devPage, "SpawnEmpty", UDim2.fromOffset(MARGIN, SPAWN_TOP), UDim2.new(1, -2 * MARGIN, 0, 24), SIZES.small, C.muted)
	spawnEmpty.Text = "No props loaded in this server yet."
	local spawnSpacer = Instance.new("Frame")
	spawnSpacer.Name = "BottomSpace"
	spawnSpacer.BackgroundTransparency = 1
	spawnSpacer.Size = UDim2.new(1, 0, 0, 16)
	spawnSpacer.Parent = devPage
	local function layoutSpawns()
		local words = string.lower(search.Text)
		local shown = 0
		for _, entry in ipairs(spawnButtons) do
			local match = words == "" or string.find(string.lower(entry.label), words, 1, true) ~= nil
			entry.button.Visible = match
			if match then
				shown += 1
				local p, sz = cell((shown - 1) % 3 + 1, 3, SPAWN_TOP + math.floor((shown - 1) / 3) * SPAWN_ROW, SPAWN_ROW - 8)
				entry.button.Position = p
				entry.button.Size = sz
			end
		end
		spawnEmpty.Visible = shown == 0
		if #spawnButtons > 0 then
			spawnEmpty.Text = "Nothing matches."
		end
		spawnSpacer.Position = UDim2.fromOffset(0, SPAWN_TOP + math.ceil(math.max(shown, 1) / 3) * SPAWN_ROW)
	end
	search:GetPropertyChangedSignal("Text"):Connect(layoutSpawns)
	local function makeSpawnButtons(list: { { id: string, label: string } })
		for _, item in ipairs(list) do
			local button = UIStyle.button(devPage, "Spawn_" .. item.id, item.label, UDim2.new(), UDim2.new(), "outline", function()
				local camera = Workspace.CurrentCamera
				if camera == nil then
					return
				end
				ask("Spawn", { id = item.id, origin = camera.CFrame.Position, direction = camera.CFrame.LookVector })
			end)
			table.insert(spawnButtons, { button = button, label = item.label })
		end
		layoutSpawns()
	end

	applyDev = function(view)
		flying = view.flying == true
		setToggle(flyButton, "FLY", flying)
		clearButton.Text = string.format("CLEAR ALL (%d)", view.spawnedCount or 0)
		if #spawnButtons == 0 and view.spawnables and #view.spawnables > 0 then
			makeSpawnButtons(view.spawnables)
		end
	end
	layoutSpawns()
	AdminFly.start()

	-- ------------------------------------------------------------ BODY
	-- (user 2026-12-16: "how do i check all builds can you build me a build selector, or a slider") Your own muscle body as
	-- any weight class and training level. The server checks every value (AdminService SetBodyPreview).
	local bodyNote = UIStyle.text(bodyPage, "Note", UDim2.fromOffset(MARGIN, PAGE_TOP), UDim2.new(1, -2 * MARGIN, 0, 38), SIZES.small, C.muted)
	bodyNote.Text = "Only your look, seen by everyone here: nothing is saved. It grows in a few seconds, not during a lift or a meet."
	bodyNote.TextWrapped = true

	local CLASSES = AdminConfig.BodyPreviewClasses
	local LEVELS = AdminConfig.BodyPreviewLevels
	-- What the page will ask for next: the chosen class and level (filled from the server's answer until one is picked).
	local chosenKg = CLASSES[#CLASSES]
	local chosenLevel = 0
	local picked = false

	local classTitle = UIStyle.text(bodyPage, "ClassTitle", UDim2.fromOffset(MARGIN, 146), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	classTitle.Text = "WEIGHT CLASS"
	local classButtons: { [string]: TextButton } = {}
	local sendBody: () -> ()
	for index, kg in ipairs(CLASSES) do
		local column = (index - 1) % 4 + 1
		local row = math.floor((index - 1) / 4)
		local position, size = cell(column, 4, 178 + row * 52, 44)
		classButtons[tostring(kg)] = UIStyle.button(bodyPage, "Class_" .. kg, string.format("%d KG", kg), position, size, "outline", function()
			chosenKg = kg
			sendBody()
		end)
	end

	local levelTitle = UIStyle.text(bodyPage, "LevelTitle", UDim2.fromOffset(MARGIN, 290), UDim2.new(0.6, -MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())
	levelTitle.Text = "TRAINED  (0% = UNTRAINED)"
	local levelText = UIStyle.text(bodyPage, "LevelValue", UDim2.new(0.6, 0, 0, 290), UDim2.new(0.4, -MARGIN, 0, 28), SIZES.heading, C.yellow, UIStyle.heading())
	levelText.TextXAlignment = Enum.TextXAlignment.Right

	-- The slider: a dark track, a yellow fill and a round knob; drag it or press the track, the body is asked for on letting go.
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(MARGIN + 14, 334)
	track.Size = UDim2.new(1, -2 * MARGIN - 28, 0, 18)
	track.BackgroundColor3 = C.navyDeep
	track.BorderSizePixel = 0
	track.Active = true
	track.Parent = bodyPage
	UIStyle.stroke(track, C.white, 1, 0.3)
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = C.yellow
	fill.BorderSizePixel = 0
	fill.Parent = track
	trackCorner:Clone().Parent = fill
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(34, 34)
	knob.BackgroundColor3 = C.white
	knob.BorderSizePixel = 0
	knob.ZIndex = 3
	knob.Parent = track
	trackCorner:Clone().Parent = knob
	UIStyle.stroke(knob, C.ink, 2)

	local levelButtons: { [string]: TextButton } = {}
	local function drawLevel()
		fill.Size = UDim2.fromScale(chosenLevel, 1)
		knob.Position = UDim2.fromScale(chosenLevel, 0.5)
		levelText.Text = string.format("%d%%", math.floor(chosenLevel * 100 + 0.5))
		highlight(levelButtons, string.format("%.2f", chosenLevel))
	end
	for index, level in ipairs(LEVELS) do
		local position, size = cell(index, #LEVELS, 372, 40)
		levelButtons[string.format("%.2f", level)] = UIStyle.button(bodyPage, "Level_" .. index, string.format("%d%%", level * 100), position,
			size, "outline", function()
				chosenLevel = level
				drawLevel()
				sendBody()
			end)
	end

	local dragging = false
	local function slideTo(x: number)
		local left, width = track.AbsolutePosition.X, track.AbsoluteSize.X
		if width > 0 then
			-- (the body grows in steps of 0.05: MuscleBody STEP)
			chosenLevel = math.clamp(math.floor((x - left) / width * 20 + 0.5) / 20, 0, 1)
			drawLevel()
		end
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			bodyPage.ScrollingEnabled = false
			slideTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			slideTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			bodyPage.ScrollingEnabled = true
			sendBody()
		end
	end)

	local nowText = UIStyle.text(bodyPage, "Now", UDim2.fromOffset(MARGIN, 426), UDim2.new(1, -2 * MARGIN, 0, 28), SIZES.body, C.white, UIStyle.heading())

	-- PREV / NEXT: every class at each quick-pick level, lightest and untrained first.
	local function stepBuild(by: number)
		local classIndex = table.find(CLASSES, chosenKg) or #CLASSES
		local levelIndex = 1
		for index, level in ipairs(LEVELS) do
			if math.abs(level - chosenLevel) < 0.001 then
				levelIndex = index
			end
		end
		local at = (classIndex - 1) * #LEVELS + (levelIndex - 1) + by
		local count = #CLASSES * #LEVELS
		at = (at % count + count) % count
		chosenKg = CLASSES[at // #LEVELS + 1]
		chosenLevel = LEVELS[at % #LEVELS + 1]
		drawLevel()
		sendBody()
	end
	local position, size = cell(1, 3, 462)
	UIStyle.button(bodyPage, "PrevBuild", "< PREV BUILD", position, size, "outline", function()
		stepBuild(-1)
	end)
	position, size = cell(2, 3, 462)
	UIStyle.button(bodyPage, "NextBuild", "NEXT BUILD >", position, size, "outline", function()
		stepBuild(1)
	end)
	position, size = cell(3, 3, 462)
	UIStyle.button(bodyPage, "OwnBody", "MY OWN BODY", position, size, "danger", function()
		picked = false
		ask("SetBodyPreview", nil)
	end)
	local bodySpacer = Instance.new("Frame")
	bodySpacer.Name = "BottomSpace"
	bodySpacer.BackgroundTransparency = 1
	bodySpacer.Position = UDim2.fromOffset(0, 512)
	bodySpacer.Size = UDim2.new(1, 0, 0, 16)
	bodySpacer.Parent = bodyPage

	sendBody = function()
		picked = true
		highlight(classButtons, tostring(chosenKg))
		ask("SetBodyPreview", { classKg = chosenKg, squat = chosenLevel, deadlift = chosenLevel, bench = chosenLevel })
	end

	applyBody = function(view)
		local shown = view.bodyPreview
		if shown == nil then
			return
		end
		local average = (shown.squat + shown.deadlift + shown.bench) / 3
		local same = math.abs(shown.squat - average) < 0.001 and math.abs(shown.deadlift - average) < 0.001
		nowText.Text = string.format("%s: %d KG, %s", if shown.preview then "SHOWING" else "YOUR OWN BODY", shown.classKg,
			if same then string.format("%d%% TRAINED", math.floor(average * 100 + 0.5))
				else string.format("SQ %d%%  DL %d%%  BN %d%%", math.floor(shown.squat * 100 + 0.5), math.floor(shown.deadlift * 100 + 0.5),
					math.floor(shown.bench * 100 + 0.5)))
		nowText.TextColor3 = if shown.preview then C.yellow else C.white
		if not picked or shown.preview then
			-- (the page starts from the body worn now)
			chosenKg = if table.find(CLASSES, shown.classKg) then shown.classKg else chosenKg
			if not dragging then
				chosenLevel = math.clamp(math.floor(average * 20 + 0.5) / 20, 0, 1)
			end
		end
		highlight(classButtons, if shown.preview then tostring(chosenKg) else "")
		drawLevel()
	end
	drawLevel()

	-- Shift+F free camera, Shift+X fly: anywhere, also during a lift or a meet (trailer shots), not while typing.
	-- (A lift or a meet takes every key it knows, so "already used by the game" does not count here.)
	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if not (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)) then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			holder.Visible = false
			AdminFreecam.toggle()
		elseif input.KeyCode == Enum.KeyCode.X then
			ask("SetFly", not flying)
		end
	end)

	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)

	showPage("GoTo")
	apply(firstView)
	local function toggle()
		if holder.Visible then
			holder.Visible = false
			return
		end
		holder.Visible = true
		status.Text = ""
		refresh()
	end
	tab.Activated:Connect(toggle)
	HudBar.add(tab, { id = "Admin", label = "ADMIN", order = 9, accent = C.red, onPress = toggle, isOpen = function()
		return holder.Visible
	end })

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

return AdminPanel
