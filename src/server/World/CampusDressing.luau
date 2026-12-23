--!strict
--[[
	CampusDressing
	Server / World

	Dresses the campus outside, campus master plan v4 "the circle" (2026-12-03, user: "Approve plan v4"; CampusConfig
	has the plan; CampusGround lays the ground first). StarterGymBuilder calls build() after CampusGround. In
	Workspace.CampusDressing:
	  - street lamps on both edges of the ring promenade, along both spokes and the gym walks, and along the coastal
	    promenade's inner edge (real light only on the ring's outer edge and the spokes: CampusConfig.Lamps, the light
	    budget; the other lamps' glass still glows);
	  - benches (two seats each) with a bin on the park side of the ring facing it, and on the coastal promenade's sea
	    side facing the sea; flower beds along the gym's front; way-finding fingerposts by the ring;
	  - PLANNED trees only (user: "The random trees are extremely out of place"): a ring just outside the ring promenade
	    and a ring in the park, both with gaps at every path, wedge and door; the gym gardens' trees;
	  - the strongman equipment on Strongman Beach (the old shed's models; the stands, platforms and banners come in
	    stage 4).
	Every spot is checked against the ground's paths, plazas, wedges and the buildings, so nothing stands on a path or
	in front of a door. Models come from Campus_02, Campus_Trees and the strongman props (StarterGymConfig.PropAssets,
	via RoomProps.propCopy: every piece is decor). Leaves get see-through SurfaceAppearances from
	ServerStorage.CampusLooks; bark gets the Campus_Bark MaterialVariant. Trunks, lamp posts, benches, bins and the
	strongman equipment get invisible colliders. Visual only (no game state). Returns a summary for the Output.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))

local CampusDressing = {}

local R = CampusConfig.Ring
local G = CampusConfig.Ground
local H = G.heights
local C = R.centre

-- ---------------------------------------------------------------------------------------------- the circle

local function unit(angle: number): Vector3
	local a = math.rad(angle)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end

local function at(angle: number, radius: number): Vector3
	return C + unit(angle) * radius
end

local function angleOf(x: number, z: number): number
	return math.deg(math.atan2(x - C.X, z - C.Z))
end

local function radiusOf(x: number, z: number): number
	return (Vector2.new(x, z) - Vector2.new(C.X, C.Z)).Magnitude
end

-- The difference between two angles, -180..180.
local function angleDiff(a: number, b: number): number
	return (a - b + 180) % 360 - 180
end

local function ringZ(x: number, radius: number): number
	return C.Z + math.sqrt(math.max(0, radius * radius - x * x))
end

-- Distance from (x, z) to the segment a-b (flat).
local function segmentDistance(x: number, z: number, a: Vector3, b: Vector3): number
	local p, s0, s1 = Vector2.new(x, z), Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
	local d = s1 - s0
	local t = math.clamp((p - s0):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
	return (p - (s0 + d * t)).Magnitude
end

-- ---------------------------------------------------------------------------------------------- what is where

type Segment = { a: Vector3, b: Vector3, half: number }
local segments: { Segment } = {}

-- The straight paths CampusGround lays (the same numbers), for keeping things off them.
local function collectSegments()
	table.clear(segments)
	local walkZ = G.gymWalkZ
	local junctionX = math.tan(math.rad(G.spokeAngle)) * (walkZ - C.Z)
	for _, s in ipairs({ -1, 1 }) do
		table.insert(segments, { a = at(s * G.spokeAngle, R.ringOuter), b = at(s * G.spokeAngle, R.promenadeInner),
			half = G.spokeWidth / 2 })
		table.insert(segments, { a = Vector3.new(s * 80, 0, walkZ), b = Vector3.new(s * junctionX, 0, walkZ),
			half = G.gymWalkWidth / 2 })
		table.insert(segments, { a = Vector3.new(s * G.gymSideX, 0, walkZ),
			b = Vector3.new(s * G.gymSideX, 0, ringZ(G.gymSideX, R.lawnRadius)), half = G.gymWalkWidth / 2 })
		table.insert(segments, { a = Vector3.new(s * 64, 0, G.sideDoorZ), b = Vector3.new(s * R.loopInner, 0, G.sideDoorZ),
			half = G.parkLinkWidth / 2 })
	end
	for _, a in ipairs(G.parkLinkAngles) do
		table.insert(segments, { a = at(a, R.loopOuter), b = at(a, R.ringInner), half = G.parkLinkWidth / 2 })
	end
	table.insert(segments, { a = at(180, R.districtFront), b = at(180, R.lawnRadius + 80), half = G.terminalPathWidth / 2 })
	for _, a in ipairs(G.stepAngles) do
		table.insert(segments, { a = at(a, R.promenadeOuter), b = at(a, R.lawnRadius), half = G.spokeWidth / 2 })
	end
end

-- A district building's footprint test (its rectangle behind its front, facing the middle).
local function inDistrictBuilding(x: number, z: number, margin: number): boolean
	for _, dist in ipairs(CampusConfig.Districts) do
		if not dist.future then
			local u = unit(dist.angle)
			local t = Vector3.new(u.Z, 0, -u.X)
			local v = Vector3.new(x, 0, z) - C
			local along, across = v:Dot(u), v:Dot(t)
			local front = dist.front or R.districtFront -- (each building's own front since the 2026-12-07 resize)
			if along >= front - margin and along <= front + dist.depth + margin
				and math.abs(across) <= dist.width / 2 + margin then
				return true
			end
		end
	end
	return false
end

-- True when (x, z) is on a path, plaza, wedge or promenade, or within `margin` of one.
local function onGround(x: number, z: number, margin: number): boolean
	local r = radiusOf(x, z)
	if (r >= R.ringInner - margin and r <= R.ringOuter + margin) or (r >= R.loopInner - margin and r <= R.loopOuter + margin)
		or (r >= R.promenadeInner - margin and r <= R.promenadeOuter + margin) then
		return true
	end
	local f = G.forecourt
	if math.abs(x) <= f.x1 + margin and z <= f.z1 + margin and z >= ringZ(math.min(math.abs(x), R.ringOuter), R.ringOuter) - margin then
		return true
	end
	if math.abs(x) <= G.plaza.x1 + margin and z <= C.Z + R.ringInner and z >= G.plaza.z1 - margin then
		return true
	end
	local a = angleOf(x, z)
	for _, dist in ipairs(CampusConfig.Districts) do
		local u = unit(dist.angle)
		local along = (Vector3.new(x, 0, z) - C):Dot(u)
		if math.abs(angleDiff(a, dist.angle)) <= R.wedgeHalfAngle + math.deg(margin / math.max(r, 1))
			and r >= R.ringOuter - margin and along <= R.districtFront + margin then
			return true
		end
	end
	for _, seg in ipairs(segments) do
		if segmentDistance(x, z, seg.a, seg.b) <= seg.half + margin then
			return true
		end
	end
	return false
end

local function inBuilding(x: number, z: number, margin: number): boolean
	for _, b in ipairs(CampusConfig.Buildings) do
		if x >= b.x0 - margin and x <= b.x1 + margin and z >= b.z0 - margin and z <= b.z1 + margin then
			return true
		end
	end
	return inDistrictBuilding(x, z, margin)
end

-- ---------------------------------------------------------------------------------------------- placing

local looks: Folder? = nil
local counts: { [string]: number } = {}

local function leafLook(kind: string, deep: boolean): SurfaceAppearance?
	if looks == nil then
		return nil
	end
	local name = if kind == "Needles" then "NeedleCards" elseif deep then "LeafCardsDeep" else "LeafCards"
	local found = (looks :: Folder):FindFirstChild(name) or (looks :: Folder):FindFirstChild("LeafCards")
	return if found and found:IsA("SurfaceAppearance") then found else nil
end

-- Leaves and needles see-through, bark textured.
local function treat(copy: Model, deep: boolean)
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("MeshPart") then
			local piece = string.match(d.Name, "_(%a+)$")
			if piece == "Leaves" or piece == "Needles" then
				local look = leafLook(piece :: string, deep)
				if look then
					for _, old in ipairs(d:GetChildren()) do
						if old:IsA("SurfaceAppearance") then
							old:Destroy()
						end
					end
					look:Clone().Parent = d
					d.CastShadow = true
				end
			elseif piece == "Bark" then
				d.Material = Enum.Material.Wood
				d.MaterialVariant = "Campus_Bark"
			end
		end
	end
end

-- A painted copy of `item` with its pivot (bottom centre) at `cf`, in `parent`; nil when its model did not load.
local function place(parent: Instance, item: string, colourway: number, cf: CFrame, scale: number?, deep: boolean?): Model?
	local copy = RoomProps.propCopy(item, colourway)
	if copy == nil then
		return nil
	end
	if scale and scale ~= 1 then
		copy:ScaleTo(scale)
	end
	copy:PivotTo(cf)
	treat(copy, deep == true)
	copy.Parent = parent
	counts[item] = (counts[item] or 0) + 1
	return copy
end

-- An invisible solid box (or upright cylinder) so players do not walk through a trunk, post or bench.
local function collider(parent: Instance, cf: CFrame, size: Vector3, round: boolean?)
	local part = Instance.new("Part")
	part.Name = "Collider"
	part.Anchored = true
	part.Transparency = 1
	part.CanQuery = false
	part.CastShadow = false
	if round then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.X)
		part.CFrame = cf * CFrame.new(0, size.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = size
		part.CFrame = cf * CFrame.new(0, size.Y / 2, 0)
	end
	part.Parent = parent
end

-- A CFrame at (x, y, z) whose front (-Z) looks along `dir` (flat).
local function facing(x: number, y: number, z: number, dir: Vector3): CFrame
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-3 then
		return CFrame.new(x, y, z)
	end
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + flat.Unit)
end

local lampSpots: { Vector2 } = {}
local litLamps = 0

-- True when (x, z) is within the turning sweep of a Champions Walk barbell (it floats over each board, 10 long, and
-- turns: radius 5.1, plus a lamp's head). (Studio 2026-12-03: the ring's inner lamps at x +-63.5 stood 4.2 from the
-- first stations' barbells, which swung through the pole and banner.)
local WALK_CLEAR = 7
local function nearWalkBarbell(x: number, z: number): boolean
	local W = CampusConfig.ChampionsWalk
	if W == nil then
		return false
	end
	local spot = Vector2.new(x, z)
	if (spot - Vector2.new(W.centre.board.X, W.centre.board.Z)).Magnitude < WALK_CLEAR then
		return true
	end
	for _, bz in ipairs(W.stationZ) do
		for _, side in ipairs({ -1, 1 }) do
			if (spot - Vector2.new(side * W.boardX, bz)).Magnitude < WALK_CLEAR then
				return true
			end
		end
	end
	return false
end

-- A street lamp at (x, y, z), its banner along `along`; only `lit` lamps get a real light.
local function lamp(parent: Instance, x: number, y: number, z: number, along: Vector3, lit: boolean)
	if nearWalkBarbell(x, z) then
		return
	end
	for _, p in ipairs(lampSpots) do
		if (p - Vector2.new(x, z)).Magnitude < 10 then
			return
		end
	end
	local copy = place(parent, "StreetLamp", 1 + (#lampSpots % 4), facing(x, y, z, Vector3.new(along.Z, 0, -along.X)))
	if copy == nil then
		return
	end
	table.insert(lampSpots, Vector2.new(x, z))
	local glass = copy:FindFirstChild("StreetLamp_Glass", true)
	if lit and glass and glass:IsA("BasePart") then
		litLamps += 1
		local cfg = CampusConfig.Lamps.light
		local light = Instance.new("PointLight")
		light.Range = cfg.range
		light.Brightness = cfg.brightness
		light.Color = cfg.color
		light.Shadows = false
		light.Parent = glass
	end
	collider(parent, CFrame.new(x, y, z), Vector3.new(1.4, 10, 1.4))
end

local benchCount = 0

-- A bench at `cf` (its front toward `cf`'s -Z) with two seats, and a bin beside it.
local function bench(parent: Instance, cf: CFrame, colourway: number)
	if place(parent, "ParkBench", colourway, cf) == nil then
		return
	end
	benchCount += 1
	collider(parent, cf * CFrame.new(0, 0, 0.2), Vector3.new(7.4, 1.8, 2.0))
	for _, side in ipairs({ -1.8, 1.8 }) do
		local seat = Instance.new("Seat")
		seat.Name = "BenchSeat"
		seat.Anchored = true
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CastShadow = false
		seat.Size = Vector3.new(3, 0.4, 1.8)
		seat.CFrame = cf * CFrame.new(side, 1.95, -0.1)
		seat.Parent = parent
	end
	local binCf = cf * CFrame.new(5, 0, 0)
	if place(parent, "LitterBin", 1 + benchCount % 2, binCf) then
		collider(parent, CFrame.new(binCf.Position), Vector3.new(2, 3.2, 2), true)
	end
end

-- A way-finding post with an arrow to each of the four nearest destinations more than 20 studs away.
local function fingerpost(parent: Instance, x: number, z: number)
	if place(parent, "Fingerpost", 1, CFrame.new(x, 0, z)) == nil then
		return
	end
	collider(parent, CFrame.new(x, 0, z), Vector3.new(0.8, 9, 0.8))
	local targets = {}
	for _, dest in ipairs(CampusConfig.Destinations) do
		local dist = (Vector2.new(dest.x, dest.z) - Vector2.new(x, z)).Magnitude
		if dist > 20 then
			table.insert(targets, { dest = dest, dist = dist })
		end
	end
	table.sort(targets, function(p, q)
		return p.dist < q.dist
	end)
	for i = 1, math.min(4, #targets) do
		local dest = targets[i].dest
		local dir = Vector3.new(dest.x - x, 0, dest.z - z).Unit
		-- The board's point is its -X (the importer turns the file round): RightVector = -dir points it at the place.
		local centre = Vector3.new(x, 10.0 - i * 1.45, z) + dir * 3.4
		local arrow = place(parent, "FingerArrow", 1, CFrame.fromMatrix(centre, -dir, Vector3.yAxis))
		local board = arrow and arrow:FindFirstChild("FingerArrow_Board", true)
		local sign = CampusConfig.FingerpostSigns[dest.text] or 0
		if board and board:IsA("BasePart") and sign ~= 0 then
			-- the name as a picture (Decal): no world screen for fixed text (performance pass 2026-12-20)
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local picture = Instance.new("Decal")
				picture.Name = "Sign"
				picture.Face = face
				picture.Texture = "rbxassetid://" .. tostring(sign)
				picture.Parent = board
			end
		elseif board and board:IsA("BasePart") then
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local gui = Instance.new("SurfaceGui")
				gui.Face = face
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 50
				gui.LightInfluence = 0.6
				gui.Parent = board
				local label = Instance.new("TextLabel")
				label.BackgroundTransparency = 1
				label.Size = UDim2.new(0.8, 0, 0.7, 0)
				label.Position = UDim2.new(0.1, 0, 0.15, 0)
				label.Text = dest.text
				label.TextScaled = true
				label.TextColor3 = Color3.fromRGB(245, 245, 240)
				label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
				label.Parent = gui
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------- planting

local treeSpots: { Vector2 } = {}

-- A tree whose trunk stands at (x, y, z), turned `yaw` degrees, scaled.
local function tree(parent: Instance, kind: string, x: number, y: number, z: number, yaw: number, scale: number,
	deep: boolean): boolean
	local trunk = CampusConfig.Trees.trunks[kind]
	local turn = CFrame.Angles(0, math.rad(yaw), 0)
	local offset = turn:VectorToWorldSpace(Vector3.new(trunk.dx, 0, trunk.dz)) * scale
	if place(parent, kind, 1, CFrame.new(x - offset.X, y, z - offset.Z) * turn, scale, deep) == nil then
		return false
	end
	local r = trunk.radius * scale
	collider(parent, CFrame.new(x, y, z), Vector3.new(2 * r + 0.2, CampusConfig.Trees.trunkColliderHeight, 2 * r + 0.2), true)
	table.insert(treeSpots, Vector2.new(x, z))
	return true
end

-- For the Community Center (CommunityCentre.luau, built after build()): a painted copy of a campus model with its
-- leaves see-through, and a tree with its trunk's hidden block.
function CampusDressing.plant(parent: Instance, item: string, colourway: number, cf: CFrame, scale: number?): Model?
	return place(parent, item, colourway, cf, scale, false)
end

function CampusDressing.plantTree(parent: Instance, kind: string, x: number, y: number, z: number, yaw: number,
	scale: number): boolean
	return tree(parent, kind, x, y, z, yaw, scale, false)
end

local function treeFree(x: number, z: number, clear: number): boolean
	for _, p in ipairs(treeSpots) do
		if (p - Vector2.new(x, z)).Magnitude < 12 then
			return false
		end
	end
	for _, p in ipairs(lampSpots) do
		if (p - Vector2.new(x, z)).Magnitude < 5 then
			return false
		end
	end
	return not onGround(x, z, clear) and not inBuilding(x, z, 6) and radiusOf(x, z) < R.promenadeInner - 6
end

-- How far a tree of this kind may shift from its planned spot to keep its crown out of a building.
local CROWN_SHIFTS = { 0, 4, 8, 12, 16, 20 }

--[[
	The planned spot `p`, or the nearest one straight out from the middle where the tree's whole CROWN stays outside
	every building (user 2026-12-23: leaves came through the gym's back wall: the trunks were checked, 6 studs clear,
	but a shade tree's crown reaches 23). Nil when none is free: that tree is left out.
]]
local function crownSpot(p: Vector3, kind: string, scale: number, clear: number): Vector3?
	local crown = CampusConfig.Trees.crowns[kind] * scale
	local out = Vector3.new(p.X - C.X, 0, p.Z - C.Z).Unit
	for _, shift in ipairs(CROWN_SHIFTS) do
		local q = p + out * shift
		if not inBuilding(q.X, q.Z, crown) and treeFree(q.X, q.Z, clear) then
			return q
		end
	end
	return nil
end

local function plantTrees(parent: Instance): number
	local cfg = CampusConfig.Trees
	local planted = 0
	for k = 0, 359, cfg.ringSpacingDeg do
		local p = at(k + cfg.ringSpacingDeg / 2, cfg.ringRadius)
		local q = crownSpot(p, "RoundTree", 1, cfg.clearOfPaths)
		if q and tree(parent, "RoundTree", q.X, 0, q.Z, k * 7 % 360, 1, k % 20 == 0) then
			planted += 1
		end
	end
	for k = 0, 359, cfg.parkSpacingDeg do
		local p = at(k + cfg.parkSpacingDeg / 2, cfg.parkRadius)
		local q = crownSpot(p, "RoundTree", 0.75, 2)
		if q and tree(parent, "RoundTree", q.X, 0, q.Z, k * 11 % 360, 0.75, false) then
			planted += 1
		end
	end
	for k = 0, 359, cfg.coastSpacingDeg do
		local p = at(k, cfg.coastRadius)
		local kind = if k % 3 == 0 then "PineTree" else "ShadeTree"
		local q = crownSpot(p, kind, 1.05, cfg.clearOfPaths + 2)
		if q and tree(parent, kind, q.X, 0, q.Z, k * 13 % 360, 1.05, k % 2 == 0) then
			planted += 1
		end
	end
	for i, g in ipairs(cfg.gardens) do
		local x, z, kind, scale = g[1] :: number, g[2] :: number, g[3] :: string, g[4] :: number
		local q = crownSpot(Vector3.new(x, 0, z), kind, scale, cfg.clearOfPaths)
		if q and tree(parent, kind, q.X, 0, q.Z, i * 53 % 360, scale, i % 2 == 0) then
			planted += 1
		end
	end
	return planted
end

local function flowerBed(parent: Instance, x: number, z: number, yaw: number, colourway: number)
	if place(parent, "FlowerBed", 1, CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)) then
		place(parent, "BedPlants", 1, CFrame.new(x, 0.25, z) * CFrame.Angles(0, math.rad((yaw + (colourway % 2) * 180) % 360), 0))
	end
end

-- ---------------------------------------------------------------------------------------------- furniture

local function lampsAndBenches(parent: Instance)
	local L = CampusConfig.Lamps
	-- The ring promenade: lamps on the lawn just outside each edge, wherever no path or plaza joins.
	for k = 0, 359, L.ringSpacingDeg do
		for _, spec in ipairs({ { R.ringInner - 2, false }, { R.ringOuter + 2, L.litRingOuter } }) do
			local p = at(k, spec[1] :: number)
			if not onGround(p.X, p.Z, 1.5) and not inBuilding(p.X, p.Z, 2) then
				lamp(parent, p.X, 0, p.Z, Vector3.new(unit(k).Z, 0, -unit(k).X), spec[2] :: boolean)
			end
		end
	end
	-- Along both sides of the spokes and the gym walks.
	for _, s in ipairs({ -1, 1 }) do
		local a, b = at(s * G.spokeAngle, R.ringOuter + 10), at(s * G.spokeAngle, R.promenadeInner - 10)
		local along = (b - a).Unit
		local side = Vector3.new(along.Z, 0, -along.X) * (G.spokeWidth / 2 + 1.6)
		local n = math.floor((b - a).Magnitude / L.pathSpacing)
		for k = 0, n do
			local p = a + along * (k * (b - a).Magnitude / math.max(n, 1))
			for _, sgn in ipairs({ -1, 1 }) do
				local q = p + side * sgn
				if not onGround(q.X, q.Z, 0.5) and not inBuilding(q.X, q.Z, 2) then
					lamp(parent, q.X, 0, q.Z, along, L.litSpokes)
				end
			end
		end
		-- (the gym walk's lamps stand on its far side from the gym, between the flower beds' line and the lawn)
		for x = 90, 190, L.pathSpacing do
			local z = G.gymWalkZ - G.gymWalkWidth / 2 - 1.6
			if not onGround(s * x, z, 0.5) then
				lamp(parent, s * x, 0, z, Vector3.xAxis, false)
			end
		end
	end
	-- The coastal promenade: lamps on its inner edge (unlit), benches facing the sea on the verge outside it.
	for k = 0, 359, L.promenadeSpacingDeg do
		local p = at(k, R.promenadeInner + 4)
		local clearOfSteps = true
		for _, seg in ipairs(segments) do
			if segmentDistance(p.X, p.Z, seg.a, seg.b) < seg.half + 3 then
				clearOfSteps = false
			end
		end
		if clearOfSteps then
			lamp(parent, p.X, H.main, p.Z, Vector3.new(unit(k).Z, 0, -unit(k).X), false)
		end
	end
	local B = CampusConfig.Benches
	for k = 0, 359, B.promenadeSpacingDeg do
		local a = k + B.promenadeSpacingDeg / 2
		local p = at(a, (R.promenadeOuter + R.lawnRadius) / 2)
		if not onGround(p.X, p.Z, 3) then
			bench(parent, facing(p.X, 0, p.Z, -unit(a)) * CFrame.Angles(0, math.pi, 0), 1 + k % 3)
		end
	end
	-- The park side of the ring: benches facing the ring (their backs to the park's trees).
	for k = 0, 359, B.ringSpacingDeg do
		local a = k + B.ringSpacingDeg / 2
		local p = at(a, R.ringInner - 4)
		if not onGround(p.X, p.Z, 3) and not inBuilding(p.X, p.Z, 2) then
			bench(parent, facing(p.X, 0, p.Z, unit(a)), 1 + k % 3)
		end
	end
end

-- The strongman equipment on the beach (the old shed's models), each with a hidden block.
local function strongmanBeach(parent: Instance): number
	local sb = CampusConfig.StrongmanBeach
	local middle = at(sb.angle, sb.radius)
	local out = unit(sb.angle)
	local across = Vector3.new(-out.Z, 0, out.X) -- to the right looking out to sea
	local function spot(a: number, o: number): Vector3
		return Vector3.new(middle.X, H.sand, middle.Z) + across * a + out * o
	end
	local placed = 0
	for _, e in ipairs(sb.equipment) do
		local p = spot(e.across, e.out)
		local copy = place(parent, e.item, e.colourway, facing(p.X, p.Y, p.Z, -out) * CFrame.Angles(0, math.rad(e.yaw), 0))
		if copy then
			placed += 1
			local box, size = copy:GetBoundingBox()
			local block = Instance.new("Part")
			block.Name = "Collider"
			block.Anchored = true
			block.Transparency = 1
			block.CanQuery = false
			block.CastShadow = false
			block.Size = size
			block.CFrame = box
			block.Parent = parent
		end
	end
	-- A stone on each atlas stand.
	for _, st in ipairs(sb.atlasStones) do
		local p = spot(st.across, st.out)
		local stand = RoomProps.propCopy("AtlasStand", 1)
		local standTop = 0
		if stand then
			local _, size = stand:GetBoundingBox()
			standTop = size.Y
			stand:Destroy()
		end
		if place(parent, "AtlasStone", 1, CFrame.new(p.X, p.Y + standTop, p.Z), st.scale) then
			placed += 1
		end
	end
	return placed
end

-- ---------------------------------------------------------------------------------------------- build

function CampusDressing.build(): string
	local existing = Workspace:FindFirstChild("CampusDressing")
	if existing then
		existing:Destroy() -- (only ever our own folder: built again on a restart of the builder)
	end
	local folder = Instance.new("Folder")
	folder.Name = "CampusDressing"
	looks = ServerStorage:FindFirstChild("CampusLooks") :: Folder?
	counts = {}
	lampSpots = {}
	treeSpots = {}
	litLamps, benchCount = 0, 0
	collectSegments()

	local furniture = Instance.new("Folder")
	furniture.Name = "StreetFurniture"
	furniture.Parent = folder
	local planting = Instance.new("Folder")
	planting.Name = "Planting"
	planting.Parent = folder
	local beach = Instance.new("Folder")
	beach.Name = "StrongmanBeach"
	beach.Parent = folder

	local front = CampusConfig.GymFront
	for i, x in ipairs(front.bedXs) do
		flowerBed(planting, x, front.bedZ, 0, i)
	end
	lampsAndBenches(furniture)
	for _, f in ipairs(CampusConfig.Fingerposts) do
		local p = at(f.angle, f.radius)
		fingerpost(furniture, p.X, p.Z)
	end
	local trees = plantTrees(planting)
	local equipment = strongmanBeach(beach)

	folder.Parent = Workspace
	local parts = {}
	for item, n in pairs(counts) do
		table.insert(parts, item .. " " .. n)
	end
	table.sort(parts)
	return string.format("%d trees, %d lamps (%d lit), %d benches, %d strongman pieces on the beach; %s%s", trees,
		#lampSpots, litLamps, benchCount, equipment, table.concat(parts, ", "),
		if looks == nil then " (NO ServerStorage.CampusLooks: leaves draw opaque)" else "")
end

return CampusDressing
