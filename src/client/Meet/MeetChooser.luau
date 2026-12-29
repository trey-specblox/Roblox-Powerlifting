--!strict
--[[
	MeetChooser
	Client / Meet

	CHOOSING A WEIGHT at a meet (user 2026-12-20, mock 2 "looks good", with "Add the choices, of like the percentages";
	References/Meet Panels). Every area answers one question, and the numbers in it are the ones that matter:

		the title        the lift in cut-out letters, its three attempts (a weight once lifted), the time left
		WHAT YOU NEED    1ST, 2ND, 3RD: who that means beating, what the place pays, the weight it takes and how hard that
		                 weight is. Tap a row to pick its weight. Spare rows: a safe weight, a new best
		the weight       typed, or - / + (hold to run), the jump from the last lift and its share of the lifter's max
		the shares       90% 95% 100% ... and their kg, one button each, so nobody clicks + all the way up. Every button is a
		                 different weight the lifter may take, with its true share (AttemptChoice.quickPicks)
		IF YOU MAKE IT   the place, points and total it gives; IF YOU MISS what that costs
		LOCK IN          with keys for quick players: 1 2 3 a row, arrows the weight, Enter

	ON A PHONE (user 2026-12-21: "the panels are huge tho for mobile") the same areas closer together: no "WHAT YOU NEED"
	heading, and what a lift does is one line each. It covered 40% of the width and 70% of the height; now about a third
	by 60%.

	Drawn from the server's MeetState; it decides nothing (MockMeetController sends the choice, the server checks it).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
local MeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetConfig"))
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local AttemptChoice = require(MeetFolder:WaitForChild("AttemptChoice"))
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))

local Gamepad = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Gamepad"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local MeetPanelParts = require(script.Parent:WaitForChild("MeetPanelParts"))
local MeetChoiceMath = require(script.Parent:WaitForChild("MeetChoiceMath"))
local GymJobs = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("GymJobs"))
local P = MeetPanelParts.Colours

local MeetChooser = {}

export type Handlers = {
	-- Pick exactly `kg`.
	set: (kg: number) -> (),
	-- The weight box's text changed; `submit` when the player pressed Enter in it.
	typed: (text: string, submit: boolean) -> (),
	confirm: () -> (),
}

export type Chooser = {
	draw: (state: MockMeetRemotes.MeetState, kg: number?, problem: string?) -> (),
	setTimer: (secondsLeft: number?) -> (),
	size: Vector2,
}

local TOUCH = UIStyle.isTouchOnly()
local W, PAD = if TOUCH then 576 else 664, if TOUCH then 20 else 24
local INNER = W - 2 * PAD
local ROWS, ROW_Y, ROW_H, ROW_STEP = 3, if TOUCH then 28 else 62, if TOUCH then 56 else 64, if TOUCH then 61 else 71
local NUMBER_Y, NUMBER_H = ROW_Y + ROWS * ROW_STEP + (if TOUCH then 4 else 6), if TOUCH then 58 else 78
local SHARE_Y, SHARE_H = NUMBER_Y + NUMBER_H + (if TOUCH then 9 else 10), if TOUCH then 48 else 52
local IF_Y, IF_H = SHARE_Y + SHARE_H + (if TOUCH then 9 else 11), if TOUCH then 56 else 92
local LOCK_Y, LOCK_H = IF_Y + IF_H + (if TOUCH then 9 else 12), if TOUCH then 52 else 62
-- The attempts in the title, and the - / + beside the weight.
local BOX_W, BOX_STEP = if TOUCH then 54 else 60, if TOUCH then 53 else 60
local STEPPER_W, WELL_W, STEPPER_GAP = if TOUCH then 58 else 62, if TOUCH then 186 else 224, if TOUCH then 8 else 12
local KEYS_Y = LOCK_Y + LOCK_H + 9
local SHARES = 8
local STEP = MockMeetConfig.WeightStepKg
-- Holding - or +: this long before it runs, then this long between steps.
local HOLD_WAIT, HOLD_EVERY = 0.35, 0.07

local text, frame, slant = MeetPanelParts.text, MeetPanelParts.frame, MeetPanelParts.slant
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- A row's small line said shorter, so a phone can draw it big enough to read (its words came out 7 points high, Studio
-- 2026-12-28).
local SHORTER = {
	{ "%s+·%s+", " · " }, { "STATE PT", "PT" }, { " IF YOU MAKE IT$", "" }, { "^BEATS YOUR (.-) KG MAX$", "BEATS YOUR %1 MAX" },
	{ "^OUT OF REACH THIS ATTEMPT$", "OUT OF REACH" }, { "^GETS YOU A GOOD LIFT$", "FOR A GOOD LIFT" },
	{ "^TOTAL ONLY, NO RECORDS$", "NO RECORDS" },
}
local function phoneLine(line: string): string
	for _, pair in ipairs(SHORTER) do
		line = string.gsub(line, pair[1], pair[2])
	end
	return line
end

-- One slanted attempt box: a made weight white, a miss red, the one being chosen outlined in yellow.
local function attemptBox(parent: Instance, x: number, y: number): (string, string) -> ()
	local edge = slant(parent, "Edge", x - 3, y - 3, BOX_W + 6, 36, P.yellow, 8)
	local fill = slant(parent, "Fill", x, y, BOX_W, 30, P.empty, 7)
	edge.ZIndex, fill.ZIndex = 4, 5
	local label = text(fill, "Text", 6, 0, BOX_W - 12, 30, if TOUCH then 19 else 18, P.white, CENTER)
	label.ZIndex = 5
	return function(words: string, look: string)
		label.Text = words
		edge.Visible = look == "now"
		fill.BackgroundColor3 = if look == "good" then P.white elseif look == "miss" then P.redFill
			elseif look == "now" then P.deep else P.empty
		label.TextColor3 = if look == "good" then P.ink elseif look == "now" then P.yellow
			elseif look == "miss" then P.white else P.muted
	end
end

--[[
	Builds it into `parent`, whose top-left corner is the panel's. On a phone there are no key hints and the panel is
	shorter by their line.
]]
-- The quest this attempt could still count for (a set quest: GymQuestConfig CleanLift, PerfectMeet): whose it is and the
-- least this attempt may weigh. Nil when there is none, a miss or a light attempt already lost it, or any weight will do.
local function questNeeds(state: MockMeetRemotes.MeetState): (string?, number?)
	local view, lift = GymJobs.view(), state.lift
	-- (a Mock Meet has no level and counts for nothing)
	if view == nil or lift == nil or state.level == nil then
		return nil, nil
	end
	local taken = state.attempts[lift] or {}
	local kg = GymQuestConfig.cleanKg(state.competitionNumber[lift] or 0, #taken + 1, STEP)
	if kg == nil then
		return nil, nil
	end
	for id in pairs(GymQuestConfig.Lines) do
		local entry = view.jobs[id]
		local job = if entry and entry.state == "Active" then GymQuestConfig.job(id, entry.job) else nil
		if job and ((job.kind == "CleanLift" and job.lift == lift) or job.kind == "PerfectMeet") then
			local clean = true
			for other, history in pairs(state.attempts) do
				if other == lift or job.kind == "PerfectMeet" then
					clean = clean and GymQuestConfig.stillClean(state.competitionNumber[other] or 0, history, STEP)
				end
			end
			if clean then
				return string.upper(id), kg
			end
		end
	end
	return nil, nil
end

function MeetChooser.build(parent: GuiObject, handlers: Handlers): Chooser
	local H = if TOUCH then LOCK_Y + LOCK_H + 16 else KEYS_Y + 38
	local panel = MeetPanelParts.panel(parent, "ChoosePanel", W, H)
	local body = panel.body
	local me = Players.LocalPlayer.Name

	-- ------------------------------------------------ the title, the attempts, the time left
	-- (over the panel's top edge but not out past its side: the coach's speech bubble stands there, Studio 2026-12-21)
	local title = MeetPanelParts.title(body, 0, if TOUCH then -26 else -30, if TOUCH then 44 else 54)
	local attempts = frame(body, "Attempts", 0, -14, 200, 30)
	attempts.ZIndex = 4
	local boxes = {}
	for index = 1, MeetConfig.AttemptsPerLift do
		boxes[index] = attemptBox(attempts, (index - 1) * BOX_STEP, 0)
	end
	local timerW = if TOUCH then 92 else 112
	local timer = slant(body, "Timer", W - (if TOUCH then 18 else 34) - timerW, -20, timerW, 42, P.yellow, 12)
	timer.ZIndex = 5
	local timerText = text(timer, "Text", 10, 2, timerW - 20, 38, 28, P.ink, CENTER)
	timerText.ZIndex = 5

	-- ------------------------------------------------ what you need
	-- (a phone has no room for the heading: the rows say it themselves)
	local needNote: TextLabel? = nil
	if not TOUCH then
		local _, note = MeetPanelParts.section(body, PAD, 32, INNER, "WHAT YOU NEED", 162, "")
		needNote = note
	end
	type RowUi = {
		button: TextButton, back: Frame, tile: Frame, tag: TextLabel, head: MeetPanelParts.Head, title: TextLabel,
		line: TextLabel, kg: TextLabel, unit: TextLabel, meter: MeetPanelParts.Meter, row: MeetChoiceMath.Row?,
	}
	local rows: { RowUi } = {}
	local shown: MockMeetRemotes.MeetState? = nil
	local chosen: number? = nil
	-- The weight that stood before the box was clicked into (clicking in clears it).
	local beforeTyping: number? = nil
	-- A row's weight, or for "any weight will do" the lightest allowed.
	local function pickRow(index: number)
		local ui = rows[index]
		local row = ui and ui.row
		if row == nil or row.locked or shown == nil then
			return
		end
		local kg = row.kg or shown.minKg
		if kg then
			handlers.set(kg)
		end
	end
	for index = 1, ROWS do
		local button = MeetPanelParts.button(body, "Need_" .. index, PAD, ROW_Y + (index - 1) * ROW_STEP, INNER, ROW_H,
			function()
				pickRow(index)
			end, 1.015)
		local back = slant(button, "Back", 0, 0, INNER, ROW_H, P.row)
		local tile = slant(button, "Tile", 0, 0, if TOUCH then 70 else 92, ROW_H, P.noPlace)
		rows[index] = if TOUCH then {
			button = button, back = back, tile = tile,
			tag = text(tile, "Tag", 9, 0, 50, ROW_H, 26, P.ink, CENTER),
			head = MeetPanelParts.head(button, 76, 9, 38),
			title = text(button, "Title", 121, 5, 204, 25, 21),
			line = text(button, "Line", 121, 30, 204, 22, 19, P.muted, nil, true),
			kg = text(button, "Kg", 326, 8, 84, 40, 32, P.white, RIGHT),
			unit = text(button, "Unit", 405, 19, 28, 24, 17), -- (left out on a phone: the weight under the rows says KG),
			meter = MeetPanelParts.meter(button, 420, 10, 110, 19),
			row = nil,
		} else {
			button = button, back = back, tile = tile,
			tag = text(tile, "Tag", 14, 0, 64, ROW_H, 28, P.ink, CENTER),
			head = MeetPanelParts.head(button, 100, 11, 42),
			title = text(button, "Title", 154, 9, 208, 24, 19),
			line = text(button, "Line", 154, 34, 208, 20, 15, P.muted, nil, true),
			kg = text(button, "Kg", 360, 10, 92, 44, 33, P.white, RIGHT),
			unit = text(button, "Unit", 456, 24, 34, 24, 18),
			meter = MeetPanelParts.meter(button, 500, 15, 98),
			row = nil,
		}
	end

	-- Whether the panel can be seen now: its screen is on and nothing round it is hidden.
	local function onScreen(): boolean
		local at: Instance? = body
		while at do
			if at:IsA("GuiObject") and not at.Visible then
				return false
			elseif at:IsA("ScreenGui") then
				return at.Enabled
			end
			at = at.Parent
		end
		return false
	end

	-- ------------------------------------------------ the weight
	local function nudge(by: number)
		local state, kg = shown, chosen
		if state == nil then
			return
		end
		local low, high = state.minKg or STEP, state.maxKg or math.huge
		local from = kg or state.suggestedKg or low
		-- (a typed 23 goes to the next step, not to 25.5)
		local on = if by > 0 then math.floor(from / STEP + 1e-6) else math.ceil(from / STEP - 1e-6)
		handlers.set(math.clamp((on + by) * STEP, low, high))
	end
	local function stepper(name: string, sign: string, x: number, by: number)
		local h = if TOUCH then NUMBER_H - 4 else 66
		local button = MeetPanelParts.button(body, name, x, NUMBER_Y + (NUMBER_H - h) / 2, STEPPER_W, h, function() end, 1.06)
		local fill = frame(button, "Fill", 0, 0, STEPPER_W, h, P.key)
		UIStyle.stroke(fill, P.white, 2, 0.35)
		text(button, "Sign", 0, 0, STEPPER_W, h - 4, 46, P.white, CENTER).Text = sign
		-- Pressed: one step at once; held: it runs.
		local holding = 0
		button.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			holding += 1
			local mine = holding
			nudge(by)
			task.wait(HOLD_WAIT)
			-- (let go anywhere, or the choice over: it stops)
			while holding == mine and onScreen() and input.UserInputState ~= Enum.UserInputState.End
				and input.UserInputState ~= Enum.UserInputState.Cancel do
				nudge(by)
				task.wait(HOLD_EVERY)
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				holding += 1
			end
		end)
		-- (a controller's A on it: one step; its shoulder buttons run, below)
		button.Activated:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.ButtonA then
				nudge(by)
			end
		end)
	end
	stepper("Less", "–", PAD, -1)
	stepper("More", "+", PAD + STEPPER_W + STEPPER_GAP + WELL_W + STEPPER_GAP, 1)
	local well = frame(body, "Well", PAD + STEPPER_W + STEPPER_GAP, NUMBER_Y, WELL_W, NUMBER_H, P.deep)
	frame(well, "Underline", 0, NUMBER_H - 4, WELL_W, 4, P.yellow)
	local box = Instance.new("TextBox")
	box.Selectable = false -- (a controller uses - and +, or its shoulder buttons)
	box.Name = "Weight"
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(8, 0)
	box.Size = UDim2.fromOffset(WELL_W - (if TOUCH then 60 else 74), NUMBER_H - 4)
	box.ClearTextOnFocus = true
	box.Text = ""
	box.PlaceholderText = "0"
	box.PlaceholderColor3 = P.muted
	box.TextColor3 = P.white
	-- A fixed size, not TextScaled: a phone's keyboard drew a TextScaled box's number tiny (user 2026-11-24).
	box.TextSize = if TOUCH then 46 else 58
	box.FontFace = UIStyle.heading()
	box.TextXAlignment = RIGHT
	box.Parent = well
	text(well, "Unit", WELL_W - (if TOUCH then 48 else 58), if TOUCH then 19 else 30, if TOUCH then 42 else 50, if TOUCH then 30 else 34,
		if TOUCH then 24 else 26, P.yellow).Text = "KG"
	local wordsX = 2 * (STEPPER_W + STEPPER_GAP) + WELL_W + (if TOUCH then 14 else 20)
	local jump = text(body, "Jump", PAD + wordsX, NUMBER_Y + (if TOUCH then 5 else 10), INNER - wordsX, 24, if TOUCH then 19 else 17,
		P.white, nil, true)
	jump.RichText = true
	local share = text(body, "Share", PAD + wordsX, NUMBER_Y + (if TOUCH then 30 else 42), INNER - wordsX, 24,
		if TOUCH then 19 else 17, P.white, nil, true)
	share.RichText = true

	-- ------------------------------------------------ the shares of your max
	type ShareUi = { button: TextButton, edge: Frame, fill: Frame, percent: TextLabel, kg: TextLabel, value: number? }
	local shares: { ShareUi } = {}
	for index = 1, SHARES do
		local ui: ShareUi
		local button = MeetPanelParts.button(body, "Share_" .. index, PAD, SHARE_Y, 72, SHARE_H, function()
			if ui.value then
				handlers.set(ui.value)
			end
		end, 1.06)
		ui = {
			button = button,
			edge = frame(button, "Edge", 0, 0, 0, 0),
			fill = frame(button, "Fill", 0, 0, 0, 0),
			percent = text(button, "Percent", 6, 5, 60, 22, if TOUCH then 20 else 18, P.white, CENTER),
			kg = text(button, "Kg", 6, 28, 60, 18, if TOUCH then 19 else 15, P.muted, CENTER, true),
			value = nil,
		}
		ui.percent.ZIndex, ui.kg.ZIndex = 3, 3
		shares[index] = ui
	end
	-- As many buttons as there are weights, side by side across the panel.
	local laidOut = 0
	local function layShares(count: number)
		if count == laidOut or count == 0 then
			return
		end
		laidOut = count
		-- (they lean into each other, so the gaps look even)
		local lean = 10
		local w = (INNER + (count - 1) * (lean - 5)) / count
		for index, ui in ipairs(shares) do
			ui.button.Visible = index <= count
			if index > count then
				continue
			end
			local x = PAD + (index - 1) * (w - lean + 5)
			ui.button.Size = UDim2.fromOffset(w, SHARE_H)
			ui.button.Position = UDim2.fromOffset(x + w / 2, SHARE_Y + SHARE_H / 2)
			ui.edge:Destroy()
			ui.fill:Destroy()
			ui.edge = slant(ui.button, "Edge", 0, 0, w, SHARE_H, P.empty, lean)
			ui.fill = slant(ui.button, "Fill", 2.5, 2, w - 5, SHARE_H - 4, P.key, lean - 0.6)
			ui.fill.ZIndex = 2
			ui.percent.Size = UDim2.fromOffset(w - 16, if TOUCH then 23 else 22)
			ui.percent.Position = UDim2.fromOffset(8, if TOUCH then 2 else 5)
			ui.kg.Size = UDim2.fromOffset(w - 16, if TOUCH then 21 else 18)
			ui.kg.Position = UDim2.fromOffset(7, if TOUCH then 23 else 28)
		end
	end

	-- ------------------------------------------------ if you make it, if you miss
	local makeW = if TOUCH then 338 else 374
	local make = frame(body, "Make", PAD, IF_Y, makeW, IF_H, P.row)
	frame(make, "Edge", 0, 0, 6, IF_H, P.white)
	local makeTitle = text(make, "Title", if TOUCH then 14 else 20, if TOUCH then 4 else 8, if TOUCH then 80 else 84, if TOUCH then 21 else 22, if TOUCH then 19 else 18)
	makeTitle.Text = "MAKE IT" -- (short: room for what it adds)
	-- (what it adds to their Competition Number and technique: user 2026-12-28, "letting players know how much stats you get not just coins")
	local tag = frame(make, "Tag", if TOUCH then 102 else 106, if TOUCH then 4 else 8, if TOUCH then 232 else 262, if TOUCH then 20 else 22, P.yellow)
	local tagText = text(tag, "Text", 4, 0, if TOUCH then 224 else 254, if TOUCH then 20 else 22, if TOUCH then 18 else 15, P.ink, CENTER)
	local function stat(from: Frame, name: string, x: number, w: number): (TextLabel, TextLabel)
		-- (a phone: one line, its unit in the value, no name under it)
		local value = if TOUCH then text(from, name, x, 25, w, 27, 24) else text(from, name, x, 32, w, 32, 26)
		value.RichText = true
		local under = text(from, name .. "Name", x, 64, w, 20, 15, P.muted, nil, true)
		under.Visible = not TOUCH
		return value, under
	end
	local placeValue, placeName = stat(make, "Place", if TOUCH then 14 else 20, if TOUCH then 114 else 146)
	local pointsValue, pointsName = stat(make, "Points", if TOUCH then 134 else 176, if TOUCH then 96 else 86)
	local totalValue, totalName = stat(make, "Total", if TOUCH then 236 else 268, if TOUCH then 96 else 100)
	placeName.Text, pointsName.Text, totalName.Text = "PLACE", "POINTS", "TOTAL"
	local miss = frame(body, "Miss", PAD + makeW + 10, IF_Y, INNER - makeW - 10, IF_H, P.row)
	local missEdge = frame(miss, "Edge", 0, 0, 6, IF_H, P.redFill)
	text(miss, "Title", if TOUCH then 14 else 20, if TOUCH then 4 else 8, 160, if TOUCH then 21 else 22, if TOUCH then 19 else 18).Text = "MISS IT"
	local missValue, missName = stat(miss, "What", if TOUCH then 14 else 20, INNER - makeW - 10 - (if TOUCH then 20 else 30))

	-- ------------------------------------------------ lock it in
	local lock = MeetPanelParts.button(body, "Confirm", PAD, LOCK_Y, INNER, LOCK_H, handlers.confirm, 1.015)
	lock:SetAttribute("PadFirst", true) -- (a controller starts on it: UI/GamepadMenus)
	local lockFill = slant(lock, "Fill", 0, 0, INNER, LOCK_H, P.yellow, 16)
	local lockText = text(lock, "Text", 50, 0, INNER - 100, LOCK_H, 32, P.ink, CENTER)
	UIStyle.cue(lock, "chevron", UDim2.fromOffset(INNER - 66, (LOCK_H - 24) / 2), 24, P.ink)
	local keys = frame(body, "Keys", PAD, KEYS_Y, INNER, 24)
	keys.Visible = not TOUCH
	do
		-- A white key cap with its letter, then what it does.
		local at = 58
		local function cap(letter: string, w: number)
			local key = frame(keys, "Cap", at, 0, w, 23, P.white)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0, 5)
			round.Parent = key
			text(key, "Letter", 2, 1, w - 4, 20, 15, P.ink, CENTER).Text = letter
			at += w + 5
		end
		local function does(words: string, w: number)
			text(keys, "Does", at + 2, 1, w, 21, 15, P.muted, nil, true).Text = words
			at += w + 10
		end
		cap("1", 24)
		cap("2", 24)
		cap("3", 24)
		does("PICK A ROW", 100)
		cap("<", 26)
		cap(">", 26)
		does("WEIGHT", 68)
		cap("ENTER", 66)
		does("LOCK IN", 70)
	end
	-- The same line for a controller: its own button pictures.
	local padKeys = frame(body, "PadKeys", PAD, KEYS_Y, INNER, 24)
	padKeys.BackgroundTransparency = 1
	do
		local at = 120
		local function picture(key: Enum.KeyCode, w: number)
			local image = Instance.new("ImageLabel")
			image.Name = key.Name
			image.BackgroundTransparency = 1
			image.Position, image.Size = UDim2.fromOffset(at, 1), UDim2.fromOffset(w, 28)
			image.ScaleType = Enum.ScaleType.Fit
			image.Parent = padKeys
			Gamepad.follow(function(active)
				if active then
					image.Image = Gamepad.picture(key)
				end
			end)
			at += w + 6
		end
		local function does(words: string, w: number)
			text(padKeys, "Does", at + 2, 1, w, 21, 17, P.muted, nil, true).Text = words
			at += w + 24
		end
		picture(Enum.KeyCode.ButtonL1, 44)
		picture(Enum.KeyCode.ButtonR1, 44)
		does("WEIGHT", 76)
		picture(Enum.KeyCode.ButtonA, 34)
		does("LOCK IN", 80)
	end
	Gamepad.follow(function(active)
		keys.Visible, padKeys.Visible = not TOUCH and not active, active
	end)

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box:IsFocused() then
			handlers.typed(box.Text, false)
		end
	end)
	box.FocusLost:Connect(function(enterPressed)
		-- (clicked in and out again without typing: the weight stays as it was)
		if box.Text == "" and not enterPressed and beforeTyping then
			box.Text = MeetPanelParts.kg(beforeTyping)
			handlers.set(beforeTyping)
			return
		end
		handlers.typed(box.Text, enterPressed)
	end)

	-- ------------------------------------------------ the keys
	-- (only while the panel is really on the screen, and never while a box, or Roblox's own chat, is being typed in)
	local function typing(): boolean
		local chat = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		return UserInputService:GetFocusedTextBox() ~= nil or (chat ~= nil and chat.IsFocused)
	end
	local ROW_KEYS: { [Enum.KeyCode]: number } = {
		[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3,
	}
	local pressed = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		local key = input.KeyCode
		if (key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1) and onScreen() then
			-- A controller's shoulder buttons: less and more, held they run.
			local by = if key == Enum.KeyCode.ButtonL1 then -1 else 1
			nudge(by)
			task.wait(HOLD_WAIT)
			while input.UserInputState ~= Enum.UserInputState.End and onScreen() do
				nudge(by)
				task.wait(HOLD_EVERY)
			end
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard or typing() or not onScreen() then
			return
		end
		-- (the arrows also turn the player's camera, so theirs may come marked as used)
		if gameProcessed and key ~= Enum.KeyCode.Left and key ~= Enum.KeyCode.Right then
			return
		end
		if ROW_KEYS[key] then
			pickRow(ROW_KEYS[key])
		elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.Right then
			local by = if key == Enum.KeyCode.Left then -1 else 1
			nudge(by)
			task.wait(HOLD_WAIT)
			while UserInputService:IsKeyDown(key) and onScreen() and not typing() do
				nudge(by)
				task.wait(HOLD_EVERY)
			end
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			handlers.confirm()
		end
	end)
	parent.Destroying:Connect(function()
		pressed:Disconnect()
	end)

	-- ------------------------------------------------ drawing
	local chooser = { size = Vector2.new(W, H) } :: Chooser

	chooser.setTimer = function(secondsLeft: number?)
		timer.Visible = secondsLeft ~= nil
		if secondsLeft then
			local whole = math.max(0, math.ceil(secondsLeft))
			timerText.Text = string.format("%d:%02d", whole // 60, whole % 60)
			timer.BackgroundColor3 = if whole <= 10 then P.redFill else P.yellow
			timerText.TextColor3 = if whole <= 10 then P.white else P.ink
		end
	end

	local function bright(words: string, colour: Color3?): string
		return string.format('<font color="#%s">%s</font>', (colour or P.white):ToHex(), words)
	end
	local function gain(value: number, words: string): (string, Color3)
		return (if value > 0 then "+" else "") .. words, if value > 0 then P.green else P.white
	end

	chooser.draw = function(state: MockMeetRemotes.MeetState, kg: number?, problem: string?)
		shown, chosen = state, kg
		local lift = state.lift or ""
		local cn = state.competitionNumber[lift] or 0
		local number = state.attemptNumber or 1

		attempts.Position = UDim2.fromOffset(title.set(string.upper(lift)) + 4, -14)
		local taken = state.attempts[lift] or {}
		local last: number? = nil
		for index, set in ipairs(boxes) do
			local attempt = taken[index]
			if attempt and attempt.result == "Passed" then
				set("PASS", "wait")
			elseif attempt then
				set(MeetPanelParts.kg(attempt.weightKg), if attempt.result == "GoodLift" then "good" else "miss")
				last = attempt.weightKg
			else
				set(if index == number and index == #boxes then "LAST" else MeetPanelParts.ordinal(index),
					if index == number then "now" else "wait")
			end
		end

		-- What you need.
		local list = MeetChoiceMath.rows(state, me)
		if needNote then
			needNote.Text = if state.race and state.level then "WHAT EACH PLACE PAYS AT THE END" else ""
		end
		for index, ui in ipairs(rows) do
			local row = list[index]
			ui.row = row
			ui.button.Visible = row ~= nil
			if row == nil then
				continue
			end
			local on = kg ~= nil and row.kg ~= nil and math.abs(row.kg - kg) < 1e-6
			local locked = row.locked == true
			ui.back.BackgroundColor3 = if on then P.yellow else P.row
			ui.tile.BackgroundColor3 = MeetPanelParts.placeColour(row.place)
			ui.tag.Text = if row.place then MeetPanelParts.ordinal(row.place) else row.tag or ""
			ui.tag.TextColor3 = MeetPanelParts.placeInk(row.place)
			ui.head.set(row.who)
			ui.title.Text, ui.line.Text = row.title, if TOUCH then phoneLine(row.line) else row.line
			ui.title.TextColor3 = if on then P.ink else P.white
			ui.line.TextColor3 = if on then Color3.fromRGB(70, 56, 10) else P.muted
			ui.kg.Text = if row.kg then MeetPanelParts.kg(row.kg) else "ANY"
			ui.kg.TextColor3 = if on then P.ink else P.white
			ui.unit.Text = if row.kg and not TOUCH then "KG" else ""
			ui.unit.TextColor3 = ui.kg.TextColor3
			if row.kg then
				local level, word = MeetChoiceMath.hardness(row.kg, cn, state.lift, state.classLabel)
				ui.meter.set(level, if locked then "TOO HEAVY" else word, on)
			else
				ui.meter.set(1, "NO RISK", on)
			end
			-- Out of reach: all of it dimmer.
			local dim = if locked then 0.5 else 0
			ui.kg.TextTransparency, ui.unit.TextTransparency, ui.title.TextTransparency = dim, dim, dim
		end

		-- The weight.
		if not box:IsFocused() then
			beforeTyping = kg
			box.Text = if kg then MeetPanelParts.kg(kg) else ""
		end
		local over = kg ~= nil and cn > 0 and AttemptChoice.isOverLimit(cn, kg)
		local questBy, questKg = questNeeds(state)
		if problem and kg then
			-- (short enough to read at this size: the range, or the step)
			local low, high = state.minKg or 0, state.maxKg or math.huge
			jump.Text = bright(if kg < low - 1e-6 or kg > high + 1e-6
				then string.format("%s TO %s KG ONLY", MeetPanelParts.kg(low), MeetPanelParts.kg(high))
				else string.format("STEPS OF %s KG ONLY", MeetPanelParts.kg(STEP)), P.red)
		elseif over then
			jump.Text = bright("NO RECORDS THIS HEAVY", P.purple)
		elseif kg and questKg and kg < questKg - 1e-6 then
			jump.Text = bright(string.format("%s NEEDS %s KG", questBy or "", MeetPanelParts.kg(questKg)), P.yellow)
		elseif kg and last then
			local by = kg - last
			jump.Text = if by == 0 then "SAME AS YOUR LAST LIFT"
				else bright(string.format("%s%s KG", if by > 0 then "+" else "-", MeetPanelParts.kg(math.abs(by))))
					.. bright(" FROM LAST LIFT", P.muted)
		else
			jump.Text = bright("FIRST LIFT:") .. bright(" PLAY IT SAFE", P.muted)
		end
		share.Text = if kg and cn > 0
			then bright(string.format("%d%%", math.floor(kg / cn * 100 + 0.5)))
				.. bright(string.format(" OF YOUR MAX (%s)", MeetPanelParts.kg(math.floor(cn * 10 + 0.5) / 10)), P.muted)
			else ""

		-- The shares.
		local picks = AttemptChoice.quickPicks(cn, state.minKg or 0, state.maxKg or 0, STEP)
		layShares(#picks)
		for index, ui in ipairs(shares) do
			local value = picks[index]
			ui.value = value
			if value then
				local on = kg ~= nil and math.abs(value - kg) < 1e-6
				local past = AttemptChoice.isOverLimit(cn, value)
				ui.percent.Text = string.format("%d%%", math.floor(value / cn * 100 + 0.5))
				ui.kg.Text = MeetPanelParts.kg(value) .. (if TOUCH then "" else " KG")
				ui.edge.BackgroundColor3 = if on then P.yellow elseif past then P.purple else P.empty
				ui.fill.BackgroundColor3 = if on then P.yellow else P.key
				ui.percent.TextColor3 = if on then P.ink elseif past then P.purple else P.white
				ui.kg.TextColor3 = if on then Color3.fromRGB(70, 56, 10) else P.muted
			end
		end

		-- What it does.
		local ok = kg ~= nil and problem == nil
		if ok and kg then
			local outcome = MeetChoiceMath.outcome(state, kg)
			tag.Visible = outcome.tag ~= nil
			tagText.Text = outcome.tag or ""
			if TOUCH then
				-- (both stats at once: the tag takes the whole row, or its words are too small to read on a phone; MISS IT is beside it)
				local long = #tagText.Text > 22
				makeTitle.Visible = not long
				tag.Position, tag.Size = UDim2.fromOffset(if long then 12 else 102, 4), UDim2.fromOffset(if long then 322 else 232, 20)
				tagText.Size = UDim2.fromOffset(if long then 314 else 224, 20)
			end
			tag.BackgroundColor3 = if outcome.overLimit then P.purple elseif outcome.hint then P.muted elseif outcome.tag == "NEW BEST" then P.yellow else P.green
			local from, to = outcome.placeFrom, outcome.placeTo
			if to == nil then
				placeValue.Text, placeName.Text = "GOOD LIFT", "NO PLACE HERE"
			else
				placeName.Text = "PLACE"
				placeValue.Text = if from == nil then bright(MeetPanelParts.ordinal(to), P.green)
					elseif from == to then "STAY " .. MeetPanelParts.ordinal(to)
					else MeetPanelParts.ordinal(from) .. " &gt; "
						.. bright(MeetPanelParts.ordinal(to), if to < from then P.green else P.red)
			end
			pointsValue.Text, pointsValue.TextColor3 = gain(outcome.pointsGain,
				string.format(if TOUCH then "%.2f PTS" else "%.2f", outcome.pointsGain))
			totalValue.Text, totalValue.TextColor3 = gain(outcome.totalGain, MeetPanelParts.kg(outcome.totalGain) .. " KG")
			missValue.Text, missName.Text = outcome.missTitle, outcome.missLine
			missValue.TextColor3 = if outcome.missLook == "good" then P.green else P.red
			missEdge.BackgroundColor3 = if outcome.missLook == "good" then P.green else P.redFill
		else
			tag.Visible = false
			for _, label in ipairs({ placeValue, pointsValue, totalValue, missValue }) do
				label.Text, label.TextColor3 = "—", P.white
			end
			missName.Text = ""
		end
		lockText.Text = if ok and kg then "LOCK IN " .. MeetPanelParts.kg(kg) .. " KG"
			elseif kg then "PICK ANOTHER WEIGHT" else "TYPE OR PICK A WEIGHT"
		lockFill.BackgroundColor3 = if ok then P.yellow else Color3.fromRGB(122, 112, 74)
	end

	return chooser
end

return MeetChooser
