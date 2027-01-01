--!strict
--[[
	TrainingMenuController
	Client / Training

	The training racks' menu (checkpoints 5B.6 and 5B.7), built from UIStyle,
	the game's one look (user 2026-10-28: the rack menu as a "select your goal"
	panel): a navy grid panel titled SELECT YOUR GOAL with the rack's name,
	sections WHAT TO TRAIN // LIFT // PRIMARY STAT with outline buttons (the
	chosen one yellow), the details, START (yellow) and STOP TRAINING (red), and EXIT.
	The small status strip at the top shows while the player holds a rack
	with the menu closed. Only the look changed in the restyle: every request,
	the state handling and the texts' meaning are as before.

	Technique has NO earning cap, so the menu never shows a technique "today",
	"remaining" or countdown -- only the rate, the split, the current raw and
	effective values, and what this rack session has earned. The CN daily
	allowance line stays, because CN does have a daily cap.

	It DECIDES NOTHING. The server opens the menu (after the player holds E at a
	rack it has validated), and every button press is only a request:

		Start Training  -> "Start", { mode, lift, primary? }
		Start Practice  -> "Practice" (the PRACTICE card then takes over: LocalMeetWarmUpUI)
		Stop Training   -> "Stop"
		Close           -> "Close"

	What the menu and the status bar show comes from the server's
	TrainingMenuState messages. The choice being built up before Start is the
	only thing kept locally.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local TechniqueCurve = require(Shared:WaitForChild("Difficulty"):WaitForChild("TechniqueCurve"))

local ProgressionFolder = Shared:WaitForChild("Progression")
local TechniqueTraining = require(ProgressionFolder:WaitForChild("TechniqueTraining"))

local TrainingFolder = Shared:WaitForChild("Training")
local TrainingRemotes = require(TrainingFolder:WaitForChild("TrainingRemotes"))
local TrainingStationRules = require(TrainingFolder:WaitForChild("TrainingStationRules"))

local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local CoachLesson = require(UIFolder:WaitForChild("CoachLesson"))
local WeightGoalPanel = require(script.Parent:WaitForChild("WeightGoalPanel"))
local Gamepad = require(UIFolder:WaitForChild("Gamepad"))
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local PromptController = require(UIFolder:WaitForChild("PromptController"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local TrainingMenuController = {}

local PANEL_WIDTH, PANEL_HEIGHT = 660, 640 -- the height is the largest; the panel shrinks to fit (refreshMenu)
local CONTENT_PADDING = 30 + 18 -- the content's top and bottom padding
local LIST_GAP = 8
-- A phone (Studio 2026-12-27: the tall panel shrank to 6 and 7 point words there, and its longer lines were cut): the panel
-- lies down, the choices on the left, what they mean and the buttons on the right. PHONE_SCALE: drawn that much bigger than
-- fitToScreen would, inside a clear frame it sizes (as the admin panel's PhoneRoom).
local TOUCH = UIStyle.isTouchOnly()
local PHONE_WIDTH, PHONE_HEIGHT, PHONE_SCALE = 1120, 400, 1.6
local PHONE_LEFT = 470 -- the choices' width

local NOTICE_SECONDS = 8

local PRACTICE_INFO = "The real lift games at any lift and weight you choose. Nothing is saved."
local PRACTICE_STOPS_TRAINING = "\nYour training stops while you practice."

type MenuMode = TrainingStationRules.Mode | "Practice"

-- The choice being built before Start. Local only; the server re-validates it.
local chosenMode: MenuMode = "CN"
local chosenLift: string = "Squat"
local chosenPrimary: string? = nil

local lastState: TrainingRemotes.MenuState? = nil
local wasOpen = false
local noticeToken = 0

local function statName(stat: string): string
	return TrainingStationRules.statName(stat)
end

-- From ProgressionConfig.TrainableTechnique, the one pairing table.
local function techniqueStatsFor(lift: string): { string }
	return TechniqueTraining.statsFor(lift) or {}
end

local function splitText(lift: string, primary: string): string
	local split = TrainingStationRules.techniqueSplit(lift, primary)
	if split == nil then
		return "?"
	end

	local parts: { string } = {}
	for _, entry in ipairs(split) do
		table.insert(parts, string.format("%d%% %s", math.floor(entry.share * 100 + 0.5), statName(entry.stat)))
	end
	return table.concat(parts, ", ")
end

local function describeChoice(mode: string?, lift: string?, primary: string?): string
	if mode == "Practice" then
		return "Practice Lifts"
	end

	if mode == nil or lift == nil then
		return "Nothing"
	end

	if mode == "CN" then
		return string.format("%s \u{2014} Competition Number", lift)
	end

	if primary == nil then
		return string.format("%s \u{2014} Technique (pick a primary stat)", lift)
	end

	return string.format("%s \u{2014} Technique: %s", lift, splitText(lift, primary))
end

--------------------------------------------------------------------------------
-- BUILDING THE GUI
--------------------------------------------------------------------------------

local function makeLabel(parent: Instance, text: string, height: number, order: number): TextLabel
	local label = UIStyle.text(parent, "Label", UDim2.new(), UDim2.new(1, 0, 0, height), SIZES.body, C.white)
	label.Text = text
	label.LayoutOrder = order
	return label
end

-- A section heading: "LIFT //" with a line running on.
local function makeHeading(parent: Instance, text: string, order: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Heading"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 24)
	row.LayoutOrder = order
	row.Parent = parent
	local width = 14 * #text + 10
	UIStyle.sectionHead(row, "Text", text, UDim2.fromOffset(0, 2), width, if TOUCH then PHONE_LEFT else PANEL_WIDTH - 60, "bar")
	return row
end

-- Outline button look, or the chosen one (yellow, ink text).
local function setChosen(button: TextButton, chosen: boolean)
	button.BackgroundColor3 = if chosen then C.yellow else C.navyDeep
	button.TextColor3 = if chosen then C.ink else C.white
	button.FontFace = if chosen then UIStyle.heading() else UIStyle.font(Enum.FontWeight.Bold)
	local edge = button:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = if chosen then C.yellow else C.white
		edge.Transparency = if chosen then 0 else 0.35
	end
end

local function makeRow(parent: Instance, height: number, order: number): Frame
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, height)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	row.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	return row
end

-- An outline button (UIStyle look) sized as a share of its row.
local function makeButton(parent: Instance, text: string, widthScale: number, order: number): TextButton
	local button = UIStyle.button(parent, "Button", text, UDim2.new(), UDim2.new(widthScale, -10, 1, 0), "outline", function() end)
	button.TextScaled = false
	button.TextSize = SIZES.body
	button.TextWrapped = true
	button.LayoutOrder = order
	return button
end

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local categoryButtons: { [string]: TextButton } = {}
local liftButtons: { [string]: TextButton } = {}
local liftHeading: Frame
local liftRow: Frame
local primaryHeading: TextLabel
local primaryRow: Frame
local primaryButtons: { TextButton } = {}
local choiceLabel: TextLabel
local currentLabel: TextLabel
local todayLabel: TextLabel
local techniqueLabel: TextLabel
local noticeLabel: TextLabel
local startButton: TextButton
local stopButton: TextButton
local statusBar: TextLabel
local weightPanel: WeightGoalPanel.Panel

local remotes: TrainingRemotes.RemoteSet? = nil

local startPressed = false -- (START TRAINING was pressed; onState closes the menu once it runs)
local function send(action: string, payload: any?)
	local set = remotes
	if set == nil then
		return
	end

	if payload ~= nil then
		set.menuRequest:FireServer(action, payload)
	else
		set.menuRequest:FireServer(action)
	end
end

local refreshMenu: () -> ()

local function rebuildPrimaryButtons()
	for _, button in ipairs(primaryButtons) do
		button:Destroy()
	end
	table.clear(primaryButtons)

	local stats = techniqueStatsFor(chosenLift)
	for index, stat in ipairs(stats) do
		local button = makeButton(primaryRow, statName(stat), 1 / #stats, index)
		button.Activated:Connect(function()
			chosenPrimary = stat
			refreshMenu()
		end)
		button:SetAttribute("Stat", stat)
		table.insert(primaryButtons, button)
	end
end

local function buildGui(player: Player)
	gui = Instance.new("ScreenGui")
	gui.Name = "TrainingMenu"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	UIStyle.fitToScreen(gui) -- shrink on short screens so nothing overlaps

	-- The panel, centred; its title tag SELECT YOUR GOAL and the rack's name; EXIT under its right corner.
	local room: Instance = gui
	if TOUCH then
		local wrap = Instance.new("Frame")
		wrap.Name = "PhoneRoom"
		wrap.BackgroundTransparency = 1
		wrap.AnchorPoint = Vector2.new(0.5, 0.5)
		wrap.Position = UDim2.fromScale(0.5, 0.5)
		wrap.Size = UDim2.fromOffset(PHONE_WIDTH * PHONE_SCALE, (PHONE_HEIGHT + 40) * PHONE_SCALE)
		wrap.Parent = gui
		room = wrap
	end
	local holder, body = UIStyle.panel(room, "Panel",
		-- (a computer's leaves room for the BODYWEIGHT panel at its right)
		if TOUCH then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, -(WeightGoalPanel.Width + 26) / 2, 0.5, 0),
		if TOUCH then UDim2.fromOffset(PHONE_WIDTH, PHONE_HEIGHT) else UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	if TOUCH then
		local bigger = Instance.new("UIScale")
		bigger.Name = "PhoneScale"
		bigger.Scale = PHONE_SCALE
		bigger.Parent = holder
	end
	panel = holder
	UIStyle.titleTag(holder, "Tag", "SELECT YOUR GOAL", UDim2.fromOffset(-16, -28), UDim2.fromOffset(330, 48), nil, "chevron")
	UIStyle.exitButton(holder, "Exit", "EXIT", UDim2.new(1, -150, 1, 18), function()
		send("Close")
	end)

	local function column(name: string, x: number, width: UDim): Frame
		local made = Instance.new("Frame")
		made.Name = name
		made.BackgroundTransparency = 1
		made.Position = UDim2.fromOffset(x, 0)
		made.Size = UDim2.new(width, UDim.new(1, 0))
		made.Parent = body
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 30)
		padding.PaddingBottom = UDim.new(0, 18)
		padding.PaddingLeft = UDim.new(0, 26)
		padding.PaddingRight = UDim.new(0, 26)
		padding.Parent = made
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, LIST_GAP)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = made
		return made
	end
	local content = column("Content", 0, if TOUCH then UDim.new(0, PHONE_LEFT + 52) else UDim.new(1, 0))
	-- (what the choices mean, and the buttons: under them, or beside them on a phone)
	local side = if TOUCH then column("Side", PHONE_LEFT + 26, UDim.new(1, -PHONE_LEFT - 26)) else content

	titleLabel = makeLabel(content, "Training Rack", 26, 1)
	titleLabel.TextColor3 = C.yellow
	titleLabel.FontFace = UIStyle.heading()
	titleLabel.TextSize = SIZES.heading

	makeHeading(content, "WHAT TO TRAIN", 2)
	local categoryRow = makeRow(content, 56, 3)
	categoryRow.Name = "Kinds" -- (TutorialConfig.Lessons marks it)
	categoryButtons.CN = makeButton(categoryRow, "Competition Number", 1 / 3, 1)
	categoryButtons.Technique = makeButton(categoryRow, "Technique Stats", 1 / 3, 2)
	categoryButtons.Practice = makeButton(categoryRow, "Practice Lifts", 1 / 3, 3)

	for mode, button in pairs(categoryButtons) do
		-- Three to a row: "Competition Number" needs the smaller size to stay on one line.
		button.TextSize = SIZES.small
		button.Activated:Connect(function()
			chosenMode = mode :: MenuMode
			refreshMenu()
		end)
	end

	liftHeading = makeHeading(content, "LIFT", 4)
	liftRow = makeRow(content, 42, 5)
	for index, lift in ipairs(ProgressionConfig.Lifts) do
		local button = makeButton(liftRow, lift, 1 / #ProgressionConfig.Lifts, index)
		button.Activated:Connect(function()
			if chosenLift ~= lift then
				chosenLift = lift
				chosenPrimary = techniqueStatsFor(lift)[1]
				rebuildPrimaryButtons()
			end
			refreshMenu()
		end)
		liftButtons[lift] = button
	end

	primaryHeading = makeLabel(content, "PRIMARY STAT", 24, 6)
	primaryHeading.FontFace = UIStyle.heading()
	primaryRow = makeRow(content, 42, 7)

	choiceLabel = makeLabel(side, "", 28, 8)
	choiceLabel.FontFace = UIStyle.font(Enum.FontWeight.Bold)
	currentLabel = makeLabel(side, "", 28, 9)
	currentLabel.TextColor3 = C.muted
	todayLabel = makeLabel(side, "", 40, 10)
	todayLabel.TextSize = SIZES.small
	todayLabel.TextColor3 = C.muted

	techniqueLabel = makeLabel(side, "", if TOUCH then 84 else 96, 11)
	techniqueLabel.TextSize = SIZES.small
	techniqueLabel.TextColor3 = C.white

	noticeLabel = makeLabel(side, "", 28, 12)
	noticeLabel.TextColor3 = C.yellow
	noticeLabel.Visible = false

	local actionRow = makeRow(side, 48, 13)
	startButton = UIStyle.button(actionRow, "Start", "START TRAINING", UDim2.new(), UDim2.new(0.55, -10, 1, 0), "primary",
		function() end)
	startButton.LayoutOrder = 1
	stopButton = UIStyle.button(actionRow, "Stop", "STOP TRAINING", UDim2.new(), UDim2.new(0.45, -10, 1, 0), "danger", function() end)
	stopButton.LayoutOrder = 2
	-- Close is the EXIT button under the panel; this hidden one keeps the old reference working.
	local closeButton = makeButton(actionRow, "Close", 0, 3)
	closeButton.Visible = false

	startButton.Activated:Connect(function()
		startPressed = true
		if chosenMode == "Practice" then
			send("Practice")
		elseif chosenMode == "CN" then
			send("Start", { mode = "CN", lift = chosenLift })
		elseif chosenPrimary ~= nil then
			send("Start", { mode = "Technique", lift = chosenLift, primary = chosenPrimary })
		end
	end)

	stopButton.Activated:Connect(function()
		send("Stop")
	end)

	closeButton.Activated:Connect(function()
		send("Close")
	end)

	weightPanel = WeightGoalPanel.make(holder, TOUCH)

	-- Small status strip shown while the player holds a rack with the menu closed.
	statusBar = UIStyle.text(gui, "TrainingStatusBar", UDim2.new(0.5, 0, 0, 10),
		if TOUCH then UDim2.fromOffset(780, 96) else UDim2.fromOffset(680, 76), if TOUCH then 25 else SIZES.body,
		C.white, UIStyle.font(Enum.FontWeight.Bold), Enum.TextXAlignment.Center)
	statusBar.AnchorPoint = Vector2.new(0.5, 0)
	statusBar.BackgroundTransparency = 0.1
	statusBar.BackgroundColor3 = C.navyDeep
	UIStyle.stroke(statusBar, C.yellow, 2)
	statusBar.Visible = false

	gui.Parent = player:WaitForChild("PlayerGui")

	rebuildPrimaryButtons()
end

--------------------------------------------------------------------------------
-- SHOWING STATE
--------------------------------------------------------------------------------

-- How much of the day's strength training is used up. (Said in plain words, user 2026-12-26: "i dont think the tutorial explains
-- what CN today is supposed to mean"; it was "CN today: 0.000 / 4.00 EV".)
local function dayShare(state: TrainingRemotes.MenuState): string
	return if state.evToday and state.evCap > 0
		then string.format("%d%%", math.floor(math.clamp(state.evToday / state.evCap, 0, 1) * 100 + 0.5)) else "?"
end

local function todayText(state: TrainingRemotes.MenuState): string
	if not state.cnAvailable then
		local left = 86400 - os.time() % 86400 -- (the new day: midnight UTC)
		return string.format("Your Competition Number can go up again in %dh %dm.\nTechnique training and meets still work!",
			left // 3600, left % 3600 // 60)
	end
	local hours = state.liftHoursToday
	-- (a lift not trained yet today says nothing of its hours: "Squat: 0.00 h" was one more thing to puzzle over)
	local spent = if hours then hours[chosenLift] else nil
	return string.format("Trained today: %s  (at 100%% you're burnt out until tomorrow)", dayShare(state))
		.. (if spent and spent >= 0.01 then string.format("  |  %s: %.2f hours", chosenLift, spent) else "")
end

-- A technique stat's raw points as every screen writes them: its effective value in the gear's unit (a new lifter 100,
-- the top just under 1,000).
local function techniqueShown(raw: number): number
	return TechniqueCurve.toEffective(math.max(raw, 0)) * GearStatsConfig.ShownPerPoint
end

local function isTrainingTechnique(state: TrainingRemotes.MenuState): boolean
	return state.sessionState == "Training" and state.mode == "Technique"
end

--[[
	The technique panel: each stat as the STATS page writes it (its effective value in the gear's unit,
	GearStatsConfig.ShownPerPoint), how fast it grows, and this session's gains, for the lift being trained (or, if none, the lift chosen in
	the menu). Deliberately NO "today", "remaining" or countdown: technique has
	no earning cap. Two decimals, so a 10 s tick's gain is visible.
]]
local function techniqueText(state: TrainingRemotes.MenuState): string
	local training = isTrainingTechnique(state)
	local lift = if training and state.lift then state.lift else chosenLift
	local primary = if training then state.primary else chosenPrimary

	local lines: { string } = {}

	table.insert(lines, string.format(
		"Technique has no daily limit%s",
		if training then string.format("  \u{2014}  %s INCREASING NOW", lift) else ""
	))

	local rates: { [string]: number } = {}
	local shares: { [string]: number } = {}
	if primary ~= nil then
		for _, rate in ipairs(TechniqueTraining.ratesFor(lift, primary) or {}) do
			rates[rate.stat] = rate.raw
		end
		for _, share in ipairs(TechniqueTraining.split(lift, primary) or {}) do
			shares[share.stat] = share.share
		end
	end

	for _, stat in ipairs(techniqueStatsFor(lift)) do
		local view = state.techniqueStats[stat]
		local gained = state.sessionGains[stat] or 0
		local share = shares[stat]

		table.insert(lines, string.format(
			"%s%s: %s  |  %s  |  this session +%.2f",
			statName(stat),
			if share then string.format(" %d%%", math.floor(share * 100 + 0.5)) else "",
			if view then string.format("%.2f", techniqueShown(view.raw)) else "?",
			if view and rates[stat] then string.format("+%.1f an hour", techniqueShown(view.raw + rates[stat]) - techniqueShown(view.raw))
				else "pick a primary",
			if view then techniqueShown(view.raw) - techniqueShown(math.max(view.raw - gained, 0)) else 0
		))
	end

	return table.concat(lines, "\n")
end

-- "+0.0123 Depth Awareness, +0.0031 Squat Control this session"
local function sessionGainsText(state: TrainingRemotes.MenuState): string
	local parts: { string } = {}
	for _, stat in ipairs(techniqueStatsFor(state.lift or chosenLift)) do
		local view = state.techniqueStats[stat]
		local gained = if view then techniqueShown(view.raw) - techniqueShown(math.max(view.raw - (state.sessionGains[stat] or 0), 0)) else 0
		table.insert(parts, string.format("+%.2f %s", gained, statName(stat)))
	end
	return table.concat(parts, ", ") .. " this session"
end

refreshMenu = function()
	local state = lastState

	for mode, button in pairs(categoryButtons) do
		setChosen(button, mode == chosenMode)
	end
	categoryButtons.CN.Text = if state and not state.cnAvailable
		then "Comp Number\n(burnt out today)"
		else "Competition Number"

	for lift, button in pairs(liftButtons) do
		setChosen(button, lift == chosenLift)
	end

	local practice = chosenMode == "Practice"
	-- The lift and weight are chosen on the PRACTICE card, and can change between lifts.
	liftHeading.Visible = not practice
	liftRow.Visible = not practice
	startButton.Text = if practice then "START PRACTICE" else "START TRAINING"

	local technique = chosenMode == "Technique"
	primaryHeading.Visible = technique
	primaryRow.Visible = technique
	for _, button in ipairs(primaryButtons) do
		setChosen(button, button:GetAttribute("Stat") == chosenPrimary)
	end

	local choice = describeChoice(chosenMode, chosenLift, if technique then chosenPrimary else nil)
	choiceLabel.Text = "Your choice: " .. choice
	-- (both stats named: one line more, or the last words were cut)
	choiceLabel.Size = UDim2.new(1, 0, 0, if technique then 48 else 28)
	todayLabel.Size = UDim2.new(1, 0, 0, 40)

	if state then
		weightPanel.show(state.bodyweightKg, state.bodyweightGoalKg)
		titleLabel.Text = if state.stationId
			then TrainingStationRules.rackTitle(state.stationId)
			else "Training Rack"
		currentLabel.Text = "Current training: "
			.. (if state.sessionState == "Training"
				then describeChoice(state.mode, state.lift, state.primary)
				else state.statusLine)
		todayLabel.Text = if practice
			then PRACTICE_INFO .. (if state.sessionState == "Training" then PRACTICE_STOPS_TRAINING else "")
			else todayText(state)
		techniqueLabel.Text = techniqueText(state)
		techniqueLabel.Visible = not practice and (technique or isTrainingTechnique(state))
		-- (nothing to stop while they are still choosing: then EXIT leaves the rack)
		stopButton.Visible = state.occupying and state.sessionState ~= "Selecting"
	end

	startButton.AutoButtonColor = not (technique and chosenPrimary == nil)
	startButton.BackgroundTransparency = if technique and chosenPrimary == nil then 0.5 else 0

	-- The panel fits what is showing (the technique rows come and go), staying centred. (A phone's is as tall as the taller of
	-- its two sides, and a notice takes the place of what is being trained now.)
	-- (nothing being trained yet: "Your choice" above it and the START button under it say it all)
	currentLabel.Visible = not (TOUCH and noticeLabel.Visible) and not (state ~= nil and state.sessionState == "Selecting")
	local tallest = 0
	for _, name in ipairs({ "Content", "Side" }) do
		local column = panel:FindFirstChild(name, true)
		if column == nil then
			continue
		end
		local height, count = CONTENT_PADDING, 0
		for _, child in ipairs(column:GetChildren()) do
			if child:IsA("GuiObject") and child.Visible then
				height += child.Size.Y.Offset
				count += 1
			end
		end
		tallest = math.max(tallest, height + LIST_GAP * math.max(0, count - 1))
	end
	if tallest > 0 then
		panel.Size = UDim2.fromOffset(if TOUCH then PHONE_WIDTH else PANEL_WIDTH, tallest)
	end
end

local function showNotice(notice: string?)
	noticeToken += 1
	local token = noticeToken
	noticeLabel.Text = notice or ""
	noticeLabel.Visible = notice ~= nil

	if notice then
		task.delay(NOTICE_SECONDS, function()
			if noticeToken == token then
				noticeLabel.Text = ""
				noticeLabel.Visible = false
				refreshMenu()
			end
		end)
	end
end

-- The coach explains the day's limit, once ever (the server says when; the panel is open, set to technique as he points at it).
local function explainBurntOut()
	task.spawn(function()
		while CoachLesson.isOpen() do
			task.wait(0.2)
		end
		chosenMode = "Technique"
		refreshMenu()
		CoachLesson.play(TutorialConfig.Lessons.BurntOut)
	end)
end

local function onState(state: TrainingRemotes.MenuState)
	lastState = state

	-- When the menu first opens, start from whatever is already running.
	if state.open and not wasOpen and state.mode and state.lift then
		chosenMode = state.mode :: TrainingStationRules.Mode
		chosenLift = state.lift
		chosenPrimary = state.primary or techniqueStatsFor(state.lift)[1]
		rebuildPrimaryButtons()
	elseif state.open and not wasOpen and chosenPrimary == nil then
		chosenPrimary = techniqueStatsFor(chosenLift)[1]
	end
	wasOpen = state.open

	panel.Visible = state.open
	PromptController.hide("TrainingMenu", state.open) -- (no "E" tile behind the open menu)
	-- START TRAINING really started it: the menu closes by itself and you see your lifter lift (overnight play test
	-- 2026-12-29: it stayed open over them). On the first day the tutorial leads out through EXIT itself.
	if startPressed and state.open and state.sessionState == "Training" then
		startPressed = false
		if Players.LocalPlayer:GetAttribute("TutorialStep") == nil then
			send("Close")
		end
	elseif not state.open then
		startPressed = false
	end

	-- While practising, the PRACTICE card is the player's screen.
	local practising = state.sessionState == "Practising"
	-- (a new player's first day has its own card there, UI/Tutorial)
	statusBar.Visible = state.occupying and not state.open and not practising
		and Players.LocalPlayer:GetAttribute("TutorialStep") == nil
	statusBar.Text = Gamepad.say(string.format(
		"%s\n%sTrained today: %s  \u{2014}  " .. (if TOUCH then "hold your rack's button to stop or change" else "hold [E] to stop or change"),
		if state.sessionState == "Training"
			then describeChoice(state.mode, state.lift, state.primary)
			else state.statusLine,
		if isTrainingTechnique(state) then "Technique increasing: " .. sessionGainsText(state) .. "\n" else "",
		dayShare(state)
	))

	if state.notice then
		showNotice(state.notice)
		-- A refusal while the menu is closed (rack taken, too far away) still needs to be seen.
		if not state.open then
			statusBar.Visible = true
			statusBar.Text = state.notice
			local token = noticeToken
			task.delay(NOTICE_SECONDS, function()
				local latest = lastState
				if noticeToken == token and latest and (not latest.occupying or latest.sessionState == "Practising") then
					statusBar.Visible = false
				end
			end)
		end
	end

	refreshMenu()
	if state.burntOut then
		explainBurntOut()
	end
end

--------------------------------------------------------------------------------
-- START
--------------------------------------------------------------------------------

function TrainingMenuController.start()
	local player = Players.LocalPlayer
	buildGui(player)

	local set = TrainingRemotes.waitForClient(ReplicatedStorage)
	remotes = set
	set.menuState.OnClientEvent:Connect(onState)

	chosenPrimary = techniqueStatsFor(chosenLift)[1]
	refreshMenu()
end

return TrainingMenuController
