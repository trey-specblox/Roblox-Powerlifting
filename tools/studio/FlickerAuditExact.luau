--!nonstrict
--[[
	FlickerAuditExact  (Studio, in a PLAY TEST, on the SERVER; READ-ONLY: it changes nothing)

	WHY (user 2026-12-08, with pictures of the Community Center's stairs flashing between timber and steel: "go around
	the map again and fix All z-fighting"): tools/studio/FlickerAudit.luau only knows a mesh by its bounding box, so
	it cannot see two surfaces lying in one plane INSIDE or BETWEEN modelled meshes, which is where the stairs'
	flicker was. This one reads every mesh's real triangles (AssetService:CreateEditableMeshAsync; the experience's
	"Allow Mesh / Image APIs" setting must be on) and every block's six faces, and finds pairs of triangles of two
	DIFFERENT parts that
	  - lie in the same plane (within PLANE studs) and face the same way,
	  - overlap (the overlap's real area, by clipping one triangle with the other),
	  - and do not look the same (colour, material, transparency or texture differ).
	Those are drawn through each other and flicker as the camera moves.

	WHAT IT CANNOT KNOW: whether anybody can see the place (undersides resting on the ground, faces inside a wall).
	Each line says what stands in front of the shared faces, found with a ray from 2 studs out: "open" lines are the
	ones to go and look at. Wedges, balls and cylinders are not read. Triangles smaller than MIN_TRI are skipped (a
	curved surface's slivers), so a flicker made only of tiny triangles is missed.

	HOW TO RUN: it is a module so that it does not have to be pasted. In a play test, on the server:
		local audit = loadstring(<this file's text>)()     -- or require() a temporary copy of it
		audit.start({ skipOwners = { "QuestCoaches" } })   -- runs in the background, a few minutes
		print(shared.FlickerExact.status)                  -- "done" when finished
		print(audit.report(60))                            -- the list; everything stays in shared.FlickerExact
]]

local AssetService = game:GetService("AssetService")

local PLANE = 0.004 -- studs between two faces still drawn through each other
local NQ = 64 -- how finely a face's direction is sorted
local DQ = 0.02 -- studs: how finely a plane's distance is sorted
local CELL = 4 -- studs: the grid inside one plane
local BIG = 24 -- a triangle spanning more cells than this each way is kept in its plane's "big" list
local MIN_TRI = 0.03 -- square studs: smaller triangles are not read
local MIN_AREA = 0.15 -- square studs of overlap between two parts worth reporting
local LOADS_AT_ONCE = 12

local M = {}

local function lookOf(part: BasePart): string
	local c = part.Color
	local extra = ""
	local sa = part:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		extra = sa.ColorMap
	elseif part:IsA("MeshPart") then
		extra = part.TextureID
	end
	return string.format("%d,%d,%d|%s|%.2f|%s", c.R * 255, c.G * 255, c.B * 255, part.Material.Name, part.Transparency, extra)
end

local function ownerOf(part: Instance): string
	local at = part
	while at.Parent and at.Parent ~= workspace do
		at = at.Parent
	end
	return at.Name
end

-- A mesh's triangles as a flat list of numbers (9 a triangle), in the mesh's own size, or nil if it can't be read.
local function readMesh(meshId: string): { number }?
	local ok, em = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromUri(meshId))
	end)
	if not ok or em == nil then
		return nil
	end
	local list = {}
	local okRead = pcall(function()
		local positions = {}
		for _, v in ipairs(em:GetVertices()) do
			positions[v] = em:GetPosition(v)
		end
		for _, face in ipairs(em:GetFaces()) do
			local vs = em:GetFaceVertices(face)
			local a, b, c = positions[vs[1]], positions[vs[2]], positions[vs[3]]
			if a and b and c and (b - a):Cross(c - a).Magnitude / 2 >= MIN_TRI / 8 then
				local n = #list
				list[n + 1], list[n + 2], list[n + 3] = a.X, a.Y, a.Z
				list[n + 4], list[n + 5], list[n + 6] = b.X, b.Y, b.Z
				list[n + 7], list[n + 8], list[n + 9] = c.X, c.Y, c.Z
			end
		end
	end)
	em:Destroy()
	return if okRead then list else nil
end

-- A block's twelve triangles, in its own size.
local BLOCK = {}
do
	local corners = {}
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				corners[x * 4 + y * 2 + z] = Vector3.new(x, y, z) / 2
			end
		end
	end
	local function quad(a, b, c, d)
		for _, p in ipairs({ a, b, c, a, c, d }) do
			table.insert(BLOCK, p.X)
			table.insert(BLOCK, p.Y)
			table.insert(BLOCK, p.Z)
		end
	end
	local function k(x, y, z)
		return corners[x * 4 + y * 2 + z]
	end
	quad(k(1, -1, -1), k(1, 1, -1), k(1, 1, 1), k(1, -1, 1)) -- +X
	quad(k(-1, -1, 1), k(-1, 1, 1), k(-1, 1, -1), k(-1, -1, -1)) -- -X
	quad(k(-1, 1, -1), k(-1, 1, 1), k(1, 1, 1), k(1, 1, -1)) -- +Y
	quad(k(-1, -1, 1), k(-1, -1, -1), k(1, -1, -1), k(1, -1, 1)) -- -Y
	quad(k(-1, -1, 1), k(1, -1, 1), k(1, 1, 1), k(-1, 1, 1)) -- +Z
	quad(k(1, -1, -1), k(-1, -1, -1), k(-1, 1, -1), k(1, 1, -1)) -- -Z
end

-- The area of the part of triangle A (ax, ay ... 3 points) inside triangle B, both in one plane (2-D).
local function overlapArea(A: { number }, B: { number }): (number, number, number)
	local poly = { A[1], A[2], A[3], A[4], A[5], A[6] }
	-- B counter-clockwise?
	local turn = (B[3] - B[1]) * (B[6] - B[2]) - (B[4] - B[2]) * (B[5] - B[1])
	for e = 0, 2 do
		local x0, y0 = B[e * 2 + 1], B[e * 2 + 2]
		local x1, y1 = B[(e + 1) % 3 * 2 + 1], B[(e + 1) % 3 * 2 + 2]
		local ex, ey = x1 - x0, y1 - y0
		local out = {}
		local n = #poly / 2
		if n == 0 then
			return 0, 0, 0
		end
		for i = 0, n - 1 do
			local px, py = poly[i * 2 + 1], poly[i * 2 + 2]
			local qx, qy = poly[(i + 1) % n * 2 + 1], poly[(i + 1) % n * 2 + 2]
			local sp = (ex * (py - y0) - ey * (px - x0)) * turn
			local sq = (ex * (qy - y0) - ey * (qx - x0)) * turn
			if sp >= 0 then
				out[#out + 1], out[#out + 2] = px, py
			end
			if (sp >= 0) ~= (sq >= 0) then
				local t = sp / (sp - sq)
				out[#out + 1], out[#out + 2] = px + (qx - px) * t, py + (qy - py) * t
			end
		end
		poly = out
	end
	local n = #poly / 2
	if n < 3 then
		return 0, 0, 0
	end
	local area, cx, cy = 0, 0, 0
	for i = 0, n - 1 do
		local px, py = poly[i * 2 + 1], poly[i * 2 + 2]
		local qx, qy = poly[(i + 1) % n * 2 + 1], poly[(i + 1) % n * 2 + 2]
		area += px * qy - qx * py
		cx += px
		cy += py
	end
	return math.abs(area) / 2, cx / n, cy / n
end

function M.start(opts)
	opts = opts or {}
	local skip = {}
	for _, name in ipairs(opts.skipOwners or {}) do
		skip[name] = true
	end
	local R = { status = "parts", started = os.clock(), note = "" }
	shared.FlickerExact = R
	task.spawn(function()
		local ok, problem = pcall(function()
			-- 1. the parts
			local parts, meshIds = {}, {}
			for _, item in ipairs(workspace:GetDescendants()) do
				if item:IsA("BasePart") and item.Transparency < 0.98 and not item:IsA("Terrain") then
					local model = item:FindFirstAncestorOfClass("Model")
					local owner = ownerOf(item)
					if not (model and model:FindFirstChildOfClass("Humanoid")) and not skip[owner] then
						if item:IsA("MeshPart") and item.MeshSize.X > 0 and item.MeshSize.Y > 0 and item.MeshSize.Z > 0 then
							table.insert(parts, { p = item, mesh = item.MeshId, owner = owner, look = lookOf(item) })
							meshIds[item.MeshId] = true
						elseif item:IsA("Part") and item.Shape == Enum.PartType.Block then
							table.insert(parts, { p = item, owner = owner, look = lookOf(item) })
						end
					end
				end
			end
			-- 2. the meshes
			R.status = "meshes"
			local queue = {}
			for id in pairs(meshIds) do
				table.insert(queue, id)
			end
			local meshes, loaded, failed, running = {}, 0, 0, 0
			for _, id in ipairs(queue) do
				while running >= LOADS_AT_ONCE do
					task.wait()
				end
				running += 1
				task.spawn(function()
					local list = readMesh(id)
					meshes[id] = list or false
					loaded += 1
					if list == nil then
						failed += 1
					end
					running -= 1
					R.note = string.format("%d of %d meshes read (%d could not be)", loaded, #queue, failed)
				end)
			end
			while running > 0 do
				task.wait()
			end
			R.meshes, R.meshesFailed = #queue, failed
			-- 3. every triangle in the world, sorted by its plane
			R.status = "triangles"
			local T = { part = {}, d = {}, x1 = {}, y1 = {}, z1 = {}, x2 = {}, y2 = {}, z2 = {}, x3 = {}, y3 = {}, z3 = {} }
			local planes = {} -- [plane key] = { triangle indices }
			local count = 0
			for index, entry in ipairs(parts) do
				local part = entry.p
				local list = if entry.mesh then meshes[entry.mesh] else BLOCK
				if list then
					local cf = part.CFrame
					local s = if entry.mesh then part.Size / part.MeshSize else part.Size
					for i = 1, #list, 9 do
						local a = cf * Vector3.new(list[i] * s.X, list[i + 1] * s.Y, list[i + 2] * s.Z)
						local b = cf * Vector3.new(list[i + 3] * s.X, list[i + 4] * s.Y, list[i + 5] * s.Z)
						local c = cf * Vector3.new(list[i + 6] * s.X, list[i + 7] * s.Y, list[i + 8] * s.Z)
						local cross = (b - a):Cross(c - a)
						local double = cross.Magnitude
						if double >= MIN_TRI * 2 then
							local n = cross / double
							local d = n:Dot(a)
							count += 1
							T.part[count], T.d[count] = index, d
							T.x1[count], T.y1[count], T.z1[count] = a.X, a.Y, a.Z
							T.x2[count], T.y2[count], T.z2[count] = b.X, b.Y, b.Z
							T.x3[count], T.y3[count], T.z3[count] = c.X, c.Y, c.Z
							local nkey = ((math.round(n.X * NQ) + NQ) * (2 * NQ + 1) + math.round(n.Y * NQ) + NQ) * (2 * NQ + 1)
								+ math.round(n.Z * NQ) + NQ
							local key = nkey * 4e6 + math.floor(d / DQ) + 2e6
							local plane = planes[key]
							if plane == nil then
								plane = {}
								planes[key] = plane
							end
							plane[#plane + 1] = count
						end
					end
				end
				if index % 150 == 0 then
					R.note = string.format("%d of %d parts, %d triangles", index, #parts, count)
					task.wait()
				end
			end
			R.triangles = count
			-- 4. in each plane (and the next one along), the pairs that overlap
			R.status = "pairs"
			local pairsFound = {} -- [a * N + b] = { a, b, area, n, at, tris }
			local N = #parts + 1
			local tested, planeCount, done, lastWait = 0, 0, 0, 0
			for _ in pairs(planes) do
				planeCount += 1
			end
			for key, plane in pairs(planes) do
				done += 1
				local nextPlane = planes[key + 1]
				local members = plane
				if nextPlane then
					members = table.clone(plane)
					table.move(nextPlane, 1, #nextPlane, #members + 1, members)
				end
				local first = #plane
				-- more than one part here?
				local onePart = true
				local p0 = T.part[members[1]]
				for i = 2, #members do
					if T.part[members[i]] ~= p0 then
						onePart = false
						break
					end
				end
				if not onePart then
					local t1 = members[1]
					local a = Vector3.new(T.x1[t1], T.y1[t1], T.z1[t1])
					local n0 = (Vector3.new(T.x2[t1], T.y2[t1], T.z2[t1]) - a):Cross(Vector3.new(T.x3[t1], T.y3[t1], T.z3[t1]) - a).Unit
					local u = n0:Cross(if math.abs(n0.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
					local v = n0:Cross(u)
					local flat = {} -- [i] = { u1, v1, u2, v2, u3, v3, minU, minV, maxU, maxV }
					local cells, cellU, cellV, big = {}, {}, {}, {}
					for i, t in ipairs(members) do
						local u1 = u.X * T.x1[t] + u.Y * T.y1[t] + u.Z * T.z1[t]
						local v1 = v.X * T.x1[t] + v.Y * T.y1[t] + v.Z * T.z1[t]
						local u2 = u.X * T.x2[t] + u.Y * T.y2[t] + u.Z * T.z2[t]
						local v2 = v.X * T.x2[t] + v.Y * T.y2[t] + v.Z * T.z2[t]
						local u3 = u.X * T.x3[t] + u.Y * T.y3[t] + u.Z * T.z3[t]
						local v3 = v.X * T.x3[t] + v.Y * T.y3[t] + v.Z * T.z3[t]
						local f = { u1, v1, u2, v2, u3, v3, math.min(u1, u2, u3), math.min(v1, v2, v3), math.max(u1, u2, u3), math.max(v1, v2, v3) }
						flat[i] = f
						local cu0, cu1 = math.floor(f[7] / CELL), math.floor(f[9] / CELL)
						local cv0, cv1 = math.floor(f[8] / CELL), math.floor(f[10] / CELL)
						if cu1 - cu0 > BIG or cv1 - cv0 > BIG then
							big[#big + 1] = i
						else
							for cu = cu0, cu1 do
								for cv = cv0, cv1 do
									local ck = cu * 100003 + cv
									local cell = cells[ck]
									if cell == nil then
										cell = {}
										cells[ck] = cell
										cellU[ck], cellV[ck] = cu, cv
									end
									cell[#cell + 1] = i
								end
							end
						end
					end
					local function try(i, j, cu, cv)
						if i > first and j > first then
							return -- both in the next plane: that plane's own turn
						end
						local ti, tj = members[i], members[j]
						local pa, pb = T.part[ti], T.part[tj]
						if pa == pb or parts[pa].look == parts[pb].look then
							return
						end
						local fi, fj = flat[i], flat[j]
						local lu, lv = math.max(fi[7], fj[7]), math.max(fi[8], fj[8])
						if lu >= math.min(fi[9], fj[9]) or lv >= math.min(fi[10], fj[10]) then
							return
						end
						-- (a pair sharing several cells is taken once, in the cell of its shared box's low corner)
						if cu ~= nil and (math.floor(lu / CELL) ~= cu or math.floor(lv / CELL) ~= cv) then
							return
						end
						if math.abs(T.d[ti] - T.d[tj]) > PLANE then
							return
						end
						tested += 1
						local area, au, av = overlapArea(fi, fj)
						if area > 0.002 then
							if pa > pb then
								pa, pb = pb, pa
							end
							local pk = pa * N + pb
							local hit = pairsFound[pk]
							if hit == nil then
								hit = { a = pa, b = pb, area = 0, biggest = 0, tris = 0, n = n0, at = Vector3.zero, gap = 0 }
								pairsFound[pk] = hit
							end
							hit.area += area
							hit.tris += 1
							if area > hit.biggest then
								hit.biggest = area
								hit.at = u * au + v * av + n0 * T.d[ti]
								hit.gap = math.abs(T.d[ti] - T.d[tj])
							end
						end
					end
					for ck, cell in pairs(cells) do
						local cu, cv = cellU[ck], cellV[ck]
						local n = #cell
						if n > 1 then
							for i = 1, n - 1 do
								local ci = cell[i]
								for j = i + 1, n do
									try(ci, cell[j], cu, cv)
								end
							end
						end
						if tested - lastWait > 30000 then
							lastWait = tested
							task.wait()
						end
					end
					for _, bi in ipairs(big) do
						for j = 1, #members do
							if j ~= bi and not (table.find(big, j) and j < bi) then
								try(bi, j, nil, nil)
							end
						end
						task.wait()
					end
				end
				if done % 400 == 0 then
					R.note = string.format("%d of %d planes, %d pairs of triangles measured", done, planeCount, tested)
					task.wait()
				end
			end
			-- 5. what stands in front of each pair's shared faces
			R.status = "cover"
			local list = {}
			for _, hit in pairs(pairsFound) do
				if hit.area >= MIN_AREA then
					local A, B = parts[hit.a], parts[hit.b]
					local from = hit.at + hit.n * 2
					local ray = workspace:Raycast(from, -hit.n * 1.97)
					hit.cover = "open"
					if ray and ray.Instance ~= A.p and ray.Instance ~= B.p then
						hit.cover = string.format("%s %.2f in front", ray.Instance.Name, 2 - ray.Distance)
					end
					hit.owner = A.owner
					hit.nameA, hit.nameB = A.p.Name, B.p.Name
					hit.partA, hit.partB = A.p, B.p
					table.insert(list, hit)
				end
			end
			table.sort(list, function(x, y)
				return x.area > y.area
			end)
			R.list, R.parts, R.pairsMeasured = list, #parts, tested
			R.seconds = os.clock() - R.started
			R.status = "done"
		end)
		if not ok then
			R.status = "FAILED: " .. tostring(problem)
		end
	end)
	return R
end

-- The findings, grouped by the two parts' names (numbers folded), biggest first. `open` = only the ones in the open.
function M.report(lines: number?, onlyOpen: boolean?, ownerFilter: string?): string
	local R = shared.FlickerExact
	if R == nil or R.status ~= "done" then
		return "not finished: " .. tostring(R and R.status) .. " " .. tostring(R and R.note)
	end
	local groups, order = {}, {}
	for _, hit in ipairs(R.list) do
		if (not onlyOpen or hit.cover == "open") and (ownerFilter == nil or hit.owner == ownerFilter) then
			local an, bn = hit.nameA:gsub("%d+", "#"), hit.nameB:gsub("%d+", "#")
			if an > bn then
				an, bn = bn, an
			end
			local key = string.format("%s | %s + %s | facing %.1f,%.1f,%.1f", hit.owner, an, bn, hit.n.X, hit.n.Y, hit.n.Z)
			local group = groups[key]
			if group == nil then
				group = { key = key, n = 0, area = 0, sample = hit, open = 0 }
				groups[key] = group
				table.insert(order, group)
			end
			group.n += 1
			group.area += hit.area
			if hit.cover == "open" then
				group.open += 1
			end
			if hit.area > group.sample.area then
				group.sample = hit
			end
		end
	end
	table.sort(order, function(x, y)
		return x.area > y.area
	end)
	local out = { string.format("[FlickerAuditExact] %d parts, %d meshes (%d unreadable), %d triangles, %d part pairs sharing a plane, %d groups, %.0f s",
		R.parts, R.meshes, R.meshesFailed, R.triangles, #R.list, #order, R.seconds) }
	for i = 1, math.min(lines or 60, #order) do
		local g = order[i]
		local at = g.sample.at
		table.insert(out, string.format("%3d pairs %-4d open %-4d area %-7.1f gap %.3f %s @ %.1f, %.1f, %.1f [%s]", i, g.n, g.open, g.area, g.sample.gap,
			g.key, at.X, at.Y, at.Z, g.sample.cover))
	end
	return table.concat(out, "\n")
end

return M
