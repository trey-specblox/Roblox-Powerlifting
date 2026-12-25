--!strict
--[[
	WukongKit
	Client / Meet

	What the scenes of the Cloud King set share (References/Sun Wukong Study.md; the set of Sun Wukong (Goku)): WukongWalk,
	WukongMoves, WukongFail, WukongLeaves.

		move      the posed lifter carried anywhere, turned any way (on the cloud, through the air)
		arms      both arms through a list of places at times
		ride      standing on the cloud as on a board
		snap      the cloud teleport: a curl of cloud shuts round them and is gone, or opens and they are there
		aura      drawn flames as tall as you like, white inside and coloured only at the rim
		floor     slabs of the real floor that break loose and hang in the air; rocks the same
		giant     the golden king behind them, his arms moved like theirs

	PERFORMANCE: all of it exists only while one lifter's scene plays, on the screens of players near. The biggest picture (the
	end of the power-up) is about 45,000 triangles for three seconds.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local rgb = Color3.fromRGB
local rad = math.rad

local WukongKit = {}

-- (ElevenLabs, art/scripts/make_wukong_sound.py; ids in art/ui/wukong/wukong_uploads.json)
WukongKit.Snap = "rbxassetid://115579982712899" :: string

export type Set = (at: CFrame, scale: Vector3, share: number) -> ()

-- One of the set's models, put anywhere at any size: `set(at, scale, share)`; share 0 = out of sight.
function WukongKit.thing(context: any, name: string): (Set, { DrumKit.Piece })
	local model: Model? = context.prop(name, 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	Tools.see(model, 0)
	local seen = 0
	return function(at, scale, share)
		if share > 0.005 then
			DrumKit.scaled(pieces, at, scale)
		end
		if share ~= seen then
			seen = share
			Tools.see(model, share)
		end
	end, pieces
end

-- ---------------------------------------------------------------- the body

-- The whole posed body as if `base` (the floor under it) were `goal`. After everything else is posed.
function WukongKit.move(body: any, base: CFrame, goal: CFrame)
	local joint = body.joints.Root
	local frame = body.root.CFrame * (joint.Attachment0 :: Attachment).CFrame
	joint.Transform = frame:Inverse() * goal * base:Inverse() * frame * joint.Transform
end

-- The value at `t` of a list { { second, value, value... }, ... }: slow out of each and into the next.
local function between(list: { { any } }, t: number, which: number): Vector3
	local last = list[1]
	for _, one in ipairs(list) do
		if t < one[1] then
			local u = ease(last[1], one[1], t)
			return (last[which] :: Vector3):Lerp(one[which] :: Vector3, u)
		end
		last = one
	end
	return last[which] :: Vector3
end
WukongKit.between = between

--[[
	An arm by a list { { second, where, fingers }, ... } in the chest's own space, mirrored for the left: `where` = out from
	the shoulder, up, back (studs at size 1); `fingers` the way the hand (or the fist) points.
]]
function WukongKit.arm(body: any, side: string, list: { { any } }, t: number, shiver: number?)
	local k: number = body.tall
	local out = if side == "Right" then 1 else -1
	local chest: CFrame = body:chest()
	local p, f = between(list, t, 2), between(list, t, 3)
	if f.Magnitude < 0.05 then
		f = V(0, -1, 0)
	end
	f = f.Unit
	local s = (shiver or 0) * math.sin(t * 71 + out)
	local spot = chest * V(out * (body.shoulderOut + p.X * k), (p.Y + s) * k, p.Z * k)
	local flat = math.abs(f.X)
	body:hand(side, spot, chest:VectorToWorldSpace(V(out, -0.35, 0.45)), chest:VectorToWorldSpace(V(out * f.X, f.Y, f.Z)),
		chest:VectorToWorldSpace(V(-out * (1.05 - flat), 0, -flat)).Unit, 1)
end

-- Places an arm often goes to.
WukongKit.HANG = V(0.42, -1.72, -0.30)
WukongKit.WAIST = V(0.34, -1.02, -0.62) -- (a fist at the waist, elbow back)
WukongKit.DOWN = V(0.05, -1, -0.12)
WukongKit.AHEAD = V(0, -0.1, -1)

-- Standing on the cloud side on, knees soft, arms out for balance; `wave` 0..1: the right hand up, waving.
function WukongKit.ride(body: any, base: CFrame, t: number, wave: number, tilt: number)
	local k: number = body.tall
	body:hips(V(0, (-0.46 + 0.06 * math.sin(t * 7)) * k, 0), 10, 24, tilt)
	body:spine(V(-4, 6, -0.6 * tilt), V(4, -22, 0))
	body:foot("Left", base * V(-0.40 * k, 0, -1.05 * k), 0, 28, 0)
	body:foot("Right", base * V(0.40 * k, 0, 0.95 * k), 0, -42, 0)
	local w = 0.16 * math.sin(t * 6.1)
	WukongKit.arm(body, "Left", { { 0, V(0.95, 0.15 + w, -0.85), V(0.75, 0.1, -0.6) } }, t)
	local swing = 0.30 * math.sin(t * 13)
	WukongKit.arm(body, "Right", { { 0, V(1.15, -0.25 - w, 0.55):Lerp(V(0.45 + swing, 2.05, -0.35), wave), V(0.85, -0.2, 0.4):Lerp(V(swing, 1, -0.05), wave) } }, t)
end

-- ---------------------------------------------------------------- the cloud teleport

local function wisps(at: Vector3, size: number, count: number)
	local spot = Instance.new("Attachment")
	spot.Name, spot.WorldPosition, spot.Parent = "CloudWisps", at, Workspace.Terrain
	local e = Tools.emitter(spot, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(255, 255, 255), rgb(224, 232, 240)), LightInfluence = 0.5,
		LightEmission = 0.15, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.30), NumberSequenceKeypoint.new(1, size * 0.62) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(size * 1.2, size * 2.2), Drag = 5, SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-80, 80) })
	e:Emit(count)
	Debris:AddItem(spot, 1.5)
end
WukongKit.wisps = wisps

--[[
	The curl of cloud over whoever stands on `floor`: `opens` false = it claps shut to nothing, true = it bursts open.
	`big` 1 = a person; `loud` 0 = no sound. Runs by itself for a third of a second.
]]
function WukongKit.snap(floor: CFrame, k: number, opens: boolean, loud: number?, big: number?)
	local size = k * (big or 1)
	local middle = floor.Position + UP * 3 * k
	local from = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local shape = from and from:FindFirstChild("CloudCurl")
	if shape and shape:IsA("Model") then
		local halves = {}
		for i = 1, 2 do
			local copy = shape:Clone()
			halves[i] = { model = copy, pieces = DrumKit.pieces(copy) }
			copy.Parent = Workspace
		end
		local began = os.clock()
		local running: RBXScriptConnection
		running = RunService.PreRender:Connect(function()
			local a = os.clock() - began
			if a > 0.34 then
				running:Disconnect()
				for _, half in ipairs(halves) do
					half.model:Destroy()
				end
				return
			end
			-- shut: there at once, a squeeze, then sucked in to a point. open: out of a point, and thin air
			local s, share
			if opens then
				s, share = mix(0.35, 1.30, 1 - (1 - a / 0.34) ^ 3), 1 - ease(0.10, 0.34, a)
			else
				s, share = if a < 0.13 then mix(1.18, 0.98, a / 0.13) else mix(0.98, 0.08, ((a - 0.13) / 0.21) ^ 2), 1
			end
			local lift = middle - UP * 3.0 * size * s * 0.98
			for i, half in ipairs(halves) do
				DrumKit.scaled(half.pieces, CFrame.new(lift) * floor.Rotation * CFrame.Angles(0, (i - 1) * math.pi + (if opens then a * 3 else -a * 6), 0), V(1, 0.98, 1) * size * s)
				Tools.see(half.model, share)
			end
		end)
	end
	wisps(middle, 5 * size, if opens then 16 else 9)
	if WukongKit.Snap ~= "" and (loud or 0.7) > 0 then
		local spot = Instance.new("Attachment")
		spot.Name, spot.WorldPosition, spot.Parent = "CloudSnap", middle, Workspace.Terrain
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = WukongKit.Snap, loud or 0.7, 0.94 + 0.14 * math.random()
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 12, 90
		sound.Parent = spot
		sound:Play()
		Debris:AddItem(spot, 3)
	end
end

-- ---------------------------------------------------------------- what comes off him

-- (over the models' own yellow: gold, not lemon)
local WARM = rgb(255, 222, 165)

--[[
	The aura: `set(foot, wide, tall, share, t)`. Three rings of drawn flame that each grow, thin out and start again, so the
	fire always climbs; the inner one white.
]]
function WukongKit.aura(context: any): (CFrame, number, number, number, number) -> ()
	local layers = {}
	for i, name in ipairs({ "KingAura", "KingAura", "KingAura" }) do
		local model: Model? = context.prop(name, 1)
		local outer, inner = {}, {}
		for _, piece in ipairs(if model then DrumKit.pieces(model) else {}) do
			piece.part.Color = WARM
			table.insert(if string.find(piece.part.Name, "Inner", 1, true) then inner else outer, piece)
		end
		layers[i] = { model = model, outer = outer, inner = inner, turn = i * 2.1, life = -1 }
		Tools.see(model, 0)
	end
	local gone = true
	return function(foot, wide, tall, share, t)
		if share <= 0.01 then
			if not gone then
				gone = true
				for _, layer in ipairs(layers) do
					Tools.see(layer.model, 0)
				end
			end
			return
		end
		gone = false
		-- (its middle a little beyond them as this screen sees it: the fire stands round and behind, never over them)
		local camera = Workspace.CurrentCamera
		local off = if camera then foot.Position - camera.CFrame.Position else Vector3.zero
		off = V(off.X, 0, off.Z)
		foot += (if off.Magnitude > 0.1 then off.Unit else Vector3.zero) * 2.3 * wide
		for i, layer in ipairs(layers) do
			local x = t / 0.62 + i / 3
			local life, u = math.floor(x), x % 1
			if life ~= layer.life then
				layer.life, layer.turn = life, layer.turn + 1.3 + math.random() * 2
			end
			local there = math.sin(math.pi * u) ^ 0.7 * share
			local at = foot * CFrame.Angles(0, layer.turn + u * 0.5, 0)
			local w = wide * mix(1.06, 0.88, u)
			DrumKit.scaled(layer.outer, at, V(w, tall * mix(0.62, 1.22, u), w))
			DrumKit.scaled(layer.inner, at, V(w, tall * mix(0.58, 1.15, u), w))
			for _, piece in ipairs(layer.outer) do
				piece.part.LocalTransparencyModifier = 1 - 0.70 * there
			end
			-- (only one white heart, and thin: he has to be seen through it)
			for _, piece in ipairs(layer.inner) do
				piece.part.LocalTransparencyModifier = if i == 1 then 1 - 0.55 * there else 1
			end
		end
	end
end

local BOLT = "rbxassetid://117973839154526"
-- Jade lightning over the body: `set(share)`, 0..1.
function WukongKit.bolts(folder: Instance, figure: Model): (number) -> ()
	local made: { ParticleEmitter } = {}
	for _, name in ipairs({ "UpperTorso", "LowerTorso", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "Head" }) do
		local part = figure:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local at = Tools.spot(folder, "Bolt" .. name, part.Size * 1.25)
			at.Anchored, at.Massless = false, true
			at.CFrame = part.CFrame
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.Parent = part, at, at
			local size = math.clamp(part.Size.Y * 1.1, 1.2, 3)
			table.insert(made, Tools.emitter(at, { Texture = BOLT, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
				FlipbookFramerate = NumberRange.new(16), FlipbookStartRandom = true, LightEmission = 0, LightInfluence = 0, Brightness = 1.8, Size = NumberSequence.new(size, size * 1.15),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.1), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.14, 0.26), Speed = NumberRange.new(0), Rotation = NumberRange.new(-90, 90), LockedToPart = true, ZOffset = 1.2 }))
		end
	end
	local owed, last = 0, os.clock()
	return function(share: number)
		local now = os.clock()
		owed += math.min(now - last, 0.1) * share * 24
		last = now
		while owed >= 1 and #made > 0 do
			owed -= 1
			made[math.random(#made)]:Emit(1)
		end
	end
end

-- The white mane on the lifter's head in place of their own hair: `set(up, t)`: 0 their own, 1 standing straight up. (A lifter
-- who wears The White Mane has it hidden the same way, and this one shown, so that it can lie down and stand up.)
function WukongKit.mane(context: any): ((number, number) -> (), () -> ())
	local figure: Model = context.figure
	local head = figure:FindFirstChild("Head") :: BasePart?
	local model: Model? = context.prop("MonkeyFire", 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	Tools.see(model, 0)
	local hair: { [BasePart]: number } = {}
	for _, d in ipairs(figure:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Head" then
			local worn = d:FindFirstAncestorWhichIsA("Accessory")
			local kind = if worn then worn.AccessoryType else nil
			if string.find(d.Name, "MonkeyFire", 1, true) or kind == Enum.AccessoryType.Hair or kind == Enum.AccessoryType.Hat or (worn == nil and string.find(d.Name, "Hair", 1, true) ~= nil) then
				hair[d] = d.LocalTransparencyModifier
			end
		end
	end
	local on = false
	local function give()
		if on then
			on = false
			for part, was in pairs(hair) do
				part.LocalTransparencyModifier = was
			end
			Tools.see(model, 0)
		end
	end
	return function(up: number, t: number)
		if head == nil or up <= 0.02 or #pieces == 0 then
			give()
			return
		end
		if not on then
			on = true
			Tools.see(model, 1)
		end
		for part in pairs(hair) do
			part.LocalTransparencyModifier = 1
		end
		local big = (head :: BasePart).Size.Y / 1.35 * 1.10
		local wave = 1 + 0.06 * math.sin(t * 19) + 0.04 * math.sin(t * 31)
		-- (lying down it is lower from the circlet up; the brow stays free)
		local tall = mix(0.62, wave, up)
		DrumKit.scaled(pieces, (head :: BasePart).CFrame * CFrame.new(0, 0.55 * big * (1 - tall), 0) * CFrame.Angles(0, math.pi, 0), V(big, big * tall, big))
	end, give
end

--[[
	A shock ring low over the floor: `set(foot, far, share)`: `far` studs from the middle. Its height stays a hand's.
]]
function WukongKit.wave(context: any): (Vector3, number, number) -> ()
	local set, pieces = WukongKit.thing(context, "KingRing")
	for _, piece in ipairs(pieces) do
		piece.part.Color = WARM
	end
	local k: number = context.size
	return function(foot, far, share)
		set(CFrame.new(foot), V(far, 2.6 * k, far), 0.55 * share)
	end
end

-- ---------------------------------------------------------------- the floor

local ignoreNothing = RaycastParams.new()

--[[
	The floor under `base` breaks: `set(t, crack, rise)`: crack 0..1 how far it has come loose, rise(i, far) = how high slab i
	hangs (its middle `far` studs from his feet). The slabs take the colour of a dark floor they come out of.
]]
function WukongKit.slabs(context: any): (number, number, (number, number) -> number) -> ()
	local base: CFrame, k: number = context.base, context.size
	local model: Model? = context.prop("FloorSlabs", 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	Tools.see(model, 0)
	ignoreNothing.FilterType, ignoreNothing.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { context.figure, context.folder }
	local hit = Workspace:Raycast(base.Position + UP * 1.5, -UP * 4, ignoreNothing)
	-- (a floor with a picture on it is painted near white underneath: never lighter than broken rubber)
	local dark = rgb(72, 70, 74)
	for _, piece in ipairs(pieces) do
		if hit and hit.Instance:IsA("BasePart") then
			local colour = hit.Instance.Color
			piece.part.Color = if colour.R + colour.G + colour.B < 1.2 then colour:Lerp(dark, 0.35) else dark
		else
			piece.part.Color = dark
		end
	end
	local shown = false
	return function(t, crack, rise)
		if crack <= 0.01 then
			if shown then
				shown = false
				Tools.see(model, 0)
			end
			return
		end
		if not shown then
			shown = true
			Tools.see(model, 1)
		end
		for i, piece in ipairs(pieces) do
			local at = piece.at.Position * k
			local high = rise(i, V(at.X, 0, at.Z).Magnitude)
			local loose = clamp01(high / (0.8 * k))
			-- (hanging, they drift outwards, and those before him to the sides and low: his legs stay in the picture)
			local free = ease(0.3 * k, 1.6 * k, high)
			if at.Z < -0.3 * k then
				high *= mix(1, 0.4, free)
				at += V((if at.X >= 0 then 2.6 else -2.6) * k * free, 0, 0)
			end
			at *= mix(1, 1.45, free)
			local turn = CFrame.Angles(0.16 * loose * math.sin(t * 1.3 + i * 2), 0.12 * loose * math.sin(t * 0.8 + i), 0.16 * loose * math.cos(t * 1.1 + i * 3))
			piece.part.Size = piece.size * k * mix(1, 0.8, free)
			piece.part.CFrame = base * CFrame.new(at + UP * (high + 0.02 + 0.10 * k * loose * math.sin(t * 2.2 + i))) * turn * piece.at.Rotation
		end
	end
end

-- Rocks: `set(i, at, size, share)` for each of ten.
function WukongKit.rocks(context: any): ((number, CFrame, number, number) -> (), number)
	local model: Model? = context.prop("MountainRocks", 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	Tools.see(model, 0)
	return function(i, at, size, share)
		local piece = pieces[i]
		if piece then
			piece.part.LocalTransparencyModifier = 1 - share
			if share > 0 then
				piece.part.Size = piece.size * size
				piece.part.CFrame = at
			end
		end
	end, #pieces
end

-- ---------------------------------------------------------------- the giant

-- (the model arrives looking backwards)
local ABOUT = CFrame.Angles(0, math.pi, 0)
local SHOULDER, ELBOW, HEAD = V(3.05, 5.95, 0.10), V(3.75, 3.55, 0.15), V(0, 7.95, -0.75)

export type GiantArm = { up: number, out: number, bend: number }
--[[
	`set(foot, size, share, right, left, nod)`: an arm = degrees: `up` swung forward and up from hanging, `out` to the side,
	`bend` at the elbow. `nod` degrees the head tips back.
]]
function WukongKit.giant(context: any): (CFrame, number, number, GiantArm, GiantArm, number) -> ()
	local model: Model? = context.prop("KingGiant", 1)
	local pieces = if model then DrumKit.pieces(model) else {}
	for _, piece in ipairs(pieces) do
		piece.part.CastShadow = false
	end
	Tools.see(model, 0)
	local seen = 0
	local function about(p: Vector3, turn: CFrame): CFrame
		return CFrame.new(p) * turn * CFrame.new(-p)
	end
	return function(foot, size, share, right, left, nod)
		if share > 0.005 then
			local places: { [string]: CFrame } = { Body = CFrame.identity }
			places.Head = about(HEAD, CFrame.Angles(rad(nod), 0, 0))
			places.Eyes, places.Mane = places.Head, places.Head
			for name, arm in pairs({ R = right, L = left }) do
				local out = if name == "R" then 1 else -1
				local s, e = V(SHOULDER.X * out, SHOULDER.Y, SHOULDER.Z), V(ELBOW.X * out, ELBOW.Y, ELBOW.Z)
				local upper = about(s, CFrame.Angles(0, 0, rad(arm.out) * out) * CFrame.Angles(rad(arm.up), 0, 0))
				places["Upper" .. name] = upper
				places["Fore" .. name] = upper * about(e, CFrame.Angles(rad(arm.bend), 0, 0))
			end
			for _, piece in ipairs(pieces) do
				local place = places[string.match(piece.part.Name, "_(%a+)$") or "Body"] or CFrame.identity
				local at = place * ABOUT * piece.at
				piece.part.Size = piece.size * size
				piece.part.CFrame = foot * (at.Rotation + at.Position * size)
			end
		end
		if share ~= seen then
			seen = share
			Tools.see(model, share)
		end
	end
end

-- ---------------------------------------------------------------- the camera

-- How much of the way from `aim` to `eye` a camera can really go (walls, signs, judges; not people passing).
function WukongKit.clear(aim: Vector3, eye: Vector3, skip: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
	local way = eye - aim
	for _ = 1, 10 do
		local hit = Workspace:Spherecast(aim, 0.9, way, params)
		if hit == nil then
			return 1
		end
		if hit.Instance.Transparency < 0.9 then
			return math.clamp((hit.Distance - 0.6) / way.Magnitude, 0.3, 1)
		end
		params:AddToFilter(hit.Instance)
	end
	return 1
end

-- Of the places offered (in `frame`'s own space, studs at size `k`), the one the camera can really stand at, and how far.
-- (`skip`: the lifter first.)
function WukongKit.bestEye(frame: CFrame, aim: Vector3, k: number, places: { Vector3 }, skip: { Instance }): (Vector3, number)
	local best, score = places[1], 0
	for _, place in ipairs(places) do
		local eye = frame * (place * k)
		local who = skip[1]
		local clear = math.min(WukongKit.clear(aim, eye, skip), SceneCamera.freeOfPeople(aim, eye, if who and who:IsA("Model") then who else nil))
		if clear > score + 0.05 then
			best, score = place, clear
		end
	end
	return best, score
end

-- The hall on the lifter's own screen: SenpuKit.look in this set's colours: `set(dim, gold)`.
function WukongKit.look(): ((number, number) -> (), () -> ())
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name, tint.Enabled = "WukongLook", false
	tint.Parent = game:GetService("Lighting")
	local white, dusk, gold = Color3.new(1, 1, 1), rgb(188, 206, 214), rgb(255, 238, 204)
	return function(dim: number, warm: number)
		tint.Enabled = dim > 0.01 or warm > 0.01
		tint.Brightness = -0.14 * dim + 0.02 * warm
		tint.Contrast, tint.Saturation = 0.20 * dim + 0.10 * warm, -0.10 * dim + 0.12 * warm
		tint.TintColor = white:Lerp(dusk, clamp01(dim)):Lerp(gold, clamp01(warm))
	end, function()
		tint:Destroy()
	end
end

return WukongKit
