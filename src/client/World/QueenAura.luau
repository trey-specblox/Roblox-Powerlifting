--!strict
--[[
	QueenAura
	Client / World

	The aura of the Warrior Queen set (Brunhild), made after how the auras of real games are built (user 2026-12-25: "i dont like the ring
	of fire, look at more game references on how they do aura and vfx, because right now its just a calm effect not a vfx aura"; notes in
	References/Brunhild Study.md), and it is AROUND HER (user, on the first one: "now its just a long flat aura on the floor, it should be
	around the character"):
		the strands   light streaming up round her from her feet to over her head, dark behind, bright in front. They are drawn BEHIND her
		              (ZOffset): from every side they stand round her outline and never lie over her
		the ribbons   four streaks racing round her from the floor to her crown, both ways round
		the floor     a small whirl round her feet
		the beat      every second and a half the strands flare up and a shape bursts out at her feet: a rose, a crystal, a snowflake or a
		              wheel of swan feathers, by the dress she has on
		sparks, star glints, and swan feathers falling from above.
	Lying on the bench it all stays low, on the floor round it ("aura is too much it needs to stay on the floor").
	Kept by GearGlow, for every wearer near the camera (skin `regal`). Pictures: art/scripts/make_queen_aura_01.py.

	PERFORMANCE: twelve emitters, four trails and eleven unseen parts a wearer, about 65 pictures at a time; half of it from far off, none past
	GearGlow's distance.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GearModeFx = require(script.Parent:WaitForChild("GearModeFx"))
local QueenPowers = require(script.Parent:WaitForChild("QueenPowers"))
local Tools = require(script.Parent:WaitForChild("SceneTools"))

local QueenAura = {}

local V, UP = Vector3.new, Vector3.yAxis
local FEATHER = "rbxassetid://115610749584245"
local WISPS = "rbxassetid://113734777376785" -- (four in one)
local SLASHES, INK, STREAK, GLINT = "rbxassetid://84336007984324", "rbxassetid://120707020901127", "rbxassetid://74495837590559", "rbxassetid://136440687367523"
local PULSES: { [string]: string } = { [""] = "rbxassetid://117421426041479", Squat = "rbxassetid://82749098169945", Bench = "rbxassetid://97849321292066", Deadlift = "rbxassetid://134212473449620" }
local FEATHERS, RADIUS, BEAT = 6, 2.9, 1.5 -- (a second, studs on a 93 kg lifter, seconds)

-- radius (shares of the ring's), turns a second (minus: the other way round), seconds from the floor to over her head, width, how long
-- the tail lasts, where it starts
local RIBBONS = {
	{ radius = 0.74, speed = 1.25, climb = 1.25, width = 0.30, tail = 0.42, from = 0 },
	{ radius = 0.86, speed = -1.05, climb = 1.55, width = 0.24, tail = 0.46, from = 2.3 },
	{ radius = 0.70, speed = 1.45, climb = 1.05, width = 0.20, tail = 0.34, from = 4.1 },
	{ radius = 0.92, speed = -0.90, climb = 1.85, width = 0.22, tail = 0.50, from = 5.2 },
}

type Ribbon = { part: Part, trail: Trail, angle: number, up: number }
type Ring = { bodyAt: Part, strands: { ParticleEmitter }, head: BasePart?, stand: number, low: boolean?, centre: Part, flat: { ParticleEmitter }, rates: { number }, pulse: ParticleEmitter, flash: ParticleEmitter, sparkAt: Part, sparks: ParticleEmitter,
	glintAt: Part, glints: ParticleEmitter, featherAt: Part, feather: ParticleEmitter, ribbons: { Ribbon }, mode: string?, hips: BasePart?, floorY: number?,
	radius: number, share: number, calm: boolean?, calmWas: boolean?, till: number, late: number, owed: number, shine: number, beat: number, second: boolean, params: RaycastParams }
local rings: { [BasePart]: Ring } = {}

local function numbers(...: { number }): NumberSequence
	local points = {}
	for _, one in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(one[1], one[2]))
	end
	return NumberSequence.new(points)
end

local function make(figure: Model): Ring
	local centre = Tools.spot(Workspace.Terrain, "QueenAura")
	-- (flat on the floor, turning; it goes where she goes)
	local function flat(high: number, props: { [string]: any }): ParticleEmitter
		local at = Instance.new("Attachment")
		at.Position = V(0, high, 0)
		at.Parent = centre
		props.Orientation, props.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
		props.Speed, props.SpreadAngle, props.LockedToPart, props.LightInfluence = NumberRange.new(0.02), Vector2.new(0, 0), true, 0
		props.Rotation = NumberRange.new(0, 360)
		local emitter = Tools.emitter(centre, props)
		emitter.Parent = at
		return emitter
	end
	local grid = { FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random, FlipbookFramerate = NumberRange.new(0),
		FlipbookBlendFrames = false, FlipbookStartRandom = true }
	local function slashes(props: { [string]: any }): { [string]: any }
		for name, value in pairs(grid) do
			props[name] = value
		end
		return props
	end
	local ink = flat(0.05, { Texture = INK, LightEmission = 0, Lifetime = NumberRange.new(1.1, 1.3), RotSpeed = NumberRange.new(70, 100), Size = numbers({ 0, 4.2 }, { 1, 5.0 }),
		Transparency = numbers({ 0, 1 }, { 0.3, 0.45 }, { 0.7, 0.45 }, { 1, 1 }), ZOffset = 0 })
	local wide = flat(0.08, slashes({ Texture = SLASHES, LightEmission = 0.25, Brightness = 2.2, Lifetime = NumberRange.new(0.5, 0.75), RotSpeed = NumberRange.new(260, 400),
		Size = numbers({ 0, 3.4 }, { 0.4, 4.8 }, { 1, 5.6 }), Transparency = numbers({ 0, 1 }, { 0.15, 0 }, { 0.6, 0.1 }, { 1, 1 }), ZOffset = 0.1 }))
	local thin = flat(0.10, slashes({ Texture = SLASHES, LightEmission = 0.8, Brightness = 4, Lifetime = NumberRange.new(0.32, 0.5), RotSpeed = NumberRange.new(430, 640),
		Size = numbers({ 0, 2.6 }, { 0.5, 4.2 }, { 1, 5.0 }), Transparency = numbers({ 0, 1 }, { 0.2, 0 }, { 0.55, 0.05 }, { 1, 1 }), ZOffset = 0.2 }))
	local pulse = flat(0.12, { Texture = PULSES[""], LightEmission = 0.3, Brightness = 2.6, Lifetime = NumberRange.new(0.8), RotSpeed = NumberRange.new(50),
		Size = numbers({ 0, 1.6 }, { 0.18, 4.6 }, { 0.45, 6.6 }, { 1, 7.6 }), Transparency = numbers({ 0, 0.1 }, { 0.45, 0 }, { 1, 1 }), ZOffset = 0.3 })
	local flash = flat(0.14, { Texture = PULSES[""], LightEmission = 0.9, Brightness = 5, Lifetime = NumberRange.new(0.42), RotSpeed = NumberRange.new(120),
		Size = numbers({ 0, 1.0 }, { 0.3, 3.8 }, { 1, 5.8 }), Transparency = numbers({ 0, 0 }, { 0.4, 0.05 }, { 1, 1 }), ZOffset = 0.4 })

	-- the strands round her: born all over her body, drawn behind it
	local bodyAt = Tools.spot(Workspace.Terrain, "QueenStrands")
	local function strand(light: number, bright: number, back: number): ParticleEmitter
		return Tools.emitter(bodyAt, slashes({ Texture = WISPS, LightEmission = light, LightInfluence = 0, Brightness = bright, ZOffset = -back,
			Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(10, 10),
			Rotation = NumberRange.new(-9, 9), RotSpeed = NumberRange.new(-14, 14), Transparency = numbers({ 0, 1 }, { 0.16, 0.05 }, { 0.6, 0.15 }, { 1, 1 }) }))
	end
	local strands = { strand(0, 1, 3.4), strand(0.2, 2.0, 2.9), strand(0.75, 3.2, 2.5) }

	local sparkAt = Tools.spot(Workspace.Terrain, "QueenSparks")
	local sparks = Tools.emitter(sparkAt, { Texture = STREAK, LightEmission = 0.35, LightInfluence = 0, Brightness = 3, Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
		Lifetime = NumberRange.new(0.22, 0.42), Speed = NumberRange.new(2, 4.2), SpreadAngle = Vector2.new(4, 4), EmissionDirection = Enum.NormalId.Top, Drag = 2,
		Size = numbers({ 0, 0.5 }, { 0.35, 1.25 }, { 1, 0.3 }), Transparency = numbers({ 0, 0.1 }, { 0.6, 0 }, { 1, 1 }) })
	local glintAt = Tools.spot(Workspace.Terrain, "QueenGlints")
	local glints = Tools.emitter(glintAt, { Texture = GLINT, LightEmission = 1, LightInfluence = 0, Brightness = 5, Lifetime = NumberRange.new(0.28, 0.45), Speed = NumberRange.new(0.2),
		RotSpeed = NumberRange.new(-60, 60), Size = numbers({ 0, 0 }, { 0.35, 1.3 }, { 1, 0 }), Transparency = numbers({ 0, 0 }, { 1, 0 }) })

	local featherAt = Tools.spot(Workspace.Terrain, "QueenFeathers")
	local feather = Tools.emitter(featherAt, slashes({ Texture = FEATHER, LightEmission = 0, LightInfluence = 0, Brightness = 1.35, Lifetime = NumberRange.new(3.0, 3.8),
		Speed = NumberRange.new(1.5, 2.0), SpreadAngle = Vector2.new(16, 16), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-70, 70),
		Size = numbers({ 0, 0.3 }, { 0.15, 0.85 }, { 1, 0.7 }), EmissionDirection = Enum.NormalId.Front, Transparency = numbers({ 0, 0.4 }, { 0.12, 0 }, { 0.85, 0.05 }, { 1, 1 }) }))

	local ribbons = {}
	for i, one in ipairs(RIBBONS) do
		local part = Tools.spot(Workspace.Terrain, "QueenRibbon")
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Position, high.Position = V(0, -one.width / 2, 0), V(0, one.width / 2, 0)
		low.Parent, high.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera = low, high, one.tail, true
		trail.LightEmission, trail.LightInfluence, trail.Brightness, trail.MinLength = 0.5, 0, 3, 0.05
		trail.WidthScale, trail.Transparency = numbers({ 0, 0 }, { 0.16, 1 }, { 0.5, 0.65 }, { 1, 0 }), numbers({ 0, 0.2 }, { 0.16, 0 }, { 0.6, 0.15 }, { 1, 1 })
		trail.Enabled = false
		trail.Parent = part
		ribbons[i] = { part = part, trail = trail, angle = one.from, up = (i - 1) / #RIBBONS }
	end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure }
	return { bodyAt = bodyAt, strands = strands, head = nil, stand = 1, low = nil, centre = centre, flat = { ink, wide, thin }, rates = { 3, 7, 6 }, pulse = pulse, flash = flash, sparkAt = sparkAt, sparks = sparks, glintAt = glintAt, glints = glints,
		featherAt = featherAt, feather = feather, ribbons = ribbons, mode = nil, hips = nil, floorY = nil, radius = RADIUS, share = 0, till = 0, late = 0, owed = 0, shine = 0,
		beat = 0, second = false, params = params }
end

-- The colours and the bursting shape of the dress she has on.
local function dress(ring: Ring, mode: string)
	ring.mode = mode
	local c = GearModeFx.Colours[mode] or GearModeFx.Colours[""]
	local dark = c[3]:Lerp(Color3.new(0, 0, 0), 0.62)
	local two = function(a: Color3, b: Color3): ColorSequence
		return ColorSequence.new(a, b)
	end
	ring.flat[1].Color, ring.flat[2].Color, ring.flat[3].Color = two(dark, dark), two(c[2], c[3]), two(c[1], c[2])
	ring.strands[1].Color, ring.strands[2].Color, ring.strands[3].Color = two(dark:Lerp(c[3], 0.35), dark), two(c[2], c[3]), two(c[1], c[2])
	ring.pulse.Color, ring.flash.Color, ring.sparks.Color, ring.glints.Color = two(c[2], c[3]), two(c[1], c[1]), two(c[2], c[3]), two(c[1], c[1])
	ring.pulse.Texture, ring.flash.Texture = PULSES[mode] or PULSES[""], PULSES[mode] or PULSES[""]
	for i, ribbon in ipairs(ring.ribbons) do
		ribbon.trail.Color = if i >= 3 then two(c[1], c[2]) else two(c[2], c[3])
	end
end

-- Every step of GearGlow, for one wearer that shows: `share` 0..1 of it, `dt` since the last one.
-- `calm`: she is on the move (AuraPace): what streams off her is short and small, never a cloud behind her.
function QueenAura.keep(figure: Model, singlet: BasePart, share: number, dt: number, calm: boolean?)
	local hips = figure:FindFirstChild("LowerTorso")
	local root = figure:FindFirstChild("HumanoidRootPart")
	if not (hips and hips:IsA("BasePart") and root and root:IsA("BasePart")) then
		return
	end
	local ring = rings[singlet]
	if ring == nil then
		QueenPowers.warm()
		ring = make(figure)
		rings[singlet] = ring
	end
	local mode = tostring(figure:GetAttribute("GearMode") or "")
	if ring.mode ~= mode then
		dress(ring, mode)
	end
	-- (the floor under her: people, whatever they hold, unseen parts and the bench she lies on are not it)
	local from = hips.Position
	local floor: Vector3? = nil
	for _ = 1, 8 do
		local hit = Workspace:Raycast(from, V(0, -9, 0), ring.params)
		if hit == nil then
			break
		end
		local someone = hit.Instance:FindFirstAncestorWhichIsA("Model")
		local gear = someone and (someone.Name:find("Rack") or someone.Name:find("Bench") or someone.Name:find("Barbell"))
		-- (a platform's solid top is unseen: what she stands on counts)
		if (hit.Instance.Transparency < 0.9 or hit.Instance.CanCollide) and not gear and not (someone and someone:FindFirstChildWhichIsA("Humanoid")) then
			floor = hit.Position
			break
		end
		ring.params:AddToFilter(hit.Instance)
	end
	if floor == nil then
		return
	end
	local head = figure:FindFirstChild("Head")
	ring.head = if head and head:IsA("BasePart") then head else nil
	ring.hips, ring.floorY, ring.share, ring.till = hips, floor.Y, share, os.clock() + dt * 2.5
	ring.calm = calm == true
	ring.radius = RADIUS * math.clamp(hips.Size.X / 2.2, 0.8, 1.3)
	QueenAura.run()
end

-- Frame by frame, while anyone near wears it.
local running: RBXScriptConnection? = nil
local function around(floor: Vector3, a: number, away: number, high: number): CFrame
	return CFrame.new(floor + V(math.cos(a) * away, high, math.sin(a) * away))
end
local function rest(ring: Ring)
	for _, emitter in ipairs(ring.flat) do
		Tools.steady(emitter, 0)
	end
	for _, emitter in ipairs(ring.strands) do
		Tools.steady(emitter, 0)
	end
	for _, ribbon in ipairs(ring.ribbons) do
		ribbon.trail.Enabled = false
	end
end

-- Standing they reach over her head; lying down they are short, on the floor.
local SIZES = { { 3.4, 5.0, 4.4 }, { 3.0, 4.4, 3.8 }, { 2.4, 3.6, 3.0 } }
local STRANDS = { 11, 15, 12 } -- (a second)
local function tall(ring: Ring, low: boolean, scale: number)
	ring.low = low
	ring.calmWas = ring.calm
	for i, emitter in ipairs(ring.strands) do
		local s, by = SIZES[i], scale * (if low then 0.36 elseif ring.calm then 0.55 else 1)
		emitter.Size = numbers({ 0, s[1] * by }, { 0.4, s[2] * by }, { 1, s[3] * by })
		emitter.Speed = if low then NumberRange.new(0.6, 1.2) else NumberRange.new(2.4, 4.2)
		emitter.Lifetime = if low then NumberRange.new(0.35, 0.55) elseif ring.calm then NumberRange.new(0.2, 0.32) else NumberRange.new(0.42, 0.68)
	end
end

local function step(ring: Ring, floor: Vector3, now: number, dt: number)
	local r, scale = ring.radius, ring.radius / RADIUS
	ring.centre.CFrame = CFrame.new(floor)
	for i, emitter in ipairs(ring.flat) do
		Tools.steady(emitter, ring.rates[i] * ring.share)
	end
	-- how upright she is, and how high she reaches
	local head = ring.head
	local hipsAt = floor + UP * 3 * scale
	local top, across = 6 * scale, floor
	if ring.hips and head then
		hipsAt = ring.hips.Position
		local way = head.Position - hipsAt
		local up = math.clamp((way.Y / math.max(way.Magnitude, 0.1) - 0.25) / 0.35, 0, 1)
		ring.stand += (up - ring.stand) * math.min(1, dt * 6)
		top = math.max(head.Position.Y + head.Size.Y / 2 - floor.Y, 1)
		across = V((head.Position.X + hipsAt.X) / 2, floor.Y, (head.Position.Z + hipsAt.Z) / 2)
	end
	local stand = ring.stand
	local low = stand < 0.5
	if ring.low ~= low or ring.calmWas ~= ring.calm then
		tall(ring, low, scale)
	end
	if low then
		ring.bodyAt.Size, ring.bodyAt.CFrame = V(r * 1.7, 0.1, r * 1.7), CFrame.new(floor + UP * 0.45)
	else
		local out = head and head.CFrame.LookVector or Vector3.zAxis
		out = V(out.X, 0, out.Z)
		ring.bodyAt.Size = V(r * 1.05, top * 0.42, r * 0.4)
		ring.bodyAt.CFrame = CFrame.lookAlong(across + UP * top * 0.56, if out.Magnitude > 0.1 then out else Vector3.zAxis)
	end
	-- the beat
	ring.beat += dt
	local jump = 0
	if ring.beat >= BEAT then
		ring.beat -= BEAT
		ring.second = true
		ring.pulse:Emit(1)
		ring.strands[2]:Emit(4)
		ring.strands[3]:Emit(4)
		jump = 12
		ring.shine += 3
	elseif ring.second and ring.beat > 0.10 then
		ring.second = false
		ring.flash:Emit(1)
	end
	local rush = 1 + 1.5 * math.exp(-ring.beat * 4)
	for i, emitter in ipairs(ring.strands) do
		Tools.steady(emitter, STRANDS[i] * ring.share * (0.75 + 0.25 * rush))
	end
	-- the ribbons, from the floor to over her head and again
	for i, ribbon in ipairs(ring.ribbons) do
		local one = RIBBONS[i]
		ribbon.angle += one.speed * rush * 2 * math.pi * dt
		ribbon.up += dt * rush / one.climb
		local again = ribbon.up >= 1
		if again then
			ribbon.up -= 1
		end
		local high = 0.3 + (top * 1.06 - 0.3) * ribbon.up * stand + (1 - stand) * 0.35 * (1 + math.sin(ribbon.angle * 0.7 + i * 2))
		local where = floor:Lerp(across, ribbon.up * stand) -- (a squat leans: they go round where her head is)
		-- (widest at her shoulders, closing over her head)
		ribbon.part.CFrame = around(where, ribbon.angle, r * one.radius * (0.86 + 0.22 * math.sin(math.pi * ribbon.up) * stand + 0.2 * (1 - stand)), high)
		ribbon.trail.Enabled = not again -- (or it would draw its way back down)
	end
	-- (a part lets out from one place a frame)
	ring.owed = math.min(ring.owed + 26 * ring.share * rush * dt, 2)
	if ring.owed >= 1 or jump > 0 then
		ring.owed = math.max(0, ring.owed - 1)
		ring.sparkAt.Size = if jump > 0 then V(r * 1.7, 0.1, r * 1.7) else V(0.2, 0.1, 0.2)
		ring.sparkAt.CFrame = if jump > 0 then CFrame.new(floor + UP * 0.25) else around(floor, math.random() * 2 * math.pi, r * (0.55 + 0.55 * math.random()), 0.25)
		ring.sparks:Emit(if jump > 0 then jump else 1)
	end
	ring.shine = math.min(ring.shine + 2.4 * ring.share * dt, 4)
	if ring.shine >= 1 then
		ring.shine -= 1
		ring.glintAt.CFrame = around(floor, math.random() * 2 * math.pi, r * (0.6 + 0.5 * math.random()), 0.2 + 0.8 * math.random())
		ring.glints:Emit(1)
	end
	-- the feathers, from above her head down to the floor, a little round her
	ring.late += FEATHERS * ring.share * dt
	if ring.late >= 1 then
		ring.late -= 1
		-- (not close to the camera, or one feather fills the picture; on the bench it stands right at her feet)
		local a, at = 0, floor
		local camera = Workspace.CurrentCamera
		for _ = 1, 5 do
			a = math.random() * 2 * math.pi
			at = around(floor, a, r * (0.55 + 0.6 * math.random()), 6.2 + 1.2 * math.random()).Position
			if camera == nil then
				break
			end
			-- (nor between the camera and her: they crossed her face)
			local eye = (camera.CFrame.Position - floor) * V(1, 0, 1)
			local toward = if eye.Magnitude > 0.1 then eye.Unit:Dot(V(math.cos(a), 0, math.sin(a))) else 0
			if toward < 0.55 and ((camera.CFrame.Position - at) * V(1, 0, 1)).Magnitude > 6.5 then
				break
			end
		end
		ring.featherAt.CFrame = CFrame.lookAlong(at, (UP:Cross(V(math.cos(a), 0, math.sin(a))) * 0.35 - UP).Unit)
		ring.feather:Emit(1)
	end
end

function QueenAura.run()
	if running then
		return
	end
	running = RunService.Heartbeat:Connect(function(dt: number)
		local now, any = os.clock(), false
		dt = math.min(dt, 0.1)
		for _, ring in pairs(rings) do
			local hips, floorY = ring.hips, ring.floorY
			-- (a scene may take her out of sight for a moment: her aura goes with her)
			local seen = ring.head == nil or (ring.head :: BasePart).LocalTransparencyModifier < 0.9
			if hips and floorY and now < ring.till and not seen then
				any = true
				rest(ring)
				QueenPowers.rest(hips, true)
				for _, list in ipairs({ ring.strands, ring.flat }) do
					for _, emitter in ipairs(list) do
						emitter:Clear()
					end
				end
				for _, ribbon in ipairs(ring.ribbons) do
					ribbon.trail:Clear()
				end
			elseif hips and floorY and now < ring.till then
				any = true
				local floor = V(hips.Position.X, floorY, hips.Position.Z)
				step(ring, floor, now, dt)
				-- (her power rises with the weight; as she locks it out her aura beats with it)
				local figure = hips.Parent
				if figure and figure:IsA("Model") and QueenPowers.step(figure, hips, ring.mode or "", floor, ring.stand, ring.radius, dt) then
					ring.beat = BEAT
				end
			else
				rest(ring)
				if hips then
					QueenPowers.rest(hips)
				end
			end
		end
		if not any and running then
			running:Disconnect()
			running = nil
		end
	end)
end

-- Those who are gone, or wear something else now.
function QueenAura.tidy()
	QueenPowers.tidy()
	for singlet, ring in pairs(rings) do
		if not singlet:IsDescendantOf(Workspace) then
			for _, part in ipairs({ ring.bodyAt, ring.centre, ring.sparkAt, ring.glintAt, ring.featherAt }) do
				part:Destroy()
			end
			for _, ribbon in ipairs(ring.ribbons) do
				ribbon.part:Destroy()
			end
			rings[singlet] = nil
		end
	end
end

return QueenAura
