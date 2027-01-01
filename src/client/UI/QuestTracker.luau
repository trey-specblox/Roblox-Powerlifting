--!strict
--[[
	QuestTracker
	Client / UI

	The quests you have, on the right side of the screen (user 2026-11-19, from their reference picture: an "!" header
	with the count, each task in white with its time left in yellow under it, and a thin line between them).

		- shows a coach's quest once you asked them for it ("Got a squat quest for me?", CoachDialogue) or once a meet
		  moved it, until the daily reset
		- a finished quest says so for a moment, then leaves the list; nothing to show means nothing on screen
		- the timer counts down to the daily reset (the server's UTC day); at zero it asks the server again

	Phones show it in the top right corner (their player list is folded away and the jump button is bottom right);
	computers show it on the right, below where the SESSION GAINS panel (GainDisplay) can grow, clear of the player
	list in the top right.

	THE GYM PEOPLE'S JOBS (user 2026-12-23, GymJobs) come after them, at most GymQuestConfig.MaxActive: a lower row each,
	what to do, how far along it is, and who to go back to once it is done.

	THE ROAD TO NATIONALS stands above the quests, always (UI/WhatsNext; user 2027-01-01: "they should want to do meets but dont
	understand what they are working for"): where the player is on it and a bar. With quests under it, it is one line and its bar.
	When a meet has added to it, the bar fills up and a green "+1" stands beside it for a moment.

	Display only: the server keeps the quests (QuestService, ProfileOperations).

	PERFORMANCE: a few labels; the timer text updates once a second.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
local RoadConfig = require(Shared:WaitForChild("Config"):WaitForChild("RoadConfig"))
local QuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("QuestConfig"))
local GymPeopleConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymPeopleConfig"))
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local QuestRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("QuestRemotes"))

local GymJobs = require(script.Parent:WaitForChild("GymJobs"))
local WhatsNext = require(script.Parent:WaitForChild("WhatsNext"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours

local QuestTracker = {}

local WIDTH = 320
local HEADER_HEIGHT = 36
local ROW_HEIGHT = 80
local NEXT_HEIGHT = 78
-- The same with quests under it: no line about how.
local NEXT_SHORT = 48
local JOB_GREEN = Color3.fromRGB(120, 230, 110)
-- A phone shows it this much bigger, so the words stay readable on a small screen.
local PHONE_SIZE = 1.3
-- On a computer: how far under the middle of the screen it starts, and what stays free under it.
local PC_DOWN, BOTTOM = 130, 12
-- Seconds a finished quest stays on the list, saying it's done.
local DONE_SECONDS = 20
local LIFT_ORDER = { "Squat", "Bench", "Deadlift" }

local started = false
local remotes: QuestRemotes.RemoteSet? = nil
-- Set by start: shows a fresh set of views from the server.
local showViews: ((any) -> ())? = nil
-- The coaches' quests as they stand, by lift (empty until the server has answered), and who hears of new numbers.
local current: { [string]: any } = {}
local listeners: { () -> () } = {}

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local hours = seconds // 3600
	local minutes = (seconds % 3600) // 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, seconds % 60)
	end
	return string.format("%d:%02d", minutes, seconds % 60)
end

--[[
	New quest views from the server (QuestRemotes.GET or TAKE). CoachDialogue calls this after taking a quest so the
	tracker shows it at once.
]]
function QuestTracker.show(views: any)
	if showViews and typeof(views) == "table" then
		(showViews :: (any) -> ())(views)
	end
end

-- The coaches' quests (QuestRemotes.QuestView by lift), for the quest board (QuestsMenu).
function QuestTracker.views(): { [string]: any }
	return current
end

function QuestTracker.onChange(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

-- Asks the server for today's quests and shows them (tries again shortly if the server was busy).
function QuestTracker.refresh()
	local set = remotes
	if set == nil then
		return
	end
	task.spawn(function()
		for _ = 1, 8 do
			local ok, views = pcall(function()
				return set.get:InvokeServer()
			end)
			if ok and typeof(views) == "table" then
				QuestTracker.show(views)
				return
			end
			task.wait(2)
		end
	end)
end

function QuestTracker.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local set = QuestRemotes.waitForClient(ReplicatedStorage)
	remotes = set

	local gui = Instance.new("ScreenGui")
	gui.Name = "QuestTracker"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	UIStyle.fitToScreen(gui)

	local phone = UIStyle.isTouchOnly()
	local holder = Instance.new("Frame")
	holder.Name = "Quests"
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = if phone then UDim2.new(1, -16, 0, 12) else UDim2.new(1, -16, 0.5, PC_DOWN)
	holder.Size = UDim2.fromOffset(WIDTH, HEADER_HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	-- Everything sits in `box`, drawn bigger on a phone (its own UIScale; the screen fitting scales `holder`).
	local size = if phone then PHONE_SIZE else 1
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromOffset(WIDTH, HEADER_HEIGHT)
	box.BackgroundTransparency = 1
	box.Parent = holder
	local boxScale = Instance.new("UIScale")
	boxScale.Scale = size
	boxScale.Parent = box

	-- The header: a round "!" and CURRENT QUESTS [n].
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.Position = UDim2.fromOffset(0, 4)
	mark.Size = UDim2.fromOffset(28, 28)
	mark.BackgroundColor3 = C.ink
	mark.BackgroundTransparency = 0.2
	mark.Parent = box
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = mark
	UIStyle.stroke(mark, C.white, 2)
	local bang = UIStyle.text(mark, "Bang", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 22, C.white, UIStyle.heading())
	bang.TextXAlignment = Enum.TextXAlignment.Center
	bang.TextYAlignment = Enum.TextYAlignment.Center
	bang.Text = "!"
	-- (the road's own header; the quests' moves down under it)
	local road = UIStyle.text(box, "Road", UDim2.fromOffset(4, 0), UDim2.new(1, -8, 0, HEADER_HEIGHT), 24, C.yellow, UIStyle.heading())
	road.TextYAlignment = Enum.TextYAlignment.Center
	road.TextWrapped = false
	road.TextStrokeColor3 = C.ink
	road.TextStrokeTransparency = 0
	road.Text = RoadConfig.Words.Title
	road.Visible = false
	local title = UIStyle.text(box, "Title", UDim2.fromOffset(38, 0), UDim2.new(1, -38, 0, HEADER_HEIGHT), 24, C.white,
		UIStyle.heading())
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.TextWrapped = false
	title.TextStrokeColor3 = C.ink
	title.TextStrokeTransparency = 0

	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.Position = UDim2.fromOffset(0, HEADER_HEIGHT)
	list.Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT)
	list.BackgroundTransparency = 1
	list.Parent = box
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local addSound = Instance.new("Sound")
	addSound.Name = "QuestAdded"
	addSound.SoundId = GearStatsConfig.Sounds.Tick
	addSound.Volume = 0.4
	addSound.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")

	type Row = { frame: Frame, task: TextLabel, timer: TextLabel }
	local rows: { [string]: Row } = {}
	-- Server views, and when each finished quest finished here (it leaves the list DONE_SECONDS later).
	local finishedAt: { [string]: number } = {}
	-- When today's quests reset, on this client's clock.
	local resetAt = os.clock() + 86400
	local everShown = false

	local function rowFor(lift: string, index: number): Row
		local row = rows[lift]
		if row == nil then
			local frame = Instance.new("Frame")
			frame.Name = lift
			frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
			frame.BackgroundTransparency = 1
			frame.Parent = list
			local taskText = UIStyle.text(frame, "Task", UDim2.fromOffset(4, 4), UDim2.new(1, -8, 0, 48), 20, C.white,
				UIStyle.heading())
			taskText.TextYAlignment = Enum.TextYAlignment.Top
			taskText.TextStrokeColor3 = C.ink
			taskText.TextStrokeTransparency = 0
			local timer = UIStyle.text(frame, "Timer", UDim2.new(0, 4, 0, 52), UDim2.new(1, -8, 0, 20), 18, C.yellow,
				UIStyle.heading())
			timer.TextXAlignment = Enum.TextXAlignment.Right
			timer.TextWrapped = false
			timer.TextStrokeColor3 = C.ink
			timer.TextStrokeTransparency = 0
			local line = Instance.new("Frame")
			line.Name = "Line"
			line.AnchorPoint = Vector2.new(0, 1)
			line.Position = UDim2.new(0, 4, 1, -2)
			line.Size = UDim2.new(0.62, 0, 0, 2)
			line.BackgroundColor3 = C.white
			line.BorderSizePixel = 0
			line.Parent = frame
			row = { frame = frame, task = taskText, timer = timer }
			rows[lift] = row
		end
		row.frame.LayoutOrder = index
		return row :: Row
	end

	-- Where they are on the road: the goal, a bar, how to get there. All of it is one button.
	local nextRow: { button: TextButton, goal: TextLabel, how: TextLabel, track: Frame, fill: Frame, more: TextLabel }? = nil
	local lastGoal: WhatsNext.Goal? = nil
	local function makeNext()
		local button = Instance.new("TextButton")
		button.Name = "Next"
		button.Text = ""
		button.AutoButtonColor = false
		button.Size = UDim2.new(1, 0, 0, NEXT_HEIGHT)
		button.BackgroundTransparency = 1
		button.Position = UDim2.fromOffset(0, HEADER_HEIGHT)
		button.Parent = box
		local function line(name: string, y: number, height: number, size: number, colour: Color3): TextLabel
			local words = UIStyle.text(button, name, UDim2.fromOffset(4, y), UDim2.new(1, -8, 0, height), size, colour, UIStyle.heading())
			words.TextStrokeColor3 = C.ink
			words.TextStrokeTransparency = 0
			words.TextWrapped = false
			words.TextScaled = true
			local most = Instance.new("UITextSizeConstraint")
			most.MaxTextSize = size
			most.Parent = words
			return words
		end
		local goal, how = line("Goal", 2, 26, 21, C.white), line("How", 46, 22, 17, C.yellow)
		local track = Instance.new("Frame")
		track.Name = "Track"
		track.Position = UDim2.fromOffset(4, 32)
		track.Size = UDim2.new(1, -8, 0, 9)
		track.BackgroundColor3 = C.ink
		track.BorderSizePixel = 0
		track.Parent = button
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BackgroundColor3 = C.yellow
		fill.BorderSizePixel = 0
		fill.Parent = track
		for _, piece in ipairs({ track, fill }) do
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = piece
		end
		button.Activated:Connect(function()
			addSound:Play()
			WhatsNext.press()
		end)
		local more = line("More", 2, 26, 22, JOB_GREEN)
		more.TextXAlignment = Enum.TextXAlignment.Right
		more.TextTransparency, more.TextStrokeTransparency = 1, 1
		nextRow = { button = button, goal = goal, how = how, track = track, fill = fill, more = more }
	end

	-- On a phone the first day's card (UI/Tutorial) reaches over the list: the list waits until it is gone.
	local wanted = false
	local dayCard: GuiObject? = nil
	-- The meet hall's standings (Meet/LocalMeetLobbyUI) stand in the same corner: the list waits while they show.
	local standings: GuiObject? = nil
	local venue: ScreenGui? = nil
	-- On a phone the stats-gained list (UI/GainDisplay) can reach up over it: the list waits then too.
	local gains: GuiObject? = nil
	local function fit()
		local card = dayCard
		local over = phone and gains ~= nil and gains.Visible and gains.AbsolutePosition.Y < holder.AbsolutePosition.Y + holder.AbsoluteSize.Y
		local meet = venue ~= nil and venue.Enabled and standings ~= nil and standings.Visible
		-- (a new title's panel, UI/RankMoment, reaches over it on a phone: play test 2026-12-29)
		local title = phone and player.PlayerGui:FindFirstChild("TitleUnlocked") ~= nil
		-- (a mock meet's LEAVE stands in this corner on a phone: play test 2027-01-01)
		local mock = phone and player:GetAttribute(MockMeetConfig.SlotAttribute) ~= nil
		holder.Visible = wanted and not mock and not meet and not (phone and card ~= nil and card.Visible) and not over and not title
	end
	task.spawn(function()
		local hall = player:WaitForChild("PlayerGui"):WaitForChild("LocalMeetVenue", 60)
		local board = hall and hall:WaitForChild("Standings", 10)
		if hall and hall:IsA("ScreenGui") and board and board:IsA("GuiObject") then
			venue, standings = hall, board
			hall:GetPropertyChangedSignal("Enabled"):Connect(fit)
			board:GetPropertyChangedSignal("Visible"):Connect(fit)
			fit()
		end
	end)
	if phone then
		task.spawn(function()
			local playerGui = player:WaitForChild("PlayerGui")
			local function heard(child: Instance)
				if child.Name == "TitleUnlocked" then
					task.defer(fit)
				end
			end
			playerGui.ChildAdded:Connect(heard)
			playerGui.ChildRemoved:Connect(heard)
		end)
		task.spawn(function()
			local day = player:WaitForChild("PlayerGui"):WaitForChild("Tutorial", 60)
			local card = day and day:WaitForChild("Card", 10)
			if card and card:IsA("GuiObject") then
				dayCard = card
				card:GetPropertyChangedSignal("Visible"):Connect(fit)
				fit()
			end
		end)
	end
	task.spawn(function()
		local screen = player:WaitForChild("PlayerGui"):WaitForChild("Gains", 60)
		local board = screen and screen:WaitForChild("SessionGains", 10)
		if board and board:IsA("GuiObject") then
			gains = board
			board:GetPropertyChangedSignal("Visible"):Connect(fit)
			board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			fit()
		end
	end)
	-- (a low window: a long list moves up instead of running out at the bottom)
	if not phone then
		UIStyle.keepAboveBottom(holder, function(): number
			return BOTTOM
		end)
	end
	-- Would the road and this many quests reach up into the stats-gained list beside a rack? (Then the quests have the place.)
	local function crowded(quests: number): boolean
		local board = gains
		if phone or quests == 0 or board == nil or not board.Visible then
			return false
		end
		local tall = 2 * HEADER_HEIGHT + NEXT_SHORT + quests * ROW_HEIGHT
		local area = gui.AbsoluteSize.Y
		return area / 2 + (PC_DOWN + tall) * UIStyle.screenScale() > area - BOTTOM
	end

	local function draw()
		local shown = 0
		local now = os.clock()
		for index, lift in ipairs(LIFT_ORDER) do
			local view = current[lift]
			local doneAt = finishedAt[lift]
			local active = typeof(view) == "table" and not view.done and (view.taken or (view.goodLifts or 0) > 0)
			local justDone = doneAt ~= nil and now - doneAt < DONE_SECONDS
			if active or justDone then
				shown += 1
				local row = rowFor(lift, index)
				row.frame.Visible = true
				local coach = QuestConfig.Coaches[lift]
				local plural = QuestConfig.Plural[lift] or lift
				if justDone and not active then
					row.task.Text = string.format("%s's quest done!", if coach then coach.name else lift)
					row.task.TextColor3 = C.yellow
					row.timer.Text = "--:--"
				else
					row.task.Text = string.format("Make %d good %s in a meet! (%d/%d)", view.needed, plural, view.goodLifts,
						view.needed)
					row.task.TextColor3 = C.white
					row.timer.Text = clock(resetAt - now)
				end
			elseif rows[lift] then
				rows[lift].frame.Visible = false
			end
		end
		-- The gym people's jobs.
		local jobs = GymJobs.view()
		for index, person in ipairs(GymPeopleConfig.People) do
			local entry = jobs and jobs.jobs[person.id]
			local job = entry and GymQuestConfig.job(person.id, entry.job)
			local key = "Job_" .. person.id
			if entry and job and (entry.state == "Active" or entry.state == "Ready") then
				shown += 1
				local row = rowFor(key, 10 + index)
				row.frame.Visible = true
				local back = entry.state == "Ready" and job.to == nil
				row.task.Text = if back then string.format("Done! Go back to %s", person.name) else job.task
				row.task.TextColor3 = if back then JOB_GREEN else C.white
				row.timer.Text = if back or job.need <= 1 then ""
					elseif job.kind == "Train" or job.kind == "Cardio" or job.kind == "Room" then string.format("%s / %s", clock(entry.progress), clock(job.need))
					else string.format("%d/%d", entry.progress, job.need)
			elseif rows[key] then
				rows[key].frame.Visible = false
			end
		end
		local goal = if crowded(shown) then nil else WhatsNext.goal()
		if goal and nextRow == nil then
			makeNext()
		end
		local row = nextRow
		if row then
			row.button.Visible = goal ~= nil
			if goal then
				row.goal.Text, row.how.Text = goal.goal, goal.how
				row.track.Visible = goal.share ~= nil
				row.how.Visible = shown == 0 or goal.share == nil
				row.how.Position = UDim2.fromOffset(4, if goal.share then 46 else 30)
				local size = UDim2.fromScale(math.max(0.03, goal.share or 0), 1)
				local before = lastGoal
				if before and goal.stop == before.stop and goal.have > before.have then
					-- (a meet has just added to it)
					row.more.Text = string.format("+%d", goal.have - before.have)
					row.more.TextTransparency, row.more.TextStrokeTransparency = 0, 0
					TweenService:Create(row.fill, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.6), { Size = size }):Play()
					TweenService:Create(row.more, TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 7),
						{ TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
					addSound:Play()
				elseif before == nil or goal.have ~= before.have or goal.stop ~= before.stop then
					row.fill.Size = size
				end
				lastGoal = goal
			end
		end
		local top = if goal then HEADER_HEIGHT + (if shown > 0 and goal.share then NEXT_SHORT else NEXT_HEIGHT) else 0
		road.Visible = goal ~= nil
		mark.Visible, title.Visible = shown > 0, shown > 0
		mark.Position, title.Position = UDim2.fromOffset(0, top + 4), UDim2.fromOffset(38, top)
		list.Position = UDim2.fromOffset(0, top + HEADER_HEIGHT)
		title.Text = string.format("CURRENT QUESTS [%d]", shown)
		local height = top + (if shown > 0 then HEADER_HEIGHT + shown * ROW_HEIGHT else 0)
		box.Size = UDim2.fromOffset(WIDTH, height)
		holder.Size = UDim2.fromOffset(WIDTH * size, height * size)
		UIStyle.refit(holder)
		wanted = shown > 0 or goal ~= nil
		fit()
	end

	showViews = function(views: any)
		local added = false
		for _, lift in ipairs(LIFT_ORDER) do
			local view = views[lift]
			if typeof(view) ~= "table" then
				continue
			end
			local before = current[lift]
			local wasActive = typeof(before) == "table" and not before.done and (before.taken or (before.goodLifts or 0) > 0)
			local isActive = not view.done and (view.taken or (view.goodLifts or 0) > 0)
			if wasActive and view.done then
				finishedAt[lift] = os.clock()
			elseif isActive and not wasActive then
				added = true
			end
			if not view.done then
				finishedAt[lift] = nil
			end
			current[lift] = view
			if typeof(view.resetIn) == "number" and view.resetIn > 0 then
				resetAt = os.clock() + view.resetIn
			end
		end
		-- No sound for the quests already on the list when joining.
		if added and everShown then
			addSound:Play()
		end
		everShown = true
		draw()
		for _, listener in ipairs(listeners) do
			listener()
		end
	end

	-- After a meet moved a quest (QuestService.tell sends its lines; CoachDialogue shows them): fresh numbers.
	set.news.OnClientEvent:Connect(function()
		task.wait(0.6)
		QuestTracker.refresh()
	end)

	GymJobs.onChange(draw)
	task.spawn(WhatsNext.start, draw)

	-- The quests you already had today when you join.
	QuestTracker.refresh()

	-- The timer, and the daily reset.
	task.spawn(function()
		while true do
			task.wait(1)
			if holder.Visible then
				draw()
			end
			if os.clock() >= resetAt then
				resetAt = os.clock() + 86400
				task.wait(2)
				QuestTracker.refresh()
			end
		end
	end)
end

return QuestTracker
