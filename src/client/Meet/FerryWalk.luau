--!strict
--[[
	FerryWalk
	Client / Meet

	The Last Ferry set's walk out, THROUGH THE MIST (References/Last Ferry Set Design.md), our own character Halden Reed's.
	Drawn over a real walk animation (`over`), so the legs keep pace with the floor; the arms, the head and the things
	carried are posed here.

		walk      the oar on the right shoulder, the lantern held out ahead, mist rolling along the floor before them. Three
		          times a bank of it closes over the lifter: only the lantern shows until they step out on the far side
		arrive    (the server's attribute ActedArrived) the oar swings down off the shoulder and knocks upright; the lantern
		          is lifted, and blown out; a nod to the bar; the mist takes the oar and the lantern, and the hands are free

	PERFORMANCE: two small models, one light, five emitters (about 100 soft puffs at the most), for the players near.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))

local V = Vector3.new
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local ease, mix, clamp01 = Tools.ease, Tools.mix, Tools.clamp01

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local MIST = rgb(140, 162, 164)
local OAR_LONG = 8.4
local ARRIVED = "ActedArrived"
-- Where the banks lie along the walk (studs from its first step), and how far before and after its middle one hides.
local BANKS = { 3.6, 8.6, 13.4 }
local BANK_AHEAD = 4.6

local FerryWalk = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function MistWalk(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local wide: number = body.shoulderOut
	local oarSize = 0.86 * k
	local oar: Model? = context.prop("GlassOar", oarSize)
	local lantern: Model? = context.prop("Lantern", 0.80 * k)
	local lampPiece = lantern and lantern:FindFirstChild("Lantern_Light") :: BasePart?
	local lamp = lampPiece and lampPiece:FindFirstChildOfClass("PointLight")
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local torso = figure:FindFirstChild("UpperTorso") :: BasePart?
	local fade = Tools.fader(figure)

	local function puffs(name: string, size: Vector3, props: { [string]: any }): (Part, ParticleEmitter)
		local at = Tools.spot(folder, name, size)
		local all: { [string]: any } = {
			Texture = SMOKE, Color = ColorSequence.new(MIST), LightEmission = 0, LightInfluence = 1, Brightness = 0.8,
			RotSpeed = NumberRange.new(-14, 14), Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}
		for key, value in pairs(props) do
			all[key] = value
		end
		return at, Tools.emitter(at, all)
	end
	-- The low mist that rolls ahead along the floor.
	local rollAt, roll = puffs("MistRoll", V(9, 0.4, 5) * k, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * k), NumberSequenceKeypoint.new(1, 4.2 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.80),
			NumberSequenceKeypoint.new(0.7, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.8, 2.8), Speed = NumberRange.new(0.2, 0.7), Acceleration = V(0, 0.12, 0),
	})
	-- A bank: tall and thick, across the way.
	local bankAt, bank = puffs("MistBank", V(6.5 * k + 2, body.shoulder + 0.6 * k, 1.6 * k), {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * k), NumberSequenceKeypoint.new(1, 4.0 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.28, 0.42),
			NumberSequenceKeypoint.new(0.62, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2.5, 3.1), Speed = NumberRange.new(0.1, 0.5),
	})
	-- What closes over the lifter themselves, drawn in front of them: they are there or gone, never half (a see-through
	-- figure shows its body through its clothes), and the change happens behind this.
	local veilAt, veil = puffs("MistVeil", V(1.6 * k, body.shoulder + 0.8 * k, 1.0 * k), {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * k), NumberSequenceKeypoint.new(0.4, 3.4 * k), NumberSequenceKeypoint.new(1, 4.2 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.30, 0.12),
			NumberSequenceKeypoint.new(0.45, 0.12), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.95, 1.1), Speed = NumberRange.new(0.05, 0.3), LockedToPart = true, ZOffset = 2.4 * k,
	})
	-- What wells up round the oar at the end, and the smoke of the lamp.
	local endAt, ending = puffs("MistEnd", V(1.4, body.shoulder + 2.4 * k, 1.4), {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * k), NumberSequenceKeypoint.new(1, 2.6 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.4), Speed = NumberRange.new(0.3, 0.9), Acceleration = V(0, 1.2, 0),
	})
	local wickAt, wick = puffs("LampSmoke", V(0.1, 0.1, 0.1), {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18 * k), NumberSequenceKeypoint.new(1, 0.85 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(rgb(188, 186, 180)), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(0.6, 1.1),
		SpreadAngle = Vector2.new(16, 16), Acceleration = V(0, 1.6, 0),
	})

	-- The way walked, and the banks laid across it.
	local came: Vector3? = nil
	local heading: Vector3 = context.base.LookVector
	local far = 0 -- (studs walked)
	local laid: { { at: Vector3, way: Vector3, veils: number } } = {}
	local wasHidden = 0
	local rolled = 0
	local blown, gone = false, 0

	local function clockSince(): number?
		local at = figure:GetAttribute(ARRIVED)
		return if typeof(at) == "number" then math.max(Workspace:GetServerTimeNow() - at, 0) else nil
	end

	local heldAt: number? = nil -- (Studio only)
	local function step(t: number, dt: number, real: number)
		local base: CFrame = body:floor()
		local here = base.Position
		if came then
			local moved = flat(here - came)
			if moved.Magnitude > 1e-3 and moved.Magnitude < 3 then
				far += moved.Magnitude
				heading = heading:Lerp(moved.Unit, math.min(1, real * 6)).Unit
			end
		end
		came = here
		local tau = clockSince()
		-- (STUDIO: the held clock steps the arrival too)
		local held = Workspace:GetAttribute("ActedHold")
		if tau and typeof(held) == "number" and RunService:IsStudio() then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end
		local arrived = tau ~= nil
		local a: number = tau or 0
		local right, ahead = base.RightVector, base.LookVector

		-- The mist ----------------------------------------------------------------------------------
		local thick = Tools.arrive(0, 0.8, t) * (1 - ease(0.2, 1.4, a))
		rollAt.CFrame = CFrame.lookAlong(here + heading * 4.4 * k + UP * 0.35, heading)
		rolled += dt * 13 * thick
		if rolled >= 1 then
			roll:Emit(math.min(math.floor(rolled), 4))
			rolled %= 1
		end
		local due = BANKS[#laid + 1]
		if due and not arrived and far >= math.max(due - BANK_AHEAD, 0) and far > 0.05 then
			local at = here + heading * (due - far)
			table.insert(laid, { at = at, way = heading, veils = 0 })
			bankAt.CFrame = CFrame.lookAlong(at + UP * (body.shoulder * 0.5 + 1.9 * k), heading)
			bank:Emit(34)
		end
		-- (inside a bank the lifter is not to be seen; the lantern, held out ahead, comes through first)
		local hidden = 0
		if not arrived then
			for _, b in ipairs(laid) do
				local s = flat(here - b.at):Dot(b.way)
				-- (3.5 studs a second: the veil is at its thickest a third of a second, 1.2 studs, after it starts)
				if s > -1.75 and b.veils == 0 or s > 0.35 and b.veils == 1 then
					b.veils += 1
					veil:Emit(11)
				end
				if s > -0.45 and s < 1.75 then
					hidden = 1
				end
			end
		end
		veilAt.CFrame = CFrame.lookAlong(here + UP * (body.shoulder * 0.5 + 0.7 * k), heading)
		if hidden ~= wasHidden then
			wasHidden = hidden
			fade(1 - hidden)
		end

		-- The oar -----------------------------------------------------------------------------------
		local sway = math.sin(far * 1.55)
		local chest: CFrame = body:chest()
		if arrived then
			-- (standing: the chest back for the breath, then into the blow; a nod to the bar)
			local still = ease(0, 0.25, a) * (1 - ease(2.85, 3.2, a))
			body:still("Waist", still)
			body:still("Neck", still)
			local breath = ease(0.95, 1.35, a) * (1 - ease(1.42, 1.62, a))
			local blow = ease(1.45, 1.66, a) * (1 - ease(1.95, 2.25, a))
			body:turn("Waist", 7 * breath - 8 * blow, 0, 0)
			local down = ease(0.02, 0.5, a) * (1 - ease(0.6, 0.95, a))
			local nod = ease(2.28, 2.48, a) * (1 - ease(2.55, 2.85, a))
			body:turn("Neck", 4 * breath - 6 * blow - 12 * down - 16 * nod, 38 * (ease(0.7, 1.1, a) * (1 - ease(1.95, 2.3, a))) - 14 * down, 0)
			SceneFigure.face(face, "calm", if a < 1.45 then "inhale" elseif a < 2.1 then "blow" else "proud",
				if a < 1.45 then ease(0.95, 1.3, a) elseif a < 2.1 then ease(1.45, 1.6, a) * (1 - ease(1.92, 2.1, a))
				else ease(2.1, 2.5, a) * (1 - ease(2.9, 3.2, a)))
			chest = body:chest()
		end
		local joint = (body.joints.RightShoulder.Attachment0 :: Attachment).CFrame.Position
		local top = if torso then torso.Size.Y / 2 else 0.8 * k
		-- (it lies on top of the shoulder, close to the neck, the hand holding it down in front)
		local lies = chest * V(wide * 0.62, top + 0.30 * k, 0.05 * k)
		local handAt = chest * V(wide * 0.80, joint.Y - 0.42 * k, -1.50 * k)
		local carryWay = (lies - handAt).Unit
		local carryGrip = handAt - carryWay * 1.0 * k
		local grip, way, onShaft = carryGrip, carryWay, 1.0 * k
		if arrived then
			-- (up off the shoulder, over to the side, and down: quicker as it falls)
			local swing = clamp01(a / 0.60)
			local turned = ease(0, 0.52, a)
			local standGrip = base * V(wide + 0.80 * k, 0.02, -0.85 * k)
			local lifted = 0.9 * k * math.sin(math.pi * swing ^ 1.4)
			local ring = if a > 0.6 then 0.05 * math.exp(-(a - 0.6) * 8) * math.abs(math.sin((a - 0.6) * 24)) else 0
			grip = carryGrip:Lerp(standGrip, swing * swing * (3 - 2 * swing)) + UP * (lifted + ring)
			way = carryWay:Lerp((UP + right * 0.03).Unit, turned).Unit
			onShaft = mix(1.0, 3.75, ease(0.08, 0.60, a)) * k
		end
		local left = if arrived then 1 - ease(2.45, 2.92, a) else 1
		if oar then
			local up = -way
			local flatOf = ahead - up * ahead:Dot(up)
			if flatOf.Magnitude < 0.25 then
				flatOf = right
			end
			oar:PivotTo(CFrame.lookAlong(grip + way * OAR_LONG / 2 * oarSize, flatOf.Unit, up))
			Tools.see(oar, (if hidden == 1 then 0 else left) * ease(0, 0.3, t))
		end
		local free = if arrived then 1 - ease(2.55, 3.0, a) else 1
		if free > 0 then
			-- (from under the shaft, the elbow down by the ribs)
			body:hold("Right", grip + way * onShaft, way, if arrived then UP:Lerp(-right, ease(0.05, 0.5, a)) else UP, -UP + right * 0.35 - ahead * 0.2, free * ease(0, 0.3, t))
		end
		body:shape("Right", if arrived and a > 2.66 then nil else "Grip")

		-- The lantern --------------------------------------------------------------------------------
		local ring = chest * V(-wide * 0.92, joint.Y + 0.05 * k, -2.35 * k)
		if arrived and head then
			local at = (body:head() :: CFrame).Position
			local before = at + ahead * 1.55 * k - right * 1.30 * k + UP * 0.30 * k -- (beside the face, not over it)
			local low = chest * V(-wide * 0.95, joint.Y - 1.35 * k, -1.05 * k)
			ring = ring:Lerp(before, ease(0.55, 1.1, a)):Lerp(low, ease(1.98, 2.5, a))
		end
		if lantern then
			local push = if arrived then 0.20 * math.exp(-a * 1.8) * math.sin(a * 7) + 0.16 * ease(1.5, 1.62, a) * math.exp(-math.max(a - 1.6, 0) * 2.4) * math.cos((a - 1.6) * 9)
				else 0.13 * sway
			local yaw = CFrame.lookAlong(Vector3.zero, ahead)
			lantern:PivotTo(CFrame.new(ring) * yaw * CFrame.Angles(push, 0, 0.05 * sway))
			Tools.see(lantern, left * ease(0, 0.3, t))
			-- (blown: it ducks, catches again for a moment, and is out)
			local lit = ease(0.05, 0.6, t)
			if arrived then
				lit *= 1 - 0.75 * ease(1.52, 1.62, a)
				lit = lit * (1 - ease(1.80, 1.90, a)) + 0.3 * math.exp(-((a - 1.74) / 0.04) ^ 2)
			end
			local flicker = 1 + 0.10 * math.sin(t * 13) + 0.06 * math.sin(t * 31)
			if lamp then
				-- (little light inside the mist, or it glows white all over)
				lamp.Range, lamp.Brightness = 15 * k, (2.3 - 1.5 * wasHidden) * lit * flicker
			end
			if lampPiece then
				lampPiece.Material = if lit > 0.05 then Enum.Material.Neon else Enum.Material.Glass
				lampPiece.Color = rgb(70, 60, 48):Lerp(Color3.new(1, 1, 1), clamp01(lit))
				wickAt.CFrame = CFrame.new(lampPiece.Position + UP * 0.35 * k)
			end
			if arrived and a > 1.84 and not blown then
				blown = true
				wick:Emit(9)
			end
		end
		if free > 0 then
			body:hold("Left", ring + UP * 0.03 * k, right * 0.9 + ahead * 0.2, -UP, -right * 0.6 - UP * 0.9, free * ease(0, 0.3, t))
		end
		body:shape("Left", if arrived and a > 2.66 then nil else "Grip")

		-- The mist takes the oar and the lantern.
		if arrived and a > 2.2 and a < 2.9 then
			gone += real * 46
			endAt.CFrame = CFrame.new(if gone % 2 < 1 then grip + way * 3.2 * k else ring - UP * 0.5 * k)
			if gone >= 1 then
				ending:Emit(math.min(math.floor(gone), 3))
				gone %= 1
			end
		end
	end

	-- (the walk out has its own camera work; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		local base: CFrame = body:floor()
		return base * V(3.4 * k, 3.6 * k, -10.5 * k), base * V(0, 3.4 * k, 0)
	end

	local function clean()
		fade(1)
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean, over = true, fadeOut = 0.45 }
end

FerryWalk.MistWalk = MistWalk

return FerryWalk
