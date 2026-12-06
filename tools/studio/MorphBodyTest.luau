--[[
	MorphBodyTest (TEMPORARY TEST, tools/studio: not synced by Rojo, not game code). 2026-12-05.

	Proves the "one body, many sliders" idea before any pipeline work: the SERVER blends two body shapes that share
	the same points (Big and buff -> Champion, a reduced copy of the generated bodies) in an EditableMesh, turns each
	result into finished DataModel content (AssetService:CreateDataModelContentAsync), makes a MeshPart from it
	(AssetService:CreateMeshPartAsync) and parents it to Workspace.MorphTest, so the client should see it like any
	mesh. Then it times the same work on full-size meshes and checks how many finished bodies the server can hold.

	Run ONLY during a Play test (Server side), after the MorphTestData StringValue (base64) exists: ServerScriptService.Server.MorphTestData
	(a temporary Rojo-synced src/server/MorphTestData.txt) or ServerStorage.MorphTestData.
	It creates Workspace.MorphTest only; nothing is saved (Play-test changes are thrown away on Stop).
	Prints "[MorphTest] ..." lines; ends with "[MorphTest] DONE" or "[MorphTest] FAILED: <why>".
]]

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")

local function log(...)
	print("[MorphTest]", ...)
end

-- base64 -> buffer
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC = {}
for i = 1, 64 do
	DEC[string.byte(B64, i)] = i - 1
end
local function decode(s: string): buffer
	s = s:gsub("[^%w%+/=]", "")
	local pad = select(2, s:gsub("=", ""))
	local n = #s // 4 * 3 - pad
	local out = buffer.create(n)
	local o = 0
	for i = 1, #s, 4 do
		local a, b, c, d = DEC[s:byte(i)] or 0, DEC[s:byte(i + 1)] or 0, DEC[s:byte(i + 2)] or 0, DEC[s:byte(i + 3)] or 0
		local v = a * 262144 + b * 4096 + c * 64 + d
		for k = 2, 0, -1 do
			if o < n then
				buffer.writeu8(out, o, bit32.band(bit32.rshift(v, 8 * k), 255))
				o += 1
			end
		end
	end
	return out
end

local function result(ok: boolean, why: string?)
	if ok then
		log("DONE")
	else
		log("FAILED: " .. tostring(why))
	end
end

-- the data comes in as a TEMPORARY Rojo-synced file src/server/MorphTestData.txt (deleted after the test)
local data = game:GetService("ServerScriptService"):FindFirstChild("Server")
data = data and data:FindFirstChild("MorphTestData") or ServerStorage:FindFirstChild("MorphTestData")
if not (data and data:IsA("StringValue")) then
	return result(false, "MorphTestData missing")
end
if workspace:FindFirstChild("MorphTest") then
	return result(false, "Workspace.MorphTest already exists (stop and restart the Play test)")
end

local buf = decode(data.Value)
local nv, nt = buffer.readu16(buf, 0), buffer.readu16(buf, 2)
local function readShape(offset: number): { Vector3 }
	local P = table.create(nv)
	for i = 0, nv - 1 do
		local o = offset + i * 6
		P[i + 1] = Vector3.new(buffer.readi16(buf, o), buffer.readi16(buf, o + 2), buffer.readi16(buf, o + 4)) / 1000
	end
	return P
end
local A = readShape(4)
local B = readShape(4 + nv * 6)
local triOff = 4 + nv * 12
log(("data: %d points, %d triangles"):format(nv, nt))

local folder = Instance.new("Folder")
folder.Name = "MorphTest"
folder.Parent = workspace

-- one EditableMesh, topology made once; only positions change per body
local okMesh, em = pcall(function()
	return AssetService:CreateEditableMesh()
end)
if not okMesh then
	return result(false, "CreateEditableMesh: " .. tostring(em))
end
local ids = table.create(nv)
for i = 1, nv do
	ids[i] = em:AddVertex(A[i])
end
for t = 0, nt - 1 do
	local o = triOff + t * 6
	em:AddTriangle(ids[buffer.readu16(buf, o) + 1], ids[buffer.readu16(buf, o + 2) + 1], ids[buffer.readu16(buf, o + 4) + 1])
end

local function bodyAt(w: number, x: number): (MeshPart?, string?)
	local t0 = os.clock()
	for i = 1, nv do
		em:SetPosition(ids[i], A[i]:Lerp(B[i], w))
	end
	local t1 = os.clock()
	local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if res ~= Enum.CreateContentResult.Success then
		return nil, "CreateDataModelContentAsync: " .. tostring(res)
	end
	local t2 = os.clock()
	local ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok then
		return nil, "CreateMeshPartAsync: " .. tostring(part)
	end
	local t3 = os.clock()
	part.Name = ("Body_w%.2f"):format(w)
	part.Anchored = true
	part.CanCollide = false
	part.Color = Color3.fromRGB(234, 184, 146)
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(x, 3.2, 40)
	part.Parent = folder
	log(("body w=%.2f: blend %.1f ms, finish %.1f ms, mesh part %.1f ms, size %s"):format(
		w, (t1 - t0) * 1000, (t2 - t1) * 1000, (t3 - t2) * 1000, tostring(part.Size)))
	return part
end

local memBefore = Stats:GetTotalMemoryUsageMb()
for k, w in ipairs({ 0, 0.5, 1 }) do
	local part, err = bodyAt(w, (k - 2) * 6)
	if not part then
		return result(false, err)
	end
	task.wait()
end

-- full-size timing: a 4,000 and a 20,000 point mesh (the real bodies are ~3,900 points)
for _, n in ipairs({ 4000, 20000 }) do
	local g = AssetService:CreateEditableMesh()
	local side = math.ceil(math.sqrt(n))
	local gid = {}
	for i = 0, side * side - 1 do
		gid[i] = g:AddVertex(Vector3.new(i % side, 0, i // side) * 0.05)
	end
	for r = 0, side - 2 do
		for c = 0, side - 2 do
			local a, b, d, e = gid[r * side + c], gid[r * side + c + 1], gid[(r + 1) * side + c], gid[(r + 1) * side + c + 1]
			g:AddTriangle(a, d, b)
			g:AddTriangle(b, d, e)
		end
	end
	local t0 = os.clock()
	for i = 0, side * side - 1 do
		g:SetPosition(gid[i], Vector3.new(i % side, math.sin(i) * 0.1, i // side) * 0.05)
	end
	local t1 = os.clock()
	local res = AssetService:CreateDataModelContentAsync(Content.fromObject(g))
	local t2 = os.clock()
	log(("full-size %d points: blend %.1f ms, finish %.1f ms (%s)"):format(side * side, (t1 - t0) * 1000, (t2 - t1) * 1000, tostring(res)))
	g:Destroy()
	task.wait()
end

-- how many finished bodies can the server hold? (a full server: ~30 players x up to 15 body pieces)
local held, failedAt = 0, nil
for i = 1, 120 do
	for k = 1, nv do
		em:SetPosition(ids[k], A[k]:Lerp(B[k], (i % 10) / 10))
	end
	local res = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if res ~= Enum.CreateContentResult.Success then
		failedAt = tostring(res)
		break
	end
	held += 1
	if i % 20 == 0 then
		task.wait()
	end
end
log(("finished contents held: %d of 120 tried%s"):format(held, failedAt and (" (stopped: " .. failedAt .. ")") or ""))
log(("server memory %.0f MB -> %.0f MB"):format(memBefore, Stats:GetTotalMemoryUsageMb()))
em:Destroy()
result(true)
