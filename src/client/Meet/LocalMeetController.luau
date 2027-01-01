--!strict
--[[
	LocalMeetController
	Client / Meet

	The Local meet on the player's screen (GAME_DESIGN.md §29.10 "The Local
	meet — first build"):
		- while in the venue (player attribute LocalMeetConfig.VenueAttribute):
		  the venue screen (LocalMeetLobbyUI) with the countdown, SIGN UP, EXIT
		  and the standings
		- while lifting (LocalMeetConfig.PlatformAttribute): the Mock Meet's
		  screen (MockMeetController.attach) with the Local meet's title,
		  driven by the Local meet's remotes
		- the awards ceremony when a meet ends (LocalMeetAwards)
		- the WARM-UP card at a warm-up rack (LocalMeetWarmUpUI)

	It only ASKS (sign up, exit, the weight, LIFT, LEAVE); the server checks and
	decides everything. The countdown runs on server time
	(workspace:GetServerTimeNow()), so every player sees the same one.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local StateArenaConfig = require(Shared:WaitForChild("Config"):WaitForChild("StateArenaConfig"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))
local LocalRoomConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalRoomConfig"))
-- (how far from the State arena's middle a player counts as at the State arena: its outer wall is at 156)
local STATE_ARENA_REACH = 170
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local NationalsRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("NationalsRemotes"))
local MockMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("MockMeetRemotes"))

local MockMeetController = require(script.Parent:WaitForChild("MockMeetController"))
local LocalMeetLobbyUI = require(script.Parent:WaitForChild("LocalMeetLobbyUI"))
local LocalMeetAwards = require(script.Parent:WaitForChild("LocalMeetAwards"))
local LocalMeetWarmUpUI = require(script.Parent:WaitForChild("LocalMeetWarmUpUI"))
local FirstMeetLesson = require(script.Parent:WaitForChild("FirstMeetLesson"))
local MeetLiftMoment = require(script.Parent:WaitForChild("MeetLiftMoment"))
local MeetSkipBack = require(script.Parent:WaitForChild("MeetSkipBack"))
local MeetLensClear = require(script.Parent:WaitForChild("MeetLensClear"))
local MeetChalkShot = require(script.Parent:WaitForChild("MeetChalkShot"))
local MeetRitualShot = require(script.Parent:WaitForChild("MeetRitualShot"))
local MeetsTab = require(script.Parent:WaitForChild("MeetsTab"))
local MeetPicker = require(script.Parent:WaitForChild("MeetPicker"))
local WhatsNext = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("WhatsNext"))

local LocalMeetController = {}

local started = false

function LocalMeetController.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	local remotes = LocalMeetRemotes.waitForClient(ReplicatedStorage)

	-- THE LEAVE SIGN beside each platform's waiting spot (user 2026-11-24): its hold-to-leave prompt is off for
	-- everyone; this switches on the one for the platform this player is lifting on (the server checks it again).
	-- No prompt tile over the screen (user 2026-11-24: "it covers up the screen. Just have the screen n when players
	-- hold it the bar fills up"): the sign itself is the button. A finger (or the mouse) held on the sign holds the
	-- prompt (InputHoldBegin), E still works, and a bar along the sign's foot fills over the hold.
	-- The press is found by a ray from the camera tested against the sign's screen box alone, by plain geometry (user
	-- 2026-11-24: "I'm trying to hold the thing it won't work": a button on the sign's SurfaceGui never got the touch,
	-- the lifter, the coach and the speech bubble stand in front of it, and the board's parts don't take raycasts).
	local leaveOverlay: SurfaceGui? = nil
	local overlayFor: ProximityPrompt? = nil
	local overlayBoard: Instance? = nil
	local holdingInput: InputObject? = nil
	local overlayConnections: { RBXScriptConnection } = {}
	local function clearOverlay()
		for _, connection in ipairs(overlayConnections) do
			connection:Disconnect()
		end
		table.clear(overlayConnections)
		if leaveOverlay then
			leaveOverlay:Destroy()
		end
		if holdingInput and overlayFor then
			overlayFor:InputHoldEnd()
		end
		leaveOverlay, overlayFor, overlayBoard, holdingInput = nil, nil, nil, nil
	end
	local function overlayLeave(leave: ProximityPrompt)
		if overlayFor == leave and leaveOverlay then
			return
		end
		clearOverlay()
		local point = leave.Parent
		local board = point and point.Parent and point.Parent:FindFirstChild("LeaveBoard_" .. tostring(leave:GetAttribute("Platform")))
		local screenPart = if board and board:IsA("BasePart") then board
			elseif board then board:FindFirstChild("MeetBoard_Screen", true) else nil
		if screenPart == nil or not screenPart:IsA("BasePart") then
			return
		end
		local writing = screenPart:FindFirstChildOfClass("SurfaceGui")
		local gui = Instance.new("SurfaceGui")
		gui.Name = "LeaveHold"
		gui.Adornee = screenPart
		gui.Face = if writing then writing.Face else Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.ZOffset = 1
		gui.ResetOnSpawn = false
		local track = Instance.new("Frame")
		track.Name = "Track"
		track.AnchorPoint = Vector2.new(0.5, 1)
		track.Position = UDim2.fromScale(0.5, 0.94)
		track.Size = UDim2.fromScale(0.86, 0.12)
		track.BackgroundColor3 = Color3.fromRGB(10, 14, 34)
		track.BorderSizePixel = 0
		track.Parent = gui
		local edge = Instance.new("UIStroke")
		edge.Color = Color3.fromRGB(255, 206, 40)
		edge.Thickness = 2
		edge.Parent = track
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.fromRGB(255, 206, 40)
		fill.BorderSizePixel = 0
		fill.Parent = track
		local filling: Tween? = nil
		local function empty()
			if filling then
				filling:Cancel()
				filling = nil
			end
			fill.Size = UDim2.fromScale(0, 1)
		end
		table.insert(overlayConnections, leave.PromptButtonHoldBegan:Connect(function()
			empty()
			filling = TweenService:Create(fill, TweenInfo.new(leave.HoldDuration, Enum.EasingStyle.Linear),
				{ Size = UDim2.fromScale(1, 1) })
			;(filling :: Tween):Play()
		end))
		table.insert(overlayConnections, leave.PromptButtonHoldEnded:Connect(empty))
		table.insert(overlayConnections, leave.Triggered:Connect(empty))
		gui.Parent = player:WaitForChild("PlayerGui")
		leaveOverlay, overlayFor, overlayBoard = gui, leave, screenPart
	end
	-- A finger or the mouse pressed on the lifter's own LEAVE sign starts the hold; letting go (that same press) ends it.
	local SIGN_MARGIN = 1.15 -- a little bigger than the screen, for a thumb
	local function onSign(position: Vector3): boolean
		local screenPart, camera = overlayBoard, Workspace.CurrentCamera
		if screenPart == nil or not screenPart:IsA("BasePart") or camera == nil then
			return false
		end
		-- The ray in the screen's own space, against its box (each axis: where the ray enters and leaves the slab).
		local ray = camera:ScreenPointToRay(position.X, position.Y)
		local origin = screenPart.CFrame:PointToObjectSpace(ray.Origin)
		local direction = screenPart.CFrame:VectorToObjectSpace(ray.Direction)
		local half = screenPart.Size * (SIGN_MARGIN / 2) + Vector3.new(0.3, 0.3, 0.3)
		local enter, leave = -math.huge, math.huge
		for _, axis in ipairs({ "X", "Y", "Z" }) do
			local o, d, h = (origin :: any)[axis], (direction :: any)[axis], (half :: any)[axis]
			if math.abs(d) < 1e-6 then
				if math.abs(o) > h then
					return false
				end
			else
				local t1, t2 = (-h - o) / d, (h - o) / d
				enter = math.max(enter, math.min(t1, t2))
				leave = math.min(leave, math.max(t1, t2))
			end
		end
		return enter <= leave and leave > 0
	end
	UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		local leave = overlayFor
		if leave == nil or holdingInput ~= nil
			or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1) then
			return
		end
		if onSign(input.Position) then
			holdingInput = input
			leave:InputHoldBegin()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local leave = overlayFor
		if holdingInput ~= nil and (input == holdingInput
			or (input.UserInputType == Enum.UserInputType.MouseButton1
				and holdingInput.UserInputType == Enum.UserInputType.MouseButton1)) then
			holdingInput = nil
			if leave then
				leave:InputHoldEnd()
			end
		end
	end)
	local function fitLeavePrompts()
		local hallIndex = player:GetAttribute(LocalMeetConfig.HallAttribute)
		local platformIndex = player:GetAttribute(LocalMeetConfig.PlatformAttribute)
		local mine: ProximityPrompt? = nil
		for _, leave in ipairs(CollectionService:GetTagged(LocalMeetConfig.LeavePromptTag)) do
			if leave:IsA("ProximityPrompt") then
				leave.Enabled = platformIndex ~= nil and leave:GetAttribute("Platform") == platformIndex
					and leave:GetAttribute("Hall") == hallIndex
				if leave.Enabled then
					mine = leave
				end
			end
		end
		if mine then
			overlayLeave(mine)
		else
			clearOverlay()
		end
	end
	player:GetAttributeChangedSignal(LocalMeetConfig.PlatformAttribute):Connect(fitLeavePrompts)
	player:GetAttributeChangedSignal(LocalMeetConfig.HallAttribute):Connect(fitLeavePrompts)
	CollectionService:GetInstanceAddedSignal(LocalMeetConfig.LeavePromptTag):Connect(fitLeavePrompts)
	fitLeavePrompts()

	-- The lifter's own meet screen: the Mock Meet's, with the Local meet's title.
	local meetScreen = MockMeetController.attach(remotes, LocalMeetConfig.PlatformAttribute, {
		guiName = "LocalMeet",
		tag = "LOCAL MEET",
		liftMoment = true,
		-- (on a phone, no LEAVE bar: a stray tap withdrew the lifter; the venue's EXIT sign is the way out)
		leaveOnPhone = false,
	})
	-- Chalking up while they choose: the camera beside the panel, the puffs of chalk and their sounds.
	remotes.state.OnClientEvent:Connect(MeetChalkShot.onState)
	-- The coach's ritual on their turn at State and up: the cinematic at the chalk stand (on into the walk out).
	remotes.state.OnClientEvent:Connect(MeetRitualShot.onState)
	-- The lifter's turn on their own screen: the camera and the card.
	remotes.state.OnClientEvent:Connect(MeetLiftMoment.onState)
	-- SKIP after the lights, at a Local meet.
	MeetSkipBack.start(remotes.scene)
	remotes.state.OnClientEvent:Connect(MeetSkipBack.onState)
	-- A new player's first meet: the Gym Owner explains what is on the screen.
	remotes.state.OnClientEvent:Connect(FirstMeetLesson.onState)
	-- (and your coach never in front of them)
	MeetLensClear.start()
	remotes.state.OnClientEvent:Connect(function(state: any)
		MeetLensClear.setPhase(if typeof(state) == "table" then state.phase else nil)
	end)

	local lobby: LocalMeetRemotes.LobbyState? = nil
	local standings: LocalMeetRemotes.Standings? = nil
	-- Nationals (GAME_DESIGN §39): its own remotes, its row in the same list.
	local nationalsRemotes = NationalsRemotes.waitForClient(ReplicatedStorage)
	local nationals: NationalsRemotes.View? = nil
	local tab: MeetsTab.Tab? = nil
	local ui = LocalMeetLobbyUI.build({
		nationalsSignUp = function()
			nationalsRemotes.signUp:FireServer()
		end,
		nationalsLeave = function()
			nationalsRemotes.leave:FireServer()
		end,
		exit = function()
			remotes.exit:FireServer()
		end,
		hall = function(now: MeetsTab.Hall?)
			if tab then
				tab.setHall(now)
			end
		end,
		signUp = function(index: number)
			-- (the State row's GO THERE: the State list is joined in the arena's waiting area, GAME_DESIGN §46)
			local meet = lobby and (lobby :: LocalMeetRemotes.LobbyState).meets[index]
			if meet and meet.state and (lobby :: LocalMeetRemotes.LobbyState).stateZone and not meet.signedUp then
				task.spawn(function()
					pcall(function()
						ArrivalView.ask(TeleportRemotes.waitForClient(ReplicatedStorage), "StateArena")
					end)
				end)
				return
			end
			remotes.signUp:FireServer(index)
		end,
		spectate = function(index: number)
			remotes.spectate:FireServer(index)
		end,
	})
	ui.gui.Parent = player:WaitForChild("PlayerGui")

	--[[
		While lifting in a meet the character never trips or ragdolls (GAME_DESIGN
		§37.5: the walk out and the lift on the platform). The client owns its
		humanoid's states, so this is set here; it is put back after the meet.
	]]
	local function holdFooting(lifting: boolean)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not lifting)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not lifting)
			if lifting then
				local state = humanoid:GetState()
				if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll then
					humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end
		end
	end

	-- Elsewhere in the game, the MEET button opens the full-screen meet picker (user 2026-12-11, GAME_DESIGN §46; it
	-- replaced the MEETS list there). In a venue the venue's own screen stays as before.
	local picker = MeetPicker.build()
	local function refresh()
		local inVenue = player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil
		local lifting = player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil
		if not inVenue then
			standings = nil
		else
			picker.close()
		end
		if tab then
			tab.setVisible(not inVenue)
		end
		ui.setMode(inVenue, lifting, false)
		ui.drawStandings(standings)
		holdFooting(lifting)
		if not lifting then
			MeetRitualShot.stop()
			MeetChalkShot.stop(true)
			MeetLiftMoment.stop(true)
			MeetLensClear.setPhase(nil)
			ui.setClearView(false)
		end
	end
	local function toggleMeets()
		-- (in a meet's hall the button is NEXT MEET: straight to the room with the join zones)
		if player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil then
			task.spawn(function()
				pcall(function()
					ArrivalView.ask(TeleportRemotes.waitForClient(ReplicatedStorage), "LocalMeet")
				end)
			end)
			return
		end
		if not picker.isOpen() then
			remotes.lobbyRequest:FireServer()
			nationalsRemotes.request:FireServer()
		end
		picker.toggle()
	end
	tab = MeetsTab.build(toggleMeets, picker.isOpen)
	WhatsNext.setOpen(function(at: string?)
		remotes.lobbyRequest:FireServer()
		nationalsRemotes.request:FireServer()
		picker.open(at)
	end)
	remotes.state.OnClientEvent:Connect(function(state: MockMeetRemotes.MeetState)
		-- The weight panel sits to the right now, so the standings stay beside it, on a phone too (user 2026-11-06).
		ui.setClearView(state.phase == "Ready" or state.phase == "Lifting")
	end)
	player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(refresh)
	player:GetAttributeChangedSignal(LocalMeetConfig.PlatformAttribute):Connect(refresh)
	refresh()
	-- In a join zone (the State arena's) or at a warm-up rack: that panel shows, the MEETS card steps aside (Studio
	-- 2026-12-21: the WARM-UP card stood over its SIGN UP button).
	local warmUpShown = false
	local function zoneChanged()
		ui.setInZone(player:GetAttribute(LocalRoomConfig.ZoneAttribute) ~= nil or warmUpShown)
	end
	player:GetAttributeChangedSignal(LocalRoomConfig.ZoneAttribute):Connect(zoneChanged)
	zoneChanged()

	-- Arriving at the STATE ARENA (its doors, the MEET picker, TELEPORT, SPECTATE), the camera turns to look the way the
	-- player faces, steeply down onto the floor where the State waiting area is (user 2026-12-17: teleported in, the
	-- camera looked back at the stand and the waiting area with its screen was behind it). Steep because they arrive on
	-- the main stand's walkway with the upper tier right behind: at the camera's usual distance a flatter angle puts it
	-- inside that tier (Studio 2026-12-17: at a -0.6 pitch the view was the tier's concrete).
	local function faceArrival()
		if player:GetAttribute(LocalMeetConfig.VenueAttribute) == nil
			or player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = Workspace.CurrentCamera
		if root == nil or camera == nil or camera.CameraType ~= Enum.CameraType.Custom then
			return
		end
		local offset = root.Position - StateArenaConfig.Origin
		if Vector3.new(offset.X, 0, offset.Z).Magnitude > STATE_ARENA_REACH then
			return
		end
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
		camera.CFrame = CFrame.lookAt(root.Position - look * 7 + Vector3.yAxis * 7, root.Position + look * 10 - Vector3.yAxis * 10)
	end
	player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(function()
		task.defer(faceArrival)
	end)
	player:GetAttributeChangedSignal(LocalMeetConfig.HallAttribute):Connect(function()
		task.defer(faceArrival)
	end)

	remotes.lobby.OnClientEvent:Connect(function(newLobby: LocalMeetRemotes.LobbyState)
		lobby = newLobby
		picker.setLobby(newLobby)
	end)
	nationalsRemotes.state.OnClientEvent:Connect(function(view: NationalsRemotes.View)
		nationals = view
		ui.drawNationals(nationals, Workspace:GetServerTimeNow())
		picker.setNationals(view)
	end)
	remotes.standings.OnClientEvent:Connect(function(newStandings: LocalMeetRemotes.Standings)
		standings = newStandings
		ui.drawStandings(standings)
		-- (the lifter's own: the strip at the top left, and what their lift gained)
		meetScreen.setStandings(standings)
	end)
	-- The awards ceremony: the podium camera, the cheer, the winner's theme song and celebration.
	remotes.awards.OnClientEvent:Connect(function(moment: LocalMeetRemotes.AwardsMoment)
		MeetLiftMoment.stop(false)
		LocalMeetAwards.play(moment)
	end)

	-- The WARM-UP card at a warm-up rack: it only asks for a lift or to step off.
	local warmUp = LocalMeetWarmUpUI.build({
		lift = function(liftName: string, weightKg: number)
			remotes.warmUpLift:FireServer(liftName, weightKg)
		end,
		leave = function()
			remotes.warmUpLeave:FireServer()
		end,
	})
	warmUp.gui.Parent = player:WaitForChild("PlayerGui")
	remotes.warmUpState.OnClientEvent:Connect(warmUp.draw)
	warmUp.gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		warmUpShown = warmUp.gui.Enabled
		zoneChanged()
	end)

	-- The countdown, a few times a second.
	local nextDraw = 0
	RunService.Heartbeat:Connect(function()
		if not ui.gui.Enabled or os.clock() < nextDraw then
			return
		end
		nextDraw = os.clock() + 0.25
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local offset = if root then root.Position - StateArenaConfig.Origin else nil
		ui.drawLobby(lobby, Workspace:GetServerTimeNow(),
			offset ~= nil and Vector3.new(offset.X, 0, offset.Z).Magnitude <= STATE_ARENA_REACH)
		ui.drawNationals(nationals, Workspace:GetServerTimeNow())
	end)
	-- The tab counts down to the meet the player is signed up for, once a second.
	task.spawn(function()
		while true do
			local text: string? = nil
			for _, meet in ipairs(if lobby then (lobby :: LocalMeetRemotes.LobbyState).meets else {}) do
				if meet.signedUp then
					local seconds = math.max(0, math.ceil(meet.nextStartAt - Workspace:GetServerTimeNow()))
					text = string.format("%s  %d:%02d", if meet.state then "STATE" else "MEET " .. meet.index, seconds // 60, seconds % 60)
				end
			end
			-- Signed up for Nationals and no meet sooner: its countdown (hours, so "NATS 1:59").
			local view = nationals
			if text == nil and view and view.signedUp and view.status == nil then
				local seconds = math.max(0, math.ceil(view.nextStartAt - Workspace:GetServerTimeNow()))
				text = if seconds >= 3600 then string.format("NATS  %d:%02d", seconds // 3600, (seconds % 3600) // 60)
					else string.format("NATS  %d:%02d", seconds // 60, seconds % 60)
			end
			if tab then
				tab.setCountdown(text)
			end
			task.wait(1)
		end
	end)
	-- The list and the countdown work from anywhere, so ask for them from the start.
	remotes.lobbyRequest:FireServer()
	nationalsRemotes.request:FireServer()
end

return LocalMeetController
