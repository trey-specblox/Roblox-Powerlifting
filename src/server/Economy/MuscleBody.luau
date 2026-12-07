--!strict
--[[
	MuscleBody
	Server / Economy

	LIVE MUSCLE GROWTH (user 2026-12-05: "Live growth"; CHARACTER_ART_DIRECTION.md §1, the approved section-style
	body). Builds the lifter body for any squat / deadlift / bench level (each 0..1) from its key shapes, so the
	muscles grow a little with every bit of progress instead of jumping between builds.

	The key shapes (art/scripts/export_body_morph.py, format MBD2) are text chunks in the MuscleBodyData folder next to
	this script (Rojo: src/server/Economy/MuscleBodyData/c00.txt ...). Every key has the same points, only moved, so
	they blend: the torso and thighs on a 3 x 3 x 3 grid of the three lifts (trilinear), the arms and hands by the arms
	level ((deadlift + bench) / 2, five keys), the calves and feet by squat (three keys). Pieces that meet at a seam
	blend identically there (their seam points are equal in every key), so the seams stay closed.

	Each piece is built as an EditableMesh with the body's own shading directions and turned into a MeshPart
	(AssetService; needs the experience's "Allow Mesh / Image APIs", turned on by the user 2026-12-05). About half a
	second for a whole body; finished bodies are cached by level (rounded to STEP) and shared.

	templatesFor(squat, deadlift, bench, classKg) returns what LifterBodyService's swap needs: the body model (pieces at
	their rest places, Roblox axes, feet on y = 0), each joint's place in its two parts, each piece's rest CFrame, the
	neck mark and the root node's height above the soles. Server only; looks only (never strength).

	WEIGHT CLASS SIZE (user 2026-12-06, "Taller + wider", GAME_DESIGN §38.2): the whole body (pieces, joints) is the
	59 kg body x (width, height, width) of its class (classSize); the root part stays 1.0 over the hips.
	HAND SHAPES (2026-12-06): the body's hand is the fist; the data also holds the swap shapes (Open, Grip, SquatGrip,
	BenchGrip, Point, ThumbsUp), built with each body at the arms level's fist size (k = 1 + 0.62 x arms) and the
	class size: Templates.shapes["Grip_Left"] = { part, offset from the hand piece's centre, bar point from the shape's
	centre }. LifterBodyService welds them on hidden; HandShapeAnimator shows them.
]]

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local MuscleBody = {}

-- Levels are rounded to this before building, so nearby lifters share a body (and the cache stays small).
local STEP = 0.05
local CACHE_SIZE = 12
local Q = 2000
local SKIN = Color3.fromRGB(226, 220, 212)

-- R15 part -> the joint whose mark it carries towards its parent (as LifterBodyService).
local JOINT_OF: { [string]: string } = { LowerTorso = "Root", UpperTorso = "Waist" }
local PARENT_OF: { [string]: string } = { LowerTorso = "HumanoidRootPart", UpperTorso = "LowerTorso" }
for _, side in ipairs({ "Left", "Right" }) do
	JOINT_OF[side .. "UpperArm"] = side .. "Shoulder"
	JOINT_OF[side .. "LowerArm"] = side .. "Elbow"
	JOINT_OF[side .. "Hand"] = side .. "Wrist"
	JOINT_OF[side .. "UpperLeg"] = side .. "Hip"
	JOINT_OF[side .. "LowerLeg"] = side .. "Knee"
	JOINT_OF[side .. "Foot"] = side .. "Ankle"
	PARENT_OF[side .. "UpperArm"] = "UpperTorso"
	PARENT_OF[side .. "LowerArm"] = side .. "UpperArm"
	PARENT_OF[side .. "Hand"] = side .. "LowerArm"
	PARENT_OF[side .. "UpperLeg"] = "LowerTorso"
	PARENT_OF[side .. "LowerLeg"] = side .. "UpperLeg"
	PARENT_OF[side .. "Foot"] = side .. "LowerLeg"
end

type Part = { name: string, kind: number, nv: number, nt: number, origin: Vector3, hole: Vector3?, holes: { Vector3 }?,
	triOff: number, keyOff: { number } }
type Data = { buf: buffer, parts: { Part }, joints: { [string]: Vector3 }, rootNode: Vector3 }
export type Joint = { parent: string, inParent: Vector3, inChild: Vector3 }
export type Shape = { part: MeshPart, offset: Vector3, hole: Vector3 }
export type Templates = {
	body: Model,
	joints: { [string]: Joint },
	rest: { [string]: CFrame },
	neckMark: Vector3,
	scale: Vector3,
	rootAboveSoles: number,
	levels: Vector3,
	classKg: number,
	shapes: { [string]: Shape },
}

local data: Data? = nil
local dataFailed = false
local dataLoading = false
local cache: { [string]: Templates } = {}
local cacheOrder: { string } = {}
local building: { [string]: boolean } = {}

local function dataFolder(): Instance?
	return script.Parent:FindFirstChild("MuscleBodyData")
end

-- Whether the key shapes are in the game at all.
function MuscleBody.available(): boolean
	return dataFolder() ~= nil and not dataFailed
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC: { [number]: number } = {}
for i = 1, 64 do
	DEC[string.byte(B64, i)] = i - 1
end

local function decode(s: string): buffer
	local pad = if s:sub(-2) == "==" then 2 elseif s:sub(-1) == "=" then 1 else 0
	local n = #s // 4 * 3 - pad
	local out = buffer.create(n)
	local o = 0
	for i = 1, #s, 4 do
		local a, b, c, d = s:byte(i, i + 3)
		local v = (DEC[a] or 0) * 262144 + (DEC[b or 0] or 0) * 4096 + (DEC[c or 0] or 0) * 64 + (DEC[d or 0] or 0)
		for k = 2, 0, -1 do
			if o < n then
				buffer.writeu8(out, o, bit32.band(bit32.rshift(v, 8 * k), 255))
				o += 1
			end
		end
		if i % 400000 == 1 then
			task.wait()
		end
	end
	return out
end

local function readVec(buf: buffer, p: number): Vector3
	return Vector3.new(buffer.readf32(buf, p), buffer.readf32(buf, p + 4), buffer.readf32(buf, p + 8))
end

local KEY_COUNT = { [0] = 27, [1] = 5, [2] = 3, [3] = 1, [4] = 4 }
-- (kind 3 = a hand shape: one key at the arms-0 fist size, its origin relative to that fist's centre, then its bar point)
local SHAPE_KIND = 3
-- (kind 4 = a GRIP shape fitted to the bar on every body, 2026-12-06: like kind 3 but FOUR keys, arms 0 / 1 x class 59 /
-- 120 kg, each with its own bar point; blended by arms and class so the bar sits between the palm and the fingers,
-- export_body_morph / build_muscle_grips_01.py)
local GRIP_KIND = 4
local function isShape(kind: number): boolean
	return kind == SHAPE_KIND or kind == GRIP_KIND
end

-- The key shapes, decoded once (others asking at the same time wait for it).
local function getData(): Data?
	while dataLoading do
		task.wait(0.1)
	end
	if data or dataFailed then
		return data
	end
	local folder = dataFolder()
	if folder == nil then
		dataFailed = true
		return nil
	end
	dataLoading = true
	local ok, result = pcall(function(): Data
		local chunks = folder:GetChildren()
		table.sort(chunks, function(a, b)
			return a.Name < b.Name
		end)
		local texts = {}
		for _, c in ipairs(chunks) do
			if c:IsA("StringValue") then
				table.insert(texts, c.Value)
			end
		end
		local buf = decode(table.concat(texts))
		assert(buffer.readstring(buf, 0, 4) == "MBD2", "not MBD2 data")
		local nParts = buffer.readu16(buf, 4)
		local nJoints = buffer.readu8(buf, 6)
		local p = 7
		local joints: { [string]: Vector3 } = {}
		for _ = 1, nJoints do
			local len = buffer.readu8(buf, p)
			joints[buffer.readstring(buf, p + 1, len)] = readVec(buf, p + 1 + len)
			p += 1 + len + 12
		end
		local rootNode = readVec(buf, p)
		p += 12
		local parts: { Part } = {}
		for _ = 1, nParts do
			local len = buffer.readu8(buf, p)
			local name = buffer.readstring(buf, p + 1, len)
			p += 1 + len
			local kind = buffer.readu8(buf, p)
			local nv, nt = buffer.readu32(buf, p + 1), buffer.readu32(buf, p + 5)
			local origin = readVec(buf, p + 9)
			p += 21
			local hole: Vector3? = nil
			local holes: { Vector3 }? = nil
			if kind == SHAPE_KIND then
				hole = readVec(buf, p)
				p += 12
			elseif kind == GRIP_KIND then
				local list = {}
				for i = 1, KEY_COUNT[GRIP_KIND] do
					list[i] = readVec(buf, p)
					p += 12
				end
				holes = list
			end
			local triOff = p
			p += nt * 6
			local keyOff = {}
			for k = 1, KEY_COUNT[kind] do
				keyOff[k] = p
				p += nv * 9
			end
			table.insert(parts, { name = name, kind = kind, nv = nv, nt = nt, origin = origin, hole = hole, holes = holes, triOff = triOff,
				keyOff = keyOff })
		end
		assert(p == buffer.len(buf), "data size mismatch")
		return { buf = buf, parts = parts, joints = joints, rootNode = rootNode }
	end)
	dataLoading = false
	if not ok then
		dataFailed = true
		warn("[MuscleBody] could not read the key shapes: " .. tostring(result))
		return nil
	end
	data = result
	return data
end

-- Piecewise-straight weights of `levels` (sorted key levels) at v.
local function lineWeights(levels: { number }, v: number): { [number]: number }
	local w = {}
	v = math.clamp(v, levels[1], levels[#levels])
	for i = 1, #levels - 1 do
		if v <= levels[i + 1] then
			local f = (v - levels[i]) / (levels[i + 1] - levels[i])
			w[i] = 1 - f
			w[i + 1] = f
			return w
		end
	end
	w[#levels] = 1
	return w
end

local GRID = { 0, 0.5, 1 }
local ARMS = { 0, 0.25, 0.5, 0.75, 1 }

-- Each key's weight for a piece of `kind` at these levels (MBD2 key orders: export_body_morph.KEYS).
local function weights(kind: number, sq: number, dl: number, bn: number, classKg: number?): { [number]: number }
	if kind == SHAPE_KIND then
		return { [1] = 1 }
	elseif kind == GRIP_KIND then
		-- keys: (arms 0, 59), (arms 1, 59), (arms 0, 120), (arms 1, 120)
		local a = math.clamp((dl + bn) / 2, 0, 1)
		local c = math.clamp(((classKg or 59) - 59) / (120 - 59), 0, 1)
		return { [1] = (1 - a) * (1 - c), [2] = a * (1 - c), [3] = (1 - a) * c, [4] = a * c }
	elseif kind == 1 then
		return lineWeights(ARMS, (dl + bn) / 2)
	elseif kind == 2 then
		return lineWeights(GRID, sq)
	end
	local a, b, c = lineWeights(GRID, sq), lineWeights(GRID, dl), lineWeights(GRID, bn)
	local w = {}
	for i, wi in pairs(a) do
		for j, wj in pairs(b) do
			for k, wk in pairs(c) do
				local ww = wi * wj * wk
				if ww > 0 then
					w[(i - 1) * 9 + (j - 1) * 3 + k] = ww
				end
			end
		end
	end
	return w
end

-- The size of a weight class's body against the 59 kg body (GAME_DESIGN §38.2): (width, height, width).
function MuscleBody.classSize(classKg: number): Vector3
	local m = math.max(classKg, 59) / 59
	local h = m ^ 0.16
	local w = math.sqrt(m / h)
	return Vector3.new(w, h, w)
end

-- The even size factor of the hands for a class size (width, height, width): the cube root of their product.
function MuscleBody.handScale(size: Vector3): number
	return (size.X * size.Y * size.Z) ^ (1 / 3)
end

-- One piece at these levels and size (`size` per axis; a hand shape also x `k`): its MeshPart (centred on its own
-- bounds, placed at its rest place; a shape is placed by the caller) and its lowest point.
local function buildPiece(d: Data, part: Part, sq: number, dl: number, bn: number, size: Vector3, k: number,
	classKg: number?): (MeshPart?, number)
	local buf = d.buf
	local P = table.create(part.nv, Vector3.zero)
	local N = table.create(part.nv, Vector3.zero)
	for k, ww in pairs(weights(part.kind, sq, dl, bn, classKg)) do
		local off = part.keyOff[k]
		local noff = off + part.nv * 6
		local s = ww / Q
		for i = 0, part.nv - 1 do
			local q = off + i * 6
			P[i + 1] += Vector3.new(buffer.readi16(buf, q), buffer.readi16(buf, q + 2), buffer.readi16(buf, q + 4)) * s
			local r = noff + i * 3
			N[i + 1] += Vector3.new(buffer.readi8(buf, r), buffer.readi8(buf, r + 1), buffer.readi8(buf, r + 2)) * ww
		end
	end
	-- (the class size, and a shape's fist size: points x size; shading directions / size, so they stay square to the
	-- stretched surface. P is relative to the piece's origin, so the origin moves with the size too: see the CFrame)
	local shapeK = if isShape(part.kind) then k else 1
	local inv = Vector3.new(1 / size.X, 1 / size.Y, 1 / size.Z)
	-- (HANDS GROW EVENLY, user 2026-12-06 "Yes, grow evenly": the class size stretched the hands like the body, x1.35
	-- wide but x1.12 long at 120 kg, a palm too wide for its fingers. The fists and every hand shape now grow by one
	-- even factor, the cube root of the class's width x height x width (120 kg: x1.27), the fist about its wrist joint
	-- so it stays on the forearm; their shading needs no correction)
	local even = MuscleBody.handScale(size)
	local fistSide = if part.name == "LeftHand" then "Left" elseif part.name == "RightHand" then "Right" else nil
	local wrist = if fistSide then d.joints[fistSide .. "Wrist"] else nil
	for i = 1, part.nv do
		if isShape(part.kind) then
			P[i] = P[i] * even * shapeK
		elseif wrist then
			P[i] = wrist * size + (part.origin + P[i] - wrist) * even - part.origin * size
		else
			P[i] = P[i] * size * shapeK
			N[i] = N[i] * inv
		end
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for i = 1, part.nv do
		lo = lo:Min(P[i])
		hi = hi:Max(P[i])
	end
	local centre = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	local ids = table.create(part.nv)
	for i = 1, part.nv do
		ids[i] = em:AddVertex(P[i] - centre)
	end
	for t = 0, part.nt - 1 do
		local q = part.triOff + t * 6
		em:AddTriangle(ids[buffer.readu16(buf, q) + 1], ids[buffer.readu16(buf, q + 2) + 1], ids[buffer.readu16(buf, q + 4) + 1])
	end
	-- the body's own shading (welded across the seams in Blender; recalculated per piece it drew lines at the seams)
	for i = 1, part.nv do
		local n = N[i]
		if n.Magnitude > 1e-6 then
			for _, nid in ipairs(em:GetVertexNormals(ids[i])) do
				em:SetNormal(nid, n.Unit)
			end
		end
	end
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if result ~= Enum.CreateContentResult.Success then
		em:Destroy()
		warn("[MuscleBody] " .. part.name .. ": " .. tostring(result))
		return nil, 0
	end
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	em:Destroy()
	if not ok then
		warn("[MuscleBody] " .. part.name .. ": " .. tostring(mp))
		return nil, 0
	end
	local piece = mp :: MeshPart
	piece.Name = part.name
	piece.Anchored = true
	piece.CanCollide = false
	piece.Material = Enum.Material.SmoothPlastic
	piece.Color = SKIN
	piece.CFrame = CFrame.new(part.origin * size + centre)
	return piece, part.origin.Y * size.Y + lo.Y
end

local function templatesFolder(): Folder
	local folder = ServerStorage:FindFirstChild("LifterBodyTemplates")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "LifterBodyTemplates"
	made.Parent = ServerStorage
	return made
end

local function round(v: number): number
	return math.clamp(math.floor(v / STEP + 0.5) * STEP, 0, 1)
end

-- The levels a body for these levels is really built at (each rounded to STEP): the same Vector3 templatesFor puts in
-- its `levels`, so a worn body can be compared with the one the player should have now (BodyRefreshService).
function MuscleBody.rounded(squat: number, deadlift: number, bench: number): Vector3
	return Vector3.new(round(squat), round(deadlift), round(bench))
end

--[[
	The body for these levels (each 0..1; rounded to STEP) and weight class (its kg: 59, 66 ... 120; 120+ = 120), built
	once and cached. Nil if the key shapes are missing or a piece could not be made (the caller keeps the build's own
	body).
]]
function MuscleBody.templatesFor(squat: number, deadlift: number, bench: number, classKg: number?): Templates?
	local sq, dl, bn = round(squat), round(deadlift), round(bench)
	local kg = math.clamp(math.floor((classKg or 59) + 0.5), 59, 120)
	local size = MuscleBody.classSize(kg)
	local k = 1 + 0.62 * (dl + bn) / 2         -- (the fist's size at this arms level: build_muscle_pieces_01)
	local key = string.format("%.2f_%.2f_%.2f_%d", sq, dl, bn, kg)
	while building[key] do
		task.wait(0.1)
	end
	if cache[key] then
		return cache[key]
	end
	local d = getData()
	if d == nil then
		return nil
	end
	building[key] = true
	local t0 = os.clock()
	local body = Instance.new("Model")
	body.Name = "MuscleBody_" .. key
	local rest: { [string]: CFrame } = {}
	local soles = math.huge
	local failed = false
	local shapes: { [string]: Shape } = {}
	local shapesFolder = Instance.new("Folder")
	shapesFolder.Name = "HandShapes"
	shapesFolder.Parent = body
	for _, part in ipairs(d.parts) do
		local piece, lowest = buildPiece(d, part, sq, dl, bn, size, k, kg)
		if piece == nil then
			failed = true
			break
		end
		if isShape(part.kind) then
			-- "Shape_Grip_Left" -> "Grip_Left", placed from its hand piece (the hands come before the shapes)
			local shapeName, side = string.match(part.name, "^Shape_(.+)_(%a+)$")
			local hand = rest[(side or "") .. "Hand"]
			if shapeName and side and hand then
				-- (the blended mesh is centred on its own bounds: `centre` from the key origin, 0 for one key)
				local even = MuscleBody.handScale(size)
				local centre = piece.CFrame.Position - part.origin * size
				local hole = part.hole or Vector3.zero
				if part.holes then
					hole = Vector3.zero
					for i, ww in pairs(weights(part.kind, sq, dl, bn, kg)) do
						hole += part.holes[i] * ww
					end
				end
				local offset = part.origin * even * k + centre
				piece.Name = shapeName .. "_" .. side
				piece.CFrame = CFrame.new(hand.Position + offset)
				piece.Parent = shapesFolder
				shapes[piece.Name] = { part = piece, offset = offset, hole = hole * even * k - centre }
			else
				piece:Destroy()
			end
			task.wait()
			continue
		end
		piece.Parent = body
		rest[part.name] = piece.CFrame
		if part.name == "LeftFoot" or part.name == "RightFoot" then
			soles = math.min(soles, lowest)
		end
		task.wait()
	end
	if failed then
		body:Destroy()
		building[key] = nil
		return nil
	end
	-- each joint in its two pieces (the root's parent is the HumanoidRootPart, centred on the root node)
	-- (the joints x the class size; the root part's centre stays 1.0 over the hips: Roblox's root part doesn't grow)
	local joints: { [string]: Joint } = {}
	local rootRaw = d.joints.Root or d.rootNode
	local rootNode = rootRaw * size + (d.rootNode - rootRaw)
	for partName, jointName in pairs(JOINT_OF) do
		local at = if d.joints[jointName] then d.joints[jointName] * size else nil
		local parentName = PARENT_OF[partName]
		local parentCentre = if parentName == "HumanoidRootPart" then rootNode else (rest[parentName] :: CFrame).Position
		if at and rest[partName] then
			joints[jointName] = { parent = parentName, inParent = at - parentCentre, inChild = at - rest[partName].Position }
		end
	end
	local neck = if d.joints.Neck then d.joints.Neck * size else rest.UpperTorso.Position
	local t: Templates = {
		body = body,
		joints = joints,
		rest = rest,
		neckMark = neck - rest.UpperTorso.Position,
		scale = Vector3.one,
		rootAboveSoles = rootNode.Y - soles,
		levels = Vector3.new(sq, dl, bn),
		classKg = kg,
		shapes = shapes,
	}
	body.Parent = templatesFolder()
	cache[key] = t
	table.insert(cacheOrder, key)
	while #cacheOrder > CACHE_SIZE do
		local oldest = table.remove(cacheOrder, 1) :: string
		local gone = cache[oldest]
		cache[oldest] = nil
		if gone then
			gone.body:Destroy()
		end
	end
	building[key] = nil
	print(string.format("[MuscleBody] body %s built in %.0f ms", key, (os.clock() - t0) * 1000))
	return t
end

return MuscleBody
