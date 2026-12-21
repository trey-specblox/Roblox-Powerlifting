--!strict
--[[
	MockMeetUI
	Client / Meet

	Draws the Mock Meet on the player's screen from the server's state
	(MockMeetRemotes.MeetState); it decides nothing. MockMeetController owns it
	and wires its buttons and the weight box to the remotes. Built entirely from
	UIStyle, the game's one look. The Local meet uses the same screen with its
	own title (Options), plus a "Waiting" step, the referees' lights and a note.

		top left       the MOCK MEET tag
		top middle     notices, as a line of the top pop-up (GymRecordAnnouncer.note, user 2026-11-18)
		top right      LEAVE
		right          the SCORECARD panel: 3 lifts x 3 attempts, the class, the total
		bottom middle  the action panel: the weigh-in, the weight choice, LIFT,
		               the verdict, the result

	CHOOSING A WEIGHT (user 2026-10-29: "make this menu easier to read ... for
	new players"): the panel grows and shows YOUR CNs (all three, this lift's
	lit), this lift's attempts so far, the weight box (type a weight, Enter or
	CONFIRM), big lines for its % of CN, the jump from the last attempt and the
	allowed range, and QUICK PICK buttons with a % of CN and its kg: every
	button a different weight the lifter is allowed (AttemptChoice.quickPicks).

	NO OVERLAP WITH THE LIFT (user 2026-10-28: "UIs overlap ... a BIG no"). The
	lift's minigames and their own verdict use the middle of the screen. The
	action panel hides while a lift runs AND while the lift's own verdict is
	still showing (LiftAttemptConfig.ResultHoldSeconds); only then does the
	meet's verdict appear.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local LiftAttemptConfig = require(ConfigFolder:WaitForChild("LiftAttemptConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local AttemptChoice = require(MeetFolder:WaitForChild("AttemptChoice"))
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))
local MockMeetConfig = require(ConfigFolder:WaitForChild("MockMeetConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIMotion = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIMotion"))
local GymRecordAnnouncer = require(script.Parent:WaitForChild("GymRecordAnnouncer"))
-- A made lift's moment on the banner: its pop, tier look and sparks (display only).
local LiftJuice = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftJuice"))
local C = UIStyle.Colours

local MockMeetUI = {}

export type Handlers = {
	leave: () -> (),
	-- A QUICK PICK button: choose exactly `kg`.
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
	sub: string,
	-- The lifter's turn runs as MeetLiftMoment: no scorecard or bottom panel over the view until the verdict.
	liftMoment: boolean?,
	-- False: no LEAVE bar on a phone (the meets in a venue, where LEAVE withdraws the lifter and the venue's EXIT sign is
	-- the way out; user 2026-11-18, accidental taps). The Mock Meet's private room keeps it: LEAVE is its only way out.
	leaveOnPhone: boolean?,
}

local MOCK_MEET_OPTIONS: Options = { guiName = "MockMeet", tag = "MOCK MEET", sub = "PRIVATE ROOM  ·  COACH WATCHING" }

export type Ui = {
	gui: ScreenGui,
	draw: (state: MockMeetRemotes.MeetState?, chosenKg: number?, problem: string?) -> (),
	setTimer: (secondsLeft: number?) -> (),
	notice: (text: string) -> (),
}

local ACTION_WIDTH, ACTION_TALL, ACTION_SHORT = 520, 230, 170
-- While choosing a weight the panel is bigger, so everything in it can be read at a glance.
local CHOOSE_WIDTH, CHOOSE_TALL = 660, 380
-- THE RACE block (Local meet): the choose panel grows by this much to fit it above CONFIRM.
local RACE_TALL = 94
-- The QUICK PICK buttons (their weights: AttemptChoice.quickPicks).
local QUICK_PICK_COUNT = 8
local WEIGHT_STEP_KG = MockMeetConfig.WeightStepKg
-- LIFT sits where CONFIRM was: it ignores clicks this long after it appears, so a double click cannot start the lift.
local LIFT_ARM_SECONDS = 0.8

local function kgText(kg: number): string
	return if kg == math.floor(kg) then string.format("%d", kg) else string.format("%.1f", kg)
end

-- The referees' lights as coloured dots for a RichText label ("White" or "Red" each).
local function lightDots(lights: { string }): string
	local dots = {}
	for _, light in ipairs(lights) do
		local colour = if light == "White" then C.white else C.red
		table.insert(dots, string.format('<font color="#%s">●</font>', colour:ToHex()))
	end
	return table.concat(dots, "  ")
end

-- The meet's name sits in the top-left corner, where the coins badge (CoinCounter) is too. The badge is hidden on the
-- lifter's turn (MenuKeys) but not while they wait, and then one covered the other (2026-12-10). While the badge is on,
-- the name stands beside it; while a "+150 COINS" line rises there, it steps off the screen for those two seconds.
-- (It slides inside its holder: UIStyle.fitToScreen places the holder, and MockMeetController and draw() show or hide it.)
local TITLE_BESIDE_COINS, TITLE_AWAY = 166, -900
local function keepClearOfCoins(gui: ScreenGui, slide: Frame)
	local connections: { RBXScriptConnection } = {}
	local function watch(coins: Instance)
		if not coins:IsA("ScreenGui") then
			return
		end
		local pops = coins:WaitForChild("Pops", 10)
		local function place()
			local left = if not coins.Enabled then 0
				elseif pops and pops:FindFirstChildWhichIsA("GuiObject") then TITLE_AWAY
				else TITLE_BESIDE_COINS
			slide.Position = UDim2.fromOffset(left, 0)
		end
		table.insert(connections, coins:GetPropertyChangedSignal("Enabled"):Connect(place))
		if pops then
			table.insert(connections, pops.ChildAdded:Connect(place))
			table.insert(connections, pops.ChildRemoved:Connect(place))
		end
		place()
	end
	gui.Destroying:Connect(function()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
	end)
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local coins = playerGui:WaitForChild("Coins", 60)
		if coins then
			watch(coins)
		end
	end)
end

function MockMeetUI.build(handlers: Handlers, options: Options?): Ui
	local look = options or MOCK_MEET_OPTIONS
	local gui = Instance.new("ScreenGui")
	gui.Name = look.guiName
	UIStyle.fitToScreen(gui) -- shrink on short screens so nothing overlaps
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	-- (the UI overhaul, user 2026-11-29: animated screens) every button on the meet's screens lifts under the mouse and
	-- springs when pressed (UIMotion); nothing on the cards moves or changes size otherwise
	UIMotion.hoverAll(gui)

	-- ------------------------------------------------ title, notice, leave
	local title = Instance.new("Frame")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(24, 18)
	title.Size = UDim2.fromOffset(260, 70)
	title.Parent = gui
	local slide = Instance.new("Frame")
	slide.Name = "Slide"
	slide.BackgroundTransparency = 1
	slide.Size = UDim2.fromScale(1, 1)
	slide.Parent = title
	local meetTitle = UIStyle.titleTag(slide, "Tag", look.tag, UDim2.fromOffset(0, 0), UDim2.fromOffset(230, 44), nil, "star")
	UIStyle.label(slide, "Sub", UDim2.fromOffset(16, 48), UDim2.fromOffset(200, 18), C.yellow, UIStyle.heading()).Text =
		look.sub
	keepClearOfCoins(gui, slide)

	local leave = UIStyle.exitButton(gui, "Leave", "LEAVE", UDim2.new(1, -194, 0, 22), handlers.leave)
	if look.leaveOnPhone == false and UIStyle.isTouchOnly() then
		leave.Visible = false
		-- (MockMeetController shows the screen's pieces as a meet starts: this one it leaves hidden)
		leave:SetAttribute("HiddenOnPhone", true)
	end

	-- ------------------------------------------------ scorecard
	local scoreHolder, score = UIStyle.panel(gui, "Scorecard", UDim2.new(1, -350, 0.5, -130), UDim2.fromOffset(320, 252))
	UIStyle.titleTag(scoreHolder, "Tag", "SCORECARD", UDim2.fromOffset(-14, -24), UDim2.fromOffset(190, 38), nil, "corner")
	UIStyle.collapsible(scoreHolder)
	local classText = UIStyle.label(score, "Class", UDim2.fromOffset(18, 24), UDim2.new(1, -36, 0, 18), C.muted)
	local cells: { [string]: { TextLabel } } = {}
	for row, lift in ipairs(MeetConfig.LiftOrder) do
		local y = 54 + (row - 1) * 46
		local name = UIStyle.label(score, lift .. "_Name", UDim2.fromOffset(18, y + 8), UDim2.fromOffset(92, 20), C.white,
			UIStyle.heading())
		name.Text = string.upper(lift)
		UIStyle.frame(score, lift .. "_Mark", UDim2.fromOffset(18, y + 31), UDim2.fromOffset(24, 3),
			UIStyle.LiftColours[lift] or C.yellow)
		cells[lift] = {}
		for column = 1, MeetConfig.AttemptsPerLift do
			local cell = UIStyle.label(score, string.format("%s_%d", lift, column),
				UDim2.fromOffset(116 + (column - 1) * 64, y), UDim2.fromOffset(58, 36), C.muted, UIStyle.heading(),
				Enum.TextXAlignment.Center)
			cell.BackgroundTransparency = 0
			cell.BackgroundColor3 = C.empty
			local edge = UIStyle.stroke(cell, C.white, 1, 0.6)
			edge.Name = "Edge"
			local padding = Instance.new("UIPadding")
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.Parent = cell
			cells[lift][column] = cell
		end
	end
	UIStyle.frame(score, "Rule", UDim2.new(0, 18, 1, -54), UDim2.new(1, -36, 0, 2), C.white)
	local totalName = UIStyle.label(score, "TotalName", UDim2.new(0, 18, 1, -42), UDim2.fromOffset(130, 22), C.yellow,
		UIStyle.heading())
	local totalValue = UIStyle.label(score, "TotalValue", UDim2.new(1, -170, 1, -46), UDim2.fromOffset(152, 30), C.white,
		UIStyle.heading(), Enum.TextXAlignment.Right)

	-- ------------------------------------------------ the action panel
	-- Placed by its bottom middle, so it grows upward and stays centred when it changes height or shrinks.
	local actionHolder, action = UIStyle.panel(gui, "Action", UDim2.new(0.5, 0, 1, -30),
		UDim2.fromOffset(CHOOSE_WIDTH, CHOOSE_TALL))
	actionHolder.AnchorPoint = Vector2.new(0.5, 1)
	local stepTag = UIStyle.titleTag(actionHolder, "Tag", "", UDim2.fromOffset(-14, -24), UDim2.fromOffset(300, 40))
	local timer = UIStyle.frame(actionHolder, "Timer", UDim2.new(1, -92, 0, -20), UDim2.fromOffset(90, 38), C.yellow, 4)
	timer.ZIndex = 5
	local timerText = UIStyle.label(timer, "Text", UDim2.new(0, 6, 0.14, 0), UDim2.new(1, -12, 0.72, 0), C.ink,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	timerText.ZIndex = 5
	-- Next to the timer. A new weight choice or the meet's end opens it again, so neither is missed.
	local setActionOpen = UIStyle.collapsible(actionHolder, true, 100)

	-- Choose: your CNs, this lift so far, the weight box with its lines, QUICK PICK and CONFIRM.
	local choose = Instance.new("Frame")
	choose.Name = "Choose"
	choose.BackgroundTransparency = 1
	choose.Size = UDim2.fromScale(1, 1)
	choose.Parent = action

	-- YOUR CNs: one chip per lift, the lift being chosen in its colour.
	UIStyle.sectionHead(choose, "NumbersHead", "YOUR CNs", UDim2.fromOffset(22, 28), 104, nil, "bar")
	local cnChips: { [string]: { chip: Frame, text: TextLabel } } = {}
	for index, lift in ipairs(MeetConfig.LiftOrder) do
		local chip = UIStyle.frame(choose, "CN_" .. lift, UDim2.fromOffset(170 + (index - 1) * 160, 22),
			UDim2.fromOffset(150, 32), C.navyDeep)
		UIStyle.stroke(chip, C.white, 1, 0.4)
		local text = UIStyle.label(chip, "Text", UDim2.new(0, 8, 0.16, 0), UDim2.new(1, -16, 0.68, 0), C.white,
			UIStyle.heading(), Enum.TextXAlignment.Center)
		cnChips[lift] = { chip = chip, text = text }
	end
	-- This lift's attempts so far, e.g. "THIS LIFT SO FAR   1ST 25 KG GOOD".
	local historyText = UIStyle.label(choose, "History", UDim2.fromOffset(22, 66), UDim2.new(1, -44, 0, 22), C.white,
		UIStyle.heading())
	historyText.RichText = true

	-- The weight box, left.
	UIStyle.sectionHead(choose, "Prompt", "YOUR WEIGHT", UDim2.fromOffset(22, 100), 120, nil, "dots")
	local box = Instance.new("TextBox")
	box.Name = "Weight"
	box.Position = UDim2.fromOffset(22, 126)
	box.Size = UDim2.fromOffset(220, 72)
	box.BackgroundColor3 = C.navyDeep
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.Text = ""
	box.PlaceholderText = "0"
	box.PlaceholderColor3 = C.muted
	box.TextColor3 = C.white
	-- A fixed size, not TextScaled: on a phone a TextScaled box drew the typed number tiny while the keyboard was up
	-- (user 2026-11-24, iPhone screenshot: "when players go to type their number it's extremely small"). 52 fills the
	-- box's 56 inside its padding; the screen's UIScale shrinks it with the panel.
	box.TextScaled = false
	box.TextSize = 52
	box.FontFace = UIStyle.heading()
	box.TextXAlignment = Enum.TextXAlignment.Right
	box.Parent = choose
	UIStyle.stroke(box, C.white, 1, 0.4)
	local boxPadding = Instance.new("UIPadding")
	boxPadding.PaddingTop = UDim.new(0, 8)
	boxPadding.PaddingBottom = UDim.new(0, 8)
	boxPadding.PaddingRight = UDim.new(0, 10)
	boxPadding.Parent = box
	UIStyle.frame(choose, "Underline", UDim2.fromOffset(22, 198), UDim2.fromOffset(220, 3), C.yellow)
	UIStyle.label(choose, "Unit", UDim2.fromOffset(250, 150), UDim2.fromOffset(60, 40), C.yellow, UIStyle.heading()).Text = "KG"
	-- Its lines, big enough to read at a glance: the % of CN, the jump, the allowed range.
	local percentText = UIStyle.label(choose, "Percent", UDim2.fromOffset(22, 210), UDim2.fromOffset(300, 26), C.yellow,
		UIStyle.heading())
	local jumpText = UIStyle.label(choose, "Jump", UDim2.fromOffset(22, 240), UDim2.fromOffset(300, 22), C.white,
		UIStyle.heading())
	local rangeText = UIStyle.label(choose, "Range", UDim2.fromOffset(22, 266), UDim2.fromOffset(300, 22), C.muted,
		UIStyle.heading())

	-- QUICK PICK, right: a % of CN and its kg on each button.
	UIStyle.sectionHead(choose, "QuickHead", "QUICK PICK", UDim2.fromOffset(340, 100), 110, nil, "chevron")
	type Pick = { button: TextButton?, kg: number? }
	local picks: { Pick } = {}
	for index = 1, QUICK_PICK_COUNT do
		local column = (index - 1) % 2
		local row = (index - 1) // 2
		local pick: Pick = { button = nil, kg = nil }
		pick.button = UIStyle.button(choose, "Pick_" .. index, "", UDim2.fromOffset(340 + column * 152, 128 + row * 40),
			UDim2.fromOffset(144, 34), "outline", function()
				if pick.kg then
					handlers.set(pick.kg)
				end
			end)
		table.insert(picks, pick)
	end

	-- THE RACE (Local meet only, user 2026-11-01): what this weight does for your place, in plain kilograms.
	local race = UIStyle.frame(choose, "Race", UDim2.new(0, 22, 1, -60 - RACE_TALL - 8), UDim2.new(1, -44, 0, RACE_TALL),
		C.navyDeep)
	UIStyle.stroke(race, C.yellow, 2, 0)
	race.Visible = false
	UIStyle.sectionHead(race, "RaceHead", "THE RACE", UDim2.fromOffset(10, -12), 96, nil, "bar")
	-- First what you need, biggest; then what the weight in the box does; then what the others are going for.
	local raceGoal = UIStyle.label(race, "Goal", UDim2.fromOffset(12, 16), UDim2.new(1, -24, 0, 28), C.yellow,
		UIStyle.heading())
	raceGoal.RichText = true
	local raceYours = UIStyle.label(race, "Yours", UDim2.fromOffset(12, 46), UDim2.new(1, -24, 0, 20), C.white,
		UIStyle.heading())
	raceYours.RichText = true
	local raceRivals = UIStyle.label(race, "Rivals", UDim2.fromOffset(12, 68), UDim2.new(1, -24, 0, 18), C.muted,
		UIStyle.heading())

	local hint = UIStyle.label(choose, "Hint", UDim2.fromOffset(22, 296), UDim2.new(1, -44, 0, 18), C.muted)
	local confirm = UIStyle.button(choose, "Confirm", "CONFIRM", UDim2.new(0, 22, 1, -60), UDim2.new(1, -44, 0, 44),
		"primary", handlers.confirm)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box:IsFocused() then
			handlers.typed(box.Text, false)
		end
	end)
	box.FocusLost:Connect(function(enterPressed)
		handlers.typed(box.Text, enterPressed)
	end)

	-- Everything else: a big banner, a line under it and (Ready) LIFT.
	local show = Instance.new("Frame")
	show.Name = "Show"
	show.BackgroundTransparency = 1
	show.Size = UDim2.fromScale(1, 1)
	show.Parent = action
	local banner = UIStyle.frame(show, "Banner", UDim2.fromOffset(22, 32), UDim2.new(1, -44, 0, 70), C.white, -2)
	local bannerText = UIStyle.label(banner, "Text", UDim2.new(0, 14, 0.12, 0), UDim2.new(1, -28, 0.76, 0), C.ink,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	local sub = UIStyle.label(show, "Sub", UDim2.fromOffset(22, 114), UDim2.new(1, -44, 0, 22), C.white, nil,
		Enum.TextXAlignment.Center)
	local liftArmedAt = 0
	local liftButton = UIStyle.button(show, "Lift", "LIFT!", UDim2.new(0, 22, 1, -66), UDim2.new(1, -44, 0, 48), "primary",
		function()
			if os.clock() >= liftArmedAt then
				handlers.lift()
			end
		end)

	-- ------------------------------------------------ drawing
	local ui = {} :: Ui
	ui.gui = gui

	-- A notice is a line of the pop-up at the top of the screen, like the Regional and gym record news (user 2026-11-18;
	-- it was a small boxed line under the title here).
	ui.notice = function(message: string)
		GymRecordAnnouncer.note(message)
	end

	ui.setTimer = function(secondsLeft: number?)
		timer.Visible = secondsLeft ~= nil
		if secondsLeft then
			local whole = math.max(0, math.ceil(secondsLeft))
			timerText.Text = string.format("%d:%02d", whole // 60, whole % 60)
			timer.BackgroundColor3 = if whole <= 10 then C.red else C.yellow
			timerText.TextColor3 = if whole <= 10 then C.white else C.ink
		end
	end

	local function drawScorecard(state: MockMeetRemotes.MeetState, chosenKg: number?)
		classText.Text = string.format("%s CLASS  ·  %.1f KG BODYWEIGHT", string.upper(state.classLabel), state.bodyweightKg)
		local subtotal = 0
		for _, lift in ipairs(MeetConfig.LiftOrder) do
			local taken = state.attempts[lift] or {}
			local best = 0
			for column, cell in ipairs(cells[lift]) do
				local attempt = taken[column]
				local current = state.lift == lift and state.attemptNumber == column and state.phase ~= "Done"
				local edge = cell:FindFirstChild("Edge") :: UIStroke
				edge.Color = if current and attempt == nil then C.yellow else C.white
				edge.Thickness = if current and attempt == nil then 2 else 1
				edge.Transparency = if current and attempt == nil then 0 else 0.6
				if attempt and attempt.result == "Passed" then
					cell.BackgroundColor3, cell.TextColor3, cell.Text = C.empty, C.muted, "PASS"
				elseif attempt then
					local good = attempt.result == "GoodLift"
					cell.BackgroundColor3 = if good then C.white else C.red
					cell.TextColor3 = if good then C.ink else C.white
					cell.Text = kgText(attempt.weightKg)
					if good and attempt.weightKg > best then
						best = attempt.weightKg
					end
				elseif current and (state.declaredKg or chosenKg) then
					cell.BackgroundColor3, cell.TextColor3 = C.navyDeep, C.yellow
					cell.Text = kgText((state.declaredKg or chosenKg) :: number)
				else
					cell.BackgroundColor3, cell.TextColor3, cell.Text = C.empty, C.muted, "—"
				end
			end
			subtotal += best
		end
		if state.phase == "Done" and state.banner then
			-- The coach's test is one lift, so it has no total: the card shows its result.
			totalName.Text = "TEST"
			totalValue.Text = state.banner
			totalValue.TextColor3 = if state.bombedOut then C.red else C.yellow
		elseif state.phase == "Done" then
			totalName.Text = "TOTAL"
			totalValue.Text = if state.total then kgText(state.total) .. " KG" else "BOMBED OUT"
			totalValue.TextColor3 = if state.total then C.white else C.red
		else
			totalName.Text = "SUBTOTAL"
			totalValue.Text = kgText(subtotal) .. " KG"
			totalValue.TextColor3 = C.white
		end
	end

	--[[
		THE RACE, in plain words from the server's RaceView (GAME_DESIGN §37.5, user
		2026-11-06): first the one weight that matters ("YOU NEED A 25 KG BENCH TO
		TAKE THE LEAD"), then what the weight in the box does if made or missed, then
		what the others are going for. Nothing to work out by hand.
	]]
	local function ordinal(place: number): string
		local suffix = "TH"
		if place % 100 < 11 or place % 100 > 13 then
			suffix = if place % 10 == 1 then "ST" elseif place % 10 == 2 then "ND" elseif place % 10 == 3 then "RD" else "TH"
		end
		return tostring(place) .. suffix
	end
	local function coloured(text: string, colour: Color3): string
		return string.format('<font color="#%s">%s</font>', colour:ToHex(), text)
	end
	-- "A 25 KG BENCH" ("AN 80 KG BENCH").
	local function weightOf(kg: number, lift: string): string
		local whole = math.floor(kg)
		local an = string.sub(tostring(whole), 1, 1) == "8" or whole == 11 or whole == 18
		return string.format("%s %s KG %s", if an then "AN" else "A", kgText(kg), string.upper(lift))
	end
	local function drawRace(view: MockMeetRemotes.RaceView?, kg: number?, minKg: number, maxKg: number, lift: string)
		race.Visible = view ~= nil
		if view == nil then
			return
		end
		if #view.rivals == 0 then
			raceGoal.Text = "NOBODY HAS ANY POINTS YET"
			raceYours.Text = if view.mustMake then coloured("MISS IT AND YOU BOMB OUT", C.red)
				else "A SAFE OPENER (ABOUT 90% OF YOUR CN) GETS YOU ON THE BOARD"
			raceRivals.Text = ""
			return
		end
		-- The rivals you'd end up behind if you missed, nearest first, by the weight that passes them.
		local ahead: { MockMeetRemotes.RaceRival } = {}
		for _, rival in ipairs(view.rivals) do
			if rival.needKg > 0 then
				table.insert(ahead, rival)
			end
		end
		table.sort(ahead, function(a, b)
			return a.needKg < b.needKg
		end)
		-- What you need: the weight that puts you first, or the best place still in reach.
		local top = ahead[#ahead]
		if top == nil then
			raceGoal.Text = "YOU STAY IN 1ST EVEN IF YOU MISS"
		elseif math.max(top.needKg, minKg) <= maxKg + 1e-6 then
			local goal = if view.lastAttempt then "WIN THE MEET" elseif view.place == 1 then "STAY IN THE LEAD" else "TAKE THE LEAD"
			raceGoal.Text = string.format("YOU NEED %s TO %s", weightOf(math.max(top.needKg, minKg), lift), goal)
		else
			raceGoal.Text = "1ST IS OUT OF REACH THIS ATTEMPT"
			for index = #ahead - 1, 1, -1 do
				local needKg = math.max(ahead[index].needKg, minKg)
				if needKg <= maxKg + 1e-6 then
					raceGoal.Text = string.format("1ST IS OUT OF REACH  ·  %s GETS YOU %s", weightOf(needKg, lift),
						ordinal(#ahead - index + 1))
					break
				end
			end
		end
		-- What the weight in the box does.
		if kg then
			local stillAhead = 0
			for _, rival in ipairs(ahead) do
				if rival.needKg > kg + 1e-6 then
					stillAhead += 1
				end
			end
			local place = 1 + stillAhead
			local missed = if view.mustMake then coloured("BOMB OUT", C.red)
				elseif view.place == nil then "NO POINTS"
				else ordinal(1 + #ahead)
			raceYours.Text = string.format("YOUR %s KG   ·   MADE: %s   ·   MISSED: %s", kgText(kg),
				coloured(ordinal(place), if place == 1 then C.yellow else C.white), missed)
		else
			raceYours.Text = "TYPE A WEIGHT TO SEE WHERE IT PUTS YOU"
		end
		-- What the others are going for: the two who matter most.
		local going = table.clone(view.rivals)
		table.sort(going, function(a, b)
			return a.needKg > b.needKg
		end)
		local parts = {}
		for _, rival in ipairs(going) do
			if rival.declaredKg and #parts < 2 then
				table.insert(parts, string.upper(rival.name) .. " " .. kgText(rival.declaredKg) .. " KG")
			end
		end
		raceRivals.Text = if #parts > 0 then "IF THEY MAKE THEIRS:  " .. table.concat(parts, "   ·   ") else ""
	end

	local function setBanner(text: string, background: Color3, ink: Color3)
		bannerText.Text = text
		banner.BackgroundColor3 = background
		bannerText.TextColor3 = ink
	end

	-- Bumped by every draw, so a delayed reveal of the action panel never shows an old phase.
	local drawToken = 0
	local lastPhase = ""
	ui.draw = function(state: MockMeetRemotes.MeetState?, chosenKg: number?, problem: string?)
		if state == nil then
			return
		end
		drawToken += 1
		local token = drawToken
		meetTitle.Text = state.meetTitle or look.tag
		drawScorecard(state, chosenKg)

		if state.phase ~= lastPhase and (state.phase == "Choose" or state.phase == "Done") then
			setActionOpen(true)
		end
		local tall = state.phase == "Choose" or state.phase == "Ready"
		actionHolder.Size = if state.phase == "Choose"
			then UDim2.fromOffset(CHOOSE_WIDTH, CHOOSE_TALL + (if state.race then RACE_TALL + 26 else 0))
			else UDim2.fromOffset(ACTION_WIDTH, if tall then ACTION_TALL else ACTION_SHORT)
		choose.Visible = state.phase == "Choose"
		show.Visible = state.phase ~= "Choose"
		-- Choosing a weight: in the middle of the screen (user 2026-11-01); otherwise along the bottom. At a Local meet
		-- it sits to the right, so the lifter chalking up can be seen beside it (MeetChalkShot, user 2026-11-06).
		if state.phase == "Choose" and look.liftMoment then
			actionHolder.AnchorPoint = Vector2.new(1, 0.5)
			actionHolder.Position = UDim2.new(1, -24, 0.5, 0)
		elseif state.phase == "Choose" then
			actionHolder.AnchorPoint = Vector2.new(0.5, 0.5)
			actionHolder.Position = UDim2.fromScale(0.5, 0.5)
		else
			actionHolder.AnchorPoint = Vector2.new(0.5, 1)
			actionHolder.Position = UDim2.new(0.5, 0, 1, -30)
		end
		if state.phase == "Ready" and lastPhase ~= "Ready" then
			liftArmedAt = os.clock() + LIFT_ARM_SECONDS
			liftButton.BackgroundTransparency = 0.55
			task.delay(LIFT_ARM_SECONDS, function()
				liftButton.BackgroundTransparency = 0
			end)
		end
		-- The Local meet starts the lift by itself once the lifter is set up (`autoLift`, user 2026-11-01): no LIFT.
		liftButton.Visible = state.phase == "Ready" and not state.autoLift

		-- Hidden while lifting, and while the lift's own verdict is still on screen.
		if state.phase == "Lifting" then
			actionHolder.Visible = false
		elseif state.phase == "Result" and lastPhase ~= "Result" then
			actionHolder.Visible = false
			task.delay(LiftAttemptConfig.ResultHoldSeconds, function()
				if drawToken == token then
					actionHolder.Visible = true
				end
			end)
		elseif state.phase ~= "Result" then
			actionHolder.Visible = true
		end
		-- The lifter's turn (MeetLiftMoment): its card replaces the bottom panel, and the view stays clear.
		if look.liftMoment then
			-- (Choosing, the panel takes the scorecard's place on the right.)
			scoreHolder.Visible = state.phase ~= "Ready" and state.phase ~= "Lifting" and state.phase ~= "Choose"
			if state.phase == "Ready" then
				actionHolder.Visible = false
			end
		end
		-- On a phone a lift's minigame needs the whole screen, in either kind of meet.
		if UIStyle.isTouchOnly() then
			title.Visible = state.phase ~= "Lifting"
			if state.phase == "Lifting" then
				scoreHolder.Visible = false
			elseif not look.liftMoment then
				scoreHolder.Visible = true
			end
		end
		lastPhase = state.phase

		local liftName = string.upper(state.lift or "")
		local attemptText = string.format("%s  ·  ATTEMPT %d", liftName, state.attemptNumber or 1)
		sub.RichText = false
		if state.phase == "Choose" then
			stepTag.Text = attemptText
			local lift = state.lift or ""
			local cn = state.competitionNumber[lift] or 0
			local kg = chosenKg
			if not box:IsFocused() then
				box.Text = if kg then kgText(kg) else ""
			end
			-- YOUR CNs.
			for chipLift, chip in pairs(cnChips) do
				local on = chipLift == lift
				local value = state.competitionNumber[chipLift]
				chip.text.Text = string.format("%s  %s", string.upper(chipLift), if value then kgText(value) .. " KG" else "—")
				chip.chip.BackgroundColor3 = if on then UIStyle.LiftColours[chipLift] or C.yellow else C.navyDeep
				chip.text.TextColor3 = if on then C.ink else C.white
			end
			-- This lift so far.
			local last: number? = nil
			local parts = {}
			for index, attempt in ipairs(state.attempts[lift] or {}) do
				local ordinal = ({ "1ST", "2ND", "3RD" })[index] or (tostring(index) .. "TH")
				local weightKg = attempt.weightKg
				if attempt.result == "Passed" or weightKg == nil then
					table.insert(parts, ordinal .. " PASSED")
				else
					local good = attempt.result == "GoodLift"
					local kgDone = weightKg :: number
					last = kgDone
					table.insert(parts, string.format('%s %s KG <font color="#%s">%s</font>', ordinal, kgText(kgDone),
						(if good then C.white else C.red):ToHex(), if good then "GOOD" else "NO LIFT"))
				end
			end
			historyText.Text = if #parts > 0 then "THIS LIFT SO FAR     " .. table.concat(parts, "     ")
				else "YOUR OPENER  ·  MOST LIFTERS OPEN AROUND 90% OF THEIR CN"
			-- The weight's lines.
			percentText.Text = if kg and cn > 0
				then string.format("%d%% OF YOUR %s CN", math.floor(kg / cn * 100 + 0.5), string.upper(lift))
				else ""
			if kg and last then
				local jump = kg - last
				jumpText.Text = if jump > 0 then string.format("+%s KG FROM LAST (%s KG)", kgText(jump), kgText(last))
					elseif jump == 0 then string.format("SAME AS LAST (%s KG)", kgText(last))
					else string.format("%s KG BELOW LAST (%s KG)", kgText(-jump), kgText(last))
			else
				jumpText.Text = ""
			end
			rangeText.Text = string.format("ALLOWED  %s – %s KG", kgText(state.minKg or 0), kgText(state.maxKg or 0))
			-- QUICK PICK: every button a different weight the lifter is allowed; spare buttons stay hidden.
			local pickWeights = AttemptChoice.quickPicks(cn, state.minKg or 0, state.maxKg or 0, WEIGHT_STEP_KG)
			for index, pick in ipairs(picks) do
				local button = pick.button :: TextButton
				local pickKg = pickWeights[index]
				pick.kg = pickKg
				button.Visible = pickKg ~= nil
				if pickKg then
					button.Text = string.format("%d%%  ·  %s KG", math.floor(pickKg / cn * 100 + 0.5), kgText(pickKg))
					local selected = kg ~= nil and math.abs(pickKg - (kg :: number)) < 1e-6
					button.BackgroundColor3 = if selected then C.yellow else C.navyDeep
					-- Past the normal limit (GAME_DESIGN §37.5): marked, as it pays differently.
					button.TextColor3 = if selected then C.ink
						elseif AttemptChoice.isOverLimit(cn, pickKg) then C.yellow
						else C.white
				end
			end
			drawRace(state.race, kg, state.minKg or 0, state.maxKg or math.huge, lift)
			local overLimit = problem == nil and kg ~= nil and cn > 0 and AttemptChoice.isOverLimit(cn, kg :: number)
			if overLimit then
				-- The race is only sent where lifts pay (a Local meet with a total still possible).
				local coins = CoinConfig.overLimitCoins((kg :: number) / cn)
				hint.Text = "OVER THE LIMIT: NO CN OR RECORDS"
					.. (if state.race then string.format("  ·  +%d COINS IF MADE", coins) else "")
			else
				hint.Text = problem or "Type a weight or pick one, then press Enter or CONFIRM"
			end
			hint.TextColor3 = if problem then C.red elseif overLimit then C.yellow else C.muted
			confirm.BackgroundTransparency = if problem or kg == nil then 0.5 else 0
		elseif state.phase == "WeighIn" then
			stepTag.Text = state.stepTag or "WEIGH-IN"
			setBanner(state.banner or string.format("%.1f KG", state.bodyweightKg), C.white, C.ink)
			sub.Text = state.note or string.format("You lift in the %s class today.", state.classLabel)
		elseif state.phase == "Ready" then
			-- (a coach's trial counts its lifts in the tag: "SQUAT TRIAL  ·  4 / 10")
			stepTag.Text = state.stepTag or attemptText
			setBanner("BAR LOADED  ·  " .. kgText(state.declaredKg or 0) .. " KG", C.white, C.ink)
			sub.Text = if state.autoLift then "Walk out to the bar. Wait for the referee's command."
				else "Your coach is watching. Press LIFT when you are ready."
		elseif state.phase == "Result" then
			stepTag.Text = state.stepTag or attemptText
			local good = state.verdict == "GoodLift"
			-- A Local meet's good lift that did something says so ("NEW BEST!", GAME_DESIGN §37.5).
			setBanner(if good then state.moment or "GOOD LIFT" else "NO LIFT", if good then C.white else C.red,
				if good then C.ink else C.white)
			-- (a best turns gold, a record purple, with sparks: LiftJuice, user-approved 2026-12-20)
			LiftJuice.decorateMoment(banner, bannerText, state)
			-- The Local meet's referees' lights after the weight.
			sub.RichText = state.lights ~= nil
			sub.Text = kgText(state.declaredKg or 0) .. " kg" .. (if state.lights then "     " .. lightDots(state.lights) else "")
		elseif state.phase == "Waiting" then
			stepTag.Text = state.stepTag or attemptText
			setBanner(state.banner or (if state.declaredKg then kgText(state.declaredKg) .. " KG DECLARED" else "PASSED"),
				C.white, C.ink)
			sub.Text = state.note or "Waiting for the other lifters."
		elseif state.phase == "Done" then
			stepTag.Text = state.stepTag or "MEET OVER"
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
	end

	return ui
end

return MockMeetUI
