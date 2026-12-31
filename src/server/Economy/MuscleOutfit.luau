--!strict
--[[
	MuscleOutfit
	Server / Economy

	WHOLE OUTFITS MADE IN BLENDER FOR ONE MUSCLE BODY (2026-12-21; first: the referees' suits, user 2026-12-19 "all NPCs
	... real clothes for their job (referees need suits, etc.)"). The outfit is fitted in Blender on the very body the game
	builds (art/scripts/build_referee_suit_01.py), written as data (art/scripts/export_outfit_data.py, format OUT1, in the
	MuscleOutfitData folder next to this script) and built here into ONE bendable piece (MuscleGear.build) whose points
	follow the body's parts. The same way the muscle body itself comes into the game: no uploaded model is needed.

	The outfit covers the body, so every body part it hides is made invisible: nothing can come through the cloth, and
	only the head, the hands and the outfit are drawn.

	PERFORMANCE: an outfit is built once per server and copied, one mesh a figure (the referee's: 14,692 triangles, instead
	of 15 body meshes of 22,249). The staff body it hangs on (staffBody) is built once too and kept for good, so players'
	bodies passing through MuscleBody's cache can never push it out.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleOutfit = {}

local DATA_FOLDER = "MuscleOutfitData"
local SCALE = 2000 -- the points' steps per stud (export_outfit_data.py)

export type Colours = { [string]: Color3 }
type Data = { piece: MuscleGear.Piece, joints: { string }, colours: Colours }

local decoded: { [string]: Data | false } = {}
local decoding: { [string]: boolean } = {}
type Built = { part: MeshPart, centre: Vector3 }
local built: { [string]: Built } = {}
local buildingPiece: { [string]: boolean } = {}

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC: { [number]: number } = {}
for i = 1, 64 do
	DEC[string.byte(B64, i)] = i - 1
end

local function decode64(s: string): buffer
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
	end
	return out
end

local function dataFolder(name: string): Instance?
	local all = script.Parent:FindFirstChild(DATA_FOLDER)
	return if all then all:FindFirstChild(name) else nil
end

-- Whether the outfit's data is in the game.
function MuscleOutfit.has(name: string): boolean
	return dataFolder(name) ~= nil and decoded[name] ~= false
end

local function read(name: string): Data
	local folder = dataFolder(name)
	assert(folder, "no data")
	local chunks = folder:GetChildren()
	table.sort(chunks, function(a, b)
		return a.Name < b.Name
	end)
	local texts = {}
	for _, chunk in ipairs(chunks) do
		if chunk:IsA("StringValue") then
			table.insert(texts, chunk.Value)
		end
	end
	local buf = decode64(table.concat(texts))
	assert(buffer.readstring(buf, 0, 4) == "OUT1", "not OUT1 data")
	local p = 4
	local function text(): string
		local len = buffer.readu8(buf, p)
		local s = buffer.readstring(buf, p + 1, len)
		p += 1 + len
		return s
	end
	local joints: { string } = {}
	p += 1
	for i = 1, buffer.readu8(buf, p - 1) do
		joints[i] = text()
	end
	local names: { string } = {}
	local colours: Colours = {}
	p += 1
	for i = 1, buffer.readu8(buf, p - 1) do
		names[i] = text()
		colours[names[i]] = Color3.fromRGB(buffer.readu8(buf, p), buffer.readu8(buf, p + 1), buffer.readu8(buf, p + 2))
		p += 3
	end
	local nv, nt = buffer.readu32(buf, p), buffer.readu32(buf, p + 4)
	p += 8
	local points = table.create(nv * 3, 0)
	local follow: { { number } } = table.create(nv)
	for i = 1, nv do
		for k = 0, 2 do
			points[(i - 1) * 3 + 1 + k] = buffer.readi16(buf, p + k * 2) / SCALE
		end
		local count = buffer.readu8(buf, p + 6)
		p += 7
		local row = {}
		for _ = 1, count do
			table.insert(row, buffer.readu8(buf, p))
			table.insert(row, buffer.readu8(buf, p + 1) / 255)
			p += 2
		end
		follow[i] = row
	end
	local faces = table.create(nt * 4, 0)
	for f = 0, nt - 1 do
		for k = 0, 2 do
			faces[f * 4 + 1 + k] = buffer.readu16(buf, p + k * 2)
		end
		faces[f * 4 + 4] = buffer.readu8(buf, p + 6)
		p += 7
	end
	assert(p == buffer.len(buf), "outfit data size mismatch")
	return { piece = { points = points, faces = faces, colours = names, follow = follow }, joints = joints, colours = colours }
end

local function getData(name: string): Data?
	while decoding[name] do
		task.wait(0.05)
	end
	local have = decoded[name]
	if have ~= nil then
		return have or nil
	end
	decoding[name] = true
	local ok, result = pcall(read, name)
	decoding[name] = nil
	if not ok then
		warn("[MuscleOutfit] could not read " .. name .. ": " .. tostring(result))
		decoded[name] = false
		return nil
	end
	decoded[name] = result
	return result
end

-- The outfit as one piece in its own colours, some of them changed by `changed` (by garment name), built once each.
local function pieceOf(name: string, rest: { [string]: CFrame }, changed: Colours?): (MeshPart?, Vector3, { string })
	local data = getData(name)
	if data == nil then
		return nil, Vector3.zero, {}
	end
	local key = name
	if changed then
		local names = {}
		for item, colour in pairs(changed) do
			table.insert(names, item .. colour:ToHex())
		end
		table.sort(names)
		key ..= "|" .. table.concat(names)
	end
	while buildingPiece[key] do
		task.wait(0.05)
	end
	local have = built[key]
	if have == nil then
		buildingPiece[key] = true
		local palette = table.clone(data.colours)
		for item, colour in pairs(changed or {}) do
			palette[item] = colour
		end
		local ok, part, centre = pcall(MuscleGear.build, data.piece, palette, data.joints,
			MuscleGear.bindPlaces(data.joints, rest))
		buildingPiece[key] = nil
		if not ok or part == nil then
			warn("[MuscleOutfit] " .. key .. " not built: " .. tostring(part))
			return nil, Vector3.zero, {}
		end
		have = { part = part :: MeshPart, centre = centre }
		built[key] = have
	end
	local entry = have :: Built
	return entry.part:Clone(), entry.centre, data.joints
end

--[[
	Puts the outfit `name` on `figure`, a muscle body whose rest places are `rest`, in a folder named `folderName`
	(replacing one already there), and hides the body parts in `hide`. Returns whether it is on. Yields the first time.
]]
function MuscleOutfit.wear(figure: Model, name: string, rest: { [string]: CFrame }, folderName: string, hide: { string },
	changed: Colours?): boolean
	local part, centre, joints = pieceOf(name, rest, changed)
	if part == nil then
		return false
	end
	part.Name = name .. "Outfit"
	part:SetAttribute(ClothesConfig.WholeOutfitAttribute, true)
	if not MuscleGear.attach(figure, part, centre, rest, "LowerTorso", joints) then
		part:Destroy()
		return false
	end
	local old = figure:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	part.Parent = folder
	folder.Parent = figure
	for _, partName in ipairs(hide) do
		local bodyPart = figure:FindFirstChild(partName)
		if bodyPart and bodyPart:IsA("BasePart") then
			bodyPart.Transparency = 1
			bodyPart.CastShadow = false
		end
	end
	-- (every screen looks whether it has got them, like everybody else: client MuscleWearGate. Until 2026-12-31 nobody looked at
	--  the judges, and a phone that had not got their suits showed heads and hands over their chairs)
	CollectionService:AddTag(figure, ClothesConfig.FigureTag)
	return true
end

-- Builds the outfit's piece ahead of the first figure that wears it (yields).
function MuscleOutfit.warm(name: string, rest: { [string]: CFrame })
	local part = pieceOf(name, rest)
	if part then
		part:Destroy()
	end
end

-- ---------------------------------------------------------------- the staff's body

local staff: { [string]: MuscleBody.Templates } = {}
local staffBuilding: { [string]: boolean } = {}

--[[
	The body of a weight class and one training level (all three lifts), like MuscleBody.templatesFor, but a copy of its
	own that is kept for good (see PERFORMANCE above). Nil when it cannot be made.
]]
function MuscleOutfit.staffBody(classKg: number, level: number): MuscleBody.Templates?
	local key = string.format("%d_%.2f", classKg, level)
	while staffBuilding[key] do
		task.wait(0.05)
	end
	if staff[key] then
		return staff[key]
	end
	staffBuilding[key] = true
	local ok, made = pcall(MuscleBody.templatesFor, level, level, level, classKg)
	if ok and made then
		local own = table.clone(made)
		own.body = made.body:Clone()
		own.body.Name = "StaffBody_" .. key
		own.body.Parent = made.body.Parent
		own.shapes = {}
		local folder = own.body:FindFirstChild("HandShapes")
		for name, shape in pairs(made.shapes) do
			local part = folder and folder:FindFirstChild(name)
			if part and part:IsA("MeshPart") then
				own.shapes[name] = { part = part, offset = shape.offset, hole = shape.hole }
			end
		end
		staff[key] = own
	end
	staffBuilding[key] = nil
	return staff[key]
end

return MuscleOutfit
