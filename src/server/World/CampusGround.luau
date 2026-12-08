--!strict
--[[
	CampusGround
	Server / World

	The campus's ground, campus master plan v4 "the circle" (2026-12-03, user: "Approve plan v4"; CampusConfig has the
	plan). StarterGymBuilder calls build() after OutdoorFinish. In Workspace.CampusGround:

	  - the island's LAWN (a disc: the only thing players walk on besides the beach, the jetty and the buildings) and
	    the BEACH round it with the STRONGMAN BEACH bay beside the gym (one sand shape), the SEA (terrain water to the
	    horizon, a sand shelf under it) and invisible walls a little way out
	  - the RING PROMENADE round the park and the park's LOOP round the Community Center (kerbed rings), the PLAZA from
	    the ring to the Community Center's porch, the GYM FORECOURT from the gym down to the ring (its edge follows the
	    ring), each DISTRICT's wedge from the ring to its building's front
	  - the two SPOKES from the ring to the coastal promenade, the WALKS along the gym's front and up its sides, the
	    park's LINKS, the TERMINAL path, the STEPS down to the sand, the SEAPLANE boardwalk on posts
	  - the COASTAL PROMENADE round the island (stone between timber edges).

	Round shapes are cut with GeometryService (ring = disc minus disc; wedge = three half-planes minus the ring's disc;
	forecourt = box minus disc; plaza = box inside the park's disc). Each surface sits a set height above the one it
	meets and overlaps its end, so nothing flickers and no path stops short. Every surface is decor (no collision; the
	lawn and the sand carry the players), flat, and casts no shadow. All Roblox's own materials: no uploads.
]]

local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))

type Look = StarterGymConfig.Look

local CampusGround = {}

local R = CampusConfig.Ring
local G = CampusConfig.Ground
local H = G.heights
local Looks = StarterGymConfig.Looks
local C = R.centre
local THICK = 1 -- every surface's thickness (only its top shows)

local partCount, cutCount, failures = 0, 0, {} :: { string }

-- ---------------------------------------------------------------------------------------------- geometry

local function unit(angle: number): Vector3
	local a = math.rad(angle)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end

local function at(angle: number, radius: number): Vector3
	return C + unit(angle) * radius
end

-- How far a circle of `radius` round the middle reaches toward the gym (+Z) at `x`.
local function ringZ(x: number, radius: number): number
	return C.Z + math.sqrt(radius * radius - x * x)
end

local function dress(part: BasePart, look: Look, collide: boolean?)
	part.Anchored = true
	part.CanCollide = collide == true
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = look.material
	part.MaterialVariant = look.variant or ""
	part.Color = look.color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if part:IsA("UnionOperation") then
		part.UsePartColor = true
	end
end

-- A flat disc (upright cylinder) of `radius` round (x, z), its top at `top`.
local function disc(radius: number, top: number, x: number?, z: number?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(THICK, radius * 2, radius * 2) -- a cylinder's axis is its X
	part.CFrame = CFrame.new(x or C.X, top - THICK / 2, z or C.Z) * CFrame.Angles(0, 0, math.pi / 2)
	part.Anchored = true
	return part
end

-- A flat box from `a` to `b` (a straight path's two ends, its middle line), `width` wide, its top at `top`.
local function strip(a: Vector3, b: Vector3, width: number, top: number): Part
	local flatA, flatB = Vector3.new(a.X, top - THICK / 2, a.Z), Vector3.new(b.X, top - THICK / 2, b.Z)
	local part = Instance.new("Part")
	part.Size = Vector3.new(width, THICK, (flatB - flatA).Magnitude)
	part.CFrame = CFrame.lookAt((flatA + flatB) / 2, flatB)
	part.Anchored = true
	return part
end

-- A big box covering the half-plane on the `inside` side of the line through `p` along `along` (flat), as tall as a
-- surface, for cutting wedges.
local function halfPlane(p: Vector3, along: Vector3, inside: Vector3, top: number): Part
	local size = 2000 -- (a part is at most 2048 long: at 3000 Roblox shrank it and the wedges came out elsewhere)
	local d = Vector3.new(along.X, 0, along.Z).Unit
	local n = Vector3.new(inside.X, 0, inside.Z).Unit
	local part = Instance.new("Part")
	part.Size = Vector3.new(size, THICK, size)
	-- (the box is symmetric: only its middle, `size / 2` to the inside of the line, matters)
	part.CFrame = CFrame.fromMatrix(Vector3.new(p.X, top - THICK / 2, p.Z) + n * (size / 2), d, Vector3.yAxis)
	part.Anchored = true
	return part
end

local function finish(parent: Instance, name: string, part: BasePart, look: Look, collide: boolean?): BasePart
	part.Name = name
	dress(part, look, collide)
	part.Parent = parent
	partCount += 1
	return part
end

-- The result of a GeometryService cut, or nil (logged) when it failed.
-- (`collision`: the shape's collision fidelity, chosen here: game scripts can't change it afterwards. Box for decor.)
local function cut(name: string, op: string, base: BasePart, tools: { BasePart }, collision: Enum.CollisionFidelity?): BasePart?
	local ok, result = pcall(function()
		local options = { CollisionFidelity = collision or Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise, SplitApart = false }
		if op == "subtract" then
			return GeometryService:SubtractAsync(base, tools, options)
		elseif op == "intersect" then
			return GeometryService:IntersectAsync(base, tools, options)
		end
		return GeometryService:UnionAsync(base, tools, options)
	end)
	base:Destroy()
	for _, t in ipairs(tools) do
		t:Destroy()
	end
	if ok and typeof(result) == "table" and result[1] then
		cutCount += 1
		return result[1] :: BasePart
	end
	table.insert(failures, name)
	warn(string.format("[CampusGround] %s: the %s cut failed (%s)", name, op, tostring(result)))
	return nil
end

-- A flat ring from `inner` to `outer` round the middle, its top at `top`.
local function ring(parent: Instance, name: string, inner: number, outer: number, top: number, look: Look)
	local hole = disc(inner, top + 0.1, nil, nil)
	hole.Size = Vector3.new(THICK + 0.4, inner * 2, inner * 2)
	local shape = cut(name, "subtract", disc(outer, top), { hole })
	if shape then
		finish(parent, name, shape, look)
	end
end

-- ---------------------------------------------------------------------------------------------- the surfaces

local function islandAndSea(parent: Instance): boolean
	-- The lawn disc players walk on (the Baseplate is hidden by OutdoorFinish).
	local lawn = disc(R.lawnRadius, H.lawn)
	lawn.Size = Vector3.new(2, R.lawnRadius * 2, R.lawnRadius * 2)
	lawn.CFrame = CFrame.new(C.X, H.lawn - 1, C.Z) * CFrame.Angles(0, 0, math.pi / 2)
	finish(parent, "Lawn", lawn, Looks.Lawn, true)
	-- The beach and the Strongman Beach bay: one sand shape.
	local sb = CampusConfig.StrongmanBeach
	local bayMiddle = at(sb.angle, sb.radius)
	local beach = disc(R.beachRadius, H.sand)
	beach.Size = Vector3.new(2, R.beachRadius * 2, R.beachRadius * 2)
	beach.CFrame = CFrame.new(C.X, H.sand - 1, C.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local bay = disc(sb.size, H.sand, bayMiddle.X, bayMiddle.Z)
	bay.Size = Vector3.new(2, sb.size * 2, sb.size * 2)
	bay.CFrame = CFrame.new(bayMiddle.X, H.sand - 1, bayMiddle.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local sand = cut("Beach", "union", beach, { bay }, Enum.CollisionFidelity.Default)
	if sand then
		finish(parent, "Beach", sand, Looks.Sand, true)
	end
	-- The sea: terrain water to the horizon, a sand floor, a shallow shelf near the shore, the island left dry.
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain == nil then
		return false
	end
	local s = G.sea
	local reach = s.reach
	terrain:FillBlock(CFrame.new(C.X, (s.surface + s.floor) / 2, C.Z), Vector3.new(reach * 2, s.surface - s.floor, reach * 2),
		Enum.Material.Water)
	terrain:FillBlock(CFrame.new(C.X, s.floor - 2, C.Z), Vector3.new(reach * 2, 4, reach * 2), Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(C.X, s.floor + 1.5, C.Z), 3, s.shelfRadius, Enum.Material.Sand)
	for _, hole in ipairs({ { C, R.beachRadius + 1 }, { bayMiddle, sb.size + 1 } }) do
		local middle, radius = hole[1] :: Vector3, hole[2] :: number
		terrain:FillCylinder(CFrame.new(middle.X, (s.surface + s.floor) / 2 + 2, middle.Z), s.surface - s.floor + 4, radius,
			Enum.Material.Air)
	end
	terrain.WaterColor = Color3.fromRGB(26, 116, 140)
	terrain.WaterTransparency = 0.45
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 6
	terrain:SetMaterialColor(Enum.Material.Sand, Looks.Sand.color)
	-- Invisible walls on a square out at sea.
	local w = G.seaWall
	for _, spec in ipairs({ { 0, w, w * 2, 2 }, { 0, -w, w * 2, 2 }, { w, 0, 2, w * 2 }, { -w, 0, 2, w * 2 } }) do
		local wall = Instance.new("Part")
		wall.Name = "SeaWall"
		wall.Size = Vector3.new(spec[3], 100, spec[4])
		wall.CFrame = CFrame.new(C.X + spec[1], 30, C.Z + spec[2])
		finish(parent, "SeaWall", wall, Looks.Sand, true)
		wall.Transparency = 1
	end
	return true
end

local function centre(parent: Instance)
	-- The ring promenade and its kerbs, the park's loop.
	ring(parent, "RingPromenade", R.ringInner, R.ringOuter, H.main, Looks.GroundPaving)
	ring(parent, "RingKerbInner", R.ringInner, R.ringInner + G.kerbWidth, H.main + H.kerb, Looks.PathEdging)
	ring(parent, "RingKerbOuter", R.ringOuter - G.kerbWidth, R.ringOuter, H.main + H.kerb, Looks.PathEdging)
	ring(parent, "ParkLoop", R.loopInner, R.loopOuter, H.main, Looks.GroundPaving)
	-- The plaza: from the Community Center's porch to the ring's inner edge (it stops exactly on it).
	local p = G.plaza
	local zEnd = C.Z + R.ringInner + 2
	local box = Instance.new("Part")
	box.Size = Vector3.new(p.x1 - p.x0, THICK, zEnd - p.z1)
	box.CFrame = CFrame.new((p.x0 + p.x1) / 2, H.plaza - THICK / 2, (p.z1 + zEnd) / 2)
	box.Anchored = true
	-- (exactly to the kerb's inner edge: it ran 0.5 under the kerb at the same height, and the two tops flickered as a
	-- white sliver along the kerb by the Champions Walk, user's pictures 2026-12-07)
	local inside = disc(R.ringInner, H.plaza)
	inside.Size = Vector3.new(THICK + 0.4, R.ringInner * 2, R.ringInner * 2)
	local plaza = cut("Plaza", "intersect", box, { inside })
	if plaza and p.porch then
		local q = p.porch
		local porch = Instance.new("Part")
		porch.Size = Vector3.new(q.x1 - q.x0, THICK + 0.4, q.z1 - q.z0)
		porch.CFrame = CFrame.new((q.x0 + q.x1) / 2, H.plaza - THICK / 2, (q.z0 + q.z1) / 2)
		porch.Anchored = true
		plaza = cut("Plaza", "subtract", plaza, { porch })
	end
	if plaza then
		finish(parent, "Plaza", plaza, Looks.PlazaBrick)
	end
	-- The gym forecourt: from the gym's front down to the ring (its bottom follows the ring's outer edge).
	local f = G.forecourt
	local zLow = ringZ(f.x1, R.ringOuter) - 6
	local fbox = Instance.new("Part")
	fbox.Size = Vector3.new(f.x1 - f.x0, THICK, f.z1 - zLow)
	fbox.CFrame = CFrame.new((f.x0 + f.x1) / 2, H.plaza - THICK / 2, (f.z1 + zLow) / 2)
	fbox.Anchored = true
	local ringDisc = disc(R.ringOuter, H.plaza + 0.1)
	ringDisc.Size = Vector3.new(THICK + 0.4, R.ringOuter * 2, R.ringOuter * 2)
	local forecourt = cut("GymForecourt", "subtract", fbox, { ringDisc })
	if forecourt then
		finish(parent, "GymForecourt", forecourt, Looks.ForecourtSlab)
	end
end

-- Each district's wedge: between the two lines `wedgeHalfAngle` either side of its angle, from the ring's outer edge
-- out to its building's front (a straight edge there, so the wedge meets the front wall without a gap).
local function districts(parent: Instance)
	for _, dist in ipairs(CampusConfig.Districts) do
		local a, half = dist.angle, R.wedgeHalfAngle
		local u = unit(a)
		local lineA, lineB = unit(a - half), unit(a + half)
		local inA = (u - lineA * u:Dot(lineA)).Unit
		local inB = (u - lineB * u:Dot(lineB)).Unit
		local front = at(a, R.districtFront)
		local tangent = Vector3.new(u.Z, 0, -u.X)
		-- (one half-plane at a time: with several tools at once the cut keeps what is inside ANY of them)
		local pair = cut(dist.name .. "Wedge", "intersect", halfPlane(C, lineA, inA, H.plaza), { halfPlane(C, lineB, inB, H.plaza) })
		local tri = if pair then cut(dist.name .. "Wedge", "intersect", pair, { halfPlane(front, tangent, -u, H.plaza) }) else nil
		if tri then
			local ringDisc = disc(R.ringOuter, H.plaza + 0.1)
			ringDisc.Size = Vector3.new(THICK + 0.4, R.ringOuter * 2, R.ringOuter * 2)
			tri.Anchored = true
			local wedge = cut(dist.name .. "Wedge", "subtract", tri, { ringDisc })
			if wedge then
				finish(parent, dist.name .. "Wedge", wedge, Looks.ForecourtSlab)
			end
		end
	end
end

-- Straight paths: the spokes (main, kerbed), the gym walks and side paths, the park links, the terminal path and the
-- steps to the sand (minor). Each one's ends overlap what it meets (a higher surface covers a lower one's end).
local function paths(parent: Instance)
	local function path(name: string, a: Vector3, b: Vector3, width: number, top: number, look: Look?, kerbs: boolean?,
		endGap: number?)
		finish(parent, name, strip(a, b, width, top), look or Looks.GroundPaving)
		if kerbs then
			-- (they stop 1.5 short of the start and `endGap` short of the end, clear of the kerbs and edges of what the
			-- path meets; and each kerb stands 0.05 proud of the path's edge, so the kerb's side and the path's side are
			-- never one flickering plane: FlickerAudit 2026-12-07)
			local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
			local side = Vector3.new(along.Z, 0, -along.X) * (width / 2 - G.kerbWidth / 2 + 0.05)
			for _, k in ipairs({ -1, 1 }) do
				finish(parent, name .. "_Kerb", strip(a + along * 1.5 + side * k, b - along * (endGap or 1.5) + side * k,
					G.kerbWidth, top + H.kerb), Looks.PathEdging)
			end
		end
	end
	local spoke = G.spokeAngle
	local walkZ = G.gymWalkZ
	-- Where each spoke crosses the gym walk's line.
	local junctionX = math.tan(math.rad(spoke)) * (walkZ - C.Z)
	for _, s in ipairs({ -1, 1 }) do
		-- The spoke: from the ring's outer edge to the coastal promenade's inner edge (main level: they butt end to end).
		path("Spoke", at(s * spoke, R.ringOuter - 0.5), at(s * spoke, R.promenadeInner + 0.5), G.spokeWidth, H.main, nil, true)
		-- The walk along the gym's front: from under the forecourt's edge to under the spoke.
		path("GymWalk", Vector3.new(s * (G.forecourt.x1 - 1), 0, walkZ), Vector3.new(s * (junctionX + G.spokeWidth / 2), 0, walkZ),
			G.gymWalkWidth, H.minor)
		-- Up the gym's side: from the walk's edge to under the promenade's timber edge.
		path("GymSidePath", Vector3.new(s * G.gymSideX, 0, walkZ + G.gymWalkWidth / 2),
			Vector3.new(s * G.gymSideX, 0, ringZ(G.gymSideX, R.promenadeInner + 1)), G.gymWalkWidth, H.minor)
		-- And on over the promenade's far edge and the verge, down to the sand.
		path("Steps", Vector3.new(s * G.gymSideX, 0, ringZ(G.gymSideX, R.promenadeOuter - 1)),
			Vector3.new(s * G.gymSideX, 0, ringZ(G.gymSideX, R.lawnRadius + 1)), G.gymWalkWidth, H.minor)
	end
	-- The park's links from the loop to the ring, and the loop to the Community Center's side doors.
	for _, a in ipairs(G.parkLinkAngles) do
		path("ParkLink", at(a, R.loopOuter - 1), at(a, R.ringInner + 1), G.parkLinkWidth, H.minor)
	end
	for _, s in ipairs({ -1, 1 }) do
		path("SideDoorLink", Vector3.new(s * 64, 0, G.sideDoorZ), Vector3.new(s * (R.loopInner + 3), 0, G.sideDoorZ),
			G.parkLinkWidth, H.minor)
	end
	-- The travel terminal's lot: its wedge -> the coastal promenade.
	path("TerminalPath", at(180, R.districtFront - 1), at(180, R.promenadeInner + 1), G.terminalPathWidth, H.minor)
	-- Steps from the coastal promenade down to the sand in line with the spokes and the terminal path.
	for _, a in ipairs(G.stepAngles) do
		local width = if a == 180 then G.terminalPathWidth else G.spokeWidth
		path("Steps", at(a, R.promenadeOuter - 1), at(a, R.lawnRadius + 1), width, H.minor)
	end
end

local function coast(parent: Instance)
	ring(parent, "CoastalPromenade", R.promenadeInner, R.promenadeOuter, H.main, Looks.PromenadeStone)
	ring(parent, "PromenadeEdgeInner", R.promenadeInner, R.promenadeInner + 2, H.main + H.kerb, Looks.PromenadeTimber)
	ring(parent, "PromenadeEdgeOuter", R.promenadeOuter - 2, R.promenadeOuter, H.main + H.kerb, Looks.PromenadeTimber)
	-- The seaplane boardwalk from the steps over the sand and out to sea, with its head, on posts in the water.
	local j = G.jetty
	local u = unit(180)
	local start = at(180, R.lawnRadius)
	local finishAt = start + u * j.length
	finish(parent, "Boardwalk", strip(start, finishAt, j.width, H.deck), Looks.Deck, true)
	finish(parent, "JettyHead", strip(finishAt - u * 1, finishAt + u * j.headLength, j.headWidth, H.deck), Looks.Deck, true)
	local tangent = Vector3.new(u.Z, 0, -u.X)
	local function post(p: Vector3)
		if (p - C).Magnitude > R.beachRadius then
			local part = Instance.new("Part")
			part.Size = Vector3.new(1, H.deck - G.sea.floor, 1)
			part.CFrame = CFrame.new(p.X, (H.deck + G.sea.floor) / 2 - 0.5, p.Z)
			finish(parent, "DeckPost", part, Looks.DeckPost)
		end
	end
	for k = 0, math.floor(j.length / j.postSpacing) do
		local p = start + u * (k * j.postSpacing)
		post(p + tangent * (j.width / 2 - 0.6))
		post(p - tangent * (j.width / 2 - 0.6))
	end
	for k = -2, 2 do
		post(finishAt + u * j.headLength + tangent * (k * j.headWidth / 4.4))
	end
end

-- ---------------------------------------------------------------------------------------------- build

function CampusGround.build(): string
	local existing = Workspace:FindFirstChild("CampusGround")
	if existing then
		existing:Destroy() -- (only ever our own folder: built again on a restart of the builder)
	end
	partCount, cutCount, failures = 0, 0, {}
	local folder = Instance.new("Folder")
	folder.Name = "CampusGround"
	-- (each part on its own: one failing must not stop the rest, or the gym build after it)
	local water = false
	for _, step in ipairs({
		{ "island and sea", function()
			water = islandAndSea(folder)
		end },
		{ "centre", function()
			centre(folder)
		end },
		{ "districts", function()
			districts(folder)
		end },
		{ "paths", function()
			paths(folder)
		end },
		{ "coast", function()
			coast(folder)
		end },
	}) do
		local ok, problem = pcall(step[2] :: () -> ())
		if not ok then
			table.insert(failures, step[1] :: string)
			warn(string.format("[CampusGround] %s failed: %s", step[1] :: string, tostring(problem)))
		end
	end
	folder.Parent = Workspace
	return string.format("%d ground pieces (%d cut shapes)%s; sea %s", partCount, cutCount,
		if #failures > 0 then ", FAILED: " .. table.concat(failures, ", ") else "",
		if water then "filled" else "MISSING (no Terrain)")
end

-- For the dressing: the circle's helpers.
CampusGround.at = at
CampusGround.unit = unit
CampusGround.ringZ = ringZ

return CampusGround
