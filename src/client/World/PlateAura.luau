--!strict
--[[
	PlateAura
	Client / World

	What the air does round a plate design with an `aura` (PlateDesignConfig). "Frost", for DEEP FREEZE (user 2026-12-27: "you
	should add like a aura for the deep freeze, like a frozen air aura"):
		the pour      cold vapour rolling off both stacks of plates and sinking to the floor, thicker while the bar moves
		the floor     a low bank of it creeping outward under each stack, and ice growing over the floor there
		the rime      thin bright strands of frost curling up off the rims, snowflakes drifting down, glints on the ice
		the breath    every few seconds the plates let out a burst of all of it
		the sound     a quiet freezing hiss with ice ticking in it
	It hangs on the plates, outside the lifter's hands: it never lies over the lifter.

	The server tags the bar's model while such plates are on it (Training/StationVisuals, PlateDesignConfig.AuraAttribute); this
	draws it on every player's screen, wherever the bar is drawn (the client moves it with the lifter's hands).
	Pictures: art/scripts/make_frost_aura_01.py, make_queen_aura_01.py (strands, glint, flakes).

	PERFORMANCE: five emitters, one light without shadows and three unseen parts a side, about 70 pictures at a time; half of
	it past HALF studs, none past NEAR. Only bars with these plates on, and only while somebody is at them.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlateDesignConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("PlateDesignConfig"))
local Tools = require(script.Parent:WaitForChild("SceneTools"))

local PlateAura = {}

local V, UP = Vector3.new, Vector3.yAxis
local MIST, ROLL, FERN = "rbxassetid://133383456119199", "rbxassetid://77861552464190", "rbxassetid://95039734846986"
local STRANDS, GLINT, FLAKES = "rbxassetid://113734777376785", "rbxassetid://136440687367523", "rbxassetid://135052290070119"
local AIR = "rbxassetid://123584297503601"
local HALF, NEAR = 55, 95
local BREATH_SECONDS = 2.8
-- A second, at full: vapour, strands, flakes, glints, the bank on the floor.
local RATES = { pour = 17, strands = 9, flakes = 8, glints = 4, roll = 8 }
local FERN_SECONDS, FERN_SIZE = 3.5, 4.6
local ICE, DEEP, PALE = Color3.fromRGB(150, 215, 255), Color3.fromRGB(95, 165, 250), Color3.fromRGB(215, 240, 255)

type Side = { side: number, rim: Part, floor: Part, frost: Part, picture: Decal, light: PointLight, emitters: { [string]: ParticleEmitter } }
type Aura = {
	bar: Model, sides: { Side }, folder: Folder, sound: Sound, soundAt: Part,
	-- the plates as last looked at (each side's middle and width along the bar, and the biggest radius), and when
	stacks: { [number]: { middle: number, width: number, radius: number, part: BasePart } }, looked: number,
	floorY: number?, last: Vector3?, breath: number, grown: number, params: RaycastParams,
}
local auras: { [Instance]: Aura } = {}

local function keys(...: { number }): NumberSequence
	local points = {}
	for _, one in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(one[1], one[2]))
	end
	return NumberSequence.new(points)
end

-- One of the four pictures in a grid, the same one all its life.
local function grid(props: { [string]: any }): { [string]: any }
	props.FlipbookLayout, props.FlipbookMode = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Random
	props.FlipbookFramerate, props.FlipbookStartRandom, props.FlipbookBlendFrames = NumberRange.new(0), true, false
	return props
end

local function makeSide(folder: Folder, side: number): Side
	local rim = Tools.spot(folder, "Rim")
	local floor = Tools.spot(folder, "Floor", V(1.7, 0.2, 1.7))
	local frost = Tools.spot(folder, "Frost", V(0.2, 0.05, 0.2))
	local picture = Instance.new("Decal")
	picture.Face, picture.Texture, picture.Color3, picture.Transparency = Enum.NormalId.Top, FERN, PALE, 1
	picture.Parent = frost
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = ICE, 8, 0, false
	light.Parent = rim
	local emitters = {
		pour = Tools.emitter(rim, grid({ Texture = MIST, Color = ColorSequence.new(PALE, DEEP), LightEmission = 0.35, LightInfluence = 0,
			Size = keys({ 0, 0.7 }, { 0.4, 1.7 }, { 1, 2.5 }), Transparency = keys({ 0, 1 }, { 0.18, 0.25 }, { 0.6, 0.5 }, { 1, 1 }),
			Lifetime = NumberRange.new(1.2, 1.9), Speed = NumberRange.new(0.3, 1.0), SpreadAngle = Vector2.new(30, 30), EmissionDirection = Enum.NormalId.Bottom,
			Acceleration = V(0, -2.4, 0), Drag = 0.7, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35), ZOffset = 0.3 })),
		strands = Tools.emitter(rim, grid({ Texture = STRANDS, Color = ColorSequence.new(PALE, ICE), LightEmission = 0.75, LightInfluence = 0,
			Size = keys({ 0, 0.8 }, { 0.5, 1.7 }, { 1, 1.9 }), Transparency = keys({ 0, 1 }, { 0.25, 0.3 }, { 0.6, 0.45 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.7, 1.15), Speed = NumberRange.new(1.2, 2.2), SpreadAngle = Vector2.new(10, 10), EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(-12, 12), RotSpeed = NumberRange.new(-20, 20), ZOffset = -0.5 })),
		flakes = Tools.emitter(rim, grid({ Texture = FLAKES, Color = ColorSequence.new(Color3.new(1, 1, 1), ICE), LightEmission = 0.8, LightInfluence = 0,
			Size = keys({ 0, 0 }, { 0.15, 0.17 }, { 0.8, 0.14 }, { 1, 0 }), Transparency = keys({ 0, 0.05 }, { 0.8, 0.2 }, { 1, 1 }),
			Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(0.6, 1.6), SpreadAngle = Vector2.new(75, 75), EmissionDirection = Enum.NormalId.Top,
			Acceleration = V(0, -1.1, 0), Drag = 0.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), ZOffset = 0.5 })),
		glints = Tools.emitter(rim, { Texture = GLINT, Color = ColorSequence.new(Color3.new(1, 1, 1), ICE), LightEmission = 1, LightInfluence = 0,
			Size = keys({ 0, 0 }, { 0.3, 0.95 }, { 1, 0 }), Transparency = keys({ 0, 0 }, { 1, 0.2 }), Lifetime = NumberRange.new(0.3, 0.55),
			Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(-10, 10), ZOffset = 1 }),
		roll = Tools.emitter(floor, grid({ Texture = ROLL, Color = ColorSequence.new(PALE, DEEP), LightEmission = 0.3, LightInfluence = 0,
			Size = keys({ 0, 0.9 }, { 0.5, 2.3 }, { 1, 3.0 }), Transparency = keys({ 0, 1 }, { 0.2, 0.35 }, { 0.6, 0.55 }, { 1, 1 }),
			Lifetime = NumberRange.new(1.6, 2.5), Speed = NumberRange.new(1.0, 2.0), EmissionDirection = Enum.NormalId.Top, Drag = 1.1,
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			Rotation = NumberRange.new(-8, 8), RotSpeed = NumberRange.new(-10, 10) })),
	}
	return { side = side, rim = rim, floor = floor, frost = frost, picture = picture, light = light, emitters = emitters }
end

local function make(bar: Model): Aura
	local folder = Instance.new("Folder")
	folder.Name = "PlateAura"
	folder.Parent = Workspace.Terrain
	local soundAt = Tools.spot(folder, "Air")
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Looped, sound.Volume = AIR, true, 0
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 9, 60
	sound.Parent = soundAt
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { if bar.Parent and bar.Parent:IsA("Model") then bar.Parent else bar }
	return { bar = bar, sides = { makeSide(folder, -1), makeSide(folder, 1) }, folder = folder, sound = sound, soundAt = soundAt, stacks = {}, looked = 0,
		floorY = nil, last = nil, breath = 0, grown = 0, params = params }
end

-- Where the plates are on the bar now (the server changes them with the weight).
local function look(aura: Aura)
	table.clear(aura.stacks)
	local low: { [number]: number }, high: { [number]: number } = {}, {}
	for _, part in ipairs(aura.bar:GetChildren()) do
		local offset = part:GetAttribute("BarOffset")
		if part:IsA("BasePart") and typeof(offset) == "CFrame" and string.sub(part.Name, 1, 6) == "Plate_" then
			local side = if offset.X < 0 then -1 else 1
			low[side] = math.min(low[side] or math.huge, offset.X - part.Size.X / 2)
			high[side] = math.max(high[side] or -math.huge, offset.X + part.Size.X / 2)
			local radius = part.Size.Y / 2
			local stack = aura.stacks[side]
			if stack == nil or radius > stack.radius then
				aura.stacks[side] = { middle = 0, width = 0, radius = radius, part = part }
			end
		end
	end
	for side, stack in pairs(aura.stacks) do
		stack.middle, stack.width = (low[side] + high[side]) / 2, high[side] - low[side]
	end
end

-- The floor straight under a stack, past anybody standing there.
local function floorUnder(aura: Aura, from: Vector3): number?
	for _ = 1, 4 do
		local hit = Workspace:Raycast(from, V(0, -12, 0), aura.params)
		if hit == nil then
			return nil
		end
		local figure = hit.Instance:FindFirstAncestorOfClass("Model")
		if figure == nil or figure:FindFirstChildOfClass("Humanoid") == nil then
			return hit.Position.Y
		end
		aura.params:AddToFilter(figure)
	end
	return nil
end

local function rest(aura: Aura)
	for _, side in ipairs(aura.sides) do
		for _, emitter in pairs(side.emitters) do
			Tools.steady(emitter, 0)
		end
		side.light.Brightness = 0
	end
	aura.sound.Volume = 0
end

local function step(aura: Aura, now: number, dt: number)
	local shaft = aura.bar:FindFirstChild("Bar_Shaft")
	local camera = Workspace.CurrentCamera
	if shaft == nil or not shaft:IsA("BasePart") or camera == nil then
		rest(aura)
		return
	end
	local centre = shaft.CFrame
	local away = (camera.CFrame.Position - centre.Position).Magnitude
	if now - aura.looked > 0.3 then
		aura.looked = now
		look(aura)
		local stack = aura.stacks[1] or aura.stacks[-1]
		if stack and away < NEAR then
			aura.floorY = floorUnder(aura, (centre * CFrame.new(stack.middle, 0, 0)).Position)
		end
	end
	local moved = if aura.last then (centre.Position - aura.last).Magnitude / math.max(dt, 1 / 240) else 0
	aura.last = centre.Position
	local some = aura.stacks[1] or aura.stacks[-1]
	-- (a scene may take the bar out of sight for a moment: its cold goes with it)
	if away > NEAR or some == nil or some.part.LocalTransparencyModifier > 0.9 or moved > 60 then
		rest(aura)
		return
	end
	local share = if away > HALF then 0.5 else 1
	local flow = share * (1 + math.min(moved / 4, 1.2))
	aura.breath += dt
	local burst = aura.breath >= BREATH_SECONDS
	if burst then
		aura.breath -= BREATH_SECONDS
	end
	aura.grown = math.min(aura.grown + dt / FERN_SECONDS, 1)
	local grown = 1 - (1 - aura.grown) ^ 2
	local along = (centre.RightVector * V(1, 0, 1))
	along = if along.Magnitude > 0.1 then along.Unit else Vector3.xAxis
	for _, side in ipairs(aura.sides) do
		local stack = aura.stacks[side.side]
		if stack then
			local at = (centre * CFrame.new(stack.middle, 0, 0)).Position
			side.rim.Size = V(stack.width + 0.2, stack.radius * 1.5, stack.radius * 1.5)
			side.rim.CFrame = CFrame.fromMatrix(at, along, UP)
			Tools.steady(side.emitters.pour, RATES.pour * flow)
			Tools.steady(side.emitters.strands, RATES.strands * flow)
			Tools.steady(side.emitters.flakes, RATES.flakes * share)
			Tools.steady(side.emitters.glints, RATES.glints * share)
			side.light.Brightness = 0.9 + 0.35 * math.sin(now * 1.7 + side.side) + (if aura.breath < 0.5 then 0.9 * (1 - aura.breath * 2) else 0)
			local floorY = aura.floorY
			if floorY then
				side.floor.CFrame = CFrame.new(at.X, floorY + 0.25, at.Z)
				Tools.steady(side.emitters.roll, RATES.roll * share)
				side.frost.Size = V(FERN_SIZE * grown + 0.2, 0.05, FERN_SIZE * grown + 0.2)
				side.frost.CFrame = CFrame.fromMatrix(V(at.X, floorY + 0.012, at.Z), along * side.side, UP)
				side.picture.Transparency = 1 - 0.72 * grown
			end
			if burst then
				side.emitters.pour:Emit(math.ceil(7 * share))
				side.emitters.strands:Emit(math.ceil(4 * share))
				side.emitters.glints:Emit(math.ceil(3 * share))
				if floorY then
					side.emitters.roll:Emit(math.ceil(8 * share))
				end
			end
		end
	end
	aura.soundAt.CFrame = CFrame.new(centre.Position)
	if not aura.sound.IsPlaying then
		aura.sound:Play()
	end
	aura.sound.Volume = math.min(aura.sound.Volume + dt * 0.4, 0.45)
end

local running: RBXScriptConnection? = nil
local function run()
	if running then
		return
	end
	running = RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		for _, aura in pairs(auras) do
			step(aura, now, math.min(dt, 0.1))
		end
		if next(auras) == nil and running then
			running:Disconnect()
			running = nil
		end
	end)
end

local function add(bar: Instance)
	if auras[bar] == nil and bar:IsA("Model") and bar:IsDescendantOf(Workspace) then
		auras[bar] = make(bar)
		run()
	end
end

-- The cold already in the air thins out, and the ice on the floor melts, before it is all gone.
local function remove(bar: Instance)
	local aura = auras[bar]
	if aura == nil then
		return
	end
	auras[bar] = nil
	rest(aura)
	task.spawn(function()
		for i = 1, 25 do
			task.wait(0.1)
			for _, side in ipairs(aura.sides) do
				side.picture.Transparency = math.max(side.picture.Transparency, i / 25)
			end
		end
		aura.folder:Destroy()
	end)
end

function PlateAura.start()
	local tag = PlateDesignConfig.AuraAttribute
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, bar in ipairs(CollectionService:GetTagged(tag)) do
		add(bar)
	end
end

return PlateAura
