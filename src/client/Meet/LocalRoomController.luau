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
	gameButton(panel, "Invite", "INVITE", UDim2.fromOffset(484, 212), UDim2.fromOffset(120, 62), BLUE,
		BLUE_DARK, function()
			local ok, can = pcall(function()
				return SocialService:CanSendGameInviteAsync(player)
			end)
			if ok and can then
				pcall(function()
					SocialService:PromptGameInvite(player)
				end)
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
			row.name.Text = if seated then seated.name else "Empty seat"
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
end

return LocalRoomController
