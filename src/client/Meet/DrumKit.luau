--!strict
--[[
	DrumKit
	Client / Meet

	What the Full Volume set's scenes share (DrumMoves, DrumWalk, DrumFail): sticks in the hands and how a stroke goes, drums
	that shake and light when struck, hoops of sound, dust and glints. Scale 1 = a 93 kg lifter.
]]

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Tools = require(WorldFolder:WaitForChild("SceneTools"))

local V = Vector3.new
local rgb = Color3.fromRGB
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local DrumKit = {}

export type Piece = { part: BasePart, size: Vector3, at: CFrame, colour: Color3, material: Enum.Material, skin: boolean, shell: boolean }

-- A model's parts with their own size and place, to scale and move them together.
function DrumKit.pieces(model: Model): { Piece }
	local pieces: { Piece } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(pieces, { part = d, size = d.Size, at = d.CFrame, colour = d.Color, material = d.Material,
				skin = string.find(d.Name, "_Skin", 1, true) ~= nil, shell = string.find(d.Name, "_Shell", 1, true) ~= nil })
		end
	end
	return pieces
end

function DrumKit.scaled(pieces: { Piece }, foot: CFrame, scale: Vector3)
	for _, piece in ipairs(pieces) do
		-- (its size is along its own axes: the models come turned by whole quarter turns only)
		local own = piece.at.Rotation:Inverse() * scale
		piece.part.Size = piece.size * V(math.abs(own.X), math.abs(own.Y), math.abs(own.Z))
		piece.part.CFrame = foot * (piece.at.Rotation + piece.at.Position * scale)
	end
end

-- A struck drum glows a moment from inside: 0 its own look, 1 lit.
function DrumKit.light(pieces: { Piece }, lit: number)
	for _, piece in ipairs(pieces) do
		if piece.skin then
			-- (Neon takes the picture's place; a little of it is enough)
			piece.part.Material = if lit > 0.35 then Enum.Material.Neon else piece.material
		end
	end
end

-- After a blow at `at`: 1, gone in about a third of a second.
function DrumKit.jolt(t: number, at: number, fast: number): number
	local a = t - at
	return if a < 0 then 0 else math.exp(-a * fast)
end

-- How a struck drum shakes (-1..1) and how brightly it is lit (0..1), from the times it is struck.
function DrumKit.struck(t: number, times: { number }): (number, number)
	local shake, lit = 0, 0
	for _, at in ipairs(times) do
		local a = t - at
		if a >= 0 and a < 1 then
			shake += math.exp(-a * 9) * math.cos(a * 42)
			lit = math.max(lit, math.exp(-a * 7))
		end
	end
	return shake, lit
end

--[[
	How far up a stick is: 0 on the skin at each of `times`, 1 at the ear. It falls fast and late, springs back a little by
	itself, and only then the arm lifts it.
]]
function DrumKit.lifted(t: number, times: { number }): number
	local since, till = math.huge, math.huge
	for _, at in ipairs(times) do
		if at <= t then
			since = math.min(since, t - at)
		else
			till = math.min(till, at - t)
		end
	end
	local function smooth(u: number): number
		u = math.clamp(u, 0, 1)
		return u * u * (3 - 2 * u)
	end
	return math.min(smooth(till / 0.15), 0.28 * smooth(since / 0.07) + 0.72 * smooth((since - 0.05) / 0.30))
end

-- Sticks ----------------------------------------------------------------------------------------------------------------
local TILT = math.rad(-127) -- (a stick lies across the closed hand and forward, as in Rorik's own hands)
local TIP = 1.66 -- (from the hold to the tip, at size 1)

export type Stick = { model: Model?, trail: Trail?, shown: number }

function DrumKit.stick(context: any, scale: number): Stick
	local model: Model? = context.prop("DrumStick", scale)
	local trail: Trail? = nil
	local wood = model and model:FindFirstChild("DrumStick_Wood") :: BasePart?
	if wood and model then
		local pivot = model:GetPivot()
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = wood, wood
		a0.WorldPosition, a1.WorldPosition = pivot * V(0, TIP * scale, 0), pivot * V(0, TIP * 0.55 * scale, 0)
		local made = Instance.new("Trail")
		made.Attachment0, made.Attachment1, made.Lifetime, made.LightEmission, made.Enabled = a0, a1, 0.16, 0.35, false
		made.Color = ColorSequence.new(rgb(255, 196, 106), rgb(230, 60, 150))
		made.Transparency = NumberSequence.new(0.55, 1)
		made.Parent = wood
		trail = made
	end
	if model then
		Tools.see(model, 0)
	end
	return { model = model, trail = trail, shown = 0 }
end

function DrumKit.setStick(stick: Stick, at: CFrame, shown: number, sweeping: boolean)
	local model = stick.model
	if model then
		if shown > 0 then
			model:PivotTo(at)
		end
		if shown ~= stick.shown then
			stick.shown = shown
			Tools.see(model, shown)
		end
	end
	if stick.trail then
		stick.trail.Enabled = sweeping and shown > 0.9
	end
end

local function handFrame(side: string, fingers: Vector3, palm: Vector3): CFrame
	local out = if side == "Left" then -1 else 1
	fingers = fingers.Unit
	palm = (palm - fingers * palm:Dot(fingers)).Unit
	local x = palm * -out
	return CFrame.fromMatrix(Vector3.zero, x, -fingers, x:Cross(-fingers))
end

local function pitched(way: Vector3, pitch: number): Vector3
	return way * math.cos(pitch) + V(0, math.sin(pitch), 0)
end

-- Where the hand has to be for the stick's tip to be at `tip`, the hand pointing `way` (level) and `pitch` up.
function DrumKit.handFor(body: any, side: string, tip: Vector3, way: Vector3, pitch: number, scale: number): Vector3
	local across = way:Cross(Vector3.yAxis) * (if side == "Left" then -1 else 1)
	local hand = handFrame(side, pitched(way, pitch), -across)
	return tip - hand:VectorToWorldSpace(body.holes[side] + (CFrame.Angles(TILT, 0, 0) * V(0, TIP * scale, 0)))
end

-- A hand closed round its stick; gives back where the stick is.
function DrumKit.playHand(body: any, side: string, spot: Vector3, way: Vector3, pitch: number, palm: Vector3, elbow: Vector3): CFrame
	local fingers = pitched(way, pitch)
	body:hand(side, spot, elbow, fingers, palm, 1)
	local hand = handFrame(side, fingers, palm)
	return CFrame.new(spot) * hand * CFrame.new(body.holes[side]) * CFrame.Angles(TILT, 0, 0)
end

-- Hoops of sound --------------------------------------------------------------------------------------------------------
export type Hoop = { model: Model?, pieces: { Piece }, shown: number }

function DrumKit.hoop(context: any): Hoop
	local model: Model? = context.prop("SoundHoop", 1)
	if model then
		Tools.see(model, 0)
	end
	return { model = model, pieces = if model then DrumKit.pieces(model) else {}, shown = 0 }
end

-- Lying in `at`'s floor (its Y the hoop's axis), `radius` wide, its rim `tall` high, `shown` 0..1.
function DrumKit.setHoop(hoop: Hoop, at: CFrame, radius: number, tall: number, shown: number)
	local model = hoop.model
	if model == nil then
		return
	end
	if shown > 0 then
		DrumKit.scaled(hoop.pieces, at, V(radius, math.max(tall, 0.05) / 0.072, radius))
	end
	if shown ~= hoop.shown then
		hoop.shown = shown
		Tools.see(model, shown)
	end
end

function DrumKit.dust(at: Instance, k: number): ParticleEmitter
	return Tools.emitter(at, { Texture = SMOKE, Color = ColorSequence.new(rgb(226, 206, 180), rgb(190, 160, 170)), LightEmission = 0.05, LightInfluence = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * k), NumberSequenceKeypoint.new(1, 1.7 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.4, 0.68), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(2.5 * k, 6.5 * k), Drag = 4, SpreadAngle = Vector2.new(82, 82),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Acceleration = V(0, 1.5, 0) })
end

function DrumKit.glints(at: Instance, k: number): ParticleEmitter
	return Tools.emitter(at, { Texture = SPARK, Color = ColorSequence.new(rgb(255, 214, 130), rgb(255, 110, 190)), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42 * k), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.05, 0.6), Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(5 * k, 11 * k), Drag = 3,
		SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -14, 0) })
end

return DrumKit
