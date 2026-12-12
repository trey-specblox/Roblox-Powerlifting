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

	THICKNESS BY WEIGHT CLASS (user 2026-12-07, GAME_DESIGN §38.2: "Yes, grow to 120"): the big body built first "looks
	right, not for a 59kg lifter". There are now TWO sets of key shapes with the same points: MuscleBodyData (the big
	body, with the hand shapes and grips) and MuscleBodyDataLean (the lean, muscular 59 kg body). A body is the lean
	set blended into the big one by its class: thickness(classKg) = (kg - 59) / 61, 0 at 59 kg, 1 at 120 kg. The
	fist's growth with the arms goes with it (k = 1 + (0.20 + 0.42 x thickness) x arms; the lean set's fists are
	built x1.20, the big set's x1.62). Without the lean folder every class is the big body, as before.
	SLIMMER BIG ARMS (user 2026-12-10, "B, 30% slimmer", GAME_DESIGN §38.2): the big set's arms are drawn in toward their bones
	by 30% on a fully trained arm (art/scripts/slim_big_arms.py, run on MuscleBodyData); blended by class like the rest.
	THE 53 KG STARTER (user 2026-12-07, "Yes, shrink the 53"): below 59 kg the whole body is smaller in EVERY
	direction, kg / 59 (53 kg: x0.898); 59 kg and everything fitted to it keep their size.
	FAT (user 2026-12-08: "There should be no reason a untrained 120kg, looks so much smaller than a trained 120kg";
	prototype approved 2026-12-09, "Looks right"; GAME_DESIGN §38.2): MuscleBodyDataFat holds, per point, how far it
	moves on a FULLY fat body (round belly, thick limbs, arms hanging a little wider), in the plain 59 kg body's space
	(art/scripts/make_body_fat_01.py, export_body_fat.py, format MBF1). Every body adds fat x those offsets before the
	class size: fat = thickness(class) x (1 - the three lifts' average). None at 53 / 59 kg, full on an untrained
	120 kg lifter, half on a 120 kg lifter halfway grown, none when maxed. The elbows and wrists move out with the arms.
	Without the folder there is no fat, as before.
	THINNED (user 2026-12-09: "optimize everything you make"): the folders hold the body at 22,249 triangles (was
	61,024), the same look (art/scripts/slim_muscle_body.py; the full detail is kept in art/exports/muscle_body_full).
	MuscleBodyDataLight (MBL1) lists an even lighter pick of the same points, 13,441 triangles, for figures mostly seen
	from far away: templatesFor(..., true). Same size, joints and hands; only fewer points.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CoachBodyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CoachBodyConfig"))

local MuscleBody = {}

-- Levels are rounded to this before building, so nearby lifters share a body (and the cache stays small).
local STEP = 0.05
local CACHE_SIZE = 12
local Q = 2000
local SKIN = Color3.fromRGB(226, 220, 212)
-- THE OPEN HAND SITS ON THE WRIST (user 2026-12-09: "The standing hand is detached from the muscle body, fix it. Just
-- like how the cartoon body had the hands"). The key shapes hold the Open hand where the cartoon arm's wrist was, about
-- 0.2 studs to the body's side of the muscle forearm's end (the other shapes were put on the fist's own place), so
-- the hand hung beside the forearm's round end. It is MOVED, never reshaped: this much from where the data has it, in
-- the LEFT hand's frame at 59 kg and fist size 1 (x is mirrored for the right hand; it grows with the hand like the
-- shape itself). Measured in a Studio play test: the hand's wrist end then sits centred on the forearm's end.
-- (if export_body_morph.py dump_shapes is ever changed to place the Open hand itself, set this to zero)
local SHAPE_SHIFT: { [string]: Vector3 } = { Open = Vector3.new(-0.2205, 0, -0.0646) }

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
type Data = { buf: buffer, parts: { Part }, byName: { [string]: Part }, joints: { [string]: Vector3 }, rootNode: Vector3 }
-- One set of key shapes: its folder next to this script, decoded once.
type Slot = { folderName: string, data: Data?, failed: boolean, loading: boolean }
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
	coach: string?, -- a coach's own body (coachTemplates): his name
}

local MAIN: Slot = { folderName = "MuscleBodyData", data = nil, failed = false, loading = false }
local LEAN: Slot = { folderName = "MuscleBodyDataLean", data = nil, failed = false, loading = false }
-- The fat offsets (MBF1): per part where its points' offsets and shading changes start, and the joints' moves.
type FatPart = { nv: number, dOff: number, nOff: number }
type FatData = { buf: buffer, byName: { [string]: FatPart }, joints: { [string]: Vector3 } }
local FAT_FOLDER = "MuscleBodyDataFat"
local fatData: FatData? = nil
local fatTried = false
local fatLoading = false
-- The light pick (MBL1): per part how many points and triangles, and where its point list and triangles start.
type LightPart = { nv: number, nt: number, pOff: number, triOff: number }
type LightData = { buf: buffer, byName: { [string]: LightPart } }
local LIGHT_FOLDER = "MuscleBodyDataLight"
local lightData: LightData? = nil
local lightTried = false
local lightLoading = false
local cache: { [string]: Templates } = {}
local cacheOrder: { string } = {}
local building: { [string]: boolean } = {}

local function dataFolder(slot: Slot): Instance?
	return script.Parent:FindFirstChild(slot.folderName)
end

-- Whether the key shapes are in the game at all.
function MuscleBody.available(): boolean
	return dataFolder(MAIN) ~= nil and not MAIN.failed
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

-- A set's key shapes, decoded once (others asking at the same time wait for it).
local function getData(slot: Slot): Data?
	while slot.loading do
		task.wait(0.1)
	end
	if slot.data or slot.failed then
		return slot.data
	end
	local folder = dataFolder(slot)
	if folder == nil then
		slot.failed = true
		return nil
	end
	slot.loading = true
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
		local byName: { [string]: Part } = {}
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
			local made: Part = { name = name, kind = kind, nv = nv, nt = nt, origin = origin, hole = hole, holes = holes,
				triOff = triOff, keyOff = keyOff }
			table.insert(parts, made)
			byName[name] = made
		end
		assert(p == buffer.len(buf), "data size mismatch")
		return { buf = buf, parts = parts, byName = byName, joints = joints, rootNode = rootNode }
	end)
	slot.loading = false
	if not ok then
		slot.failed = true
		warn("[MuscleBody] could not read the key shapes in " .. slot.folderName .. ": " .. tostring(result))
		return nil
	end
	slot.data = result
	return slot.data
end

local function readChunks(folder: Instance): buffer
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
	return decode(table.concat(texts))
end

-- The fat offsets, decoded once; nil (no fat) if the folder is missing or broken.
local function getFat(): FatData?
	while fatLoading do
		task.wait(0.1)
	end
	if fatTried then
		return fatData
	end
	fatTried = true
	local folder = script.Parent:FindFirstChild(FAT_FOLDER)
	if folder == nil then
		return nil
	end
	fatLoading = true
	local ok, result = pcall(function(): FatData
		local buf = readChunks(folder)
		assert(buffer.readstring(buf, 0, 4) == "MBF1", "not MBF1 data")
		local nParts = buffer.readu16(buf, 4)
		local nJoints = buffer.readu8(buf, 6)
		local p = 7
		local joints: { [string]: Vector3 } = {}
		for _ = 1, nJoints do
			local len = buffer.readu8(buf, p)
			joints[buffer.readstring(buf, p + 1, len)] = readVec(buf, p + 1 + len)
			p += 1 + len + 12
		end
		local byName: { [string]: FatPart } = {}
		for _ = 1, nParts do
			local len = buffer.readu8(buf, p)
			local name = buffer.readstring(buf, p + 1, len)
			local nv = buffer.readu32(buf, p + 1 + len)
			p += 1 + len + 4
			byName[name] = { nv = nv, dOff = p, nOff = p + nv * 6 }
			p += nv * 9
		end
		assert(p == buffer.len(buf), "fat data size mismatch")
		return { buf = buf, byName = byName, joints = joints }
	end)
	fatLoading = false
	if not ok then
		warn("[MuscleBody] could not read the fat offsets: " .. tostring(result))
		return nil
	end
	fatData = result
	return fatData
end

-- The light pick, decoded once; nil (the normal body) if the folder is missing or broken.
local function getLight(): LightData?
	while lightLoading do
		task.wait(0.1)
	end
	if lightTried then
		return lightData
	end
	lightTried = true
	local folder = script.Parent:FindFirstChild(LIGHT_FOLDER)
	if folder == nil then
		return nil
	end
	lightLoading = true
	local ok, result = pcall(function(): LightData
		local buf = readChunks(folder)
		assert(buffer.readstring(buf, 0, 4) == "MBL1", "not MBL1 data")
		local p = 6
		local byName: { [string]: LightPart } = {}
		for _ = 1, buffer.readu16(buf, 4) do
			local len = buffer.readu8(buf, p)
			local name = buffer.readstring(buf, p + 1, len)
			p += 1 + len
			local nv, nt = buffer.readu32(buf, p), buffer.readu32(buf, p + 4)
			p += 8
			byName[name] = { nv = nv, nt = nt, pOff = p, triOff = p + nv * 2 }
			p += nv * 2 + nt * 6
		end
		assert(p == buffer.len(buf), "light data size mismatch")
		return { buf = buf, byName = byName }
	end)
	lightLoading = false
	if not ok then
		warn("[MuscleBody] could not read the light pick: " .. tostring(result))
		return nil
	end
	lightData = result
	return lightData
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

-- The size of a weight class's body against the 59 kg body (GAME_DESIGN §38.2): (width, height, width). Below 59 kg
-- (the 53 kg starter, user 2026-12-07) the body is smaller in every direction by its bodyweight: 53 kg = x0.898.
function MuscleBody.classSize(classKg: number): Vector3
	if classKg < 59 then
		local s = math.max(classKg, 53) / 59
		return Vector3.new(s, s, s)
	end
	-- (user 2026-12-11, "120 kg at 7.2": each class clearly bigger in every direction; was height m^0.16, width
	--  sqrt(m / h), which left a 120 kg only ~10% taller than a 59 kg)
	local m = classKg / 59
	return Vector3.new(m ^ 0.56, m ^ 0.30, m ^ 0.56)
end

-- How wide a built body is hand to hand, and how deep, at rest (studs): for seats and lines (nobody inside anybody).
function MuscleBody.restExtent(t: Templates): (number, number)
	local lo, hi, back, front = math.huge, -math.huge, math.huge, -math.huge
	for _, p in ipairs(t.body:GetChildren()) do
		local rest = t.rest[p.Name]
		if p:IsA("BasePart") and rest then
			lo, hi = math.min(lo, rest.Position.X - p.Size.X / 2), math.max(hi, rest.Position.X + p.Size.X / 2)
			back, front = math.min(back, rest.Position.Z - p.Size.Z / 2), math.max(front, rest.Position.Z + p.Size.Z / 2)
		end
	end
	return hi - lo, front - back
end

-- The head's size on a weight class's body (the Humanoid's HeadScale, user 2026-12-11): it grows with the body's
-- height from 59 kg up (120 kg x1.24); the 53 kg starter keeps the 59 kg's head.
function MuscleBody.headScale(classKg: number): number
	return if classKg < 59 then 1 else MuscleBody.classSize(classKg).Y
end

-- How far a weight class's body is from the lean 59 kg body (0) to the big 120 kg body (1): GAME_DESIGN §38.2,
-- user 2026-12-07 "Yes, grow to 120".
function MuscleBody.thickness(classKg: number): number
	return math.clamp((classKg - 59) / (120 - 59), 0, 1)
end

-- How fat a body is (0..1, GAME_DESIGN §38.2, user 2026-12-08): heavier classes carry more, training replaces it.
-- thickness(class) x (1 - the average of the three lift levels): 0 at 53 / 59 kg, 1 for an untrained 120 kg lifter.
function MuscleBody.fatAmount(classKg: number, squat: number, deadlift: number, bench: number): number
	local lifts = math.clamp((squat + deadlift + bench) / 3, 0, 1)
	return MuscleBody.thickness(classKg) * (1 - lifts)
end

-- The even size factor of the hands for a class size (width, height, width): the cube root of their product.
function MuscleBody.handScale(size: Vector3): number
	return (size.X * size.Y * size.Z) ^ (1 / 3)
end

-- One piece at these levels and size (`size` per axis; a hand shape also x `k`): its MeshPart (centred on its own
-- bounds, placed at its rest place; a shape is placed by the caller) and its lowest point.
local function buildPiece(d: Data, part: Part, sq: number, dl: number, bn: number, size: Vector3, k: number,
	classKg: number?, lean: Data?, thick: number, fat: FatData?, fatAmt: number,
	light: LightData?): (MeshPart?, number)
	local buf = d.buf
	local P = table.create(part.nv, Vector3.zero)
	local N = table.create(part.nv, Vector3.zero)
	-- (THICKNESS BY CLASS: a body piece is the lean set's piece blended into the big set's, point for point; the hand
	-- shapes and grips exist in the big set only. A lean piece that does not match is left out: the big body then)
	local leanPart = if lean and not isShape(part.kind) then lean.byName[part.name] else nil
	if leanPart and (leanPart.nv ~= part.nv or leanPart.kind ~= part.kind) then
		leanPart = nil
	end
	local sets: { { buf: buffer, part: Part, share: number } } = {}
	if lean and leanPart and thick < 1 then
		if thick > 0 then
			table.insert(sets, { buf = buf, part = part, share = thick })
		end
		table.insert(sets, { buf = lean.buf, part = leanPart, share = 1 - thick })
	else
		table.insert(sets, { buf = buf, part = part, share = 1 })
	end
	local keyWeights = weights(part.kind, sq, dl, bn, classKg)
	for _, set in ipairs(sets) do
		local sbuf = set.buf
		for key, ww in pairs(keyWeights) do
			local w = ww * set.share
			local off = set.part.keyOff[key]
			local noff = off + part.nv * 6
			local s = w / Q
			for i = 0, part.nv - 1 do
				local q = off + i * 6
				P[i + 1] += Vector3.new(buffer.readi16(sbuf, q), buffer.readi16(sbuf, q + 2), buffer.readi16(sbuf, q + 4)) * s
				local r = noff + i * 3
				N[i + 1] += Vector3.new(buffer.readi8(sbuf, r), buffer.readi8(sbuf, r + 1), buffer.readi8(sbuf, r + 2)) * w
			end
		end
		-- (each set's points are measured from its own piece's origin; brought to the big set's origin)
		local shift = (set.part.origin - part.origin) * set.share
		if shift.Magnitude > 1e-6 then
			for i = 1, part.nv do
				P[i] += shift
			end
		end
	end
	-- FAT: the fat offsets x the body's fat, in the 59 kg space (before the class size), with their shading change
	local fatPart = if fat and fatAmt > 0 and not isShape(part.kind) then fat.byName[part.name] else nil
	if fat and fatPart and fatPart.nv == part.nv then
		local fbuf = fat.buf
		local s = fatAmt / Q
		for i = 0, part.nv - 1 do
			local q = fatPart.dOff + i * 6
			P[i + 1] += Vector3.new(buffer.readi16(fbuf, q), buffer.readi16(fbuf, q + 2), buffer.readi16(fbuf, q + 4)) * s
			local r = fatPart.nOff + i * 3
			N[i + 1] += Vector3.new(buffer.readi8(fbuf, r), buffer.readi8(fbuf, r + 1), buffer.readi8(fbuf, r + 2)) * fatAmt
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
	-- (on a fat body the wrist has moved out with the arm: the fist grows about where it really is)
	if wrist and fat and fatAmt > 0 and fat.joints[(fistSide :: string) .. "Wrist"] then
		wrist += fat.joints[(fistSide :: string) .. "Wrist"] * fatAmt
	end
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
	-- (the light pick: only its points and its own triangles; centred like the normal piece, so every joint fits)
	local lightPart = if light then light.byName[part.name] else nil
	if light and lightPart then
		local picked, pickedN = table.create(lightPart.nv), table.create(lightPart.nv)
		for i = 0, lightPart.nv - 1 do
			local at = buffer.readu16(light.buf, lightPart.pOff + i * 2) + 1
			picked[i + 1], pickedN[i + 1] = P[at], N[at]
		end
		P, N = picked, pickedN
	end
	local triBuf = if light and lightPart then light.buf else buf
	local triOff = if lightPart then lightPart.triOff else part.triOff
	local em = AssetService:CreateEditableMesh()
	local ids = table.create(#P)
	for i = 1, #P do
		ids[i] = em:AddVertex(P[i] - centre)
	end
	for t = 0, (if lightPart then lightPart.nt else part.nt) - 1 do
		local q = triOff + t * 6
		em:AddTriangle(ids[buffer.readu16(triBuf, q) + 1], ids[buffer.readu16(triBuf, q + 2) + 1],
			ids[buffer.readu16(triBuf, q + 4) + 1])
	end
	-- SKIN COLOUR (2026-12-08, user: "the torso is a different shade then arms ... the shade of skin a player picks for
	-- their avatar is what is displayed"): Roblox paints a humanoid's body parts from one shared colour sheet, each part
	-- reading its own patch of it. A new point reads the patch's very corner (0, 0), where the neighbouring patches bleed
	-- in: the torso came out paler than the arms and the left leg took the head's colour. Every point now reads the
	-- MIDDLE of its part's patch, which is exactly the part's own Color.
	local uvIds = em:GetUVs()
	em:BatchSetValues(uvIds, table.create(#uvIds, Vector2.new(0.5, 0.5)))
	-- the body's own shading (welded across the seams in Blender; recalculated per piece it drew lines at the seams)
	for i = 1, #N do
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
	The body for these levels (each 0..1; rounded to STEP) and weight class (its kg: 59, 66 ... 120; 120+ = 120; below
	59 the lifter's own bodyweight, down to 53), built once and cached. Nil if the key shapes are missing or a piece could not be made (the caller keeps the build's own
	body). light = true: the same body from the light pick (background figures).
]]
-- `fatOverride` (0..1): this much fat whatever the levels say (a coach's own build: CoachBodyConfig fat).
function MuscleBody.templatesFor(squat: number, deadlift: number, bench: number, classKg: number?, light: boolean?,
	fatOverride: number?): Templates?
	local sq, dl, bn = round(squat), round(deadlift), round(bench)
	local kg = math.clamp(math.floor((classKg or 59) + 0.5), 53, 120)
	local size = MuscleBody.classSize(kg)
	local thick = MuscleBody.thickness(kg)
	local key = string.format("%.2f_%.2f_%.2f_%d%s%s", sq, dl, bn, kg, if light then "_light" else "",
		if fatOverride then string.format("_fat%.2f", fatOverride) else "")
	while building[key] do
		task.wait(0.1)
	end
	if cache[key] then
		return cache[key]
	end
	local d = getData(MAIN)
	if d == nil then
		return nil
	end
	-- (the lean set, unless this class is the big body itself; without it every class is the big body, as before)
	local lean = if thick < 1 then getData(LEAN) else nil
	-- (the fist's size at this arms level: build_muscle_pieces_01; x1.20 at max on the lean body, x1.62 on the big one)
	local k = 1 + (if lean then 0.20 + 0.42 * thick else 0.62) * (dl + bn) / 2
	-- (the fat: decided by the rounded levels and the class, so the cache key above already covers it)
	local fatAmt = if fatOverride then math.clamp(fatOverride, 0, 1) else MuscleBody.fatAmount(kg, sq, dl, bn)
	local fat = if fatAmt > 0 then getFat() else nil
	local lightPick = if light then getLight() else nil
	while building[key] do
		task.wait(0.1)
	end
	if cache[key] then
		return cache[key]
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
		local piece, lowest = buildPiece(d, part, sq, dl, bn, size, k, kg, lean, thick, fat, fatAmt, lightPick)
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
				local shift = SHAPE_SHIFT[shapeName]
				if shift then
					offset += Vector3.new(if side == "Left" then shift.X else -shift.X, shift.Y, shift.Z) * even * k
				end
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
		local raw = d.joints[jointName]
		if raw and fat and fat.joints[jointName] then
			raw += fat.joints[jointName] * fatAmt -- (the fat arm's elbow and wrist hang out with it)
		end
		local at = if raw then raw * size else nil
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
	print(string.format("[MuscleBody] body %s (fat %.2f) built in %.0f ms", key, if fat then fatAmt else 0,
		(os.clock() - t0) * 1000))
	return t
end

--[[
	A COACH'S OWN BODY (CoachBodyConfig, user 2026-12-11): the muscle body of his class and levels given his own lengths
	and widths. Every piece is resized and moved by the part of the body it belongs to: the torso about the hips (its
	height between his hips and neck), each leg about its hip (down to the ankle, which stays where it is so the feet
	stand on the floor), each arm about its shoulder (down to his wrist height), the feet and hands keeping their own
	proportions; then the whole coach is scaled. The joints are moved the same way, so the body still bends at them.
	Built once per coach and kept. Nil when the body cannot be made (the coach keeps his cartoon body).
]]
local coachCache: { [string]: Templates } = {}
local coachBuilding: { [string]: boolean } = {}
local JOINT_CHILD: { [string]: string } = {}
for partName, jointName in pairs(JOINT_OF) do
	JOINT_CHILD[jointName] = partName
end

--[[
	STRAIGHT SIDES (a coach's own build, CoachBodyConfig straightSides; user 2026-12-11 on Squatavious: "the belt is
	squeezing the coach, giving him a ring around his body ... remove that curve"). The muscle torso narrows from the
	chest to the waist and widens again at the hips, so a belt sits in a groove. Here every height of the torso between
	its widest place on the chest and its widest place at the hips is widened (sideways only) to `share` of the widest:
	the sides run straight down. The two torso pieces are made again with the moved points; nothing else changes.
]]
local function straightenTorso(body: Model, rest: { [string]: CFrame }, share: number)
	local BIN = 0.05
	type Piece = { part: MeshPart, em: EditableMesh, ids: { number }, local_: { Vector3 }, grow: Vector3 }
	local pieces: { Piece } = {}
	local widest: { [number]: number } = {}
	local top, bottom, most = -math.huge, math.huge, 0
	local chestY, hipY = 0, 0
	for _, name in ipairs({ "UpperTorso", "LowerTorso" }) do
		local part = body:FindFirstChild(name)
		if part == nil or not part:IsA("MeshPart") then
			return
		end
		local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
		local grow = part.Size / part.MeshSize
		local ids = em:GetVertices()
		local locals = table.create(#ids, Vector3.zero)
		local pieceMost, pieceAt = 0, 0
		for i, id in ipairs(ids) do
			local p = em:GetPosition(id)
			locals[i] = p
			local at = rest[name].Position + p * grow
			local bin = math.floor(at.Y / BIN)
			widest[bin] = math.max(widest[bin] or 0, math.abs(at.X))
			if math.abs(at.X) > pieceMost then
				pieceMost, pieceAt = math.abs(at.X), at.Y
			end
		end
		if name == "UpperTorso" then
			chestY = pieceAt
		else
			hipY = pieceAt
		end
		most = math.max(most, pieceMost)
		table.insert(pieces, { part = part, em = em, ids = ids, local_ = locals, grow = grow })
	end
	top, bottom = math.max(chestY, hipY), math.min(chestY, hipY)
	local want = most * share
	for _, piece in ipairs(pieces) do
		local name = piece.part.Name
		for i, id in ipairs(piece.ids) do
			local p = piece.local_[i]
			local at = rest[name].Position + p * piece.grow
			if at.Y >= bottom and at.Y <= top then
				local hw = widest[math.floor(at.Y / BIN)] or want
				if hw > 0 and hw < want then
					local k = want / hw
					local x = (at.X * k - rest[name].Position.X) / piece.grow.X
					piece.em:SetPosition(id, Vector3.new(x, p.Y, p.Z))
				end
			end
		end
		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(piece.em))
		piece.em:Destroy()
		if result == Enum.CreateContentResult.Success then
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok and mp then
				local made = mp :: MeshPart
				made.Name = name
				made.Anchored = piece.part.Anchored
				made.CanCollide = false
				made.Material = piece.part.Material
				made.Color = piece.part.Color
				made.Size = made.Size * piece.grow
				made.CFrame = piece.part.CFrame
				made.Parent = body
				piece.part:Destroy()
			end
		end
	end
end

local function buildCoach(name: string, spec: CoachBodyConfig.Spec): Templates?
	local lv = spec.levels
	local base = MuscleBody.templatesFor(lv.X, lv.Y, lv.Z, spec.classKg, nil, spec.fat)
	if base == nil then
		return nil
	end
	-- (the widths are against the class body before the classes grew on 2026-12-11: take that growth back out)
	local grown = if spec.classKg >= 59 then (spec.classKg / 59) ^ 0.14 else 1
	local Wt, Dt = spec.torsoWidth / grown, spec.torsoDepth / grown
	local Wl, Wa, Wh = spec.legWidth / grown, spec.armWidth / grown, spec.handSize / grown
	local k = spec.scale
	local function jointAt(jointName: string): Vector3
		return base.rest[JOINT_CHILD[jointName]].Position + base.joints[jointName].inChild
	end
	local hip0 = jointAt("LeftHip").Y
	local neck0 = base.rest.UpperTorso.Position + base.neckMark
	local T = (spec.neck - spec.hip) / (neck0.Y - hip0)
	local function torso(p: Vector3): Vector3
		return Vector3.new(p.X * Wt, spec.hip + (p.Y - hip0) * T, p.Z * Dt)
	end
	type Map = { at: (Vector3) -> Vector3, size: Vector3 }
	local maps: { [string]: Map } = {
		UpperTorso = { at = torso, size = Vector3.new(Wt, T, Dt) },
		-- (the waist and hips may be thicker than the chest's width says: CoachBodyConfig waistWidth)
		LowerTorso = { at = torso, size = if spec.waistWidth
			then Vector3.new(spec.waistWidth / grown, T, spec.waistWidth / grown) else Vector3.new(Wt, T, Dt) },
	}
	local ankleSoles = 0
	for _, side in ipairs({ "Left", "Right" }) do
		local hip, ankle = jointAt(side .. "Hip"), jointAt(side .. "Ankle")
		local hip2 = torso(hip)
		local L = (hip2.Y - ankle.Y) / (hip.Y - ankle.Y)
		local legSize = Vector3.new(Wl, L, Wl)
		local function leg(p: Vector3): Vector3
			return hip2 + (p - hip) * legSize
		end
		local ankle2 = leg(ankle)
		local footSize = Vector3.new(Wl, 1, math.max(Wl, 1))
		maps[side .. "UpperLeg"] = { at = leg, size = legSize }
		maps[side .. "LowerLeg"] = { at = leg, size = legSize }
		maps[side .. "Foot"] = { at = function(p: Vector3): Vector3
			return ankle2 + (p - ankle) * footSize
		end, size = footSize }
		ankleSoles = ankle2.Y - ankle.Y -- (the feet keep their height: the soles move with the ankle)
		local shoulder, wrist = jointAt(side .. "Shoulder"), jointAt(side .. "Wrist")
		local shoulder2 = torso(shoulder)
		local A = (shoulder2.Y - spec.wrist) / (shoulder.Y - wrist.Y)
		local armSize = Vector3.new(Wa, A, Wa)
		local function arm(p: Vector3): Vector3
			return shoulder2 + (p - shoulder) * armSize
		end
		-- (a hand tucked up into the end of the forearm, its wrist joint with it: CoachBodyConfig handTuck)
		local wrist2 = arm(wrist) + (shoulder2 - arm(wrist)).Unit * (spec.handTuck or 0)
		maps[side .. "UpperArm"] = { at = arm, size = armSize }
		maps[side .. "LowerArm"] = { at = arm, size = armSize }
		maps[side .. "Hand"] = { at = function(p: Vector3): Vector3
			return wrist2 + (p - wrist) * Wh
		end, size = Vector3.one * Wh }
	end
	local body = Instance.new("Model")
	body.Name = "CoachBody_" .. name
	local rest: { [string]: CFrame } = {}
	for partName, map in pairs(maps) do
		local template = base.body:FindFirstChild(partName)
		if template == nil or not template:IsA("BasePart") or base.rest[partName] == nil then
			body:Destroy()
			return nil
		end
		local piece = template:Clone()
		local size = template.Size * map.size
		local at = map.at(base.rest[partName].Position)
		-- (a shin stretched long reaches as far past the ankle, through the sole: it ends where it did, inside the foot)
		local bottom0 = base.rest[partName].Position.Y - template.Size.Y / 2
		if string.find(partName, "LowerLeg") and at.Y - size.Y / 2 < bottom0 then
			local cut = bottom0 - (at.Y - size.Y / 2)
			size -= Vector3.new(0, cut, 0)
			at += Vector3.new(0, cut / 2, 0)
		end
		piece.Size = size * k
		rest[partName] = CFrame.new(at * k) * base.rest[partName].Rotation
		piece.CFrame = rest[partName]
		piece.Parent = body
	end
	if spec.straightSides then
		straightenTorso(body, rest, spec.straightSides)
	end
	-- the joints, moved with the piece below them (each map meets its neighbour's at the joint)
	-- (the root node stays where the game keeps it, the same distance over the Root joint as on every body: the root part
	--  does not grow; the HumanoidRootPart's RootRigAttachment is never moved)
	local rootJoint = base.joints.Root
	local rootNode0 = jointAt("Root") - rootJoint.inParent
	local rootNode = torso(jointAt("Root")) * k - rootJoint.inParent
	local joints: { [string]: Joint } = {}
	for jointName, joint in pairs(base.joints) do
		local child = JOINT_CHILD[jointName]
		local at = maps[child].at(jointAt(jointName)) * k
		local parentCentre = if joint.parent == "HumanoidRootPart" then rootNode else rest[joint.parent].Position
		joints[jointName] = { parent = joint.parent, inParent = at - parentCentre, inChild = at - rest[child].Position }
	end
	-- the hand shapes, with their hands
	local shapes: { [string]: Shape } = {}
	local shapesFolder = Instance.new("Folder")
	shapesFolder.Name = "HandShapes"
	shapesFolder.Parent = body
	for shapeName, shape in pairs(base.shapes) do
		local side = string.match(shapeName, "_(%a+)$")
		local hand = side and rest[side .. "Hand"]
		if hand then
			local part = shape.part:Clone()
			part.Size = shape.part.Size * Wh * k
			local offset = shape.offset * Wh * k
			part.CFrame = CFrame.new(hand.Position + offset)
			part.Parent = shapesFolder
			shapes[shapeName] = { part = part, offset = offset, hole = shape.hole * Wh * k }
		end
	end
	local soles0 = rootNode0.Y - base.rootAboveSoles
	local t: Templates = {
		body = body,
		joints = joints,
		rest = rest,
		neckMark = torso(neck0) * k - rest.UpperTorso.Position,
		scale = Vector3.one,
		rootAboveSoles = rootNode.Y - (soles0 + ankleSoles) * k,
		levels = base.levels,
		classKg = base.classKg,
		shapes = shapes,
		coach = name,
	}
	body.Parent = templatesFolder()
	return t
end

function MuscleBody.coachTemplates(name: string): Templates?
	local spec = CoachBodyConfig.Bodies[name]
	if spec == nil or not CoachBodyConfig.Enabled then
		return nil
	end
	while coachBuilding[name] do
		task.wait(0.1)
	end
	if coachCache[name] then
		return coachCache[name]
	end
	coachBuilding[name] = true
	local ok, result = pcall(buildCoach, name, spec)
	coachBuilding[name] = nil
	if not ok or result == nil then
		warn("[MuscleBody] no body for " .. name .. ": " .. tostring(result))
		return nil
	end
	coachCache[name] = result
	return result
end

return MuscleBody
