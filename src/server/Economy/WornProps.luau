--!strict
--[[
	WornProps
	Server / Economy

	Puts solid things on a muscle body (WornPropConfig): a token or a lantern at the belt, an oar on the back, a mask on
	the side of the head. MuscleWear asks for them (Want.props) and gives the points of everything worn, so each is laid
	ON the clothes of that body, whatever its size: never inside them, never floating. They go in the clothes' folder, so
	they come, go and are kept out of sight with the outfit (client MuscleWearGate).

	The mask is laid on the head as it is at that moment, hair and hat included (rays from outside).

	PERFORMANCE: the model is loaded once per server and copied. A few hundred to 5,000 triangles each, no collision, no
	touch events; only a big one casts a shadow.
]]

local CollectionService = game:GetService("CollectionService")
local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local WornPropConfig = require(Config:WaitForChild("WornPropConfig"))

local WornProps = {}

export type Points = { { number } } -- the points (x, y, z, x, y, z ...) of each garment worn, at rest
type Piece = { part: MeshPart, offset: CFrame }

local TRIES = 3
local loaded: { [number]: Model } = {}
local loading: { [number]: boolean } = {}

local function asset(id: number): Model?
	while loading[id] do
		task.wait(0.1)
	end
	if loaded[id] then
		return loaded[id]
	end
	loading[id] = true
	for try = 1, TRIES do
		local ok, result = pcall(function()
			return InsertService:LoadAsset(id)
		end)
		if ok and typeof(result) == "Instance" then
			loaded[id] = result :: Model
			break
		end
		warn("[WornProps] model " .. id .. " did not load: " .. tostring(result))
		task.wait(try)
	end
	loading[id] = nil
	return loaded[id]
end

-- The pieces of a prop, each with its place from the prop's own zero.
local pieces: { [string]: { Piece } } = {}
local function piecesOf(name: string, prop: WornPropConfig.Prop): { Piece }
	local have = pieces[name]
	if have then
		return have
	end
	local model = asset(prop.asset)
	if model == nil then
		return {}
	end
	local list: { Piece } = {}
	for _, d in ipairs(model:GetDescendants()) do
		local owner, piece = string.match(d.Name, "^(%a+)_(%a+)$")
		if owner == name and piece and d:IsA("MeshPart") then
			table.insert(list, { part = d, offset = CFrame.new(-prop.at) * (if prop.turned then CFrame.Angles(0, math.pi, 0) else CFrame.identity) * d.CFrame })
		end
	end
	pieces[name] = list
	return list
end

--[[
	A copy of prop `name`, `scale` times its own size, its zero at `at` in the space of `onto` (nil = loose, anchored by
	the caller). Its pieces go in `parent`. Returns them by piece name.
]]
function WornProps.make(name: string, scale: number, onto: BasePart?, at: CFrame, parent: Instance): { [string]: MeshPart }
	local prop = WornPropConfig.Props[name]
	local made: { [string]: MeshPart } = {}
	if prop == nil then
		return made
	end
	for _, piece in ipairs(piecesOf(name, prop)) do
		local copy = piece.part:Clone()
		for _, child in ipairs(copy:GetChildren()) do
			child:Destroy()
		end
		local short = string.match(copy.Name, "_(%a+)$") :: string
		copy.Size = piece.part.Size * scale
		copy.Color = prop.tint or Color3.new(1, 1, 1)
		copy.Material = prop.materials[short] or Enum.Material.SmoothPlastic
		copy.Transparency = if prop.clear and prop.clear[short] then prop.clear[short] else 0
		copy.Anchored = onto == nil
		copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false
		copy.Massless = true
		copy.CastShadow = copy.Size.Magnitude > 2
		copy:SetAttribute("Aura", prop.aura)
		if prop.aura then
			CollectionService:AddTag(copy, "WornAura")
		end
		copy:SetAttribute("Solid", true) -- (no cloth: client MuscleWearGate does not wait for it)
		if prop.tuck then
			copy:SetAttribute("Tuck", true)
			-- (long hair comes back with the outfit in a scene; an oar or a lantern does not: the scene has its own)
			copy:SetAttribute("TuckWorn", if prop.place == "Hair" then true else nil)
		end
		local offset = at * CFrame.new(piece.offset.Position * scale) * piece.offset.Rotation
		if onto then
			copy.CFrame = onto.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = onto, copy, offset
			weld.Parent = copy
		else
			copy.CFrame = offset
		end
		local glow = prop.glow
		if glow and glow.piece == short then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = glow.colour, glow.range * scale / 0.6, glow.brightness, false
			light.Parent = copy
		end
		copy.Parent = parent
		made[short] = copy
	end
	return made
end

-- How far out from the line (0, z) the clothes reach at height low..high toward the flat direction `d`.
local function reach(points: Points, z: number, low: number, high: number, d: Vector3): number
	local far = 0
	for _, list in ipairs(points) do
		for i = 1, #list, 3 do
			local y = list[i + 1]
			if y >= low and y <= high then
				local v = Vector3.new(list[i], 0, list[i + 2] - z)
				local length = v.Magnitude
				if length > 0.05 and v:Dot(d) > 0.94 * length then
					far = math.max(far, v:Dot(d))
				end
			end
		end
	end
	return far
end

-- A mesh nobody but its maker may read (Roblox's own heads), as a tight wrapping of its real shape: copied for each use.
local hulls: { [string]: MeshPart } = {}
local function hullOf(part: MeshPart): MeshPart?
	local uri = part.MeshContent.Uri
	if uri == nil then
		return nil
	end
	if hulls[uri] == nil then
		pcall(function()
			hulls[uri] = AssetService:CreateMeshPartAsync(part.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.Hull })
		end)
	end
	local found = hulls[uri]
	if found == nil then
		return nil
	end
	local copy = found:Clone()
	copy.Size, copy.CFrame = part.Size, part.CFrame
	copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.Transparency = true, false, false, true, 1
	copy.CollisionGroup = "Default"
	copy.Parent = Workspace
	return copy
end

--[[
	HEADS OF THEIR OWN (user 2026-12-30: "when players have unique heads it seems like the hair accessory for sun wukong just mega
	bugs, and gets huge"). Everything on a head was sized by how TALL the head's part is, which is right for Roblox's round block
	head. A head from the catalog can be narrow like a real one, or have its neck and chest hair in the same part, up to half as
	tall again: the hair grew with it, nearly twice as wide as the face. Now a head is measured once (its shape, slice by slice):
	how big a normal head of that width would be, and where it would sit so that both have the same crown. Whatever is worn is
	fitted to that one (`skullOf`), and fastened to the real head.
]]
local NORMAL = 1.02 -- a normal head: so many times as tall as it is wide
type Measured = { tall: number, lift: number } -- (both as shares of the head part's height)
local measured: { [string]: Measured } = {}
local function measure(head: BasePart): Measured
	local same: Measured = { tall = 1, lift = 0 }
	if not head:IsA("MeshPart") or head.MeshContent.Uri == nil then
		return same
	end
	local uri = head.MeshContent.Uri :: string
	if measured[uri] then
		return measured[uri]
	end
	local wrap = hullOf(head)
	if wrap == nil then
		return same
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { wrap }
	local function out(y: number, way: Vector3): number
		local hit = Workspace:Raycast(head.CFrame * (Vector3.new(0, y, 0) + way * 5), head.CFrame:VectorToWorldSpace(way * -5), params)
		return if hit then 5 - hit.Distance else 0
	end
	local high = head.Size.Y
	local wide = 0
	for k = -9, 9 do
		local y = k / 20 * high
		local across = out(y, Vector3.xAxis) + out(y, -Vector3.xAxis)
		local through = out(y, Vector3.zAxis) + out(y, -Vector3.zAxis)
		wide = math.max(wide, math.sqrt(across * through))
	end
	wrap:Destroy()
	if wide <= 0 then
		return same -- (nothing found: as before; asked again the next time)
	end
	local tall = math.clamp(wide * NORMAL / high, 0.5, 1.4)
	local one: Measured = if math.abs(tall - 1) < 0.05 then same else { tall = tall, lift = (1 - tall) / 2 }
	measured[uri] = one
	return one
end
local realOf: { [BasePart]: BasePart } = {} -- (a skull -> whose it is)
-- A block as big as a normal head of this one's width, where that would sit; the head itself when it is a normal one.
local function skullOf(head: BasePart): BasePart
	local one = measure(head)
	if one.tall == 1 then
		return head
	end
	local skull = Instance.new("Part")
	skull.Name, skull.Anchored = "Skull", true
	local side = head.Size.Y * one.tall
	skull.Size = Vector3.new(side / NORMAL, side, side / NORMAL)
	skull.CFrame = head.CFrame * CFrame.new(0, one.lift * head.Size.Y, 0)
	realOf[skull] = head
	return skull
end
-- What was fitted to the skull hangs on the head.
local function hangOn(folder: Instance, skull: BasePart, head: BasePart)
	if skull == head then
		return
	end
	local moved = head.CFrame:ToObjectSpace(skull.CFrame)
	for _, piece in ipairs(folder:GetChildren()) do
		local weld = piece:FindFirstChildOfClass("Weld")
		if weld and weld.Part0 == skull then
			weld.C0 = moved * weld.C0
			weld.Part0 = head
		end
	end
	realOf[skull] = nil
	skull:Destroy()
end

-- Calls `ask` with a ray that finds the outside of the head, hair and hat included: way (head space) -> how far out.
local function withHead(character: Model, head: BasePart, ask: ((Vector3) -> number, boolean) -> (), bare: boolean?)
	local real = realOf[head] or head
	local list: { Instance } = { real }
	-- (a gym person's pieces are in a collision group that rays pass through: the default one while they are measured)
	local was: { [BasePart]: { query: boolean, group: string } } = {}
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Accessory") then
			local handle = child:FindFirstChild("Handle")
			-- (`bare`: the head alone; and never what an outfit put out of sight)
			if not bare and handle and handle:IsA("BasePart") and handle:GetAttribute("OwnHeadWas") == nil then
				table.insert(list, handle)
			end
		end
	end
	for _, part in ipairs(list :: { any }) do
		was[part] = { query = part.CanQuery, group = part.CollisionGroup }
		part.CanQuery = true
		part.CollisionGroup = "Default"
	end
	-- (its real shape where the mesh can be read: a head's and a hat's collision shape is a rough box round it, and a cord
	--  laid on that stood off the head, Studio 2026-12-24; the rough shape for the ones that can't)
	local shapes: { { part: MeshPart, mesh: EditableMesh, grow: Vector3 } } = {}
	local rough: { Instance } = {}
	local wraps: { MeshPart } = {}
	local exact = true
	for _, part in ipairs(list :: { any }) do
		local mesh: EditableMesh? = nil
		if part:IsA("MeshPart") and part.MeshSize.Magnitude > 0 then
			pcall(function()
				mesh = AssetService:CreateEditableMeshAsync(part.MeshContent)
			end)
		end
		if mesh then
			table.insert(shapes, { part = part, mesh = mesh, grow = part.Size / part.MeshSize })
		else
			local wrap = if part:IsA("MeshPart") then hullOf(part) else nil
			if wrap then
				table.insert(wraps, wrap)
			end
			table.insert(rough, wrap or part)
			-- (a bare head is round all over, so its wrapping is its shape; hair is not)
			exact = exact and wrap ~= nil and part == real
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = rough
	pcall(ask, function(way: Vector3): number
		local out = head.CFrame:VectorToWorldSpace(way.Unit)
		local start = head.Position + out * 4
		local far = 0
		local hit = if #rough > 0 then Workspace:Raycast(start, -out * 4, params) else nil
		if hit then
			far = 4 - hit.Distance
		end
		for _, shape in ipairs(shapes) do
			local from = shape.part.CFrame:PointToObjectSpace(start) / shape.grow
			local along = shape.part.CFrame:VectorToObjectSpace(-out * 4) / shape.grow
			local face, point = shape.mesh:RaycastLocal(from, along)
			if face and point then
				local at = shape.part.CFrame:PointToWorldSpace(point * shape.grow)
				far = math.max(far, (at - head.Position):Dot(out))
			end
		end
		return if far > 0 then far else head.Size.Y / 2
	end, exact)
	for _, wrap in ipairs(wraps) do
		wrap:Destroy()
	end
	for _, shape in ipairs(shapes) do
		shape.mesh:Destroy()
	end
	for part, value in pairs(was) do
		part.CanQuery = value.query
		part.CollisionGroup = value.group
	end
end

-- A round cord through `path` (head space), as one piece. Its two ends go inside whatever they are tied to.
local CORD_SIDES = 6
local function cord(path: { Vector3 }, outs: { Vector3 }, radius: number): (MeshPart?, Vector3)
	local low, high = path[1], path[1]
	for _, p in ipairs(path) do
		low, high = low:Min(p), high:Max(p)
	end
	local centre = (low + high) / 2
	local ok, result = pcall(function()
		local em = AssetService:CreateEditableMesh()
		local rings: { { number } } = {}
		for k, p in ipairs(path) do
			local along = ((path[k + 1] or p) - (path[k - 1] or p)).Unit
			local n = (outs[k] - along * outs[k]:Dot(along)).Unit
			local b = along:Cross(n)
			local ring = {}
			for s = 1, CORD_SIDES do
				local a = s / CORD_SIDES * math.pi * 2
				ring[s] = em:AddVertex(p - centre + (n * math.cos(a) + b * math.sin(a)) * radius)
			end
			rings[k] = ring
		end
		for k = 1, #rings - 1 do
			for s = 1, CORD_SIDES do
				local t = s % CORD_SIDES + 1
				local a, b, c, d = rings[k][s], rings[k][t], rings[k + 1][t], rings[k + 1][s]
				em:AddTriangle(a, b, c)
				em:AddTriangle(a, c, d)
			end
		end
		-- (made part of the place's own content, so every player's game gets it: as MuscleGear does)
		local outcome, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
		em:Destroy()
		assert(outcome == Enum.CreateContentResult.Success, tostring(outcome))
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok then
		warn("[WornProps] no cord: " .. tostring(result))
		return nil, centre
	end
	return result :: MeshPart, centre
end

local SCALE = "PropScale"

local function onHead(character: Model, folder: Instance, name: string, scale: number, head: BasePart)
	-- pushed up off the face, over the left of the brow, its own top leaning back; a cord holds it round the back
	local big = scale * head.Size.Y / 1.35
	local way = (Vector3.new(-0.46, 0.74, -0.50)).Unit
	local up = Vector3.new(0.10, 0.62, 0.78)
	local right = up:Cross(way).Unit
	local top = way:Cross(right)
	local skull = head
	local far = 0
	-- The cord, and a second one kept out of sight for a mask pulled down over the face (client Meet/FerryFail).
	local loops: { { name: string, path: { Vector3 }, outs: { Vector3 } } } = {}
	-- (no cord where the head's or the hair's real shape cannot be read: laid on the rough shape it stands off)
	local exact = false
	withHead(character, skull, function(out, real)
		exact = real
		for i = -2, 2 do
			for j = -2, 2 do
				local d = way + right * i * 0.20 + top * j * 0.17
				far = math.max(far, d.Unit:Dot(way) * out(d) - (i * i + j * j) * 0.012)
			end
		end
		-- (its two ends run in under the mask's own edges, wherever those lie on this head)
		local toEdge = math.clamp((far - 0.36 * big) / (0.62 * big), 0.42, 1.1)
		local round = 26
		local function loop(called: string, across: Vector3, behind: Vector3, front: Vector3)
			local path, outs = {}, {}
			for k = 0, round do
				local a = k / round * math.pi
				local side = math.abs(math.cos(a))
				local d = (across * math.cos(a) + behind * math.sin(a) + front * side ^ 4).Unit
				table.insert(path, d * (out(d) + 0.025 * big))
				table.insert(outs, d)
			end
			table.insert(loops, { name = called, path = path, outs = outs })
		end
		loop("_Cord", right, Vector3.new(0.12, 0.10, 1), way * toEdge)
		loop("_CordDown", Vector3.new(-0.974, 0.225, 0), Vector3.new(0.05, 0.12, 1), Vector3.new(-0.12, -0.06, -1.35))
	end)
	if far <= 0 then
		far = skull.Size.Y / 2
	end
	-- (a big hair's rough shape can reach far past the hair itself: never floating in front of it)
	far = math.min(far, skull.Size.Y * 0.80)
	WornProps.make(name, big, skull, CFrame.fromMatrix(way * (far - 0.545 * big), right, top, way), folder)
	for _, loop in ipairs(if exact then loops else {}) do
		local tie, centre = cord(loop.path, loop.outs, 0.034 * big)
		if tie then
			tie.Name = name .. loop.name
			tie.Transparency = if loop.name == "_Cord" then 0 else 1
			tie.Color = Color3.fromRGB(74, 54, 38)
			tie.Material = Enum.Material.Plastic
			tie.CanCollide, tie.CanTouch, tie.CanQuery = false, false, false
			tie.Massless, tie.CastShadow, tie.Anchored = true, false, false
			local offset = CFrame.new(centre)
			tie.CFrame = skull.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = skull, tie, offset
			weld.Parent = tie
			tie.Parent = folder
		end
	end
	for _, piece in ipairs(folder:GetChildren()) do
		if string.sub(piece.Name, 1, #name + 1) == name .. "_" then
			piece:SetAttribute(SCALE, scale)
		end
	end
end

-- Ear defenders: a cup pressed on each side of the head, over the hair, and a band from one to the other over the top.
local BAND = Color3.fromRGB(74, 32, 82)
local function onEars(character: Model, folder: Instance, name: string, scale: number, head: BasePart)
	local big = scale * head.Size.Y / 1.35
	local away: { [number]: number } = {}
	local drop = -0.02 * head.Size.Y -- (a little under the middle of the head)
	local path: { Vector3 }, outs: { Vector3 } = {}, {}
	withHead(character, head, function(out)
		for _, side in ipairs({ -1, 1 }) do
			local far = 0
			for i = -1, 1 do
				for j = -1, 1 do
					local d = Vector3.new(side * 0.68, drop + i * 0.24 * big, j * 0.24 * big)
					far = math.max(far, out(d) * math.abs(d.Unit.X))
				end
			end
			away[side] = math.min(far, head.Size.X * 0.85)
		end
		-- (the same on both sides, so the band sits level)
		local x = math.max(away[-1], away[1])
		away[-1], away[1] = x, x
		local wide, low = x + 0.15 * big, drop + 0.60 * big
		local top = 0
		for k = 0, 8 do
			local d = Vector3.new(-0.5 + k / 8, 1, 0).Unit
			top = math.max(top, out(d) * d.Y)
		end
		top = math.min(top, head.Size.Y * 1.05) + 0.06 * big
		local function point(t: number): Vector3
			local c, s = math.cos(t), math.sin(t)
			return Vector3.new(wide * math.sign(c) * math.abs(c) ^ 0.85, low + (top - low) * math.max(s, 0) ^ 0.8, 0)
		end
		-- (wider where the hair would come through it)
		for k = 0, 24 do
			local p = point(math.pi * k / 24)
			local need = out(p) + 0.05 * big
			if p.Magnitude < need and need < head.Size.Y * 1.15 then
				p = p.Unit * need
			end
			table.insert(path, p)
			table.insert(outs, Vector3.zAxis)
		end
	end)
	for _, side in ipairs({ -1, 1 }) do
		WornProps.make(name, big, head, CFrame.lookAlong(Vector3.new(side * (away[side] or 0.6), drop, 0), Vector3.new(-side, 0, 0)), folder)
	end
	local band, centre = cord(path, outs, 0.075 * big)
	if band then
		band.Name = name .. "_Band"
		band.Color, band.Material = BAND, Enum.Material.Plastic
		band.CanCollide, band.CanTouch, band.CanQuery = false, false, false
		band.Massless, band.CastShadow, band.Anchored = true, false, false
		band.CFrame = head.CFrame * CFrame.new(centre)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = head, band, CFrame.new(centre)
		weld.Parent = band
		band.Parent = folder
	end
	for _, piece in ipairs(folder:GetChildren()) do
		if string.sub(piece.Name, 1, #name + 1) == name .. "_" then
			piece:SetAttribute(SCALE, scale)
		end
	end
end

-- A hat: pulled down over the hair to just above the eyes, as big as that head and hair need.
local HAT = { inside = 0.74, tall = 0.74 } -- (the room inside its crown at scale 1: half its width, its height)
local function onTop(character: Model, folder: Instance, name: string, scale: number, head: BasePart)
	local tall = head.Size.Y
	local brim = 0.24 * tall -- (the eyes are a little above the head's middle)
	local big = scale * tall / 1.35
	withHead(character, head, function(out)
		local need = 0
		for ring = 0, 5 do
			local up = math.rad(6 + ring * 15)
			for k = 0, 15 do
				local turn = math.pi * k / 8
				local way = Vector3.new(math.cos(up) * math.cos(turn), math.sin(up), math.cos(up) * math.sin(turn))
				local p = way * out(way)
				if p.Y > brim then
					local flat = math.sqrt(p.X * p.X + p.Z * p.Z) / HAT.inside
					local high = (p.Y - brim) / HAT.tall
					need = math.max(need, math.sqrt(flat * flat + high * high * 0.8))
				end
			end
		end
		big = math.clamp(need * 1.03, big, big * 1.45)
	end)
	-- (a little back on the head, its front edge up, so the face is never in the dark)
	WornProps.make(name, big, head, CFrame.new(0, brim, 0.03 * tall) * CFrame.Angles(math.rad(7), math.pi, 0), folder)
	for _, piece in ipairs(folder:GetChildren()) do
		if string.sub(piece.Name, 1, #name + 1) == name .. "_" then
			piece:SetAttribute(SCALE, scale)
		end
	end
end

-- Hair of our own, or a mask over the face: the size of the head itself, looking the way it looks.
local V3 = Vector3.new

local function onSkull(character: Model, folder: Instance, name: string, scale: number, head: BasePart, face: boolean)
	local big = scale * head.Size.Y / 1.35
	local ahead = 0
	local ring = WornPropConfig.Props[name].ring
	if not face then
		-- (the hair's cap is an egg 0.735 round and 0.785 high: big enough that no head comes through it, and over a face wrap)
		withHead(character, head, function(out)
			local most = 0
			for _, way in ipairs({ V3(0, 1, 0), V3(1, 0.4, 0), V3(-1, 0.4, 0), V3(0, 0.4, 1), V3(1, 1, 0), V3(-1, 1, 0), V3(0, 1, 1), V3(1, 0.5, 1), V3(-1, 0.5, 1),
				V3(1, -0.22, 0), V3(-1, -0.22, 0), V3(0, -0.22, 1) }) do
				local d = way.Unit
				local cap = 1 / math.sqrt((d.X * d.X + d.Z * d.Z) / 0.735 ^ 2 + d.Y * d.Y / 0.785 ^ 2)
				most = math.max(most, (out(d) + 0.03) / cap)
			end
			local side = (out(V3(1, -0.22, 0)) + out(V3(-1, -0.22, 0))) / 2
			big = math.clamp(math.max(most, (side + 0.015) / 0.627), big, 1.3 * big)
		end, true)
	end
	if ring then
		-- (wrapped all the way round: as wide as the head really is under it, and in its middle)
		withHead(character, head, function(out)
			local function at(x: number, z: number): number
				local way = Vector3.new(x, -0.22, z).Unit
				return out(way) * math.sqrt(way.X * way.X + way.Z * way.Z)
			end
			local front, back, side = at(0, -1), at(0, 1), (at(1, 0) + at(-1, 0)) / 2
			big = math.clamp((math.max((front + back) / 2, side) + 0.015) / ring, 0.8 * big, 1.2 * big)
			ahead = math.clamp((front - back) / 2, -0.15, 0.15)
		end, true)
	elseif face then
		-- (off the face by its real shape: the mask's inside is 0.60 from the head's middle)
		withHead(character, head, function(out)
			for _, way in ipairs({ Vector3.new(0, -0.05, -1), Vector3.new(0.35, -0.05, -1), Vector3.new(-0.35, -0.05, -1), Vector3.new(0, 0.2, -1), Vector3.new(0, -0.35, -1) }) do
				ahead = math.max(ahead, -(way.Unit * out(way)).Z - 0.60 * big + 0.02)
			end
		end)
		ahead = math.clamp(ahead, -0.15, 0.25)
	end
	WornProps.make(name, big, head, CFrame.new(0, 0, -ahead) * CFrame.Angles(0, math.pi, 0), folder)
	for _, piece in ipairs(folder:GetChildren()) do
		if string.sub(piece.Name, 1, #name + 1) == name .. "_" then
			piece:SetAttribute(SCALE, scale)
		end
	end
end

-- A band tied round the head, over the hair: 0.745 from the middle all round, 0.40 up (on a head 1.35 tall).
local BAND_ROUND, BAND_UP = 0.745, 0.40
local function onBrow(character: Model, folder: Instance, name: string, scale: number, head: BasePart, ourHair: boolean)
	local own = scale * head.Size.Y / 1.35
	local big = own
	withHead(character, head, function(out)
		for k = 0, 11 do
			local turn = math.pi * k / 6
			local way = Vector3.new(math.cos(turn) * BAND_ROUND, BAND_UP, math.sin(turn) * BAND_ROUND).Unit
			big = math.max(big, (out(way) * math.sqrt(way.X * way.X + way.Z * way.Z) + 0.03) / BAND_ROUND)
		end
	end, ourHair) -- (hair of ours is made with the band; the player's own is measured)
	big = math.clamp(big, own, own * 1.24)
	-- (always on the brow itself: a wider band is not a higher one)
	WornProps.make(name, big, head, CFrame.new(0, BAND_UP * (own - big), 0) * CFrame.Angles(0, math.pi, 0), folder)
	for _, piece in ipairs(folder:GetChildren()) do
		if string.sub(piece.Name, 1, #name + 1) == name .. "_" then
			piece:SetAttribute(SCALE, scale)
		end
	end
end

local function hasHair(names: { string }): boolean
	for _, name in ipairs(names) do
		local prop = WornPropConfig.Props[name]
		if prop and prop.place == "Hair" then
			return true
		end
	end
	return false
end

local function wearOnHead(character: Model, folder: Instance, name: string, scale: number, worn: BasePart, ourHair: boolean)
	local prop = WornPropConfig.Props[name]
	local head = skullOf(worn)
	if prop and prop.place == "Brow" then
		onBrow(character, folder, name, scale, head, ourHair)
		hangOn(folder, head, worn)
		return
	end
	if prop and (prop.place == "Hair" or prop.place == "Face") then
		onSkull(character, folder, name, scale, head, prop.place == "Face")
	elseif prop and prop.place == "HeadTop" then
		onTop(character, folder, name, scale, head)
	elseif prop and prop.place == "Ears" then
		onEars(character, folder, name, scale, head)
	else
		onHead(character, folder, name, scale, head)
	end
	hangOn(folder, head, worn)
end

-- A tail out of the small of the back: `at` = where it leaves the clothes, in the hips' own space.
local TAIL_TAG = "WornTail"
local function wearTail(folder: Instance, name: string, scale: number, hips: BasePart, at: Vector3)
	for _, piece in pairs(WornProps.make(name, scale, hips, CFrame.new(at) * CFrame.Angles(0, math.pi, 0), folder)) do
		piece:SetAttribute("TailRoot", at)
		CollectionService:AddTag(piece, TAIL_TAG)
	end
end

-- Hair, a band, a mask, a tail on a figure that wears a whole outfit made in one piece (a gym person: GymPeople).
function WornProps.wearHead(character: Model, folder: Instance, names: { string })
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		for _, name in ipairs(names) do
			local prop = WornPropConfig.Props[name]
			local hips = character:FindFirstChild("LowerTorso")
			if prop.place ~= "Tail" then
				wearOnHead(character, folder, name, prop.scale, head, hasHair(names))
			elseif hips and hips:IsA("BasePart") then
				wearTail(folder, name, prop.scale, hips, Vector3.new(0, 0.28 * hips.Size.Y, 0.5 * hips.Size.Z))
			end
		end
	end
end

--[[
	Lays what a figure wears on its head again. For a figure dressed before it stood in the world (GymPeople): only there
	does its hair have its real size, and only there can a ray find it.
]]
function WornProps.refitHead(character: Model, folder: Instance)
	local head = character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local found: { [string]: number } = {}
	for _, piece in ipairs(folder:GetChildren()) do
		local scale = piece:GetAttribute(SCALE)
		if typeof(scale) == "number" then
			found[string.match(piece.Name, "^(%a+)_") :: string] = scale
			piece:Destroy()
		end
	end
	local names: { string } = {}
	for name in pairs(found) do
		table.insert(names, name)
	end
	for name, scale in pairs(found) do
		wearOnHead(character, folder, name, scale, head, hasHair(names))
	end
end

--[[
	Puts `names` on `character`, in `folder`. `points`: everything worn, at rest; `rest`: the body's pieces at rest;
	`waist`, `neck`: the height of those joints.
]]
--[[
	The player's own hair and hat are out of sight while an outfit brings its own hair, and anything on the face while
	something is wrapped round it; both come back when it comes off.
]]
function WornProps.ownHead(character: Model, names: { string }?)
	local hair, face = false, false
	for _, name in ipairs(names or {}) do
		local prop = WornPropConfig.Props[name]
		hair = hair or (prop ~= nil and prop.place == "Hair")
		face = face or (prop ~= nil and prop.place == "Face")
	end
	for _, child in ipairs(character:GetChildren()) do
		local handle = child:IsA("Accessory") and child:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			local away = (hair and (handle:FindFirstChild("HairAttachment") or handle:FindFirstChild("HatAttachment")) ~= nil)
				or (face and (handle:FindFirstChild("FaceFrontAttachment") or handle:FindFirstChild("FaceCenterAttachment")) ~= nil)
			local was = handle:GetAttribute("OwnHeadWas")
			if away and was == nil then
				handle:SetAttribute("OwnHeadWas", handle.Transparency)
				handle.Transparency = 1
			elseif not away and type(was) == "number" then
				handle.Transparency = was
				handle:SetAttribute("OwnHeadWas", nil)
			end
		end
	end
end

function WornProps.dress(character: Model, folder: Instance, names: { string }, points: Points, rest: { [string]: CFrame },
	waist: number, neck: number)
	local size = math.max(neck - waist, 0.5) / 1.84 -- (1 on a 93 kg lifter)
	local grow = 1 + (size - 1) * 0.6
	local hips, chest, head = character:FindFirstChild("LowerTorso"), character:FindFirstChild("UpperTorso"), character:FindFirstChild("Head")
	local hipsRest, chestRest = rest.LowerTorso, rest.UpperTorso
	if not (hips and hips:IsA("BasePart") and chest and chest:IsA("BasePart") and hipsRest and chestRest) then
		return
	end
	local z = hipsRest.Position.Z
	for _, name in ipairs(names) do
		local prop = WornPropConfig.Props[name]
		if prop == nil then
			continue
		end
		local scale = prop.scale * grow
		if prop.place == "HipLeft" or prop.place == "HipRight" then
			local left = prop.place == "HipLeft"
			local d = Vector3.new(if left then -0.80 else 0.62, 0, if left then -0.60 else -0.78).Unit
			local top = waist - 0.05 * size
			local tall = if left then 1.45 * scale else 1.0 * scale
			local deep = if left then 0.36 * scale else 0.07 * scale
			-- (on the outermost cloth from the belt down to its own bottom, so it never sinks into the skirt)
			local r = math.max(reach(points, z, top - 0.25 * size, top + 0.12 * size, d), reach(points, z, top - tall, top, d) - 0.05) + deep + 0.02
			local at = CFrame.lookAt(Vector3.new(0, top, z) + d * r, Vector3.new(0, top, z) + d * (r - 1))
			WornProps.make(name, scale, hips, hipsRest:ToObjectSpace(at), folder)
		elseif prop.place == "Back" then
			-- slung from the left shoulder down to the right hip, the blade up
			local tilt = math.rad(33)
			local along = Vector3.new(-math.sin(tilt), math.cos(tilt), 0)
			local across = Vector3.new(along.Y, -along.X, 0)
			local middle = Vector3.new(0, (waist + neck) / 2 + 0.05 * size, 0)
			local body, slope = 0, 0
			local function each(visit: (number, number) -> ())
				for _, list in ipairs(points) do
					for i = 1, #list, 3 do
						local v = Vector3.new(list[i], list[i + 1], 0) - middle
						if math.abs(v:Dot(across)) < 0.45 * scale and list[i + 2] > z then
							visit(v:Dot(along), list[i + 2])
						end
					end
				end
			end
			each(function(s, back)
				if s > -1.0 * size then
					body = math.max(body, back)
				end
			end)
			each(function(s, back)
				if s <= -1.0 * size then
					slope = math.max(slope, (back - body) / (-s - 0.4 * size))
				end
			end)
			slope = math.min(slope, 0.30)
			local back = Vector3.new(middle.X, middle.Y, body + 0.20 * scale)
			-- (the oar's own top is the grip, its bottom the blade: turned over, so the bound blade shows over the shoulder)
			local up = -(along - Vector3.new(0, 0, slope)).Unit
			if prop.upright then
				up = -up
			end
			local look = Vector3.zAxis
			local right = up:Cross(look).Unit
			local at = CFrame.fromMatrix(back, right, up, right:Cross(up))
			WornProps.make(name, scale, chest, chestRest:ToObjectSpace(at), folder)
		elseif prop.place == "Tail" then
			-- (just under the belt, a finger into the cloth, whatever is worn there)
			local y = waist - 0.42 * size
			local back = reach(points, z, y - 0.12 * size, y + 0.12 * size, Vector3.zAxis)
			wearTail(folder, name, scale, hips, hipsRest:PointToObjectSpace(Vector3.new(0, y, z + back - 0.06)))
		elseif (prop.place == "HeadSide" or prop.place == "Ears" or prop.place == "HeadTop" or prop.place == "Brow" or prop.place == "Hair" or prop.place == "Face") and head and head:IsA("BasePart") then
			wearOnHead(character, folder, name, scale, head, hasHair(names))
		end
	end
end

return WornProps
