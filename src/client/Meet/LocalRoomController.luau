--!strict
--[[
	LocalRoomController
	Client / Meet

	The seated player's own panel in the Local & Regional meet room (GAME_DESIGN §46; LocalRoomService decides
	everything). While they sit in a join zone, a panel at the bottom of the screen in the MEET picker's look (deep
	violet, rounded, bold white type; not the old navy boxes) shows:
		- the zone and its meet ("MEET 3", LOCAL MEET / REGIONAL x2), how full it is and the start timer;
		- who is seated, the HOST with a gold HOST tag; the host sees a KICK button on everyone else's line;
		- START (host only: "Waiting for the host" for everyone else), INVITE (a Roblox friend invite) and LEAVE.
	The bottom menu bar steps aside while it shows (MenuKeys BAR_BLOCKERS).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalRoomRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalRoomRemotes"))
local LocalRoomConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalRoomConfig"))
local MeetPickerConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetPickerConfig"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local Gamepad = require(UIFolder:WaitForChild("Gamepad"))
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local UIFancy = require(UIFolder:WaitForChild("UIFancy"))

local make = UIFancy.make

local LocalRoomController = {}

local PANEL_W, PANEL_H = 760, 300
local WHITE = Color3.fromRGB(250, 250, 252)
local MUTED = Color3.fromRGB(196, 190, 218)
local INK = Color3.fromRGB(10, 8, 18)
local FRAME = Color3.fromRGB(214, 206, 246)
local FRAME_GLOW = Color3.fromRGB(150, 108, 255)
local GREEN, GREEN_DARK = Color3.fromRGB(70, 200, 110), Color3.fromRGB(26, 124, 58)
local BLUE, BLUE_DARK = Color3.fromRGB(80, 140, 240), Color3.fromRGB(30, 70, 160)
local RED, RED_DARK = Color3.fromRGB(226, 58, 58), Color3.fromRGB(140, 22, 26)
local HEAVY = UIStyle.font(Enum.FontWeight.Heavy, false)
local BOLD = UIStyle.font(Enum.FontWeight.Bold, false)

local started = false

--[[
	A plain, solid game button (user 2026-12-12: the glossy ones "look AI"): a flat face in one colour with a thin dark
	edge, standing on a darker lip; it sinks onto the lip when pressed. Heavy white words, no shine, no gloss streak.
]]
local function gameButton(parent: Instance, name: string, words: string, position: UDim2, size: UDim2, colour: Color3,
	lip: Color3, onPress: () -> ()): TextButton
	local button = make("TextButton", { Name = name, BackgroundTransparency = 1, Position = position, Size = size, Text = "",
		AutoButtonColor = false, ZIndex = 2, Parent = parent })
	local base = make("Frame", { Name = "Lip", BackgroundColor3 = lip, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 1, -6), ZIndex = 2, Parent = button })
	UIFancy.corner(base, UDim.new(0, 12))
	local face = make("Frame", { Name = "Face", BackgroundColor3 = colour, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -6),
		ZIndex = 3, Parent = button })
	UIFancy.corner(face, UDim.new(0, 12))
	make("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0), Transparency = 0.55, Parent = face })
	local label = make("TextLabel", { Name = "Label", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = HEAVY,
		TextSize = 24, TextColor3 = WHITE, Text = words, ZIndex = 4, Parent = face })
	make("UIStroke", { Thickness = 1.5, Color = Color3.new(0, 0, 0), Transparency = 0.6, Parent = label })
	local function sink(down: boolean)
		face.Position = UDim2.fromOffset(0, if down then 5 else 0)
	end
	button.MouseButton1Down:Connect(function()
		sink(true)
	end)
	button.MouseButton1Up:Connect(function()
		sink(false)
	end)
	button.MouseLeave:Connect(function()
		sink(false)
	end)
	button.Activated:Connect(function()
		sink(false)
		onPress()
	end)
	return button
end

local function text(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, colour: Color3,
	font: Font): TextLabel
	return make("TextLabel", { Name = name, BackgroundTransparency = 1, Position = position, Size = size, FontFace = font,
		TextSize = textSize, TextColor3 = colour, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
end

function LocalRoomController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = LocalRoomRemotes.waitForClient(ReplicatedStorage)

	local gui = make("ScreenGui", { Name = "LocalRoomZone", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 8 })
	local panel = make("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(PANEL_W, PANEL_H), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, Parent = gui })
	UIFancy.corner(panel, UDim.new(0, 24))
	panel.BackgroundColor3 = Color3.fromRGB(16, 12, 32)
	panel.ClipsDescendants = true
	-- The Local meet's own picture behind everything (user 2026-12-12: "add the local meet background"), under a dark
	-- violet wash so the writing reads; the lifter's head and the LOCAL banner stay visible on the right.
	local art = make("ImageLabel", { Name = "Art", BackgroundTransparency = 1, Image = MeetPickerConfig.Art.LocalRegional,
		-- (the picture's top band, panel-shaped: his head and the LOCAL banner, not his belt)
		ScaleType = Enum.ScaleType.Stretch, ImageRectOffset = Vector2.new(0, 0),
		ImageRectSize = Vector2.new(1280, math.floor(1280 * PANEL_H / PANEL_W)), Size = UDim2.fromScale(1, 1), ZIndex = 0,
		Parent = panel })
	UIFancy.corner(art, UDim.new(0, 24))
	local wash = make("Frame", { Name = "Wash", BackgroundColor3 = Color3.fromRGB(16, 10, 34), BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = panel })
	UIFancy.corner(wash, UDim.new(0, 24))
	make("UIGradient", { Rotation = 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.6, 0.3), NumberSequenceKeypoint.new(1, 0.55) }), Parent = wash })
	local edge = make("UIStroke", { Thickness = 4, Color = FRAME, Parent = panel })
	make("UIShadow", { Name = "Glow", Color = FRAME_GLOW, Offset = UDim2.fromOffset(0, 0), BlurRadius = UDim.new(0, 24),
		Transparency = 0.45, Parent = panel })
	local scale = make("UIScale", { Parent = panel })

	-- left: the zone, its meet, how full, the timer
	local title = text(panel, "Title", UDim2.fromOffset(26, 18), UDim2.fromOffset(260, 50), 44, WHITE, HEAVY)
	local levelPill = make("Frame", { Name = "Level", Position = UDim2.fromOffset(26, 72), Size = UDim2.fromOffset(200, 36),
		BackgroundColor3 = LocalRoomConfig.LocalColour, BorderSizePixel = 0, Parent = panel })
	UIFancy.corner(levelPill, UDim.new(0, 10))
	local levelText = text(levelPill, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 22, WHITE, HEAVY)
	levelText.TextXAlignment = Enum.TextXAlignment.Center
	local count = text(panel, "Count", UDim2.fromOffset(26, 118), UDim2.fromOffset(260, 56), 48, WHITE, HEAVY)
	local timer = text(panel, "Timer", UDim2.fromOffset(26, 176), UDim2.fromOffset(260, 50), 22, MUTED, BOLD)
	timer.TextWrapped = true
	timer.TextYAlignment = Enum.TextYAlignment.Top

	-- middle: who is seated (two columns of four)
	local rows: { { frame: Frame, name: TextLabel, host: Frame, kick: TextButton } } = {}
	local kickTarget: { [TextButton]: number } = {}
	for i = 1, LocalRoomConfig.SeatsPerZone do
		local column = (i - 1) // 4
		local row = (i - 1) % 4
		local line = make("Frame", { Name = "Seat" .. i, Position = UDim2.fromOffset(290 + column * 200, 22 + row * 44),
			Size = UDim2.fromOffset(190, 38), BackgroundColor3 = Color3.fromRGB(8, 6, 18), BackgroundTransparency = 0.3,
			BorderSizePixel = 0, Parent = panel })
		UIFancy.corner(line, UDim.new(0, 10))
		local name = text(line, "Name", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), 19, WHITE, BOLD)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local host = make("Frame", { Name = "Host", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(52, 24), BackgroundColor3 = LocalRoomConfig.RegionalColour, BorderSizePixel = 0, Visible = false,
			Parent = line })
		UIFancy.corner(host, UDim.new(0, 8))
		local hostText = text(host, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 15, INK, HEAVY)
		hostText.TextXAlignment = Enum.TextXAlignment.Center
		hostText.Text = "HOST"
		local kick = make("TextButton", { Name = "Kick", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(52, 26), BackgroundColor3 = RED_DARK, BorderSizePixel = 0, Text = "KICK", FontFace = HEAVY,
			TextSize = 14, TextColor3 = WHITE, AutoButtonColor = true, Visible = false, Parent = line })
		UIFancy.corner(kick, UDim.new(0, 8))
		kick.Activated:Connect(function()
			local userId = kickTarget[kick]
			if userId then
				remotes.kick:FireServer(userId)
			end
		end)
		table.insert(rows, { frame = line, name = name, host = host, kick = kick })
	end

	-- the buttons along the bottom
	local startButton = gameButton(panel, "Start", "START", UDim2.fromOffset(290, 212),
		UDim2.fromOffset(180, 62), GREEN, GREEN_DARK, function()
			remotes.start:FireServer()
		end)
	local waitLabel = text(panel, "Waiting", UDim2.fromOffset(290, 210), UDim2.fromOffset(180, 64), 19, MUTED, BOLD)
	waitLabel.TextWrapped = true
	waitLabel.Text = "Waiting for the host to start"
	--[[
		INVITE (user 2026-12-17: "I want it where players can directly invite someone in the server list, and the person
		will get it popped up as a ui on screen, something tiny like top left"): a small list of everyone in this server
		above the panel, each with INVITE (the server sends them the popup, below); its last line still opens Roblox's
		own invite for friends who aren't here.
	]]
	local LIST_W, ROW_H = 380, 44
	local list = make("Frame", { Name = "InviteList", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -330),
		Size = UDim2.fromOffset(LIST_W, 300), BackgroundColor3 = Color3.fromRGB(16, 12, 32), BorderSizePixel = 0, Visible = false,
		Parent = gui })
	UIFancy.corner(list, UDim.new(0, 18))
	make("UIStroke", { Thickness = 3, Color = FRAME, Parent = list })
	local listScale = make("UIScale", { Parent = list })
	local listTitle = text(list, "Title", UDim2.fromOffset(18, 10), UDim2.new(1, -70, 0, 30), 22, WHITE, HEAVY)
	listTitle.Text = "INVITE A PLAYER"
	local closeList = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(34, 34), BackgroundColor3 = RED, BorderSizePixel = 0, Text = "X", FontFace = HEAVY, TextSize = 20,
		TextColor3 = WHITE, AutoButtonColor = true, Parent = list })
	UIFancy.corner(closeList, UDim.new(0, 10))
	local rowsHolder = make("ScrollingFrame", { Name = "Players", Position = UDim2.fromOffset(12, 48), Size = UDim2.new(1, -24, 1, -60),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = list })
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = rowsHolder })
	local function fillList()
		for _, child in ipairs(rowsHolder:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local others = {}
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				table.insert(others, other)
			end
		end
		table.sort(others, function(x, y)
			return string.lower(x.DisplayName) < string.lower(y.DisplayName)
		end)
		for index, other in ipairs(others) do
			local row = make("Frame", { Name = "Row_" .. other.UserId, LayoutOrder = index, Size = UDim2.new(1, -8, 0, ROW_H),
				BackgroundColor3 = Color3.fromRGB(8, 6, 18), BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = rowsHolder })
			UIFancy.corner(row, UDim.new(0, 10))
			local name = text(row, "Name", UDim2.fromOffset(12, 0), UDim2.new(1, -120, 1, 0), 19, WHITE, BOLD)
			name.TextTruncate = Enum.TextTruncate.AtEnd
			name.Text = other.DisplayName
			local send = make("TextButton", { Name = "Invite", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(96, 32), BackgroundColor3 = BLUE, BorderSizePixel = 0, Text = "INVITE", FontFace = HEAVY,
				TextSize = 16, TextColor3 = WHITE, AutoButtonColor = true, Parent = row })
			UIFancy.corner(send, UDim.new(0, 9))
			local userId = other.UserId
			send.Activated:Connect(function()
				remotes.invitePlayer:FireServer(userId)
				send.Text = "SENT"
				send.BackgroundColor3 = BLUE_DARK
			end)
		end
		if #others == 0 then
			local none = make("Frame", { Name = "None", LayoutOrder = 0, Size = UDim2.new(1, -8, 0, ROW_H), BackgroundTransparency = 1,
				Parent = rowsHolder })
			local words = text(none, "Text", UDim2.fromOffset(12, 0), UDim2.new(1, -12, 1, 0), 18, MUTED, BOLD)
			words.Text = "Nobody else is in this server"
		end
		-- (friends who aren't in this server: Roblox's own invite, as before)
		local friends = make("TextButton", { Name = "Friends", LayoutOrder = 100000, Size = UDim2.new(1, -8, 0, ROW_H - 6),
			BackgroundColor3 = Color3.fromRGB(40, 32, 70), BorderSizePixel = 0, Text = "INVITE FRIENDS NOT IN THIS SERVER",
			FontFace = BOLD, TextSize = 15, TextColor3 = MUTED, AutoButtonColor = true, Parent = rowsHolder })
		UIFancy.corner(friends, UDim.new(0, 10))
		friends.Activated:Connect(function()
			local ok, can = pcall(function()
				return SocialService:CanSendGameInviteAsync(player)
			end)
			if ok and can then
				pcall(function()
					SocialService:PromptGameInvite(player)
				end)
			end
		end)
		list.Size = UDim2.fromOffset(LIST_W, math.min(60 + (math.max(#others, 1) + 1) * (ROW_H + 6), 330))
	end
	closeList.Activated:Connect(function()
		list.Visible = false
	end)
	Gamepad.onBack(closeList, function()
		list.Visible = false
	end)
	Players.PlayerAdded:Connect(function()
		if list.Visible then
			fillList()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		if list.Visible then
			task.defer(fillList)
		end
	end)
	gameButton(panel, "Invite", "INVITE", UDim2.fromOffset(484, 212), UDim2.fromOffset(120, 62), BLUE,
		BLUE_DARK, function()
			list.Visible = not list.Visible
			if list.Visible then
				fillList()
			end
		end)
	gameButton(panel, "Leave", "LEAVE", UDim2.fromOffset(618, 212), UDim2.fromOffset(120, 62), RED, RED_DARK, function()
		remotes.leave:FireServer()
	end)

	local view: LocalRoomRemotes.ZoneView? = nil
	local function draw()
		local v = view
		panel.Visible = v ~= nil
		if v == nil then
			list.Visible = false
			return
		end
		-- (the State join zone in the State arena, user 2026-12-17: State art and red, no host, START or KICK, the State timer)
		title.Text = if v.state then "STATE" else "MEET " .. v.index
		art.Image = if v.state then MeetPickerConfig.Art.State else MeetPickerConfig.Art.LocalRegional
		local colour = if v.state then LocalRoomConfig.StateColour
			elseif v.regional then LocalRoomConfig.RegionalColour
			else LocalRoomConfig.LocalColour
		levelPill.BackgroundColor3 = colour
		levelText.Text = if v.state then "STATE MEET" elseif v.regional then "REGIONAL  x2" else "LOCAL MEET"
		levelText.TextColor3 = if v.regional then INK else WHITE
		edge.Color = if v.regional or v.state then colour else FRAME
		count.Text = string.format("%d / %d", v.seatedCount, v.maxSeats)
		startButton.Visible = v.youHost
		waitLabel.Visible = not v.youHost
		waitLabel.Text = if v.state then "Starts on the State timer" else "Waiting for the host to start"
		table.clear(kickTarget)
		local more = v.seatedCount - (#rows - 1)
		for i, row in ipairs(rows) do
			local seated = v.seated[i]
			if i == #rows and more > 1 then
				-- (State: 40 seats, eight lines: the last one counts the rest)
				row.frame.BackgroundTransparency = 0.2
				row.name.Text = string.format("+%d more", more)
				row.name.TextColor3 = MUTED
				row.name.Size = UDim2.new(1, -20, 1, 0)
				row.host.Visible = false
				row.kick.Visible = false
				continue
			end
			row.frame.BackgroundTransparency = if seated then 0.2 else 0.55
			row.name.Text = if seated then seated.name else "Open spot"
			row.name.TextColor3 = if seated then WHITE else Color3.fromRGB(110, 104, 140)
			row.host.Visible = seated ~= nil and seated.host
			local canKick = v.youHost and seated ~= nil and seated.userId ~= player.UserId
			-- (the name stops short of the HOST tag or the KICK button: a long name ran under the tag, Studio 2026-12-12)
			row.name.Size = UDim2.new(1, if row.host.Visible or canKick then -72 else -20, 1, 0)
			row.kick.Visible = canKick
			if canKick and seated then
				kickTarget[row.kick] = seated.userId
			end
		end
	end
	local function drawTimer()
		local v = view
		if v == nil then
			return
		end
		if v.waitingForHall then
			timer.Text = "Every hall is busy: starting when one is free"
		elseif v.state and v.startsAt == nil then
			timer.Text = "A State meet is running now: you are on the list for the next one"
		elseif v.startsAt then
			local seconds = math.max(0, math.ceil(v.startsAt - Workspace:GetServerTimeNow()))
			timer.Text = string.format("Starts in %d:%02d%s", seconds // 60, seconds % 60,
				if v.youHost then "\nor press START" else "")
		else
			timer.Text = ""
		end
	end

	remotes.zone.OnClientEvent:Connect(function(newView: LocalRoomRemotes.ZoneView?)
		local wasHidden = view == nil
		view = newView
		draw()
		drawTimer()
		if wasHidden and newView then
			-- (a short rise into place: References/UI Study.md, 0.1-0.4 s)
			panel.Position = UDim2.new(0.5, 0, 1, 40)
			TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
				{ Position = UDim2.new(0.5, 0, 1, -16) }):Play()
		end
	end)
	local nextTick = 0
	RunService.Heartbeat:Connect(function()
		if view == nil or os.clock() < nextTick then
			return
		end
		nextTick = os.clock() + 0.25
		drawTimer()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			scale.Scale = math.clamp(math.min(size.X * 0.94 / PANEL_W, size.Y * 0.36 / PANEL_H), 0.4, 1)
			-- (the invite list just above the panel, at the panel's size)
			listScale.Scale = scale.Scale
			list.Position = UDim2.new(0.5, 0, 1, -16 - (PANEL_H + 12) * scale.Scale)
		end
	end)
	-- Arriving in the room, the camera turns to look the way the player faces: at the zones (Studio 2026-12-12: it kept
	-- its old angle and showed the doors).
	player:GetAttributeChangedSignal(LocalRoomConfig.InRoomAttribute):Connect(function()
		if player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= true then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = Workspace.CurrentCamera
		if root and camera and camera.CameraType == Enum.CameraType.Custom then
			local look = root.CFrame.LookVector
			camera.CFrame = CFrame.lookAt(root.Position - look * 14 + Vector3.yAxis * 6, root.Position + look * 10)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	--[[
		THE INVITE POPUP (user 2026-12-17: "the person will get it popped up as a ui on screen, something tiny like top
		left"): at the top left, beside the coins (under them it covered the State arena's MEETS card, Studio 2026-12-18),
		who invited them and to which meet, JOIN and X, a bar running down its 30 seconds. A newer invite replaces it; it
		goes away if they start lifting.
	]]
	local popGui = make("ScreenGui", { Name = "MeetInvitePopup", ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 9 })
	local POP_AT = UDim2.fromOffset(142, 4) -- (level with the coins: the screen counts from under the top bar)
	local pop = make("Frame", { Name = "Invite", Position = POP_AT, Size = UDim2.fromOffset(300, 92),
		BackgroundColor3 = Color3.fromRGB(16, 12, 32), BorderSizePixel = 0, Visible = false, Parent = popGui })
	UIFancy.corner(pop, UDim.new(0, 14))
	make("UIStroke", { Thickness = 2.5, Color = FRAME, Parent = pop })
	local who = text(pop, "Who", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), 17, WHITE, HEAVY)
	who.TextTruncate = Enum.TextTruncate.AtEnd
	local whereText = text(pop, "Where", UDim2.fromOffset(12, 30), UDim2.new(1, -24, 0, 18), 14, MUTED, BOLD)
	whereText.TextTruncate = Enum.TextTruncate.AtEnd
	local join = make("TextButton", { Name = "Join", Position = UDim2.fromOffset(12, 54), Size = UDim2.fromOffset(200, 28),
		BackgroundColor3 = GREEN, BorderSizePixel = 0, Text = "JOIN", FontFace = HEAVY, TextSize = 16, TextColor3 = WHITE,
		AutoButtonColor = true, Parent = pop })
	UIFancy.corner(join, UDim.new(0, 8))
	local no = make("TextButton", { Name = "No", Position = UDim2.fromOffset(220, 54), Size = UDim2.fromOffset(68, 28),
		BackgroundColor3 = RED_DARK, BorderSizePixel = 0, Text = "X", FontFace = HEAVY, TextSize = 16, TextColor3 = WHITE,
		AutoButtonColor = true, Parent = pop })
	UIFancy.corner(no, UDim.new(0, 8))
	local timeBar = make("Frame", { Name = "Time", Position = UDim2.new(0, 12, 1, -5), Size = UDim2.new(1, -24, 0, 3),
		BackgroundColor3 = GREEN, BorderSizePixel = 0, Parent = pop })
	local shownInvite: LocalRoomRemotes.Invite? = nil
	local shownFor = 30
	local function closePop()
		shownInvite = nil
		pop.Visible = false
	end
	join.Activated:Connect(function()
		local invite = shownInvite
		if invite then
			remotes.inviteAnswer:FireServer(invite.id, true)
		end
		closePop()
	end)
	no.Activated:Connect(function()
		local invite = shownInvite
		if invite then
			remotes.inviteAnswer:FireServer(invite.id, false)
		end
		closePop()
	end)
	remotes.invited.OnClientEvent:Connect(function(invite: LocalRoomRemotes.Invite?)
		if typeof(invite) ~= "table" then
			closePop()
			return
		end
		shownInvite = invite
		shownFor = math.max(1, invite.expiresAt - Workspace:GetServerTimeNow())
		who.Text = invite.fromName .. " invited you"
		whereText.Text = invite.where
		pop.Visible = true
		pop.Position = UDim2.fromOffset(142, -110)
		TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Position = POP_AT }):Play()
	end)
	player:GetAttributeChangedSignal("LocalMeetPlatform"):Connect(function()
		if player:GetAttribute("LocalMeetPlatform") ~= nil then
			closePop()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local invite = shownInvite
		if invite == nil then
			return
		end
		local left = invite.expiresAt - Workspace:GetServerTimeNow()
		if left <= 0 then
			closePop()
			return
		end
		timeBar.Size = UDim2.new((1 * left / shownFor), -24 * left / shownFor, 0, 3)
	end)
	popGui.Parent = player:WaitForChild("PlayerGui")
end

return LocalRoomController
