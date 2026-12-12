--!strict
--[[
	MuscleMedalFit
	Server / Economy

	THE MEDAL A MUSCLE BODY WEARS (2026-12-11, GAME_DESIGN §38.2, §40.5). The muscle body has no fixed builds, so the
	ribbon cannot be one of WornMedal_01's uploaded ribbons: it is drawn afresh on the body it is given. The disc and its
	CENTRAL text stay the uploaded meshes (MeetCeremony puts them where this says).

	A STEP-FOR-STEP COPY of fit() in art/scripts/muscle_medal_fit_01.py, where the look was checked on every weight class
	(every "why" is there). Change one, change the other. In short: half the loop runs through guide places read from the
	body (the back of the neck, the top of the trapezius, the collar bone, the disc's ring); rays come in onto the torso
	along the way out of the body there; round the neck the ribbon lies on what they hit, down the chest it hangs pulled
	straight to the ring.

	OVER THE CLOTHES (Studio, 2026-12-11): the singlet spans the hollows between the muscles, so on a big chest its cloth is
	well out from the skin and the first ribbon lay hidden under it. The rays therefore also meet the singlet the lifter
	wears, and the farther out of the two counts.

	fit(character) may yield while the body and the ribbon are first built; the result is kept per body.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleMedalFit = {}

local CLEAR = 0.055 -- off the skin
local CLEAR_CLOTH = 0.03 -- off the singlet
local WIDE, THICK = 0.20, 0.025
local TIP, TAPER = 0.05, 0.35
local N = 44
local DISC_R, DISC_T, RING = 0.30, 0.06, 0.30 + 0.025 + 0.055
local HANG = 0.60
local DISC_DOWN = 0.98
local KEEP = 12 -- fits kept

-- Where each mesh's middle is in the disc's own frame (x right, y up, -z the face): art/exports/WornMedal_01_fit.json.
local DISC_MIDDLE = CFrame.new(0, 0.049, -0.0096)
local TEXT_MIDDLE = CFrame.new(-0.0007, -0.0006, -0.04)

-- Where the three pieces go, each from the UpperTorso piece's middle; `ribbon` is a fresh copy, unpainted.
export type Fit = { Disc: CFrame, Text: CFrame, Ribbon: CFrame, ribbon: MeshPart }
type Kept = { Disc: CFrame, Text: CFrame, Ribbon: CFrame, ribbon: MeshPart }

local kept: { [string]: Kept } = {}
local order: { string } = {}
local busy: { [string]: boolean } = {}

type Key = { u: number, v: Vector3 }

local MIRROR = Vector3.new(-1, 1, 1)

local function spline(keys: { Key }, u: number): Vector3
	local k = 1
	for i = 1, #keys - 1 do
		if keys[i].u <= u then
			k = i
		end
	end
	local a, b = keys[k], keys[k + 1]
	local u0, p0 = 0, Vector3.zero
	if k == 1 then -- (through the middle of the back: level, the other side is its mirror)
		u0, p0 = 2 * a.u - b.u, b.v * MIRROR
	else
		u0, p0 = keys[k - 1].u, keys[k - 1].v
	end
	local after = keys[k + 2]
	local u3 = if after then after.u else 2 * b.u - a.u
	local p3 = if after then after.v else b.v
	local span = b.u - a.u
	local t = (u - a.u) / span
	local m1 = (b.v - p0) / (b.u - u0) * span
	local m2 = (p3 - a.v) / (u3 - a.u) * span
	local t2, t3 = t * t, t * t * t
	return a.v * (2 * t3 - 3 * t2 + 1) + m1 * (t3 - 2 * t2 + t) + b.v * (-2 * t3 + 3 * t2) + m2 * (t3 - t2)
end

-- `cloth` the worn singlet (or nil) and `clothAt` the middle of its mesh in the rest frame.
local function make(t: MuscleBody.Templates, cloth: MeshPart?, clothAt: Vector3?): Kept?
	local torso = t.body:FindFirstChild("UpperTorso")
	local rest = t.rest.UpperTorso
	if not (torso and torso:IsA("MeshPart")) or rest == nil then
		return nil
	end
	local origin = rest.Position
	local neck = origin + t.neckMark
	local size = MuscleBody.classSize(t.classKg)
	local w, h = size.X, size.Y
	local em = AssetService:CreateEditableMeshAsync(torso.MeshContent)
	local layers = { { mesh = em, at = origin, clear = CLEAR } }
	if cloth and clothAt then
		local ok, mesh = pcall(function()
			return AssetService:CreateEditableMeshAsync(cloth.MeshContent)
		end)
		if ok and mesh then
			table.insert(layers, { mesh = mesh, at = clothAt, clear = CLEAR_CLOTH })
		end
	end
	local function done()
		for _, layer in ipairs(layers) do
			layer.mesh:Destroy()
		end
	end
	local reach = 3

	-- How far along `d` from `p` the outermost layer is, its clearance added (the ray comes in from outside), or nil.
	local function out(p: Vector3, d: Vector3): number?
		local best: number? = nil
		for _, layer in ipairs(layers) do
			local from = p + d * reach - layer.at
			local _, point = layer.mesh:RaycastLocal(from, -d * reach * 2)
			if typeof(point) == "Vector3" then
				local far = reach - (point - from).Magnitude + layer.clear
				if best == nil or far > best then
					best = far
				end
			end
		end
		return best
	end

	-- the disc: a plane on the chest under it, touching
	local discY = neck.Y - DISC_DOWN * h
	local ys: { number }, gs: { number } = {}, {}
	for i = -3, 3 do
		for k = -3, 3 do
			local x, y = i / 3 * (DISC_R + 0.02), k / 3 * (DISC_R + 0.02)
			if x * x + y * y <= (DISC_R + 0.021) ^ 2 then
				local g = out(Vector3.new(x, discY + y, 0), -Vector3.zAxis)
				if g then
					table.insert(ys, y)
					table.insert(gs, g)
				end
			end
		end
	end
	if #ys < 5 then
		done()
		return nil
	end
	local my, mg = 0, 0
	for i = 1, #ys do
		my += ys[i] / #ys
		mg += gs[i] / #ys
	end
	local num, den = 0, 1e-9
	for i = 1, #ys do
		num += (ys[i] - my) * (gs[i] - mg)
		den += (ys[i] - my) ^ 2
	end
	local slope = math.clamp(num / den, -0.45, 0.45)
	local n = Vector3.new(0, -slope, -1).Unit
	local up = (Vector3.yAxis - n * n.Y).Unit
	local lift = -math.huge
	for i = 1, #ys do
		lift = math.max(lift, ys[i] * n.Y - gs[i] * n.Z)
	end
	lift += DISC_T / 2
	local disc = Vector3.new(0, discY, lift / n.Z)
	local ring = disc + up * RING

	-- the guides
	local nw, z0, count = 0.2 * w, 0, 0
	for _, id in ipairs(em:GetVertices()) do
		local p = em:GetPosition(id) + origin
		if math.abs(p.Y - (neck.Y - 0.03 * h)) < 0.05 * h then
			nw = math.max(nw, math.abs(p.X))
			z0 += p.Z
			count += 1
		end
	end
	nw = math.min(nw, 0.46 * w)
	z0 = if count > 0 then z0 / count else 0
	local trapX = 0.95 * nw
	local places: { Key } = {
		{ u = 0, v = Vector3.new(0, neck.Y - 0.13 * h, z0) },
		{ u = 0.36, v = Vector3.new(trapX, neck.Y - 0.30 * h, z0 + 0.02) },
		{ u = 0.60, v = Vector3.new(trapX * 0.92, neck.Y - 0.40 * h, z0) },
		{ u = 1, v = Vector3.new(0, ring.Y, 0) },
	}
	local ways: { Key } = {
		{ u = 0, v = Vector3.new(0, 0.35, 1) }, { u = 0.36, v = Vector3.new(0.18, 1, 0) },
		{ u = 0.60, v = Vector3.new(0.05, 0.45, -1) }, { u = 1, v = Vector3.new(0, 0, -1) },
	}
	local G: { Vector3 }, D: { Vector3 } = {}, {}
	for i = 0, N do
		G[i + 1] = spline(places, i / N)
		D[i + 1] = spline(ways, i / N).Unit
	end
	local width: { number }, across: { Vector3 }, along: { Vector3 } = {}, {}, {}
	for i = 1, N + 1 do
		local off = G[i] - G[N + 1]
		width[i] = TIP + (WIDE - TIP) * math.min(1, math.sqrt(off.X * off.X + off.Y * off.Y) / TAPER)
		along[i] = if i == 1 then Vector3.xAxis else (G[math.min(i + 1, N + 1)] - G[i - 1]).Unit
		across[i] = D[i]:Cross(along[i]).Unit
	end

	-- the skin under each edge and the middle (1 one edge, 2 the middle, 3 the other)
	local low: { { number } } = {}
	for k = 1, 3 do
		local row: { number } = {}
		for i = 1, N + 1 do
			local g = out(G[i] + across[i] * (width[i] * (k - 2) / 2), D[i])
			row[i] = if g then g else -9
		end
		low[k] = row
	end
	done()
	for _, k in ipairs({ 1, 3 }) do
		for i = 1, N + 1 do
			low[k][i] = math.max(low[k][i], low[2][i] - 0.05)
		end
	end
	for k = 1, 3 do -- (a ray past the edge of the body: between its neighbours)
		local row = low[k]
		local known: { number } = {}
		for i = 1, N + 1 do
			if row[i] > -5 then
				table.insert(known, i)
			end
		end
		if #known == 0 then
			return nil
		end
		for i = 1, N + 1 do
			if row[i] <= -5 then
				local before, after = known[1], known[#known]
				for _, j in ipairs(known) do
					if j < i then
						before = j
					elseif j > i then
						after = j
						break
					end
				end
				if before > i then
					row[i] = row[before]
				elseif after < i then
					row[i] = row[after]
				else
					row[i] = row[before] + (row[after] - row[before]) * (i - before) / (after - before)
				end
			end
		end
	end

	-- round the neck it lies on the body, evened out, never under the skin
	local X: { { number } } = {}
	for k = 1, 3 do
		local row, e = low[k], {} :: { number }
		for i = 1, N + 1 do
			e[i] = math.max(row[math.max(1, i - 1)], row[i], row[math.min(N + 1, i + 1)])
		end
		for _ = 1, 8 do
			local f = table.clone(e)
			for i = 1, N + 1 do
				local a = f[if i == 1 then 2 else i - 1]
				local b = f[if i == N + 1 then N else i + 1]
				e[i] = math.max((a + 2 * f[i] + b) / 4, row[i])
			end
		end
		X[k] = e
	end
	-- down the chest it hangs to the ring
	local first = math.floor(N * HANG + 0.5) + 1
	local endAt = (ring - G[N + 1]):Dot(D[N + 1])
	for k = 1, 3 do
		X[k][N + 1] = endAt
	end
	for _, k in ipairs({ 1, 3 }) do
		local row, base = X[k], {} :: { Vector3 }
		for i = 1, N + 1 do
			base[i] = G[i] + across[i] * (width[i] * (k - 2) / 2)
		end
		for _ = 1, 300 do
			for i = first, N do
				local middle = (base[i - 1] + D[i - 1] * row[i - 1] + base[i + 1] + D[i + 1] * row[i + 1]) / 2 - base[i]
				row[i] = math.max(low[k][i], middle:Dot(D[i]))
			end
		end
	end
	for i = 1, N + 1 do
		local short = math.max(0, low[2][i] - (X[1][i] + X[3][i]) / 2)
		X[1][i] += short
		X[3][i] += short
	end

	-- the ribbon: four corners a section, both halves
	local points: { number }, rows = {}, {} :: { number }
	local function add(v: Vector3)
		table.insert(points, v.X)
		table.insert(points, v.Y)
		table.insert(points, v.Z)
	end
	for half = 1, 2 do
		local from, to, step = 1, N + 1, 1
		if half == 2 then
			from, to, step = N, 2, -1
		end
		for i = from, to, step do
			local a = G[i] - across[i] * (width[i] / 2) + D[i] * X[1][i]
			local b = G[i] + across[i] * (width[i] / 2) + D[i] * X[3][i]
			local nn = along[i]:Cross(b - a)
			if nn:Dot(D[i]) < 0 then
				nn = -nn
			end
			nn = nn.Unit * THICK
			local f = if half == 1 then Vector3.one else MIRROR
			table.insert(rows, #points // 3)
			add(a * f)
			add(b * f)
			add((b + nn) * f)
			add((a + nn) * f)
		end
	end
	local faces: { number } = {}
	local m = #rows
	local function triangle(a: number, b: number, c: number)
		table.insert(faces, a)
		table.insert(faces, b)
		table.insert(faces, c)
		table.insert(faces, 0)
	end
	for j = 1, m do
		local a, b = rows[j], rows[j % m + 1]
		for k = 0, 3 do
			local k2 = (k + 1) % 4
			triangle(a + k, b + k, b + k2)
			triangle(a + k, b + k2, a + k2)
		end
	end
	-- (which way round the triangles run: outward, judged on one outer face)
	local function at(i: number): Vector3
		return Vector3.new(points[i * 3 + 1], points[i * 3 + 2], points[i * 3 + 3])
	end
	local probe = rows[10]
	local pa, pb, pc = at(probe + 2), at(rows[11] + 2), at(rows[11] + 3)
	if (pb - pa):Cross(pc - pa):Dot(D[10]) < 0 then
		for i = 1, #faces, 4 do
			faces[i + 1], faces[i + 2] = faces[i + 2], faces[i + 1]
		end
	end
	local ribbon, centre = MuscleGear.build({ points = points, faces = faces, colours = { "Ribbon" } },
		{ Ribbon = Color3.new(1, 1, 1) })
	if ribbon == nil then
		return nil
	end
	local frame = CFrame.lookAlong(disc - origin, n, up)
	return { Disc = frame * DISC_MIDDLE, Text = frame * TEXT_MIDDLE, Ribbon = CFrame.new(centre - origin), ribbon = ribbon }
end

-- Where the medal's pieces sit on `character` (a muscle body), or nil when it is not one or nothing could be fitted.
function MuscleMedalFit.fit(character: Model): Fit?
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local classKg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	if typeof(levels) ~= "Vector3" or typeof(classKg) ~= "number" then
		return nil
	end
	local t = MuscleBody.templatesFor(levels.X, levels.Y, levels.Z, classKg)
	if t == nil then
		return nil
	end
	-- the singlet it wears, and where its mesh belongs in the rest frame (it is carried by the LowerTorso)
	local folder = character:FindFirstChild(ClothesConfig.FolderName)
	local cloth = folder and folder:FindFirstChild("MuscleSinglet")
	local hips, hipsRest = character:FindFirstChild("LowerTorso"), t.rest.LowerTorso
	local clothAt: Vector3? = nil
	if cloth and cloth:IsA("MeshPart") and hips and hips:IsA("BasePart") and hipsRest then
		clothAt = (hipsRest * hips.CFrame:ToObjectSpace(cloth.CFrame)).Position
	end
	local key = t.body.Name .. (if clothAt then "|singlet" else "")
	while busy[key] do
		task.wait(0.05)
	end
	if kept[key] == nil then
		busy[key] = true
		local ok, made = pcall(make, t, if clothAt then cloth :: MeshPart else nil, clothAt)
		busy[key] = nil
		if not ok or made == nil then
			warn("[MuscleMedalFit] no medal fitted to " .. key .. ": " .. tostring(made))
			return nil
		end
		kept[key] = made
		table.insert(order, key)
		if #order > KEEP then
			local oldest = table.remove(order, 1) :: string
			if kept[oldest] then
				kept[oldest].ribbon:Destroy()
				kept[oldest] = nil
			end
		end
	end
	local have = kept[key]
	return { Disc = have.Disc, Text = have.Text, Ribbon = have.Ribbon, ribbon = have.ribbon:Clone() }
end

return MuscleMedalFit
