--!strict
--[[
	MeetReplayTV
	Client / World

	The Lounge's TV plays the week's best lifts, one after another (user 2026-12-26: "they cant just be boring"): a drawn
	lifter squats and pulls big weights, the three lights come up, the next name follows. The coach on the sofa watches it
	(CoachRoomMoves.Relax asks now() and cheers with it).

	Names are made up and the lifts are drawn from flat pieces: no video, no 3D view. Each player's own screen moves it, and
	only while they are near (the TVs are tagged CoachRoomsConfig.ReplayTag by the server, UpstairsRooms).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CoachRoomsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))

local MeetReplayTV = {}

local NEAR_STUDS = 60
local ROUND = 13 -- seconds one lift is on
local DOWN_AT, UP_AT, LIGHTS_AT = 2.6, 4.6, 8.4

type Lift = { name: string, lift: string, kg: number, good: boolean, singlet: Color3, skin: Color3 }
local rgb = Color3.fromRGB
local LIFTS: { Lift } = {
	{ name = "KASPER LUND", lift = "SQUAT", kg = 312.5, good = true, singlet = rgb(214, 38, 44), skin = rgb(240, 200, 168) },
	{ name = "MARA OKAFOR", lift = "DEADLIFT", kg = 227.5, good = true, singlet = rgb(38, 92, 214), skin = rgb(112, 74, 50) },
	{ name = "TOMAS REY", lift = "SQUAT", kg = 290, good = false, singlet = rgb(30, 30, 36), skin = rgb(204, 150, 110) },
	{ name = "JUNO PARK", lift = "DEADLIFT", kg = 205, good = true, singlet = rgb(244, 186, 40), skin = rgb(236, 196, 164) },
	{ name = "ANSEL DIAZ", lift = "SQUAT", kg = 340, good = true, singlet = rgb(28, 150, 96), skin = rgb(160, 108, 74) },
}
local PLATES = { { 25, rgb(208, 32, 36), 1 }, { 20, rgb(30, 78, 196), 1 }, { 15, rgb(240, 200, 40), 0.88 }, { 10, rgb(40, 150, 80), 0.72 },
	{ 5, rgb(236, 236, 236), 0.5 }, { 2.5, rgb(30, 30, 34), 0.42 } }

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

export type Now = { index: number, at: number, good: boolean, tense: number, after: number }

--[[
	Where the show is: which lift, seconds into it, whether it is a good one, `tense` 0..1 while the bar moves and `after` 0..1
	while everybody answers the lights.
]]
function MeetReplayTV.now(): Now
	local clock = Workspace:GetServerTimeNow()
	local index = math.floor(clock / ROUND) % #LIFTS + 1
	local at = clock % ROUND
	return { index = index, at = at, good = LIFTS[index].good, tense = smooth((at - DOWN_AT + 0.6) / 0.6) * smooth((LIGHTS_AT - at) / 0.4),
		after = smooth((at - LIGHTS_AT - 0.35) / 0.35) * smooth((LIGHTS_AT + 3 - at) / 0.6) }
end

-- How far down the bar is: 0 at the top of the lift, 1 at the bottom.
local function depthOf(lift: Lift, at: number): number
	if lift.lift == "DEADLIFT" then
		if at < DOWN_AT + 0.6 then
			return 1
		end
		local up = math.clamp((at - DOWN_AT - 0.6) / 3.4, 0, 1)
		return 1 - (up + 0.05 * math.sin(up * math.pi * 3)) * smooth(up * 6)
	end
	if at < DOWN_AT then
		return 0
	elseif at < UP_AT then
		return smooth((at - DOWN_AT) / (UP_AT - DOWN_AT))
	end
	local up = math.clamp((at - UP_AT - 0.25) / 3.0, 0, 1)
	if lift.good then
		-- (it slows in the middle, then goes)
		return 1 - (up + 0.08 * math.sin(up * math.pi * 2))
	end
	-- (a third of the way up, and back down onto the spotters)
	return if up < 0.5 then 1 - 0.36 * smooth(up / 0.5) else 0.64 + 0.36 * smooth((up - 0.5) / 0.3)
end

type Screen = { gui: SurfaceGui, part: BasePart, body: { [string]: Frame }, bar: Frame, plates: { Frame }, words: { [string]: TextLabel }, lights: { Frame },
	shown: number }
local screens: { [BasePart]: Screen } = {}

local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local function add(part: Instance)
	if not part:IsA("BasePart") or screens[part] then
		return
	end
	-- (a TV that was streamed out and comes back brings its old screen with it: until 2026-12-29 one more was put on top each time)
	local old = part:FindFirstChild("Replay")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Replay"
	local face = part:GetAttribute("Face")
	gui.Face = if typeof(face) == "string" then (Enum.NormalId :: any)[face] else Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(800, 450)
	gui.LightInfluence = 0
	gui.Brightness = 1.1
	gui.MaxDistance = NEAR_STUDS + 20
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function frame(name: string, x: number, y: number, w: number, h: number, colour: Color3, parent: Instance?, round: number?): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = colour
		f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(round, 0)
			corner.Parent = f
		end
		f.Parent = parent or gui
		return f
	end
	-- the hall: a dark curtain with a light on it, the red platform
	local hall = frame("Hall", 400, 225, 800, 450, rgb(255, 255, 255))
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(rgb(26, 42, 96), rgb(8, 12, 30))
	shade.Rotation = 90
	shade.Parent = hall
	for k = 0, 9 do
		frame("Fold", 40 + k * 80, 170, 6, 340, rgb(16, 26, 62))
	end
	frame("Floor", 400, 398, 800, 104, rgb(150, 26, 32))
	frame("Edge", 400, 348, 800, 6, rgb(236, 236, 236))
	for _, behind in ipairs(gui:GetChildren()) do
		(behind :: Frame).ZIndex = -2 -- (a squat's bar, at 0, is between the hall and the lifter)
	end
	local plates: { Frame } = {}
	local body: { [string]: Frame } = {}
	body.Shadow = frame("Shadow", 400, 372, 190, 20, rgb(70, 10, 14), nil, 1)
	for _, name in ipairs({ "LeftThigh", "RightThigh", "LeftShin", "RightShin" }) do
		body[name] = frame(name, 400, 300, 34, 60, rgb(255, 255, 255), nil, 0.4)
	end
	for _, name in ipairs({ "LeftArm", "RightArm", "LeftFore", "RightFore" }) do
		body[name] = frame(name, 400, 300, 24, 60, rgb(255, 255, 255), nil, 0.4)
	end
	body.Neck = frame("Neck", 400, 200, 30, 26, rgb(255, 255, 255))
	body.Chest = frame("Chest", 400, 200, 96, 74, rgb(255, 255, 255), nil, 0.28)
	body.Belt = frame("Belt", 400, 200, 80, 18, rgb(20, 20, 22), nil, 0.2)
	body.Head = frame("Head", 400, 150, 48, 54, rgb(255, 255, 255), nil, 0.34)
	body.Hair = frame("Hair", 0, 0, 52, 20, rgb(40, 26, 20), nil, 0.4)
	local bar = frame("Bar", 400, 200, 620, 8, rgb(206, 208, 214), nil, 0.5)
	-- what is on the screen besides the lifter
	frame("Strip", 400, 418, 800, 64, rgb(12, 16, 34))
	frame("StripLine", 400, 386, 800, 4, rgb(255, 196, 60))
	local words: { [string]: TextLabel } = {}
	local function label(name: string, x: number, y: number, w: number, h: number, colour: Color3, align: Enum.TextXAlignment)
		local text = Instance.new("TextLabel")
		text.Name = name
		text.BackgroundTransparency = 1
		text.Position, text.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		text.FontFace, text.TextColor3, text.TextScaled, text.TextXAlignment = BOLD, colour, true, align
		text.Text = ""
		text.Parent = gui
		words[name] = text
	end
	label("Name", 22, 396, 400, 42, rgb(255, 255, 255), Enum.TextXAlignment.Left)
	label("Kilos", 470, 392, 308, 50, rgb(255, 196, 60), Enum.TextXAlignment.Right)
	label("Title", 18, 14, 300, 26, rgb(255, 255, 255), Enum.TextXAlignment.Left)
	words.Title.Text = "MEET REPLAY"
	local lights = {}
	for k = 1, 3 do
		lights[k] = frame("Light", 640 + k * 38, 32, 30, 30, rgb(46, 52, 78), nil, 1)
	end
	gui.Parent = part
	screens[part] = { gui = gui, part = part, body = body, bar = bar, plates = plates, words = words, lights = lights, shown = 0 }
	part.Destroying:Once(function()
		screens[part] = nil
	end)
end

-- A limb from (x0, y0) to (x1, y1).
local function limb(frame: Frame, x0: number, y0: number, x1: number, y1: number, wide: number)
	local dx, dy = x1 - x0, y1 - y0
	frame.Position = UDim2.fromOffset((x0 + x1) / 2, (y0 + y1) / 2)
	frame.Size = UDim2.fromOffset(wide, math.sqrt(dx * dx + dy * dy) + wide * 0.7)
	frame.Rotation = math.deg(math.atan2(dy, dx)) - 90
end

local function dress(screen: Screen, lift: Lift)
	for name, frame in pairs(screen.body) do
		if name ~= "Shadow" and name ~= "Belt" and name ~= "Hair" then
			frame.BackgroundColor3 = if name == "Chest" or string.find(name, "Thigh") then lift.singlet else lift.skin
		end
	end
	for _, plate in ipairs(screen.plates) do
		plate:Destroy()
	end
	table.clear(screen.plates)
	local side, x = (lift.kg - 25) / 2, 172
	for _, kind in ipairs(PLATES) do
		while side >= kind[1] :: number - 0.01 do
			side -= kind[1] :: number
			for _, s in ipairs({ -1, 1 }) do
				local plate = Instance.new("Frame")
				plate.AnchorPoint = Vector2.new(0.5, 0.5)
				plate.BorderSizePixel = 0
				plate.BackgroundColor3 = kind[2] :: Color3
				plate.Size = UDim2.fromOffset(16, 124 * (kind[3] :: number))
				plate.Position = UDim2.new(0.5, s * x, 0.5, 0)
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.25, 0)
				corner.Parent = plate
				plate.Parent = screen.bar
				table.insert(screen.plates, plate)
			end
			x += 18
		end
	end
	screen.words.Name.Text = lift.name
	screen.words.Kilos.Text = string.format("%s  %s KG", lift.lift, if lift.kg % 1 == 0 then tostring(lift.kg) else string.format("%.1f", lift.kg))
end

local function draw(screen: Screen, now: Now)
	local lift = LIFTS[now.index]
	if screen.shown ~= now.index then
		screen.shown = now.index
		dress(screen, lift)
	end
	local pull = lift.lift == "DEADLIFT"
	local depth = depthOf(lift, now.at)
	local b = screen.body
	local shake = if now.at > UP_AT and now.at < LIGHTS_AT - 0.6 then math.sin(now.at * 60) * 1.4 else 0
	local floor = 362
	-- seen from the front: the hips sink and the knees go out; pulling, the chest comes up with the bar
	local hips = floor - 118 + (if pull then 42 else 70) * depth
	local out = 34 + (if pull then 20 else 34) * depth
	local chest = hips - 62 + (if pull then 26 else 4) * depth
	local head = chest - 62
	local x = 400 + shake
	for side, s in pairs({ Left = -1, Right = 1 }) do
		local foot = x + s * 46
		local kneeY = (hips + floor) / 2 + 4
		limb(b[side .. "Thigh"], x + s * 22, hips, x + s * (22 + out), kneeY, 36)
		limb(b[side .. "Shin"], x + s * (22 + out), kneeY, foot, floor, 27)
		if pull then
			local grip = math.min(floor - 60, chest + 100)
			limb(b[side .. "Arm"], x + s * 52, chest - 22, x + s * 60, (chest + grip) / 2, 22)
			limb(b[side .. "Fore"], x + s * 60, (chest + grip) / 2, x + s * 62, grip, 18)
		else
			limb(b[side .. "Arm"], x + s * 50, chest - 20, x + s * 76, chest + 20, 22)
			limb(b[side .. "Fore"], x + s * 76, chest + 20, x + s * 82, chest - 30, 18)
		end
	end
	b.Chest.Position = UDim2.fromOffset(x, chest)
	b.Belt.Position = UDim2.fromOffset(x, chest + 42)
	b.Neck.Position = UDim2.fromOffset(x, chest - 40)
	b.Head.Position = UDim2.fromOffset(x, head)
	b.Hair.Position = UDim2.fromOffset(x, head - 22)
	screen.bar.Position = UDim2.fromOffset(x, if pull then math.min(floor - 60, chest + 100) else chest - 32)
	-- (over the hands on a pull, behind the head on a squat)
	screen.bar.ZIndex = if pull then 5 else 0
	for _, light in ipairs(screen.lights) do
		light.BackgroundColor3 = if now.at < LIGHTS_AT then rgb(46, 52, 78) elseif lift.good then rgb(255, 255, 255) else rgb(232, 36, 40)
	end
end

function MeetReplayTV.start()
	for _, part in ipairs(CollectionService:GetTagged(CoachRoomsConfig.ReplayTag)) do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal(CoachRoomsConfig.ReplayTag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(CoachRoomsConfig.ReplayTag):Connect(function(part)
		local screen = screens[part :: BasePart]
		screens[part :: BasePart] = nil
		if screen then
			screen.gui:Destroy()
		end
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 1 / 30 or next(screens) == nil then
			return
		end
		since = 0
		local camera = Workspace.CurrentCamera
		for part, screen in pairs(screens) do
			if camera and (camera.CFrame.Position - part.Position).Magnitude < NEAR_STUDS then
				draw(screen, MeetReplayTV.now())
			end
		end
	end)
end

return MeetReplayTV
