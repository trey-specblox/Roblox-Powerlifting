--[[
	MuscleBodyLiveTest (TEMPORARY TEST, tools/studio: not synced by Rojo, not game code). 2026-12-05.

	LIVE GROWTH (user 2026-12-05: "Live growth"): proves the approved muscle body can be built inside Roblox from its
	key shapes (art/scripts/export_body_morph.py) for any stats. It blends the key shapes, builds every body part as an
	EditableMesh with the body's own shading directions, turns each one into a MeshPart and lays three bodies side by
	side (plain, half, max) high above the map in Workspace.MuscleBodyTest, with timings.

	Data: the packed file as base64 in StringValues ServerScriptService.Server.MuscleBodyTestData.c00, c01, ... (a
	TEMPORARY Rojo folder src/server/MuscleBodyTestData, deleted after the test).
	Run ONLY in a Play test on the Server. Creates Workspace.MuscleBodyTest only; nothing is saved.
	Prints "[MuscleLive] ..." and ends with "[MuscleLive] DONE" or "[MuscleLive] FAILED: <why>".
]]

local AssetService = game:GetService("AssetService")

local function log(...)
	print("[MuscleLive]", ...)
end
local function fail(why: string)
	log("FAILED: " .. why)
	return "FAILED: " .. why
end

local folder = game:GetService("ServerScriptService"):FindFirstChild("Server")
folder = folder and folder:FindFirstChild("MuscleBodyTestData")
if not folder then
	return fail("MuscleBodyTestData missing")
end
if workspace:FindFirstChild("MuscleBodyTest") then
	return fail("Workspace.MuscleBodyTest already exists (restart the Play test)")
end

-- base64 -> buffer
local chunks = folder:GetChildren()
table.sort(chunks, function(a, b)
	return a.Name < b.Name
end)
local parts = {}
for _, c in ipairs(chunks) do
	table.insert(parts, (c :: StringValue).Value)
end
local s = table.concat(parts)
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DEC = {}
for i = 1, 64 do
	DEC[string.byte(B64, i)] = i - 1
end
local pad = (s:sub(-2) == "==") and 2 or ((s:sub(-1) == "=") and 1 or 0)
local n = #s // 4 * 3 - pad
local buf = buffer.create(n)
local o = 0
for i = 1, #s, 4 do
	local a, b, c, d = s:byte(i, i + 3)
	local v = (DEC[a] or 0) * 262144 + (DEC[b] or 0) * 4096 + (DEC[c] or 0) * 64 + (DEC[d] or 0)
	for k = 2, 0, -1 do
		if o < n then
			buffer.writeu8(buf, o, bit32.band(bit32.rshift(v, 8 * k), 255))
			o += 1
		end
	end
	if i % 400000 == 1 then
		task.wait()
	end
end
if buffer.readstring(buf, 0, 4) ~= "MBD1" then
	return fail("bad data header")
end

local nParts, nKeys = buffer.readu16(buf, 4), buffer.readu16(buf, 6)
local keys = {}
local p = 8
for k = 1, nKeys do
	keys[k] = { buffer.readu8(buf, p) / 100, buffer.readu8(buf, p + 1) / 100, buffer.readu8(buf, p + 2) / 100 }
	p += 3
end
type Part = { name: string, nv: number, nt: number, origin: Vector3, triOff: number, keyOff: { number } }
local PARTS: { Part } = {}
for _ = 1, nParts do
	local len = buffer.readu8(buf, p)
	local name = buffer.readstring(buf, p + 1, len)
	p += 1 + len
	local nv, nt = buffer.readu32(buf, p), buffer.readu32(buf, p + 4)
	local origin = Vector3.new(buffer.readf32(buf, p + 8), buffer.readf32(buf, p + 12), buffer.readf32(buf, p + 16))
	p += 20
	local triOff = p
	p += nt * 6
	local keyOff = {}
	for k = 1, nKeys do
		keyOff[k] = p
		p += nv * 9
	end
	table.insert(PARTS, { name = name, nv = nv, nt = nt, origin = origin, triOff = triOff, keyOff = keyOff })
end
log(("data: %d parts, %d key shapes, %d bytes"):format(nParts, nKeys, n))

-- weights of the key shapes for given stats: trilinear on the (0, 0.5, 1) grid when all 27 are there, else a
-- straight mix from the first to the last key by the average stat (the small test file has plain and max only)
local function weights(sq: number, dl: number, bn: number): { [number]: number }
	local w = {}
	if nKeys == 27 then
		local function f(v)
			local i = v <= 0.5 and 0 or 1
			return i, (v - 0.5 * i) / 0.5
		end
		local i, u = f(sq)
		local j, v = f(dl)
		local k, t = f(bn)
		for di = 0, 1 do
			for dj = 0, 1 do
				for dk = 0, 1 do
					local ww = (di == 0 and 1 - u or u) * (dj == 0 and 1 - v or v) * (dk == 0 and 1 - t or t)
					if ww > 0 then
						local idx = (i + di) * 9 + (j + dj) * 3 + (k + dk) + 1
						w[idx] = (w[idx] or 0) + ww
					end
				end
			end
		end
	else
		local m = (sq + dl + bn) / 3
		w[1] = 1 - m
		w[nKeys] = (w[nKeys] or 0) + m
	end
	return w
end

local out = Instance.new("Folder")
out.Name = "MuscleBodyTest"
out.Parent = workspace

local function buildBody(sq: number, dl: number, bn: number, at: Vector3): string?
	local w = weights(sq, dl, bn)
	local t0 = os.clock()
	local model = Instance.new("Model")
	model.Name = ("Body_%d_%d_%d"):format(sq * 100, dl * 100, bn * 100)
	for _, part in ipairs(PARTS) do
		local P = table.create(part.nv, Vector3.zero)
		local N = table.create(part.nv, Vector3.zero)
		for k, ww in pairs(w) do
			local off = part.keyOff[k]
			local noff = off + part.nv * 6
			for i = 0, part.nv - 1 do
				local q = off + i * 6
				P[i + 1] += Vector3.new(buffer.readi16(buf, q), buffer.readi16(buf, q + 2), buffer.readi16(buf, q + 4)) * (ww / 2000)
				local r = noff + i * 3
				N[i + 1] += Vector3.new(buffer.readi8(buf, r), buffer.readi8(buf, r + 1), buffer.readi8(buf, r + 2)) * ww
			end
		end
		-- the mesh centred on its own bounds (the made MeshPart sits on its mesh's centre)
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for i = 1, part.nv do
			lo = lo:Min(P[i])
			hi = hi:Max(P[i])
		end
		local c = (lo + hi) / 2
		local em = AssetService:CreateEditableMesh()
		local ids = table.create(part.nv)
		for i = 1, part.nv do
			ids[i] = em:AddVertex(P[i] - c)
		end
		for t = 0, part.nt - 1 do
			local q = part.triOff + t * 6
			em:AddTriangle(ids[buffer.readu16(buf, q) + 1], ids[buffer.readu16(buf, q + 2) + 1], ids[buffer.readu16(buf, q + 4) + 1])
		end
		for i = 1, part.nv do
			local nn = N[i]
			if nn.Magnitude > 1e-6 then
				for _, nid in ipairs(em:GetVertexNormals(ids[i])) do
					em:SetNormal(nid, nn.Unit)
				end
			end
		end
		local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
		if res ~= Enum.CreateContentResult.Success then
			return "CreateDataModelContentAsync " .. part.name .. ": " .. tostring(res)
		end
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		em:Destroy()
		if not ok then
			return "CreateMeshPartAsync " .. part.name .. ": " .. tostring(mp)
		end
		mp.Name = part.name
		mp.Anchored = true
		mp.CanCollide = false
		mp.Color = Color3.fromRGB(226, 220, 212)
		mp.Material = Enum.Material.SmoothPlastic
		mp.CFrame = CFrame.new(at + part.origin + c)
		mp.Parent = model
	end
	model.Parent = out
	log(("%s built in %.0f ms"):format(model.Name, (os.clock() - t0) * 1000))
	return nil
end

local base = Vector3.new(0, 400, 0)
for k, st in ipairs({ { 0, 0, 0 }, { 0.5, 0.5, 0.5 }, { 1, 1, 1 } }) do
	local err = buildBody(st[1], st[2], st[3], base + Vector3.new((k - 2) * 6, 0, 0))
	if err then
		return fail(err)
	end
	task.wait()
end
log("DONE")
return "DONE"
