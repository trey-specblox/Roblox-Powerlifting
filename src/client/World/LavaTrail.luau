--!strict
--[[
	LavaTrail
	Client / World

	THE FLOOR MELTS UNDER THE WHOLE LAVA SET (user 2026-12-30: "add like a little lava trail or something to the lava set, i feel like
	its too anticlimactic. just give it something cool"). For whoever wears all of it (belt, singlet, knee sleeves, wrist wraps):

		walking    every step leaves a molten footprint: white-hot, then orange cracks in black crust, then cold and gone
		standing   the floor cracks open round their feet and glows, slowly breathing; it cools when they walk off
		landing    a big cracked splash and a burst of embers
		always     a molten drop falls off them now and then

	It all lies on the floor and stays where it was made, so it never covers the lifter and is never dragged along.

	The two pictures (a sole, a round patch; crust and glow each) are drawn here once, 64 pixels wide, so nothing is downloaded.
	PERFORMANCE: the nearest 4 wearers (1 on a phone or a slow picture), at most PRINTS pieces on the floor, each a plain part
	with two pictures, changed ten times a second (GearGlow's loop calls `saw` and `step`). One ray a step.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local KitchenConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("KitchenConfig"))
local AuraPace = require(script.Parent:WaitForChild("AuraPace"))

local LavaTrail = {}

local WHOLE = { "MuscleBelt", "MuscleSinglet", "LeftKneeSleeve", "RightKneeSleeve", "LeftWristWrap", "RightWristWrap" }
local WEARERS, WEARERS_SMALL = 4, 1
local PRINTS, PRINTS_SMALL = 44, 14
local LIFE, LIFE_SMALL = 5, 3
local SPLASH_LIFE = 6
local STRIDE = 2.7 -- studs between two footprints, for a body of the usual height
local STANDS_AFTER = 0.7
local OVER_THE_FLOOR = 0.035
local EMBER = "rbxasset://textures/particles/sparkles_main.dds"

type Picture = { crust: Content, glow: Content }
type Print = { part: Part, crust: Decal, glow: Decal, embers: ParticleEmitter, kind: string, born: number, life: number, busy: boolean, size: Vector3 }
type Wearer = { seen: { [string]: number }, last: Vector3?, left: boolean, stood: number, air: boolean, pool: Print?, open: number, drips: ParticleEmitter? }

local wearers: { [Model]: Wearer } = {}
local prints: { Print } = {}
local pictures: { [string]: Picture }? = nil
local failed = false
local folder: Folder? = nil
local hiss: Sound? = nil

-- ------------------------------------------------------------------ the pictures

local function smooth(from: number, to: number, x: number): number
	local u = math.clamp((x - from) / (to - from), 0, 1)
	return u * u * (3 - 2 * u)
end

-- How deep a point is inside a shoe's sole (above 0: inside), x across -1..1, y along -1 (heel) .. 1 (toe).
local function sole(x: number, y: number): number
	local toe = 1 - math.sqrt(((x - 0.04) / 0.86) ^ 2 + ((y - 0.38) / 0.58) ^ 2)
	local heel = 1 - math.sqrt((x / 0.66) ^ 2 + ((y + 0.6) / 0.36) ^ 2)
	local middle = if math.abs(y + 0.2) < 0.45 then 0.55 - math.abs(x - 0.02) else -1
	return math.max(toe, heel, middle * 0.8)
end

local function patch(x: number, y: number): number
	return 0.92 - math.sqrt(x * x + y * y)
end

local function draw(wide: number, tall: number, shape: (number, number) -> number, cells: number, seed: number): Picture
	local random = Random.new(seed)
	local down = math.max(1, math.floor(cells * tall / wide + 0.5))
	local points: { { Vector2 } } = {}
	for cy = 0, down + 1 do
		points[cy] = {}
		for cx = 0, cells + 1 do
			points[cy][cx] = Vector2.new(cx - 0.5 + random:NextNumber(-0.42, 0.42), cy - 0.5 + random:NextNumber(-0.42, 0.42))
		end
	end
	local crust, glow = buffer.create(wide * tall * 4), buffer.create(wide * tall * 4)
	for py = 0, tall - 1 do
		for px = 0, wide - 1 do
			local at = (py * wide + px) * 4
			local u, v = (px + 0.5) / wide, (py + 0.5) / tall
			local rough = math.noise(u * 7, v * 7 * tall / wide, seed) * 0.2
			-- (the picture's top is the toe)
			local deep = shape((u * 2 - 1) * 1.18, (1 - v * 2) * 1.12) + rough
			local here = Vector2.new(u * cells, v * down)
			local first, second = 9, 9
			local cx, cy = math.floor(here.X) + 1, math.floor(here.Y) + 1
			for y = math.max(0, cy - 1), math.min(down + 1, cy + 1) do
				for x = math.max(0, cx - 1), math.min(cells + 1, cx + 1) do
					local away = (points[y][x] - here).Magnitude
					if away < first then
						first, second = away, first
					elseif away < second then
						second = away
					end
				end
			end
			local inside = smooth(0, 0.1, deep)
			local crack = 1 - smooth(0.03, 0.2, second - first)
			local rim = smooth(-0.16, 0.02, deep) * (1 - smooth(0.02, 0.16, deep))
			local grain = 22 + math.floor(12 * math.noise(px * 0.31, py * 0.31, seed + 3) + 10 * smooth(0.2, 0.6, second - first))
			buffer.writeu8(crust, at, grain + 5)
			buffer.writeu8(crust, at + 1, grain)
			buffer.writeu8(crust, at + 2, grain)
			buffer.writeu8(crust, at + 3, math.floor(255 * inside + 0.5))
			for channel = 0, 2 do
				buffer.writeu8(glow, at + channel, 255)
			end
			buffer.writeu8(glow, at + 3, math.floor(255 * math.clamp(math.max(crack * inside, rim * 0.75), 0, 1) + 0.5))
		end
	end
	local function content(pixels: buffer): Content
		local image = (AssetService :: any):CreateEditableImage({ Size = Vector2.new(wide, tall) })
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(wide, tall), pixels)
		return Content.fromObject(image)
	end
	return { crust = content(crust), glow = content(glow) }
end

local function getPictures(): { [string]: Picture }?
	if pictures == nil and not failed then
		local ok, made = pcall(function(): any
			return { Left = draw(56, 104, sole, 3, 11), Right = draw(56, 104, function(x, y)
				return sole(-x, y)
			end, 3, 23), Patch = draw(96, 96, patch, 6, 5) }
		end)
		if ok then
			pictures = made
		else
			-- (no pictures on this device: no trail, everything else as it was)
			failed = true
			warn("[LavaTrail] " .. tostring(made))
		end
	end
	return pictures
end

-- ------------------------------------------------------------------ the pieces on the floor

local function newPrint(): Print
	local where = folder
	if where == nil then
		where = Instance.new("Folder")
		where.Name = "LavaTrail"
		where.Parent = Workspace
		folder = where
	end
	local part = Instance.new("Part")
	part.Name = "LavaPrint"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	local function layer(z: number): Decal
		local decal = Instance.new("Decal")
		decal.Face, decal.ZIndex, decal.Transparency = Enum.NormalId.Top, z, 1
		decal.Parent = part
		return decal
	end
	local crust, glow = layer(1), layer(2)
	local embers = Instance.new("ParticleEmitter")
	embers.Texture, embers.LightEmission, embers.Rate = EMBER, 1, 0
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 200, 100), Color3.fromRGB(255, 60, 10))
	embers.Size = NumberSequence.new(0.16, 0)
	embers.Lifetime, embers.Speed = NumberRange.new(0.6, 1.3), NumberRange.new(1, 3)
	embers.SpreadAngle, embers.Drag = Vector2.new(35, 35), 1.2
	embers.Acceleration = Vector3.new(0, 1.5, 0)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = part
	part.Parent = where
	return { part = part, crust = crust, glow = glow, embers = embers, kind = "", born = 0, life = 1, busy = false, size = Vector3.zero }
end

-- A free piece, or the oldest one that nobody stands on.
local function take(most: number): Print?
	local oldest: Print? = nil
	for _, one in ipairs(prints) do
		if not one.busy then
			return one
		elseif one.life < math.huge and (oldest == nil or one.born < oldest.born) then
			oldest = one
		end
	end
	if #prints < most then
		local one = newPrint()
		table.insert(prints, one)
		return one
	end
	return oldest
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.IgnoreWater = true

local function floorUnder(from: Vector3, reach: number, figure: Model): RaycastResult?
	rays.FilterDescendantsInstances = if folder then { figure, folder } else { figure }
	local hit = Workspace:Raycast(from, Vector3.new(0, -reach, 0), rays)
	-- (level ground only, and never on somebody else)
	if hit and hit.Normal.Y > 0.8 and hit.Instance:FindFirstAncestorOfClass("Model") ~= nil then
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			return nil
		end
	end
	return if hit and hit.Normal.Y > 0.8 then hit else nil
end

local function lay(kind: string, hit: RaycastResult, facing: Vector3, wide: number, long: number, life: number, most: number): Print?
	local set = getPictures()
	local one = if set then take(most) else nil
	if set == nil or one == nil then
		return nil
	end
	local flat = facing - hit.Normal * facing:Dot(hit.Normal)
	if flat.Magnitude < 0.01 then
		flat = Vector3.zAxis
	end
	if one.kind ~= kind then
		one.kind = kind
		one.crust.TextureContent, one.glow.TextureContent = set[kind].crust, set[kind].glow
	end
	one.size = Vector3.new(wide, 0.05, long)
	one.part.Size = one.size
	-- (each a hair higher than the last few, so two over each other never flicker)
	local lift = OVER_THE_FLOOR + (table.find(prints, one) :: number) % 8 * 0.003
	one.part.CFrame = CFrame.lookAlong(hit.Position + hit.Normal * (lift - 0.025), flat.Unit, hit.Normal)
	one.born, one.life, one.busy = os.clock(), life, true
	return one
end

local WHITE, ORANGE, RED = Color3.new(4.2, 2.6, 0.9), Color3.new(3.2, 0.95, 0.12), Color3.new(0.9, 0.09, 0.02)
local HOT = 0.035
-- `age` 0..1 of its life.
local function cool(one: Print, age: number)
	one.glow.Color3 = if age < HOT then WHITE:Lerp(ORANGE, age / HOT) else ORANGE:Lerp(RED, smooth(HOT, 0.75, age))
	one.glow.Transparency = smooth(0.5, 0.85, age)
	one.crust.Transparency = math.max(1 - smooth(-HOT, HOT, age), smooth(0.7, 1, age))
end

local function free(one: Print)
	one.busy = false
	one.crust.Transparency, one.glow.Transparency = 1, 1
end

-- ------------------------------------------------------------------ the wearers

local function dripsOn(figure: Model): ParticleEmitter?
	local hips = figure:FindFirstChild("LowerTorso")
	if hips == nil then
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "LavaDrips"
	e.Texture, e.LightEmission, e.LightInfluence, e.Brightness, e.Rate = EMBER, 0.8, 0, 3, 0
	e.Color = ColorSequence.new(Color3.fromRGB(255, 176, 60), Color3.fromRGB(255, 70, 10))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.25, 0.26), NumberSequenceKeypoint.new(1, 0.18) })
	e.Lifetime, e.Speed = NumberRange.new(0.42, 0.55), NumberRange.new(0, 0.6)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, -26, 0)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Parent = hips
	return e
end

-- A piece of the set that shows on `figure` now (GearGlow found it).
function LavaTrail.saw(figure: Model, piece: string)
	local one = wearers[figure]
	if one == nil then
		one = { seen = {}, last = nil, left = false, stood = 0, air = false, pool = nil, open = 0, drips = nil }
		wearers[figure] = one
	end
	one.seen[piece] = os.clock()
end

local function letGo(one: Wearer)
	local pool = one.pool
	if pool then
		-- (it cools where it is)
		pool.born, pool.life = os.clock() - 0.12 * 3, 3
		one.pool, one.open = nil, 0
	end
end

local function wearsAll(one: Wearer, now: number): boolean
	for _, piece in ipairs(WHOLE) do
		if now - (one.seen[piece] or -1) > 0.5 then
			return false
		end
	end
	return true
end

local function stepWearer(figure: Model, one: Wearer, now: number, small: boolean, moving: { BasePart })
	local root = figure:FindFirstChild("HumanoidRootPart") or figure:FindFirstChild("UpperTorso")
	local foot = figure:FindFirstChild("LeftFoot")
	local leg = figure:FindFirstChild("LeftLowerLeg")
	if root == nil or not root:IsA("BasePart") or foot == nil or not foot:IsA("BasePart") or leg == nil or not leg:IsA("BasePart") then
		return
	end
	local most, life = if small then PRINTS_SMALL else PRINTS, if small then LIFE_SMALL else LIFE
	local size = math.clamp(root.Size.Y / 2, 0.7, 1.8)
	local at = root.Position
	local how = AuraPace.how(figure)
	local facing = root.CFrame.LookVector
	local reach = 5.5 * size
	if one.drips == nil or one.drips.Parent == nil then
		one.drips = dripsOn(figure)
	end
	if one.drips and math.random() < 0.14 then
		one.drips:Emit(1)
	end
	if how == "air" then
		one.air = true
		letGo(one)
		return
	elseif how == "sit" then
		letGo(one)
		one.last = at
		return
	end
	if one.air then
		-- LANDED
		local hit = floorUnder(at, reach, figure)
		if hit == nil then
			return -- (still on the way down)
		end
		one.air, one.last, one.stood = false, at, 0
		local splash = lay("Patch", hit, facing, 5.2 * size, 5.2 * size, SPLASH_LIFE, most)
		if splash then
			splash.embers:Emit(if small then 8 else 18)
		end
		return
	end
	local last = one.last
	if last == nil or (at - last).Magnitude > 20 then
		one.last = at
		return
	end
	local way = Vector3.new(at.X - last.X, 0, at.Z - last.Z)
	if how == "walk" then
		table.insert(moving, root)
	end
	if way.Magnitude >= STRIDE * size then
		letGo(one)
		one.stood = 0
		one.last = at
		one.left = not one.left
		local side = way.Unit:Cross(Vector3.yAxis) * (if one.left then -0.55 else 0.55) * size
		local hit = floorUnder(at + side - way.Unit * 0.6 * size, reach, figure)
		if hit then
			local step = lay(if one.left then "Left" else "Right", hit, way.Unit, math.max(foot.Size.X * 1.6, 1.25 * size), math.max(foot.Size.Z * 1.6, 2.3 * size), life, most)
			if step then
				step.embers:Emit(if small then 1 else 3)
			end
		end
	elseif how == "still" then
		one.stood += 0.1
		-- (not in a lift or at a machine: only the lifter there)
		local busy = figure:GetAttribute("MeetLift") ~= nil or figure:GetAttribute("StationPose") ~= nil
		if busy then
			letGo(one)
		elseif one.pool == nil and one.stood > STANDS_AFTER then
			local hit = floorUnder(at, reach, figure)
			if hit then
				one.pool = lay("Patch", hit, facing, 4.6 * size, 4.6 * size, math.huge, most)
				one.open = 0
				if one.pool then
					one.pool.embers:Emit(if small then 3 else 8)
				end
			end
		end
		local pool = one.pool
		if pool then
			one.open = math.min(1, one.open + 0.14)
			local open = 1 - (1 - one.open) ^ 3
			pool.part.Size = Vector3.new(pool.size.X * (0.25 + 0.75 * open), 0.05, pool.size.Z * (0.25 + 0.75 * open))
			local breath = 0.5 + 0.5 * math.sin(now * 1.7)
			pool.glow.Color3 = WHITE:Lerp(ORANGE, math.min(1, one.open * 1.4)):Lerp(RED, 0.4 * breath * one.open)
			pool.glow.Transparency = 0.05 + 0.25 * breath * one.open
			pool.crust.Transparency = 1 - math.min(1, one.open * 2)
			if math.random() < 0.12 then
				pool.embers:Emit(1)
			end
		end
	end
end

-- The hiss of the floor under whoever walks nearest. One sound for all of them, never loud.
local function sound(moving: { BasePart }, eye: Vector3)
	local nearest: BasePart?, away = nil, 32
	for _, root in ipairs(moving) do
		local far = (root.Position - eye).Magnitude
		if far < away then
			nearest, away = root, far
		end
	end
	local s = hiss
	if s == nil then
		if nearest == nil then
			return
		end
		s = Instance.new("Sound")
		s.Name, s.SoundId, s.Looped, s.Volume = "LavaHiss", KitchenConfig.Sounds.Sizzle, true, 0
		s.PlaybackSpeed = 0.8
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 8, 40
		hiss = s
	end
	local want = if nearest then 0.1 else 0
	if nearest and s.Parent ~= nearest then
		s.Parent = nearest
	end
	if s.Parent == nil then
		hiss = nil
		return
	end
	s.Volume += (want - s.Volume) * 0.35
	if want > 0 and not s.Playing then
		s:Play()
	elseif want == 0 and s.Playing and s.Volume < 0.004 then
		s:Stop()
	end
end

-- Ten times a second, after every `saw`.
function LavaTrail.step(eye: Vector3)
	local now = os.clock()
	local small = AuraPace.isTight()
	local moving: { BasePart } = {}
	for figure, one in pairs(wearers) do
		if not figure:IsDescendantOf(Workspace) or not wearsAll(one, now) then
			letGo(one)
			if one.drips then
				one.drips:Destroy()
				one.drips = nil
			end
			wearers[figure] = nil
			continue
		end
		local share, place = AuraPace.share(figure)
		if share > 0 and place <= (if small then WEARERS_SMALL else WEARERS) then
			stepWearer(figure, one, now, small, moving)
		else
			letGo(one)
			one.last = nil
		end
	end
	for _, one in ipairs(prints) do
		if one.busy and one.life < math.huge then
			local age = (now - one.born) / one.life
			if age >= 1 then
				free(one)
			else
				cool(one, age)
			end
		end
	end
	sound(moving, eye)
end

return LavaTrail
