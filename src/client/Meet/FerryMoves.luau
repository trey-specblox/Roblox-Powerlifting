--!strict
--[[
	FerryMoves
	Client / Meet

	The Last Ferry set's own moves (References/Last Ferry Set Design.md), our own character Halden Reed's.

	NIGHT CROSSING (Legendary celebration, 9.4 s). Every step causes the next:
		knock    the bound oar drops upright into the right hand and knocks on the floor
		water    dark water spreads from the knock; the lantern, swinging on the oar, lights as it is taken down to the hip
		cloth    the sailcloth unwinds from the oar, runs down to the floor and winds round the lifter from the feet up
		still    wrapped to the chin; only the lantern glows through
		stroke   a lean, and one long pull on the oar: the cloth fills like a sail and lifts off over the head. The coat
		         (when it is owned and worn) and the glass blade are there
		wave     the stroke's wave runs across the back, rises, and leaves reeds and fireflies where it passed
		light    leaning on the oar, the lantern lifted to the crowd, a nod
		home     the water drains to the middle and takes the reeds, the oar and the coat with it

	PERFORMANCE: four live sheets (about 5,500 points; the sail for 3 of the seconds, the wave for 1.7), ten small models, two lights, four emitters, for nine seconds, on
	the screens of the players near.
]]

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local OutfitTuck = require(WorldFolder:WaitForChild("OutfitTuck"))
local SceneMesh = require(WorldFolder:WaitForChild("SceneMesh"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))

local V = Vector3.new
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local TAU = math.pi * 2

local DEEP, SHALLOW, FOAM = rgb(9, 34, 38), rgb(30, 92, 86), rgb(206, 232, 214)
local GLASSY = rgb(88, 178, 150)
local SAIL, SAIL_DARK, SAIL_LIT = rgb(214, 200, 164), rgb(140, 124, 92), rgb(255, 178, 74)
local AMBER = rgb(255, 186, 84)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local clamp01, ease, arrive, spring, mix, path = Tools.clamp01, Tools.ease, Tools.arrive, Tools.spring, Tools.mix, Tools.path
local emitter, spot, see = Tools.emitter, Tools.spot, Tools.see

-- How far the body reaches (as a smooth outline round it) at some heights, in `base`'s space: outline[height][angle].
local BODY_PARTS = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand",
	"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }
local ROUND = 48

local function outlineOf(figure: Model, base: CFrame, heights: number, top: number): { { Vector3 } }
	local boxes = {}
	for _, name in ipairs(BODY_PARTS) do
		local part = figure:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local at = base:ToObjectSpace(part.CFrame)
			local x, y, z = at.RightVector, at.UpVector, at.LookVector
			local s = part.Size / 2
			table.insert(boxes, { at = at.Position, half = V(math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
				math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
				math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z) })
		end
	end
	local rows: { { Vector3 } } = {}
	for h = 1, heights do
		local y = (h - 1) / (heights - 1) * top
		local support = {}
		for k = 0, ROUND - 1 do
			local a = k / ROUND * TAU
			local dx, dz = math.cos(a), math.sin(a)
			local far = 0.55
			for _, box in ipairs(boxes) do
				if math.abs(y - box.at.Y) < box.half.Y + 0.15 then
					far = math.max(far, box.at.X * dx + box.at.Z * dz + 0.94 * math.sqrt((box.half.X * dx) ^ 2 + (box.half.Z * dz) ^ 2))
				end
			end
			support[k] = far
		end
		local row = {}
		for k = 0, ROUND - 1 do
			local a = k / ROUND * TAU
			local here = support[k]
			local slope = (support[(k + 1) % ROUND] - support[(k - 1) % ROUND]) / (2 * TAU / ROUND)
			row[k + 1] = V(here * math.cos(a) - slope * math.sin(a), y, here * math.sin(a) + slope * math.cos(a))
		end
		rows[h] = row
	end
	-- (evened out up and down: a cloth spans from the chest to the hips, it does not follow every hollow)
	for _ = 1, 3 do
		local was = rows
		rows = table.clone(rows)
		for h = 1, heights do
			local up, down = was[math.min(h + 1, heights)], was[math.max(h - 1, 1)]
			local row = {}
			for k = 1, ROUND do
				local middle = (was[h][k] * 2 + up[k] + down[k]) / 4
				row[k] = V(middle.X, was[h][k].Y, middle.Z)
			end
			rows[h] = row
		end
	end
	return rows
end

local HEIGHTS = 22

-- The outline at height `y` (0..top) and turn `a` (radians), smooth between its points.
local function onOutline(rows: { { Vector3 } }, top: number, y: number, a: number): Vector3
	local h = clamp01(y / top) * (HEIGHTS - 1) + 1
	local h0 = math.min(math.floor(h), HEIGHTS - 1)
	local k = (a / TAU % 1) * ROUND
	local k0 = math.floor(k)
	local u, w = k - k0, h - h0
	local i, j = k0 % ROUND + 1, (k0 + 1) % ROUND + 1
	local low = rows[h0][i]:Lerp(rows[h0][j], u)
	local high = rows[h0 + 1][i]:Lerp(rows[h0 + 1][j], u)
	return low:Lerp(high, w)
end

-- The wave from the side, as tall as 1 and running toward +x: { where, how much of it is the lip }, evenly along it.
local WAVE_ROWS = 26
local WAVE: { { any } } = {}
do
	local keys = { V(-3.6, 0, 0), V(-2.4, 0.13, 0), V(-1.4, 0.42, 0), V(-0.6, 0.76, 0), V(-0.05, 0.96, 0.15), V(0.42, 1.0, 0.5), V(0.80, 0.88, 0.9),
		V(0.98, 0.66, 1), V(0.78, 0.72, 0.85), V(0.50, 0.74, 0.45), V(0.24, 0.60, 0.1), V(0.16, 0.36, 0), V(0.34, 0.12, 0), V(0.95, 0, 0) }
	for i = 1, WAVE_ROWS do
		local u = (i - 1) / (WAVE_ROWS - 1) * (#keys - 1) + 1
		local n = math.min(math.floor(u), #keys - 1)
		local f = u - n
		local a, b, c, d = keys[math.max(n - 1, 1)], keys[n], keys[n + 1], keys[math.min(n + 2, #keys)]
		local p = 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f * f * f)
		WAVE[i] = { p, clamp01(p.Z) }
	end
end

local FerryMoves = {}

-- The oar's own size (studs from its grip to its tip, at size 1) and where its rope and lantern are, from the grip's end.
local OAR_LONG, OAR_NECK, OAR_BLADE = 8.4, 4.9, 3.3

function FerryMoves.NightCrossing(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local rnd = Random.new(7)
	-- (`side` out from the shoulder joint, so it is as far from a wide body as from a narrow one)
	local wide = body.shoulderOut
	local function at(x: number, y: number, z: number): Vector3
		return base * V(x * k, y * k, z * k)
	end
	local right, ahead = base.RightVector, base.LookVector

	-- Everything in the scene.
	local oarSize = 0.86 * k
	local oar = context.prop("GlassOar", oarSize)
	local lantern = context.prop("Lantern", 0.80 * k)
	local lampPiece = lantern and lantern:FindFirstChild("Lantern_Light") :: BasePart?
	local lamp = lampPiece and lampPiece:FindFirstChildOfClass("PointLight")
	local blade = oar and oar:FindFirstChild("GlassOar_Blade") :: BasePart?
	local frames = 0
	local water = SceneMesh.new(34, 60, true, false, "Water")
	local wave = SceneMesh.new(WAVE_ROWS, 34, false, true, "Wave")
	if wave then
		wave.part.Material, wave.part.Color, wave.part.LocalTransparencyModifier = Enum.Material.Plastic, Color3.new(1, 1, 1), 1
		wave.part.CFrame = base
		wave.part.Parent = folder
	end
	local strip = SceneMesh.new(120, 2, false, true, "SailEnd")
	local cloth = SceneMesh.new(54, 38, true, true, "Sail")
	if water then
		water.part.Material, water.part.Color = Enum.Material.Plastic, Color3.new(1, 1, 1)
		water.part.CFrame = base
		water.part.Parent = folder
	end
	for _, sheet in ipairs({ strip or false, cloth or false } :: { any }) do
		if sheet then
			sheet.part.Material, sheet.part.Color = Enum.Material.Fabric, Color3.new(1, 1, 1)
			sheet.part.LocalTransparencyModifier = 1
			sheet.part.CFrame = base
			sheet.part.Parent = folder
		end
	end
	local RINGS, SPOKES, SPAN = 34, 60, 12.5
	local reeds: { any } = {}
	for i = 1, 13 do
		local x = mix(8.6, -8.6, (i - 1) / 12) + rnd:NextNumber(-0.35, 0.35)
		local model = context.prop(if i % 2 == 0 then "ReedsOne" else "ReedsTwo", 1)
		if model then
			local pieces = {}
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					table.insert(pieces, { part = d, size = d.Size, at = d.CFrame })
				end
			end
			see(model, 0)
			table.insert(reeds, { pieces = pieces, model = model, x = x, z = 4.6 + rnd:NextNumber(-0.9, 1.6) + math.abs(x) * -0.12,
				turn = rnd:NextNumber(0, TAU), size = rnd:NextNumber(0.8, 1.12), seed = rnd:NextNumber(0, 9), shown = false })
		end
	end
	local back = spot(folder, "Fireflies", V(17, 3.4, 3.4))
	back.CFrame = base * CFrame.new(0, 2.6 * k, 4.8)
	local flies = emitter(back, { Texture = SPARK, Color = ColorSequence.new(AMBER, rgb(255, 214, 130)), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.34), NumberSequenceKeypoint.new(0.45, 0.12),
			NumberSequenceKeypoint.new(0.7, 0.34), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1.8, 2.8), Speed = NumberRange.new(0.3, 1.1), SpreadAngle = Vector2.new(180, 180), Drag = 0.4,
		Acceleration = V(0, 0.5, 0) })
	local splash = spot(folder, "Splash")
	local function drops(parent: Instance, size: number): ParticleEmitter
		return emitter(parent, { Texture = SMOKE, Color = ColorSequence.new(FOAM, SHALLOW), LightEmission = 0.15, LightInfluence = 0.7,
			Size = NumberSequence.new(0.20 * size, 0.05), Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.45, 0.8),
			Speed = NumberRange.new(5 * size, 10 * size), SpreadAngle = Vector2.new(42, 42), Acceleration = V(0, -26, 0), Rotation = NumberRange.new(0, 360) })
	end
	local spray = drops(splash, k)
	local crestAt = spot(folder, "Crest", V(1.2, 0.4, 5.5))
	local crest = drops(crestAt, 1.1)
	local glowAt = spot(folder, "Glow")
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = AMBER, 13, 0, false
	glow.Parent = glowAt
	local trail: Trail? = nil
	if blade then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V(0, blade.Size.Y * 0.48, 0), V(0, -blade.Size.Y * 0.48, 0)
		a0.Parent, a1.Parent = blade, blade
		local made = Instance.new("Trail")
		made.Attachment0, made.Attachment1, made.Lifetime, made.LightEmission, made.Enabled = a0, a1, 0.28, 0.5, false
		made.Color = ColorSequence.new(rgb(168, 240, 214), rgb(60, 140, 120))
		made.Transparency = NumberSequence.new(0.45, 1)
		made.Parent = blade
		trail = made
	end

	-- Where the oar is: its tip (the blade's end) and its grip end. In base studs / k; x from the shoulder joint out.
	local s = wide / k
	local ox = s + 0.82 -- the upright oar stands this far out on the right
	local L = OAR_LONG * oarSize / k
	local tips = {
		{ 4.42, V(ox, L + 0.02, -0.75) }, { 4.62, V(ox + 0.12, L - 0.4, -2.6) }, { 4.82, V(ox + 0.1, 3.2, -6.0) }, { 5.00, V(ox + 0.1, 0.15, -5.0) },
		{ 5.35, V(ox + 0.35, -0.25, -1.4) }, { 5.72, V(ox + 0.5, 0.25, 3.0) }, { 6.05, V(ox + 1.0, 1.3, 3.9) }, { 6.55, V(ox + 2.3, 1.2, 1.4) },
		{ 7.0, V(ox + 0.75, 0.25, -0.5) }, { 7.25, V(ox + 0.6, 0.02, -0.55) },
	}
	local grips = {
		{ 4.42, V(ox, 0.02, -0.75) }, { 4.62, V(ox - 0.2, 0.5, 0.6) }, { 4.82, V(ox - 0.5, 3.0, 0.9) }, { 5.00, V(ox - 0.85, 5.35, -0.55) },
		{ 5.35, V(ox - 1.0, 5.75, -2.15) }, { 5.72, V(ox - 1.05, 5.1, -2.2) }, { 6.05, V(ox - 1.0, 5.9, -1.5) }, { 6.55, V(ox - 0.25, 7.2, -0.8) },
		{ 7.0, V(ox + 0.32, 7.2, -0.45) }, { 7.25, V(ox + 0.28, 7.2, -0.45) },
	}
	local function oarAt(t: number): (Vector3, Vector3)
		local tip, grip
		if t < 4.42 then
			-- (dropping in, a little past upright, and one knock)
			local fall = clamp01((t - 0.28) / 0.50)
			local y = 13 * (1 - fall * fall)
			local ring = if t > 0.78 then 0.06 * math.exp(-(t - 0.78) * 7) * math.abs(math.sin((t - 0.78) * 24)) else 0
			local lean = 0.10 * (1 - fall) + 0.05 * math.exp(-math.max(t - 0.78, 0) * 5) * math.sin(math.max(t - 0.78, 0) * 17)
			grip = V(ox, y + ring + 0.02, -0.75)
			tip = grip + V(lean, 1, lean * 0.5).Unit * L
		else
			tip, grip = path(tips, t), path(grips, t)
			-- (at the end it is drawn down with the water)
			local down = ease(8.55, 9.15, t) * 9
			tip -= V(0, down, 0)
			grip -= V(0, down, 0)
		end
		local way = (tip - grip).Unit
		return base * (grip * k), base:VectorToWorldSpace(way)
	end
	local function setOar(t: number): (Vector3, Vector3)
		local grip, way = oarAt(t)
		if oar then
			local middle = grip + way * OAR_LONG / 2 * oarSize
			-- (the model's own top is its grip; the flat of the blade faces the way it is pulled, the crowd when it stands)
			local up = -way
			local face = ahead - up * ahead:Dot(up)
			if face.Magnitude < 0.25 then
				face = -UP - up * -UP:Dot(up)
			end
			oar:PivotTo(CFrame.lookAlong(middle, face.Unit, up))
			see(oar, if t < 0.28 then 0 else 1 - ease(8.9, 9.1, t))
		end
		return grip, way
	end

	-- The cloth's way: round the bound blade, down to the floor in front, then round the body from the feet up.
	local head0 = figure:FindFirstChild("Head")
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any
	local headPart = figure:FindFirstChild("Head") :: BasePart?
	local top = body.shoulder + 0.62 * k
	local outline: { { Vector3 } }? = nil
	local chestRest = Vector3.zero
	local TURNS_OAR, TURNS_BODY = 7, 6
	local WRAP_FROM = -0.9
	local CLOTH_FILLS = 3.86
	-- The wrapped shape: round the arms and legs with room to spare, closing over the shoulders to a collar at the chin.
	local function cocoonOf(): { { Vector3 } }
		local shoulders = 0
		for _, name in ipairs({ "LeftUpperArm", "RightUpperArm" }) do
			local arm = figure:FindFirstChild(name)
			if arm and arm:IsA("BasePart") then
				shoulders = math.max(shoulders, base:PointToObjectSpace(arm.Position).Y + arm.Size.Y * 0.5)
			end
		end
		local neck = Vector3.zero
		if headPart then
			local at0 = base:PointToObjectSpace(headPart.Position)
			neck = V(at0.X, 0, at0.Z)
			top = at0.Y - headPart.Size.Y * 0.40
		end
		local rows = outlineOf(figure, base, HEIGHTS, top)
		local from = math.min(shoulders, top) - 0.32 * k
		for h, row in ipairs(rows) do
			local y = (h - 1) / (HEIGHTS - 1) * top
			local over = clamp01((y - from) / (top - from))
			local close = 1 - math.sqrt(1 - over * over)
			for c, p in ipairs(row) do
				local flat = V(p.X, 0, p.Z)
				local wideAt = flat + flat.Unit * 0.20 * k
				local a = (c - 1) / ROUND * TAU
				local collar = neck + V(math.cos(a) * 0.98 * k, 0, math.sin(a) * 0.98 * k)
				local here = wideAt:Lerp(collar, close)
				row[c] = V(here.X, y, here.Z)
			end
		end
		return rows
	end
	local ON_OAR = 0.5
	local function onOar(u: number, grip: Vector3, way: Vector3): (Vector3, Vector3)
		-- (u 0 at the blade's tip .. 1 at the neck), in base's space
		local long = mix(OAR_LONG - 0.05, OAR_NECK, u) * oarSize
		local a = u * TURNS_OAR * TAU
		local g, w = base:PointToObjectSpace(grip), base:VectorToObjectSpace(way)
		local x = w:Cross(V(0, 0, 1)).Unit
		local z = w:Cross(x)
		local belly = math.sin(math.pi * clamp01(1 - u * 0.92)) ^ 0.7
		return g + w * long + (x * math.cos(a) * (0.13 + 0.36 * belly) + z * math.sin(a) * (0.13 + 0.10 * belly)) * oarSize, w
	end

	-- Where the lantern is.
	local hipSpot: Vector3? = nil
	local pelvis = figure:FindFirstChild("LowerTorso") :: BasePart?
	local lifted = at(-s - 0.85, 5.75, -2.0)

	local function lanternAt(t: number, grip: Vector3, way: Vector3): Vector3
		local hung = grip + way * (OAR_NECK - 0.25) * oarSize + ahead * 0.34 * k
		-- (on the belt, in front of the left hip; drawn in out of the cloth's way while that is closed)
		local pelvisAt = if pelvis then pelvis.CFrame else base * CFrame.new(0, body.hip, 0)
		local size = if pelvis then pelvis.Size else V(2, 1, 1)
		local inside = ease(2.75, 3.05, t) * (1 - ease(4.02, 4.16, t))
		local hip = pelvisAt * V(-size.X * 0.5 - mix(0.42, -0.3, inside) * k, size.Y * 0.2, -size.Z * 0.5 - mix(0.16, -0.7, inside) * k)
		local mid = at(-0.2, 4.0, -2.1)
		local taken = ease(1.32, 1.64, t)
		local home = ease(1.60, 1.98, t)
		local spotNow = hung:Lerp(mid, taken):Lerp(hip, home)
		if t > 6.2 then
			spotNow = path({ { 6.2, hip }, { 6.75, at(-s - 0.35, 4.3, -1.9) }, { 7.35, lifted }, { 8.35, lifted }, { 8.95, at(-s - 0.3, 3.0, -1.2) } }, t)
		end
		return spotNow
	end

	local coatOn = false
	local letGo = false
	local reached = false
	local flown = 0 -- (fireflies owed)
	local splashed = 0

	local function step(t: number, dt: number)
		local breath = math.sin(t * 2.2)
		local grip, way = setOar(t)
		-- What the body does ------------------------------------------------------------------------
		local look = ease(0, 0.25, t) * (1 - ease(0.55, 0.78, t)) -- (up, at the oar coming down)
		local dip = math.exp(-((t - 0.88) / 0.13) ^ 2) -- (the knees give as it lands)
		local reachOver = ease(1.05, 1.38, t) * (1 - ease(1.62, 2.05, t))
		local wrap = ease(1.95, 2.2, t) * (1 - ease(4.24, 4.52, t))
		local lean = ease(4.46, 4.92, t) * (1 - ease(4.98, 5.55, t))
		local pull = ease(5.0, 5.62, t) * (1 - ease(5.9, 6.75, t))
		local rest = ease(6.5, 7.25, t) * (1 - ease(8.5, 9.0, t))
		local nod = math.sin(math.pi * clamp01((t - 7.75) / 0.62)) ^ 2
		local still = 1 - ease(3.7, 3.95, t) * (1 - ease(4.3, 4.4, t))
		local step1 = ease(0.02, 0.40, t)
		local out = mix(body.hipOut, body.hipOut + 0.42 * k, step1) * (1 - 0.35 * wrap)
		local lunge = ease(4.45, 4.85, t) * (1 - ease(6.1, 6.7, t))
		out = mix(out, body.hipOut + 0.55 * k, lunge)
		local crouch = (0.10 * dip + 0.05 * step1 + 0.05 * wrap + 0.42 * lean + 0.34 * pull + 0.04 * rest) * k
		body:hips(V((0.10 * rest + 0.06 * lean) * k, -crouch, (-0.42 * lean + 0.34 * pull) * k),
			2 * dip + 20 * lean - 9 * pull, -10 * lean + 14 * pull - 4 * rest, -2.5 * rest)
		body:spine(V(3 * look - 4 * dip - 17 * lean + 11 * pull + 1.2 * breath * still, -24 * reachOver - 9 * lean + 18 * pull, 0),
			V(26 * look - 6 * dip - 12 * reachOver + 14 * lean - 4 * pull - 15 * wrap * (1 - ease(3.0, 3.6, t)) + 6 * rest - 20 * nod,
				-16 * look - 22 * reachOver + 8 * lean - 16 * pull + 6 * rest, 0))
		local ankleLift = math.sin(math.pi * step1) * 0.18 * k * (if step1 < 1 then 1 else 0)
		body:foot("Right", base * V(out, 0, (-0.75 * lunge) * k), 0, 12)
		body:foot("Left", base * V(-out, 0, (0.55 * lunge) * k), ankleLift, 12, 24 * lean)

		-- The face: up in wonder, eyes shut in the cloth, teeth set for the stroke, and glad in the light.
		if t < 1.9 then
			SceneFigure.face(face, "calm", "gasp", 0.55 * look)
		elseif t < 4.5 then
			SceneFigure.face(face, "calm", "settled", ease(2.7, 3.2, t) * (1 - ease(4.2, 4.4, t)))
		elseif t < 6.1 then
			SceneFigure.face(face, "calm", "grit", ease(4.5, 4.8, t) * (1 - ease(5.7, 6.1, t)))
		else
			SceneFigure.face(face, "calm", "joy", 0.85 * ease(6.5, 7.2, t) * (1 - ease(8.7, 9.2, t)))
		end

		-- The right hand: up for the oar, round it, let go for the cloth, and back on it for the stroke.
		local down, outward = -UP, right
		-- (the hand waits there and closes as the shaft drops through it; in the stroke, blade down, it is counted from the
		-- grip end that is up then)
		local catching = at(ox, 3.77, -0.75)
		local onShaft = if t < 4.42 then catching else catching:Lerp(grip + way * mix(3.75, 2.75, ease(4.46, 4.82, t)) * k, ease(4.40, 4.50, t))
		body:hold("Right", onShaft, if t < 0.80 then UP else way, -right * 0.8 + ahead * 0.35, outward * 0.8 + down * 0.8 - ahead * 0.5, 1)
		-- Both arms down along the sides while the cloth goes round.
		if wrap > 0 then
			for _, side in ipairs({ "Right", "Left" }) do
				local o = if side == "Right" then right else -right
				local spotDown = base * V((wide + 0.30 * k) * (if side == "Right" then 1 else -1), (body.shoulder - 2.28 * k), -0.30 * k)
				body:hand(side, spotDown, o * 0.6 - ahead, down + ahead * 0.25, -o, wrap)
			end
		end
		body:shape("Right", if (t > 0.72 and t < 1.98) or (t > 4.40 and t < 8.75) then "Grip" else nil)

		-- The left hand: across for the lantern, to the hip with it; the top of the oar; then the lantern up to the crowd.
		local lampSpot = lanternAt(t, grip, way)
		local hand = ease(1.0, 1.36, t) * (1 - ease(1.94, 2.18, t))
		if t > 5.8 then
			hand = ease(6.02, 6.3, t) * (1 - ease(8.8, 9.1, t))
		end
		local onTop = ease(4.50, 4.80, t) * (1 - ease(5.88, 6.12, t))
		if onTop > 0 then
			body:hold("Left", grip + way * 1.45 * oarSize, right + ahead * 0.2, down * 0.9 + way * 0.3, -right * 0.6 + ahead * 0.3 + down * 0.9, onTop)
		end
		if hand > 0 then
			local ringTop = lampSpot + UP * 0.03 * k
			body:hold("Left", ringTop, right * 0.9 + ahead * 0.35, down, -right * 0.8 + down * 0.9, hand, "Lamp")
		end
		body:shape("Left", if (t > 1.32 and t < 1.98) or (t > 4.68 and t < 5.95) or (t > 6.22 and t < 8.85) then "Grip" else nil)

		-- The lantern --------------------------------------------------------------------------------
		if lantern then
			local push = if t < 1.35 then math.exp(-math.max(t - 0.78, 0) * 1.6) * 0.42 * math.sin(math.max(t - 0.78, 0) * 9)
				else 0.05 * math.sin(t * 4.1) + 0.16 * math.sin(math.pi * clamp01((t - 6.3) / 1.4)) * math.sin(t * 7)
			lantern:PivotTo(CFrame.new(lampSpot) * base.Rotation * CFrame.Angles(push * 0.6, 0, push))
			local shown = if t < 0.28 then 0 elseif t > 8.85 then 1 - ease(8.85, 9.15, t) else 1
			see(lantern, shown)
			local lit = ease(0.95, 1.5, t) * (1 - ease(8.75, 9.1, t))
			local flicker = 1 + 0.10 * math.sin(t * 13) + 0.06 * math.sin(t * 31)
			if lamp then
				lamp.Range, lamp.Brightness = 15 * k, 2.1 * lit * flicker * (1 + 0.9 * rest)
			end
			if lampPiece then
				lampPiece.Material = if lit > 0.05 then Enum.Material.Neon else Enum.Material.Glass
				lampPiece.Color = rgb(70, 60, 48):Lerp(Color3.new(1, 1, 1), lit)
			end
		end

		-- The water ----------------------------------------------------------------------------------
		frames += 1
		local spread = arrive(0.80, 2.35, t) * (1 - ease(8.25, 9.2, t))
		if water then
			local reach = SPAN * spread
			water.part.LocalTransparencyModifier = if spread < 0.01 then 1 else 0
			if spread >= 0.01 then
				local from = base:PointToObjectSpace(at(ox, 0, -0.75)) * (1 - ease(0.8, 2.6, t))
				local drain = ease(8.25, 9.2, t)
				local crestX = mix(10.5, -10.5, ease(5.45, 7.15, t))
				local rise = math.sin(math.pi * clamp01((t - 5.45) / 1.72)) ^ 0.8 * 5.3
				-- (slow water: drawn anew every second frame, every third while the cloth is moving too)
				for i = 1, if frames % (if t > 2.03 and t < 5.25 then 3 else 2) == 0 then RINGS else 0 do
					local r = ((i - 1) / (RINGS - 1)) ^ 0.85 * reach
					for c = 1, SPOKES do
						local a = -(c - 1) / SPOKES * TAU - drain * (2.6 - 1.6 * r / SPAN)
						local x, z = from.X + math.cos(a) * r, from.Z + math.sin(a) * r
						local edge = 1 - (i - 1) / (RINGS - 1)
						-- (rings from the knock, a slow swell, thin at the rim)
						local knock = math.sin(r * 2.4 - (t - 0.8) * 9) * math.exp(-r * 0.12) * math.exp(-math.max(t - 0.8, 0) * 1.1) * 0.16
						local swell = 0.045 * math.sin(x * 0.9 + t * 1.7) + 0.04 * math.sin(z * 1.25 - t * 1.3 + x * 0.4)
						local y = 0.05 + math.min(1, edge * 6) * (0.20 + knock + swell) * (1 - drain * 0.4)
						local colour = DEEP:Lerp(SHALLOW, clamp01((swell + knock) * 5 + 0.25))
						local foam = clamp01(knock * 4 - 0.25)
						if edge < 0.10 then
							foam = (0.30 + 0.22 * math.sin(a * 9 + t * 1.5) + 0.16 * math.sin(a * 23 - t * 2.3)) * (if i == RINGS then 0.4 else 1)
						end
						-- (thin bright lines running outward: the river's skin)
						local line = math.sin(r * 2.1 - t * 2.6 + 0.9 * math.sin(a * 3 + r * 0.5) + 0.5 * math.sin(a * 7 - t))
						foam = math.max(foam, clamp01((line - 0.80) * 2.2) * 0.42 * math.min(1, edge * 5))
						-- (the bow wave of the stroke)
						local stroke = math.sin(math.pi * clamp01((t - 5.0) / 0.9))
						if stroke > 0 then
							local bz = path(tips, t)
							local d = (V(x, 0, z) - V(bz.X * k, 0, bz.Z * k)).Magnitude
							y += 0.55 * stroke * math.exp(-(d / 1.1) ^ 2)
							foam = math.max(foam, stroke * math.exp(-(d / 1.3) ^ 2) * (0.55 + 0.35 * math.sin(a * 11 + r * 5 - t * 9)))
						end
						-- (the wave draws the water up ahead of it and leaves it white behind)
						if rise > 0.02 then
							local band = ease(2.2 * k, 3.6 * k, z) * (1 - ease(8.5, 11, z))
							local d = x - crestX
							y += rise * 0.06 * math.exp(-(d / 2.2) ^ 2) * band
							if d > 0 then
								foam = math.max(foam, band * math.exp(-d / 3.2) * clamp01(rise / 2) * (0.55 + 0.45 * math.sin(z * 3.1 + x * 2.3)) * 0.9)
							end
						end
						if drain > 0 then
							y -= drain * 0.5 * math.exp(-r * 0.6)
						end
						water:set(i, c, V(x, y, z))
						water:colour(i, c, colour:Lerp(FOAM, foam))
					end
				end
				-- The wave itself: its own sheet, a long back, a lip that curls over and a hollow face, streaked with foam.
				if wave then
					local live = rise > 0.05
					wave.part.LocalTransparencyModifier = if live then 0 else 1
					if live then
						local curl = ease(0.25, 0.85, clamp01((t - 5.45) / 1.72) * 1.35)
						for c = 1, wave.cols do
							local w = (c - 1) / (wave.cols - 1)
							local tall = rise * math.sin(math.pi * mix(0.06, 0.94, w)) ^ 0.7 * (1 + 0.05 * math.sin(w * 17 + t * 5))
							local z = mix(3.1 * k, 10.5, w)
							local bow = (w - 0.3) ^ 2 * 2.6
							for i = 1, wave.rows do
								local p, lip = WAVE[i][1], WAVE[i][2]
								local forward = p.X - 0.55 * lip * (1 - curl)
								local up = p.Y + 0.22 * lip * (1 - curl)
								local x = crestX - forward * tall * 0.78 + bow
								local y = 0.06 + up * tall
								wave:set(i, c, V(x, y, z))
								local streak = 0.5 + 0.5 * math.sin(c * 2.4 + math.sin(i * 0.5 + t * 6) * 1.2)
								local colour = DEEP:Lerp(SHALLOW, clamp01(p.Y * 1.1)):Lerp(GLASSY, clamp01((p.Y - 0.55) * 1.6) * 0.75)
								local foam = clamp01(lip * 1.15 + 0.10 * math.sin(c * 3.7 + t * 9))
								foam = math.max(foam, streak * 0.42 * clamp01(p.Y * 1.4))
								wave:colour(i, c, colour:Lerp(FOAM, clamp01(foam)))
							end
						end
					end
				end
				crestAt.CFrame = base * CFrame.new(crestX - 0.7 * rise, 0.3 + rise * 0.8, 6.2)
				if rise > 1.2 then
					splashed += dt * 95
					local n = math.floor(splashed)
					splashed -= n
					if n > 0 and n < 20 then
						crest:Emit(n)
					end
				end
			end
		end
		-- (the stroke throws water up, and so does the knock a little)
		if t > 5.0 and t < 5.75 and dt > 0 then
			splash.CFrame = CFrame.new(base * (path(tips, t) * k)) * CFrame.new(0, 0.2, 0)
			spray:Emit(math.clamp(math.floor(dt * 190), 1, 8))
		elseif t > 0.79 and not reached then
			reached = true
			splash.CFrame = CFrame.new(at(ox, 0.1, -0.75))
			spray:Emit(16)
		end
		if trail then
			trail.Enabled = t > 4.42 and t < 6.0
		end

		-- The cloth ----------------------------------------------------------------------------------
		if t > 2.0 and outline == nil and wrap > 0.9 then
			outline = cocoonOf()
			local rest = body:chest().Position
			chestRest = base:PointToObjectSpace(rest)
			hipSpot = base * (onOutline(outline :: any, top, body.hip + 0.55 * k, -TAU * 0.36) * 0.98)
		end
		if strip then
			-- (off the oar, down past the hands and into the wrap at the feet; its end follows it round)
			local head = if t < 1.70 then ON_OAR else mix(ON_OAR, 1, ease(1.62, 2.12, t))
			local tail = ease(2.2, 3.45, t)
			strip.part.LocalTransparencyModifier = if t < 0.28 or t > 3.42 then 1 else 0
			if t < 3.45 then
				local feet = if outline then onOutline(outline, top, 0.45 * k, WRAP_FROM) * 1.02 else V(0.75 * k, 0.45 * k, -1.35 * k)
				for i = 1, strip.rows do
					local u = mix(math.min(tail, head - 0.002), head, (i - 1) / (strip.rows - 1))
					local middle: Vector3, across: Vector3
					local half: number
					local shade = 0
					if u <= ON_OAR then
						local p, w = onOar(u / ON_OAR, grip, way)
						middle, across, half = p, w, 0.30 * oarSize
						shade = 0.18 * math.sin(u * 160)
					else
						local v = (u - ON_OAR) / (1 - ON_OAR)
						local from, w = onOar(1, grip, way)
						local mid1 = V(ox * k, 3.2 * k, -2.3 * k)
						local mid2 = V((ox + 0.3) * k, 0.8 * k, -2.9 * k)
						local q = 1 - v
						middle = from * q ^ 3 + mid1 * 3 * q * q * v + mid2 * 3 * q * v * v + feet * v ^ 3
						middle += V(0.12 * math.sin(v * 9 - t * 8), 0.05 * math.sin(v * 13 - t * 11), 0.16 * math.sin(v * 7 - t * 9)) * math.sin(math.pi * v) * k
						across = w:Lerp(V(0.2, 1, 0), v).Unit
						half = mix(0.30 * oarSize, 0.46 * k, v)
						shade = 0.2 * math.sin(v * 9 - t * 8)
					end
					local colour = SAIL:Lerp(SAIL_DARK, clamp01(0.2 + shade))
					strip:set(i, 1, middle - across * half)
					strip:set(i, 2, middle + across * half)
					strip:colour(i, 1, colour:Lerp(SAIL_DARK, 0.35))
					strip:colour(i, 2, colour)
				end
			end
		end
		if cloth then
			local wound = ease(2.02, 3.46, t) * 0.35 + clamp01((t - 2.02) / 1.44) * 0.65 -- (even, with a soft stop)
			local shown = outline ~= nil and t > 2.03 and t < 5.25
			cloth.part.LocalTransparencyModifier = if shown then ease(4.9, 5.22, t) else 1
			-- (wound and still, it is only looked after now and then)
			if shown and outline and (t < 3.50 or t > CLOTH_FILLS or frames % 4 == 1) then
				local recolour = frames % 2 == 1
				local front = wound * (TURNS_BODY + 0.98)
				local fill = ease(CLOTH_FILLS, CLOTH_FILLS + 0.24, t)
				local lampIn = if hipSpot then base:PointToObjectSpace(hipSpot) else Vector3.zero
				local glowing = ease(2.9, 3.55, t) * (1 - ease(4.2, 4.5, t)) * (0.92 + 0.08 * math.sin(t * 13))
				-- (it goes with the chest as that leans)
				local moved = base:PointToObjectSpace(body:chest().Position) - chestRest
				local pitch = top / TURNS_BODY
				local rows, cols = cloth.rows, cloth.cols
				for c = 1, cols do
					local a = WRAP_FROM - (c - 1) / cols * TAU
					local turn = (c - 1) / cols
					local layer = math.floor(front - turn)
					local reach = if front < turn then 0 else math.min(top, pitch * (layer + turn) + pitch * 1.12) - (if front > TURNS_BODY + 0.9 then 0 else 0.30 * math.cos(a) * wide)
					local fresh = math.exp(-math.max(front - turn - layer, 0) * 7) * (if layer >= TURNS_BODY then 0 else 1)
					for i = 1, rows do
						local v = (i - 1) / (rows - 1)
						local y = math.min(v * top, reach)
						local p = onOutline(outline, top, y, a)
						-- (the turns slant across the front, each a little differently, as a wound cloth does)
						local q = ((y + 0.30 * p.X + 0.10 * k * math.sin(a * 2 + 0.6)) / pitch - turn) % 1
						local flat = V(p.X, 0, p.Z)
						local outWay = if flat.Magnitude > 0.01 then flat.Unit else V(0, 0, -1)
						-- (each turn lies over the one below; soft creases run up it)
						local crease = math.sin(a * 7 + y * 2.3) * 0.5 + math.sin(a * 12 - y * 3.1) * 0.35
						local off = 0.13 * (1 - q) * (1 - q) + 0.02 * crease
						if y > reach - pitch * 1.12 then
							off += 0.42 * fresh * (0.6 + 0.4 * math.sin(t * 26))
						end
						local rise = 0
						local back = 0
						if fill > 0 then
							local go = clamp01((t - CLOTH_FILLS - 0.18 - (1 - v) * 0.18) / 0.85)
							local up = go * go * (2 - go)
							off += fill * (0.60 + 0.08 * math.sin(t * 23 + a * 3 + y * 2)) + up * (0.9 + 0.35 * math.sin(a * 2 + 1))
							off += up * 0.34 * math.sin(y * 2.6 - t * 15 + a * 2)
							rise = up * (12.5 + 0.8 * math.sin(a * 3 + t * 6))
							back = up * up * 5.5
						end
						local at3 = p + outWay * off * k + V(0, rise * k, back * k)
						if t > 4.0 then
							at3 += moved * math.min(y / chestRest.Y, 1.25) * (1 - clamp01(rise / 3))
						end
						cloth:set(i, c, at3)
						if not recolour then
							continue
						end
						local lit = 0
						if glowing > 0.01 then
							lit = math.exp(-((p - lampIn).Magnitude / k / 1.25) ^ 2) * glowing
						end
						local under = clamp01((q - 0.72) / 0.28)
						local shade = clamp01(0.30 - 0.20 * crease + 0.75 * under * under)
						cloth:colour(i, c, SAIL:Lerp(SAIL_DARK, shade):Lerp(SAIL_LIT, clamp01(lit * 1.1)))
					end
				end
			end
		end
		-- (the light inside the cloth, then on the reeds)
		if hipSpot and t < 4.9 then
			glowAt.Position = hipSpot + ahead * 1.6
			glow.Brightness = 1.3 * ease(3.2, 3.95, t) * (1 - ease(4.6, 4.9, t))
		else
			glowAt.CFrame = base * CFrame.new(0, 2.5, 4.4)
			glow.Range = 16
			glow.Brightness = 1.5 * ease(6.0, 7.2, t) * (1 - ease(8.2, 8.8, t))
		end
		-- The coat, made ready inside the cloth.
		local coat = t > CLOTH_FILLS + 0.32 and t < 9.0
		if coat ~= coatOn then
			coatOn = coat
			OutfitTuck.show(figure, coat)
		end
		-- (it goes off him as fireflies, not in a blink)
		if coat and t > 8.6 then
			OutfitTuck.fade(figure, 1 - ease(8.62, 8.98, t))
			if not letGo then
				letGo = true
				flies:Emit(22)
			end
		end

		-- The reeds and the fireflies -----------------------------------------------------------------
		local crestX = mix(10.5, -10.5, ease(5.45, 7.15, t))
		for _, reed in ipairs(reeds) do
			local born: number? = reed.born
			if t < 5.4 then
				reed.born = nil
				born = nil
			elseif born == nil and crestX < reed.x - 0.4 then
				reed.born = t
				born = t
			end
			local grown = if born then spring(born, born + 0.62, t) * (1 - ease(8.35, 8.95, t)) else 0
			if (grown > 0.01) ~= reed.shown then
				reed.shown = grown > 0.01
				see(reed.model, if reed.shown then 1 else 0)
			end
			if reed.shown then
				local sway = 0.05 * math.sin(t * 1.9 + reed.seed) + (if born then 0.32 * math.exp(-(t - born) * 2.4) * math.sin((t - born) * 7) else 0)
				local size = reed.size * math.max(grown, 0.02)
				local foot = base * CFrame.new(reed.x, 0, reed.z) * CFrame.Angles(0, 0, sway) * CFrame.Angles(0, reed.turn, 0)
				for _, piece in ipairs(reed.pieces) do
					local tall = V(reed.size * mix(0.6, 1, clamp01(grown)), size, reed.size * mix(0.6, 1, clamp01(grown)))
					piece.part.Size = piece.size * tall
					piece.part.CFrame = foot * (piece.at.Rotation + piece.at.Position * tall)
				end
			end
		end
		if t > 6.0 and t < 7.7 then
			flown += dt * 26
			local n = math.floor(flown)
			flown -= n
			if n > 0 then
				flies:Emit(math.min(n, 6))
			end
		end
	end

	--[[
		ONE camera move: low and close on the knock, slowly round to the front as the cloth goes up, back and up as the sail
		opens so the wave has room, then in again on the raised lantern.
	]]
	local function view(t: number): (Vector3, Vector3)
		local round = mix(34, 6, ease(0.3, 4.4, t)) - 20 * ease(4.6, 8.4, t)
		local far = mix(10.4, 9.6, ease(0.2, 3.9, t)) -- (the whole head in, under the film bars)
		far = mix(far, 13.4, ease(4.0, 5.5, t))
		far = mix(far, 9.4, ease(6.5, 8.6, t))
		local high = mix(2.0, 3.7, ease(0.4, 3.8, t))
		high = mix(high, 4.6, ease(4.0, 5.6, t))
		high = mix(high, 4.3, ease(6.5, 8.4, t))
		local a = math.rad(round)
		local eye = base * V(math.sin(a) * far * k, high * k, -math.cos(a) * far * k)
		local lookHigh = 3.75
		return eye, base * V(0, lookHigh * k, 0)
	end

	local function clean()
		OutfitTuck.show(figure, false)
		if water then
			water:destroy()
		end
		if cloth then
			cloth:destroy()
		end
		if strip then
			strip:destroy()
		end
		if wave then
			wave:destroy()
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean }
end

return FerryMoves
