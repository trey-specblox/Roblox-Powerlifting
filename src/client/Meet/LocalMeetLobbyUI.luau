--!strict
--[[
	LocalMeetLobbyUI
	Client / Meet

	The Local meet venue on the player's screen (GAME_DESIGN.md §29.10 "The
	Local meet — first build"): drawn from the server's LobbyState and
	Standings, deciding nothing. LocalMeetController owns it.

		top right    EXIT (back to the gym); hidden while lifting, where the meet
		             screen's LEAVE takes its place. NOT ON A PHONE (user 2026-11-18:
		             "mobile players can easily press it on accident. Just make the
		             exit sign in the back bigger"): there, the way out is the venue's
		             EXIT sign and its prompt
		left, top    the MEETS list (user 2026-11-05): one row for each of the five
		             meets with its number, level, countdown and sign-ups, a SIGN UP
		             button and a SPECTATE button that teleports there, and how far a
		             meet could still raise each lift's CN; hidden while lifting
		             (the meet screen's title is there)
		right        the STANDINGS: place, name, class, subtotal or total, points, and the player's own row and gaps;
		             on the left in the card's place while lifting (the meet
		             screen's scorecard is on the right)

	Built from UIStyle, the game's one look (and fitToScreen, which anchors each
	panel at its centre).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetConfig"))
local NationalsConfig = require(Shared:WaitForChild("Config"):WaitForChild("NationalsConfig"))
local RoadConfig = require(Shared:WaitForChild("Config"):WaitForChild("RoadConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local NationalsRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("NationalsRemotes"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIShapes = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIShapes"))
local MeetResultsCard = require(script.Parent:WaitForChild("MeetResultsCard"))
local HudBar = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("HudBar"))
local UIMotion = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIMotion"))
local C = UIStyle.Colours

local LocalMeetLobbyUI = {}

export type Handlers = {
	exit: () -> (),
	-- Each asks for one of the meets by its number.
	signUp: (index: number) -> (),
	spectate: (index: number) -> (),
	-- The NATIONALS row (GAME_DESIGN §39): sign up / take off, and at Nationals, LEAVE NATIONALS.
	nationalsSignUp: () -> (),
	nationalsLeave: () -> (),
	-- NEXT MEET: the bottom bar's MEET button stands in the hall too, with this over it (nil: not now).
	hall: (now: { line: string?, share: number }?) -> (),
}

export type Ui = {
	gui: ScreenGui,
	-- Shows the venue screen, and whether the player is lifting (which hides the card and EXIT). `listOpen`: elsewhere in
	-- the game, the MEETS tab has the list open (the list alone, no EXIT or standings).
	setMode: (inVenue: boolean, lifting: boolean, listOpen: boolean) -> (),
	setClearView: (clear: boolean) -> (),
	-- Standing in a join zone (the State arena's): its own panel shows at the bottom, so the MEETS card steps aside.
	setInZone: (inZone: boolean) -> (),
	-- `serverNow` is workspace:GetServerTimeNow(); `inStateArena`: the player is in the State arena already (its waiting
	-- area is right there, so the State row needs no GO THERE button).
	drawLobby: (lobby: LocalMeetRemotes.LobbyState?, serverNow: number, inStateArena: boolean?) -> (),
	drawStandings: (standings: LocalMeetRemotes.Standings?) -> (),
	-- The NATIONALS row under the meets, from the server's view (nil or not shown: no row).
	drawNationals: (view: NationalsRemotes.View?, serverNow: number) -> (),
}

-- Below the meet screen's title (24..130 from the top; its notices are lines of the top pop-up now), and right
-- of the tabs on the left edge (150 wide).
local CARD_TOP = 168
local LEFT = 172
-- The standings' top in the lobby: on the right, under EXIT.
local STANDINGS_TOP_RIGHT = 110
-- During a meet, against the left edge (user 2026-12-20: "move this panel more to the left, the panel blocks the entire
-- view of the lifter its weights and the rack"; at LEFT, 172, it reached the middle of the screen). The meet tabs that
-- LEFT makes room for are hidden while lifting. Its top is lower than the card's, so its title tag (24 above it) clears
-- the REWARDS button and the boost note under it (to 164 from the top, Studio 2026-12-20).
local STANDINGS_LEFT_LIFTING = 24
local STANDINGS_TOP_LIFTING = 194
local ROWS = 8
local ON_PHONE = UIStyle.isTouchOnly()
-- (a phone gets taller lines: the heads came out 6 points high and the classes 7, Studio 2026-12-28)
local ROW_HEIGHT, ROW_TEXT, HEAD_TEXT = if ON_PHONE then 34 else 30, if ON_PHONE then 26 else 22, if ON_PHONE then 22 else 14
local ROW_COLOUR = Color3.fromRGB(26, 34, 66)
local STANDINGS_WIDTH = 470
-- Where the first row starts (under the title tag and the column heads), and the room for the player's own line under the last.
local ROWS_TOP = 44
local FOOT_HEIGHT = 28
local STANDINGS_FOOT = 14
-- The columns, across the panel (user, 2026-11-06: place, name, weight class, total, points).
local COLUMN = {
	placeWidth = 42,
	name = 70, nameWidth = 166,
	class = 240, classWidth = 62,
	total = 304, totalWidth = 62,
	points = 370, pointsWidth = 84,
}
-- The MEETS list. A phone shrinks every screen to under half size, so there it is drawn bigger and its rows scroll (all
-- seven at once had 7 point words, Studio 2026-12-27).
local LIST_SCALE = if ON_PHONE then 1.7 else 1
local LIST_PHONE_HEIGHT = 470
local LIST_WIDTH = 560 * LIST_SCALE
local LIST_TOP = 50 * LIST_SCALE
local LIST_ROW_HEIGHT = 58 * LIST_SCALE
local LIST_BUTTON_HEIGHT = 42 * LIST_SCALE
local LIST_BUTTON_WIDTH = 122 * LIST_SCALE
local LIST_GAP = 8 * LIST_SCALE
-- Room under the last row, so it stays clear of the panel's cut corner.
local LIST_FOOT = 28
-- The five halls and the State meet.
local MEET_COUNT = 6
-- The DEPARTURES-board look (user 2026-11-29: Teleport's board style belongs on "the meet menu, spectated sign up panel"):
-- each meet's name in split-flap letters that flip when it changes and when the list opens, a yellow header strip,
-- dark rows. FLAP_CELLS letters fit the room left of the two buttons ("NATIONALS x5" is 12).
local FLAP_FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local FLAP_CELLS = 12
local FLAP_W = 20 * LIST_SCALE
local FLAP_GAP = 2 * LIST_SCALE
local FLAP_H = 27 * LIST_SCALE
local OPEN_GREEN = Color3.fromRGB(70, 214, 96)
local CELL_DARK = Color3.fromRGB(50, 54, 68)

-- A split-flap word: a dark cell per letter with a line across its middle. set() flips only the letters that change.
type Flap = { set: (text: string, colour: Color3) -> (), flipAll: () -> (), show: (visible: boolean) -> () }
local function flapWord(parent: Instance, name: string, x: number, y: number, cells: number): Flap
	local letters: { TextLabel } = {}
	local frames: { Frame } = {}
	for i = 1, cells do
		local cell = Instance.new("Frame")
		cell.Name = name .. "_" .. i
		cell.Position = UDim2.fromOffset(x + (i - 1) * (FLAP_W + FLAP_GAP), y)
		cell.Size = UDim2.fromOffset(FLAP_W, FLAP_H)
		cell.BackgroundColor3 = CELL_DARK
		cell.BorderSizePixel = 0
		cell.Parent = parent
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 3)
		round.Parent = cell
		UIStyle.stroke(cell, Color3.fromRGB(10, 10, 14), 1)
		local split = Instance.new("Frame")
		split.Name = "Split"
		split.AnchorPoint = Vector2.new(0, 0.5)
		split.Position = UDim2.fromScale(0, 0.5)
		split.Size = UDim2.new(1, 0, 0, 1)
		split.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
		split.BorderSizePixel = 0
		split.ZIndex = 3
		split.Parent = cell
		local letter = UIStyle.label(cell, "Letter", UDim2.fromScale(0, 0.06), UDim2.fromScale(1, 0.88), C.white, FLAP_FONT,
			Enum.TextXAlignment.Center)
		letter.ZIndex = 2
		letters[i] = letter
		frames[i] = cell
	end
	local target = ""
	local function letterAt(text: string, i: number): string
		local ch = string.sub(text, i, i)
		return if ch == "" then " " else ch
	end
	return {
		set = function(text: string, colour: Color3)
			for i, letter in ipairs(letters) do
				letter.TextColor3 = colour
				local ch = letterAt(text, i)
				if ch ~= letterAt(target, i) then
					task.delay((i - 1) * 0.025, function()
						UIMotion.decode(letter, ch, 0.18)
					end)
				end
			end
			target = text
		end,
		-- every letter flips in from blank, one after another (the list opening)
		flipAll = function()
			for i, letter in ipairs(letters) do
				letter.Text = " "
				local ch = letterAt(target, i)
				if ch ~= " " then
					task.delay(0.05 + (i - 1) * 0.025, function()
						UIMotion.decode(letter, ch, 0.2)
					end)
				end
			end
		end,
		show = function(visible: boolean)
			for _, cell in ipairs(frames) do
				cell.Visible = visible
			end
		end,
	}
end

local function kgText(kg: number): string
	return if kg == math.floor(kg) then string.format("%d", kg) else string.format("%.1f", kg)
end

local function clockText(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Nationals is hours away: "1:59:30", or "1:30" under an hour.
local function longClockText(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	if whole >= 3600 then
		return string.format("%d:%02d:%02d", whole // 3600, (whole % 3600) // 60, whole % 60)
	end
	return clockText(whole)
end

local function placeText(place: number): string
	local suffix = "TH"
	if place % 100 < 11 or place % 100 > 13 then
		suffix = if place % 10 == 1 then "ST" elseif place % 10 == 2 then "ND" elseif place % 10 == 3 then "RD" else "TH"
	end
	return string.format("%d%s", place, suffix)
end

function LocalMeetLobbyUI.build(handlers: Handlers): Ui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LocalMeetVenue"
	UIStyle.fitToScreen(gui)
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local exit = UIStyle.exitButton(gui, "Exit", "EXIT", UDim2.new(1, -194, 0, 22), handlers.exit, true)

	-- ------------------------------------------------ the MEETS list
	local cardHolder, card = UIStyle.panel(gui, "Card", UDim2.fromOffset(LEFT, CARD_TOP),
		-- Room for the NATIONALS row too (fitCard shortens the card while it isn't shown).
		UDim2.fromOffset(LIST_WIDTH, if ON_PHONE then LIST_PHONE_HEIGHT else LIST_TOP + (MEET_COUNT + 1) * LIST_ROW_HEIGHT + LIST_FOOT))
	UIStyle.titleTag(cardHolder, "Tag", "MEETS", UDim2.fromOffset(-14, -24), UDim2.fromOffset(180, 40), nil, "star")
	-- On a phone it is closed in the hall, where it stood over a quarter of the view (Studio 2026-12-21): the + opens it.
	-- The MEETS button elsewhere always shows it open (setMode).
	local setListOpen = UIStyle.collapsible(cardHolder, not ON_PHONE)
	-- Never under the bottom bar's buttons (user 2026-11-29, a phone: the list ran under them): the card shrinks, its top
	-- staying put, when the two would meet.
	local function overBar(piece: GuiObject): number
		local top, left, right = HudBar.top()
		local camera = workspace.CurrentCamera
		if top == nil or left == nil or right == nil or camera == nil then
			return 0
		end
		local x0 = piece.AbsolutePosition.X
		if x0 + piece.AbsoluteSize.X < left or x0 > right then
			return 0
		end
		return camera.ViewportSize.Y - top
	end
	UIStyle.keepAboveBottom(cardHolder, function(): number
		return overBar(cardHolder)
	end)
	HudBar.onChanged(function()
		UIStyle.refit(cardHolder)
	end)
	-- How far a meet could still raise each lift's CN (the meet allowance, GAME_DESIGN 33.3b).
	-- (on a yellow header strip, as the board's header)
	local strip = UIStyle.frame(card, "BoardHead", UDim2.fromOffset(10, 23 * LIST_SCALE), UDim2.new(1, -20, 0, 24 * LIST_SCALE), C.yellow)
	strip.ZIndex = 0
	UIStyle.stroke(strip, C.ink, 2)
	local allowance = UIStyle.label(card, "Allowance", UDim2.fromOffset(18, 26 * LIST_SCALE),
		UDim2.new(1, -36, 0, 18 * LIST_SCALE), C.ink, UIStyle.heading())
	-- What the rows stand on, and where the first one starts: the card itself, or on a phone a list that scrolls.
	local list: GuiObject, rowsTop = card, LIST_TOP
	local scroller: ScrollingFrame? = nil
	if ON_PHONE then
		local made = Instance.new("ScrollingFrame")
		made.Name = "List"
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.Position = UDim2.fromOffset(0, LIST_TOP)
		made.Size = UDim2.new(1, 0, 1, -LIST_TOP - LIST_FOOT)
		made.ScrollingDirection = Enum.ScrollingDirection.Y
		made.ScrollBarThickness = 5
		made.ScrollBarImageColor3 = C.yellow
		made.Parent = card
		list, rowsTop, scroller = made, 0, made
	end
	-- a dark board row behind each meet
	local function rowBack(name: string, y: number): Frame
		local back = UIStyle.frame(list, name, UDim2.fromOffset(8, y + 2 * LIST_SCALE), UDim2.new(1, -16, 0, LIST_ROW_HEIGHT - 4 * LIST_SCALE),
			Color3.fromRGB(20, 22, 28))
		back.ZIndex = 0
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 6)
		round.Parent = back
		UIStyle.stroke(back, Color3.fromRGB(60, 64, 76), 1)
		return back
	end
	type ListRow = { title: TextLabel, flap: Flap, status: TextLabel, signUp: TextButton, spectate: TextButton }
	local listRows: { ListRow } = {}
	for index = 1, MEET_COUNT do
		local y = rowsTop + (index - 1) * LIST_ROW_HEIGHT
		local right = LIST_WIDTH - 14
		local textWidth = LIST_WIDTH - 2 * (LIST_BUTTON_WIDTH + LIST_GAP) - 30
		local buttonY = y + (LIST_ROW_HEIGHT - LIST_BUTTON_HEIGHT) / 2
		rowBack("Row_" .. index, y)
		-- (the title label stays, hidden: the flap letters show it)
		local title = UIStyle.label(list, "Title_" .. index, UDim2.fromOffset(18, y + 4 * LIST_SCALE),
			UDim2.fromOffset(textWidth, 23 * LIST_SCALE), C.white, UIStyle.heading())
		title.Visible = false
		listRows[index] = {
			title = title,
			flap = flapWord(list, "Flap_" .. index, 16, y + 5 * LIST_SCALE, FLAP_CELLS),
			status = UIStyle.label(list, "Status_" .. index, UDim2.fromOffset(18, y + 35 * LIST_SCALE),
				UDim2.fromOffset(textWidth, 18 * LIST_SCALE), C.muted),
			signUp = UIStyle.button(list, "SignUp_" .. index, "SIGN UP",
				UDim2.fromOffset(right - 2 * LIST_BUTTON_WIDTH - LIST_GAP, buttonY),
				UDim2.fromOffset(LIST_BUTTON_WIDTH, LIST_BUTTON_HEIGHT), "primary", function()
					handlers.signUp(index)
				end),
			spectate = UIStyle.button(list, "Spectate_" .. index, "SPECTATE",
				UDim2.fromOffset(right - LIST_BUTTON_WIDTH, buttonY),
				UDim2.fromOffset(LIST_BUTTON_WIDTH, LIST_BUTTON_HEIGHT), "outline", function()
					handlers.spectate(index)
				end),
		}
	end
	-- A row with one button gives its line the other button's room (State's "WALK INTO THE WAITING AREA" shrank to nothing).
	for _, row in ipairs(listRows) do
		local function fitStatus()
			local buttons = if row.signUp.Visible then 2 else 1
			local size = UDim2.fromOffset(LIST_WIDTH - buttons * (LIST_BUTTON_WIDTH + LIST_GAP) - 30, 18 * LIST_SCALE)
			if row.status.Size ~= size then
				row.status.Size = size
			end
		end
		row.signUp:GetPropertyChangedSignal("Visible"):Connect(fitStatus)
		fitStatus()
	end
	-- The NATIONALS row under the meets: one button (on the right), so its words have the second button's room too.
	local nationalsY = rowsTop + MEET_COUNT * LIST_ROW_HEIGHT
	local nationalsTextWidth = LIST_WIDTH - (LIST_BUTTON_WIDTH + LIST_GAP) - 30
	local nationalsButtonY = nationalsY + (LIST_ROW_HEIGHT - LIST_BUTTON_HEIGHT) / 2
	-- What the button does now (sign up / take off, or leave).
	local nationalsLeaving = false
	local nationalsBack = rowBack("Row_Nationals", nationalsY)
	local nationalsTitle = UIStyle.label(list, "Title_Nationals", UDim2.fromOffset(18, nationalsY + 4 * LIST_SCALE),
		UDim2.fromOffset(nationalsTextWidth, 23 * LIST_SCALE), C.yellow, UIStyle.heading())
	local nationalsFlap = flapWord(list, "Flap_Nationals", 16, nationalsY + 5 * LIST_SCALE, FLAP_CELLS)
	local nationalsRow = {
		title = nationalsTitle,
		status = UIStyle.label(list, "Status_Nationals", UDim2.fromOffset(18, nationalsY + 35 * LIST_SCALE),
			UDim2.fromOffset(nationalsTextWidth, 18 * LIST_SCALE), C.muted),
		button = UIStyle.button(list, "SignUp_Nationals", "SIGN UP",
			UDim2.fromOffset(LIST_WIDTH - 14 - LIST_BUTTON_WIDTH, nationalsButtonY),
			UDim2.fromOffset(LIST_BUTTON_WIDTH, LIST_BUTTON_HEIGHT), "primary", function()
				if nationalsLeaving then
					handlers.nationalsLeave()
				else
					handlers.nationalsSignUp()
				end
			end),
	}
	nationalsRow.title.Visible, nationalsRow.status.Visible, nationalsRow.button.Visible = false, false, false
	nationalsBack.Visible = false
	nationalsFlap.show(false)
	-- The card is as tall as its rows: the meets, and the NATIONALS row when it shows.
	local function fitCard(withNationals: boolean)
		local rows = MEET_COUNT + (if withNationals then 1 else 0)
		if scroller then
			scroller.CanvasSize = UDim2.fromOffset(0, rows * LIST_ROW_HEIGHT)
			return
		end
		local height = UDim2.new(1, 0, 0, LIST_TOP + rows * LIST_ROW_HEIGHT + LIST_FOOT)
		for _, name in ipairs({ "Body", "Back" }) do
			local piece = cardHolder:FindFirstChild(name)
			if piece and piece:IsA("GuiObject") then
				piece.Size = height
			end
		end
	end
	fitCard(false)
	local nationalsShown = false

	-- ------------------------------------------------ the STANDINGS
	local standingsSize = Vector2.new(STANDINGS_WIDTH, ROWS_TOP + ROWS * ROW_HEIGHT + FOOT_HEIGHT + STANDINGS_FOOT)
	local standingsHolder, standingsBody = UIStyle.panel(gui, "Standings",
		UDim2.new(1, -24 - standingsSize.X, 0, STANDINGS_TOP_RIGHT), UDim2.fromOffset(standingsSize.X, standingsSize.Y))
	local standingsTag = UIStyle.titleTag(standingsHolder, "Tag", "STANDINGS", UDim2.fromOffset(-14, -24),
		UDim2.fromOffset(260, 40), nil, "corner")
	-- On a phone it starts closed: the + opens it.
	local setStandingsOpen = UIStyle.collapsible(standingsHolder, not ON_PHONE)
	-- The box is only as tall as its rows, and the line about the player's own place.
	local function fitStandings(rowCount: number, hasYouLine: boolean)
		local height = UDim2.new(1, 0, 0, ROWS_TOP + math.max(rowCount, 1) * ROW_HEIGHT + (if hasYouLine then FOOT_HEIGHT else 0) + STANDINGS_FOOT)
		for _, name in ipairs({ "Body", "Back" }) do
			local piece = standingsHolder:FindFirstChild(name)
			if piece and piece:IsA("GuiObject") then
				piece.Size = height
			end
		end
	end
	fitStandings(0, false)
	local empty = UIStyle.label(standingsBody, "Empty", UDim2.fromOffset(18, ROWS_TOP), UDim2.new(1, -36, 0, 20), C.muted)
	empty.Text = "No meet in this hall right now."
	-- The columns: place, name, weight class, total, points (user, 2026-11-06).
	local function columnHead(name: string, x: number, width: number, align: Enum.TextXAlignment?)
		local head = UIStyle.label(standingsBody, "Head_" .. name, UDim2.fromOffset(x, 40 - HEAD_TEXT), UDim2.fromOffset(width, HEAD_TEXT), C.muted,
			UIStyle.heading(), align)
		head.Text = name
		return head
	end
	local heads = { columnHead("CLASS", COLUMN.class, COLUMN.classWidth, Enum.TextXAlignment.Center),
		columnHead("TOTAL", COLUMN.total, COLUMN.totalWidth, Enum.TextXAlignment.Right),
		columnHead("POINTS", COLUMN.points, COLUMN.pointsWidth, Enum.TextXAlignment.Right) }
	local rows: { { back: Frame, place: TextLabel, name: TextLabel, class: TextLabel, total: TextLabel, points: TextLabel } } = {}
	for index = 1, ROWS do
		local y = ROWS_TOP + (index - 1) * ROW_HEIGHT
		-- A slanted bar per lifter, as in the lifter's own table (MeetStrip); the player's own row is yellow, so they can
		-- find themselves at a glance.
		local back = UIShapes.slant(standingsBody, "RowBack_" .. index, UDim2.fromOffset(10, y - 3), STANDINGS_WIDTH - 20,
			ROW_HEIGHT - 3, ROW_COLOUR, 7)
		back.Visible = false
		local place = UIStyle.label(standingsBody, "Place_" .. index, UDim2.fromOffset(22, y), UDim2.fromOffset(COLUMN.placeWidth, ROW_TEXT), C.yellow,
			UIStyle.heading())
		local name = UIStyle.label(standingsBody, "Name_" .. index, UDim2.fromOffset(COLUMN.name, y), UDim2.fromOffset(COLUMN.nameWidth, ROW_TEXT), C.white,
			UIStyle.heading())
		local class = UIStyle.label(standingsBody, "Class_" .. index, UDim2.fromOffset(COLUMN.class, y + (if ON_PHONE then 1 else 3)), UDim2.fromOffset(COLUMN.classWidth, if ON_PHONE then 24 else 16),
			C.muted, nil, Enum.TextXAlignment.Center)
		local total = UIStyle.label(standingsBody, "Total_" .. index, UDim2.fromOffset(COLUMN.total, y), UDim2.fromOffset(COLUMN.totalWidth, ROW_TEXT), C.white,
			UIStyle.heading(), Enum.TextXAlignment.Right)
		local points = UIStyle.label(standingsBody, "Points_" .. index, UDim2.fromOffset(COLUMN.points, y), UDim2.fromOffset(COLUMN.pointsWidth, ROW_TEXT),
			C.white, UIStyle.heading(), Enum.TextXAlignment.Right)
		rows[index] = { back = back, place = place, name = name, class = class, total = total, points = points }
	end
	-- Where the player stands, in points, against the lifters either side of them.
	local youLine = UIStyle.label(standingsBody, "You", UDim2.fromOffset(16, ROWS_TOP), UDim2.new(1, -32, 0, if ON_PHONE then 24 else 20), C.yellow, UIStyle.heading())
	youLine.Visible = false

	local ui = {} :: Ui
	ui.gui = gui

	local function flipIn()
		if not (gui.Enabled and cardHolder.Visible) then
			return
		end
		for _, row in ipairs(listRows) do
			row.flap.flipAll()
		end
		if nationalsShown then
			nationalsFlap.flipAll()
		end
	end
	gui:GetPropertyChangedSignal("Enabled"):Connect(flipIn)
	cardHolder:GetPropertyChangedSignal("Visible"):Connect(flipIn)

	-- WHAT NOW, after a meet (user 2027-01-01, "there is a deadspace"): the hall only listed free platforms and said "join a
	-- zone in the meet room". The big MEET button of the bottom bar stays there as NEXT MEET, with the State points over it
	-- (MeetsTab; a yellow slab of its own over the bar "looks out of place", user the same day).
	local hallLine: string?, hallShare = nil, 0
	-- (only where the join zones are another place: not in the State arena, not on a Nationals server)
	local zonesElsewhere = false

	local liftingNow = false
	local inVenueNow = false
	local listOpenNow = false
	local atStateNow = false
	local clearView = false
	local inZoneNow = false
	-- On a phone the first day's card (UI/Tutorial) reaches over both panels: they wait until it is gone.
	-- (and while a title pop-up is up, UI/RankMoment: it covered half of both, Studio 2026-12-28)
	local dayCard: GuiObject? = nil
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Not on a new player's first day (play test 2026-12-29): the moment their first meet ended, both stood open under the
	-- title they won, their gift, the pass level and the coach's page. They come with the end of it.
	local function firstDay(): boolean
		return TutorialConfig.indexOf(Players.LocalPlayer:GetAttribute(TutorialConfig.StepAttribute)) ~= nil
	end
	local function showPanels()
		local card = dayCard
		local clear = playerGui:FindFirstChild("TitleUnlocked") == nil
			-- (their result is the one thing on the screen, user 2027-01-01; from the moment it is on its way: both lists stood
			-- there for a blink before it)
			and not MeetResultsCard.isOpen()
		-- (UI/Tutorial reads this: the hall is theirs again, although the board itself stays away. Never from its own card: the card
		-- showing took this away, which hid the card, which gave it back, 25 times a second, phone test 2027-01-01)
		cardHolder:SetAttribute("Due", clear and not liftingNow and not inZoneNow)
		local free = clear and not (card ~= nil and card.Visible)
		-- (NEXT MEET on the big button: as soon as their first meet is done, too; his card over it says so)
		local hallFree = clear and (not firstDay() or Players.LocalPlayer:GetAttribute(TutorialConfig.StepAttribute) == "Back")
			and inVenueNow and not clearView and not liftingNow
		free = free and not firstDay()
		cardHolder.Visible = free and not liftingNow and not inZoneNow
		-- (a lifter has their own strip instead, MeetStrip: user 2026-12-20, "it looks overcrowded on the screen")
		standingsHolder.Visible = free and inVenueNow and not clearView and not liftingNow
		handlers.hall(if hallFree and zonesElsewhere and not inZoneNow then { line = hallLine, share = hallShare } else nil)
	end
	Players.LocalPlayer:GetAttributeChangedSignal(TutorialConfig.StepAttribute):Connect(showPanels)
	MeetResultsCard.onShown(function()
		-- (both lists are folded to their title bars after it, one press to open: the podium and the card have said it all, and
		-- NEXT MEET is the one big thing left)
		if MeetResultsCard.isShown() then
			setStandingsOpen(false)
			setListOpen(false)
		end
		showPanels()
	end)
	-- (on every screen: after a meet the list, the standings and the title stood on a computer all three at once, two-player
	-- test 2026-12-29)
	for _, signal in ipairs({ playerGui.ChildAdded, playerGui.ChildRemoved }) do
		signal:Connect(function(child: Instance)
			if child.Name == "TitleUnlocked" then
				task.defer(showPanels)
			end
		end)
	end
	if ON_PHONE then
		task.spawn(function()
			local day = playerGui:WaitForChild("Tutorial", 60)
			local card = day and day:WaitForChild("Card", 10)
			if card and card:IsA("GuiObject") then
				dayCard = card
				card:GetPropertyChangedSignal("Visible"):Connect(showPanels)
				showPanels()
			end
		end)
	end

	ui.setMode = function(inVenue: boolean, lifting: boolean, listOpen: boolean)
		gui.Enabled = inVenue or listOpen
		-- A meet starting opens the standings, on a phone too, where they start closed in the lobby (user 2026-11-06).
		if lifting and not liftingNow then
			setStandingsOpen(true)
		end
		liftingNow = lifting
		if listOpen and not inVenue and (inVenueNow or not listOpenNow) then
			setListOpen(true)
		elseif ON_PHONE and inVenue and not inVenueNow then
			setListOpen(false)
		end
		inVenueNow, listOpenNow = inVenue, listOpen
		exit.Visible = inVenue and not lifting and not ON_PHONE
		showPanels()
		-- In the lobby on the right (under EXIT), so short screens fit it beside the card; while lifting in the
		-- card's place on the left, as the meet screen's scorecard is on the right. fitToScreen anchors the panel
		-- at its centre, so place the centre.
		local anchor = standingsHolder.AnchorPoint
		local offsetX, offsetY = standingsSize.X * anchor.X, standingsSize.Y * anchor.Y
		standingsHolder.Position = if lifting
			then UDim2.fromOffset(STANDINGS_LEFT_LIFTING + offsetX, STANDINGS_TOP_LIFTING + offsetY)
			else UDim2.new(1, -24 - standingsSize.X + offsetX, 0, STANDINGS_TOP_RIGHT + offsetY)
	end

	-- The lifter's turn (MeetLiftMoment): nothing over the view until the verdict.
	ui.setClearView = function(clear: boolean)
		clearView = clear
		showPanels()
	end

	-- (user rule: UIs never overlap; Studio 2026-12-17: in the State arena's join zone the MEETS card covered the zone
	-- panel's left side)
	ui.setInZone = function(inZone: boolean)
		inZoneNow = inZone
		showPanels()
	end

	ui.drawLobby = function(lobby: LocalMeetRemotes.LobbyState?, serverNow: number, inStateArena: boolean?)
		if lobby == nil then
			allowance.Text = "…"
			for _, row in ipairs(listRows) do
				row.title.Text, row.status.Text = "", ""
				row.flap.set("", C.white)
				row.signUp.Visible, row.spectate.Visible = false, false
			end
			return
		end
		-- (on a phone the State arena's own meet is below the fold: the list starts there)
		if scroller and (inStateArena == true) ~= atStateNow then
			atStateNow = inStateArena == true
			scroller.CanvasPosition = Vector2.new(0, if atStateNow then 10000 else 0)
		end
		local elsewhere = lobby.zones ~= nil and inStateArena ~= true and Workspace:GetAttribute(NationalsConfig.ServerAttribute) == nil
		local ladder = lobby.ladder
		local line = if ladder == nil then nil elseif ladder.qualified then RoadConfig.Words.Qualified
			else string.format(RoadConfig.Words.LineLocal, ladder.points, ladder.target)
		if elsewhere ~= zonesElsewhere or line ~= hallLine then
			zonesElsewhere, hallLine = elsewhere, line
			hallShare = if ladder == nil then 0 elseif ladder.qualified then 1 else ladder.points / math.max(ladder.target, 1)
			showPanels()
		end
		local raises = {}
		for _, lift in ipairs(MeetConfig.LiftOrder) do
			local percent = lobby.allowancePercent and lobby.allowancePercent[lift]
			table.insert(raises, string.format("%s %s", string.sub(lift, 1, 1),
				if percent then string.format("+%.1f%%", percent) else "—"))
		end
		allowance.Text = "MEETS CAN STILL RAISE  " .. table.concat(raises, "  ·  ")
		for index, row in ipairs(listRows) do
			local meet = lobby.meets[index]
			row.signUp.Visible = meet ~= nil and not liftingNow
			row.spectate.Visible = meet ~= nil and not liftingNow
			if meet == nil then
				row.title.Text, row.status.Text = "", ""
				row.flap.set("", C.white)
				continue
			end
			-- "MEET 3  ·  REGIONAL x2": a Local meet just says its number.
			row.title.Text = if meet.state then string.format("STATE MEET  ·  x%d", meet.potMultiplier)
				elseif meet.potMultiplier > 1
				then string.format("MEET %d  ·  %s x%d", index, string.gsub(meet.levelLabel, " MEET$", ""), meet.potMultiplier)
				else "MEET " .. index
			row.title.TextColor3 = if meet.potMultiplier > 1 then C.yellow else C.white
			-- On the board: "MEET 3", "MEET 3  x2", "STATE x3"; the level's word starts the status line.
			row.flap.set(if meet.state then string.format("STATE x%d", meet.potMultiplier)
				elseif meet.potMultiplier > 1 then string.format("MEET %d  x%d", index, meet.potMultiplier)
				else "MEET " .. index, row.title.TextColor3)
			local level = if not meet.state and meet.potMultiplier > 1
				then string.gsub(meet.levelLabel, " MEET$", "") .. "  ·  " else ""
			local untilStart = meet.nextStartAt - serverNow
			local closesIn = meet.signUpClosesAt - serverNow
			local lifters = string.format("%d/%d", meet.signedUpCount, meet.maxLifters)
			-- With the Local meet room's join zones (GAME_DESIGN §46) a Local hall only runs the meet a zone started: no
			-- sign-up here, just whether it is lifting (to watch).
			if lobby.zones and not meet.state then
				row.signUp.Visible = false
				row.status.Text = if meet.running then "LIFTING NOW" else "FREE  ·  JOIN A ZONE IN THE MEET ROOM"
				row.status.TextColor3 = if meet.running then OPEN_GREEN else C.muted
			-- A Nationals server runs no State meet (GAME_DESIGN §39; the server refuses State sign-ups there).
			elseif meet.state and Workspace:GetAttribute(NationalsConfig.ServerAttribute) ~= nil then
				row.status.Text = "NOT AT NATIONALS"
				row.status.TextColor3 = C.muted
				row.signUp.Visible = false
			elseif meet.notQualified and not meet.running then
				row.status.Text = "QUALIFY FIRST  ·  " .. meet.notQualified
				row.status.TextColor3 = C.muted
				row.signUp.Text = "SIGN UP"
				row.signUp.Visible = row.signUp.Visible and not lobby.stateZone
			elseif meet.state and lobby.stateZone and not meet.signedUp then
				-- (the State list is joined by standing in the arena's waiting area, GAME_DESIGN §46: a SIGN UP here was
				-- only refused; the button takes them there instead)
				row.status.Text = if meet.running then "IN PROGRESS  ·  WALK INTO THE WAITING AREA FOR THE NEXT ONE"
					elseif closesIn <= 0 then "SIGN-UPS CLOSED  ·  STARTS IN " .. clockText(untilStart)
					else string.format("STARTS IN %s  ·  %s  ·  WALK INTO THE WAITING AREA", clockText(untilStart), lifters)
				row.status.TextColor3 = if meet.running or closesIn <= 0 then C.muted else OPEN_GREEN
				row.signUp.Text = "GO THERE"
				row.signUp.Visible = row.signUp.Visible and not inStateArena
			elseif meet.state and meet.running then
				-- The wait for the next one starts when this one finishes.
				row.status.Text = if meet.signedUp then "IN PROGRESS  ·  YOU ARE ON THE NEXT LIST" else "IN PROGRESS  ·  NEXT LIST " .. lifters
				row.status.TextColor3 = if meet.signedUp then C.yellow else C.muted
				row.signUp.Text = if meet.signedUp then "TAKE OFF" else "SIGN UP"
			elseif meet.signedUp then
				row.status.Text = (if meet.running then "IN PROGRESS  ·  YOU ARE NEXT IN " else "YOU ARE SIGNED UP  ·  STARTS IN ")
					.. clockText(untilStart)
				row.status.TextColor3 = C.yellow
				row.signUp.Text = "TAKE OFF"
			elseif meet.running then
				row.status.Text = "IN PROGRESS  ·  NEXT LIST " .. lifters
				row.status.TextColor3 = C.muted
				row.signUp.Text = "SIGN UP"
			elseif closesIn <= 0 then
				row.status.Text = "SIGN-UPS CLOSED  ·  STARTS IN " .. clockText(untilStart)
				row.status.TextColor3 = C.muted
				row.signUp.Text = "SIGN UP"
			else
				row.status.Text = string.format("STARTS IN %s  ·  %s", clockText(untilStart), lifters)
				-- open for sign-ups: green, as BOARDING on a departures board
				row.status.TextColor3 = OPEN_GREEN
				row.signUp.Text = "SIGN UP"
			end
			if level ~= "" then
				row.status.Text = level .. row.status.Text
			end
			row.spectate.Text = if lobby.hereIndex == index then "YOU ARE HERE" elseif lobby.hereIndex then "SPECTATE" else "WATCH"
			row.spectate.AutoButtonColor = lobby.hereIndex ~= index
			row.spectate.TextTransparency = if lobby.hereIndex == index then 0.5 else 0
		end
	end

	-- The NATIONALS row (GAME_DESIGN §39): drawn from the server's view, deciding nothing.
	ui.drawNationals = function(view: NationalsRemotes.View?, serverNow: number)
		local shown = view ~= nil and view.shown
		if shown ~= nationalsShown then
			nationalsShown = shown
			fitCard(shown)
			nationalsRow.status.Visible, nationalsRow.button.Visible = shown, shown
			nationalsBack.Visible = shown
			nationalsFlap.show(shown)
		end
		if view == nil or not shown then
			return
		end
		local row = nationalsRow
		row.title.Text = string.format("NATIONALS  ·  x%d%s", view.potMultiplier, if view.test then "  ·  TEST" else "")
		nationalsFlap.set(string.format("NATIONALS x%d", view.potMultiplier), C.yellow)
		row.status.TextColor3 = C.muted
		nationalsLeaving = false
		row.button.Visible = true
		local untilStart = view.nextStartAt - serverNow
		local count = if view.signedUpCount then string.format("%d SIGNED UP", view.signedUpCount) else nil
		if view.here then
			row.status.Text = string.format("YOU ARE AT NATIONALS  ·  %s  ·  %d %s", view.classLabel or "",
				view.liftersHere or 0, if view.liftersHere == 1 then "LIFTER" else "LIFTERS")
			row.status.TextColor3 = C.yellow
			row.button.Text = "LEAVE"
			nationalsLeaving = true
		elseif view.status then
			row.status.Text = view.status
			row.status.TextColor3 = C.yellow
			row.button.Visible = false
		elseif view.signedUp then
			row.status.Text = string.format("SIGNED UP (%s)  ·  STARTS IN %s%s", view.classLabel or "", longClockText(untilStart),
				if count then "  ·  " .. count else "")
			row.status.TextColor3 = C.yellow
			row.button.Text = "TAKE OFF"
		elseif not view.qualified then
			row.status.Text = "SPOT HOLDERS ONLY  ·  " .. (view.why or "")
			row.button.Text = "SIGN UP"
		elseif view.signUpClosesAt - serverNow <= 0 then
			row.status.Text = "SIGN-UPS CLOSED  ·  STARTS IN " .. longClockText(untilStart)
			row.button.Text = "SIGN UP"
		else
			row.status.Text = string.format("STARTS IN %s  ·  %s  ·  NEEDS %d", longClockText(untilStart),
				count or "ALL SERVERS", view.minimumLifters)
			row.button.Text = "SIGN UP"
		end
		-- (TEST is on the status line: the flap letters hold the name)
		if view.test then
			row.status.Text = "TEST  ·  " .. row.status.Text
		end
		row.button.Visible = row.button.Visible and not liftingNow
	end

	-- "YOU: 2ND  ·  1.25 BEHIND THEO (CPU)  ·  0.80 AHEAD OF NADIA (CPU)".
	local function youText(all: { LocalMeetRemotes.StandingRow }, index: number): string
		local mine = all[index]
		if mine.status == "Bombed" then
			return "YOU: BOMBED OUT, NO POINTS"
		elseif mine.status == "Withdrawn" then
			return "YOU: WITHDRAWN"
		end
		local points = mine.points
		if points == nil then
			return "YOU: NO POINTS YET"
		end
		local parts = { "YOU: " .. string.upper(placeText(mine.place or index)) }
		local above, below = all[index - 1], all[index + 1]
		if above and above.points then
			table.insert(parts, string.format("%.2f BEHIND %s", above.points - points, string.upper(above.name)))
		end
		if below and below.points then
			table.insert(parts, string.format("%.2f AHEAD OF %s", points - below.points, string.upper(below.name)))
		end
		return table.concat(parts, "  ·  ")
	end

	ui.drawStandings = function(standings: LocalMeetRemotes.Standings?)
		local function clearRow(row: { back: Frame, place: TextLabel, name: TextLabel, class: TextLabel, total: TextLabel, points: TextLabel })
			row.back.Visible = false
			row.place.Text, row.name.Text, row.class.Text, row.total.Text, row.points.Text = "", "", "", "", ""
		end
		if standings == nil then
			fitStandings(0, false)
			standingsTag.Text = "STANDINGS"
			empty.Visible = true
			youLine.Visible = false
			for _, head in ipairs(heads) do
				head.Visible = false
			end
			for _, row in ipairs(rows) do
				clearRow(row)
			end
			return
		end
		local heading = if standings.final then "FINAL STANDINGS" else standings.heading
		standingsTag.Text = if standings.meetIndex then string.format("MEET %d  ·  %s", standings.meetIndex, heading) else heading
		empty.Visible = #standings.rows == 0
		for _, head in ipairs(heads) do
			head.Visible = #standings.rows > 0
		end
		-- The top of the list, up to the rows there are. More lifters than that (the State meet): your own row takes the last one.
		local myIndex: number? = nil
		local me = Players.LocalPlayer.UserId
		for index, data in ipairs(standings.rows) do
			if data.userId == me then
				myIndex = index
			end
		end
		local shownRows = math.min(#standings.rows, #rows)
		for index, row in ipairs(rows) do
			local data = standings.rows[if index == shownRows and myIndex and myIndex > shownRows then myIndex else index]
			if data == nil or index > shownRows then
				clearRow(row)
				continue
			end
			local own = data.userId == me
			-- (dark words on the yellow row)
			local words = if own then C.ink else C.white
			row.back.Visible = true
			row.back.BackgroundColor3 = if own then C.yellow else ROW_COLOUR
			row.place.TextColor3 = if own then C.ink else C.yellow
			row.total.TextColor3 = words
			row.class.TextColor3 = if own then C.ink else C.muted
			row.place.Text = if data.place then placeText(data.place) else "—"
			row.name.Text = data.name
			row.name.TextColor3 = words
			row.class.Text = data.classLabel
			row.total.Text = kgText(data.subtotalKg)
			if data.status == "Bombed" then
				row.points.Text, row.points.TextColor3 = "BOMB", C.red
			elseif data.status == "Withdrawn" then
				row.points.Text, row.points.TextColor3 = "OUT", if own then C.ink else C.muted
			elseif data.points then
				row.points.Text, row.points.TextColor3 = string.format("%.2f", data.points), words
			else
				row.points.Text, row.points.TextColor3 = "—", if own then C.ink else C.muted
			end
		end
		fitStandings(shownRows, myIndex ~= nil)
		youLine.Visible = myIndex ~= nil
		if myIndex then
			youLine.Text = youText(standings.rows, myIndex)
			youLine.Position = UDim2.fromOffset(16, ROWS_TOP + shownRows * ROW_HEIGHT + 4)
		end
	end

	return ui
end

return LocalMeetLobbyUI
