--!strict
--[[
	QueenPowers
	Client / World

	Brunhild's three powers, one for each dress (References/Brunhild Study.md, "Three power forms, one for each lift"; the user: "just
	make her character based off her different powers"). They rise WITH the weight, so they add no time to a lift, and they burst when
	she locks it out:
		squat     rose quartz blooms out of the floor round her as she stands up, and breaks into splinters at the top
		bench     curtains of northern lights unroll on the floor round the bench as she presses, and let go in a burst of snow
		deadlift  a whirl of big swan feathers climbs round her as the bar leaves the floor, and flies apart at the top
	If the weight goes back down they sink away again. Read from her own body (nothing is sent), so they work at a gym rack, at the
	warm-up and on a platform, for everybody near. LOOKS ONLY: no power makes a lift easier or changes a number.
	Never over the lifter (user on the aura): whatever stands between her and the camera stays low.
	Called every frame by QueenAura for each wearer near. Models: art/scripts/build_queen_powers_01.py; the lights: make_queen_veil_01.py;
	sounds: make_queen_sound.py (ElevenLabs).

	PERFORMANCE: made at a wearer's first heavy moment and used again: 7 crystals (360 triangles each), 11 feathers (188 each) or 3 beams,
	for about two seconds a lift; nothing at all between lifts.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DrumKit = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("DrumKit"))
local Tools = require(script.Parent:WaitForChild("SceneTools"))

local QueenPowers = {}

local V, UP = Vector3.new, Vector3.yAxis
local VEIL = "rbxassetid://137015027916207"
local SOUNDS: { [string]: string } = { Squat = "rbxassetid://100500668250156", Bench = "rbxassetid://110586135360175", Deadlift = "rbxassetid://86431516802699" }
local SPLINTERS, SNOW, FEATHERS = "rbxassetid://71873512080266", "rbxassetid://135052290070119", "rbxassetid://115610749584245" -- (GearModeFx's)

-- When a lift counts as down, by how high her hips (her hands on the bench) are, as a share of her full height; and where it is locked out.
local DOWN: { [string]: number } = { Squat = 0.74, Bench = 0.62, Deadlift = 0.84 }
local TOP, OUT_FOR, LONGEST = 0.95, 0.55, 9
-- degrees from the way she faces, how far out (shares of her ring), how tall, and when in the climb it comes up
local CRYSTALS = {
	{ 38, 1.02, 0.46, 0.00 }, { -38, 1.02, 0.42, 0.06 }, { 88, 1.14, 0.80, 0.14 }, { -88, 1.14, 0.88, 0.20 },
	{ 136, 1.12, 1.30, 0.30 }, { -136, 1.12, 1.18, 0.36 }, { 180, 1.32, 0.90, 0.44 },
}
local PLUMES = 11
local STANDS = 0.55 -- seconds it stands at the lockout before it bursts

type Crystal = { pieces: { DrumKit.Piece }, turn: number, tall: number, at: Vector3 }
type Plume = { pieces: { DrumKit.Piece }, from: number }
type Power = {
	mode: string, full: number, low: number, high: boolean, state: string, up: number, shown: number, since: number, out: number,
	folder: Folder, crystals: { Crystal }, plumes: { Plume }, veils: { { beam: Beam, a: Attachment, b: Attachment } }, spot: Part, burst: { [string]: ParticleEmitter },
	light: PointLight, sound: Sound, turn: number, seen: number,
}
local powers: { [BasePart]: Power } = {}

local function numbers(...: { number }): NumberSequence
	local points = {}
	for _, one in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(one[1], one[2]))
	end
	return NumberSequence.new(points)
end

local function prop(name: string, parent: Instance): { DrumKit.Piece }
	local props = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local found = props and props:FindFirstChild(name)
	if not (found and found:IsA("Model")) then
		return {}
	end
	local model = found:Clone()
	local pieces = DrumKit.pieces(model)
	for _, piece in ipairs(pieces) do
		piece.part.Anchored, piece.part.CanCollide, piece.part.CanQuery, piece.part.CanTouch, piece.part.CastShadow = true, false, false, false, false
		piece.part.Transparency = 1
	end
	model.Parent = parent
	return pieces
end

local function clear(pieces: { DrumKit.Piece }, share: number)
	for _, piece in ipairs(pieces) do
		piece.part.Transparency = 1 - share
	end
end

local function make(): Power
	local folder = Instance.new("Folder")
	folder.Name = "QueenPower"
	folder.Parent = Workspace.Terrain
	local spot = Tools.spot(folder, "QueenPowerAt")
	local grid = { FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random, FlipbookFramerate = NumberRange.new(0),
		FlipbookBlendFrames = false, FlipbookStartRandom = true, LightInfluence = 0, Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top }
	local function burst(props: { [string]: any }): ParticleEmitter
		for name, value in pairs(grid) do
			props[name] = value
		end
		return Tools.emitter(spot, props)
	end
	local light = Instance.new("PointLight")
	light.Brightness, light.Range, light.Shadows, light.Enabled = 0, 11, false, false
	light.Parent = spot
	local sound = Instance.new("Sound")
	sound.Volume, sound.RollOffMinDistance, sound.RollOffMaxDistance = 0.5, 12, 80
	sound.Parent = spot
	return {
		mode = "", full = 0, low = 1, high = false, state = "Wait", up = 0, shown = 0, since = 0, out = 0, folder = folder, crystals = {}, plumes = {}, veils = {}, spot = spot,
		burst = {
			Squat = burst({ Texture = SPLINTERS, LightEmission = 0.35, Brightness = 1.6, Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(7, 14), SpreadAngle = Vector2.new(38, 38),
				Acceleration = V(0, -20, 0), Drag = 1.4, RotSpeed = NumberRange.new(-320, 320), Size = numbers({ 0, 0.55 }, { 0.7, 0.45 }, { 1, 0 }) }),
			Bench = burst({ Texture = SNOW, LightEmission = 0.5, Brightness = 1.6, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(50, 50),
				Acceleration = V(0, -3, 0), Drag = 1.6, RotSpeed = NumberRange.new(-60, 60), Size = numbers({ 0, 0.2 }, { 0.2, 0.5 }, { 1, 0.1 }) }),
			Deadlift = burst({ Texture = FEATHERS, LightEmission = 0.1, Brightness = 1.4, Lifetime = NumberRange.new(1.0, 1.8), Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(60, 60),
				Acceleration = V(0, -4, 0), Drag = 2.4, RotSpeed = NumberRange.new(-120, 120), Size = numbers({ 0, 0.4 }, { 0.2, 0.8 }, { 1, 0.5 }), Transparency = numbers({ 0, 0 }, { 0.8, 0 }, { 1, 1 }) }),
		},
		light = light, sound = sound, turn = 0, seen = os.clock(),
	}
end

local COLOURS: { [string]: Color3 } = { Squat = Color3.fromRGB(255, 120, 186), Bench = Color3.fromRGB(96, 255, 200), Deadlift = Color3.fromRGB(255, 206, 130) }

-- What the dress she has on needs, made once.
local function ready(power: Power, mode: string)
	if mode == "Squat" and #power.crystals == 0 then
		for i, one in ipairs(CRYSTALS) do
			local pieces = prop("QueenBloom", power.folder)
			for _, piece in ipairs(pieces) do
				piece.part.Color = Color3.fromRGB(255, 150, 200) -- (her aura's light washed them white)
			end
			power.crystals[i] = { pieces = pieces, turn = i * 1.9, tall = one[3], at = Vector3.zero }
		end
	elseif mode == "Deadlift" and #power.plumes == 0 then
		for i = 1, PLUMES do
			local pieces = prop("QueenPlume", power.folder)
			for _, piece in ipairs(pieces) do
				piece.part.Color = Color3.fromRGB(255, 238, 222)
			end
			power.plumes[i] = { pieces = pieces, from = i * 2.399 }
		end
	elseif mode == "Bench" and #power.veils == 0 then
		for i = 1, 3 do
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Parent, b.Parent = power.spot, power.spot
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = a, b
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = VEIL, Enum.TextureMode.Stretch, 1, 0.10 + 0.05 * i
			beam.Segments, beam.FaceCamera = 18, false
			beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.7, 0, 2.2
			beam.Enabled = false
			beam.Parent = power.spot
			power.veils[i] = { beam = beam, a = a, b = b }
		end
	end
end

local function hide(power: Power)
	for _, one in ipairs(power.crystals) do
		clear(one.pieces, 0)
	end
	for _, one in ipairs(power.plumes) do
		clear(one.pieces, 0)
	end
	for _, one in ipairs(power.veils) do
		one.beam.Enabled = false
	end
	power.light.Enabled = false
	power.state, power.up, power.shown, power.out = "Wait", 0, 0, 0
end

-- How much of the full height something may have in the direction `way`: all of it behind her, little of it toward the camera.
local function room(floor: Vector3, way: Vector3): number
	local camera = Workspace.CurrentCamera
	local eye = if camera then (camera.CFrame.Position - floor) * V(1, 0, 1) else Vector3.zero
	if eye.Magnitude < 0.1 then
		return 1
	end
	return 1 - 0.68 * math.clamp((eye.Unit:Dot(way) - 0.35) / 0.35, 0, 1)
end

local function turned(way: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(degrees), 0) * way
end

local function crystals(power: Power, floor: Vector3, facing: Vector3, r: number, broke: number)
	for i, one in ipairs(power.crystals) do
		local how = CRYSTALS[i]
		local way = turned(facing, how[1])
		local grown = Tools.spring(how[4], how[4] + 0.42, power.shown) * room(floor, way)
		local s = math.max(0.02, one.tall * grown * r / 2.9)
		local foot = floor + way * r * how[2] - UP * 0.12 * s
		-- (leaning away from her a little)
		local lean = CFrame.lookAlong(foot, way) * CFrame.Angles(math.rad(-13), 0, 0) * CFrame.Angles(0, one.turn, 0)
		one.at = foot + UP * 1.2 * s
		DrumKit.scaled(one.pieces, lean, V(s, s, s) * (1 + 0.10 * broke))
		clear(one.pieces, if grown < 0.03 then 0 else 1 - broke)
	end
end

local function plumes(power: Power, floor: Vector3, r: number, tall: number, dt: number, broke: number)
	power.turn += dt * (3.2 + 4.6 * power.shown)
	for i, one in ipairs(power.plumes) do
		local late = (i - 1) / PLUMES
		local up = math.clamp(power.shown * 1.45 - late * 0.45, 0, 1)
		local a = one.from + power.turn * (1 + 0.06 * (i % 3))
		local way = V(math.cos(a), 0, math.sin(a))
		-- (each climbs to its own height, from her knees to over her head; small where it passes before the camera)
		local high = 0.6 + tall * 1.12 * up * (0.22 + 0.78 * ((i * 5) % PLUMES) / (PLUMES - 1))
		local near = room(floor, way)
		local out = r * (1.26 + 0.18 * math.sin(i * 1.7)) * (1 + 0.55 * broke)
		local along = V(-math.sin(a), 0.55, math.cos(a)).Unit
		local s = (1.25 + 0.25 * math.sin(i * 2.9)) * r / 2.9 * Tools.ease(0, 0.18, up) * near
		-- (its tip goes first, its flat side to her)
		DrumKit.scaled(one.pieces, CFrame.lookAt(floor + way * out + UP * high, floor + UP * high, along) * CFrame.Angles(0, 0, math.sin(power.turn * 1.3 + i) * 0.25), V(s, s, s))
		local seen = Tools.ease(0.02, 0.16, up) * (1 - broke)
		clear(one.pieces, seen)
	end
end

local function veils(power: Power, floor: Vector3, headward: Vector3, r: number, broke: number)
	local now = os.clock()
	for i, one in ipairs(power.veils) do
		-- three arcs that lap over each other: her left, behind her head, her right; the foot end stays open
		local from, to = -148 + (i - 1) * 96, -148 + (i - 1) * 96 + 104
		local R = r * (1.42 + 0.07 * i) + 0.12 * math.sin(now * 1.3 + i * 2)
		local a, b = turned(headward, from), turned(headward, to)
		local tall = (4.1 * Tools.ease(0, 0.9, power.shown) + 0.5 * broke) * room(floor, turned(headward, (from + to) / 2)) * r / 2.9
		local pull = 4 / 3 * math.tan(math.rad(to - from) / 4) * R
		local sway = 0.35 * math.sin(now * 1.7 + i)
		-- (a beam's width lies along its ends' Y... and runs along their X)
		local ta, tb = turned(a, 90), turned(b, 90)
		one.a.WorldCFrame = CFrame.fromMatrix(floor + a * R + UP * tall / 2, ta, UP, ta:Cross(UP))
		one.b.WorldCFrame = CFrame.fromMatrix(floor + b * R + UP * tall / 2, tb, UP, tb:Cross(UP))
		one.beam.CurveSize0, one.beam.CurveSize1 = pull + sway, pull - sway
		one.beam.Width0, one.beam.Width1 = tall, tall
		local clearly = 1 - Tools.ease(0.02, 0.35, power.shown) * (1 - broke)
		one.beam.Transparency = numbers({ 0, 1 }, { 0.14, clearly }, { 0.86, clearly }, { 1, 1 })
		one.beam.Enabled = clearly < 0.98
	end
end

local function flash(power: Power, mode: string, floor: Vector3, r: number)
	local burst = power.burst[mode]
	if mode == "Squat" then
		-- (each crystal breaks where it stands)
		for _, one in ipairs(power.crystals) do
			power.spot.Size, power.spot.CFrame = V(0.8, 1.4, 0.8), CFrame.new(one.at)
			burst:Emit(9)
		end
	else
		power.spot.Size, power.spot.CFrame = V(r * 2.1, 0.4, r * 2.1), CFrame.new(floor + UP * (if mode == "Bench" then 0.4 else 2.4))
		burst:Emit(if mode == "Bench" then 44 else 26)
	end
	power.spot.Size, power.spot.CFrame = V(0.2, 0.2, 0.2), CFrame.new(floor + UP * 2)
end

--[[
	One wearer, one frame. `mode`: the lift her dress is for ("" = none). `upright` 0..1. Returns true at the moment she locks it out.
]]
function QueenPowers.step(figure: Model, hips: BasePart, mode: string, floor: Vector3, upright: number, r: number, dt: number): boolean
	local power = powers[hips]
	if DOWN[mode] == nil then
		if power and power.mode ~= "" then
			hide(power)
			power.mode = ""
		end
		return false
	end
	if power == nil then
		power = make()
		powers[hips] = power
	end
	power.seen = os.clock()
	if power.mode ~= mode then
		hide(power)
		power.mode, power.full, power.low, power.high = mode, 0, 1, false
		ready(power, mode)
	end
	-- how far up the weight is
	local high = hips.Position.Y - floor.Y
	if mode == "Bench" then
		local hand, chest = figure:FindFirstChild("RightHand"), figure:FindFirstChild("UpperTorso")
		if upright > 0.4 or not (hand and chest and hand:IsA("BasePart") and chest:IsA("BasePart")) then
			if power.state ~= "Wait" then
				hide(power)
			end
			power.full, power.high = 0, false
			return false
		end
		high = hand.Position.Y - chest.Position.Y
	end
	power.full = math.max(power.full, high, 0.5)
	-- (her hips' height as she stands, from her own joints: she may have been set down at the rack from higher up)
	local root = figure:FindFirstChild("HumanoidRootPart")
	local one = root and (root:FindFirstChild("RootRigAttachment") or root:FindFirstChild("RootAttachment"))
	local two = hips:FindFirstChild("RootRigAttachment") or hips:FindFirstChild("RootAttachment")
	if mode ~= "Bench" and root and root:IsA("BasePart") and one and two and one:IsA("Attachment") and two:IsA("Attachment") then
		power.full = math.max(root.Position.Y + one.Position.Y - two.Position.Y - floor.Y, 0.5)
	end
	local share = high / power.full
	local locked = false
	-- (a scene of hers is no lift: standing up with her stone does not call it; one that is already out finishes)
	if figure:GetAttribute("ActedMove") ~= nil and (power.state == "Wait" or power.state == "Down") then
		power.state, power.high = "Wait", false
		return false
	end
	if power.state == "Wait" then
		-- (a squat and a bench come down first; a deadlift starts there)
		power.high = power.high or share > 0.92
		if share < DOWN[mode] and power.high then
			power.state, power.low, power.since = "Down", share, os.clock()
		end
	elseif power.state == "Down" then
		power.low = math.min(power.low, share)
		if share > power.low + 0.035 then
			power.state, power.since, power.up, power.shown = "Rise", os.clock(), 0, 0
			power.sound.SoundId = SOUNDS[mode]
			power.sound.PlaybackSpeed = 0.97 + 0.06 * math.random()
			power.sound:Play()
			power.light.Color, power.light.Enabled = COLOURS[mode], true
		end
	elseif power.state == "Rise" then
		local up = math.clamp((share - power.low) / (TOP - power.low), 0, 1)
		power.up = up
		-- (never faster than the eye can follow, and a weight that goes back down takes it down too)
		local most = dt * (if up > power.shown then 2.6 else 1.6)
		power.shown += math.clamp(up - power.shown, -most, most)
		if up >= 1 and power.shown > 0.94 then
			power.state, power.out = "Out", -STANDS / OUT_FOR
			locked = true
		elseif (power.shown <= 0 and os.clock() - power.since > 0.3) or os.clock() - power.since > LONGEST then
			hide(power)
			return false
		end
	elseif power.state == "Out" then
		-- (it stands with her a moment at the top, then bursts)
		local before = power.out
		power.out += dt / OUT_FOR
		if before < 0 and power.out >= 0 then
			flash(power, mode, floor, r)
		end
		if power.out >= 1 then
			hide(power)
			return false
		end
	end
	if power.state == "Rise" or power.state == "Out" then
		local broke = if power.state == "Out" then Tools.ease(0, 1, math.max(power.out, 0)) else 0
		local look = hips.CFrame.LookVector * V(1, 0, 1)
		power.spot.CFrame = CFrame.new(floor + UP * 2)
		power.light.Brightness = 2.2 * power.shown * (1 - broke)
		if mode == "Squat" then
			-- (broken at once: the splinters take their place)
			crystals(power, floor, if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis, r, math.min(1, broke * 3))
		elseif mode == "Deadlift" then
			plumes(power, floor, r, power.full * 1.9, dt, broke)
		else
			local head = figure:FindFirstChild("Head")
			local way = if head and head:IsA("BasePart") then (head.Position - hips.Position) * V(1, 0, 1) else look
			veils(power, floor + (if way.Magnitude > 0.1 then way.Unit * r * 0.45 else Vector3.zero), if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis, r, broke)
		end
	end
	return locked
end

-- Everything a power shows and sounds, fetched once as soon as a wearer is near (the first squat showed no crystals, Studio 2026-12-26).
local warmed = false
function QueenPowers.warm()
	if warmed then
		return
	end
	warmed = true
	task.spawn(function()
		local props = ReplicatedStorage:WaitForChild("SetSceneProps", 60)
		local all: { any } = { VEIL }
		for _, name in ipairs({ "QueenBloom", "QueenPlume" }) do
			table.insert(all, if props then props:WaitForChild(name, 60) else nil)
		end
		for _, id in pairs(SOUNDS) do
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(all, sound)
		end
		ContentProvider:PreloadAsync(all)
	end)
end

-- Out of sight (`now`), or gone. The dress she has just changed out of keeps an aura of its own for a moment, which must not stop the
-- power of the one she wears: so without `now` it only stops when nothing has kept it going for a while.
function QueenPowers.rest(hips: BasePart, now: boolean?)
	local power = powers[hips]
	if power and power.mode ~= "" and (now or os.clock() - power.seen > 0.5) then
		hide(power)
		power.mode = ""
	end
end

function QueenPowers.tidy()
	for hips, power in pairs(powers) do
		if not hips:IsDescendantOf(Workspace) or os.clock() - power.seen > 60 then
			power.folder:Destroy()
			powers[hips] = nil
		end
	end
end

return QueenPowers
