--!strict
--[[
	MedalScene
	Client / Meet

	The winning screen after the medals (user 2026-12-29: "it needs to be like a cool cinematic, like how smashbros does it"),
	for LocalMeetAwards. A lifter on the podium sees THEMSELVES, everybody else the winner:
		1  a wipe in the medal's colour covers the cut
		2  the camera comes up past the medal to the face while they start their pose
		3  the pose stands still, a burst in gold, silver or bronze opens behind them and their name slams in
		4  the burst flies apart: the hall is back, with their place, name and total, and the other two on the podium small
	Pressing SKIP, Space or A ends it. Looks only, on this player's own screen; the pose is seen by all (their own body plays it).
	Switch and times: LocalMeetConfig.MedalMoment.

	PERFORMANCE: about sixty flat pieces for a second and a half, no shadows or collision; two small still pictures.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local MuscleMoveAnimations = require(Config:WaitForChild("MuscleMoveAnimations"))
local UI = script.Parent.Parent:WaitForChild("UI")
local MenuKeys = require(UI:WaitForChild("MenuKeys"))
local PersonFace = require(UI:WaitForChild("PersonFace"))
local TouchControls = require(UI:WaitForChild("TouchControls"))
local UIStyle = require(UI:WaitForChild("UIStyle"))
local C = UIStyle.Colours

local MedalScene = {}

export type Medal = { place: number, name: string, totalKg: number?, points: number?, figure: Model? }

local SETTINGS = LocalMeetConfig.MedalMoment
local STEP_NAME = "MedalScene"
local NO_SMOOTH = "CinemaSmoothOff" -- (CinemaSmoother)
-- The pose under the burst: how far away (body heights), how high the eye and what it looks at, how far to the right they stand.
local CLOSE = { far = 1.12, eye = 0.62, at = 0.72, aside = 0.2 }
local WORDS = { "1ST", "2ND", "3RD" }
-- The burst and the words of each place: the medal's own colour and its light one (words); the burst's board, the star behind the
-- lifter and the spikes round it. (None of it white: a pale lifter was lost in front of it, and it glared.)
local LOOKS = {
	{ main = Color3.fromRGB(240, 176, 24), light = Color3.fromRGB(255, 232, 150), dark = Color3.fromRGB(14, 10, 4),
		star = Color3.fromRGB(190, 134, 40), rim = Color3.fromRGB(92, 70, 30) },
	{ main = Color3.fromRGB(150, 166, 190), light = Color3.fromRGB(226, 234, 244), dark = Color3.fromRGB(8, 11, 20),
		star = Color3.fromRGB(122, 128, 138), rim = Color3.fromRGB(62, 66, 74) },
	{ main = Color3.fromRGB(196, 104, 44), light = Color3.fromRGB(248, 196, 150), dark = Color3.fromRGB(14, 7, 3),
		star = Color3.fromRGB(150, 92, 58), rim = Color3.fromRGB(80, 54, 40) },
}

local function make(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function kgText(kg: number): string
	return (string.gsub(string.format("%.1f", kg), "%.0$", ""))
end

-- ------------------------------------------------ the burst

type Spike = { part: WedgePart, angle: number, from: number, long: number, wide: number, inward: boolean }

-- Flat spikes round a point in front of the camera: colour ones from the rim inward, light ones out of the middle.
local function buildBurst(folder: Instance, look: { main: Color3, light: Color3, dark: Color3, star: Color3, rim: Color3 }): (BasePart, { Spike })
	local function flat(className: string, name: string, colour: Color3): any
		return make(className, { Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = colour, Size = Vector3.new(0.05, 1, 1), Parent = folder })
	end
	local board = flat("Part", "Board", look.dark)
	local spikes: { Spike } = {}
	local random = Random.new(7)
	for k = 1, 30 do
		table.insert(spikes, { part = flat("WedgePart", "Rim", if k % 5 == 0 then look.light else look.rim), inward = true,
			angle = (k + random:NextNumber(-0.35, 0.35)) / 30 * math.pi * 2, from = random:NextNumber(0.34, 0.62), long = 1.6,
			wide = random:NextNumber(0.1, 0.24) })
	end
	for k = 1, 20 do
		table.insert(spikes, { part = flat("WedgePart", "Middle", if k % 7 == 0 then look.main else look.star), inward = false,
			angle = (k + random:NextNumber(-0.3, 0.3)) / 20 * math.pi * 2, from = 0, long = random:NextNumber(0.42, 0.86),
			wide = random:NextNumber(0.1, 0.17) })
	end
	return board, spikes
end

-- `plane`: the burst's middle, looking away from the camera; `reach`: from the middle to the picture's corner (studs);
-- `open` 0..1 as it comes, `gone` 0..1 as it flies apart.
local function placeBurst(board: BasePart, spikes: { Spike }, plane: CFrame, reach: number, turn: number, open: number, gone: number)
	board.Size = Vector3.new(0.05, reach * 3, reach * 3)
	board.CFrame = plane * CFrame.new(0, 0, -0.3) * CFrame.Angles(0, math.pi / 2, 0)
	board.Transparency = gone
	local away = -plane.LookVector
	for _, spike in ipairs(spikes) do
		local angle = spike.angle + turn
		local out = plane.RightVector * math.cos(angle) + plane.UpVector * math.sin(angle)
		local long = spike.long * reach * (if spike.inward then 1 else math.max(0.01, open * (1 - gone)))
		local start = if spike.inward then (spike.from + (1 - open) * 0.6 + gone * 1.6) * reach else 0
		-- (a wedge is thin at its -Z end and as high as it is long-sided at +Z)
		local along = if spike.inward then out else -out
		local across = along:Cross(away)
		spike.part.Size = Vector3.new(0.05, spike.wide * reach * (if spike.inward then 1.6 else 1), long)
		spike.part.CFrame = CFrame.fromMatrix(plane.Position + out * (start + long / 2)
			+ away * (if spike.inward then 0.1 else 0.2), away, across, along)
	end
end

-- ------------------------------------------------ the words

local function heavy(parent: Instance, name: string, text: string, size: number, colour: Color3, edge: Color3, thick: number): TextLabel
	local label = make("TextLabel", { Name = name, BackgroundTransparency = 1, FontFace = UIStyle.heading(), Text = text, TextSize = size,
		TextColor3 = colour, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Parent = parent })
	make("UIStroke", { Color = edge, Thickness = thick, LineJoinMode = Enum.LineJoinMode.Round, Parent = label })
	return label
end

-- Text shrunk until it is no wider than `wide` pixels.
local function fit(label: TextLabel, wide: number)
	label.Size = UDim2.fromOffset(wide, label.TextSize * 1.15)
	local bounds = label.TextBounds.X
	for _ = 1, 8 do
		if bounds <= wide * 0.98 or bounds == 0 then
			break
		end
		label.TextSize = math.floor(label.TextSize * math.max(0.6, wide * 0.97 / bounds))
		bounds = label.TextBounds.X
	end
end

-- Another lifter of the podium, small: their place, face, name and total.
local function smallBox(parent: Instance, medal: Medal, at: Vector2, unit: number): Frame
	local look = LOOKS[medal.place]
	local box = make("Frame", { Name = "Place" .. medal.place, BackgroundColor3 = C.navy, BorderSizePixel = 0,
		Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(208 * unit, 92 * unit), ClipsDescendants = true, Parent = parent })
	make("UIStroke", { Color = look.main, Thickness = 2.5 * unit, Parent = box })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 130, 160)), Parent = box })
	local face = medal.figure and PersonFace.still(medal.figure)
	if face then
		face.Size = UDim2.fromOffset(88 * unit, 88 * unit)
		face.Position = UDim2.fromOffset(2 * unit, 2 * unit)
		face.Parent = box
	end
	local left, wide = 86 * unit, 116 * unit
	local place = heavy(box, "Place", WORDS[medal.place], 30 * unit, look.light, C.ink, 2 * unit)
	place.Position = UDim2.fromOffset(left, 20 * unit)
	fit(place, wide)
	local name = heavy(box, "Name", string.upper(medal.name), 19 * unit, C.white, C.ink, 1.5 * unit)
	name.Position = UDim2.fromOffset(left, 47 * unit)
	fit(name, wide)
	if medal.totalKg then
		local total = heavy(box, "Total", kgText(medal.totalKg) .. " KG", 19 * unit, C.yellow, C.ink, 1.5 * unit)
		total.Position = UDim2.fromOffset(left, 71 * unit)
		fit(total, wide)
	end
	return box
end

-- ------------------------------------------------ the scene

local function sound(id: string, volume: number, speed: number?)
	local it = make("Sound", { Name = "MedalSceneSound", SoundId = id, Volume = volume, PlaybackSpeed = speed or 1, Parent = SoundService })
	it:Play()
	it.Ended:Once(function()
		it:Destroy()
	end)
	task.delay(8, function()
		it:Destroy()
	end)
end

-- The medals' numbers and trophies floating over the podium: out of the picture while it runs.
local function floatsNear(at: Vector3): { BillboardGui }
	local found = {}
	for _, tagged in ipairs(CollectionService:GetTagged("PodiumFloat")) do
		local board = tagged:FindFirstChildWhichIsA("BillboardGui", true)
		if board and tagged:IsA("BasePart") and (tagged.Position - at).Magnitude < 40 then
			table.insert(found, board)
		end
	end
	return found
end

--[[
	Plays it for `medal`, `others` the rest of the podium; `facing` is the way the podium looks. `done` when it is over by itself or
	skipped. Returns how to end it at once (without `done`), or nil when that lifter isn't on this screen.
]]
function MedalScene.play(medal: Medal, others: { Medal }, facing: Vector3, done: () -> ()): (() -> ())?
	local figure = medal.figure
	local head = figure and figure:FindFirstChild("Head")
	local root = figure and figure:FindFirstChild("HumanoidRootPart")
	local look = LOOKS[medal.place]
	if figure == nil or look == nil or head == nil or root == nil or not head:IsA("BasePart") or not root:IsA("BasePart") then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local lens = camera.FieldOfView
	local screen = camera.ViewportSize
	local unit = screen.Y / 540
	local aspect = screen.X / math.max(1, screen.Y)

	-- (from the floor under them to the top of the head)
	local floor = root.Position.Y
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = figure:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			floor = math.min(floor, foot.Position.Y - foot.Size.Y / 2)
		end
	end
	local tall = head.Position.Y + head.Size.Y / 2 - floor
	local base = CFrame.lookAt(Vector3.new(root.Position.X, floor, root.Position.Z), Vector3.new(root.Position.X, floor, root.Position.Z) + facing)

	-- A camera `far` body heights in front, `yaw` degrees round, its eye and what it looks at so high up; `aside` moves the
	-- lifter to the right of the picture.
	local function shot(far: number, yaw: number, eye: number, at: number, aside: number): CFrame
		local way = (base * CFrame.Angles(0, math.rad(yaw), 0)).LookVector
		local target = base.Position + Vector3.new(0, at * tall, 0)
		local cf = CFrame.lookAt(base.Position + way * far * tall + Vector3.new(0, eye * tall, 0), target)
		return cf - cf.RightVector * aside * tall
	end

	local folder = make("Folder", { Name = "MedalScene", Parent = Workspace })
	local gui = make("ScreenGui", { Name = "MedalScene", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60,
		ClipToDeviceSafeArea = false, -- (the wipe and the panel reach the glass beside a phone's notch)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local effect = make("ColorCorrectionEffect", { Name = "MedalScene", Parent = camera })
	local floats = floatsNear(base.Position)
	local hiddenGuis: { ScreenGui } = {}
	local running = true
	local connections: { RBXScriptConnection } = {}
	local track: AnimationTrack?, after: AnimationTrack? = nil, nil
	-- (the podium's own blocks: the one beside them stood in front of the burst)
	local blocks: { BasePart } = {}
	for _, podium in ipairs(CollectionService:GetTagged("AwardPodium")) do
		for _, part in ipairs(podium:GetDescendants()) do
			if part:IsA("BasePart") and (part.Position - base.Position).Magnitude < 20 then
				table.insert(blocks, part)
			end
		end
	end
	local function seen(shown: boolean)
		for _, part in ipairs(blocks) do
			part.LocalTransparencyModifier = if shown then 0 else 1
		end
	end

	local function finish(quietly: boolean)
		if not running then
			return
		end
		running = false
		RunService:UnbindFromRenderStep(STEP_NAME)
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		for _, board in ipairs(floats) do
			board.Enabled = true
		end
		TouchControls.hide(STEP_NAME, false)
		-- (once the MEET OVER card is up again: the menu bar flashed over it for a moment)
		task.delay(0.4, function()
			MenuKeys.setScene(STEP_NAME, false)
		end)
		for _, other in ipairs(hiddenGuis) do
			other.Enabled = true
		end
		for _, other in ipairs(others) do
			local model = other.figure
			if model then
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then
						d.LocalTransparencyModifier = 0
					end
				end
			end
		end
		seen(true)
		camera:SetAttribute(NO_SMOOTH, nil)
		if track then
			track:Stop(0.4)
		end
		if after then
			after:Stop(0.6)
		end
		camera.FieldOfView = lens
		effect:Destroy()
		folder:Destroy()
		gui:Destroy()
		if not quietly then
			done()
		end
	end

	-- The meet's own screens wait (the standings, LEAVE): nothing over the picture.
	MenuKeys.setScene(STEP_NAME, true, STEP_NAME)
	TouchControls.hide(STEP_NAME, true)
	for _, name in ipairs({ "LocalMeet", "MeetStrip" }) do
		local other = Players.LocalPlayer.PlayerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			table.insert(hiddenGuis, other)
		end
	end

	local pose = SETTINGS.Poses[medal.place]
	local animator = figure:FindFirstChildWhichIsA("Animator", true)
	local function load(id: string?, looped: boolean): AnimationTrack?
		for _, emote in ipairs(EmoteConfig.List) do
			if emote.id == id and animator then
				local ok, loaded = pcall(function()
					local animation = Instance.new("Animation")
					animation.AnimationId = MuscleMoveAnimations.swap(figure, emote.animationId)
					return animator:LoadAnimation(animation)
				end)
				if ok and loaded then
					loaded.Priority = Enum.AnimationPriority.Action4
					loaded.Looped = looped
					return loaded
				end
			end
		end
		return nil
	end
	track = load(pose.emote, false)
	after = load(pose.after, true)

	-- 1 the wipe: slanted bars in the medal's colour that cover the picture and run on
	local wipe = make("Frame", { Name = "Wipe", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = gui })
	local barWide = screen.X * 1.5
	local bars = {}
	for k, colour in ipairs({ C.ink, look.main, C.navyDeep }) do
		bars[k] = make("Frame", { Name = "Bar", BackgroundColor3 = colour, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 14,
			Size = UDim2.fromOffset(barWide, screen.Y * 2.4), Position = UDim2.new(0.5, -barWide * 1.4, 0.5, 0), ZIndex = k, Parent = wipe })
	end

	-- 3 the name
	local words = make("Frame", { Name = "Words", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Parent = gui })
	local slam = make("Frame", { Name = "Slam", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Rotation = -5,
		Position = UDim2.new(0, 26 * unit, 0.78, 0), Size = UDim2.fromOffset(screen.X * 0.6, 120 * unit), Parent = words })
	local slamScale = make("UIScale", { Parent = slam })
	local name = heavy(slam, "Name", string.upper(medal.name), 104 * unit, C.ink, Color3.new(1, 1, 1), 5 * unit)
	name.Position = UDim2.fromScale(0, 0.5)
	fit(name, screen.X * 0.56)

	-- 4 the result
	local result = make("Frame", { Name = "Result", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 4, Parent = gui })
	local slab = make("Frame", { Name = "Slab", BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Rotation = 8,
		Position = UDim2.new(0.47, 0, 0.5, 0), Size = UDim2.new(0.8, 0, 1.6, 0), BackgroundTransparency = 0.03, ZIndex = 1, Parent = result })
	make("Frame", { Name = "Edge", BackgroundColor3 = look.main, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 9 * unit, 1, 0), Parent = slab })
	local column = make("Frame", { Name = "Column", BackgroundTransparency = 1, Position = UDim2.fromOffset(44 * unit, 0),
		Size = UDim2.new(0.42, 0, 1, 0), ZIndex = 2, Parent = result })
	local columnWide = screen.X * 0.4 - 44 * unit
	local place = heavy(column, "Place", WORDS[medal.place], 184 * unit, Color3.new(1, 1, 1), C.ink, 6 * unit)
	place.Position = UDim2.new(0, 0, 0.28, 0)
	fit(place, columnWide)
	make("UIGradient", { Rotation = 90, Parent = place, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, look.light), ColorSequenceKeypoint.new(1, look.main) }) })
	local who = heavy(column, "Name", string.upper(medal.name), 46 * unit, C.white, C.ink, 3 * unit)
	who.Position = UDim2.new(0, 0, 0.49, 0)
	fit(who, columnWide)
	local score = if medal.totalKg then kgText(medal.totalKg) .. " KG TOTAL" else ""
	if medal.points and medal.points > 0 then
		score ..= string.format("%s%.2f PTS", if score == "" then "" else "   ", medal.points)
	end
	local total = heavy(column, "Total", score, 25 * unit, C.yellow, C.ink, 2 * unit)
	total.Position = UDim2.new(0, 0, 0.58, 0)
	fit(total, columnWide)
	local boxes: { Frame } = {}
	local boxWide = 222 * unit
	local boxScale = math.min(1, columnWide / (boxWide * 2 - 14 * unit))
	table.sort(others, function(a, b)
		return a.place < b.place
	end)
	for k, other in ipairs(others) do
		table.insert(boxes, smallBox(column, other, Vector2.new((k - 1) * boxWide * boxScale, screen.Y * 0.67), unit * boxScale))
	end
	local function slideIn(piece: GuiObject, wait: number)
		local home = piece.Position
		piece.Position = home - UDim2.fromOffset(screen.X * 0.6, 0)
		TweenService:Create(piece, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, wait), { Position = home }):Play()
	end

	local skip = UIStyle.button(gui, "Skip", "SKIP", UDim2.new(1, -20 * unit, 1, -16 * unit), UDim2.fromOffset(104 * unit, 34 * unit), "outline",
		function()
			finish(false)
		end)
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.ZIndex = 8
	table.insert(connections, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			finish(false)
		end
	end))

	local times = SETTINGS.Times
	local cover, rise = times.Cover, times.Cover + times.Rise
	local fly = rise + times.Burst
	local over = fly + times.Result
	local board: BasePart?, spikes: { Spike }? = nil, nil
	local stage = 0
	local wasAt = camera.CFrame
	local wasLens = camera.FieldOfView
	local started = os.clock()
	sound(SETTINGS.Sounds.Wipe, 0.5, 1.3)

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function()
		local at = os.clock() - started
		-- (they are gone: left the meet, or streamed out)
		if head.Parent == nil or figure.Parent == nil then
			finish(false)
			return
		end
		for _, other in ipairs(floats) do
			other.Enabled = false
		end
		-- the wipe: over the whole picture at `cover`, gone again a moment later
		for k, bar in ipairs(bars) do
			local u = (at - (k - 1) * 0.05) / (cover * 2)
			bar.Position = UDim2.new(0.5, barWide * 1.4 * (smooth(u) * 2 - 1), 0.5, 0)
			bar.Visible = u < 1
		end
		if at < cover then
			camera.CFrame, camera.FieldOfView = wasAt, wasLens
			return
		end
		if stage == 0 then
			stage = 1
			-- (the cut is under the wipe; from here on every move is smooth by itself)
			camera:SetAttribute(NO_SMOOTH, true)
			camera.FieldOfView = SETTINGS.Lens
			if track then
				track:Play(0.15, 1, 1)
				-- (its best moment falls as the burst opens)
				track.TimePosition = math.max(0, pose.at - times.Rise)
			end
		end
		if at < rise then
			local u = smooth((at - cover) / times.Rise)
			-- (from close on the medal, a little tilted, round to the front and out to the whole pose)
			camera.CFrame = shot(0.46 + (CLOSE.far - 0.46) * u, 44 + (SETTINGS.PoseYaw - 44) * u, 0.5 + (CLOSE.eye - 0.5) * u,
				0.63 + (CLOSE.at - 0.63) * u, CLOSE.aside * u) * CFrame.Angles(0, 0, math.rad(9 * (1 - u)))
			return
		end
		if stage == 1 then
			stage = 2
			if track then
				track:AdjustSpeed(0)
			end
			board, spikes = buildBurst(folder, look)
			words.Visible = true
			seen(false)
			effect.Contrast = 0.1
			sound(SETTINGS.Sounds.Slam, 1)
			sound(SETTINGS.Sounds.Photos, 0.5)
		end
		-- a slow push in on the pose; then over to the side as the hall comes back
		local push = (at - rise) / times.Burst
		local close = shot(CLOSE.far - 0.06 * math.min(push, 1), SETTINGS.PoseYaw, CLOSE.eye, CLOSE.at, CLOSE.aside)
		if at < fly + 0.7 then
			camera.CFrame = close:Lerp(shot(1.32, SETTINGS.PoseYaw, 0.6, 0.66, 0.42), smooth((at - fly) / 0.7))
		else
			local drift = (at - fly - 0.7) / times.Result
			camera.CFrame = shot(1.32 - 0.05 * drift, SETTINGS.PoseYaw + 3 * drift, 0.6, 0.66, 0.42)
		end
		slamScale.Scale = 1 + 0.9 * (1 - smooth((at - rise) / 0.13))
		local gone = smooth((at - fly) / 0.3)
		if board and spikes then
			if gone >= 1 then
				folder:ClearAllChildren()
				board, spikes = nil, nil
			else
				local eye = camera.CFrame
				local middle = base.Position + Vector3.new(0, 0.74 * tall, 0)
				local deep = (middle - eye.Position):Dot(eye.LookVector) + tall * 0.34
				local side = (middle - eye.Position):Dot(eye.RightVector)
				local reach = deep * math.tan(math.rad(camera.FieldOfView) / 2) * math.sqrt(1 + aspect * aspect) * 1.1
				placeBurst(board :: BasePart, spikes :: { Spike }, eye * CFrame.new(side, (middle - eye.Position):Dot(eye.UpVector), -deep), reach,
					(at - rise) * 0.06, smooth((at - rise) / 0.14), gone)
			end
			-- (whoever stands beside them on the podium would stick out in front of the burst; afterwards they are in the small boxes)
			for _, other in ipairs(others) do
				local model = other.figure
				if model then
					for _, d in ipairs(model:GetDescendants()) do
						if d:IsA("BasePart") or d:IsA("Decal") then
							d.LocalTransparencyModifier = 1
						end
					end
				end
			end
		end
		if at >= fly and stage == 2 then
			stage = 3
			TweenService:Create(slam, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(-0.7, 0, 0.78, 0) }):Play()
			TweenService:Create(effect, TweenInfo.new(0.3), { Contrast = 0 }):Play()
			result.Visible = true
			slideIn(slab, 0)
			slideIn(place, 0.08)
			slideIn(who, 0.16)
			slideIn(total, 0.22)
			for k, box in ipairs(boxes) do
				slideIn(box, 0.24 + k * 0.08)
			end
			sound(SETTINGS.Sounds.Result, 0.8)
			seen(true)
			if track then
				track:Stop(0.5)
			end
			if after then
				after:Play(0.4)
			end
		end
		if at >= over then
			finish(false)
		end
	end)
	return function()
		finish(true)
	end
end

return MedalScene
