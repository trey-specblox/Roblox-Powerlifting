--!strict
--!native
--!optimize 2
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
local OutlineMaths = require(script.Parent:WaitForChild("OutlineMaths"))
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
-- (ROBLOX CAN REFUSE A NEW MESH when the server's mesh memory is full: "RbxStorage System Error", CreateContentResult
--  Unknown, seen 2026-12-16 on the 120 kg torso in a long Studio test, and the player then got the old cartoon body.
--  Tried again up to 3 times, each time after dropping the oldest cached body to free room: a dropped body is only
--  built again when someone needs it)
local function makeContent(em: EditableMesh): (Enum.CreateContentResult, Content)
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	local tries = 0
	while result ~= Enum.CreateContentResult.Success and tries < 3 do
		tries += 1
		local oldest = table.remove(cacheOrder, 1)
		if oldest then
			local gone = cache[oldest]
			cache[oldest] = nil
			if gone then
				gone.body:Destroy()
			end
		end
		warn(string.format("[MuscleBody] mesh refused (%s; %d points, %d triangles), try %d after freeing a cached body",
			tostring(result), #em:GetVertices(), #em:GetFaces(), tries))
		task.wait(0.5)
		result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	end
	return result, content
end

local function dataFolder(slot: Slot): Instance?
	return script.Parent:FindFirstChild(slot.folderName)
end

--[[
	A PLAYER'S OWN BODY FIRST (2026-12-23): on a new server the coaches' and computer lifters' bodies are built at the
	same moment as the first player's, and sharing the server's time made the player's take three times as long
	(13 s instead of 4). While a player waits (rush .. rushDone, called in pairs) every other build stands still
	between two pieces, except a body a player is waiting for (`wanted`). Never longer than RUSH_MAX seconds a build.
]]
MuscleBody.RUSH_MAX = 20
MuscleBody._rushing = 0
MuscleBody._wanted = {} :: { [string]: boolean }
function MuscleBody.rush()
	MuscleBody._rushing += 1
end
function MuscleBody.rushDone()
	MuscleBody._rushing = math.max(0, MuscleBody._rushing - 1)
end
-- Waits while a player's body or clothes are being made (not for the body `key`, if a player wants that one). `spent`:
-- seconds this build has waited already; returns the new total.
function MuscleBody.letPlayersFirst(key: string?, spent: number?): number
	local total = spent or 0
	while MuscleBody._rushing > 0 and total < MuscleBody.RUSH_MAX and not (key and MuscleBody._wanted[key]) do
		total += task.wait()
	end
	return total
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
MuscleBody.LeanBulk = 0.50 -- (share of the big body's muscle shape every class has at least; see templatesFor)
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
-- EVEN LEGS (user 2026-12-16 "Mirror the legs"): each right leg piece and its joint is built from the left one's.
local MIRROR_LEG: { [string]: string } = {
	RightUpperLeg = "LeftUpperLeg",
	RightLowerLeg = "LeftLowerLeg",
	RightFoot = "LeftFoot",
}

-- (switch for tests: false builds the source body's own right leg, as before 2026-12-16)
MuscleBody.EvenLegs = true

local function buildPiece(d: Data, part: Part, sq: number, dl: number, bn: number, size: Vector3, k: number,
	classKg: number?, lean: Data?, thick: number, fat: FatData?, fatAmt: number,
	light: LightData?, mirrorName: string?): (MeshPart?, number)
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
	-- (EVEN LEGS, user 2026-12-16 "Mirror the legs": the source body's right leg is a little different from its left
	--  (2-4% of the thigh's width on 120 kg). A right leg is built from the LEFT leg's data turned over at the body's
	--  middle, x = 0: points and shading x -1, its origin too, and each triangle's winding reversed so it faces out)
	local origin = part.origin
	if mirrorName then
		for i = 1, part.nv do
			P[i] = Vector3.new(-P[i].X, P[i].Y, P[i].Z)
			N[i] = Vector3.new(-N[i].X, N[i].Y, N[i].Z)
		end
		origin = Vector3.new(-origin.X, origin.Y, origin.Z)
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
		local a, b, c = buffer.readu16(triBuf, q) + 1, buffer.readu16(triBuf, q + 2) + 1, buffer.readu16(triBuf, q + 4) + 1
		if mirrorName then
			a, b = b, a
		end
		em:AddTriangle(ids[a], ids[b], ids[c])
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
	local result, content = makeContent(em)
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
	piece.Name = mirrorName or part.name
	piece.Anchored = true
	piece.CanCollide = false
	piece.Material = Enum.Material.SmoothPlastic
	piece.Color = SKIN
	piece.CFrame = CFrame.new(origin * size + centre)
	return piece, origin.Y * size.Y + lo.Y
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

-- (made further down, with the coaches' bodies)
local straightenTorso: (body: Model, rest: { [string]: CFrame }, share: number) -> ()
local thickenWaist: (body: Model, rest: { [string]: CFrame }, share: number) -> ()
local shapeChest: (body: Model, rest: { [string]: CFrame }, shoulderY: number, height: number, definition: number) -> ()
local levelLowerBack: (body: Model, rest: { [string]: CFrame },
	info: { cz: number, ybot: number, limit: number, farAt: ((y: number) -> number)?,
		sleeveZ: ((x: number, y: number) -> number?)? }, height: number) -> ()
type PecSlab = { points: { Vector3 }, normals: { Vector3 }, tris: { { number } }, drop: { [number]: boolean }?,
	recessAt: ((x: number, y: number) -> number)?, renormal: { [number]: boolean }?,
	shellNormals: { [number]: Vector3 }?, backInfo: { cz: number, ybot: number, limit: number, farAt: ((y: number) -> number)?, sleeveZ: ((x: number, y: number) -> number?)? }?,
	squashAt: ((y: number) -> number)?, limit: number?, farAt: ((y: number) -> number)?, pecLowY: number?,
	pecEdgeY: ((sAcross: number) -> number)?,
	sleeveZ: ((x: number, y: number) -> number?)? }
local shapeChestPieces: (em: EditableMesh, ids: { number }, at: { [number]: Vector3 }, moved: { [number]: Vector3 },
	weights: (Vector3) -> (number, number, number), centre: number, half: number, height: number, definition: number,
	armBack: number?, ltBack: ((y: number) -> number?)?) -> PecSlab?

--[[
	ROUNDER CHEST (user 2026-12-12: "its just flat and flares out. instead of having it flare out have a little bump on
	the middle chest area" and "a little pinch crease on the chest because it is so flat"). After the 85% flattening the
	chest's front was flat from side to side to 0.03 studs, its outer corners standing out, with a sharp fold along its
	lower edge. Now the front of the chest curves back toward the sides (ChestArc x its half-width at the outer edge,
	nothing at the middle, so the middle is the forward-most point and the bench bar still touches where the animations
	put it), and the fold along the lower edge is smoothed (ChestSmooth rounds). Every class; the coaches keep theirs.
]]
-- (ON again 2026-12-12 evening: this is the chest the user approved ("Shape is good", pass 3), run on the flattened
--  data of commit 9919110. It was switched off for re-sculpts of the body data from the Dec 7 round discs
--  (art/scripts/sculpt_chest_02.py and after), all turned down as too big, too boxy, a pad, or "the old huge chest".)
MuscleBody.RuntimeChest = true
MuscleBody.ChestArc = 0.30 -- (how far back the front of the chest goes at its outer edge, x its half-width)
MuscleBody.ChestNarrow = 0.20 -- (the chest's front drawn in toward the middle at its outer edge, of its width)
MuscleBody.ChestBulge = 0.035 -- (the middle of the chest forward, x the class's height scale)
MuscleBody.ChestGroove = 0.03 -- (the soft groove down the middle of the chest, x the class's height scale)
MuscleBody.ChestGrooveWidth = 0.12 -- (its half-width, x the chest's half-width)
MuscleBody.ChestHigh = 1.25 -- (the dome reaches this much further above its middle: the top blends in higher)
MuscleBody.ChestDrop = 0.40 -- (the chest band's middle, under the shoulder joints, x the class's height scale)
MuscleBody.ChestHalf = 0.50 -- (the band's half-height, x the class's height scale)
MuscleBody.ChestSmooth = 4
MuscleBody.ChestCurve = 0.32 -- (how far back the dome goes at the band's top and bottom, x the band's half-height)
MuscleBody.ChestFill = 0.12 -- (how far forward a dented point may come, x the class's height scale)
MuscleBody.ChestUnder = 2.0 -- (the dome's curve below its middle, x ChestCurve)
MuscleBody.LowerLobes = { enabled = true, below = -1.5, inside = 0.4, maxPoints = 80 } -- (THE TWO LOBES UNDER THE ABS, in shapeChestPieces)
MuscleBody.ChestUnderFirm = { 0.3, 0.8 } -- (the dome below its middle: none at this definition, full at this one; ROUND BELLY)
-- SHOULDERS INTO THE ARMS (in shapeChest): slope = the cap's rise per stud inward from the arm's inner top edge (the
-- traps' own slope), drop = how far under the arm's top it meets it, reach = how far in from that edge it starts (fading
-- in over fadeIn x it), smooth = Taubin rounds (height only) over the moved points and the ring round them, band = only points this far under the arm's top or higher, edgeBand = the arm's "top" for
-- its inner edge, soft = the soft minimum's softness (all x the class's height scale)
-- ONE ROUND BELLY (in shapeChest): column / row = the front's sample grid, out = only inside this share of the chest's
-- half-width (fading over fadeOut), share = how much of the dent is filled; smooth = Taubin rounds (depth only) over the
-- front from smoothAbove x the band's half-height above the chest's middle down (the folds and old shading)
-- peak = where the dome is fullest (share of the way down), roundTop / roundBot = its fullness above / below (<1 fuller);
-- backSlope = the most the back may fall per stud under its fullest point, easing back over the last backEase of it
MuscleBody.BellyFill = { enabled = false, -- (off 2026-12-16: the round belly and fuller back are now in the fat data itself, art/scripts/reshape_fat_torso_01.py)
	 column = 0.04, row = 0.03, out = 0.6, fadeOut = 0.35, share = 1.0, smooth = 6, smoothAbove = 0.6,
	peak = 0.45, roundTop = 1.0, roundBot = 1.0, middle = 0.35, band = 0.1, backSlope = 0.22, backEase = 0.35,
	creaseStrip = 0.06, creaseReach = 0.16, creaseGap = 0.008, keepBehind = 0.35 }
MuscleBody.ShoulderSlope = { enabled = false, -- (replaced by ShoulderBlend 2026-12-16)
	 slope = 0.62, drop = 0.02, reach = 0.6, fadeIn = 1.0, band = 0.6, edgeBand = 0.15, soft = 0.08, smooth = 5 }
MuscleBody.ChestTuckGap = 0.08 -- (the pec and upper-chest pieces are folded into a point this far behind the torso shell's front, x the class's height scale)
MuscleBody.ChestTuckBelow = -0.75 -- (pieces whose middle is above this place on the chest band (its v) are tucked ...)
MuscleBody.ChestTuckShare = 1.01 -- (2026-12-12: 1.01 = every class, the same muscles on all (user); was 0.8 = flush ones only)
-- (old note: (... and standing proud of the shell over less than this share of their front)
MuscleBody.ChestTuckPec = -0.35 -- (pieces above this are the pec and upper chest; between ChestTuckBelow and this, the pieces just under the pec)
MuscleBody.ChestTuckOut = 0.85 -- (... and inside this share of the chest's half-width)
MuscleBody.Pec = { -- (the real pecs on the heavy builds: REAL PECS in shapeChestPieces; v = place on the chest band, s/u across)
	lowV = -0.62, lowOutV = 0.15, lowPow = 2.6, -- (the lower edge: v at the middle, rising to lowOutV at the armpit) -- (the lower edge: v at the middle, rising to lowOutV at the armpit)
	topV = 0.95, topOutV = 0.66, uOut = 0.92, -- (the top, and the outer edge as a share of the chest's half-width)
	minDefinition = 0.4, -- (no slabs below this definition: untrained and fat bodies, user 2026-12-16 "clear line underneath the chest")
	D = 0.17, -- (the shell goes back this far under them, x height scale)
	groove = 0.11, grooveW = 0.07, -- (the groove down the middle: depth, and width as a share of each pec)
	roll = 0.14, rollT = 0.24, -- (kept under D - so the shell never covers the pec's bottom: at 0.26 it showed as a bare band) -- (the lower edge rolls back this far over the lowest rollT of the pec)
	edgeW = 0.20, fadeS = 0.70, fadeT = 0.62, -- (the shell comes back toward the approved surface at the top and outer edges)
	shelfV = 0.05, fallV = 0.08, -- (a thin shadow under the edge, not a carved band: the abs and fingers start right under it) -- (the shelf under the lower edge, then easing out downward)
	NS = 18, NT = 16, -- (grid: across, up)
	up = 0.05, -- (the wedge: the upper pec and the collarbone above it set back this far, x height scale)
	sideMuscles = { -- (THE SIDE MUSCLES: obliques and side-rib fingers; u x the chest's half-width, v on the chest band)
		enabled = false, -- (2026-12-14: replaced by THE STOMACH's sleeve, MuscleBody.Front)
		obU0 = 0.40, obV0 = -1.85, obU1 = 0.48, obV1 = -0.58, obW = 0.15, obProud = 0.065, -- (the oblique: bottom -> top, half-width, out)
		fN = 3, fU = 0.58, fBelow = 1.4, fdU = 0.035, fdV = -0.21, -- (the fingers: count, first middle u (fBelow half-widths under the pec's edge), step)
		fL = 0.178, fW = 0.073, fTilt = 36, fProud = 0.045, -- (half-length / half-width x height, tilt down-in in degrees, out)
		domePow = 1.0, dip = 0.07, shape = 2.6, rings = 7, sides = 22,
	},
	obliquesUp = false, obliqueTuck = 0.02, -- (off 2026-12-12: moving them up only moved the bare space down to the waist)
	side = { -- (the carved side surfaces under the pecs: THE SIDES UNDER THE PECS; off 2026-12-12, read as a band)
		enabled = false,
		uIn = 0.20, uOut = 0.82, -- (from under the abs out to the torso's side, x the chest's half-width)
		under = 0.15, bottomV = -1.30, -- (its bottom: this far under the obliques' top (v), or bottomV: hidden under them)
		n = 3, slope = 0.7, groove = 0, -- (grooves read only as faint lines in the game's light: 0, the pillows carry it) -- (three fingers running down and outward; the grooves between them, x height)
		D = 0.06, -- (the shell goes back this far under it, x height)
		fingerU0 = 0.50, fingerU1 = 0.66, fingerReach = 0.02, fingerScale = 1.35, proud = 0.08, -- (the side stack)
		tuck = 0.05, topT = 0.10, -- (its top goes under the pec's lip: roll + tuck, over the top topT)
		NS = 20, NT = 20,
		relax = 40, forward = 0.01, -- (smoothing rounds; how far in front of the approved surface the smoothed base may come, x height)
		edgeW = 0.08, -- (the shell's recess left at its flush edges, x its D)
	},
	edgeTuck = 0, -- (how far the top and outer edges dip under the shell, x height scale: 0 = a clean edge just in front)
}
MuscleBody.AbsUnderPec = 0.006 -- (share of the torso's height: the top abs and the side fingers end this far under the pec's edge)
MuscleBody.PecWidthRef = 0.961 -- (the 120 kg body's chest half-width / height scale: its pec keeps the full height)
MuscleBody.ChestLow = 1.35 -- (the dome reaches this much further below its middle than above: over the pinch under the chest)
-- THE BACK, v3 (user 2026-12-14 on the first try: "Back looks terrible ... use ALL of my references ... Look at it from
-- the side ... you quite literally just ignored the sides and stretched it really wide ... you'll never see muscles just
-- being spiky and poking out the back, and being so stretched out that there is just a whole area of flat, nothingness";
-- References/Body Study.md "Back across sizes"). The old back pieces fold away and a SLEEVE wraps the shell's back and
-- sides (angle phi round the torso: 0 the spine, +-90 the sides), each point pushed out along the surface by the
-- muscles: a few BIG round plates traced from the straight-on references (245 mid, 142 big, 250 lean): the upper traps
-- rising to the neck, the trap diamond down the spine, the shoulder-blade plate, the lat in an upper and a lower lobe
-- wrapping the side, the lower-back column; a deep crease between plates (they meet the shell), a deep spine groove, a
-- low hump under them all (the thick back seen from the side). Plates in u (phi / 90 degrees, right side, mirrored) and
-- Y (0 bottom, 1 top of the torso), so every class has the same muscles at its own size; `h` x the class's height scale
-- x the body's definition. Prototyped offline (D:/ClaudeScratch/back/proto3.py, v3g), checked from the back, side,
-- three-quarter and above on 120 / 93 / 59 kg.
MuscleBody.Back = {
	enabled = true,
	minPieces = 8, -- (only a body with this many old back pieces)
	-- (ONLY A BODY TRAINED ENOUGH TO SHOW BACK MUSCLES gets the sleeve: definition (training x leanness, templatesFor) at
	--  least this. The untrained and fat bodies keep their own smooth back, as meant: the fat ones still had their old
	--  back pieces, so minPieces let the sleeve on, and with no muscles to show it only folded over itself at the sides
	--  under the arms - jagged edges and see-through spots, user 2026-12-16 "ALOT of holes, and STUFF STICKING OUT".
	--  Measured (rays from 9 sides): the sleeve tripled the inside-out skin on every untrained body, 53 to 120 kg)
	minDefinition = 0.4,
	NX = 64, NY = 72, -- (the sleeve's grid, round and up)
	phiMax = 105, -- (degrees round from the spine it reaches; the muscles fade out over its last 14%)
	Ylo = 0.01, Yhi = 0.97, lowFade = 0.05, topFade = 0.12, lowEdge = 0, outlineFloor = 0.2, softFrom = 0.10, softTo = 0.32, -- (2026-12-14: the muscles run down to the waist, under the shorts' waistband: "The back should not just stop ... a huge gap between the legs and the back")
	eps = 0.01, recess = 0.07, -- (studs x height scale it lies off the shell where no muscle is / the shell goes in under it)
	edgeBand = 0.05, -- (share of the height over which the sleeve's top and bottom come down onto the shell: NO SEAM)
	round = 0.85, -- (each plate's dome rises over this share of its inner radius)
	blur = 3, nsmooth = 8, tiltMax = 0.8, -- (softening of the heights / of the surface for its push directions / how far up a push may turn)
	sideCut = 0.85, sideCutFrom = 35, -- (the plates stand out this much less toward the sides, from 35 to 100 degrees: the
	--  back-sides no longer bulge past the front, user 2026-12-14 "THE BACK ITS WIDER THEN THE FRONT")
	sideFadeFrom = 0.90, sideFadeTo = 0.99, -- (2026-12-14: the lats run out to the sides under the arms; no plain band round the back)
	mass = 0, -- (a hump under them all, x height scale: none, the back is level with the arms, 2026-12-14)
	armMargin = 0.06, -- (x height scale: how far the back may stand behind the back of the arms, like the chest in front)
	minSquash = 0.35,
	refR = 0.927, -- (the 120 kg back's mean radius: a narrower back gets its muscles this much shallower, never deeper;
	--  the 59 kg back is 0.41: at full depth the pushes met over its spine in a fin, Studio 2026-12-14)
	sideTilt = 0.3, -- (how much a push leans sideways with the surface: full lean folded the spine groove shut)
	plates = {
		{ name = "upperTrap", h = 0.16, poly = { { 0.03, 0.80 }, { 0.03, 0.97 }, { 0.35, 0.97 }, { 0.90, 0.90 }, { 0.92, 0.76 }, { 0.40, 0.77 } } },
		{ name = "midTrap", h = 0.18, poly = { { 0.03, 0.42 }, { 0.03, 0.80 }, { 0.40, 0.77 }, { 0.55, 0.66 } } },
		{ name = "infraspinatus", h = 0.17, poly = { { 0.40, 0.77 }, { 0.92, 0.76 }, { 0.92, 0.66 }, { 0.55, 0.66 } } },
		{ name = "latUpper", h = 0.19, poly = { { 0.27, 0.47 }, { 0.55, 0.66 }, { 1.06, 0.66 }, { 1.06, 0.44 }, { 0.45, 0.36 } } },
		{ name = "latLower", h = 0.17, poly = { { 0.27, 0.47 }, { 0.45, 0.36 }, { 1.06, 0.44 }, { 1.06, 0.20 }, { 0.90, 0.03 }, { 0.42, 0.03 }, { 0.29, 0.30 } } },
		{ name = "erector", h = 0.18, round = 1.0, poly = { { 0.03, 0.03 }, { 0.03, 0.42 }, { 0.27, 0.47 }, { 0.29, 0.30 }, { 0.42, 0.03 } } },
	},
}

-- THE STOMACH (user 2026-12-14: the ab blocks and side pieces "are literally sinking inside each other ... sticking out
-- ... look attached ... why would I see a corner piece, an edge crease for a body part ... use my references"): the old
-- separate ab blocks, obliques and side-rib pieces (hard-edged pieces laid on the body) are folded away and the same
-- seamless sleeve as THE BACK is laid over the front below the pecs (mirrored to the front: phi from the front middle).
-- Its top edge lies on the shell under the pec's lower lip; its side edges meet the back's sleeve; every muscle is a
-- rounded dome meeting its neighbours in a crease, no corners. Layout measured from reference 125 (Body Study "Front
-- below the pecs"): pec edge 37-41% up the torso, three rows of two abs (24-35, 14-23, 4-14%) from a deep middle groove
-- out to 50% of the half-width, three side fingers sloping down and in under the pec, the oblique below them to the waist.
MuscleBody.Front = {
	enabled = true,
	NX = 64, NY = 48,
	phiMax = 84, -- (degrees from the front middle: the back's sleeve covers from 75 round, 105 from the spine)
	-- (the last few degrees tuck just under the back's sleeve, so the two OVERLAP at the side instead of meeting edge to
	--  edge: they met edge to edge and a slit showed along the seam, user 2026-12-14 "another hole in the body, at the
	--  left side where the front of the character stops and the side of the character begins forming the back")
	sideInset = { fromDeg = 72, amount = 0.016 },
	sideFadeFrom = 0.77, sideFadeTo = 0.87, recessFrom = 0.71, recessTo = 0.81,
	Ylo = 0.01, Yhi = 0.42, lowFade = 0.08, topFade = 0.04, lowEdge = 0, outlineFloor = 0.2,
	eps = 0.01, recess = 0.06, round = 0.9, blur = 2, nsmooth = 8, tiltMax = 0.8, sideCut = 0, mass = 0,
	refR = 1.034, sideTilt = 0.3, edgeBand = 0.04, armMargin = 0, minSquash = 1,
	plates = { -- (user 2026-12-14: "WHEN DID I EVER TELL YOU TO DELETE THE TOP AB ... MADE THE ABS LOOK HUGE AND WIDE"; all
		--  the front shots (125, 143, 145, 248, 136, 127, 131, 149, 229, 222, the 2026-12-14 ones): FOUR rows, the top one right
		--  under the pec, in a column about half the half-width wide, the lowest narrowest)
		{ name = "abRow1", h = 0.12, poly = { { 0.03, 0.292 }, { 0.03, 0.375 }, { 0.36, 0.385 }, { 0.37, 0.297 } } },
		{ name = "abRow2", h = 0.12, poly = { { 0.03, 0.213 }, { 0.03, 0.282 }, { 0.37, 0.287 }, { 0.36, 0.218 } } },
		{ name = "abRow3", h = 0.12, poly = { { 0.03, 0.135 }, { 0.03, 0.203 }, { 0.36, 0.208 }, { 0.35, 0.14 } } },
		{ name = "abRow4", h = 0.10, poly = { { 0.03, 0.05 }, { 0.03, 0.125 }, { 0.33, 0.13 }, { 0.29, 0.06 }, { 0.22, 0.048 } } },
		{ name = "fingerTop", h = 0.06, poly = { { 0.43, 0.345 }, { 0.47, 0.41 }, { 0.80, 0.44 }, { 0.78, 0.39 } } },
		{ name = "fingerMid", h = 0.06, poly = { { 0.43, 0.28 }, { 0.43, 0.325 }, { 0.78, 0.37 }, { 0.80, 0.325 } } },
		{ name = "fingerLow", h = 0.06, poly = { { 0.43, 0.215 }, { 0.43, 0.26 }, { 0.80, 0.305 }, { 0.82, 0.26 } } },
		{ name = "oblique", h = 0.08, poly = { { 0.41, 0.05 }, { 0.41, 0.195 }, { 0.82, 0.24 }, { 0.86, 0.12 }, { 0.76, 0.05 } } },
	},
}
MuscleBody.Back.meets = MuscleBody.Front -- (where the back's side edges meet the stomach sleeve)
MuscleBody.GluteRise = 0.015 -- (x height: the most the glutes may stand past the line of the back, tuckLowerTop)

-- THE THIGHS (user 2026-12-14: "a huge space of emptiness ... specially because it has muscles in the back leg ... the
-- front three muscles of the leg are too big, which makes the legs appear wide"; references 245, 250, 142, 233, 146
-- from behind, 246, 249, 251 from the side, 125, 139, 247, 248 from the front): the thigh's 6 loose muscle pieces fold
-- away and one muscled surface goes round the whole thigh (buildBack in the thigh's own frame: phi 0 = the outside,
-- +90 = the back, -90 = the front, +-180 = the inside; Y 0 = the knee, 1 = the hip). The outline is an even column
-- round the bone, front and back as deep as each other (the quads come in, the back fills), straight up into the hip.
-- Muscles: two long hamstrings down the back with a groove between, the outer quad sweep, the middle quad, the
-- teardrop above the inner knee, a soft inner-thigh mass; all low relief.
MuscleBody.Thigh = {
	enabled = true,
	NX = 72, NY = 48, phiMax = 180,
	Ylo = 0.02, Yhi = 0.98, lowFade = 0.10, topFade = 0.12, lowEdge = 0.06,
	eps = 0.004, recess = 0.05, edgeBand = 0.06, round = 0.85, blur = 2, nsmooth = 6, tiltMax = 0.8,
	sideCut = 0, sideFadeFrom = 0.93, sideFadeTo = 1.0,
	mass = 0, armMargin = 0, minSquash = 1, refR = 0.9, sideTilt = 0.3,
	outlineN = 2.3, outlineCeil = 0.62, outlineSideK = 0.9, outlineAxisK = 0.55, signedPlates = true, topTaper = { 0.50, 0.85, 0.28 },
	-- (outlineAxisK: side to side; 0.9 left the thighs 1.65 studs out, past the hips' 1.43: "the leg area just looks
	--  offly wide", user 2026-12-14)
	plates = {
		{ name = "hamOuter", h = 0.15, poly = { { 0.30, 0.14 }, { 0.28, 0.66 }, { 0.95, 0.68 }, { 0.97, 0.22 } } },
		{ name = "hamInner", h = 0.15, poly = { { 1.05, 0.14 }, { 1.06, 0.66 }, { 1.78, 0.64 }, { 1.70, 0.16 } } },
		{ name = "quadSweep", h = 0.11, poly = { { -0.92, 0.20 }, { -0.88, 0.86 }, { -0.22, 0.86 }, { -0.25, 0.16 } } },
		{ name = "rectus", h = 0.10, poly = { { -1.30, 0.28 }, { -1.30, 0.90 }, { -0.92, 0.90 }, { -0.92, 0.28 } } },
		{ name = "teardrop", h = 0.12, poly = { { -1.80, 0.10 }, { -1.80, 0.40 }, { -1.40, 0.42 }, { -1.36, 0.10 } } },
		-- (no fill under the glute: the standing pose bends the hips 17-24 degrees and the top of the back of the thigh
		--  swings back under the glute; a fill there swung out as the bump, user 2026-12-14 "you just made it bigger")
		{ name = "adductor", h = 0.06, poly = { { -1.98, 0.48 }, { -1.98, 0.92 }, { -1.42, 0.92 }, { -1.45, 0.50 } } },
	},
}

--[[
	THICKER WAIST FOR THE HEAVY CLASSES (user 2026-12-12, "Yes, thicker waist"): on the 120 kg body the waist was only 65%
	as wide as the hips and chest, and with the belt on it looked pinched, "compressed" under a big chest. Real heavy
	lifters carry a thick waist: from 83 kg up the waist is filled out toward a gentle curve from the hips to the chest,
	this share of their width (`thickenWaist`; sideways only, so the chest the bench bar touches does not move). Classes
	between two listed take the share between; lighter classes keep their own shape.
	(The first try, straight sides at 0.87, was "too boxy, and the back sticks out unproportionally": the user, same day.
	Now the curve dips a little at the middle and the belly and sides fill out, the back much less.)
]]
MuscleBody.WaistShare = { { kg = 74, share = 0 }, { kg = 83, share = 0.70 }, { kg = 93, share = 0.73 },
	{ kg = 105, share = 0.76 }, { kg = 120, share = 0.80 } }
MuscleBody.WaistDip = 0.05 -- (how much further in the curve comes at its middle, of the share)
MuscleBody.WaistBack = 0.3 -- (how much of the filling out the back of the waist gets; the front and sides get all of it)

function MuscleBody.waistShare(classKg: number): number
	local list = MuscleBody.WaistShare
	if classKg <= list[1].kg then
		return list[1].share
	end
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if classKg <= b.kg then
			local t = (classKg - a.kg) / (b.kg - a.kg)
			return if a.share == 0 then b.share * t else a.share + (b.share - a.share) * t
		end
	end
	return list[#list].share
end

--[[
	The body for these levels (each 0..1; rounded to STEP) and weight class (its kg: 59, 66 ... 120; 120+ = 120; below
	59 the lifter's own bodyweight, down to 53), built once and cached. Nil if the key shapes are missing or a piece could not be made (the caller keeps the build's own
	body). light = true: the same body from the light pick (background figures).
]]
-- `fatOverride` (0..1): this much fat whatever the levels say (a coach's own build: CoachBodyConfig fat).
-- `ownWaist`: keep the class's own waist (a coach's base body: the coaches keep the shapes approved for them).
-- `templatesFor` makes this body anew the next time (its meshes were lost on somebody's screen, and copies of them are lost with them).
function MuscleBody.forget(t: Templates)
	for key, have in pairs(cache) do
		if have == t then
			cache[key] = nil
			local at = table.find(cacheOrder, key)
			if at then
				table.remove(cacheOrder, at)
			end
			have.body:Destroy()
			return
		end
	end
end

function MuscleBody.templatesFor(squat: number, deadlift: number, bench: number, classKg: number?, light: boolean?,
	fatOverride: number?, ownWaist: boolean?, forPlayer: boolean?): Templates?
	local sq, dl, bn = round(squat), round(deadlift), round(bench)
	local kg = math.clamp(math.floor((classKg or 59) + 0.5), 53, 120)
	local size = MuscleBody.classSize(kg)
	-- (the muscle SHAPE: never fully the lean set, LeanBulk of the big body even at 59 kg (user 2026-12-14: "59kg needs to
	--  be bulkier, it is extremely skinny ... the pants are thicker than the body"); the fat still follows thickness())
	local thick = MuscleBody.LeanBulk + (1 - MuscleBody.LeanBulk) * MuscleBody.thickness(kg)
	local waist = if ownWaist then 0 else MuscleBody.waistShare(kg)
	local key = string.format("%.2f_%.2f_%.2f_%d%s%s%s%s", sq, dl, bn, kg, if light then "_light" else "",
		if fatOverride then string.format("_fat%.2f", fatOverride) else "", if waist > 0 then string.format("_w%.2f", waist) else "",
		if ownWaist or not MuscleBody.RuntimeChest then "" else string.format("_c%.2f_d%.2f_u%.1f_f%.2f_l%.2f_n%.2f_b%.3f_h%.2f_g%.3f_p3r_t%.3f_%.2f_%.2f_%.2f_%.2f_pec16_back9_seat1_n2_v41_uf%.2f_%.2f_pm%.2f_ss%.2f_tw_bf%.2f%s", MuscleBody.ChestArc, MuscleBody.ChestCurve, MuscleBody.ChestUnder, MuscleBody.ChestFill, MuscleBody.ChestLow, MuscleBody.ChestNarrow, MuscleBody.ChestBulge, MuscleBody.ChestHigh, MuscleBody.ChestGroove, MuscleBody.ChestTuckGap, MuscleBody.ChestTuckBelow, MuscleBody.ChestTuckOut, MuscleBody.ChestTuckShare, MuscleBody.ChestTuckPec, MuscleBody.ChestUnderFirm[1], MuscleBody.ChestUnderFirm[2], MuscleBody.Pec.minDefinition, if MuscleBody.ShoulderSlope.enabled then MuscleBody.ShoulderSlope.slope + MuscleBody.ShoulderSlope.soft * 10 + MuscleBody.ShoulderSlope.smooth else 0, if MuscleBody.BellyFill.enabled then MuscleBody.BellyFill.share * 100 + MuscleBody.BellyFill.smooth else 0, if MuscleBody.EvenLegs then "_legm" else "")
			.. (if MuscleBody.TrapLow.enabled then string.format("_tl4_%.2f_%.2f_%.2f_%.2f", MuscleBody.TrapLow.low, MuscleBody.TrapLow.soft, MuscleBody.TrapLow.neckUp, MuscleBody.TrapLow.armIn) else ""))
	-- (`forPlayer`: a player is waiting for this one, see MuscleBody.rush)
	if forPlayer and cache[key] == nil then
		MuscleBody._wanted[key] = true
	end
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
	local held = 0
	local shapes: { [string]: Shape } = {}
	local shapesFolder = Instance.new("Folder")
	shapesFolder.Name = "HandShapes"
	shapesFolder.Parent = body
	for _, part in ipairs(d.parts) do
		held = MuscleBody.letPlayersFirst(key, held)
		-- (EVEN LEGS: the right leg's three pieces are the left's, mirrored; see buildPiece)
		local mirrorOf = if MuscleBody.EvenLegs then MIRROR_LEG[part.name] else nil
		local source = if mirrorOf then d.byName[mirrorOf] else nil
		if source and source.kind ~= part.kind then
			source = nil
		end
		local piece, lowest = buildPiece(d, source or part, sq, dl, bn, size, k, kg, lean, thick, fat, fatAmt, lightPick,
			if source then part.name else nil)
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
		MuscleBody._wanted[key] = nil
		return nil
	end
	if waist > 0 then
		thickenWaist(body, rest, waist)
	end
	if MuscleBody.RuntimeChest and not ownWaist and d.joints.LeftShoulder then
		-- (the same muscles on every class, only sizes differ (user 2026-12-12); how sharp they are follows training and
		--  fatness: a trained lifter full, an untrained one about a third, a fat body almost none: "Heavy: smooth")
		local definition = (0.35 + 0.65 * (sq + dl + bn) / 3) * (1 - fatAmt)
		MuscleBody._waistY = if d.joints.Waist then (d.joints.Waist * size).Y else nil
		shapeChest(body, rest, (d.joints.LeftShoulder * size).Y, size.Y, definition)
		MuscleBody._waistY = nil
		do
			local lo, hi = MuscleBody.ChestUnderFirm[1], MuscleBody.ChestUnderFirm[2]
			local t = math.clamp((definition - lo) / (hi - lo), 0, 1)
			OutlineMaths.breathe()
			workspace:SetAttribute("MB_SHOULDER", MuscleBody.blendShoulders(body, rest, size.Y, t * t * (3 - 2 * t)))
		end
		if d.joints.Neck then
			OutlineMaths.breathe()
			workspace:SetAttribute("MB_TRAP", MuscleBody.lowerTraps(body, rest, d.joints.Neck * size, size.X))
		end
		local thighMsg = {}
		for _, side in ipairs({ "Left", "Right" }) do
			OutlineMaths.breathe()
			table.insert(thighMsg, MuscleBody.shapeThigh(body, rest, side, size.Y, definition))
		end
		workspace:SetAttribute("MB_THIGH", table.concat(thighMsg, " | "))
		if d.joints.LeftHip then
			OutlineMaths.breathe()
			workspace:SetAttribute("MB_HIPS", MuscleBody.tuckLowerBottom(body, rest, (d.joints.LeftHip * size).Y, size.Y))
		end
	end
	-- each joint in its two pieces (the root's parent is the HumanoidRootPart, centred on the root node)
	-- (the joints x the class size; the root part's centre stays 1.0 over the hips: Roblox's root part doesn't grow)
	local joints: { [string]: Joint } = {}
	local rootRaw = d.joints.Root or d.rootNode
	local rootNode = rootRaw * size + (d.rootNode - rootRaw)
	for partName, jointName in pairs(JOINT_OF) do
		-- (EVEN LEGS: the right hip, knee and ankle are the left's, mirrored, so the mirrored pieces bend where they should)
		local mirrorJoint = if MuscleBody.EvenLegs and MIRROR_LEG[partName] then (string.gsub(jointName, "^Right", "Left")) else nil
		local from = if mirrorJoint and d.joints[mirrorJoint] then mirrorJoint else jointName
		local raw = d.joints[from]
		if raw and fat and fat.joints[from] then
			raw += fat.joints[from] * fatAmt -- (the fat arm's elbow and wrist hang out with it)
		end
		if raw and from ~= jointName then
			raw = Vector3.new(-raw.X, raw.Y, raw.Z)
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
	MuscleBody._wanted[key] = nil
	print(string.format("[MuscleBody] body %s (fat %.2f) built in %.0f ms%s", key, if fat then fatAmt else 0,
		(os.clock() - t0 - held) * 1000, if held > 0.05 then string.format(" (and %.1f s letting a player's go first)", held) else ""))
	return t
end

-- Reads the bodies' key shapes in the background, so the first body needn't wait for them (init.server, first thing).
function MuscleBody.readAhead()
	for _, read in ipairs({ function()
		getData(MAIN)
	end, function()
		getData(LEAN)
	end, getFat :: any }) do
		task.spawn(read)
	end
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
straightenTorso = function(body: Model, rest: { [string]: CFrame }, share: number)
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
		local result, content = makeContent(piece.em)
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

--[[
	THICKER WAIST (the heavy classes, MuscleBody.WaistShare): between the hips' widest place and the chest's, every height
	narrower than a gentle curve (the hips' width going over to the chest's, times `share`, dipping by WaistDip at the
	middle) is filled out sideways to it: fully at the front and sides, only WaistBack of it at the back, so the belly
	and obliques thicken and the lower back does not stick out. The two torso pieces are made again; nothing else
	changes.
]]
-- A body part's mesh is made of separate pieces (the torso: 36, the big shell plus small muscle pieces laid on it).
-- Points joined by edges, or at one place, are one piece; `main` is the biggest. `pos` is each point's place.
local function meshPieces(em: EditableMesh, ids: { number }, pos: { [number]: Vector3 }): ({ { number } }, number, { [number]: number })
	local keyOf: { [number]: string } = {}
	local byKey: { [string]: { number } } = {}
	for _, id in ipairs(ids) do
		local p = pos[id]
		local key = string.format("%.4f,%.4f,%.4f", p.X, p.Y, p.Z)
		keyOf[id] = key
		byKey[key] = byKey[key] or {}
		table.insert(byKey[key], id)
	end
	local pieceOf: { [number]: number } = {}
	local pieces: { { number } } = {}
	for _, start in ipairs(ids) do
		if pieceOf[start] == nil then
			local list = {}
			local stack = { start }
			pieceOf[start] = #pieces + 1
			while #stack > 0 do
				local id = table.remove(stack)
				table.insert(list, id)
				local near = em:GetAdjacentVertices(id)
				for _, same in ipairs(byKey[keyOf[id]]) do
					table.insert(near, same)
				end
				for _, other in ipairs(near) do
					if pieceOf[other] == nil and keyOf[other] ~= nil then
						pieceOf[other] = #pieces + 1
						table.insert(stack, other)
					end
				end
			end
			table.insert(pieces, list)
		end
	end
	local main = 1
	for i, list in ipairs(pieces) do
		if #list > #pieces[main] then
			main = i
		end
	end
	return pieces, main, pieceOf
end

-- Small pieces moved point by point fold through themselves (each point moved by its own depth or height: spikes and
-- zigzags). This moves every small piece that was touched as ONE SOLID PIECE, by the move of the big shell's point
-- nearest its middle, so it rides on the reshaped shell as it sat on the stored one. Returns each piece's middle and
-- whether it was touched.
local function ridePieces(pieces: { { number } }, main: number, from: { [number]: Vector3 }, to: { [number]: Vector3 },
	keep: boolean?): ({ [number]: Vector3 }, { [number]: boolean })
	local mids: { [number]: Vector3 } = {}
	local touchedOf: { [number]: boolean } = {}
	for i, list in ipairs(pieces) do
		if i ~= main then
			local mid = Vector3.zero
			local touched = false
			for _, id in ipairs(list) do
				mid += from[id]
				touched = touched or (to[id] - from[id]).Magnitude > 1e-4
			end
			mid /= #list
			mids[i], touchedOf[i] = mid, touched
			-- (`keep`: the pieces keep their own point-by-point moves; the untrained / fat front's moves are smooth over
			--  height, so a thin piece's two faces move alike and nothing folds, and riding as a block left its edges out
			--  of line with the round belly, user 2026-12-16)
			if touched and not keep then
				local best, bestD = nil, math.huge
				for _, id in ipairs(pieces[main]) do
					local q = from[id]
					local dd = (q.X - mid.X) ^ 2 + (q.Y - mid.Y) ^ 2 + 0.25 * (q.Z - mid.Z) ^ 2
					if dd < bestD then
						best, bestD = id, dd
					end
				end
				local d = if best then to[best] - from[best] else Vector3.zero
				for _, id in ipairs(list) do
					to[id] = from[id] + d
				end
			end
		end
	end
	return mids, touchedOf
end

thickenWaist = function(body: Model, rest: { [string]: CFrame }, share: number)
	local BIN = 0.05
	type Piece = { part: MeshPart, em: EditableMesh, ids: { number }, local_: { Vector3 }, grow: Vector3 }
	local pieces: { Piece } = {}
	local widest: { [number]: number } = {}
	local front: { [number]: number } = {}
	local back: { [number]: number } = {}
	local most: { [string]: number } = {}
	local mostAt: { [string]: number } = {}
	for _, name in ipairs({ "UpperTorso", "LowerTorso" }) do
		local part = body:FindFirstChild(name)
		if part == nil or not part:IsA("MeshPart") then
			return
		end
		local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
		local grow = part.Size / part.MeshSize
		local ids = em:GetVertices()
		local locals = table.create(#ids, Vector3.zero)
		most[name], mostAt[name] = 0, 0
		for i, id in ipairs(ids) do
			local p = em:GetPosition(id)
			locals[i] = p
			local at = rest[name].Position + p * grow
			local bin = math.floor(at.Y / BIN)
			widest[bin] = math.max(widest[bin] or 0, math.abs(at.X))
			front[bin] = math.min(front[bin] or math.huge, at.Z)
			back[bin] = math.max(back[bin] or -math.huge, at.Z)
			if math.abs(at.X) > most[name] then
				most[name], mostAt[name] = math.abs(at.X), at.Y
			end
		end
		table.insert(pieces, { part = part, em = em, ids = ids, local_ = locals, grow = grow })
	end
	local hipY, chestY = mostAt.LowerTorso, mostAt.UpperTorso
	local hipW, chestW = most.LowerTorso, most.UpperTorso
	if chestY <= hipY then
		for _, piece in ipairs(pieces) do
			piece.em:Destroy()
		end
		return
	end
	local function curve(y: number): number
		local t = math.clamp((y - hipY) / (chestY - hipY), 0, 1)
		local s = t * t * (3 - 2 * t)
		return (hipW + (chestW - hipW) * s) * (share - MuscleBody.WaistDip * share * math.sin(math.pi * t))
	end
	for _, piece in ipairs(pieces) do
		local name = piece.part.Name
		local from: { [number]: Vector3 } = {}
		local to: { [number]: Vector3 } = {}
		for i, id in ipairs(piece.ids) do
			local p = piece.local_[i]
			from[id], to[id] = p, p
			local at = rest[name].Position + p * piece.grow
			if at.Y > hipY and at.Y < chestY then
				local bin = math.floor(at.Y / BIN)
				-- (the widest over the neighbouring slices: one slice with a gap between pieces scaled its points far out,
				--  a fin at the waist's side, the user's "skin tear" 2026-12-12)
				local hw = 0
				for b = bin - 3, bin + 3 do
					hw = math.max(hw, widest[b] or 0)
				end
				local want = curve(at.Y)
				if hw > 0 and hw < want then
					-- (front 0 .. back 1 across this height: the back gets WaistBack of the filling out)
					local f, b = front[bin] or at.Z, back[bin] or at.Z
					local z = if b > f then (at.Z - f) / (b - f) else 0
					local w = 1 - (1 - MuscleBody.WaistBack) * math.clamp((z - 0.45) / 0.45, 0, 1)
					local k = 1 + (want / hw - 1) * w
					local x = (at.X * k - rest[name].Position.X) / piece.grow.X
					to[id] = Vector3.new(x, p.Y, p.Z)
				end
			end
		end
		-- (the small pieces at the sides of the waist ride the shell whole: moved point by point, by height slices,
		--  they turned into zigzags under the chest; user 2026-12-12 "a bunch of stuff poking out")
		local list, main = meshPieces(piece.em, piece.ids, from)
		ridePieces(list, main, from, to)
		for _, id in ipairs(piece.ids) do
			if to[id] ~= from[id] then
				piece.em:SetPosition(id, to[id])
			end
		end
		local result, content = makeContent(piece.em)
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

-- The pec slabs (see REAL PECS in shapeChestPieces). All places in rig space, front = -Z; depths x the class's
-- height scale. `front` is the shell's front height map (x0, y0, RES); the shell's points are pushed back in `moved`.
local function buildPecSlabs(shell: { number }, moved: { [number]: Vector3 }, front: { [number]: { [number]: number } },
	x0: number, y0: number, RES: number, centre: number, half: number, height: number,
	obliqueTop: { [number]: number }, sideFingers: { [number]: { { number } } }, obliques: { { number } },
	definition: number): PecSlab
	local K = MuscleBody.Pec
	local def = math.clamp(definition, 0, 1)
	local function ss(a: number, b: number, x: number): number
		local t = math.clamp((x - a) / (b - a), 0, 1)
		return t * t * (3 - 2 * t)
	end
	local function vToY(v: number): number
		return centre + v * half * (if v < 0 then MuscleBody.ChestLow else MuscleBody.ChestHigh)
	end
	local function yToV(y: number): number
		return (y - centre) / (half * (if y < centre then MuscleBody.ChestLow else MuscleBody.ChestHigh))
	end
	local function zRaw(x: number, y: number): number?
		local row = front[math.floor((y - y0) / RES + 0.5)]
		if row == nil then
			return nil
		end
		local i = math.floor((x - x0) / RES + 0.5)
		if row[i] then
			return row[i]
		end
		for k = 1, 80 do
			local z = row[i - k] or row[i + k]
			if z then
				return z
			end
		end
		return nil
	end
	-- (both sides averaged: the stored body is lopsided by up to 0.1 at the top of the chest, and the new muscles copied
	--  it; bodies are always mirror-even. The shell is centred on x = 0 in the rig.)
	local function zAt(x: number, y: number): number?
		local a, b = zRaw(x, y), zRaw(-x, y)
		if a and b then
			return (a + b) / 2
		end
		return a or b
	end
	local hw = 0
	for _, id in ipairs(shell) do
		local p = moved[id]
		if math.abs(p.Y - centre) < 0.05 * height then
			hw = math.max(hw, math.abs(p.X))
		end
	end
	-- THE PEC AS TALL AS ITS WIDTH ALLOWS (user 2026-12-14 on the 59 kg body: "chest area might be too long for other
	-- builds ... look at my references again"; every reference: a wide plate, wider than tall): the band is sized by the
	-- class's HEIGHT, the chest by its WIDTH, and a narrow build's pec came out tall. Its height (top to lower edge) is
	-- scaled by the chest's width-to-height against the 120 kg body's (PecWidthRef); the top stays at the collarbone, the
	-- lower edge rises, and THE STOMACH rises with it (pecLowY), so the abs still start right under it.
	local pecK = math.clamp((hw / height) / MuscleBody.PecWidthRef, 0.6, 1)
	local lowV = K.topV - (K.topV - K.lowV) * pecK
	local lowOutV = K.topV - (K.topV - K.lowOutV) * pecK
	local function lowAt(s: number): number
		return lowV + (lowOutV - lowV) * s ^ K.lowPow
	end
	local function topAt(s: number): number
		return K.topV - (K.topV - K.topOutV) * s * s
	end
	-- the slab's inward recess at (s across from the middle, t up from the lower edge)
	local function recess(s: number, t: number): number
		local r = K.groove * def * math.exp(-(s / K.grooveW) ^ 2) * (1 - ss(0.65, 0.95, t))
		if t < K.rollT then
			r += K.roll * def * ss(0, 1, (K.rollT - t) / K.rollT) ^ 1.5 * (1 - 0.65 * ss(0.55, 1, s))
		end
		r += K.edgeTuck * math.max(ss(0.86, 1, t), ss(0.88, 1, s)) -- (0: the slab ends a hair in front of the shell; dipping under it left a ragged line)
		r += K.up * def * ss(0.45, 1, t) -- (the WEDGE: thick low down, set back toward the top; the shell above follows)
		return r * height
	end
	-- the shell's recess field (1 under the pec and its shelf, coming back at the top and outer edges)
	local function field(u: number, v: number): number
		local s = math.abs(u) / K.uOut
		local sc = math.min(s, 1)
		local lo, hi = lowAt(sc), topAt(sc)
		local t = (v - lo) / math.max(hi - lo, 1e-6)
		-- (the wedge's set-back, carried on above the pec over the collarbone and fading out, x D)
		local upper = if v >= lo then K.up * def / K.D * ss(0.45, 1, math.min(t, 1)) * (1 - ss(1, 1.35, t)) * (1 - ss(1, 1.25, s)) else 0
		if s > 1.25 or t > 1.25 then
			return upper
		end
		if v < lo then
			local k = (1 - ss(K.shelfV, K.shelfV + K.fallV, lo - v)) * (1 - 0.6 * ss(0.55, 1, s))
			local edge = 1 - (1 - K.edgeW) * ss(K.fadeS, 1, s)
			return k * edge * (1 - ss(1, 1.25, s))
		end
		local top = 1 - (1 - K.edgeW) * ss(K.fadeT, 1, t)
		local out = 1 - (1 - K.edgeW) * ss(K.fadeS, 1, s)
		return top * out * (1 - ss(1, 1.25, t)) * (1 - ss(1, 1.25, s)) + upper
	end
	local points: { Vector3 } = {}
	local tris: { { number } } = {}
	local ts = { -0.12, -0.06 }
	for j = 0, K.NT do
		table.insert(ts, j / K.NT)
	end
	local nS = K.NS + 1
	local grids: { { number } } = {}
	for _, sgn in ipairs({ -1, 1 }) do
		local start = #points
		for _, t in ipairs(ts) do
			for i = 0, K.NS do
				local s = i / K.NS
				local v = lowAt(s) + t * (topAt(s) - lowAt(s))
				local x, y = sgn * s * K.uOut * hw, vToY(v)
				local z = zAt(x, y) or 0
				-- (two rows under the lower edge carry it on deeper: the edge rolls under itself)
				local skirt = if t < 0 then (-t) / 0.12 * 0.25 * height else 0
				table.insert(points, Vector3.new(x, y, z + recess(s, math.clamp(t, 0, 1)) + skirt))
			end
		end
		for j = 0, #ts - 2 do
			for i = 0, K.NS - 1 do
				local a = start + j * nS + i + 1
				local b, c = a + 1, a + nS
				local d = c + 1
				if sgn > 0 then
					table.insert(tris, { a, c, b })
					table.insert(tris, { b, c, d })
				else
					table.insert(tris, { a, b, c })
					table.insert(tris, { b, d, c })
				end
			end
		end
		table.insert(grids, { start, sgn })
	end
	-- THE SIDES UNDER THE PECS (user 2026-12-12: "a bunch of empty space and random circles that make no sense, look
	-- at my references"): in the references the space between the abs, the pec's lower edge and the obliques is filled
	-- by a stack of side-rib fingers running down and outward. One finely gridded surface per side over that space, on
	-- the approved surface: three diagonal fingers carved in as grooves, its top just under the pec's lip (the pec
	-- overhangs it), flush at its other edges; the obliques sit on it at the bottom. Inward only.
	local S = K.side
	local function sideTop(u: number): number -- (v of its top: the pec's lower edge there)
		return lowAt(math.min(u / K.uOut, 1))
	end
	local function sideBottom(sgn: number): number
		local top = obliqueTop[sgn]
		return if top then yToV(top) - S.under else S.bottomV
	end
	local function sideRecess(s: number, t: number): number -- (s across from the abs out, t up from the bottom)
		local w = (t + S.slope * s) / (1 + S.slope) * S.n -- (diagonal: the fingers run down and outward)
		local g = S.groove * (0.5 - 0.5 * math.cos(2 * math.pi * w)) ^ 2
		local fade = ss(0, 0.15, s) * (1 - ss(0.85, 1, s)) * ss(0, 0.12, t)
		local r = g * fade
		-- (its top tucks under the pec's lip: deeper than the lip's roll)
		r += (K.roll + S.tuck) * ss(1 - S.topT, 1, t)
		return r * height
	end
	for _, sgn in ipairs(if S.enabled then { -1, 1 } else {}) do
		local start = #points
		local nS, nT = S.NS, S.NT
		-- (its base is the approved surface relaxed between the patch's edges like a stretched sheet: the thick waist's
		--  shell is lumpy there and a surface copying it read as crumpled skin; held to at most S.forward in front)
		local XY, Z0, Z = {}, {}, {}
		for j = 0, nT do
			local t = j / nT
			for i = 0, nS do
				local s = i / nS
				local u = S.uIn + s * (S.uOut - S.uIn)
				local vb, vt = sideBottom(sgn), sideTop(u)
				local v = vb + t * (vt - vb)
				local x, y = sgn * u * hw, vToY(v)
				local k = j * (nS + 1) + i + 1
				XY[k] = Vector2.new(x, y)
				Z0[k] = zAt(x, y) or 0
				Z[k] = Z0[k]
			end
		end
		for _ = 1, S.relax do
			local nextZ = table.clone(Z)
			for j = 1, nT - 1 do
				for i = 1, nS - 1 do
					local k = j * (nS + 1) + i + 1
					nextZ[k] = (Z[k - 1] + Z[k + 1] + Z[k - nS - 1] + Z[k + nS + 1]) / 4
				end
			end
			Z = nextZ
		end
		for j = 0, nT do
			for i = 0, nS do
				local k = j * (nS + 1) + i + 1
				local z = math.max(Z[k], Z0[k] - S.forward * height)
				table.insert(points, Vector3.new(XY[k].X, XY[k].Y, z + sideRecess(i / nS, j / nT)))
			end
		end
		for j = 0, nT - 1 do
			for i = 0, nS - 1 do
				local a = start + j * (nS + 1) + i + 1
				local b, c = a + 1, a + nS + 1
				local d = c + 1
				if sgn > 0 then
					table.insert(tris, { a, c, b })
					table.insert(tris, { b, c, d })
				else
					table.insert(tris, { a, b, c })
					table.insert(tris, { b, d, c })
				end
			end
		end
	end
	local function sideField(x: number, y: number): number -- (the shell's recess under a side surface, x height)
		if not S.enabled then
			return 0
		end
		local u = math.abs(x) / math.max(hw, 1e-6)
		local s = (u - S.uIn) / (S.uOut - S.uIn)
		if s < -0.2 or s > 1.25 then
			return 0
		end
		local sgn = if x < 0 then -1 else 1
		local v = yToV(y)
		local vb, vt = sideBottom(sgn), sideTop(math.clamp(u, S.uIn, S.uOut))
		local t = (v - vb) / math.max(vt - vb, 1e-6)
		if t < -0.3 or t > 1.0 then
			return 0
		end
		local k = (1 - ss(1, 1.25, s)) * ss(-0.2, 0, s) * ss(-0.3, 0, t)
		-- (fading toward the flush edges, to edgeW; full under the top, where the surface tucks under the pec)
		local edge = 1 - (1 - S.edgeW) * math.max(ss(0.8, 1, s), 1 - ss(0, 0.15, s), 1 - ss(0, 0.12, t))
		return k * edge * (S.D + (K.roll + S.tuck) * ss(1 - S.topT, 1, t))
	end
	-- THE SIDE MUSCLES (user 2026-12-12: "why is there just two big ass circles on the side of the body ... look at ALL
	-- of my references ... the abs and stuff that is around it"; all 113 screenshots: beside the abs, creased off from
	-- them, a long upright oblique ridge down to the hip, and under the pec's outer half a column of side-rib fingers
	-- pointing down and in; every muscle touching its neighbours). New pillow shapes, mirror-even, each on a smooth fit
	-- of the surface under it, standing out along that surface's normal as much as the abs do, its rim dipping just into
	-- the surface (a clean crease where it meets the body).
	local SM = K.sideMuscles
	local function pillow(c: Vector2, axis: Vector2, L: number, Wd: number, proud: number)
		local a = axis.Unit
		local b = Vector2.new(-a.Y, a.X)
		-- the surface under it, fitted z = c0 + c1 x + c2 y + c3 x2 + c4 xy + c5 y2 (least squares, 6x6 normal equations)
		local M = table.create(6)
		for r = 1, 6 do
			M[r] = table.create(7, 0)
		end
		for ri = 0, 6 do
			local r = ri / 6 * 1.2
			for si = 0, 15 do
				local th = 2 * math.pi * si / 16
				local q = c + a * (L * r * math.cos(th)) + b * (Wd * r * math.sin(th))
				local z = zAt(q.X, q.Y)
				if z then
					local f = { 1, q.X, q.Y, q.X * q.X, q.X * q.Y, q.Y * q.Y }
					for r1 = 1, 6 do
						for r2 = 1, 6 do
							M[r1][r2] += f[r1] * f[r2]
						end
						M[r1][7] += f[r1] * z
					end
				end
			end
		end
		for r = 1, 6 do
			M[r][r] += 1e-6
		end
		for col = 1, 6 do -- (Gaussian elimination with pivoting)
			local best = col
			for r = col + 1, 6 do
				if math.abs(M[r][col]) > math.abs(M[best][col]) then
					best = r
				end
			end
			M[col], M[best] = M[best], M[col]
			for r = col + 1, 6 do
				local k = M[r][col] / M[col][col]
				for q = col, 7 do
					M[r][q] -= k * M[col][q]
				end
			end
		end
		local coef = table.create(6, 0)
		for r = 6, 1, -1 do
			local sum = M[r][7]
			for q = r + 1, 6 do
				sum -= M[r][q] * coef[q]
			end
			coef[r] = sum / M[r][r]
		end
		local function onSurface(x: number, y: number, h: number): Vector3
			local z = coef[1] + coef[2] * x + coef[3] * y + coef[4] * x * x + coef[5] * x * y + coef[6] * y * y
			local n = Vector3.new(coef[2] + 2 * coef[4] * x + coef[5] * y, coef[3] + coef[5] * x + 2 * coef[6] * y, -1).Unit
			return Vector3.new(x, y, z) + n * h
		end
		local start = #points
		local R, Sn = SM.rings, SM.sides
		local e = 2 / SM.shape
		table.insert(points, onSurface(c.X, c.Y, proud * height))
		for ri = 1, R do
			local r = ri / R
			for si = 0, Sn - 1 do
				local th = 2 * math.pi * si / Sn
				local cs, sn = math.cos(th), math.sin(th)
				local q = c + a * (L * r * math.sign(cs) * math.abs(cs) ^ e) + b * (Wd * r * math.sign(sn) * math.abs(sn) ^ e)
				local h = proud * height * math.max(0, 1 - r * r) ^ SM.domePow - (if ri == R then SM.dip * def * height else 0)
				table.insert(points, onSurface(q.X, q.Y, h))
			end
		end
		for si = 0, Sn - 1 do
			table.insert(tris, { start + 1, start + 2 + (si + 1) % Sn, start + 2 + si })
		end
		for ri = 1, R - 1 do
			for si = 0, Sn - 1 do
				local a1 = start + 2 + (ri - 1) * Sn + si
				local b1 = start + 2 + (ri - 1) * Sn + (si + 1) % Sn
				table.insert(tris, { a1, b1, a1 + Sn })
				table.insert(tris, { b1, b1 + Sn, a1 + Sn })
			end
		end
	end
	local pillowFirst = #points + 1
	if SM.enabled then
		for _, sgn in ipairs({ -1, 1 }) do
			-- the oblique: from beside the abs low down, up and a little out
			local p0 = Vector2.new(sgn * SM.obU0 * hw, vToY(SM.obV0))
			local p1 = Vector2.new(sgn * SM.obU1 * hw, vToY(SM.obV1))
			pillow((p0 + p1) / 2, p1 - p0, (p1 - p0).Magnitude / 2, SM.obW * hw, SM.obProud * def)
			-- the side-rib fingers: a column under the pec, pointing down and in
			local tilt = math.rad(SM.fTilt)
			-- (the top finger's middle just under the pec's lower edge there, never over it)
			local edgeV = lowAt(math.min(SM.fU / K.uOut, 1))
			local firstV = edgeV - (SM.fW * height * SM.fBelow) / (half * MuscleBody.ChestLow)
			for k = 0, SM.fN - 1 do
				local u, v = SM.fU + k * SM.fdU, firstV + k * SM.fdV
				pillow(Vector2.new(sgn * u * hw, vToY(v)), Vector2.new(-sgn * math.cos(tilt), -math.sin(tilt)),
					SM.fL * height, SM.fW * height, SM.fProud * def)
			end
		end
	end
	-- SEATED ON THE BODY (user 2026-12-14: the abs and side pieces "are not properly attached to the body, kind of like
	-- they are about to fall off"): the shell goes back under the pec's lower edge (the shelf, `field` below) AFTER the
	-- side muscles were laid on it, so their edges stood up to 0.36 studs off it (the upper ab blocks 0.18). Each side
	-- muscle point now goes back by exactly what the shell under it goes back; the old ab blocks get the same in
	-- shapeChestPieces (slab.recessAt). Smooth across a piece, so nothing folds.
	local function recessAt(x: number, y: number): number
		if hw <= 0 then
			return 0
		end
		return math.max(K.D * field(x / hw, yToV(y)), sideField(x, y)) * height
	end
	for k = pillowFirst, #points do
		local p = points[k]
		local back = recessAt(p.X, p.Y)
		if back > 0 then
			points[k] = Vector3.new(p.X, p.Y, p.Z + back)
		end
	end
	-- smooth normals: the sum of each point's triangles' (front-facing) normals
	local normals = table.create(#points, Vector3.zero)
	for _, tri in ipairs(tris) do
		local A, B, C = points[tri[1]], points[tri[2]], points[tri[3]]
		local n = (B - A):Cross(C - A)
		for _, k in ipairs(tri) do
			normals[k] += n
		end
	end
	for k, n in ipairs(normals) do
		normals[k] = if n.Magnitude > 1e-9 then n.Unit else Vector3.new(0, 0, -1)
	end
	-- THE SIDE STACK (user 2026-12-12 "look at my references"): the three side-rib pillows per side sit on the side
	-- surface as a tight diagonal stack, mirror-even: the top one tucked right under the pec's lower edge, the bottom one
	-- meeting the oblique, each touching the next. Scaled up S.fingerScale (whole, about its own middle) so the stack
	-- fills the space as in the references, standing S.proud out of the approved surface as on the stored body.
	for _, sgn in ipairs(if S.enabled then { -1, 1 } else {}) do
		local list = sideFingers[sgn] or {}
		local n = #list
		if n > 0 then
			local info = {}
			local total = 0
			for k, piece in ipairs(list) do
				local lo, hi, sum = math.huge, -math.huge, Vector3.zero
				for _, id in ipairs(piece) do
					local p = moved[id]
					lo, hi, sum = math.min(lo, p.Y), math.max(hi, p.Y), sum + p
				end
				local c = sum / #piece
				info[k] = { c = c, up = (hi - c.Y) * S.fingerScale, down = (c.Y - lo) * S.fingerScale }
				total += info[k].up + info[k].down
			end
			local yTop = vToY(lowAt(S.fingerU0 / K.uOut))
			local yBottom = (obliqueTop[sgn] or (yTop - total)) - S.fingerReach * height
			local squeeze = math.min(1, (yTop - yBottom) / math.max(total, 1e-6))
			local y = yTop
			for k, piece in ipairs(list) do
				local f = info[k]
				local cy = y - f.up * squeeze
				local u = if n > 1 then S.fingerU0 + (S.fingerU1 - S.fingerU0) * (k - 1) / (n - 1) else S.fingerU0
				local cx = sgn * u * hw
				local zf = zAt(cx, cy) or f.c.Z
				-- scale about its middle, then move: its front S.proud in front of the approved surface there
				local zMin = math.huge
				local placed = {}
				for _, id in ipairs(piece) do
					local q = f.c + (moved[id] - f.c) * S.fingerScale
					placed[id] = q
					zMin = math.min(zMin, q.Z)
				end
				local d = Vector3.new(cx - f.c.X, cy - f.c.Y, (zf - S.proud * height) - zMin)
				for _, id in ipairs(piece) do
					moved[id] = placed[id] + d
				end
				y -= (f.up + f.down) * squeeze
			end
		end
	end
	-- THE OBLIQUES UP TO THE PEC (user 2026-12-12: "a bunch of empty space ... look at my references": the muscles touch,
	-- no bare surface between): each oblique is MOVED up (not reshaped) until its top meets the pec's lower edge above
	-- its middle, less K.obliqueTuck (it tucks just under the pec's lip); never moved down.
	for _, list in ipairs(if K.obliquesUp then obliques else {}) do
		local top, sum = -math.huge, Vector3.zero
		for _, id in ipairs(list) do
			top = math.max(top, moved[id].Y)
			sum += moved[id]
		end
		local c = sum / #list
		local edge = vToY(lowAt(math.min(math.abs(c.X) / hw / K.uOut, 1))) - K.obliqueTuck * height
		local up = math.max(0, edge - top)
		if up > 0 then
			local zBefore, zAfter = zAt(c.X, c.Y), zAt(c.X, c.Y + up)
			local dz = if zBefore and zAfter then zAfter - zBefore else 0
			for _, id in ipairs(list) do
				moved[id] += Vector3.new(0, up, dz)
			end
		end
	end
	-- the shell goes back under them, by the smooth field (front layer only)
	for _, id in ipairs(shell) do
		local p = moved[id]
		local zf = zAt(p.X, p.Y)
		if zf and p.Z < zf + 0.5 * height and hw > 0 then
			local w = field(p.X / hw, yToV(p.Y))
			local back = math.max(K.D * w, sideField(p.X, p.Y))
			if back > 0 then
				moved[id] = Vector3.new(p.X, p.Y, p.Z + back * height)
			end
		end
	end
	return { points = points, normals = normals, tris = tris, recessAt = recessAt, pecLowY = centre + lowV * half,
		pecEdgeY = function(sAcross: number): number
			return centre + lowAt(math.clamp(sAcross, 0, 1)) * half
		end }
end

-- THE BACK (MuscleBody.Back): the shell as a polar map round a vertical axis at `cz` (the outermost radius at each angle
-- and height), a sleeve over its back and sides pushed out by the plates, and the shell under it pushed in. Rig space,
-- front = -Z. Returns the sleeve (points, normals, triangles); `moved` gets the shell's new places.
local function buildBack(shellFaces: { { number } }, shell: { number }, moved: { [number]: Vector3 }, ybot: number,
	ytop: number, height: number, definition: number, cz: number, armBack: number?, ltBack: ((y: number) -> number?)?,
	settings: any?, basePos: { [number]: Vector3 }?): PecSlab?
	local K = settings or MuscleBody.Back
	local H = ytop - ybot
	if H <= 0 then
		return nil
	end
	local DPHI, DY = math.rad(1), 0.01 * height
	local OFF = 200 -- (angle cells from -200 to 200 degrees, stored from 1)
	local map: { [number]: { [number]: number } } = {}
	local mapF: { [number]: { [number]: number } } = {} -- (which shell face gave each cell's radius, and where on it)
	local mapB: { [number]: { [number]: Vector3 } } = {}
	local function polar(p: Vector3): (number, number, number)
		return math.atan2(p.X, p.Z - cz), p.Y, math.sqrt(p.X * p.X + (p.Z - cz) ^ 2)
	end
	-- (the map is read from the body as it was before either sleeve pushed the shell in: basePos)
	local src = basePos or moved
	for fi, vs in ipairs(shellFaces) do
		local a0, a1, ar = polar(src[vs[1]])
		local b0, b1, br = polar(src[vs[2]])
		local c0, c1, cr = polar(src[vs[3]])
		local lo, hi = math.min(a0, b0, c0), math.max(a0, b0, c0)
		if hi - lo < math.pi then -- (not across the front seam)
			local d = (b1 - c1) * (a0 - c0) + (c0 - b0) * (a1 - c1)
			if math.abs(d) > 1e-12 then
				local i0, i1 = math.floor(lo / DPHI), math.ceil(hi / DPHI)
				local j0 = math.floor((math.min(a1, b1, c1) - ybot) / DY)
				local j1 = math.ceil((math.max(a1, b1, c1) - ybot) / DY)
				for j = j0, j1 do
					local gy = ybot + j * DY
					local row = map[j]
					for i = i0, i1 do
						local gp = i * DPHI
						local l1 = ((b1 - c1) * (gp - c0) + (c0 - b0) * (gy - c1)) / d
						local l2 = ((c1 - a1) * (gp - c0) + (a0 - c0) * (gy - c1)) / d
						local l3 = 1 - l1 - l2
						if l1 >= -1e-6 and l2 >= -1e-6 and l3 >= -1e-6 then
							local r = l1 * ar + l2 * br + l3 * cr
							if row == nil then
								row = {}
								map[j] = row
							end
							local k = i + OFF
							if (row :: any)[k] == nil or r > (row :: any)[k] then
								(row :: any)[k] = r
								mapF[j] = mapF[j] or {}
								mapB[j] = mapB[j] or {}
								mapF[j][k] = fi
								mapB[j][k] = Vector3.new(l1, l2, l3)
							end
						end
					end
				end
			end
		end
	end
	local function rCell(phi: number, y: number): (number?, number?, Vector3?)
		phi = (phi + math.pi) % (2 * math.pi) - math.pi
		local j = math.floor((y - ybot) / DY + 0.5)
		local i = math.floor(phi / DPHI + 0.5) + OFF
		for k = 0, 12 do
			for _, c in ipairs({ { j, i - k }, { j, i + k }, { j - k, i }, { j + k, i } }) do
				local row = map[c[1]]
				local v = row and row[c[2]]
				if v then
					return v, mapF[c[1]] and mapF[c[1]][c[2]], mapB[c[1]] and mapB[c[1]][c[2]]
				end
			end
		end
		return nil
	end
	local function rRaw(phi: number, y: number): number?
		return (rCell(phi, y))
	end
	-- (both sides averaged: bodies are always mirror-even)
	local function rAt(phi: number, y: number): number?
		local a, b = rRaw(phi, y), rRaw(-phi, y)
		if a and b then
			return (a + b) / 2
		end
		return a or b
	end
	local sumR, nR = 0, 0
	for deg = -60, 60, 10 do
		for _, Y in ipairs({ 0.3, 0.5, 0.7 }) do
			local r = rAt(math.rad(deg), ybot + H * Y)
			if r then
				sumR += r
				nR += 1
			end
		end
	end
	if nR == 0 then
		return nil
	end
	local R = sumR / nR
	-- ONE SMOOTH OUTLINE ROUND THE BODY (user 2026-12-14: "WHY IS THERE A FUCKING CRATER IN THE SIDE ... THE BACK ITS WIDER
	-- THEN THE FRONT, AND WIDER THAN THE SIDES"; measured at the abs: front-sides 1.00, the side 0.91, the back-sides 1.18):
	-- both sleeves stand on the shell's radius averaged round +-35 degrees at each height, not on the raw shell (its hollow
	-- at the side was filled by the old pieces), so the front, the sides and the back make one even outline; the shell is
	-- pushed in under it wherever it stood out.
	-- (the outline seen from above is one smooth rounded shape at every height: widest at the side, as deep as the body's
	--  own centre line in front and behind; a rounded square-ish ellipse, exponent outlineN. Its half-width is the shell's
	--  widest point near the side, so the hollow at the side is filled and the back-sides can't bulge past the side)
	local rowW: { [number]: number } = {}
	local function rT(phi: number, y: number): number
		local yOwn = y
		-- (below outlineFloor the outline goes straight down into the shorts: the shell rounds in at its bottom and the
		--  sleeve followed it in, a roll just above the waistband, user 2026-12-14)
		if K.outlineFloor then
			y = math.max(y, ybot + K.outlineFloor * H)
		end
		if K.outlineCeil then -- (above it the outline goes straight on: the thigh a column up into the hip)
			y = math.min(y, ybot + K.outlineCeil * H)
		end
		local key = math.floor(y * 200 + 0.5)
		local W = rowW[key]
		if not W then
			W = 0
			for d = 60, 120, 5 do
				local v = rAt(math.rad(d), y)
				if v then
					W = math.max(W, v * math.sin(math.rad(d)))
				end
			end
			W *= K.outlineSideK or 1
			rowW[key] = W
		end
		if W <= 0 then
			return rAt(phi, y) or R
		end
		-- (centred on the body's REAL middle, halfway between its front and its back: the axis the sleeves are built
		--  round sits far behind it, about 1.0 studs to the front and 0.5 to the back, and an outline round that axis
		--  came out wide behind and long and narrow in front, user 2026-12-14 "THE BACK ITS WIDER THEN THE FRONT")
		local b0 = rAt(0, y) or R
		local b1 = rAt(math.pi, y) or b0
		local A = (b0 + b1) / 2 * (K.outlineAxisK or 1)
		-- (the thigh's front-to-back depth tapering in toward the hip: the standing pose bends the hips ~20 degrees and
		--  the top of the back of the thigh swung out behind as a bump under the shorts, user 2026-12-14)
		if K.topTaper then
			local Yf = (yOwn - ybot) / H
			local t = math.clamp((Yf - K.topTaper[1]) / (K.topTaper[2] - K.topTaper[1]), 0, 1)
			W *= 1 - K.topTaper[3] * t * t * (3 - 2 * t)
		end
		local c = (b0 - b1) / 2
		local n = K.outlineN or 2.3
		local sp, cp = math.abs(math.sin(phi)), math.cos(phi)
		local lo, hi = 0, 3 * math.max(A, W)
		for _ = 1, 24 do
			local r = (lo + hi) / 2
			if (r * sp / W) ^ n + (math.abs(r * cp - c) / A) ^ n > 1 then
				hi = r
			else
				lo = r
			end
		end
		return (lo + hi) / 2
	end
	local function ss(a: number, b: number, x: number): number
		local t = math.clamp((x - a) / (b - a), 0, 1)
		return t * t * (3 - 2 * t)
	end
	local function inside(px: number, py: number, poly: { Vector2 }): boolean
		local c = false
		local n = #poly
		for i = 1, n do
			local a, b = poly[i], poly[i % n + 1]
			if (a.Y > py) ~= (b.Y > py) and px < (b.X - a.X) * (py - a.Y) / (b.Y - a.Y) + a.X then
				c = not c
			end
		end
		return c
	end
	local function edgeDistance(px: number, py: number, poly: { Vector2 }): number
		local best = math.huge
		local n = #poly
		for i = 1, n do
			local a, b = poly[i], poly[i % n + 1]
			local dx, dy = b.X - a.X, b.Y - a.Y
			local t = math.clamp(((px - a.X) * dx + (py - a.Y) * dy) / (dx * dx + dy * dy), 0, 1)
			best = math.min(best, math.sqrt((px - a.X - t * dx) ^ 2 + (py - a.Y - t * dy) ^ 2))
		end
		return best
	end
	local def = math.clamp(definition, 0, 1)
	local widthScale = math.min(1, R / K.refR)
	type Plate = { poly: { Vector2 }, h: number, radius: number }
	local plates: { Plate } = {}
	for _, m in ipairs(K.plates) do
		local poly = {}
		local lx, hx, ly, hy = math.huge, -math.huge, math.huge, -math.huge
		for _, q in ipairs(m.poly) do
			local p = Vector2.new(math.rad(q[1] * 90) * R, ybot + q[2] * H)
			table.insert(poly, p)
			lx, hx, ly, hy = math.min(lx, p.X), math.max(hx, p.X), math.min(ly, p.Y), math.max(hy, p.Y)
		end
		local inner = 0
		for a = 0, 30 do
			for b = 0, 30 do
				local px, py = lx + (hx - lx) * a / 30, ly + (hy - ly) * b / 30
				if inside(px, py, poly) then
					inner = math.max(inner, edgeDistance(px, py, poly))
				end
			end
		end
		table.insert(plates, { poly = poly, h = m.h * height * def * widthScale, radius = math.max(inner * ((m :: any).round or K.round), 1e-4) })
	end
	local sideA, sideB = math.rad(70), math.rad(100)
	local function plateField(sx: number, y: number): number
		local ax = if K.signedPlates then sx else math.abs(sx) -- (signed: the thigh's front and back differ)
		local D = 0
		for _, m in ipairs(plates) do
			if inside(ax, y, m.poly) then
				local t = math.min(edgeDistance(ax, y, m.poly) / m.radius, 1)
				D = math.max(D, m.h * math.sqrt(math.max(0, 1 - (1 - t) ^ 2)))
			end
		end
		return D * (1 - K.sideCut * ss(if K.sideCutFrom then math.rad(K.sideCutFrom) else sideA, sideB, ax / R))
	end
	local massH = K.mass * height * def * widthScale
	local function mass(phi: number, Y: number): number
		return massH * ss(0.12, 0.42, Y) * (1 - ss(0.80, 0.97, Y)) * (1 - ss(math.rad(55), math.rad(100), math.abs(phi)))
	end
	local PHI = math.rad(K.phiMax)
	local NX, NY = K.NX, K.NY
	local count = (NX + 1) * (NY + 1)
	local phis = table.create(count, 0)
	local ysAt = table.create(count, 0)
	local rs = table.create(count, 0)
	local D = table.create(count, 0)
	for j = 0, NY do
		local Y = K.Ylo + (K.Yhi - K.Ylo) * j / NY
		local y = ybot + Y * H
		local fadeY = ss(K.Ylo, K.Ylo + K.lowFade, Y) * (1 - ss(K.Yhi - K.topFade, K.Yhi, Y))
		for i = 0, NX do
			local phi = -PHI + 2 * PHI * i / NX
			local k = j * (NX + 1) + i + 1
			phis[k], ysAt[k], rs[k] = phi, y, rT(phi, y)
			-- (the muscles end before the sides: from the front the torso keeps its own width, user 2026-12-14 "boxy back ...
			--  sticks out wide, from the front ... not all around the same")
			local fade = fadeY * (1 - ss(PHI * (K.sideFadeFrom or 0.70), PHI * (K.sideFadeTo or 0.84), math.abs(phi)))
			D[k] = (plateField(phi * R, y) + mass(phi, Y)) * fade
		end
	end
	-- (softening: blur passes on the heights, and a smoothed copy of the radius for the push directions)
	local function blurred(src: { number }, passes: number): { number }
		local out = src
		for _ = 1, passes do
			local nd = table.clone(out)
			for j = 1, NY - 1 do
				for i = 1, NX - 1 do
					local k = j * (NX + 1) + i + 1
					nd[k] = 0.5 * out[k] + 0.125 * (out[k - 1] + out[k + 1] + out[k - NX - 1] + out[k + NX + 1])
				end
			end
			out = nd
		end
		return out
	end
	D = blurred(D, K.blur)
	-- (near the waistband the muscles keep their bulk but lose their creases: the lower-back and lat creases ended in
	--  rounded lobes just above the shorts, user 2026-12-14 "skin literally pinching and creasing itself")
	if K.softTo then
		local Dsoft = blurred(D, 14)
		for j = 0, NY do
			local Y = K.Ylo + (K.Yhi - K.Ylo) * j / NY
			local t = ss(K.softFrom, K.softTo, Y)
			if t < 1 then
				for i = 0, NX do
					local k = j * (NX + 1) + i + 1
					D[k] = Dsoft[k] * (1 - t) + D[k] * t
				end
			end
		end
	end
	local rSmooth = blurred(rs, K.nsmooth)
	local dyg = (K.Yhi - K.Ylo) * H / NY
	local dpg = 2 * PHI / NX
	local eps = K.eps * height
	local points: { Vector3 } = table.create(count)
	local edgeOf = table.create(count, 0)
	for j = 0, NY do
		for i = 0, NX do
			local k = j * (NX + 1) + i + 1
			local phi, r = phis[k], rs[k]
			local j0, j1 = math.max(0, j - 1), math.min(NY, j + 1)
			local i0, i1 = math.max(0, i - 1), math.min(NX, i + 1)
			local ry = (rSmooth[j1 * (NX + 1) + i + 1] - rSmooth[j0 * (NX + 1) + i + 1]) / ((j1 - j0) * dyg)
			ry = math.clamp(ry, -K.tiltMax, K.tiltMax)
			local rp = (rSmooth[j * (NX + 1) + i1 + 1] - rSmooth[j * (NX + 1) + i0 + 1]) / ((i1 - i0) * dpg)
			local rad = Vector3.new(math.sin(phi), 0, math.cos(phi))
			local tang = Vector3.new(math.cos(phi), 0, -math.sin(phi))
			-- (no up/down lean near the bottom edge: leaning pushes there carried rows down over the rows under them, a
			--  fold "you can stick your finger inside", user 2026-12-14)
			local Yn = K.Ylo + (K.Yhi - K.Ylo) * j / NY
			ry *= ss(K.Ylo, K.Ylo + 0.15, Yn)
			local n = (rad - Vector3.yAxis * ry - tang * (K.sideTilt * rp / math.max(r, 1e-3))).Unit
			-- NO SEAM (user 2026-12-14: "i can still see a border outline ... at the waist ... a really strong line and dip
			-- ... on the top ... the noticeable pinch crease line"): the edges used to dip under the shell, and the line where
			-- the two crossed showed. Now along every edge (band e) the sleeve comes down to lie exactly ON the shell (its
			-- own side's radius, no offset), with the shell's own light directions (below), and the shell is not pushed in
			-- there: the two are one surface and the sleeve simply ends inside it.
			local Y = K.Ylo + (K.Yhi - K.Ylo) * j / NY
			-- (only the top and bottom edges come down onto the shell; the side edges, where the front and back sleeves meet,
			--  both stay on the one smooth outline: they meet each other there, not the shell's hollow)
			-- (lowEdge 0: the bottom edge does NOT come down onto the old shell; it copied the shell's lumps there, a band
			--  of "pebbles" above the shorts, user 2026-12-14. The bottom of the UpperTorso is inside the shorts, so the
			--  sleeve stays on the smooth outline right down into them)
			local lowE = K.lowEdge or K.edgeBand
			local e = math.max(if lowE > 0 then 1 - ss(K.Ylo, K.Ylo + lowE, Y) else 0, ss(K.Yhi - K.edgeBand, K.Yhi, Y))
			-- (the back's side edges meet the stomach sleeve only where it is; above and below it they come down onto the
			--  shell the way the stomach's own top and bottom edges do, so the two meet with no step)
			local KM = K.meets
			if KM then
				local lowF = KM.lowEdge or KM.edgeBand
				local eF = math.max(if lowF > 0 then 1 - ss(KM.Ylo, KM.Ylo + lowF, Y) else 0, ss(KM.Yhi - KM.edgeBand, KM.Yhi, Y))
				e = math.max(e, ss(PHI * 0.86, PHI, math.abs(phi)) * eF)
			end
			edgeOf[k] = e
			local rSelf = rRaw(phi, ysAt[k]) or r
			local rb = r * (1 - e) + rSelf * e
			if K.sideInset then
				rb -= K.sideInset.amount * height * ss(math.rad(K.sideInset.fromDeg), PHI, math.abs(phi))
			end
			points[k] = Vector3.new(math.sin(phi) * rb, ysAt[k], cz + math.cos(phi) * rb) + n * (D[k] * (1 - e) + eps * (1 - e))
		end
	end
	-- NO FOLDS (user 2026-12-14: "the bottom back has skin literally pinching and creasing itself"): up every column of
	-- the grid each row stays at least a third of a row step above the one under it, so the surface can never fold
	-- back over itself
	do
		local minStep = (K.Yhi - K.Ylo) * H / NY * 0.35
		for i = 0, NX do
			for j = 1, NY do
				local k = j * (NX + 1) + i + 1
				local below = points[k - NX - 1]
				local p = points[k]
				if p.Y < below.Y + minStep then
					points[k] = Vector3.new(p.X, below.Y + minStep, p.Z)
				end
			end
		end
	end
	-- LEVEL WITH THE ARMS (user 2026-12-14: "Look how far the back is compared to the rest of the body ... the back and
	-- front should be aligned with the size of the arms, are sticking out SLIGHTLY, BARELY"; the round side shots were the
	-- ARMS, not the back): measured, the 120 kg back reached 0.8 studs past the back of the arms while the chest stands
	-- 0.07 past their front. Each height's back half is squeezed in depth (z only, behind the middle) so the furthest
	-- point is at most armMargin behind the arms; the sleeve and the shell under it by the same amount, smoothly up the
	-- back. Widths, the front and the chest are untouched.
	local squash = table.create(NY + 1, 1)
	if armBack then
		local armLimit = armBack + K.armMargin * height
		for j = 0, NY do
			local far = -math.huge
			for i = 0, NX do
				far = math.max(far, points[j * (NX + 1) + i + 1].Z)
			end
			-- (low down, never in past the LowerTorso's back there: it would show above the shorts)
			local y = ysAt[j * (NX + 1) + 1]
			local lt = if ltBack then ltBack(y) else nil
			local limit = if lt then math.max(armLimit, lt + 0.03 * height) else armLimit
			squash[j + 1] = if far > limit and far > cz + 1e-3 then math.max(K.minSquash, (limit - cz) / (far - cz)) else 1
		end
		for _ = 1, 6 do
			local nextS = table.clone(squash)
			for j = 2, NY do
				nextS[j] = 0.25 * squash[j - 1] + 0.5 * squash[j] + 0.25 * squash[j + 1]
			end
			-- (never above what the row needs: the smoothing only spreads the squeeze, it never lets a row out)
			for j = 1, NY + 1 do
				nextS[j] = math.min(nextS[j], squash[j])
			end
			squash = nextS
		end
		for j = 0, NY do
			local f = squash[j + 1]
			if f < 1 then
				for i = 0, NX do
					local k = j * (NX + 1) + i + 1
					local p = points[k]
					if p.Z > cz then
						points[k] = Vector3.new(p.X, p.Y, cz + (p.Z - cz) * f)
					end
				end
			end
		end
	end
	local function squashAt(y: number): number
		local g = math.clamp(((y - ybot) / H - K.Ylo) / (K.Yhi - K.Ylo) * NY, 0, NY)
		local j0 = math.floor(g)
		local j1 = math.min(j0 + 1, NY)
		local t = g - j0
		return squash[j0 + 1] * (1 - t) + squash[j1 + 1] * t
	end
	local tris: { { number } } = {}
	for j = 0, NY - 1 do
		for i = 0, NX - 1 do
			local a = j * (NX + 1) + i + 1
			local b, c = a + 1, a + NX + 1
			local d = c + 1
			table.insert(tris, { a, b, c })
			table.insert(tris, { b, d, c })
		end
	end
	-- (facing out: checked on the middle of the sleeve, flipped if not)
	local mid = (NY // 2) * NX * 2 + NX
	local t0 = tris[mid]
	local A, B, C = points[t0[1]], points[t0[2]], points[t0[3]]
	local centre = (A + B + C) / 3
	if (B - A):Cross(C - A):Dot(Vector3.new(centre.X, 0, centre.Z - cz)) < 0 then
		for _, tri in ipairs(tris) do
			tri[2], tri[3] = tri[3], tri[2]
		end
	end
	local normals = table.create(#points, Vector3.zero)
	for _, tri in ipairs(tris) do
		local P1, P2, P3 = points[tri[1]], points[tri[2]], points[tri[3]]
		local n = (P2 - P1):Cross(P3 - P1)
		for _, k in ipairs(tri) do
			normals[k] += n
		end
	end
	for k, n in ipairs(normals) do
		normals[k] = if n.Magnitude > 1e-9 then n.Unit else Vector3.new(0, 0, 1)
	end
	-- the shell goes in under the sleeve (fading out at its edges, where the sleeve ends a hair outside it)
	local recess = K.recess * height
	local renormal: { [number]: boolean } = {}
	for _, id in ipairs(shell) do
		local p = moved[id]
		local phi, y, r = polar(p)
		local Y = (y - ybot) / H
		if math.abs(phi) <= PHI and Y >= K.Ylo and Y <= K.Yhi and r > 1e-6 then
			local rr = rAt(phi, y)
			if rr and r > rr - 0.08 * height then
				local lowW = K.lowEdge or K.edgeBand
				local w = (if lowW > 0 then ss(K.Ylo + lowW + 0.01, K.Ylo + lowW + 0.05, Y) else 1)
					* (1 - ss(K.Yhi - K.edgeBand - 0.05, K.Yhi - K.edgeBand - 0.01, Y))
				-- (and never outside the smooth outline: where the shell stood out, the back-sides' bulge, it goes in)
				local target = math.min(r, rT(phi, y)) - recess * w
				local f = math.max(target, 0.05) / r
				moved[id] = Vector3.new(p.X * f, p.Y, cz + (p.Z - cz) * f)
				renormal[id] = true
			end
		end
	end
	for _, id in ipairs(shell) do
		local p = moved[id]
		if p.Z > cz then
			local f = squashAt(p.Y)
			if f < 1 then
				moved[id] = Vector3.new(p.X, p.Y, cz + (p.Z - cz) * f)
				renormal[id] = true
			end
		end
	end
	-- the shell's light directions worked out from its shape as it now is, over the back and sides (each point: the sum of
	-- its triangles', points at one place together); shapeChest gives them to the shell
	local shellNormals: { [number]: Vector3 } = {}
	local sums: { [string]: Vector3 } = {}
	local keyOf: { [number]: string } = {}
	local function near(id: number): boolean
		local phi = polar(moved[id])
		return math.abs(phi) <= PHI + 0.35
	end
	for _, vs in ipairs(shellFaces) do
		if near(vs[1]) or near(vs[2]) or near(vs[3]) then
			local A, B, C = moved[vs[1]], moved[vs[2]], moved[vs[3]]
			local n = (B - A):Cross(C - A)
			for c = 1, 3 do
				local q = moved[vs[c]]
				local key = string.format("%.4f,%.4f,%.4f", q.X, q.Y, q.Z)
				keyOf[vs[c]] = key
				sums[key] = (sums[key] or Vector3.zero) + n
			end
		end
	end
	for id, key in pairs(keyOf) do
		local n = sums[key]
		if n and n.Magnitude > 1e-9 then
			-- (always outward, away from the torso's middle: on the mirrored body (THE STOMACH) the triangles turn over
			--  and the sums pointed in, lighting the sleeve's edges wrongly, Studio 2026-12-14)
			local p = moved[id]
			local out = Vector3.new(p.X, 0, p.Z - cz)
			n = n.Unit
			if out.Magnitude > 1e-6 and n:Dot(out) < 0 then
				n = -n
			end
			shellNormals[id] = n
		end
	end
	-- (the sleeve's edges take the shell's light directions where they lie on it: one surface, no line)
	for k = 1, count do
		local e = edgeOf[k]
		if e > 0 then
			local _, fi, bary = rCell(phis[k], ysAt[k])
			local face = fi and shellFaces[fi]
			if face and bary then
				local n1, n2, n3 = shellNormals[face[1]], shellNormals[face[2]], shellNormals[face[3]]
				if n1 and n2 and n3 then
					local ns = n1 * bary.X + n2 * bary.Y + n3 * bary.Z
					if ns.Magnitude > 1e-9 then
						-- (most of the band takes the shell's light fully: where the two lie on each other they must shade
						--  the same, Studio 2026-12-14 a light stripe where the stomach and back sleeves meet at the side)
						local ew = math.min(1, e * 2.5)
						local blend = normals[k] * (1 - ew) + ns.Unit * ew
						if blend.Magnitude > 1e-9 then
							normals[k] = blend.Unit
						end
					end
				end
			end
		end
	end
	-- (how far back the sleeve reaches at each height, for the LowerTorso under its bottom: levelLowerBack)
	local farRow = table.create(NY + 1, -math.huge)
	for j = 0, NY do
		for i = 0, NX do
			farRow[j + 1] = math.max(farRow[j + 1], points[j * (NX + 1) + i + 1].Z)
		end
	end
	local function farAt(y: number): number
		local g = math.clamp(((y - ybot) / H - K.Ylo) / (K.Yhi - K.Ylo) * NY, 0, NY)
		local j0 = math.floor(g)
		local j1 = math.min(j0 + 1, NY)
		local t = g - j0
		return farRow[j0 + 1] * (1 - t) + farRow[j1 + 1] * t
	end
	-- (the sleeve's depth at a place (x, y) on the back half, from its grid: nil off it)
	local function sleeveZ(x: number, y: number): number?
		local g = ((y - ybot) / H - K.Ylo) / (K.Yhi - K.Ylo) * NY
		if g < 0 or g > NY then
			return nil
		end
		local j = math.floor(g + 0.5)
		local base = j * (NX + 1)
		local prev = points[base + 1]
		for i = 1, NX do
			local q = points[base + i + 1]
			if (prev.X - x) * (q.X - x) <= 0 and q.X ~= prev.X then
				local t = (x - prev.X) / (q.X - prev.X)
				local z = prev.Z + (q.Z - prev.Z) * t
				if z > cz then
					return z
				end
			end
			prev = q
		end
		return nil
	end
	return { points = points, normals = normals, tris = tris, renormal = renormal, shellNormals = shellNormals,
		squashAt = squashAt, limit = if armBack then armBack + K.armMargin * height else nil, farAt = farAt,
		sleeveZ = sleeveZ }
end

-- The chest's separate pieces after the shaping (see ONE CHEST SURFACE in shapeChest).
shapeChestPieces = function(em: EditableMesh, ids: { number }, at: { [number]: Vector3 }, moved: { [number]: Vector3 },
	weights: (Vector3) -> (number, number, number), centre: number, half: number, height: number, definition: number,
	armBack: number?, ltBack: ((y: number) -> number?)?)
	local pieces, main, pieceOf = meshPieces(em, ids, at)
	-- 1. every small piece the shaping touched moves as one solid piece riding the shell (ridePieces)
	local mids, touchedOf = ridePieces(pieces, main, at, moved, definition < (MuscleBody.Pec.minDefinition or 0))
	-- 2. fronts as height maps: at each place, the nearest forward-facing triangle of the shell (and of each chest piece)
	local RES = 0.01 * height
	local x0, y0 = math.huge, math.huge
	for _, id in ipairs(ids) do
		x0 = math.min(x0, moved[id].X)
		y0 = math.min(y0, moved[id].Y)
	end
	local facesOf: { [number]: { { number } } } = {}
	local faceIdsOf: { [number]: { number } } = {}
	for _, f in ipairs(em:GetFaces()) do
		local vs = em:GetFaceVertices(f)
		local owner = pieceOf[vs[1]]
		facesOf[owner] = facesOf[owner] or {}
		faceIdsOf[owner] = faceIdsOf[owner] or {}
		table.insert(facesOf[owner], vs)
		table.insert(faceIdsOf[owner], f)
	end
	local function frontMap(piece: number): { [number]: { [number]: number } }
		local map: { [number]: { [number]: number } } = {}
		for _, vs in ipairs(facesOf[piece] or {}) do
			local A, B, C = moved[vs[1]], moved[vs[2]], moved[vs[3]]
			if (B - A):Cross(C - A).Z < 0 then
				local d = (B.Y - C.Y) * (A.X - C.X) + (C.X - B.X) * (A.Y - C.Y)
				if math.abs(d) > 1e-9 then
					local i0 = math.floor((math.min(A.X, B.X, C.X) - x0) / RES)
					local i1 = math.ceil((math.max(A.X, B.X, C.X) - x0) / RES)
					local j0 = math.floor((math.min(A.Y, B.Y, C.Y) - y0) / RES)
					local j1 = math.ceil((math.max(A.Y, B.Y, C.Y) - y0) / RES)
					for j = j0, j1 do
						local gy = y0 + j * RES
						for i = i0, i1 do
							local gx = x0 + i * RES
							local l1 = ((B.Y - C.Y) * (gx - C.X) + (C.X - B.X) * (gy - C.Y)) / d
							local l2 = ((C.Y - A.Y) * (gx - C.X) + (A.X - C.X) * (gy - C.Y)) / d
							local l3 = 1 - l1 - l2
							if l1 >= -1e-6 and l2 >= -1e-6 and l3 >= -1e-6 then
								local z = l1 * A.Z + l2 * B.Z + l3 * C.Z
								local row = map[j]
								if row == nil then
									row = {}
									map[j] = row
								end
								row[i] = math.min(row[i] or math.huge, z)
							end
						end
					end
				end
			end
		end
		return map
	end
	local front = frontMap(main)
	-- 3. which pieces to fold away (measured 2026-12-12 on the live bodies):
	--    a. pec and upper-chest pieces (middle high on the chest, inside its outer edge) whose front stands proud of
	--       the shell over less than ChestTuckShare of it: lying half flush with the shell they made the patchwork
	--       (120 kg pecs 57%, upper chest 41%; 59 kg upper chest 70%). A pec standing proud nearly all over (59 kg:
	--       99%) is the muscle itself, on a shell that is flat there, and stays.
	--    b. the small pieces just under the pecs, when a pec was folded away: left alone on the shell they are loose
	--       bumps (every muscle piece touches its neighbours or goes, 2026-12-07).
	local tuck: { [number]: boolean } = {}
	local report = {}
	local under: { number } = {}
	local pecGone = false
	for i, list in ipairs(pieces) do
		if i ~= main then
			local mid, touched = mids[i], touchedOf[i]
			local _, _, hw = weights(mid)
			local v = (mid.Y - centre) / (if mid.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
			local u = if hw > 0 then math.abs(mid.X) / hw else 1
			local share = -1
			if touched and v < 1 and u < MuscleBody.ChestTuckOut and v > MuscleBody.ChestTuckBelow then
				local own = frontMap(i)
				local cells, ahead = 0, 0
				for j, row in pairs(own) do
					local shellRow = front[j]
					if shellRow then
						for ix, z in pairs(row) do
							local zf = shellRow[ix]
							if zf then
								cells += 1
								if z < zf then
									ahead += 1
								end
							end
						end
					end
				end
				share = if cells > 0 then ahead / cells else 1
				if v > MuscleBody.ChestTuckPec then
					if share < MuscleBody.ChestTuckShare then
						tuck[i] = true
						pecGone = pecGone or #list >= 80
					end
				else
					table.insert(under, i)
				end
			end
			table.insert(report, string.format("%d pts v %.2f u %.2f share %.2f %s%s", #list, v, u, share,
				if touched then "moved" else "-", if tuck[i] then " TUCK" else ""))
		end
	end
	-- (with the real pecs, the small side-rib pieces go too: lined up or not they cut into the thick waist's curved side
	--  as thin plates and read as "random circles"; a carved side surface with fingers replaces them, step 6)
	local sideFingers: { [number]: { { number } } } = { [-1] = {}, [1] = {} }
	local fingerV: { [{ number }]: number } = {}
	if pecGone and MuscleBody.Pec.sideMuscles.enabled then
		-- (the round obliques go too: "two big ass circles on the side of the body"; new side muscles replace them)
		for i, list in ipairs(pieces) do
			if i ~= main and not tuck[i] and #list >= 45 and #list <= 60 then
				local mid = mids[i]
				local v = (mid.Y - centre) / (if mid.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
				if v > -1.8 and v <= -1.2 and math.abs(mid.X) > 0.3 * height then
					tuck[i] = true
					table.insert(report, string.format("round oblique folded away: %d pts v %.2f", #list, v))
				end
			end
		end
	end
	-- (not on untrained / fat bodies: there no muscle layer covers the skin under them, which sat up to 0.15 studs deeper
	--  and showed as a notch in the belly's side, user 2026-12-16 "these fucking spikes"; they bend with the belly instead)
	if pecGone and definition >= (MuscleBody.Pec.minDefinition or 0) then
		for i, list in ipairs(pieces) do
			if i ~= main and not tuck[i] and touchedOf[i] and #list < 45 then
				local mid = mids[i]
				local _, _, hwi = weights(mid)
				local v = (mid.Y - centre) / (if mid.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
				local u = if hwi > 0 then math.abs(mid.X) / hwi else 1
				if v > -1.3 and v < -0.35 and u > 0.45 and u < 0.95 then
					if MuscleBody.Pec.side.enabled then
						local side = if mid.X < 0 then -1 else 1
						table.insert(sideFingers[side], list)
						fingerV[list] = v
						table.insert(report, string.format("side-rib piece kept for the stack: %d pts v %.2f u %.2f", #list, v, u))
					else
						tuck[i] = true
						table.insert(report, string.format("side-rib piece folded away: %d pts v %.2f u %.2f", #list, v, u))
					end
				end
			end
		end
	end
	-- (THE TWO LOBES UNDER THE ABS go on every body, user 2026-12-17 circling them on a trained body: "Go through the
	--  bodies and remove this part": a pair of small pieces at the bottom of the stomach, right above the crotch, stood out
	--  as two round bulges under the abs (hidden by the shorts standing, bare in pictures and some poses). The skin under
	--  them is the lower belly. MuscleBody.LowerLobes: pieces below this place on the chest band (v), inside this share
	--  of the chest's half-width, of at most this many points.)
	do
		local K = MuscleBody.LowerLobes
		for i, list in ipairs(pieces) do
			local mid = mids[i]
			if K.enabled and i ~= main and not tuck[i] and mid and #list <= K.maxPoints then
				local _, wf, hwi = weights(mid)
				local v = (mid.Y - centre) / (if mid.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
				local u = if hwi > 0 then math.abs(mid.X) / hwi else 1
				if v < K.below and u < K.inside and wf > 0.3 then
					tuck[i] = true
					table.insert(report, string.format("lower lobe folded away: %d pts v %.2f u %.2f", #list, v, u))
				end
			end
		end
	end
	_G.ChestPiecesReport = report
	-- 4. the pieces chosen are folded into one point ChestTuckGap behind the shell's front at their
	--    middle (tucked just behind it point by point, their outer rims still showed as slivers at the armpits)
	local gap = MuscleBody.ChestTuckGap * height
	local tucked = 0
	for i in pairs(tuck) do
		local mid = Vector3.zero
		for _, id in ipairs(pieces[i]) do
			mid += moved[id]
		end
		mid /= #pieces[i]
		local j = math.floor((mid.Y - y0) / RES + 0.5)
		local ix = math.floor((mid.X - x0) / RES + 0.5)
		local row = front[j]
		local zf = row and row[ix]
		if row and zf == nil then
			local step = if mid.X > 0 then -1 else 1
			for k = 1, 60 do
				zf = row[ix + k * step]
				if zf then
					break
				end
			end
		end
		if zf then
			local inside = Vector3.new(mid.X, mid.Y, zf + gap)
			for _, id in ipairs(pieces[i]) do
				moved[id] = inside
				tucked += 1
			end
		end
	end
	table.insert(report, "main " .. #pieces[main] .. " pts, pieces " .. #pieces .. ", points tucked " .. tucked)
	-- 5. their triangles go (folded into a point they draw nothing, but still count): listed here, left out when the
	--    mesh is copied (a mesh read from a part is fixed-size in a running game: nothing can be added or removed)
	local dropFaces: { [number]: boolean } = {}
	for i in pairs(tuck) do
		for _, f in ipairs(faceIdsOf[i] or {}) do
			dropFaces[f] = true
		end
	end
	-- 6. REAL PECS where the pec pieces were folded away (user 2026-12-12: "make sure the chest has visible muscle,
	--    like the references"; References/Body Study.md "Chest across sizes"): two new finely gridded slabs laid on the
	--    approved chest surface and carved INWARD only, so the chest never gets bigger: a groove down the middle that
	--    fades out under the collarbone, a hard lower edge rolling back with a shelf under it that rises toward the
	--    armpit, and the top and outer edges tucking just under the shell so they flow into the collarbone and delt with
	--    no rim. The shell under them goes back by a smooth field (not point by point: that left jagged edges).
	local slab = nil
	-- (UNTRAINED AND FAT BODIES GET NO PEC SLABS, user 2026-12-16 on the untrained 120 and 53 kg bodies: "there is a very
	--  clear line underneath the chest, no reason why thats there remove it, its sticking out while underneath is getting
	--  sucked in". The slab's lower edge drew that line even with its carving at zero; with no muscle to show, the chest
	--  is the approved smooth surface itself, like THE BACK and THE STOMACH sleeves: MuscleBody.Pec.minDefinition)
	if pecGone and definition >= (MuscleBody.Pec.minDefinition or 0) then
		-- the obliques' tops, per side (the carved side surface runs down under them)
		local obliqueTop: { [number]: number } = {}
		local obliques: { { number } } = {}
		for i, list in ipairs(pieces) do
			if i ~= main and not tuck[i] and #list >= 45 and #list <= 60 then
				local mid = mids[i]
				local v = (mid.Y - centre) / (if mid.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
				if v > -1.8 and v <= -1.2 then
					table.insert(obliques, list)
					local side = if mid.X < 0 then -1 else 1
					local top = -math.huge
					for _, id in ipairs(list) do
						top = math.max(top, moved[id].Y)
					end
					obliqueTop[side] = math.max(obliqueTop[side] or -math.huge, top)
				end
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			table.sort(sideFingers[side], function(a, b)
				return fingerV[a] > fingerV[b]
			end)
		end
		slab = buildPecSlabs(pieces[main], moved, front, x0, y0, RES, centre, half, height, obliqueTop, sideFingers, obliques, definition)
		slab.drop = dropFaces
		table.insert(report, string.format("pec slabs: %d points, %d triangles", #slab.points, #slab.tris))
		-- (the small pieces still on the front, the ab blocks, go back with the shell under them: SEATED ON THE BODY)
		local recessAt = slab.recessAt
		if recessAt then
			local seated = 0
			for i, list in ipairs(pieces) do
				if i ~= main and not tuck[i] and mids[i] and mids[i].Z < -0.2 * height then
					for _, id in ipairs(list) do
						local p = moved[id]
						local back = recessAt(p.X, p.Y)
						if back > 0 then
							moved[id] = Vector3.new(p.X, p.Y, p.Z + back)
							seated += 1
						end
					end
				end
			end
			table.insert(report, string.format("front piece points seated: %d", seated))
		end
		-- MIRROR-EVEN ABS (user 2026-12-14: "top abs are two different sizes"; memory: bodies always even, the stored body is
		-- lopsided): each pair of front pieces (an ab block and its partner across the middle) gets the same size and the
		-- mirrored place: both scaled and moved to the average of the two.
		local frontPieces: { number } = {}
		for i in ipairs(pieces) do
			if i ~= main and not tuck[i] and mids[i] and mids[i].Z < -0.2 * height then
				table.insert(frontPieces, i)
			end
		end
		local function box(list: { number }): (Vector3, Vector3)
			local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
			for _, id in ipairs(list) do
				lo, hi = lo:Min(moved[id]), hi:Max(moved[id])
			end
			return (lo + hi) / 2, hi - lo
		end
		local used: { [number]: boolean } = {}
		local evened = 0
		for _, a in ipairs(frontPieces) do
			local ca, sa = box(pieces[a])
			if ca.X < -0.01 * height and not used[a] then
				local best, bestD = nil, 0.12 * height
				for _, b in ipairs(frontPieces) do
					if b ~= a and not used[b] then
						local cb = box(pieces[b])
						local dd = (cb - Vector3.new(-ca.X, ca.Y, ca.Z)).Magnitude
						if cb.X > 0.01 * height and dd < bestD then
							best, bestD = b, dd
						end
					end
				end
				if best then
					used[a], used[best] = true, true
					local cb, sb = box(pieces[best])
					local size = (sa + sb) / 2
					local mid = Vector3.new((cb.X - ca.X) / 2, (ca.Y + cb.Y) / 2, (ca.Z + cb.Z) / 2)
					for _, pair in ipairs({ { a, ca, sa, -1 }, { best, cb, sb, 1 } }) do
						local c0, s0, sign = pair[2] :: Vector3, pair[3] :: Vector3, pair[4] :: number
						local target = Vector3.new(sign * mid.X, mid.Y, mid.Z)
						local k = Vector3.new(size.X / math.max(s0.X, 1e-4), size.Y / math.max(s0.Y, 1e-4), size.Z / math.max(s0.Z, 1e-4))
						for _, id in ipairs(pieces[pair[1] :: number]) do
							moved[id] = target + (moved[id] - c0) * k
						end
					end
					evened += 1
				end
			end
		end
		table.insert(report, string.format("front piece pairs evened: %d", evened))
	end
	local sleeveBase: { [number]: Vector3 }? = nil
	local frontK = MuscleBody.Front -- (the stomach's settings as used, stretched or not: the back's side edges meet it)
	local sleeveFrame: { number }? = nil -- (zMid, yLo, yHi read once, before anything folds: both sleeves use the same)
	-- 6b. THE STOMACH (MuscleBody.Front): the front pieces under the pecs fold away and the sleeve goes over the front,
	--     built by buildBack on the body mirrored front-to-back (z about the torso's middle) and mirrored back
	-- (the stomach's sleeve and the back's go together: its side edges tuck under the back's, so a body without the back's
	--  (below Back.minDefinition: untrained or fat) keeps its own smooth stomach too; alone, its edges stood out and folded
	--  at the sides, measured 2026-12-16: 3 to 20 times the inside-out skin on every such body)
	if MuscleBody.Front.enabled and slab and definition >= (MuscleBody.Back.minDefinition or 0) then
		local KF = MuscleBody.Front
		local zLo, zHi, yLo, yHi = math.huge, -math.huge, math.huge, -math.huge
		for _, id in ipairs(ids) do
			local p = moved[id]
			zLo, zHi = math.min(zLo, p.Z), math.max(zHi, p.Z)
			yLo, yHi = math.min(yLo, p.Y), math.max(yHi, p.Y)
		end
		local zMid = (zLo + zHi) / 2
		local H = yHi - yLo
		sleeveFrame = { zMid, yLo, yHi }
		-- THE STOMACH UP UNDER THE PEC (user 2026-12-14: "there is a gap between the chest and abs ... you can clearly see
		-- structure that clears the gap instead of just flatness"; references 125, 247, 93): measured, the pec's lower edge
		-- sat at 0.45 of the torso and the top abs stopped at 0.375, a flat band between. The ab rows and the oblique are
		-- stretched so the top row presses right up to the pec's edge (at the middle); each side finger is moved up to the
		-- pec's edge above it (the edge rises toward the armpit); the sleeve's top tucks up under the pec's lip.
		if slab.pecLowY and slab.pecEdgeY then
			local edgeAt = slab.pecEdgeY :: (number) -> number
			local Ymid = ((slab.pecLowY :: number) - yLo) / H
			local row1Top = 0.375
			local r = (Ymid - MuscleBody.AbsUnderPec) / row1Top
			local KS = table.clone(KF)
			KS.plates = {}
			local top = Ymid
			for _, m in ipairs(KF.plates) do
				local m2 = table.clone(m)
				m2.poly = {}
				for _, q in ipairs(m.poly) do
					table.insert(m2.poly, { q[1], q[2] * r })
				end
				if string.sub(m.name, 1, 6) == "finger" then
					local uMid, yTop = 0, -math.huge
					for _, q in ipairs(m2.poly) do
						uMid += q[1] / #m2.poly
						yTop = math.max(yTop, q[2])
					end
					local want = (edgeAt(math.sin(uMid * math.pi / 2)) - yLo) / H - MuscleBody.AbsUnderPec
					for _, q in ipairs(m2.poly) do
						q[2] += want - yTop
					end
					top = math.max(top, want)
				end
				table.insert(KS.plates, m2)
			end
			KS.Yhi = top + 0.04
			KF = KS
		end
		frontK = KF
		-- the front pieces below the pecs: folded into a point inside, their triangles dropped
		local folded = 0
		for i, list in ipairs(pieces) do
			if i ~= main and not tuck[i] then
				local mid = Vector3.zero
				for _, id in ipairs(list) do
					mid += moved[id]
				end
				mid /= #list
				local up = 0
				for _, vs in ipairs(facesOf[i] or {}) do
					local A, B, C = moved[vs[1]], moved[vs[2]], moved[vs[3]]
					local n = (B - A):Cross(C - A)
					up += if n.Magnitude > 0 then n.Unit.Y else 0
				end
				local facesDown = #(facesOf[i] or {}) > 0 and up / #(facesOf[i] or {}) < -0.7
				if mid.Z < zMid - 0.1 * height and mid.Y < yLo + (KF.Yhi + 0.03) * H and not facesDown then
					tuck[i] = true
					local inside = mid + Vector3.new(0, 0, 0.25 * height)
					for _, id in ipairs(list) do
						moved[id] = inside
					end
					for _, f in ipairs(faceIdsOf[i] or {}) do
						dropFaces[f] = true
					end
					folded += 1
				end
			end
		end
		-- mirror, build, mirror back (the outline read from the body as it is now, before either sleeve: sleeveBase)
		sleeveBase = table.clone(moved)
		local mirrored: { [number]: Vector3 } = {}
		local mirroredBase: { [number]: Vector3 } = {}
		for _, id in ipairs(ids) do
			local p = moved[id]
			mirrored[id] = Vector3.new(p.X, p.Y, 2 * zMid - p.Z)
			mirroredBase[id] = mirrored[id]
		end
		OutlineMaths.breathe()
		local front = buildBack(facesOf[main] or {}, pieces[main], mirrored, yLo, yHi, height, definition, zMid, nil, nil, KF,
			mirroredBase)
		if front then
			for _, id in ipairs(pieces[main]) do
				local p = mirrored[id]
				moved[id] = Vector3.new(p.X, p.Y, 2 * zMid - p.Z)
			end
			local base = #slab.points
			for k, p in ipairs(front.points) do
				slab.points[base + k] = Vector3.new(p.X, p.Y, 2 * zMid - p.Z)
				local n = front.normals[k]
				slab.normals[base + k] = Vector3.new(n.X, n.Y, -n.Z)
			end
			for _, tri in ipairs(front.tris) do
				-- (mirrored: the winding turns over)
				table.insert(slab.tris, { tri[1] + base, tri[3] + base, tri[2] + base })
			end
			-- (its shell normals were worked out on the mirrored body: mirrored back and turned out again)
			local sn = slab.shellNormals or {}
			for id, n in pairs(front.shellNormals or {}) do
				sn[id] = Vector3.new(n.X, n.Y, -n.Z)
			end
			slab.shellNormals = sn
			local rn = slab.renormal or {}
			for id in pairs(front.renormal or {}) do
				rn[id] = true
			end
			slab.renormal = rn
			slab.drop = dropFaces
			table.insert(report, string.format("stomach surface: %d points, %d triangles, %d pieces folded", #front.points,
				#front.tris, folded))
		end
	end
	-- 7. THE BACK (MuscleBody.Back): the old back pieces (their triangles facing back on the whole, behind the torso's
	--    middle) fold away and the new muscled surface goes over the back
	if MuscleBody.Back.enabled and definition >= (MuscleBody.Back.minDefinition or 0) then
		local zLo, zHi, yLo, yHi, wide = math.huge, -math.huge, math.huge, -math.huge, 0
		for _, id in ipairs(ids) do
			local p = moved[id]
			zLo, zHi = math.min(zLo, p.Z), math.max(zHi, p.Z)
			yLo, yHi = math.min(yLo, p.Y), math.max(yHi, p.Y)
			wide = math.max(wide, math.abs(p.X))
		end
		local zMid = (zLo + zHi) / 2
		-- (the same frame as the stomach: after its pieces folded, the extents read here rose 0.3 studs and the back
		--  started that much higher, the gap above the shorts, user 2026-12-14 "The back should not just stop")
		if sleeveFrame then
			zMid, yLo, yHi = sleeveFrame[1], sleeveFrame[2], sleeveFrame[3]
		end
		local backList: { number } = {}
		for i, list in ipairs(pieces) do
			if i ~= main and not tuck[i] then
				local n = Vector3.zero
				for _, vs in ipairs(facesOf[i] or {}) do
					local A, B, C = moved[vs[1]], moved[vs[2]], moved[vs[3]]
					n += (B - A):Cross(C - A)
				end
				local mid = Vector3.zero
				for _, id in ipairs(list) do
					mid += moved[id]
				end
				mid /= #list
				if n.Magnitude > 1e-9 and n.Unit.Z > 0.3 and mid.Z > zMid then
					table.insert(backList, i)
				end
			end
		end
		table.insert(report, string.format("back pieces: %d", #backList))
		if #backList >= MuscleBody.Back.minPieces then
			local KB = MuscleBody.Back
			if frontK ~= MuscleBody.Front then
				KB = table.clone(MuscleBody.Back)
				KB.meets = frontK
			end
			OutlineMaths.breathe()
			local back = buildBack(facesOf[main] or {}, pieces[main], moved, yLo, yHi, height, definition, zMid, armBack, ltBack,
				KB, sleeveBase)
			if back then
				-- (folded into a point just inside the back, and their triangles dropped)
				for _, i in ipairs(backList) do
					local mid = Vector3.zero
					for _, id in ipairs(pieces[i]) do
						mid += moved[id]
					end
					mid /= #pieces[i]
					local inside = mid - Vector3.new(0, 0, MuscleBody.ChestTuckGap * height + 0.15 * height)
					for _, id in ipairs(pieces[i]) do
						moved[id] = inside
					end
					for _, f in ipairs(faceIdsOf[i] or {}) do
						dropFaces[f] = true
					end
				end
				-- (and every old piece left low down, round the whole waist, whichever way it faces: the ones facing
				--  down were skipped above and stuck out under the sleeves' bottom edge as a band of lumps above the
				--  shorts, user 2026-12-14 "the bottom back has skin literally pinching and creasing itself")
				local inBack: { [number]: boolean } = {}
				for _, i in ipairs(backList) do
					inBack[i] = true
				end
				for i, list in ipairs(pieces) do
					if i ~= main and not tuck[i] and not inBack[i] then
						local mid = Vector3.zero
						for _, id in ipairs(list) do
							mid += moved[id]
						end
						mid /= #list
						if mid.Y < yLo + 0.2 * (yHi - yLo) then
							local inside = Vector3.new(mid.X * 0.3, mid.Y, zMid)
							for _, id in ipairs(list) do
								moved[id] = inside
							end
							for _, f in ipairs(faceIdsOf[i] or {}) do
								dropFaces[f] = true
							end
						end
					end
				end
				if slab == nil then
					slab = { points = {}, normals = {}, tris = {}, drop = dropFaces }
				end
				local made = slab :: PecSlab
				local base = #made.points
				for k, p in ipairs(back.points) do
					made.points[base + k] = p
					made.normals[base + k] = back.normals[k]
				end
				for _, tri in ipairs(back.tris) do
					table.insert(made.tris, { tri[1] + base, tri[2] + base, tri[3] + base })
				end
				made.drop = dropFaces
				local rn = made.renormal or {}
				for id in pairs(back.renormal or {}) do
					rn[id] = true
				end
				made.renormal = rn
				local sn = made.shellNormals or {}
				for id, n in pairs(back.shellNormals or {}) do
					sn[id] = n
				end
				made.shellNormals = sn
				if back.limit then
					made.backInfo = { cz = zMid, ybot = yLo, limit = back.limit, farAt = back.farAt, sleeveZ = back.sleeveZ }
				end
				table.insert(report, string.format("back surface: %d points, %d triangles", #back.points, #back.tris))
			end
		end
	end
	local lowY = math.huge
	for _, id in ipairs(ids) do
		lowY = math.min(lowY, at[id].Y)
	end
	table.insert(report, string.format("band centre %.4f half %.4f low %.4f height %.4f hw %.4f", centre, half, lowY, height, select(3, weights(Vector3.new(0, centre, 0)))))
	return slab
end

-- THE LOWER BACK ABOVE THE SHORTS (user 2026-12-14: "at the waist you can see a really strong line and dip"): with the
-- upper back level with the arms, the top of the LowerTorso (the lower back above the glutes) stood 0.2 studs further
-- back than the back above it and showed as a dip and lumps at the waist. Its back half is squeezed in depth to the
-- same limit near the UpperTorso's bottom, fading out lower down so the glutes keep their shape; its light directions
-- are worked out again from the new shape.
levelLowerBack = function(body: Model, rest: { [string]: CFrame },
	info: { cz: number, ybot: number, limit: number, farAt: ((y: number) -> number)?,
		sleeveZ: ((x: number, y: number) -> number?)? }, height: number)
	local part = body:FindFirstChild("LowerTorso")
	if part == nil or not part:IsA("MeshPart") or rest.LowerTorso == nil then
		return
	end
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = part.Size / part.MeshSize
	local cf = rest.LowerTorso
	local ids = em:GetVertices()
	local at: { [number]: Vector3 } = {}
	for _, id in ipairs(ids) do
		at[id] = cf * (em:GetPosition(id) * grow)
	end
	-- (a little INSIDE the back above it, where the two overlap, so its own bumps never poke through: Studio 2026-12-14)
	local limit = info.limit - 0.06 * height
	local yFull, yNone = info.ybot - 0.04 * height, info.ybot - 0.30 * height
	local function weight(y: number): number
		local t = math.clamp((y - yNone) / (yFull - yNone), 0, 1)
		return t * t * (3 - 2 * t)
	end
	-- the furthest-back point in each height slice, and each slice's squeeze (smoothed up the slices, never let out)
	local BIN = 0.02 * height
	local far: { [number]: number } = {}
	local lo, hi = math.huge, -math.huge
	for _, id in ipairs(ids) do
		local p = at[id]
		if p.Z > info.cz and weight(p.Y) > 0 then
			local b = math.floor(p.Y / BIN)
			far[b] = math.max(far[b] or -math.huge, p.Z)
			lo, hi = math.min(lo, b), math.max(hi, b)
		end
	end
	if lo > hi then
		em:Destroy()
		return
	end
	-- (at each height: inside the sleeve above it there, which is narrower low down than the limit; Studio 2026-12-14,
	--  traced from behind, the LowerTorso still showed just above the shorts where the UpperTorso's back is further in)
	local farAt = info.farAt
	local factor: { [number]: number } = {}
	for b = lo, hi do
		local f = far[b]
		local lim = if farAt then math.min(limit, farAt((b + 0.5) * BIN) - 0.03 * height) else limit
		factor[b] = if f and f > lim and f > info.cz + 1e-3 then math.max(0.3, (lim - info.cz) / (f - info.cz)) else 1
	end
	for _ = 1, 4 do
		local nextF = table.clone(factor)
		for b = lo + 1, hi - 1 do
			nextF[b] = math.min(factor[b], 0.25 * factor[b - 1] + 0.5 * factor[b] + 0.25 * factor[b + 1])
		end
		factor = nextF
	end
	local changed: { [number]: boolean } = {}
	local sleeveZ = info.sleeveZ
	for _, id in ipairs(ids) do
		local p = at[id]
		if p.Z > info.cz then
			local w = weight(p.Y)
			local f = factor[math.clamp(math.floor(p.Y / BIN), lo, hi)] or 1
			local z = p.Z
			if w > 0 and f < 1 then
				z = info.cz + (p.Z - info.cz) * (1 - w * (1 - f))
			end
			-- (and where the UpperTorso's sleeve is over it, always just inside the sleeve there: Studio 2026-12-14, traced
			--  from behind, it still showed in spots just above the shorts where the sleeve dips)
			local zs = if sleeveZ then sleeveZ(p.X, p.Y) else nil
			if zs and z > zs - 0.03 * height then
				z = zs - 0.03 * height
			end
			if z < p.Z - 1e-4 then
				em:SetPosition(id, cf:PointToObjectSpace(Vector3.new(p.X, p.Y, z)) / grow)
				changed[id] = true
			end
		end
	end
	if next(changed) == nil then
		em:Destroy()
		return
	end
	-- (new light directions for the moved points, from the shape as it now is)
	local sums: { [string]: Vector3 } = {}
	local function key(v: Vector3): string
		return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
	end
	local faces = em:GetFaces()
	for _, f in ipairs(faces) do
		local vs = em:GetFaceVertices(f)
		if changed[vs[1]] or changed[vs[2]] or changed[vs[3]] then
			local A, B, C = em:GetPosition(vs[1]), em:GetPosition(vs[2]), em:GetPosition(vs[3])
			local n = (B - A):Cross(C - A)
			for c = 1, 3 do
				local kk = key(em:GetPosition(vs[c]))
				sums[kk] = (sums[kk] or Vector3.zero) + n
			end
		end
	end
	for _, f in ipairs(faces) do
		local vs = em:GetFaceVertices(f)
		local nids = em:GetFaceNormals(f)
		for c = 1, 3 do
			if changed[vs[c]] and nids[c] then
				local n = sums[key(em:GetPosition(vs[c]))]
				if n and n.Magnitude > 1e-9 then
					em:SetNormal(nids[c], n.Unit)
				end
			end
		end
	end
	local result, content = makeContent(em)
	em:Destroy()
	if result == Enum.CreateContentResult.Success then
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mp then
			local made = mp :: MeshPart
			made.Name = part.Name
			made.Anchored = part.Anchored
			made.CanCollide = false
			made.Material = part.Material
			made.Color = part.Color
			made.Size = made.Size * grow
			made.CFrame = part.CFrame
			made.Parent = body
			part:Destroy()
		end
	end
end

-- The rounder chest (MuscleBody.ChestArc and the notes by it).
shapeChest = function(body: Model, rest: { [string]: CFrame }, shoulderY: number, height: number, definition: number)
	-- (read now: this waits in places, and another body may be started meanwhile)
	local ownWaistY: number? = MuscleBody._waistY
	local part = body:FindFirstChild("UpperTorso")
	if part == nil or not part:IsA("MeshPart") or rest.UpperTorso == nil then
		return
	end
	local BIN = 0.05
	local origin = rest.UpperTorso.Position
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = part.Size / part.MeshSize
	local ids = em:GetVertices()
	local at: { [number]: Vector3 } = {}
	local widest: { [number]: number } = {}
	local front: { [number]: number } = {}
	local back: { [number]: number } = {}
	for _, id in ipairs(ids) do
		local p = origin + em:GetPosition(id) * grow
		at[id] = p
		local bin = math.floor(p.Y / BIN)
		widest[bin] = math.max(widest[bin] or 0, math.abs(p.X))
		front[bin] = math.min(front[bin] or math.huge, p.Z)
		back[bin] = math.max(back[bin] or -math.huge, p.Z)
	end
	local centre = shoulderY - MuscleBody.ChestDrop * height
	local half = MuscleBody.ChestHalf * height
	local function weights(p: Vector3): (number, number, number)
		local bin = math.floor(p.Y / BIN)
		local d = math.abs(p.Y - centre) / half
		local wy = if d < 1 then 0.5 + 0.5 * math.cos(math.pi * d) else 0
		local zf, zb = front[bin] or p.Z, back[bin] or p.Z
		local mid = (zf + zb) / 2
		local wf = if mid > zf then math.clamp((mid - p.Z) / (mid - zf), 0, 1) else 0
		return wy, wf, widest[bin] or 0
	end
	-- THE DOME (user 2026-12-12, second pass: "like you put a clay and flat it out on the chest ... the top part ... like
	-- you can peel it off ... very flat, where it looks like there is a dent ... Give it a smooth small curve"): the
	-- front of the chest was a flat slab about a stud tall with a sharp drop at its top and a step at its bottom. Each
	-- front point is drawn toward one smooth curved surface: the middle where it was (the bench bar's touch), going back
	-- with the square of the distance sideways (ChestArc) and up or down (ChestCurve), fading out past the band and at
	-- the sides; points behind it come forward at most ChestFill (the dent), points in front go back to it (the ledge).
	local zc = math.huge
	for _, id in ipairs(ids) do
		local p = at[id]
		local wy, wf, hw = weights(p)
		if wy > 0.5 and wf > 0.9 and hw > 0 and math.abs(p.X) < 0.5 * hw then
			zc = math.min(zc, p.Z) -- (the chest's forward-most point: the dome's middle comes to it, where the bar touches)
		end
	end
	local function fade(a: number, b: number, x: number): number -- (1 below a, 0 above b, smooth between)
		local t = math.clamp((x - a) / (b - a), 0, 1)
		return 1 - t * t * (3 - 2 * t)
	end
	-- (third pass, user 2026-12-12: "Look how wide the chest area is make it less wide ... so wide that its level with the
	--  arms ... flares out to the shoulder area ... the top of the chest has this area poking out like a crease, it
	--  should smooth out higher ... fix the flatness in the front". So: the chest's front is drawn IN toward the middle
	--  (ChestNarrow, most at its outer edge, the back and sides untouched), the dome reaches the outer edge (the corners
	--  that flared to the shoulders go back with it), the middle comes forward (ChestBulge), and the dome reaches higher
	--  (ChestHigh) with a stronger curve above, so the top blends into the collarbones.)
	local firmLo, firmHi = MuscleBody.ChestUnderFirm[1], MuscleBody.ChestUnderFirm[2]
	local firmT = math.clamp((definition - firmLo) / (firmHi - firmLo), 0, 1)
	local firm = firmT * firmT * (3 - 2 * firmT)
	local bulge = MuscleBody.ChestBulge * height * firm
	local reachForward = MuscleBody.ChestFill * height + bulge
	-- (ROUND BELLY, user 2026-12-16 on the untrained 120 and 53 kg bodies: "a dented gap in between the chest and the
	--  stomach, so the stomach looks like its getting weirdly pinched forward ... there should be a round belly ... there
	--  should not be a noticible compression on any part of the body". Under its middle the dome pressed the front back
	--  (ChestUnder) on every body: on a trained one that is the edge of the pec, on an untrained or fat one it dug a
	--  trench above the belly. That part now scales with the definition, ChestUnderFirm = {none at, full at}; trained
	--  bodies keep the approved pass 3 exactly.)
	local moved: { [number]: Vector3 } = {}
	for _, id in ipairs(ids) do
		local p = at[id]
		local _, wf, hw = weights(p)
		local v = (p.Y - centre) / (if p.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
		local wv = fade(0.55, 1.15, math.abs(v))
		if zc < math.huge and wf > 0 and hw > 0 and wv > 0 then
			local u = math.clamp(math.abs(p.X) / hw, 0, 1)
			local curve = MuscleBody.ChestCurve * (if v < 0 then MuscleBody.ChestUnder else 1)
			local vv = math.min(v * v, 1)
			-- (PASS 3, approved by the user 2026-12-12: "Shape is good". The fourth pass, which pressed the front onto one
			--  surface with a groove, was turned down: "still lumpy still flat"; and every re-sculpt from the Dec 7 discs after
			--  it came out too big. Back to pass 3 exactly, 2026-12-12 evening.)
			local target = zc - bulge * (1 - u * u) * (1 - vv) + MuscleBody.ChestArc * hw * u * u + curve * half * v * v
			-- (all of it, not only under the chest: on an untrained body its narrowing and the back-turning outer edge dug a
			--  crease beside the arm at the front of the armpit, user 2026-12-16)
			local w = wf ^ 1.5 * wv * firm
			-- (and an untrained chest is never pulled forward toward the dome: "instead of a belly its a weird poking out
			--  chest", user 2026-12-16 on the untrained 53 kg body; trained bodies as approved)
			local dz = math.max(target - p.Z, -reachForward * firm)
			local narrow = 1 - MuscleBody.ChestNarrow * u ^ 1.5 * w
			moved[id] = Vector3.new(p.X * narrow, p.Y, p.Z + dz * w)
		else
			moved[id] = p
		end
	end
	-- the fold along the chest's lower edge, smoothed (points at one place move together: the mesh's seams stay closed)
	local groupOf: { [number]: string } = {}
	local members: { [string]: { number } } = {}
	for _, id in ipairs(ids) do
		local p = at[id]
		local key = string.format("%.4f,%.4f,%.4f", p.X, p.Y, p.Z)
		groupOf[id] = key
		members[key] = members[key] or {}
		table.insert(members[key], id)
	end
	local soft: { string } = {}
	local strength: { [string]: number } = {}
	local neighbours: { [string]: { [string]: boolean } } = {}
	for key, list in pairs(members) do
		local p = at[list[1]]
		local _, wf = weights(p)
		local v = math.abs(p.Y - centre) / (if p.Y < centre then half * MuscleBody.ChestLow else half * MuscleBody.ChestHigh)
		if wf > 0.5 and v < 1.15 then
			table.insert(soft, key)
			-- (full smoothing in the middle of the band and on the front, fading out to its edges: no new edge)
			strength[key] = fade(0.6, 1.15, v) * math.clamp((wf - 0.5) / 0.3, 0, 1)
			local set: { [string]: boolean } = {}
			for _, id in ipairs(list) do
				for _, other in ipairs(em:GetAdjacentVertices(id)) do
					local ok = groupOf[other]
					if ok and ok ~= key then
						set[ok] = true
					end
				end
			end
			neighbours[key] = set
		end
	end
	-- (Taubin's smoothing: a step in, then a slightly bigger step out, so the rounded chest does not shrink and dent
	--  at its edges the way plain smoothing did on the 59 kg body)
	for round = 1, 2 * MuscleBody.ChestSmooth do
		local step = if round % 2 == 1 then 0.5 else -0.53
		local nextAt: { [string]: Vector3 } = {}
		for _, key in ipairs(soft) do
			local sum, n = Vector3.zero, 0
			for other in pairs(neighbours[key]) do
				sum += moved[members[other][1]]
				n += 1
			end
			if n > 0 then
				local p = moved[members[key][1]]
				nextAt[key] = p + (sum / n - p) * (step * strength[key])
			end
		end
		for key, p in pairs(nextAt) do
			for _, id in ipairs(members[key]) do
				moved[id] = p
			end
		end
	end
	-- ONE CHEST SURFACE (user 2026-12-12 on the approved pass 3: "fix how there is just a bunch of stuff poking out"):
	-- the torso mesh is 36 separate pieces. Over the chest the big torso shell, both pec pieces and both upper-chest
	-- pieces lay within 0.02 studs of each other after the shaping, so the front was a patchwork of five surfaces,
	-- each showing the others' edges (the ridges and lumps). And the shaping moves every point by its own depth, so a
	-- small piece's front moved further than its back and folded through itself (the spikes under the pecs).
	-- So, without changing the approved shape: every small piece in the chest area moves as one solid piece (the mean
	-- of its points' moves), and the pec and upper-chest pieces go ChestTuckGap behind the torso shell's front.
	-- (how far back the upper arms reach at rest, in this same space: the back is kept level with them, THE BACK's armMargin)
	-- (the LowerTorso's back at each height, so the sleeve's bottom never squeezes in past it: it shows above the shorts)
	local ltBins: { [number]: number } = {}
	local ltBin = 0.02 * height
	do
		local lt = body:FindFirstChild("LowerTorso")
		if lt and lt:IsA("MeshPart") and rest.LowerTorso then
			local ok, ltMesh = pcall(function()
				return AssetService:CreateEditableMeshAsync(lt.MeshContent)
			end)
			if ok and ltMesh then
				local ltGrow = lt.Size / lt.MeshSize
				for _, id in ipairs(ltMesh:GetVertices()) do
					local q = rest.LowerTorso * (ltMesh:GetPosition(id) * ltGrow)
					local b = math.floor(q.Y / ltBin)
					ltBins[b] = math.max(ltBins[b] or -math.huge, q.Z)
				end
				ltMesh:Destroy()
			end
		end
	end
	local function ltBack(y: number): number?
		return ltBins[math.floor(y / ltBin)]
	end
	-- ONE ROUND BELLY (user 2026-12-16 on the untrained 120 and 53 kg bodies: "we have the chest, then there is a dented
	-- gap in between the chest and the stomach ... there should be a round belly, like the curve i drew"): measured from
	-- the side, the front still sank up to 0.17 studs between the chest and the belly with the dome's press gone (the
	-- untrained and fat shapes' own fold). On those bodies (1 - firm) every column of the front, from the chest's middle
	-- down, is filled out to its own forward outline (its convex hull seen from the side: the dent filled, every bump kept),
	-- so the stomach runs from under the chest into the belly as one curve. Forward only; trained bodies as approved.
	local bellyMoved: { [number]: boolean } = {}
	local BF = MuscleBody.BellyFill
	if BF.enabled and firm < 1 then
		local XB, YB = BF.column * height, BF.row * height
		local cols: { [number]: { [number]: number } } = {}
		for _, id in ipairs(ids) do
			local p = moved[id]
			local _, wf, hw = weights(p)
			if p.Y < centre and wf > 0.5 and hw > 0 and math.abs(p.X) < BF.out * hw then
				local cx, ry = math.floor(p.X / XB), math.floor(p.Y / YB)
				local col = cols[cx] or {}
				cols[cx] = col
				col[ry] = math.min(col[ry] or math.huge, p.Z)
			end
		end
		-- (ONE ROUND DOME, user 2026-12-16 after the first fill: "the body is still not round. you have a slant, to a slight
		--  curve through sticking out the bottom belly, where it should be a whole belly". Each column's new front outline:
		--  the straight line from its top (the chest's middle) to its bottom, out by a round dome that is as far forward at
		--  its peak (BF.peak of the way down) as the belly is now, rising right under the chest and rounding back into the
		--  waist. Every point of the column moves by the outline's change at its height, so pieces lying on the shell keep
		--  their place on it.)
		-- (THE FRONT'S REAL SURFACE, measured with rays on the torso mesh (it still has the shape these moves start from:
		--  nothing above moves an untrained / fat front), strip by strip down the body. Each strip becomes its own ball: the
		--  line from its top (the chest's middle) to its bottom, out by a round dome (quarter ellipses) as far forward at its
		--  fullest as the belly is now. Every front point moves by how far its own strip's surface is from the ball at its
		--  height, so ledges and folds in the old shape go (a ledge moved by a uniform push folded over itself and showed
		--  as a line, user 2026-12-16 "these fucking spikes ... the stomach is still slanted"), and pieces lying on the skin
		--  keep their place on it.)
		local GX, GY = BF.column * height, BF.row * height
		local surf: { [number]: { [number]: number } } = {}
		local xLo, xHi = math.huge, -math.huge
		local yBotAll = math.huge
		for _, id in ipairs(ids) do
			local p = moved[id]
			xLo, xHi = math.min(xLo, p.X), math.max(xHi, p.X)
			yBotAll = math.min(yBotAll, p.Y)
		end
		local function frontAt(x: number, y: number): number?
			local o = (Vector3.new(x, y, -20) - origin) / grow
			local face, hit = em:RaycastLocal(o, Vector3.new(0, 0, 40) / grow)
			if face and hit then
				local z = origin.Z + hit.Z * grow.Z
				local bin = math.floor(y / BIN)
				local zf, zb = front[bin], back[bin]
				if zf and zb and z < (zf + zb) / 2 then
					return z
				end
			end
			return nil
		end
		-- (EVEN: each strip is read on both sides at once, the two depths averaged, and both sides get the same ball: read
		--  apart, small differences gave the two sides different balls, up to 0.09 studs; bodies are always even)
		local cx1 = math.floor(math.max(math.abs(xLo), math.abs(xHi)) / GX)
		local ry0, ry1 = math.floor(yBotAll / GY), math.floor(centre / GY)
		local ballDelta: { [number]: { [number]: number } } = {}
		for cx = 0, cx1 do
			local col: { [number]: number } = {}
			local top, bot, zMin = -math.huge, math.huge, math.huge
			for ry = ry0, ry1 do
				local x, y = (cx + 0.5) * GX, (ry + 0.5) * GY
				local zr, zl = frontAt(x, y), frontAt(-x, y)
				local z = if zr and zl then (zr + zl) / 2 else nil
				if z then
					col[ry] = z
					top, bot, zMin = math.max(top, ry), math.min(bot, ry), math.min(zMin, z)
				end
			end
			surf[cx] = col
			if top - bot >= 6 then
				local zTop, zBot = col[top], col[bot]
				local A = math.max(0, zTop + (zBot - zTop) * BF.peak - zMin)
				local d: { [number]: number } = {}
				for ry, z in pairs(col) do
					local t = (top - ry) / (top - bot)
					local e = if t < BF.peak then 1 - t / BF.peak else (t - BF.peak) / (1 - BF.peak)
					local dome = math.sqrt(math.max(0, 1 - e * e)) ^ (if t < BF.peak then BF.roundTop else BF.roundBot)
					d[ry] = zTop + (zBot - zTop) * t - A * dome - z
				end
				ballDelta[cx] = d
			end
		end
		-- (blended from the four nearest samples: the surface's depth there, or the ball's change there)
		local function blend(t: { [number]: { [number]: number } }, x: number, y: number): number?
			local fx, fy = math.abs(x) / GX - 0.5, y / GY - 0.5
			local cx, ry = math.floor(fx), math.floor(fy)
			local tx, ty = fx - cx, fy - ry
			local sum, wsum = 0, 0
			for _, c in ipairs({ { 0, 0, (1 - tx) * (1 - ty) }, { 1, 0, tx * (1 - ty) }, { 0, 1, (1 - tx) * ty }, { 1, 1, tx * ty } }) do
				local d = t[cx + c[1]]
				local v = d and d[ry + c[2]]
				if v and c[3] > 0 then
					sum += v * c[3]
					wsum += c[3]
				end
			end
			return if wsum > 0.25 then sum / wsum else nil
		end
		local RB = BF.band * height
		local function between(t: { [number]: number }, y: number): number?
			local f = y / RB - 0.5
			local r0 = math.floor(f)
			local a, b = t[r0], t[r0 + 1]
			if a and b then
				return a + (b - a) * (f - r0)
			end
			return a or b
		end
		for _, id in ipairs(ids) do
			local p = moved[id]
			local _, wf, hw = weights(p)
			if p.Y < centre and wf > 0.3 and hw > 0 then
				local v, sz = blend(ballDelta, p.X, p.Y), blend(surf, p.X, p.Y)
				if v and sz then
					-- (onto the ball, keeping only BF.keepBehind of how far the point sat behind the old surface: a ledge's
					--  back corner no longer ends up in front of its front corner, and a piece lying on the skin stays a
					--  hair in front of it)
					local behind = p.Z - sz
					local goal = sz + v + (if behind > 0 then behind * BF.keepBehind else behind)
					-- (the same weight for every point at one place on the body, whatever its depth: a weight that grew with
					--  how far forward a point sat sheared the side pieces, whose edges sit between front and side, and folded
					--  them into a notch; the fade to the sides is by the place across the body)
					local u = math.abs(p.X) / hw
					local tu = math.clamp((BF.out - u) / BF.fadeOut, 0, 1)
					local tf = math.clamp((wf - 0.3) / 0.1, 0, 1)
					local w = BF.share * (1 - firm) * tu * tu * (3 - 2 * tu) * tf
					moved[id] = Vector3.new(p.X, p.Y, p.Z + (goal - p.Z) * w)
					bellyMoved[id] = true
				end
			end
		end
		-- LESS ARCH IN THE BACK (user 2026-12-16: "The back should not have this weird arch thing, like the character is
		-- thrusting its hips more foward"): measured on the untrained 120 kg body, the back went 0.43 studs forward from the
		-- upper back down to the waist. Each column of the back, under its fullest point, is held out to at least a line
		-- falling BF.backSlope per stud from that point (outward only; the upper back stays), easing back to its own place
		-- over the last rows so it still meets the hips.
		-- (one outline for the whole back, not column by column: per-column lines left ridges and bumps down the back and
		--  differed left and right, user 2026-12-16 "why am i already seeing spikes forming at the back". The back's
		--  outline is its furthest-back point per row across the middle; every back point moves by that one row's change,
		--  fading out evenly to both sides)
		local function backness(p: Vector3): (number, number)
			local bin = math.floor(p.Y / BIN)
			local zf, zb = front[bin] or p.Z, back[bin] or p.Z
			local mid = (zf + zb) / 2
			return (if zb > mid then math.clamp((p.Z - mid) / (zb - mid), 0, 1) else 0), widest[bin] or 0
		end
		local rowsBack: { [number]: number } = {}
		for _, id in ipairs(ids) do
			local p = moved[id]
			local wb, hw = backness(p)
			if wb > 0.5 and hw > 0 and math.abs(p.X) < 0.5 * hw then
				local ry = math.floor(p.Y / RB)
				rowsBack[ry] = math.max(rowsBack[ry] or -math.huge, p.Z)
			end
		end
		local rMax, zMax, bot = nil, -math.huge, math.huge
		for ry, z in pairs(rowsBack) do
			bot = math.min(bot, ry)
			if z > zMax then
				rMax, zMax = ry, z
			end
		end
		local rowDelta: { [number]: number } = {}
		if rMax and rMax - bot >= 2 then
			for ry, z in pairs(rowsBack) do
				if ry < rMax then
					local line = zMax - BF.backSlope * (rMax - ry) * RB
					local tb = math.clamp((ry - bot) / (BF.backEase * (rMax - bot)), 0, 1)
					rowDelta[ry] = math.max(0, line - z) * tb * tb * (3 - 2 * tb)
				end
			end
		end
		for _, id in ipairs(ids) do
			local p = moved[id]
			local wb, hw = backness(p)
			if wb > 0.5 and hw > 0 then
				local v = between(rowDelta, p.Y)
				local sum, n = v or 0, if v then 1 else 0
				if n > 0 and sum > 0 then
					local u = math.abs(p.X) / hw
					local tu = math.clamp((BF.out - u) / (BF.out - 0.3), 0, 1)
					local tb = math.clamp((wb - 0.5) / 0.3, 0, 1)
					local w = (1 - firm) * tu * tu * (3 - 2 * tu) * tb
					moved[id] = Vector3.new(p.X, p.Y, p.Z + sum / n * w)
					bellyMoved[id] = true
				end
			end
		end
		-- (then the small folds left on the front, a ridge and a line across the belly and the old shading round the
		--  chest, are smoothed in depth only, so the outline stays, and the whole front is relit from its new shape)
		local zoneTop = centre + BF.smoothAbove * half
		local function zoneWeight(p: Vector3): number
			local _, wf, hw = weights(p)
			if p.Y > zoneTop or wf <= 0.3 or hw <= 0 then
				return 0
			end
			local tu = math.clamp((BF.out - math.abs(p.X) / hw) / BF.fadeOut, 0, 1)
			local tf = math.clamp((wf - 0.3) / 0.1, 0, 1)
			local ty = math.clamp((zoneTop - p.Y) / (0.4 * half), 0, 1)
			return (1 - firm) * tu * tu * (3 - 2 * tu) * tf * ty * ty * (3 - 2 * ty)
		end
		local keyOf: { [number]: string } = {}
		local group: { [string]: { number } } = {}
		local zoneKeys: { string } = {}
		local zw: { [string]: number } = {}
		for _, id in ipairs(ids) do
			local a = at[id]
			local k = string.format("%.4f,%.4f,%.4f", a.X, a.Y, a.Z)
			keyOf[id] = k
			if group[k] == nil then
				group[k] = {}
				local w = zoneWeight(moved[id])
				if w > 0 then
					table.insert(zoneKeys, k)
					zw[k] = w
				end
			end
			table.insert(group[k], id)
		end
		local near: { [string]: { string } } = {}
		for _, k in ipairs(zoneKeys) do
			local set: { [string]: boolean } = {}
			for _, id in ipairs(group[k]) do
				for _, other in ipairs(em:GetAdjacentVertices(id)) do
					local ok = keyOf[other]
					if ok and ok ~= k then
						set[ok] = true
					end
				end
			end
			local list = {}
			for k2 in pairs(set) do
				table.insert(list, k2)
			end
			near[k] = list
		end
		for round = 1, 2 * BF.smooth do
			local step = if round % 2 == 1 then 0.5 else -0.53
			local newZ: { [string]: number } = {}
			for _, k in ipairs(zoneKeys) do
				local sum, n = 0, 0
				for _, k2 in ipairs(near[k]) do
					sum += moved[group[k2][1]].Z
					n += 1
				end
				if n > 0 then
					local z = moved[group[k][1]].Z
					newZ[k] = z + (sum / n - z) * step * zw[k]
				end
			end
			for k, z in pairs(newZ) do
				for _, id in ipairs(group[k]) do
					local p = moved[id]
					moved[id] = Vector3.new(p.X, p.Y, z)
				end
			end
		end
		for _, k in ipairs(zoneKeys) do
			for _, id in ipairs(group[k]) do
				bellyMoved[id] = true
			end
		end
		-- (and the lines where two pieces of the front meet, which smoothing cannot cross: a front point that sits behind
		--  the line between the skin just above and just below it, in its own narrow strip, comes out to just behind that
		--  line; bumps stay, and a piece lying on the skin keeps the skin a hair behind it)
		local SX, W, gap = BF.creaseStrip * height, BF.creaseReach * height, BF.creaseGap * height
		local strips: { [number]: { number } } = {}
		for _, k in ipairs(zoneKeys) do
			local id = group[k][1]
			local cx = math.floor(moved[id].X / SX)
			strips[cx] = strips[cx] or {}
			table.insert(strips[cx], id)
		end
		local filled: { [number]: number } = {}
		for _, k in ipairs(zoneKeys) do
			local id = group[k][1]
			local p = moved[id]
			local cx = math.floor(p.X / SX)
			local aY, aZ, bY, bZ = nil, math.huge, nil, math.huge
			for dc = -1, 1 do
				for _, other in ipairs(strips[cx + dc] or {}) do
					local q = moved[other]
					local dy = q.Y - p.Y
					if dy > 0.02 * height and dy < W and q.Z < aZ then
						aY, aZ = q.Y, q.Z
					elseif dy < -0.02 * height and dy > -W and q.Z < bZ then
						bY, bZ = q.Y, q.Z
					end
				end
			end
			if aY and bY then
				local line = bZ + (aZ - bZ) * (p.Y - bY) / (aY - bY)
				if p.Z > line + gap then
					filled[id] = line + gap
				end
			end
		end
		for id, z in pairs(filled) do
			for _, other in ipairs(group[keyOf[id]]) do
				local p = moved[other]
				local w = zw[keyOf[id]] or 0
				moved[other] = Vector3.new(p.X, p.Y, p.Z + (z - p.Z) * math.min(1, w * 1.5))
				bellyMoved[other] = true
			end
		end
	end
	local armBack: number? = nil
	-- (each upper arm's top at rest, per slice across the depth: its height and the inner edge of its top: SHOULDERS INTO
	--  THE ARMS below)
	local SZ = 0.04 * height
	local armTop: { [number]: { [number]: number } } = { [-1] = {}, [1] = {} }
	local armPoints: { [number]: { Vector3 } } = { [-1] = {}, [1] = {} }
	for _, armName in ipairs({ "LeftUpperArm", "RightUpperArm" }) do
		local arm = body:FindFirstChild(armName)
		if arm and arm:IsA("MeshPart") and rest[armName] then
			local ok, armMesh = pcall(function()
				return AssetService:CreateEditableMeshAsync(arm.MeshContent)
			end)
			if ok and armMesh then
				local armGrow = arm.Size / arm.MeshSize
				local side = if rest[armName].Position.X < 0 then -1 else 1
				for _, id in ipairs(armMesh:GetVertices()) do
					local q = rest[armName] * (armMesh:GetPosition(id) * armGrow)
					armBack = math.max(armBack or -math.huge, q.Z)
					local b = math.floor(q.Z / SZ)
					armTop[side][b] = math.max(armTop[side][b] or -math.huge, q.Y)
					table.insert(armPoints[side], q)
				end
				armMesh:Destroy()
			end
		end
	end
	-- SHOULDERS INTO THE ARMS (user 2026-12-16 on the untrained and fat bodies: "look at how low the shoulder sits leaving
	-- a gap or a dent on top of the shoulder which the shoulder also has a weird point ... like the shoulder joint is
	-- being stretched to that one point"; measured: the upper back stood 0.12-0.31 studs above the arm's top at the back of
	-- the shoulder on every untrained body, 53 to 120 kg, 0-0.06 on a trained one). The torso's top is held under one
	-- smooth slope that runs from the neck down onto each arm's top (ShoulderSlope.slope, as steep as the traps), slice by
	-- slice across the depth, a little under the arm (drop) where the arm covers it; points under the slope stay. Only the
	-- untrained / fat share (1 - firm): trained bodies keep the approved shoulders.
	local K = MuscleBody.ShoulderSlope
	local shoulderMoved: { [number]: boolean } = {}
	if K.enabled and firm < 1 then
		local edge: { [number]: { [number]: number } } = { [-1] = {}, [1] = {} }
		for side, list in pairs(armPoints) do
			for _, q in ipairs(list) do
				local b = math.floor(q.Z / SZ)
				local top = armTop[side][b]
				if top and q.Y > top - K.edgeBand * height then
					edge[side][b] = math.min(edge[side][b] or math.huge, math.abs(q.X))
				end
			end
		end
		local function nearest(t: { [number]: number }, b: number): number?
			for k = 0, 40 do
				local v = t[b + k] or t[b - k]
				if v then
					return v
				end
			end
			return nil
		end
		local soft = K.soft * height
		for _, id in ipairs(ids) do
			local p = moved[id]
			local side = if p.X < 0 then -1 else 1
			local b = math.floor(p.Z / SZ)
			local top, inner = nearest(armTop[side], b), nearest(edge[side], b)
			if top and inner then
				local reach = K.reach * height
				local ax = math.abs(p.X)
				if ax > inner - reach and p.Y > top - K.band * height then
					local cap = top - K.drop * height + K.slope * math.max(0, inner - ax)
					-- (a soft minimum of the point's height and the cap: no crease where the slope starts)
					local y = -soft * math.log(math.exp(-p.Y / soft) + math.exp(-cap / soft))
					local t = math.clamp((ax - (inner - reach)) / (K.fadeIn * reach), 0, 1)
					local w = (1 - firm) * t * t * (3 - 2 * t)
					if y < p.Y - 1e-4 then
						moved[id] = Vector3.new(p.X, p.Y + (y - p.Y) * w, p.Z)
						shoulderMoved[id] = true
					end
				end
			end
		end
		-- (where the slope meets the round upper back it left a crease line, 2026-12-16 check: the moved points and the
		--  ring round them are smoothed in height only, Taubin, so the slope flows into the back with no edge)
		if K.smooth > 0 and next(shoulderMoved) then
			local keyOf: { [number]: string } = {}
			local group: { [string]: { number } } = {}
			for _, id in ipairs(ids) do
				local a = at[id]
				local k = string.format("%.4f,%.4f,%.4f", a.X, a.Y, a.Z)
				keyOf[id] = k
				group[k] = group[k] or {}
				table.insert(group[k], id)
			end
			local zone: { [string]: boolean } = {}
			for id in pairs(shoulderMoved) do
				zone[keyOf[id]] = true
				for _, other in ipairs(em:GetAdjacentVertices(id)) do
					if keyOf[other] then
						zone[keyOf[other]] = true
					end
				end
			end
			local near: { [string]: { string } } = {}
			for k in pairs(zone) do
				local set: { [string]: boolean } = {}
				for _, id in ipairs(group[k]) do
					for _, other in ipairs(em:GetAdjacentVertices(id)) do
						local ok = keyOf[other]
						if ok and ok ~= k then
							set[ok] = true
						end
					end
				end
				local list = {}
				for k2 in pairs(set) do
					table.insert(list, k2)
				end
				near[k] = list
			end
			for round = 1, 2 * K.smooth do
				local step = (if round % 2 == 1 then 0.5 else -0.53) * (1 - firm)
				local newY: { [string]: number } = {}
				for k in pairs(zone) do
					local sum, n = 0, 0
					for _, k2 in ipairs(near[k]) do
						sum += moved[group[k2][1]].Y
						n += 1
					end
					if n > 0 then
						local y = moved[group[k][1]].Y
						newY[k] = y + (sum / n - y) * step
					end
				end
				for k, y in pairs(newY) do
					for _, id in ipairs(group[k]) do
						local p = moved[id]
						moved[id] = Vector3.new(p.X, y, p.Z)
					end
				end
			end
			for k in pairs(zone) do
				for _, id in ipairs(group[k]) do
					shoulderMoved[id] = true
				end
			end
		end
	end
	OutlineMaths.breathe()
	local slab = shapeChestPieces(em, ids, at, moved, weights, centre, half, height, definition, armBack, ltBack)
	for _, id in ipairs(ids) do
		em:SetPosition(id, (moved[id] - origin) / grow)
	end
	for id in pairs(bellyMoved) do
		shoulderMoved[id] = true -- (relit the same way: SHOULDERS INTO THE ARMS' light directions below)
	end
	if slab and next(shoulderMoved) then
		slab.renormal = slab.renormal or {}
		for id in pairs(shoulderMoved) do
			(slab.renormal :: any)[id] = true
		end
	end
	if not slab and next(shoulderMoved) then
		-- (no copy is made without the muscle layers: the moved shoulder points get their light directions worked out
		--  again here, from the shape as it is now, points at one place together so seams stay smooth)
		local function key(v: Vector3): string
			return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
		end
		local sum: { [string]: Vector3 } = {}
		local touched = {}
		for _, f in ipairs(em:GetFaces()) do
			local fv = em:GetFaceVertices(f)
			if shoulderMoved[fv[1]] or shoulderMoved[fv[2]] or shoulderMoved[fv[3]] then
				table.insert(touched, f)
				local A, B, C = em:GetPosition(fv[1]), em:GetPosition(fv[2]), em:GetPosition(fv[3])
				local n = (B - A):Cross(C - A)
				for c = 1, 3 do
					local k = key(em:GetPosition(fv[c]))
					sum[k] = (sum[k] or Vector3.zero) + n
				end
			end
		end
		for _, f in ipairs(touched) do
			local fv, fn = em:GetFaceVertices(f), em:GetFaceNormals(f)
			for c = 1, 3 do
				local total = sum[key(em:GetPosition(fv[c]))]
				if shoulderMoved[fv[c]] and fn[c] and total and total.Magnitude > 1e-9 then
					em:SetNormal(fn[c], total.Unit)
				end
			end
		end
	end
	if slab then
		-- a mesh read from a part is fixed-size in a running game, so the torso is copied into a new one (points,
		-- triangles but the folded pieces', shading), which can take the pec surfaces
		local copy = AssetService:CreateEditableMesh()
		local idOf: { [number]: number } = {}
		for _, id in ipairs(ids) do
			idOf[id] = copy:AddVertex(em:GetPosition(id))
		end
		local drop = slab.drop or {}
		-- LIT AS IT IS SHAPED (user 2026-12-14: the back "looks like a mold ... like a shell instead of back muscles ... a
		-- clear outline"): the shell's points the back moved (pulled in level with the arms) kept the stored light
		-- directions of the old, deeper back, so the body round the new muscles was lit as if it still bulged and a rim
		-- showed where it met them. Their normals are worked out again from the shape as it is now (each point: the sum of
		-- its triangles', points at one place together so seams stay smooth).
		local renormal = slab.renormal or {}
		local newNormal: { [string]: Vector3 } = {}
		local function posKey(v: Vector3): string
			return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
		end
		if next(renormal) then
			for _, f in ipairs(em:GetFaces()) do
				if not drop[f] then
					local fv = em:GetFaceVertices(f)
					if renormal[fv[1]] or renormal[fv[2]] or renormal[fv[3]] then
						local A, B, C = em:GetPosition(fv[1]), em:GetPosition(fv[2]), em:GetPosition(fv[3])
						local n = (B - A):Cross(C - A)
						for c = 1, 3 do
							local key = posKey(em:GetPosition(fv[c]))
							newNormal[key] = (newNormal[key] or Vector3.zero) + n
						end
					end
				end
			end
		end
		for _, f in ipairs(em:GetFaces()) do
			if not drop[f] then
				local vs = em:GetFaceVertices(f)
				local nf = copy:AddTriangle(idOf[vs[1]], idOf[vs[2]], idOf[vs[3]])
				local from, to = em:GetFaceNormals(f), copy:GetFaceNormals(nf)
				for c = 1, 3 do
					if from[c] and to[c] then
						local shellN = slab.shellNormals and slab.shellNormals[vs[c]]
						local fresh = if renormal[vs[c]] then newNormal[posKey(em:GetPosition(vs[c]))] else nil
						if shellN then
							copy:SetNormal(to[c], (shellN * grow).Unit)
						elseif fresh and fresh.Magnitude > 1e-9 then
							copy:SetNormal(to[c], fresh.Unit)
						else
							copy:SetNormal(to[c], em:GetNormal(from[c]))
						end
					end
				end
			end
		end
		em:Destroy()
		em = copy
		-- the new pec surfaces: colour read from the middle of the part's patch (UV 0.5, 0.5) like every body point,
		-- and their own smooth shading (normals scaled into the mesh's space)
		local newIds = table.create(#slab.points)
		for k, p in ipairs(slab.points) do
			newIds[k] = em:AddVertex((p - origin) / grow)
		end
		for _, tri in ipairs(slab.tris) do
			local f = em:AddTriangle(newIds[tri[1]], newIds[tri[2]], newIds[tri[3]])
			for _, uv in ipairs(em:GetFaceUVs(f)) do
				em:SetUV(uv, Vector2.new(0.5, 0.5))
			end
			local nids = em:GetFaceNormals(f)
			for c = 1, 3 do
				if nids[c] then
					em:SetNormal(nids[c], (slab.normals[tri[c]] * grow).Unit)
				end
			end
		end
		local uvIds = em:GetUVs()
		em:BatchSetValues(uvIds, table.create(#uvIds, Vector2.new(0.5, 0.5)))
	end
	local result, content = makeContent(em)
	em:Destroy()
	if result == Enum.CreateContentResult.Success then
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok and mp then
			local made = mp :: MeshPart
			made.Name = part.Name
			made.Anchored = part.Anchored
			made.CanCollide = false
			made.Material = part.Material
			made.Color = part.Color
			made.Size = made.Size * grow
			made.CFrame = part.CFrame
			made.Parent = body
			part:Destroy()
		end
	end
	-- the LowerTorso's top strip tucked inside the new stomach and back (MuscleBody.tuckLowerTop)
	-- (and on a body with no muscle sleeves, inside the torso's own skin: when THE BACK went off on untrained and fat
	--  bodies the hips' top and glutes stood out round the waist again, user 2026-12-16 on the untrained 120 kg body: "The
	--  shorts look weird on the body like its a extremely thick ring around it")
	local tuckPoints: { Vector3 }?, tuckCz: number? = nil, nil
	if slab and slab.backInfo then
		tuckPoints, tuckCz = slab.points, slab.backInfo.cz
	elseif ownWaistY then
		local waistY = ownWaistY :: number
		local list: { Vector3 } = {}
		local zf, zb = math.huge, -math.huge
		for _, id in ipairs(ids) do
			local q = moved[id]
			table.insert(list, q)
			if math.abs(q.Y - waistY) < 0.1 * height then
				zf, zb = math.min(zf, q.Z), math.max(zb, q.Z)
			end
		end
		if zf < zb then
			tuckPoints, tuckCz = list, (zf + zb) / 2
		end
	end
	if tuckPoints and tuckCz then
		local waistY = ownWaistY
		if waistY then
			local msg = MuscleBody.tuckLowerTop(body, rest, tuckPoints, tuckCz, waistY, height)
			workspace:SetAttribute("MB_TUCK", msg .. string.format(" waistY %.2f", waistY))
		else
			workspace:SetAttribute("MB_TUCK", "no waist joint")
		end
	end
	-- (levelLowerBack is NOT used: squeezing the LowerTorso flattened the glutes 1.16 -> 0.85 and the rebuilt part shifted
	--  forward through the shorts, user 2026-12-14 "spikes growing from the side", "two different sizes". The sleeve's
	--  bottom covers the LowerTorso instead: ltBack in buildBack's squeeze.)
end

-- A LowerTorso (or any piece) whose points `changed` in `em`: light directions remade where it moved, copied into a new
-- mesh with specks at the old box's corners (the part keeps its size and place), and put in place of `part`. Returns the
-- new part, or why it failed. (Shared by tuckLowerTop and tuckLowerBottom.)
local function replacePiece(body: Model, part: MeshPart, em: EditableMesh, changed: { [number]: boolean }, boxLo: Vector3,
	boxHi: Vector3, grow: Vector3): MeshPart | string
	-- (light directions from the new shape where it moved)
	local sums: { [string]: Vector3 } = {}
	local function key(v: Vector3): string
		return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
	end
	local faces = em:GetFaces()
	for _, f in ipairs(faces) do
		local vs = em:GetFaceVertices(f)
		if changed[vs[1]] or changed[vs[2]] or changed[vs[3]] then
			local A, B, C = em:GetPosition(vs[1]), em:GetPosition(vs[2]), em:GetPosition(vs[3])
			local n = (B - A):Cross(C - A)
			for c = 1, 3 do
				local kk = key(em:GetPosition(vs[c]))
				sums[kk] = (sums[kk] or Vector3.zero) + n
			end
		end
	end
	for _, f in ipairs(faces) do
		local vs = em:GetFaceVertices(f)
		local nids = em:GetFaceNormals(f)
		for c = 1, 3 do
			if changed[vs[c]] and nids[c] then
				local n = sums[key(em:GetPosition(vs[c]))]
				if n and n.Magnitude > 1e-9 then
					em:SetNormal(nids[c], n.Unit)
				end
			end
		end
	end
	-- (copied into a new mesh, a read one is fixed-size, with two specks far too small to see at the old box's
	--  corners: the box stays the same, so the rebuilt part keeps its size and place)
	local copy = AssetService:CreateEditableMesh()
	local idOf: { [number]: number } = {}
	for _, id in ipairs(em:GetVertices()) do
		idOf[id] = copy:AddVertex(em:GetPosition(id))
	end
	for _, f in ipairs(em:GetFaces()) do
		local vs = em:GetFaceVertices(f)
		local nf = copy:AddTriangle(idOf[vs[1]], idOf[vs[2]], idOf[vs[3]])
		local from, to = em:GetFaceNormals(f), copy:GetFaceNormals(nf)
		for c = 1, 3 do
			if from[c] and to[c] then
				copy:SetNormal(to[c], em:GetNormal(from[c]))
			end
		end
	end
	for _, corner in ipairs({ boxLo, boxHi }) do
		local a = copy:AddVertex(corner)
		local b = copy:AddVertex(corner + Vector3.new(1e-4, 0, 0))
		local c = copy:AddVertex(corner + Vector3.new(0, 1e-4, 0))
		copy:AddTriangle(a, b, c)
	end
	local uvIds = copy:GetUVs()
	copy:BatchSetValues(uvIds, table.create(#uvIds, Vector2.new(0.5, 0.5)))
	em:Destroy()
	local result, content = makeContent(copy)
	copy:Destroy()
	if result ~= Enum.CreateContentResult.Success then
		return "content failed"
	end
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not mp then
		return "meshpart failed"
	end
	local made = mp :: MeshPart
	made.Name = part.Name
	made.Anchored = part.Anchored
	made.CanCollide = false
	made.Material = part.Material
	made.Color = part.Color
	made.Size = made.Size * grow
	made.CFrame = part.CFrame
	made.Parent = body
	part:Destroy()
	return made
end

-- ONE CURVE FROM THE TRAP OVER THE SHOULDER (user 2026-12-16, second look: "the trap is like a flat slant down until the
-- shoulder just appears instead of smoothly blending into each other ... sum type of dent inbetween the middle/end of the
-- trap, and the shoulder ... the shoulder still has its point, which makes it look wider JUST in that point"). Measured
-- from the front, the trap fell about 0.64 per stud while the arm's top past it ran almost flat (0.3) before dropping off
-- its side: a valley, then a corner. Measured slice by slice with rays (untrained 120 kg, middle of the shoulder): the
-- torso's top edge stood 0.10 studs (0.15-0.17 toward the back) above the arm beside it, and the arm's top rose outward
-- from there to the delt's crown. The two pieces are shaped together, slice by slice across the depth: they meet at a
-- shared height (ShoulderBlend.meet of the way from the arm's top under the torso's edge up to its crown); the torso's
-- top comes down to it from the trap in one smooth curve (a cubic: the trap's own slope at the start, level at the edge,
-- just under the arm past it), and only the arm's crown above it is rounded softly down (a soft minimum). Both only ever
-- come down (each piece stays inside its own box: its joints don't move), then both are smoothed in height. Only the
-- untrained / fat share (1 - firm). (Tried first and dropped the same day: a cubic out to the arm's side, which bulged
-- above the arm, and the trap's line carried on over the arm, which left the torso standing like a wall with a notch.)
MuscleBody.ShoulderBlend = { enabled = true, slice = 0.04, column = 0.03, band = 0.12, refIn = 0.35, drop = 0.12,
	under = 0.02, zSmooth = 2, smooth = 4, armReach = 0.25, crownReach = 0.35, meet = 0.5, soft = 0.04 }
MuscleBody.blendShoulders = function(body: Model, rest: { [string]: CFrame }, height: number, firm: number): string
	local K = MuscleBody.ShoulderBlend
	if not K.enabled or firm >= 1 then
		return "off"
	end
	type Piece = { part: MeshPart, em: EditableMesh, grow: Vector3, cf: CFrame, pos: { [number]: Vector3 },
		boxLo: Vector3, boxHi: Vector3, newY: { [number]: number } }
	local pieces: { [string]: Piece } = {}
	local function cleanup()
		for _, pc in pairs(pieces) do
			pc.em:Destroy()
		end
	end
	for _, name in ipairs({ "UpperTorso", "LeftUpperArm", "RightUpperArm" }) do
		local part = body:FindFirstChild(name)
		if part == nil or not part:IsA("MeshPart") or rest[name] == nil then
			cleanup()
			return "no " .. name
		end
		local ok, em = pcall(function()
			return AssetService:CreateEditableMeshAsync((part :: MeshPart).MeshContent)
		end)
		if not ok or not em then
			cleanup()
			return "no mesh " .. name
		end
		local grow = part.Size / (part :: MeshPart).MeshSize
		local cf = rest[name]
		local pos: { [number]: Vector3 } = {}
		local boxLo, boxHi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, id in ipairs(em:GetVertices()) do
			local q = em:GetPosition(id)
			boxLo, boxHi = boxLo:Min(q), boxHi:Max(q)
			pos[id] = cf * (q * grow)
		end
		pieces[name] = { part = part :: MeshPart, em = em, grow = grow, cf = cf, pos = pos, boxLo = boxLo, boxHi = boxHi, newY = {} }
	end
	local SZ, CX = K.slice * height, K.column * height
	local band = K.band * height
	local torso = pieces.UpperTorso
	local report = {}
	type Curve = { x0: number, y0: number, s0: number, x1: number, y1: number, s1: number, w: number }
	local perSide: { [number]: { soft: { [number]: Curve }, run: () -> string } } = {}
	for _, side in ipairs({ -1, 1 }) do
		local arm = if (pieces.LeftUpperArm.cf.Position.X < 0) == (side < 0) then pieces.LeftUpperArm else pieces.RightUpperArm
		-- (each slice's tops, column by column out from the middle, of both pieces on this side)
		-- (measured with rays straight down onto each piece's real surface, on a grid: the mesh's own points are too far
		--  apart to give a clean outline)
		local tTop: { [number]: { [number]: number } } = {}
		local aTop: { [number]: { [number]: number } } = {}
		local aMax: { [number]: number } = {}
		local zLo, zHi, xHi, yHi = math.huge, -math.huge, 0, -math.huge
		for _, q in pairs(arm.pos) do
			zLo, zHi, xHi, yHi = math.min(zLo, q.Z), math.max(zHi, q.Z), math.max(xHi, math.abs(q.X)), math.max(yHi, q.Y)
		end
		for _, q in pairs(torso.pos) do
			yHi = math.max(yHi, q.Y)
		end
		local function topOf(pc: Piece, x: number, z: number): number?
			local o = pc.cf:PointToObjectSpace(Vector3.new(x, yHi + 1, z)) / pc.grow
			local d = pc.cf:VectorToObjectSpace(Vector3.new(0, -(yHi + 10), 0)) / pc.grow
			local face, hit = pc.em:RaycastLocal(o, d)
			if face and hit then
				return (pc.cf * (hit * pc.grow)).Y
			end
			return nil
		end
		local armTopAll = -math.huge
		for b = math.floor(zLo / SZ), math.floor(zHi / SZ) do
			local z = (b + 0.5) * SZ
			local trow, arow = {}, {}
			for c = 0, math.floor(xHi / CX) + 1 do
				local x = side * (c + 0.5) * CX
				trow[c] = topOf(torso, x, z)
				local y = topOf(arm, x, z)
				if y then
					arow[c] = y
					aMax[b] = math.max(aMax[b] or -math.huge, y)
					armTopAll = math.max(armTopAll, y)
				end
			end
			tTop[b], aTop[b] = trow, arow
		end
		local curve: { [number]: Curve } = {}
		for b, row in pairs(aTop) do
			local trow = tTop[b]
			if trow and aMax[b] and aMax[b] > armTopAll - K.armReach * height then
				-- the torso's top edge: going out, the last column before its top drops away (onto its side)
				local edge: number? = nil
				for c = 0, math.floor(xHi / CX) do
					local y0, y1 = trow[c], trow[c + 1]
					if y0 and (y1 == nil or y1 < y0 - K.drop * height) then
						edge = c
						break
					end
				end
				-- where they meet: the arm's top under the torso's edge rises outward to the delt's crown, so the meeting
				-- height is shared (ShoulderBlend.meet of the way up): the torso comes down to it, and only the crown above it is
				-- rounded down to it
				if edge then
					local cr = edge - math.floor(K.refIn * height / CX + 0.5)
					local yr, yr2 = trow[cr], trow[cr - 3]
					local aEdge = row[edge] or row[edge + 1] or row[edge - 1]
					local crown = -math.huge
					for c = edge - 1, edge + math.floor(K.crownReach * height / CX + 0.5) do
						crown = math.max(crown, row[c] or -math.huge)
					end
					if yr and yr2 and aEdge and crown > -math.huge and edge > cr + 3 then
						local meet = aEdge + K.meet * math.max(crown - aEdge, 0)
						curve[b] = { x0 = (cr + 0.5) * CX, y0 = yr, s0 = math.min((yr - yr2) / (3 * CX), 0),
							x1 = (edge + 0.5) * CX, y1 = meet, s1 = 0,
							w = math.clamp((aMax[b] - (armTopAll - K.armReach * height)) / (0.5 * K.armReach * height), 0, 1) }
					end
				end
			end
		end
		-- (averaged over the neighbouring slices: no steps from front to back)
		local soft: { [number]: Curve } = {}
		for b, c0 in pairs(curve) do
			local acc = { x0 = 0, y0 = 0, s0 = 0, x1 = 0, y1 = 0, s1 = 0 }
			local n = 0
			for dz = -K.zSmooth, K.zSmooth do
				local o = curve[b + dz]
				if o then
					for k in pairs(acc) do
						acc[k] += (o :: any)[k]
					end
					n += 1
				end
			end
			for k in pairs(acc) do
				acc[k] /= n
			end
			soft[b] = { x0 = acc.x0, y0 = acc.y0, s0 = acc.s0, x1 = acc.x1, y1 = acc.y1, s1 = acc.s1, w = c0.w }
		end
		-- the torso's new top from the trap down onto the delt's crown: one smooth curve (cubic) with the trap's own slope at
		-- its start and the arm's at its end; past the crown, just under the arm's top
		local sm = K.soft * height
		local function softMin(a: number, c: number): number
			return -sm * math.log(math.exp(-a / sm) + math.exp(-c / sm))
		end
		local function target(cv: Curve, x: number, z: number): number?
			if x <= cv.x1 then
				local L = cv.x1 - cv.x0
				local t = math.clamp((x - cv.x0) / L, 0, 1)
				local t2, t3 = t * t, t * t * t
				return (2 * t3 - 3 * t2 + 1) * cv.y0 + (t3 - 2 * t2 + t) * L * cv.s0 + (-2 * t3 + 3 * t2) * cv.y1
					+ (t3 - t2) * L * cv.s1
			end
			local armY = topOf(arm, side * x, z)
			return if armY then armY - K.under * height else nil
		end
		local function onto(pc: Piece, isArm: boolean): number
			local count = 0
			for id, q in pairs(pc.pos) do
				if isArm then
					-- (the arm: the crown above the meeting height rounds softly down to it; only ever down)
					local b = math.floor(q.Z / SZ)
					local cv = soft[b]
					local ax = math.abs(q.X)
					if cv and ax > cv.x1 - 0.05 * height then
						local top = topOf(pc, q.X, q.Z)
						if top and q.Y > top - 2 * band and q.Y < top + 0.01 * height then
							local dy = math.min(softMin(top, cv.y1) - top, 0)
							local fb = math.clamp((q.Y - (top - 2 * band)) / band, 0, 1)
							local w = (1 - firm) * cv.w * fb * fb * (3 - 2 * fb)
							if dy < 0 then
								pc.newY[id] = q.Y + dy * w
								count += 1
							end
						end
					end
				elseif q.X * side > 0 then
					local b = math.floor(q.Z / SZ)
					local cv = soft[b]
					local ax = math.abs(q.X)
					if cv and ax > cv.x0 then
						-- (the torso's own top right above this point: only its top skin moves, by how far that top is
						--  from the curve; a point not under its own top, a side or a fold, stays)
						local top = topOf(pc, q.X, q.Z)
						local goal = top and target(cv, ax, q.Z)
						if top and goal and q.Y > top - 2 * band and q.Y < top + 0.01 * height then
							-- (only ever down: where the torso is already under the line it keeps its place)
							local dy = math.min(goal - top, 0)
							local tin = math.clamp((ax - cv.x0) / (0.3 * (cv.x1 - cv.x0)), 0, 1)
							local fb = math.clamp((q.Y - (top - 2 * band)) / band, 0, 1)
							local w = (1 - firm) * cv.w * tin * tin * (3 - 2 * tin) * fb * fb * (3 - 2 * fb)
							if dy < 0 then
								pc.newY[id] = q.Y + dy * w
								count += 1
							end
						end
					end
				end
			end
			return count
		end
		perSide[side] = { soft = soft, run = function(): string
			local nc = 0
			for _ in pairs(soft) do
				nc += 1
			end
			return string.format("side %d: %d slices, torso %d, arm %d points", side, nc, onto(torso, false), onto(arm, true))
		end }
	end
	-- (EVEN: both sides get the same curves, averaged slice by slice; a slice found on one side only is copied to the other)
	local r, l = perSide[1], perSide[-1]
	if r and l then
		local keys: { [number]: boolean } = {}
		for b in pairs(r.soft) do
			keys[b] = true
		end
		for b in pairs(l.soft) do
			keys[b] = true
		end
		for b in pairs(keys) do
			local a, c = r.soft[b], l.soft[b]
			local m: Curve
			if a and c then
				m = { x0 = (a.x0 + c.x0) / 2, y0 = (a.y0 + c.y0) / 2, s0 = (a.s0 + c.s0) / 2, x1 = (a.x1 + c.x1) / 2,
					y1 = (a.y1 + c.y1) / 2, s1 = (a.s1 + c.s1) / 2, w = (a.w + c.w) / 2 }
			else
				m = (a or c) :: Curve
			end
			r.soft[b], l.soft[b] = m, table.clone(m)
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		if perSide[side] then
			table.insert(report, perSide[side].run())
		end
	end
	-- (then the moved points and the ring round them smoothed in height, Taubin, piece by piece; and written back, each
	--  piece kept inside its own box so the rebuilt part keeps its size and place)
	for name, pc in pairs(pieces) do
		local changed: { [number]: boolean } = {}
		if next(pc.newY) then
			local keyOf: { [number]: string } = {}
			local group: { [string]: { number } } = {}
			for id, q in pairs(pc.pos) do
				local k = string.format("%.4f,%.4f,%.4f", q.X, q.Y, q.Z)
				keyOf[id] = k
				group[k] = group[k] or {}
				table.insert(group[k], id)
			end
			local yOf: { [string]: number } = {}
			for k, list in pairs(group) do
				local id = list[1]
				yOf[k] = pc.newY[id] or pc.pos[id].Y
			end
			local zone: { [string]: boolean } = {}
			for id in pairs(pc.newY) do
				zone[keyOf[id]] = true
				for _, other in ipairs(pc.em:GetAdjacentVertices(id)) do
					zone[keyOf[other]] = true
				end
			end
			local near: { [string]: { string } } = {}
			for k in pairs(zone) do
				local set: { [string]: boolean } = {}
				for _, id in ipairs(group[k]) do
					for _, other in ipairs(pc.em:GetAdjacentVertices(id)) do
						if keyOf[other] ~= k then
							set[keyOf[other]] = true
						end
					end
				end
				local list = {}
				for k2 in pairs(set) do
					table.insert(list, k2)
				end
				near[k] = list
			end
			for round = 1, 2 * K.smooth do
				local step = (if round % 2 == 1 then 0.5 else -0.53) * (1 - firm)
				local nextY: { [string]: number } = {}
				for k in pairs(zone) do
					local sum, n = 0, 0
					for _, k2 in ipairs(near[k]) do
						sum += yOf[k2]
						n += 1
					end
					if n > 0 then
						nextY[k] = yOf[k] + (sum / n - yOf[k]) * step
					end
				end
				for k, y in pairs(nextY) do
					yOf[k] = y
				end
			end
			for k in pairs(zone) do
				for _, id in ipairs(group[k]) do
					local q = pc.pos[id]
					if math.abs(yOf[k] - q.Y) > 1e-5 then
						local loc = (pc.cf:PointToObjectSpace(Vector3.new(q.X, yOf[k], q.Z)) / pc.grow):Max(pc.boxLo):Min(pc.boxHi)
						pc.em:SetPosition(id, loc)
						changed[id] = true
					end
				end
			end
		end
		if next(changed) then
			local made = replacePiece(body, pc.part, pc.em, changed, pc.boxLo, pc.boxHi, pc.grow)
			if typeof(made) == "string" then
				table.insert(report, name .. " " .. made)
			end
		else
			pc.em:Destroy()
		end
	end
	return table.concat(report, " | ")
end

-- THE TRAP STOPS AT THE NECK (user 2026-12-23, the shirt's collar circled where it climbed the side of the head:
-- "lessen that area of the trap as well, it should be around the neck not around the head"). The trap stood 0.2-0.3
-- studs over the neck joint right beside the jaw. Everything of the UpperTorso above the neck joint is pressed softly
-- down under a line from `low` over the joint at the neck's edge (`neckOut`) straight to the delt's crown over the arm's
-- middle, so the trap runs into the shoulder on every build (a level line left the untrained square):
-- heights only, a smooth curve that keeps their order (nothing folds), the same on both sides. The line rises toward
-- the neck's middle (`neckUp`, x the class's width, hidden in the head): the neck stays tall enough for a turned head
-- and for a shirt's collar to be made on (at 0.20 and 0.35 the collar tore on the trained builds). A step instead of a
-- slope there left the two sides up to 0.14 uneven: the faces are long.
-- The delt's inner edge beside the collar goes down by the same curve (so it stays under the trap: on the big trained
-- body it came up through the collar), fading to nothing over the arm's middle: the round of the shoulder, the chest
-- and the back keep their shape. Not on the coaches' bodies (they keep the shapes approved for them).
MuscleBody.TrapLow = { enabled = true, low = 0.05, soft = 0.12, neckUp = 0.55, neckOut = 0.46, armIn = 0.62 }
MuscleBody.lowerTraps = function(body: Model, rest: { [string]: CFrame }, neck: Vector3, width: number): string
	local K = MuscleBody.TrapLow
	local arm = body:FindFirstChild("LeftUpperArm")
	if not K.enabled or arm == nil or not arm:IsA("BasePart") then
		return "off"
	end
	local crown = rest.LeftUpperArm.Position.Y + arm.Size.Y / 2 - neck.Y
	local middle = math.abs(rest.LeftUpperArm.Position.X - neck.X)
	local low, soft, inner, armIn = K.low * width, K.soft * width, K.neckOut * width, K.armIn * width
	local report = {}
	for _, name in ipairs({ "UpperTorso", "LeftUpperArm", "RightUpperArm" }) do
		local part = body:FindFirstChild(name)
		if part == nil or not part:IsA("MeshPart") or rest[name] == nil then
			continue
		end
		local ok, em = pcall(function()
			return AssetService:CreateEditableMeshAsync((part :: MeshPart).MeshContent)
		end)
		if not ok or not em then
			table.insert(report, name .. " no mesh")
			continue
		end
		local grow, cf = part.Size / part.MeshSize, rest[name]
		local boxLo, boxHi = Vector3.one * math.huge, -Vector3.one * math.huge
		local changed: { [number]: boolean } = {}
		local most = 0
		for _, id in ipairs(em:GetVertices()) do
			local q = em:GetPosition(id)
			boxLo, boxHi = boxLo:Min(q), boxHi:Max(q)
			local at = cf * (q * grow) - neck
			local out = math.abs(at.X)
			local from = low + (crown - low) * math.clamp((out - inner) / (middle - inner), 0, 1) - soft
				+ K.neckUp * width * math.max(1 - math.sqrt(at.X * at.X + at.Z * at.Z) / inner, 0)
			if at.Y > from then
				-- (the arm: only its inner edge, fading out to nothing over its middle)
				local t = if name == "UpperTorso" then 1 else math.clamp((middle - out) / (middle - armIn), 0, 1)
				local down = (at.Y - (from + soft * (1 - math.exp((from - at.Y) / soft)))) * t * t * (3 - 2 * t)
				if down > 1e-5 then
					em:SetPosition(id, cf:PointToObjectSpace(neck + at - Vector3.new(0, down, 0)) / grow)
					changed[id] = true
					most = math.max(most, down)
				end
			end
		end
		if next(changed) == nil then
			em:Destroy()
		else
			local made = replacePiece(body, part, em, changed, boxLo, boxHi, grow)
			table.insert(report, if typeof(made) == "string" then name .. " " .. made else string.format("%s down %.3f", name, most))
		end
	end
	return table.concat(report, " | ")
end

-- THE LOWER TORSO'S TOP TUCKED IN (user 2026-12-14: "the bottom back has skin literally pinching and creasing itself",
-- then "now your covering the bottom abb" when the shorts were raised over it): the top strip of the LowerTorso stood
-- out past the new stomach and back just above the shorts' waistband, a band of lumps all round the waist (proved by
-- hiding the part). Only that strip, from just under the waistband up, is pulled straight in towards the middle until
-- it is inside the UpperTorso's new surface there; the glutes, hips and everything under the shorts keep their shape.
-- (how far under the UpperTorso's skin the LowerTorso's top strip is tucked, x height. 0.012 until 2026-12-17: the idle
--  bends the waist a little, the strip rode out through the shorts' waistband, and the game draws that piece in the
--  skin's colour: a row of skin teeth on the band seen from above, user "the skinnier build butt its spikes")
MuscleBody.TuckLowerGap = 0.03
MuscleBody.tuckLowerTop = function(body: Model, rest: { [string]: CFrame }, points: { Vector3 }, cz: number,
	waistY: number, height: number): string
	local part = body:FindFirstChild("LowerTorso")
	if part == nil or not part:IsA("MeshPart") or rest.LowerTorso == nil then
		return "no LowerTorso"
	end
	-- the UpperTorso's surface radius round the middle, by angle and height (its new sleeves' points)
	local AB, YB = math.rad(4), 0.015 * height
	local surf: { [number]: number } = {}
	local lowY = math.huge
	for _, q in ipairs(points) do
		if q.Y < waistY + 0.12 * height then
			local key = math.floor(math.atan2(q.X, q.Z - cz) / AB) * 4096 + math.floor(q.Y / YB)
			local r = math.sqrt(q.X * q.X + (q.Z - cz) ^ 2)
			surf[key] = math.max(surf[key] or 0, r)
			lowY = math.min(lowY, q.Y)
		end
	end
	local function surfAt(phi: number, y: number): number?
		local pb, yb = math.floor(phi / AB), math.floor(y / YB)
		local best: number? = nil
		for dy = 0, 3 do -- (the nearest height that has points, looking up first; the smallest of the near angles)
			for _, yy in ipairs({ yb + dy, yb - dy }) do
				for dp = -1, 1 do
					local v = surf[(pb + dp) * 4096 + yy]
					if v then
						best = if best then math.min(best, v) else v
					end
				end
			end
			if best then
				return best
			end
		end
		return nil
	end
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = part.Size / part.MeshSize
	local cf = rest.LowerTorso
	local gap = MuscleBody.TuckLowerGap * height
	-- (down to well under the shorts' band: just under it the hips flared 0.17 studs past a thin waist and the band
	--  sloped out over them as a wide grey ring, user 2026-12-14 on the 59 kg body "the pants are thicker than the body")
	local yNone, yFull = waistY - 0.22 * height, waistY - 0.10 * height
	-- (the part's box before anything moves: kept, so the rebuilt part keeps its size and place)
	local boxLo, boxHi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, id in ipairs(em:GetVertices()) do
		local q = em:GetPosition(id)
		boxLo, boxHi = boxLo:Min(q), boxHi:Max(q)
	end
	local moved = 0
	local changed: { [number]: boolean } = {}
	for _, id in ipairs(em:GetVertices()) do
		local p = cf * (em:GetPosition(id) * grow)
		if p.Y > yNone and p.Y >= lowY then
			local t = math.clamp((p.Y - yNone) / (yFull - yNone), 0, 1)
			local w = t * t * (3 - 2 * t)
			local dx, dz = p.X, p.Z - cz
			local r = math.sqrt(dx * dx + dz * dz)
			local R = surfAt(math.atan2(dx, dz), p.Y)
			if R and r > 1e-4 and r > R - gap then
				local nr = r - w * (r - (R - gap))
				local f = nr / r
				em:SetPosition(id, cf:PointToObjectSpace(Vector3.new(dx * f, p.Y, cz + dz * f)) / grow)
				changed[id] = true
				moved += 1
			end
		end
	end
	-- THE GLUTES LEVEL WITH THE BACK (user 2026-12-14: "a part of the character hip where it just sticks out, kind of like
	-- a butt ... I dont want a bump ... make it as small as possible and unnoticeable"): measured from the side, the
	-- glutes stood 0.23 studs past the line of the lower back (0.87) and the back of the thigh (0.89). Every point of the
	-- LowerTorso behind that line is drawn back toward it, softly (never more than GluteRise past it), so the back runs
	-- almost straight from the waist down the thigh with only a slight rounded curve.
	-- (the line is the back right AT the waist, where the shorts' band sits: measured higher up, the glutes still rose
	--  past the band, user 2026-12-14 "I still see it sticking out")
	local backLine = -math.huge
	for _, q in ipairs(points) do
		if q.Y > waistY and q.Y < waistY + 0.08 * height then
			backLine = math.max(backLine, q.Z)
		end
	end
	local glutes = 0
	if backLine > -math.huge then
		local k = MuscleBody.GluteRise * height
		for _, id in ipairs(em:GetVertices()) do
			local p = cf * (em:GetPosition(id) * grow)
			if p.Z > backLine and p.Y < waistY then
				local z = backLine + k * (1 - math.exp(-(p.Z - backLine) / k))
				em:SetPosition(id, cf:PointToObjectSpace(Vector3.new(p.X, p.Y, z)) / grow)
				changed[id] = true
				moved += 1
				glutes += 1
			end
		end
	end
	if moved == 0 then
		em:Destroy()
		return "nothing to tuck"
	end
	local made = replacePiece(body, part, em, changed, boxLo, boxHi, grow)
	if typeof(made) == "string" then
		return made
	end
	return string.format("tucked %d points (%d glute); size %s -> %s", moved, glutes, tostring(part.Size), tostring((made :: MeshPart).Size))
end

-- THE HIPS' BOTTOM INTO THE THIGHS (user 2026-12-15: "the legs are unproportional with the hips ... the hips are round
-- and the legs are boxy. The butt area of the hips also leave a sharp point"): the LowerTorso's bottom was cut off
-- square, a box whose corners and edge stood out past the thighs at the sides and behind as a shelf (proved by hiding
-- the part). Below the hip joint every point of it outside the thigh under it is drawn in to just inside that thigh's
-- own surface, so the hips and glutes curve down into the thighs; fading in from TuckHipsBottom.above over the hip
-- joint to all of it by .full under it. Points between the legs (the crotch) keep their place.
-- (measured on 120 kg: the hips stood 1.40 out at the sides over a 1.22 thigh just ABOVE the hip joint, and the glutes
--  0.84 behind over a 0.52 thigh, dropping off in 0.2 studs: the shelf. So it fades in from well above the joint, and
--  only at the sides and back: the front of the hips is the lower belly)
MuscleBody.TuckHipsBottom = { above = 0.25, full = 0.12, inside = 0.004, lookDown = 0.08 } -- (x height)
MuscleBody.tuckLowerBottom = function(body: Model, rest: { [string]: CFrame }, hipY: number, height: number): string
	local part = body:FindFirstChild("LowerTorso")
	if part == nil or not part:IsA("MeshPart") or rest.LowerTorso == nil then
		return "no LowerTorso"
	end
	local K = MuscleBody.TuckHipsBottom
	local YB, AB = 0.015 * height, math.rad(6)
	-- each thigh's surface round its own middle, by height band and angle
	local mids: { [string]: { [number]: Vector2 } } = {}
	local radii: { [string]: { [number]: number } } = {}
	for _, side in ipairs({ "Left", "Right" }) do
		local leg = body:FindFirstChild(side .. "UpperLeg")
		local legCf = rest[side .. "UpperLeg"]
		if leg == nil or not leg:IsA("MeshPart") or legCf == nil then
			return "no " .. side .. "UpperLeg"
		end
		local lem = AssetService:CreateEditableMeshAsync(leg.MeshContent)
		local lgrow = leg.Size / leg.MeshSize
		local list: { Vector3 } = {}
		local lo: { [number]: Vector2 }, hi: { [number]: Vector2 } = {}, {}
		for _, id in ipairs(lem:GetVertices()) do
			local p = legCf * (lem:GetPosition(id) * lgrow)
			table.insert(list, p)
			local b = math.floor(p.Y / YB)
			local q = Vector2.new(p.X, p.Z)
			lo[b] = if lo[b] then lo[b]:Min(q) else q
			hi[b] = if hi[b] then hi[b]:Max(q) else q
		end
		lem:Destroy()
		local mid: { [number]: Vector2 } = {}
		for b, v in pairs(lo) do
			mid[b] = (v + hi[b]) / 2
		end
		local r: { [number]: number } = {}
		for _, p in ipairs(list) do
			local b = math.floor(p.Y / YB)
			local m = mid[b]
			local dx, dz = p.X - m.X, p.Z - m.Y
			local k = math.floor(math.atan2(dz, dx) / AB) * 4096 + b
			r[k] = math.max(r[k] or 0, math.sqrt(dx * dx + dz * dz))
		end
		mids[side], radii[side] = mid, r
	end
	local function middleAt(side: string, y: number): (Vector2?, number?)
		local b = math.floor(y / YB)
		for db = 0, 4 do
			for _, bb in ipairs({ b - db, b + db }) do
				local m = mids[side][bb]
				if m then
					return m, bb
				end
			end
		end
		return nil, nil
	end
	local function radiusAt(side: string, b: number, a: number): number?
		-- (the average over 30 degrees: read slice by slice the thigh's muscle bumps made the tucked edge jagged)
		local k0 = math.floor(a / AB)
		local sum, n = 0, 0
		for dk = -2, 2 do
			local v = radii[side][(k0 + dk) * 4096 + b]
			if v then
				sum += v
				n += 1
			end
		end
		return if n > 0 then sum / n else nil
	end
	local leftX = 0
	for _, m in pairs(mids.Left) do
		leftX = m.X
		break
	end
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = part.Size / part.MeshSize
	local cf = rest.LowerTorso
	local boxLo, boxHi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, id in ipairs(em:GetVertices()) do
		local q = em:GetPosition(id)
		boxLo, boxHi = boxLo:Min(q), boxHi:Max(q)
	end
	local yTop = hipY + K.above * height
	local moved = 0
	local changed: { [number]: boolean } = {}
	for _, id in ipairs(em:GetVertices()) do
		local p = cf * (em:GetPosition(id) * grow)
		if p.Y < yTop then
			local tw = math.clamp((yTop - p.Y) / ((K.above + K.full) * height), 0, 1)
			local w = tw * tw * (3 - 2 * tw)
			local side = if (p.X > 0) == (leftX > 0) then "Left" else "Right"
			local m, b = middleAt(side, p.Y)
			if m and b then
				local dx, dz = p.X - m.X, p.Z - m.Y
				local r = math.sqrt(dx * dx + dz * dz)
				-- (kept, fading softly so neighbours never move by very different amounts: the side facing the other leg
				--  (between the legs) and the front (the lower belly; front is -Z here, as in tuckLowerTop); a hard cut
				--  creased the glutes' bottom edge, Studio 2026-12-16)
				local toMiddle = -dx * math.sign(m.X) / math.max(r, 1e-4)
				local toFront = -dz / math.max(r, 1e-4)
				local function fade(x: number, a0: number, a1: number): number
					local t = math.clamp((x - a0) / (a1 - a0), 0, 1)
					return t * t * (3 - 2 * t)
				end
				w *= (1 - fade(toMiddle, 0.55, 0.85)) * (1 - fade(toFront, 0.45, 0.8))
				local midward = w <= 1e-3
				-- (the thigh measured a little LOWER, where it shows: at the shelf's own height the thigh's top, hidden up
				--  inside the hips, is as wide as the hips and the shelf was left standing, Studio 2026-12-16)
				local a = math.atan2(dz, dx)
				local R = radiusAt(side, b, a)
				local below = math.floor(K.lookDown * height / YB + 0.5)
				for bb = b - below, b - 1 do
					local Rb = radiusAt(side, bb, a)
					local mb = mids[side][bb]
					if Rb and mb then
						-- (that lower ring's surface, seen from this ring's middle)
						local ex, ez = mb.X - m.X, mb.Y - m.Y
						local along = (dx * ex + dz * ez) / math.max(r, 1e-4)
						R = math.min(R or math.huge, Rb + along)
					end
				end
				if not midward and R and r > 1e-4 then
					local target = R - K.inside * height
					if r > target then
						local f = (r - w * (r - target)) / r
						em:SetPosition(id, cf:PointToObjectSpace(Vector3.new(m.X + dx * f, p.Y, m.Y + dz * f)) / grow)
						changed[id] = true
						moved += 1
					end
				end
			end
		end
	end
	if moved == 0 then
		em:Destroy()
		return "hips: nothing to tuck"
	end
	local made = replacePiece(body, part :: MeshPart, em, changed, boxLo, boxHi, grow)
	if typeof(made) == "string" then
		return "hips: " .. made
	end
	return string.format("hips: tucked %d points into the thighs (hip joint %.2f, hips piece bottom %.2f, height %.2f)", moved,
		hipY, (cf * (boxLo * grow)).Y, height)
end

-- THE THIGHS (MuscleBody.Thigh): see the settings. Runs on a finished body's two UpperLeg pieces.
MuscleBody.shapeThigh = function(body: Model, rest: { [string]: CFrame }, side: string, height: number,
	definition: number): string
	local K = MuscleBody.Thigh
	local name = side .. "UpperLeg"
	local part = body:FindFirstChild(name)
	local cf = rest[name]
	if not K.enabled or part == nil or not part:IsA("MeshPart") or cf == nil then
		return "no " .. name
	end
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = part.Size / part.MeshSize
	local ids = em:GetVertices()
	local at: { [number]: Vector3 } = {}
	for _, id in ipairs(ids) do
		at[id] = cf * (em:GetPosition(id) * grow)
	end
	local pieces, main, pieceOf = meshPieces(em, ids, at)
	local facesOf: { [number]: { { number } } } = {}
	local faceIdsOf: { [number]: { number } } = {}
	for _, f in ipairs(em:GetFaces()) do
		local vs = em:GetFaceVertices(f)
		local owner = pieceOf[vs[1]]
		facesOf[owner] = facesOf[owner] or {}
		faceIdsOf[owner] = faceIdsOf[owner] or {}
		table.insert(facesOf[owner], vs)
		table.insert(faceIdsOf[owner], f)
	end
	-- the bone line: the middle of the lowest slice (the knee) to the middle of the highest (the hip)
	local yLo, yHi = math.huge, -math.huge
	for _, id in ipairs(pieces[main]) do
		yLo, yHi = math.min(yLo, at[id].Y), math.max(yHi, at[id].Y)
	end
	local function sliceMid(y: number): Vector3
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, id in ipairs(pieces[main]) do
			local p = at[id]
			if math.abs(p.Y - y) < 0.03 * height then
				x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
			end
		end
		return Vector3.new((x0 + x1) / 2, y, (z0 + z1) / 2)
	end
	local A = sliceMid(yLo + 0.04 * (yHi - yLo))
	local B = sliceMid(yLo + 0.96 * (yHi - yLo))
	local out = if side == "Left" then -1 else 1
	local Yl = (B - A).Unit
	local Zl = (Vector3.xAxis * out - Yl * Yl:Dot(Vector3.xAxis * out)).Unit -- (the outside)
	local Xl = (Vector3.zAxis - Yl * Yl:Dot(Vector3.zAxis) - Zl * Zl:Dot(Vector3.zAxis)).Unit -- (the back)
	local mirrored = Xl:Cross(Yl):Dot(Zl) < 0
	local function toLocal(p: Vector3): Vector3
		local d = p - A
		return Vector3.new(d:Dot(Xl), d:Dot(Yl), d:Dot(Zl))
	end
	local function toRest(q: Vector3): Vector3
		return A + Xl * q.X + Yl * q.Y + Zl * q.Z
	end
	local function dirToRest(n: Vector3): Vector3
		return Xl * n.X + Yl * n.Y + Zl * n.Z
	end
	-- the loose pieces fold into a point inside the thigh, their triangles dropped
	local drop: { [number]: boolean } = {}
	local moved: { [number]: Vector3 } = {}
	for _, id in ipairs(ids) do
		moved[id] = toLocal(at[id])
	end
	local folded = 0
	for i, list in ipairs(pieces) do
		if i ~= main then
			local mid = Vector3.zero
			for _, id in ipairs(list) do
				mid += moved[id]
			end
			mid /= #list
			local inside = Vector3.new(mid.X * 0.3, mid.Y, mid.Z * 0.3)
			for _, id in ipairs(list) do
				moved[id] = inside
			end
			for _, f in ipairs(faceIdsOf[i] or {}) do
				drop[f] = true
			end
			folded += 1
		end
	end
	local base = table.clone(moved)
	local ly0, ly1 = math.huge, -math.huge
	for _, id in ipairs(pieces[main]) do
		ly0, ly1 = math.min(ly0, moved[id].Y), math.max(ly1, moved[id].Y)
	end
	local sleeve = buildBack(facesOf[main] or {}, pieces[main], moved, ly0, ly1, height, definition, 0, nil, nil, K, base)
	if sleeve == nil then
		em:Destroy()
		return "no sleeve"
	end
	-- the shell back into the part, then a copy with the sleeve added (a mesh read from a part is fixed-size)
	local copy = AssetService:CreateEditableMesh()
	local idOf: { [number]: number } = {}
	for _, id in ipairs(ids) do
		idOf[id] = copy:AddVertex(cf:PointToObjectSpace(toRest(moved[id])) / grow)
	end
	local shellN = sleeve.shellNormals or {}
	for _, f in ipairs(em:GetFaces()) do
		if not drop[f] then
			local vs = em:GetFaceVertices(f)
			local nf = copy:AddTriangle(idOf[vs[1]], idOf[vs[2]], idOf[vs[3]])
			local from, to = em:GetFaceNormals(f), copy:GetFaceNormals(nf)
			for c = 1, 3 do
				if from[c] and to[c] then
					local n = shellN[vs[c]]
					if n then
						copy:SetNormal(to[c], (cf:VectorToObjectSpace(dirToRest(n)) * grow).Unit)
					else
						copy:SetNormal(to[c], em:GetNormal(from[c]))
					end
				end
			end
		end
	end
	em:Destroy()
	local newIds = table.create(#sleeve.points)
	for k, q in ipairs(sleeve.points) do
		newIds[k] = copy:AddVertex(cf:PointToObjectSpace(toRest(q)) / grow)
	end
	for _, tri in ipairs(sleeve.tris) do
		local a, b, c = tri[1], tri[2], tri[3]
		if mirrored then
			b, c = c, b
		end
		local f = copy:AddTriangle(newIds[a], newIds[b], newIds[c])
		for _, uv in ipairs(copy:GetFaceUVs(f)) do
			copy:SetUV(uv, Vector2.new(0.5, 0.5))
		end
		local nids = copy:GetFaceNormals(f)
		local corner = { a, b, c }
		for k = 1, 3 do
			if nids[k] then
				copy:SetNormal(nids[k], (cf:VectorToObjectSpace(dirToRest(sleeve.normals[corner[k]])) * grow).Unit)
			end
		end
	end
	local uvIds = copy:GetUVs()
	copy:BatchSetValues(uvIds, table.create(#uvIds, Vector2.new(0.5, 0.5)))
	local result, content = makeContent(copy)
	copy:Destroy()
	if result ~= Enum.CreateContentResult.Success then
		return "content failed"
	end
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok or not mp then
		return "meshpart failed"
	end
	local made = mp :: MeshPart
	made.Name = part.Name
	made.Anchored = part.Anchored
	made.CanCollide = false
	made.Material = part.Material
	made.Color = part.Color
	made.Size = made.Size * grow
	made.CFrame = part.CFrame
	made.Parent = body
	part:Destroy()
	return string.format("%s: %d pieces folded, sleeve %d points", name, folded, #sleeve.points)
end

local function buildCoach(name: string, spec: CoachBodyConfig.Spec, first: boolean?): Templates?
	local lv = spec.levels
	local base = MuscleBody.templatesFor(lv.X, lv.Y, lv.Z, spec.classKg, nil, spec.fat, true, first)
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

-- `first`: not held up by the players' own (ClothesConfig.FirstAttribute).
function MuscleBody.coachTemplates(name: string, first: boolean?): Templates?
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
	local ok, result = pcall(buildCoach, name, spec, first)
	coachBuilding[name] = nil
	if not ok or result == nil then
		warn("[MuscleBody] no body for " .. name .. ": " .. tostring(result))
		return nil
	end
	coachCache[name] = result
	return result
end

return MuscleBody
