--!strict
--[[
	MockMeetUI
	Client / Meet

	Draws a meet on the lifter's own screen from the server's state (MockMeetRemotes.MeetState); it decides nothing.
	MockMeetController owns it and wires its buttons and the weight box to the remotes. The Mock Meet and the official
	meets (Local, Regional, State, Nationals) use the same screen with their own Options.

	(Redrawn 2026-12-20, user: "they are so basic and simple that it looks overcrowded on the screen, and confusing for new
	lifters"; mock 2 of References/Meet Panels.)

		top left       MeetStrip: the place, what the next place takes, the nine attempts, the total; tap for everyone.
		               It took the place of the standings beside the lifter, the SCORECARD and the meet's name
		top right      LEAVE
		choosing       MeetChooser: what each place takes, the weight, its share of the max, what a make or a miss does
		bottom middle  the card: the weigh-in, the weight locked in, LIFT (Mock Meet), the verdict and what it gained, the end
		notices        a line of the top pop-up (GymRecordAnnouncer.note, user 2026-11-18)

	DURING THE LIFT NOTHING ELSE SHOWS (user 2026-10-28: "UIs overlap ... a BIG no"; 2026-11-24: "when someone is trying to
	lift the uis disappear"). The strip, the card and LEAVE hide from the walk out until the lift's OWN verdict has gone
	(LiftAttemptConfig.ResultHoldSeconds): before, the strip's old panels came back beside that verdict, and a stray click
	on LEAVE in the middle of the squat's clicking could end a meet. The coin counter and REWARDS stay away for the whole
	meet (MenuKeys.setInMeet); coins earned show beside the strip for a moment.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local LiftAttemptConfig = require(ConfigFolder:WaitForChild("LiftAttemptConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))
local LocalMeetRemotes = require(MeetFolder:WaitForChild("LocalMeetRemotes"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIMotion = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIMotion"))
local UIScreen = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIScreen"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
local GymRecordAnnouncer = require(script.Parent:WaitForChild("GymRecordAnnouncer"))
-- A made lift's moment on the banner: its pop, tier look and sparks (display only).
local LiftJuice = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftJuice"))
local MeetPanelParts = require(script.Parent:WaitForChild("MeetPanelParts"))
local MeetChoiceMath = require(script.Parent:WaitForChild("MeetChoiceMath"))
local MeetChooser = require(script.Parent:WaitForChild("MeetChooser"))
local MeetResultsCard = require(script.Parent:WaitForChild("MeetResultsCard"))
local MeetStrip = require(script.Parent:WaitForChild("MeetStrip"))
local C = UIStyle.Colours
local P = MeetPanelParts.Colours

local MockMeetUI = {}

export type Handlers = {
	leave: () -> (),
	-- A place's row, a share of the max, - or +: choose exactly `kg`.
	set: (kg: number) -> (),
	-- The weight box's text changed; `submit` when the player pressed Enter.
	typed: (text: string, submit: boolean) -> (),
	confirm: () -> (),
	lift: () -> (),
}

-- What differs between the meets that use this screen (the Local meet passes its own).
export type Options = {
	guiName: string,
	tag: string,
	-- The lifter's turn runs as MeetLiftMoment: nothing over the view from the walk out until the verdict.
	liftMoment: boolean?,
	-- False: no LEAVE bar on a phone (the meets in a venue, where LEAVE withdraws the lifter and the venue's EXIT sign is
	-- the way out; user 2026-11-18, accidental taps). The Mock Meet's private room keeps it: LEAVE is its only way out.
	leaveOnPhone: boolean?,
}

local MOCK_MEET_OPTIONS: Options = { guiName = "MockMeet", tag = "MOCK MEET" }

export type Ui = {
	gui: ScreenGui,
	draw: (state: MockMeetRemotes.MeetState?, chosenKg: number?, problem: string?) -> (),
	-- Everyone's places, for the strip and the verdict (a meet with other lifters).
	setStandings: (standings: LocalMeetRemotes.Standings?) -> (),
	coins: (change: number, reason: string) -> (),
	setTimer: (secondsLeft: number?) -> (),
	notice: (text: string) -> (),
}

-- The card at the bottom, by what is on it. A phone gets a smaller one with the same size of words (user 2026-12-21, two
-- phone pictures: "the panels are huge tho for mobile it takes up a lottt of space").
local TOUCH = UIStyle.isTouchOnly()
local CARD_W, CARD_PAD = if TOUCH then 440 else 640, if TOUCH then 16 else 24
local CARD_SHORT, CARD_GAINS, CARD_LIFT = if TOUCH then 130 else 150, if TOUCH then 156 else 196, if TOUCH then 194 else 214
local STEP_W, TIMER_W = if TOUCH then 236 else 302, if TOUCH then 88 else 112
local BANNER_Y, BANNER_H, BANNER_TEXT = if TOUCH then 24 else 32, if TOUCH then 46 else 66, if TOUCH then 34 else 44
local LAMP, LAMP_STEP = if TOUCH then 20 else 28, if TOUCH then 27 else 36
-- Under the banner.
local UNDER_Y = if TOUCH then 78 else 108
local TILES, TILE_H = if TOUCH then 3 else 4, 66
-- The end of a meet lists what it gave, two to a row.
local EARNED_ROWS, EARNED_H = 7, 33
-- (a phone draws the list in a wider card and a little bigger: its lines came out 5 to 8 points high, Studio 2026-12-28)
local EARNED_W, EARNED_GROWN = if TOUCH then 660 else CARD_W, if TOUCH then 1.25 else 1
-- The small bar left when it is folded.
local BAR_W, BAR_H = if TOUCH then 264 else 330, if TOUCH then 44 else 54
-- A phone shrinks every screen to under half size: the chooser is drawn a little bigger there.
local PHONE_CHOOSER = 1.25 -- (1.12 until 2026-12-28: its small words came out 7 to 9 points high)
-- LIFT sits near where LOCK IN was: it ignores clicks this long after it appears, so a double click can't start the lift.
local LIFT_ARM_SECONDS = 0.8

local text, frame, slant = MeetPanelParts.text, MeetPanelParts.frame, MeetPanelParts.slant
local CENTER = Enum.TextXAlignment.Center
local kgText = MeetPanelParts.kg

function MockMeetUI.build(handlers: Handlers, options: Options?): Ui
	local look = options or MOCK_MEET_OPTIONS
	local gui = Instance.new("ScreenGui")
	gui.Name = look.guiName
	UIStyle.fitToScreen(gui) -- shrink on short screens so nothing overlaps
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	UIMotion.hoverAll(gui)
	local touch = TOUCH

	-- ------------------------------------------------ where you stand, leave
	local strip = MeetStrip.build(gui, "Strip")
	strip.holder.Visible = false
	local leave = UIStyle.exitButton(gui, "Leave", "LEAVE", UDim2.new(1, -194, 0, 22), handlers.leave, true)
	if look.leaveOnPhone == false and touch then
		leave.Visible = false
		-- (MockMeetController shows the screen's pieces as a meet starts: this one it leaves hidden)
		leave:SetAttribute("HiddenOnPhone", true)
	end
	local function showLeave(on: boolean)
		leave.Visible = on and leave:GetAttribute("HiddenOnPhone") ~= true
	end

	-- ------------------------------------------------ choosing, and the card
	-- (one holder for both: MeetChalkShot frames the lifter clear of it, LocalMeetAwards hides it for the awards)
	local action = Instance.new("Frame")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.AnchorPoint = Vector2.new(0.5, 1)
	local actionFoot = if touch then -10 else -24
	action.Position = UDim2.new(0.5, 0, 1, actionFoot)
	action.Size = UDim2.fromOffset(CARD_W, CARD_SHORT)
	action.Visible = false
	action.Parent = gui

	local chooserGrown = if touch then PHONE_CHOOSER else 1
	local choose = frame(action, "Choose", 0, 0, 10, 10)
	if touch then
		local bigger = Instance.new("UIScale")
		bigger.Name = "Phone"
		bigger.Scale = PHONE_CHOOSER
		bigger.Parent = choose
	end
	local chooser = MeetChooser.build(choose, { set = handlers.set, typed = handlers.typed, confirm = handlers.confirm })
	choose.Size = UDim2.fromOffset(chooser.size.X, chooser.size.Y)

	local show = frame(action, "Show", 0, 0, CARD_W, CARD_SHORT)
	local card = MeetPanelParts.panel(show, "Card", CARD_W, CARD_SHORT)
	local showScale = Instance.new("UIScale")
	showScale.Name = "Earned"
	showScale.Parent = show
	local stepX = if touch then 15 else 29
	local stepEdge = slant(card.body, "StepEdge", stepX - 3, -22, STEP_W + 6, 40, P.yellow, 12)
	local step = slant(card.body, "Step", stepX, -20, STEP_W, 36, P.ink, 11)
	stepEdge.ZIndex, step.ZIndex = 4, 5
	local stepText = text(step, "Text", if touch then 12 else 18, 0, STEP_W - (if touch then 24 else 36), 36, 22, P.white, CENTER)
	stepText.ZIndex = 5
	local timer = slant(card.body, "Timer", CARD_W - (if touch then 18 else 34) - TIMER_W, -20, TIMER_W, 42, P.yellow, 12)
	timer.ZIndex = 5
	local timerText = text(timer, "Text", 10, 2, TIMER_W - 20, 38, 28, P.ink, CENTER)
	timerText.ZIndex = 5
	local bannerW = CARD_W - 2 * CARD_PAD
	local banner = frame(card.body, "Banner", CARD_PAD, BANNER_Y, bannerW, BANNER_H, C.white)
	banner.Rotation = -1.2
	local bannerText = text(banner, "Text", 18, 4, bannerW - 36, BANNER_H - 8, BANNER_TEXT, P.ink, CENTER)
	-- (the room the referees' lights take)
	local lampsW = 3 * LAMP_STEP + 18
	-- The referees' lights, at the banner's right end.
	-- (on a dark plate, as the real thing: white lamps on the white GOOD LIFT banner and red ones on the red NO LIFT banner
	--  were three empty rings, play test 2026-12-29)
	local plate = frame(banner, "Lights", bannerW - lampsW - 8, 5, 3 * LAMP_STEP + 10, BANNER_H - 10, P.ink)
	local plateRound = Instance.new("UICorner")
	plateRound.CornerRadius = UDim.new(0.5, 0)
	plateRound.Parent = plate
	local lamps: { Frame } = {}
	for index = 1, 3 do
		local lamp = frame(banner, "Lamp_" .. index, bannerW - lampsW + (index - 1) * LAMP_STEP, (BANNER_H - LAMP) / 2, LAMP, LAMP,
			P.white)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = lamp
		UIStyle.stroke(lamp, P.white, 2)
		lamps[index] = lamp
	end
	-- (two lines on a phone)
	local sub = text(card.body, "Sub", CARD_PAD, if touch then UNDER_Y - 2 else UNDER_Y, bannerW, if touch then 42 else 26, 19,
		P.white, CENTER, true)
	-- What the lift gained: four tiles (three on a phone, where the weight is in the tag above).
	local tiles: { { back: Frame, value: TextLabel, name: TextLabel } } = {}
	for index = 1, TILES do
		local w = (bannerW + (TILES - 1) * 6) / TILES
		local back = slant(card.body, "Gain_" .. index, CARD_PAD + (index - 1) * (w - 6), UNDER_Y, w, TILE_H, P.row, 12)
		local value = text(back, "Value", 12, if touch then 3 else 6, w - 24, if touch then 28 else 34, 26, P.white, CENTER)
		value.RichText = true
		tiles[index] = { back = back, value = value,
			name = text(back, "Name", if touch then 6 else 12, if touch then 32 else 41, w - (if touch then 12 else 24),
				if touch then 29 else 19, if touch then 24 else 15, P.muted, CENTER, true) }
	end
	-- The end of a meet with others has its own simple card on its own screen (MeetResultsCard): nothing of the meet beside it.
	local resultsShown = false
	-- What the whole meet gave (the place, coins, new maxes, titles): each on its own bar.
	local earned: { { back: Frame, label: TextLabel } } = {}
	for index = 1, EARNED_ROWS * 2 do
		local w = (EARNED_W - 2 * CARD_PAD) / 2
		local back = slant(card.body, "Earned_" .. index, CARD_PAD + ((index - 1) % 2) * (w - 2),
			UNDER_Y + ((index - 1) // 2) * EARNED_H, w, EARNED_H - 5, P.row, 8)
		earned[index] = { back = back, label = text(back, "Text", 14, 2, w - 28, EARNED_H - 9, 18, P.white, CENTER) }
	end
	local liftArmedAt = 0
	local liftButton = MeetPanelParts.button(card.body, "Lift", CARD_PAD, if touch then 124 else 140, bannerW, 56, function()
		if os.clock() >= liftArmedAt then
			handlers.lift()
		end
	end, 1.015)
	local liftFill = slant(liftButton, "Fill", 0, 0, bannerW, 56, P.yellow, 15)
	text(liftButton, "Text", 40, 0, bannerW - 80, 56, 32, P.ink, CENTER).Text = "LIFT!"
	UIStyle.cue(liftButton, "chevron", UDim2.fromOffset(bannerW - 62, 16), 24, P.ink)

	-- The - / + every menu has (user 2026-11-05: "make sure they can close out any menu they want and open it back up"):
	-- closed, only a small bar with the time left stays. A new weight choice or the meet's end opens it again.
	local folded = false
	local foldSize = if touch then 58 else 40
	local fold = MeetPanelParts.button(action, "Collapse", 0, 0, foldSize, foldSize, function() end, 1.08)
	fold.ZIndex = 8
	-- (on a phone it looks smaller than the room a finger gets)
	local foldLook = 40
	local foldIn = (foldSize - foldLook) / 2
	local foldFill = frame(fold, "Fill", foldIn, foldIn, foldLook, foldLook, P.yellow)
	foldFill.ZIndex = 8
	UIStyle.stroke(foldFill, P.white, 2)
	local foldText = text(fold, "Sign", foldIn, foldIn, foldLook, foldLook - 3, 34, P.ink, CENTER)
	foldText.ZIndex = 9
	local bar = frame(action, "Folded", 0, 0, BAR_W, BAR_H)
	slant(bar, "Edge", 0, 0, BAR_W, BAR_H, P.yellow, 14)
	slant(bar, "Back", 3, 3, BAR_W - 6, BAR_H - 6, P.ink, 13).ZIndex = 2
	local barText = text(bar, "Text", 22, 3, BAR_W - 44, BAR_H - 6, 23, P.white, CENTER)
	barText.ZIndex = 3
	bar.Visible = false

	-- ------------------------------------------------ drawing
	local ui = {} :: Ui
	ui.gui = gui

	-- A notice is a line of the pop-up at the top of the screen, like the Regional and gym record news.
	ui.notice = function(message: string)
		GymRecordAnnouncer.note(message)
	end

	local current: MockMeetRemotes.MeetState? = nil
	local standings: LocalMeetRemotes.Standings? = nil
	ui.coins = function(change: number, reason: string)
		-- (the finished meet's card has them)
		if not (standings and standings.final) and not MeetResultsCard.isOpen() then
			strip.coins(change, reason)
		end
	end
	-- As it was when the lifter walked out, so the verdict can say what the lift changed.
	local before: { total: number, points: number, place: number? }? = nil

	local function myPlace(): number?
		local field, index = MeetChoiceMath.field(standings, Players.LocalPlayer.UserId)
		return if index then field[index].place else nil
	end

	-- The - / + while the panel is open: left of the time; on a phone's card without a time, in its corner.
	local function placeFold()
		local choosing = current ~= nil and current.phase == "Choose"
		local w, grown = action.Size.X.Offset, if choosing then chooserGrown else 1
		if folded then
			return
		elseif not touch then
			fold.Position = UDim2.fromOffset(w - 160 * grown - foldSize / 2, 0)
		else
			fold.Position = UDim2.fromOffset(w - (if choosing then 158 elseif timer.Visible then 136 else 46) * grown, 0)
		end
	end

	ui.setTimer = function(secondsLeft: number?)
		chooser.setTimer(secondsLeft)
		local had = timer.Visible
		timer.Visible = secondsLeft ~= nil
		if touch and had ~= timer.Visible then
			placeFold()
		end
		if secondsLeft then
			local whole = math.max(0, math.ceil(secondsLeft))
			local clock = string.format("%d:%02d", whole // 60, whole % 60)
			timerText.Text = clock
			timer.BackgroundColor3 = if whole <= 10 then P.redFill else P.yellow
			timerText.TextColor3 = if whole <= 10 then P.white else P.ink
			barText.Text = (if current and current.phase == "Choose" then "PICK YOUR WEIGHT  " else "") .. clock
		else
			barText.Text = "SHOW"
		end
	end

	-- The holder's size and place, for what is on it now.
	local cardHeight = CARD_SHORT
	local cardWidth, cardGrown = CARD_W, 1
	local function place()
		local choosing = current ~= nil and current.phase == "Choose"
		choose.Visible = choosing and not folded
		show.Visible = not choosing and not folded
		bar.Visible = folded
		foldText.Text = if folded then "+" else "–"
		MenuKeys.setChoosing(choosing and not folded)
		local w = if choosing then chooser.size.X * chooserGrown else cardWidth * cardGrown
		local h = if choosing then chooser.size.Y * chooserGrown else cardHeight * cardGrown
		-- At a meet in a hall it sits on the right, so the lifter chalking up shows beside it (MeetChalkShot, user
		-- 2026-11-06); in the Mock Meet's room in the middle.
		if choosing and look.liftMoment then
			action.AnchorPoint = Vector2.new(1, 0.5)
			action.Position = UDim2.new(1, if touch then -12 else -24, 0.5, if touch then 10 else 24)
		elseif choosing then
			action.AnchorPoint = Vector2.new(0.5, 0.5)
			action.Position = UDim2.new(0.5, 0, 0.5, if touch then 10 else 24)
		else
			action.AnchorPoint = Vector2.new(0.5, 1)
			action.Position = UDim2.new(0.5, 0, 1, actionFoot)
		end
		action.Size = UDim2.fromOffset(w, h)
		if folded then
			bar.Position = UDim2.fromOffset(w - BAR_W - foldSize - 8, if choosing then 0 else h - BAR_H)
			fold.Position = UDim2.new(0, w - foldSize / 2, 0, (if choosing then 0 else h - BAR_H) + BAR_H / 2)
		else
			placeFold()
		end
	end
	fold.Activated:Connect(function()
		folded = not folded
		place()
	end)

	local function setBanner(words: string, background: Color3, ink: Color3)
		bannerText.Text = words
		banner.BackgroundColor3 = background
		bannerText.TextColor3 = ink
	end
	local function coloured(words: string, colour: Color3): string
		return string.format('<font color="#%s">%s</font>', colour:ToHex(), words)
	end

	-- What the lift did: the weight, the place, the points and the total, or after a miss what is left.
	local function drawGains(state: MockMeetRemotes.MeetState)
		local good = state.verdict == "GoodLift"
		local was = before
		local total = MeetChoiceMath.total(state)
		local points = MeetChoiceMath.points(state, total)
		local left = MeetConfig.AttemptsPerLift - (state.attemptNumber or 1)
		local now = myPlace()
		local cells: { { any } } = {}
		if not touch then
			table.insert(cells, { kgText(state.declaredKg or 0) .. " KG", string.upper(state.lift or "") })
		end
		if now then
			local from = was and was.place
			table.insert(cells, {
				if from and from ~= now then MeetPanelParts.ordinal(from) .. " &gt; "
						.. coloured(MeetPanelParts.ordinal(now), if now < from then P.green else P.red)
					else MeetPanelParts.ordinal(now),
				if from == now then "SAME PLACE" else "PLACE NOW" })
		end
		if good then
			local pointsUp = points - (if was then was.points else 0)
			local totalUp = total - (if was then was.total else 0)
			table.insert(cells, { if pointsUp > 0.005 then coloured(string.format("+%.2f", pointsUp), P.green)
				else string.format("%.2f", points), if pointsUp > 0.005 then "POINTS" else "POINTS (SAME)" })
			table.insert(cells, { if totalUp > 0 then coloured("+" .. kgText(totalUp) .. " KG", P.green)
				else kgText(total) .. " KG", if totalUp > 0 then "TOTAL" else "TOTAL (SAME)" })
		else
			table.insert(cells, { kgText(total) .. " KG", "TOTAL" })
		end
		if #cells < TILES then
			table.insert(cells, { tostring(left), if left == 1 then "ATTEMPT LEFT" else "ATTEMPTS LEFT" })
		end
		for index, tile in ipairs(tiles) do
			local cell = cells[index]
			tile.back.Visible = cell ~= nil
			if cell then
				tile.value.Text, tile.name.Text = cell[1], cell[2]
			end
		end
	end

	ui.setStandings = function(newStandings: LocalMeetRemotes.Standings?)
		standings = newStandings
		strip.draw(current, standings)
		if current and current.phase == "Result" then
			drawGains(current)
		end
	end

	-- The server's line about the finished meet, as its separate pieces.
	local function isStat(piece: string): boolean
		return string.find(piece, " NUMBER %+") ~= nil or string.find(piece, " TECHNIQUE %+") ~= nil
	end
	local function earnedPieces(note: string?): { string }
		local pieces: { string } = {}
		for _, piece in ipairs(string.split(note or "", "  ·  ")) do
			-- (the server's sentences cut to what fits a bar)
			-- ("Squat CN 25.0 → 27.5 kg": what the Competition Number went up by)
			local words = string.gsub(piece, "^(%a+) CN ([%d%.]+) → ([%d%.]+) kg$", function(lift: string, from: string, to: string): string
				return string.format("%s NUMBER +%.1f KG", string.upper(lift), (tonumber(to) or 0) - (tonumber(from) or 0))
			end)
			words = string.gsub(words, "^(%a+) technique (%+[%d%.]+)$", function(lift: string, much: string): string
				return string.format("%s TECHNIQUE %s", string.upper(lift), much)
			end)
			words = string.gsub(words, "^(%+%d+) State points.-: QUALIFIED.*$", "QUALIFIED FOR STATE!")
			words = string.gsub(words, "^(%+%d+) State points.-: (%d+ / %d+).*$", "%1 STATE POINTS  (%2)")
			words = string.gsub(words, "^BOND (%+%d+).*$", "COACH BOND %1")
			-- ("... Your medal is in your INVENTORY." is too long for a bar)
			words = string.gsub(words, "%s*%(?[Yy]our medal is in your INVENTORY%)?%.?", "  +MEDAL")
			words = string.gsub(words, "%s*%(?[Yy]our trophy is in your INVENTORY%)?%.?", "  +TROPHY")
			words = string.gsub(words, "%s*%(?[Yy]our medal and trophy are in your INVENTORY%)?%.?", "  +MEDAL +TROPHY")
			if words ~= "" then
				table.insert(pieces, words)
			end
		end
		-- The stats stand before the coins (user 2026-12-28: "letting players know how much stats you get not just coins").
		local coins = 1
		while coins <= #pieces and not string.find(pieces[coins], "COINS") do
			coins += 1
		end
		for index = coins + 1, #pieces do
			if isStat(pieces[index]) then
				table.insert(pieces, coins, table.remove(pieces, index) :: string)
				coins += 1
			end
		end
		for index = #pieces, EARNED_ROWS * 2 + 1, -1 do
			table.remove(pieces, index)
		end
		return pieces
	end

	-- Bumped by every new phase, so a delayed reveal never shows an old one.
	local phaseToken = 0
	local lastPhase = ""
	ui.draw = function(state: MockMeetRemotes.MeetState?, chosenKg: number?, problem: string?)
		if state == nil then
			current = nil
			MenuKeys.setChoosing(false)
			resultsShown = false
			strip.draw(nil, nil)
			return
		end
		local fresh = state ~= current and state.phase ~= lastPhase
		current = state
		if state.phase == "Ready" or state.phase == "Lifting" then
			local total = MeetChoiceMath.total(state)
			if fresh and lastPhase ~= "Ready" then
				before = { total = total, points = MeetChoiceMath.points(state, total), place = myPlace() }
			end
		end
		strip.draw(state, standings)
		if fresh and (state.phase == "Choose" or state.phase == "Done") then
			folded = false
		end
		-- (screens never overlap: a menu left open closes as the meet starts, and as each choice opens)
		if fresh and (state.phase == "WeighIn" or state.phase == "Choose") then
			UIScreen.closeOpen()
			MenuKeys.closeMenus()
		end
		-- The final standings open by themselves, once the awards are over (Studio 2026-12-20: open during them, they covered
		-- 2nd place on the podium). A new meet starts with the strip small.
		if fresh and state.phase == "Done" then
			strip.setOpen(false)
			task.spawn(function()
				-- Over: the camera is back with the player, or the close look at the winner is done and it shows the whole
				-- stage again (LocalMeetAwards), where the podium stands clear of the table. Only counted while this screen
				-- shows: the end scene before the awards switches it off.
				local AWARDS = LocalMeetConfig.Awards
				local closeUpDone = AWARDS.WideShotSeconds + AWARDS.CloseUpSeconds + AWARDS.GlideSeconds
				local calm, seen = 0, 0
				while current == state and calm < 1.5 and seen < closeUpDone do
					local camera = Workspace.CurrentCamera
					local mine = camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable
					calm = if gui.Enabled and mine then calm + 0.25 else 0
					seen += if gui.Enabled and not mine then 0.25 else 0
					task.wait(0.25)
				end
				if current == state and not resultsShown then
					strip.setOpen(standings ~= nil)
				end
			end)
		elseif fresh and state.phase == "WeighIn" then
			strip.setOpen(false)
		elseif fresh and touch and (state.phase == "Ready" or state.phase == "Result") then
			-- (a phone: a table opened while waiting closes for the lifter's own turn)
			strip.setOpen(false)
		end

		-- The end of a meet with others is its own card, and nothing else shows until it is closed.
		local pieces = if state.phase == "Done" then earnedPieces(state.note) else {}
		if state.phase ~= "Done" then
			resultsShown = false
			MeetResultsCard.newMeet()
		else
			resultsShown = state.total ~= nil and string.find(pieces[1] or "", "PLACE") ~= nil
			if resultsShown then
				MeetResultsCard.offer(tonumber(string.match(pieces[1], "^%d+")), state.total, pieces)
			end
		end

		-- What may be on the screen now.
		local liftName = string.upper(state.lift or "")
		local function reveal(on: boolean)
			action.Visible = on and not resultsShown
			-- (a phone has no room for the strip beside the chooser: it covered the lifter's head)
			-- (nor does anything stand beside a finished meet's card)
			strip.holder.Visible = on and not (touch and state.phase == "Choose") and not resultsShown
			showLeave(on)
		end
		if fresh then
			phaseToken += 1
			local token = phaseToken
			if state.phase == "Lifting" or (state.phase == "Ready" and look.liftMoment) then
				reveal(false)
			elseif state.phase == "Result" then
				reveal(false)
				task.delay(LiftAttemptConfig.ResultHoldSeconds, function()
					-- (a celebration's cinematic may still have this screen away: it comes with the screen)
					while phaseToken == token and not gui.Enabled do
						task.wait(0.1)
					end
					if phaseToken == token then
						reveal(true)
					end
				end)
			else
				reveal(true)
			end
			if state.phase == "Ready" then
				liftArmedAt = os.clock() + LIFT_ARM_SECONDS
				MeetPanelParts.fade(liftFill, 0.55)
				task.delay(LIFT_ARM_SECONDS, function()
					MeetPanelParts.fade(liftFill, 0)
				end)
			end
		end
		lastPhase = state.phase

		if state.phase == "Choose" then
			chooser.draw(state, chosenKg, problem)
			place()
			return
		end

		-- The card.
		local attemptText = string.format("%s  ·  ATTEMPT %d", liftName, state.attemptNumber or 1)
		local gains = state.phase == "Result"
		-- The Local meet starts the lift by itself once the lifter is set up (`autoLift`, user 2026-11-01): no LIFT.
		local pressLift = state.phase == "Ready" and not state.autoLift
		local listing = #pieces > 2
		cardHeight = if gains then CARD_GAINS elseif pressLift then CARD_LIFT
			elseif listing then UNDER_Y + math.ceil(#pieces / 2) * EARNED_H + 14 else CARD_SHORT
		cardWidth, cardGrown = if listing then EARNED_W else CARD_W, if listing then EARNED_GROWN else 1
		card.resize(cardWidth, cardHeight)
		show.Size = UDim2.fromOffset(cardWidth, cardHeight)
		showScale.Scale = cardGrown
		local across = cardWidth - 2 * CARD_PAD
		banner.Size = UDim2.fromOffset(across, BANNER_H)
		liftButton.Visible = pressLift
		sub.Visible = not gains and not listing
		for index, bar in ipairs(earned) do
			local piece = if listing then pieces[index] else nil
			bar.back.Visible = piece ~= nil
			if piece then
				bar.label.Text = string.upper(piece)
				bar.label.TextColor3 = if isStat(piece) then P.green elseif string.find(piece, "COINS") then P.yellow else P.white
			end
		end
		for _, tile in ipairs(tiles) do
			tile.back.Visible = gains
		end
		local lights = if gains then state.lights else nil
		for index, lamp in ipairs(lamps) do
			lamp.Visible = lights ~= nil
			local white = lights ~= nil and lights[index] == "White"
			lamp.BackgroundColor3 = if white then P.white else P.redFill
		end
		plate.Visible = lights ~= nil
		bannerText.Size = UDim2.fromOffset(across - 36 - (if lights then lampsW else 0), BANNER_H - 8)
		if state.phase == "WeighIn" then
			stepText.Text = state.stepTag or state.meetTitle or look.tag
			setBanner(state.banner or string.format("%.1f KG", state.bodyweightKg), C.white, C.ink)
			sub.Text = state.note or string.format("You lift in the %s class today.", state.classLabel)
		elseif state.phase == "Ready" then
			-- (a coach's trial counts its lifts in the tag: "SQUAT TRIAL  ·  4 / 10")
			stepText.Text = state.stepTag or attemptText
			setBanner("BAR LOADED  ·  " .. kgText(state.declaredKg or 0) .. " KG", C.white, C.ink)
			sub.Text = if state.autoLift then "Walk out to the bar. Wait for the referee's command."
				else "Your coach is watching. Press LIFT when you are ready."
		elseif state.phase == "Result" then
			stepText.Text = state.stepTag or (if touch
				then string.format("%s %d  ·  %s KG", liftName, state.attemptNumber or 1, kgText(state.declaredKg or 0))
				else attemptText)
			local good = state.verdict == "GoodLift"
			-- (a place that no longer holds isn't claimed: the others lift at the same time, and the card said "TAKES THE LEAD!"
			-- over "3RD", two-player test 2026-12-29)
			local placeNow, claim = myPlace(), state.moment
			if placeNow and typeof(claim) == "string" and (claim == "TAKES THE LEAD!" and placeNow ~= 1
				or string.sub(claim, 1, 6) == "UP TO " and claim ~= "UP TO " .. MeetPanelParts.ordinal(placeNow) .. "!") then
				state.moment = nil
			end
			-- A Local meet's good lift that did something says so ("NEW BEST!", GAME_DESIGN §37.5).
			setBanner(if good then state.moment or "GOOD LIFT" else "NO LIFT", if good then C.white else C.red,
				if good then C.ink else C.white)
			drawGains(state)
			-- (a best turns gold, a record purple, with sparks: LiftJuice, user-approved 2026-12-20)
			if fresh then
				LiftJuice.decorateMoment(banner, bannerText, state)
			end
		elseif state.phase == "Waiting" then
			stepText.Text = state.stepTag or attemptText
			setBanner(state.banner or (if state.declaredKg then kgText(state.declaredKg) .. " KG LOCKED IN" else "PASSED"),
				C.white, C.ink)
			sub.Text = state.note or "Waiting for the other lifters."
		elseif state.phase == "Done" then
			stepText.Text = state.stepTag or "MEET OVER"
			if state.banner then
				local good = not state.bombedOut
				setBanner(state.banner, if good then C.yellow else C.red, if good then C.ink else C.white)
			else
				setBanner(if state.total then "TOTAL  " .. kgText(state.total) .. " KG" else "BOMBED OUT",
					if state.total then C.white else C.red, if state.total then C.ink else C.white)
			end
			local best = state.best or {}
			local parts = {}
			for _, lift in ipairs(MeetConfig.LiftOrder) do
				table.insert(parts, string.format("%s %s", string.upper(lift), if best[lift] then kgText(best[lift]) else "—"))
			end
			-- The server saves only a meet with a total (GAME_DESIGN 33.3b). A Local meet sends its place as the note.
			sub.Text = state.note or (table.concat(parts, "   ·   ")
				.. (if state.total then "     (proven lifts saved)" else "     (a bomb-out saves nothing)"))
		end
		place()
	end

	return ui
end

return MockMeetUI
