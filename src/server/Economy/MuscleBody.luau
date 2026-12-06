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

	templatesFor(squat, deadlift, bench) returns what LifterBodyService's swap needs: the body model (pieces at their
	rest places, Roblox axes, feet on y = 0), each joint's place in its two parts, each piece's rest CFrame, the neck
	mark and the root node's height above the soles. Server only; looks only (never strength).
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

type Part = { name: string, kind: number, nv: number, nt: number, origin: Vector3, triOff: number, keyOff: { number } }
type Data = { buf: buffer, parts: { Part }, joints: { [string]: Vector3 }, rootNode: Vector3 }
export type Joint = { parent: string, inParent: Vector3, inChild: Vector3 }
export type Templates = {
	body: Model,
	joints: { [string]: Joint },
	rest: { [string]: CFrame },
	neckMark: Vector3,
	scale: Vector3,
	rootAboveSoles: number,
	levels: Vector3,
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

local KEY_COUNT = { [0] = 27, [1] = 5, [2] = 3 }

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
			local triOff = p
			p += nt * 6
			local keyOff = {}
			for k = 1, KEY_COUNT[kind] do
				keyOff[k] = p
				p += nv * 9
			end
			table.insert(parts, { name = name, kind = kind, nv = nv, nt = nt, origin = origin, triOff = triOff, keyOff = keyOff })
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
local function weights(kind: number, sq: number, dl: number, bn: number): { [number]: number }
	if kind == 1 then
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

-- One piece at these levels: its MeshPart (centred on its own bounds, placed at its rest place) and its lowest point.
local function buildPiece(d: Data, part: Part, sq: number, dl: number, bn: number): (MeshPart?, number)
	local buf = d.buf
	local P = table.create(part.nv, Vector3.zero)
	local N = table.create(part.nv, Vector3.zero)
	for k, ww in pairs(weights(part.kind, sq, dl, bn)) do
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
	piece.CFrame = CFrame.new(part.origin + centre)
	return piece, part.origin.Y + lo.Y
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

--[[
	The body for these levels (each 0..1; rounded to STEP), built once and cached. Nil if the key shapes are missing or
	a piece could not be made (the caller keeps the build's own body).
]]
function MuscleBody.templatesFor(squat: number, deadlift: number, bench: number): Templates?
	local sq, dl, bn = round(squat), round(deadlift), round(bench)
	local key = string.format("%.2f_%.2f_%.2f", sq, dl, bn)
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
	for _, part in ipairs(d.parts) do
		local piece, lowest = buildPiece(d, part, sq, dl, bn)
		if piece == nil then
			failed = true
			break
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
	local joints: { [string]: Joint } = {}
	for partName, jointName in pairs(JOINT_OF) do
		local at = d.joints[jointName]
		local parentName = PARENT_OF[partName]
		local parentCentre = if parentName == "HumanoidRootPart" then d.rootNode else (rest[parentName] :: CFrame).Position
		if at and rest[partName] then
			joints[jointName] = { parent = parentName, inParent = at - parentCentre, inChild = at - rest[partName].Position }
		end
	end
	local neck = d.joints.Neck or rest.UpperTorso.Position
	local t: Templates = {
		body = body,
		joints = joints,
		rest = rest,
		neckMark = neck - rest.UpperTorso.Position,
		scale = Vector3.one,
		rootAboveSoles = d.rootNode.Y - soles,
		levels = Vector3.new(sq, dl, bn),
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
