--!strict
--[[
	GymRecordAnnouncer
	Client / Meet

	Record news for everyone in the server (GAME_DESIGN.md §31.6, "The gym
	record wall — first build"). User 2026-10-30: "on top and less visible ...
	I dont want players getting annoyed", so the news is one short line of
	outlined text at the top of the screen, no card, gone after a few seconds:

		treylicious1 set a new GYM RECORD: 190 KG SQUAT (83 kg)
		treylicious1 is going for a GYM RECORD: 200 KG SQUAT (83 kg)  [WATCH]

	GymRecordRemotes.BROKEN: a record fell (also written in the chat).
	GymRecordRemotes.ATTEMPT: a lifter declared a record weight at a meet; the
	small WATCH button asks the server to teleport the player there
	(TeleportRemotes), skipped for the lifter and for players already there.
	GearRemotes.SUIT_DROPPED: someone got a rare suit at a meet (GAME_DESIGN §35.12), also in the chat:

		treylicious1 got the SQUAT SUIT at a meet!

	LocalMeetRemotes.LEVEL_NEWS: the next meet is a Regional or State meet
	(GAME_DESIGN §35.8), with a GO button to the venue (skipped for players
	already there):

		The next meet is a STATE MEET: coins x3, titles for the top 3. Sign up within 8:30  [GO]

	GymRecordAnnouncer.note: a plain notice from the meets ("Nationals starts in 30
	seconds!", "You are already signed up"...). User 2026-11-18: "make any text
	that pops up here ... change it to a pop up on top the screen, like the
	regional, and gym record text ui pop up": it used to be a small boxed line
	under the meet's title (MockMeetUI). One notice at a time: a newer one takes
	the older one's place, and it stays longer the longer it is to read.

	At most MAX_LINES at once (the oldest goes). While the lift banner is up
	(LiftAttemptController), the lines move below it so a lifter still sees it.
	Display only.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GymRecordRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("GymRecordRemotes"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local GearRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("GearRemotes"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIMotion = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIMotion"))
local C = UIStyle.Colours

local GymRecordAnnouncer = {}

local TEXT_SIZE = 22
-- Text never gets smaller than this on a small screen: it wraps onto more lines instead.
local MIN_TEXT_SIZE = 15
-- On a phone: under Roblox's own buttons at the top of the screen, between the coin count and the other edge, and fewer
-- lines. (Nearly the whole width until 2026-12-28: a long line ran over the coins.)
local ON_PHONE = UIStyle.isTouchOnly()
local TOP = if ON_PHONE then 62 else 8
-- (on a phone also clear of WHAT'S NEXT on the right: a GO button lay over it, 2027-01-01)
local SIDE_ROOM = if ON_PHONE then 390 else 240
-- Under the lift banner and its status line (LiftAttemptController: they end about 110 px down on a full-size screen, and
-- shrink with a smaller one: a fixed 122 put a record across the lifter's face in a small window, Studio 2026-12-23).
local function topDuringLift(): number
	return if ON_PHONE then 62 else math.ceil(110 * UIStyle.screenScale()) + 12
end
local MAX_LINES = if ON_PHONE then 2 else 3
local BUTTON_WIDTH = if ON_PHONE then 92 else 84
local BUTTON_HEIGHT = if ON_PHONE then 34 else 24
local LINE_GAP = 10
local RECORD_SECONDS = 7
local ATTEMPT_SECONDS = 12
local LEVEL_SECONDS = 14
-- How long a GO button stays on SURE? waiting for its second press.
local CONFIRM_SECONDS = 4
local NOTE_SECONDS = 4
-- The longest a phone's lifter waits for record news (a turn is shorter).
local NEWS_WAITS_SECONDS = 60
local FADE_SECONDS = 0.4
-- A notice (GymRecordAnnouncer.note) stays this long: a base, plus reading time for its letters, within these limits.
local NOTICE_BASE_SECONDS, NOTICE_LETTERS_PER_SECOND, NOTICE_MIN_SECONDS, NOTICE_MAX_SECONDS = 2.5, 16, 4, 9

-- Each level's colour in a line. Only GYM records exist so far.
local LEVEL_COLOURS: { [string]: string } = { GYM = "#FACE24", NATIONAL = "#4692FF", WORLD = "#E22E38" }
local LIFT_COLOURS: { [string]: string } = { Squat = "#FACE24", Bench = "#FF6A72", Deadlift = "#6FB0FF", Total = "#FFFFFF" }

-- (LuckConfig.Mythic and the season crates' MYTHIC, a little lighter to be read as text)
local MYTHIC_COLOUR = "#FF4668"

local started = false
-- Shows a notice, once the lines exist (start); one that came before that waits here.
local showNote: ((text: string) -> ())? = nil
local waitingNote: string? = nil

local function kgText(kg: number): string
	return if kg == math.floor(kg) then string.format("%d", kg) else string.format("%.1f", kg)
end

local function coloured(text: string, hex: string): string
	return string.format('<font color="%s">%s</font>', hex, text)
end

local function recordText(record: string, kg: number): string
	return coloured(string.format("%s KG %s", kgText(kg), string.upper(record)), LIFT_COLOURS[record] or "#FFFFFF")
end

-- "190 KG SQUAT + 540 KG TOTAL"
local function recordsText(records: { any }): string
	local parts: { string } = {}
	for _, record in ipairs(records) do
		table.insert(parts, recordText(record.record, record.kg))
	end
	return table.concat(parts, " + ")
end

local function levelText(level: string?): string
	local name = level or "GYM"
	return coloured(name .. " RECORD", LEVEL_COLOURS[name] or LEVEL_COLOURS.GYM)
end

local function sayInChat(text: string)
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local system = channels and channels:FindFirstChild("RBXSystem")
		if system and system:IsA("TextChannel") then
			system:DisplaySystemMessage(string.format('<font color="#FACE24">%s</font>', text))
		end
	end)
end

-- (start's own `show`, kept for withButton)
local buttonShow: ((string, number, string?, string?, number?, boolean?) -> any)? = nil

function GymRecordAnnouncer.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local brokenRemote, attemptRemote = GymRecordRemotes.waitForClient(ReplicatedStorage)
	local teleportRemote = TeleportRemotes.waitForClient(ReplicatedStorage)
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "RecordNews"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20

	local stack = Instance.new("Frame")
	stack.Name = "Lines"
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.new(0.5, 0, 0, TOP)
	-- (never under Roblox's own buttons at the upper left: on a small window a line ran below them, play test 2026-12-29)
	local function sideRoom()
		stack.Size = UDim2.new(1, -math.max(SIDE_ROOM, if ON_PHONE then 0 else 2 * GuiService.TopbarInset.Min.X + 12), 0, 0)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(sideRoom)
	sideRoom()
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = stack
	gui.Parent = playerGui

	-- Below the lift banner while it shows, and below the Nationals queue banner (MeetPicker, 2026-12-12: the lines ran
	-- over it; nothing may overlap).
	local function followBanner()
		local bannerGui = playerGui:FindFirstChild("LiftAttemptBanner")
		local banner = bannerGui and bannerGui:FindFirstChild("Banner")
		local up = banner ~= nil and banner:IsA("GuiObject") and banner.Visible
		local top = if up then topDuringLift() else TOP
		local queueGui = playerGui:FindFirstChild("NationalsQueue")
		local queue = queueGui and queueGui:FindFirstChild("Banner")
		if queueGui and queueGui:IsA("ScreenGui") and queueGui.Enabled and queue and queue:IsA("GuiObject") and queue.Visible then
			-- (measured from its own screen's top: both screens ignore Roblox's top bar, Studio 2026-12-12)
			top = math.max(top, queue.AbsolutePosition.Y - queueGui.AbsolutePosition.Y + queue.AbsoluteSize.Y + 6)
		end
		stack.Position = UDim2.new(0.5, 0, 0, top)
	end
	task.spawn(function()
		local queueGui = playerGui:WaitForChild("NationalsQueue", 60)
		local queue = queueGui and queueGui:WaitForChild("Banner", 5)
		if queueGui and queueGui:IsA("ScreenGui") and queue and queue:IsA("GuiObject") then
			queue:GetPropertyChangedSignal("Visible"):Connect(followBanner)
			queue:GetPropertyChangedSignal("AbsoluteSize"):Connect(followBanner)
			queueGui:GetPropertyChangedSignal("Enabled"):Connect(followBanner)
			followBanner()
		end
	end)
	task.spawn(function()
		local bannerGui = playerGui:WaitForChild("LiftAttemptBanner", 30)
		local banner = bannerGui and bannerGui:WaitForChild("Banner", 5)
		if banner and banner:IsA("GuiObject") then
			banner:GetPropertyChangedSignal("Visible"):Connect(followBanner)
			followBanner()
		end
	end)

	local order = 0
	local lines: { Frame } = {}

	local function fade(line: Frame, to: number)
		for _, piece in ipairs(line:GetDescendants()) do
			if piece:IsA("TextLabel") or piece:IsA("TextButton") then
				local goal: { [string]: any } = { TextTransparency = to }
				if piece:IsA("TextButton") then
					goal.BackgroundTransparency = to
				end
				TweenService:Create(piece, TweenInfo.new(FADE_SECONDS), goal):Play()
			elseif piece:IsA("UIStroke") then
				TweenService:Create(piece, TweenInfo.new(FADE_SECONDS), { Transparency = to }):Play()
			end
		end
	end

	local function remove(line: Frame)
		local index = table.find(lines, line)
		if index then
			table.remove(lines, index)
		end
		line:Destroy()
	end

	--[[
		One piece of news (rich text), with a small WATCH button when `watch` names a place. Fades out after
		`seconds`. It wraps to stay on screen with the button beside it (user 2026-11-05: on a phone a line ran
		off the edge, so its time and GO button couldn't be seen).
	]]
	local function show(text: string, seconds: number, watch: string?, buttonText: string?, watchHall: number?, confirm: boolean?): Frame
		while #lines >= MAX_LINES do
			remove(lines[1])
		end
		order += 1
		local line = Instance.new("Frame")
		line.Name = "Line"
		line.LayoutOrder = order
		line.BackgroundTransparency = 1
		line.AutomaticSize = Enum.AutomaticSize.XY
		line.Size = UDim2.fromOffset(0, 0)
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.SortOrder = Enum.SortOrder.LayoutOrder
		row.Padding = UDim.new(0, LINE_GAP)
		row.Parent = line

		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.Size = UDim2.fromOffset(0, 0)
		label.RichText = true
		label.TextWrapped = true
		label.FontFace = UIStyle.heading()
		label.TextSize = math.clamp(TEXT_SIZE * UIStyle.screenScale(), MIN_TEXT_SIZE, TEXT_SIZE)
		label.TextColor3 = C.white
		local widest = Instance.new("UISizeConstraint")
		widest.MaxSize = Vector2.new(math.max(120, stack.AbsoluteSize.X - (if watch then BUTTON_WIDTH + LINE_GAP else 0)), math.huge)
		widest.Parent = label
		label.Text = text
		label.TextTransparency = 1
		label.LayoutOrder = 1
		label.Parent = line
		local outline = Instance.new("UIStroke")
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		outline.Color = C.ink
		outline.Thickness = 2
		outline.Transparency = 1
		outline.Parent = label

		if watch then
			local button = Instance.new("TextButton")
			button.Name = "Watch"
			button.LayoutOrder = 2
			button.Size = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT)
			button.BackgroundColor3 = C.yellow
			button.BackgroundTransparency = 1
			button.BorderSizePixel = 0
			button.AutoButtonColor = true
			button.FontFace = UIStyle.heading()
			button.TextSize = UIStyle.TextSizes.small
			button.TextColor3 = C.ink
			button.TextTransparency = 1
			button.Text = buttonText or "WATCH ▶"
			button.Parent = line
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 4)
			corner.Parent = button
			local asking = false
			local armedUntil = 0
			button.Activated:Connect(function()
				if asking then
					return
				end
				-- A button that takes the player away from what they're doing asks once more first (user 2026-11-22:
				-- "if players click go, they have to click it twice, like 'are you sure?'"): the first press turns it into
				-- SURE?, and only a second press within CONFIRM_SECONDS goes.
				if confirm and os.clock() > armedUntil then
					armedUntil = os.clock() + CONFIRM_SECONDS
					local mine = armedUntil
					button.Text = "SURE? ▶"
					task.delay(CONFIRM_SECONDS, function()
						if armedUntil == mine and not asking and button.Parent then
							button.Text = buttonText or "WATCH ▶"
						end
					end)
					return
				end
				asking = true
				button.Text = "…"
				local ok, went, message = pcall(function()
					return ArrivalView.ask(teleportRemote, watch, watchHall)
				end)
				if ok and went then
					button.Visible = false
				else
					button.Text = buttonText or "WATCH ▶"
					asking = false
					armedUntil = 0
					if ok and typeof(message) == "string" then
						show(message, NOTE_SECONDS, nil)
					end
				end
			end)
		end

		line.Parent = stack
		table.insert(lines, line)
		fade(line, 0)
		-- (the UI overhaul, user 2026-11-29: animated screens, the Ken clip's notices pop in with a sparkle; still one line
		-- of outlined text with no card, as approved 2026-10-30) the line pops in, a few sparkles at its start, and its
		-- button springs
		UIMotion.pop(line, 0, 0.75)
		task.defer(function()
			if label.Parent then
				local at = label.AbsolutePosition - gui.AbsolutePosition
				UIMotion.sparkle(gui, UDim2.fromOffset(at.X + 4, at.Y + label.AbsoluteSize.Y / 2), 3, C.yellow)
			end
		end)
		local watchButton = line:FindFirstChild("Watch")
		if watchButton and watchButton:IsA("GuiObject") then
			UIMotion.pop(watchButton, 0.12, 0.4)
		end
		task.delay(seconds, function()
			if line.Parent then
				fade(line, 1)
				task.wait(FADE_SECONDS)
				remove(line)
			end
		end)
		return line
	end

	-- A meet's notice, as a line up here. One at a time, as the box it replaces showed them.
	local noteLine: Frame? = nil
	local function note(text: string)
		if noteLine and noteLine.Parent then
			remove(noteLine)
		end
		-- (plain words: nothing in them is rich text)
		local plain = string.gsub(text, "&", "&amp;")
		plain = string.gsub(plain, "<", "&lt;")
		plain = string.gsub(plain, ">", "&gt;")
		noteLine = show(plain, math.clamp(NOTICE_BASE_SECONDS + #text / NOTICE_LETTERS_PER_SECOND, NOTICE_MIN_SECONDS,
			NOTICE_MAX_SECONDS), nil)
	end
	showNote = note
	if waitingNote then
		note(waitingNote)
		waitingNote = nil
	end

	-- A PHONE'S LIFTER gets the news once their turn is over: its line ran right across what their coach was saying (Studio
	-- 2026-12-28), and the meet's own screen shows a new record at once anyway.
	local function afterTurn(line: () -> ())
		local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
		if not (ON_PHONE and MenuKeys.isOnTurn()) then
			line()
			return
		end
		task.spawn(function()
			local giveUp = os.clock() + NEWS_WAITS_SECONDS
			while MenuKeys.isOnTurn() and os.clock() < giveUp do
				task.wait(0.5)
			end
			line()
		end)
	end

	buttonShow = show
	brokenRemote.OnClientEvent:Connect(function(news: GymRecordRemotes.Announcement)
		if typeof(news) ~= "table" or typeof(news.records) ~= "table" or #news.records == 0 then
			return
		end
		local first = news.records[1]
		-- The hall's light pulses gold for everyone near the record setter (LiftWorldFx).
		if typeof(news.userId) == "number" then
			require(script.Parent:WaitForChild("LiftWorldFx")).recordPulse(news.userId)
		end
		local name = coloured(news.name, "#FACE24")
		local verb = if first.previousKg == nil then "set a new"
			elseif first.own then "raised their own"
			else string.format("broke %s's", first.previousName or "?")
		afterTurn(function()
			show(string.format("%s %s %s: %s (%s)", name, verb, levelText(first.level), recordsText(news.records),
				news.classLabel), RECORD_SECONDS, nil)
		end)
		local plain: { string } = {}
		for _, record in ipairs(news.records) do
			table.insert(plain, string.format("%s KG %s", kgText(record.kg), string.upper(record.record)))
		end
		sayInChat(string.format("NEW %s RECORD: %s, %s (%s class)", first.level or "GYM", news.name,
			table.concat(plain, " + "), news.classLabel))
	end)

	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(LocalMeetRemotes.FOLDER_NAME, math.huge) :: Instance
		local levelRemote = folder:WaitForChild(LocalMeetRemotes.LEVEL_NEWS, math.huge) :: RemoteEvent
		levelRemote.OnClientEvent:Connect(function(news: LocalMeetRemotes.LevelNews)
			if typeof(news) ~= "table" or typeof(news.levelLabel) ~= "string" or typeof(news.signUpClosesAt) ~= "number" then
				return
			end
			-- Not while lifting on a phone: it would sit over the minigame, and the lifter can't sign up anyway.
			if ON_PHONE and player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil then
				return
			end
			local left = math.max(0, math.floor(news.signUpClosesAt - workspace:GetServerTimeNow()))
			local there = player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil
			show(string.format("Meet %d's next is a %s: coins x%d, titles for the top 3. Sign up within %d:%02d",
				news.hallIndex, coloured(news.levelLabel, "#FACE24"), news.potMultiplier or 1, left // 60, left % 60), LEVEL_SECONDS,
				if there then nil else "LocalMeet", "GO ▶", nil, true)
		end)
	end)

	task.spawn(function()
		local gear = GearRemotes.waitForClient(ReplicatedStorage)
		local bigSound = Instance.new("Sound")
		bigSound.SoundId = GearStatsConfig.Sounds.Big
		bigSound.Volume = 0.8
		bigSound.Parent = playerGui
		gear.suitDropped.OnClientEvent:Connect(function(news: GearRemotes.SuitDropNews)
			if typeof(news) ~= "table" or typeof(news.name) ~= "string" or typeof(news.suitName) ~= "string" then
				return
			end
			if news.kind == "Mythic" then
				show(string.format("%s unboxed %s, %s!", coloured(news.name, "#FACE24"), coloured(news.suitName, "#FFFFFF"), coloured("MYTHIC", MYTHIC_COLOUR)), RECORD_SECONDS, nil)
				sayInChat(string.format("%s unboxed %s, MYTHIC!", news.name, news.suitName))
				return
			elseif news.kind == "Luck" then
				show(string.format("%s spun %s on the wheel!", coloured(news.name, "#FACE24"), coloured(news.suitName .. " MYTHIC LUCK", MYTHIC_COLOUR)), RECORD_SECONDS, nil)
				return
			elseif news.kind == "Bought" then
				show(string.format("%s got %s!", coloured(news.name, "#FACE24"), coloured(news.suitName, "#FFD02E")), RECORD_SECONDS, nil)
				return
			elseif news.crate then
				show(string.format("%s unboxed %s, LEGENDARY!", coloured(news.name, "#FACE24"), coloured(news.suitName, "#FF7616")), RECORD_SECONDS, nil)
				return
			end
			show(string.format("%s got the %s at a meet!", coloured(news.name, "#FACE24"), coloured(news.suitName, "#FF603C")), RECORD_SECONDS, nil)
			sayInChat(string.format("RARE DROP: %s got the %s at a meet!", news.name, news.suitName))
			if news.userId == player.UserId then
				bigSound:Play()
			end
		end)
	end)

	attemptRemote.OnClientEvent:Connect(function(news: GymRecordRemotes.AttemptNews)
		if typeof(news) ~= "table" or typeof(news.records) ~= "table" or #news.records == 0 then
			return
		end
		-- No WATCH for the lifter, for anyone in that meet's hall, or for anyone lifting in a meet of their own.
		local there = news.userId == player.UserId or player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil
			or (news.hall ~= nil and player:GetAttribute(LocalMeetConfig.HallAttribute) == news.hall)
		local watch = if there or typeof(news.watch) ~= "string" then nil else news.watch
		-- (only the Local and Regional halls have numbers a player knows: it said "at nationals 99", Studio 2026-12-21)
		local place = string.lower(news.where)
		local numbered = string.find(place, "local") ~= nil or string.find(place, "regional") ~= nil
		if news.hall and numbered then
			place ..= " " .. news.hall
		end
		-- (nothing for the lifter themself on a phone: they know, and it came as they walked out)
		if ON_PHONE and news.userId == player.UserId then
			return
		end
		afterTurn(function()
			show(string.format("%s is going for a %s: %s (%s) at %s", coloured(news.name, "#FACE24"),
				levelText(news.records[1].level), recordsText(news.records), news.classLabel, place),
				ATTEMPT_SECONDS, watch, nil, news.hall)
		end)
	end)
end

-- A notice with a button that teleports (`watch` = a TeleportConfig id, `buttonText` e.g. "GO"): the rare strongman's
-- arrival (GAME_DESIGN §45). Does nothing before `start`.
function GymRecordAnnouncer.withButton(text: string, seconds: number, watch: string, buttonText: string)
	local show = buttonShow
	if show and typeof(text) == "string" and text ~= "" then
		show(text, seconds, watch, buttonText, nil)
	end
end

-- A plain notice at the top of the screen (see the header). Safe to call before `start`: the latest one waits.
function GymRecordAnnouncer.note(text: string)
	if typeof(text) ~= "string" or text == "" then
		return
	end
	if showNote then
		showNote(text)
	else
		waitingNote = text
	end
end

return GymRecordAnnouncer
