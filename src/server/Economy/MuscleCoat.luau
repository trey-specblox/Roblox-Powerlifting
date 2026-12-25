--!strict
--[[
	MuscleCoat
	Server / Economy

	A LONG OPEN COAT for any muscle body (the Last Ferry set's oilcloth coat first; References/Last Ferry Set Design.md).
	It is fitted at run time like every other garment, from the plain long-sleeved shirt's own fit, so it follows the
	body it is worn on, whatever its class and training:
		the shell    the shirt's body pushed off the clothes under it (singlet, belt), cut open down the front
		the collar   a turned-back collar and lapels in the lining's cloth, all along that opening
		the sleeves  the shirt's sleeves made wide, ending at mid forearm (the wrist wraps show), with turned-back cuffs
		the skirt    two layers from the waist to the shin, folded, its hem torn into a fringe
	The skirt hangs on ten joints of its own (five round the body, at the hips and at the knees); every screen swings
	them (client World/CoatSway). Appearance only. The body is never changed.
]]

local AssetService = game:GetService("AssetService")

local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleCoat = {}

export type Coat = {
	piece: MuscleGear.Piece,
	joints: { string },
	helpers: { [string]: MuscleGear.Helper },
	triangles: number,
}

local SHELL_EASE = 0.06 -- the shell off the shirt's own cloth
local UNDER_CLEAR = 0.045 -- ...and off anything worn under it (studs)
local OPEN_WAIST, OPEN_CHEST = 0.40, 0.50 -- half the opening's width at the waist and at the chest (x torso size)
local SLEEVE_EASE, CUFF_EASE = 0.030, 0.17 -- the sleeve off the arm at the shoulder and at the cuff
local SLEEVE_TO = 0.42 -- the sleeve ends this far down the forearm
local CUFF_BACK = 0.24 -- the turned-back cuff's height (studs, x torso size)
local LAPEL = 0.38 -- the lapel's width at its point, high on the chest (x torso size)
local COLLAR = 0.19 -- the collar's behind the neck
local SKIRT_K, SKIRT_ROWS = 46, 13
local SKIRT_LEG = 0.34 -- the hem is this far down the shin
local FLARE = 0.13 -- studs wider for every stud down
local LINING_IN = 0.035 -- the lining inside the skirt's cloth
-- The ROBE cut (the swordsman's): closed in front with a V at the neck, a flat white collar, wide straight sleeves to the
-- wrist, a pleated skirt to the shin and a white sash with its knot and two tails.
local ROBE = { leg = 0.60, flare = 0.09, sleeveTo = 0.80, cuffEase = 0.22, cuffBack = 0.05, collar = 0.15, pleats = 9 }
-- The AURA cut (his final form): no coat at all, only black aura hanging from the hips behind and beside the legs, slim, open in
-- front, its hem and its top edge torn into tongues.
local AURA = { leg = 0.62, flare = 0.075, teeth = 9 }
local PANELS = { "FrontLeft", "Left", "Back", "Right", "FrontRight" }
-- (where each panel hangs, as a share of the way from the middle of the back to the front edge: -1 left edge, 1 right)
local PANEL_AT = { -0.86, -0.46, 0, 0.46, 0.86 }

MuscleCoat.SwayTag = "MuscleGearSway"

type Mesh = { p: { Vector3 }, follow: { { number } }, f: { { number } }, c: { string } } -- faces: 1-based points

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A fitted piece as a mesh with one point a place (a garment's colours meet on doubled points), without `skip`'s faces
-- and without the inside copies of two-sided cloth (the coat is drawn from both sides anyway).
local function read(piece: MuscleGear.Piece, skip: { [string]: boolean }): Mesh
	local raw = piece.points
	local n = #raw // 3
	local place: { [string]: number } = {}
	local to = table.create(n, 0)
	local out: Mesh = { p = {}, follow = {}, f = {}, c = {} }
	for i = 1, n do
		local x, y, z = raw[i * 3 - 2], raw[i * 3 - 1], raw[i * 3]
		local key = string.format("%d,%d,%d", math.round(x * 5000), math.round(y * 5000), math.round(z * 5000))
		local id = place[key]
		if id == nil then
			table.insert(out.p, Vector3.new(x, y, z))
			table.insert(out.follow, if piece.follow then piece.follow[i] else { 0, 1 })
			id = #out.p
			place[key] = id
		end
		to[i] = id
	end
	local seen: { [string]: boolean } = {}
	for f = 1, #piece.faces, 4 do
		local colour = piece.colours[piece.faces[f + 3] + 1]
		local a, b, c = to[piece.faces[f] + 1], to[piece.faces[f + 1] + 1], to[piece.faces[f + 2] + 1]
		if not skip[colour] and a ~= b and b ~= c and a ~= c then
			local low, high = math.min(a, b, c), math.max(a, b, c)
			local key = low .. "," .. (a + b + c - low - high) .. "," .. high
			if not seen[key] then
				seen[key] = true
				table.insert(out.f, { a, b, c })
				table.insert(out.c, colour)
			end
		end
	end
	return out
end

-- Two rows of joint shares, `t` of the way from the first to the second (at most four joints, the largest).
local function blend(a: { number }, b: { number }, t: number): { number }
	local sum: { [number]: number } = {}
	for k = 1, #a, 2 do
		sum[a[k]] = (sum[a[k]] or 0) + a[k + 1] * (1 - t)
	end
	for k = 1, #b, 2 do
		sum[b[k]] = (sum[b[k]] or 0) + b[k + 1] * t
	end
	local list: { { number } } = {}
	for joint, share in pairs(sum) do
		if share > 1e-3 then
			table.insert(list, { joint, share })
		end
	end
	table.sort(list, function(x, y)
		return x[2] > y[2]
	end)
	local out: { number } = {}
	local total = 0
	for k = 1, math.min(4, #list) do
		total += list[k][2]
	end
	for k = 1, math.min(4, #list) do
		table.insert(out, list[k][1])
		table.insert(out, list[k][2] / total)
	end
	return out
end

-- Keeps the side where `field` is above 0, cut along the exact line.
local function clip(m: Mesh, field: (Vector3) -> number): Mesh
	local value = table.create(#m.p, 0)
	for i, p in ipairs(m.p) do
		local v = field(p)
		value[i] = if math.abs(v) < 1e-4 then 1e-4 else v
	end
	local cuts: { [number]: number } = {}
	local count = #m.p + 1
	local function cut(a: number, b: number): number
		local low, high = math.min(a, b), math.max(a, b)
		local key = low * 65536 + high
		local id = cuts[key]
		if id == nil then
			local t = value[low] / (value[low] - value[high])
			table.insert(m.p, m.p[low]:Lerp(m.p[high], t))
			table.insert(m.follow, blend(m.follow[low], m.follow[high], t))
			id = count
			count += 1
			cuts[key] = id
		end
		return id
	end
	local faces: { { number } }, colours: { string } = {}, {}
	for f, face in ipairs(m.f) do
		local poly: { number } = {}
		for k = 1, 3 do
			local a, b = face[k], face[k % 3 + 1]
			if value[a] > 0 then
				table.insert(poly, a)
			end
			if (value[a] > 0) ~= (value[b] > 0) then
				table.insert(poly, cut(a, b))
			end
		end
		for k = 2, #poly - 1 do
			table.insert(faces, { poly[1], poly[k], poly[k + 1] })
			table.insert(colours, m.c[f])
		end
	end
	return { p = m.p, follow = m.follow, f = faces, c = colours }
end

-- Every used point's own outward direction (the faces run outward).
local function normals(m: Mesh): { Vector3 }
	local sum = table.create(#m.p, Vector3.zero)
	for _, face in ipairs(m.f) do
		local a, b, c = m.p[face[1]], m.p[face[2]], m.p[face[3]]
		local n = (b - a):Cross(c - a)
		for k = 1, 3 do
			sum[face[k]] += n
		end
	end
	for i, n in ipairs(sum) do
		sum[i] = if n.Magnitude > 1e-9 then n.Unit else Vector3.zero
	end
	return sum
end

-- The open edges of a mesh as chains of points, longest first. `use` says whether an edge counts.
local function chains(m: Mesh, use: (Vector3, Vector3) -> boolean): { { number } }
	local count: { [number]: number } = {}
	for _, face in ipairs(m.f) do
		for k = 1, 3 do
			local a, b = face[k], face[k % 3 + 1]
			local key = math.min(a, b) * 65536 + math.max(a, b)
			count[key] = (count[key] or 0) + 1
		end
	end
	local near: { [number]: { number } } = {}
	for key, times in pairs(count) do
		local a, b = key // 65536, key % 65536
		if times == 1 and use(m.p[a], m.p[b]) then
			near[a] = near[a] or {}
			near[b] = near[b] or {}
			table.insert(near[a], b)
			table.insert(near[b], a)
		end
	end
	local done: { [number]: boolean } = {}
	local out: { { number } } = {}
	local function walk(from: number)
		local chain = { from }
		done[from] = true
		local at = from
		while true do
			local nextOne: number? = nil
			for _, other in ipairs(near[at]) do
				if not done[other] then
					nextOne = other
					break
				end
			end
			if nextOne == nil then
				break
			end
			done[nextOne] = true
			table.insert(chain, nextOne)
			at = nextOne
		end
		table.insert(out, chain)
	end
	for id, others in pairs(near) do
		if #others == 1 and not done[id] then
			walk(id)
		end
	end
	for id in pairs(near) do
		if not done[id] then
			walk(id)
		end
	end
	table.sort(out, function(a, b)
		return #a > #b
	end)
	return out
end

-- A chain drawn again with `n` evenly spaced points, each keeping the joints of where it lies.
local function even(m: Mesh, chain: { number }, n: number, closed: boolean): ({ Vector3 }, { { number } })
	local along = { 0 }
	local ids = table.clone(chain)
	if closed then
		table.insert(ids, chain[1])
	end
	for i = 2, #ids do
		along[i] = along[i - 1] + (m.p[ids[i]] - m.p[ids[i - 1]]).Magnitude
	end
	local whole = along[#along]
	local points: { Vector3 }, follow: { { number } } = {}, {}
	local at = 1
	for k = 1, n do
		local want = whole * (k - 1) / (if closed then n else n - 1)
		while at < #ids - 1 and along[at + 1] < want do
			at += 1
		end
		local t = math.clamp((want - along[at]) / math.max(along[at + 1] - along[at], 1e-6), 0, 1)
		points[k] = m.p[ids[at]]:Lerp(m.p[ids[at + 1]], t)
		follow[k] = blend(m.follow[ids[at]], m.follow[ids[at + 1]], t)
	end
	return points, follow
end

local function soften(list: { Vector3 }, times: number, closed: boolean): { Vector3 }
	local n = #list
	for _ = 1, times do
		local new = table.clone(list)
		for i = 1, n do
			if closed or (i > 1 and i < n) then
				new[i] = (list[(i - 2) % n + 1] + list[i] * 2 + list[i % n + 1]) / 4
			end
		end
		list = new
	end
	return list
end

-- A strip of cloth: rows[r][k] points, joined row to row. Its faces are turned so the first row's way looks out along `out`.
local function strip(m: Mesh, rows: { { Vector3 } }, follow: { { number } }, colour: string, closed: boolean, out: { Vector3 })
	local n = #rows[1]
	local ids: { { number } } = {}
	for r, row in ipairs(rows) do
		ids[r] = table.create(n, 0)
		for k = 1, n do
			table.insert(m.p, row[k])
			table.insert(m.follow, follow[k])
			ids[r][k] = #m.p
		end
	end
	for r = 1, #rows - 1 do
		for k = 1, if closed then n else n - 1 do
			local j = k % n + 1
			local a, b, c, d = ids[r][k], ids[r][j], ids[r + 1][j], ids[r + 1][k]
			local face = (m.p[b] - m.p[a]):Cross(m.p[c] - m.p[a])
			if face:Dot(out[(r - 1) * n + k]) < 0 then
				b, d = d, b
			end
			table.insert(m.f, { a, b, c })
			table.insert(m.f, { a, c, d })
			table.insert(m.c, colour)
			table.insert(m.c, colour)
		end
	end
end

local function toPiece(m: Mesh): MuscleGear.Piece
	local points: { number }, faces: { number }, colours: { string }, follow: { { number } } = {}, {}, {}, {}
	local to: { [number]: number } = {}
	for f, face in ipairs(m.f) do
		local colour = table.find(colours, m.c[f])
		if colour == nil then
			table.insert(colours, m.c[f])
			colour = #colours
		end
		for k = 1, 3 do
			local id = face[k]
			if to[id] == nil then
				local p = m.p[id]
				table.insert(points, p.X)
				table.insert(points, p.Y)
				table.insert(points, p.Z)
				table.insert(follow, m.follow[id])
				to[id] = #follow - 1
			end
			table.insert(faces, to[id])
		end
		table.insert(faces, (colour :: number) - 1)
	end
	return { points = points, faces = faces, colours = colours, follow = follow }
end

type Fit = { piece: MuscleGear.Piece, joints: { string }, helpers: { [string]: MuscleGear.Helper } }

-- One sleeve, from the shirt's: wide, cut at mid forearm, with a turned-back cuff.
local function sleeve(cloth: Fit, shoulder: Vector3, elbow: Vector3, wrist: Vector3, size: number, robe: boolean): Fit
	local CUFF_EASE = if robe then ROBE.cuffEase else CUFF_EASE
	local CUFF_BACK = if robe then ROBE.cuffBack else CUFF_BACK
	local m = read(cloth.piece, { Trim = true })
	local upper, lower = elbow - shoulder, wrist - elbow
	local upperLong, lowerLong = upper.Magnitude, lower.Magnitude
	-- (how far down the arm, and the nearest place on its middle line)
	local function onArm(p: Vector3): (number, Vector3)
		local bend = (upper.Unit + lower.Unit).Unit
		if (p - elbow):Dot(bend) < 0 then
			local s = (p - shoulder):Dot(upper.Unit)
			return s, shoulder + upper.Unit * s
		end
		local s = (p - elbow):Dot(lower.Unit)
		return upperLong + s, elbow + lower.Unit * s
	end
	local stop = upperLong + (if robe then ROBE.sleeveTo else SLEEVE_TO) * lowerLong
	m = clip(m, function(p)
		return stop - onArm(p)
	end)
	local moved: { [number]: boolean } = {}
	local way = normals(m)
	for _, face in ipairs(m.f) do
		for k = 1, 3 do
			local id = face[k]
			if not moved[id] then
				moved[id] = true
				local s, middle = onArm(m.p[id])
				local out = m.p[id] - middle
				local ease = SLEEVE_EASE + (CUFF_EASE - SLEEVE_EASE) * smooth(s / stop)
				-- (over the shoulder's cap the cloth goes straight off the skin, down the arm away from its middle)
				local dir = if s < 0.12 or out.Magnitude < 0.02 then way[id] else out.Unit
				m.p[id] += dir * ease
			end
		end
	end
	local rim = chains(m, function(a, b)
		return onArm(a) > stop - 0.03 and onArm(b) > stop - 0.03
	end)[1]
	if rim and #rim >= 6 then
		local n = 26
		local ring, follow = even(m, rim, n, true)
		ring = soften(ring, 1, true)
		local back = -lower.Unit
		local rows: { { Vector3 } } = { {}, {}, {}, {}, {} }
		local outs: { Vector3 } = {}
		-- (how far out the sleeve itself reaches beside a place on the cuff: the cuff lies on it, never under it)
		local list: { Vector3 } = {}
		for id in pairs(moved) do
			if onArm(m.p[id]) > stop - (CUFF_BACK + 0.15) * size then
				table.insert(list, m.p[id])
			end
		end
		local function sleeveOut(p: Vector3): (Vector3, number, Vector3)
			local s, middle = onArm(p)
			local out = (p - middle).Unit
			local far = 0
			for _, q in ipairs(list) do
				local sq, mq = onArm(q)
				local d = q - mq
				if math.abs(sq - s) < 0.09 * size and d.Unit:Dot(out) > 0.93 then
					far = math.max(far, d.Magnitude)
				end
			end
			return middle, math.max(far, (p - middle).Magnitude * 0.6), out
		end
		for k = 1, n do
			local _, middle = onArm(ring[k])
			local out = (ring[k] - middle).Unit
			rows[1][k] = ring[k] - out * 0.05 + back * 0.16 * size -- (up inside)
			rows[2][k] = ring[k] - out * 0.012 - back * 0.012
			rows[3][k] = ring[k] + out * 0.040 - back * 0.012
			local m4, r4, o4 = sleeveOut(ring[k] + back * CUFF_BACK * size * 0.5)
			local m5, r5, o5 = sleeveOut(ring[k] + back * CUFF_BACK * size)
			rows[4][k] = m4 + o4 * (r4 + 0.055)
			rows[5][k] = m5 + o5 * (r5 + 0.040)
		end
		rows[3] = soften(rows[3], 1, true)
		rows[4], rows[5] = soften(rows[4], 2, true), soften(rows[5], 2, true)
		for r = 1, 4 do
			for k = 1, n do
				local _, middle = onArm(ring[k])
				local out = (ring[k] - middle).Unit
				table.insert(outs, if r == 1 then -out elseif r == 2 then lower.Unit else out)
			end
		end
		strip(m, rows, follow, "Lining", true, outs)
	end
	return { piece = toPiece(m), joints = cloth.joints, helpers = cloth.helpers }
end

-- The places of some body pieces' skin, in the body's rest frame.
function MuscleCoat.skin(body: Instance, rest: { [string]: CFrame }, names: { string }): { Vector3 }
	local out: { Vector3 } = {}
	for _, name in ipairs(names) do
		local part, at = body:FindFirstChild(name), rest[name]
		if part and part:IsA("MeshPart") and at then
			local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
			local grow = if part.MeshSize.Magnitude > 0 then part.Size / part.MeshSize else Vector3.one
			for _, id in ipairs(em:GetVertices()) do
				table.insert(out, at:PointToWorldSpace(em:GetPosition(id) * grow))
			end
			em:Destroy()
		end
	end
	return out
end

--[[
	The coat for one body. `top` is the shirt's body (MuscleGearFit.top, "LongSleeve", "loose"), `sleeves` its two sleeves
	(MuscleGearLimbs.sleeve), `under` the clothes it goes over (each its points and how far it stands past them), `skin`
	the places of the hips' and legs' skin, `arms` each arm's shoulder, elbow and wrist, `seed` the fringe's own pattern.
]]
function MuscleCoat.fit(top: Fit, sleeves: { Left: Fit, Right: Fit }, jointAt: { [string]: Vector3 },
	arms: { [string]: { Vector3 } }, under: { { points: { number }, past: number } }, legs: { Vector3 }, cut: string?): Coat?
	local rng = Random.new(1907)
	local robe = cut == "Robe"
	local aura = cut == "Aura"
	local FLARE = if robe then ROBE.flare elseif aura then AURA.flare else FLARE
	local waist = jointAt.Waist.Y
	local neck = jointAt.Neck.Y
	local size = math.max(neck - waist, 0.5) / 1.84
	local m = read(top.piece, { Trim = true })
	if #m.f == 0 then
		return nil
	end
	local cz, count = 0, 0
	for _, p in ipairs(m.p) do
		if math.abs(p.Y - (waist + 0.5 * size)) < 0.4 * size then
			cz += p.Z
			count += 1
		end
	end
	cz /= math.max(count, 1)
	-- WHAT IT GOES OVER: how far out the clothes under it reach, by direction and height
	local TURNS, STEP = 48, 0.10
	local reach: { [number]: number } = {}
	local function cell(angle: number, y: number): number
		return math.floor(y / STEP) * 64 + math.floor((angle / (2 * math.pi)) * TURNS) % TURNS
	end
	for _, one in ipairs(under) do
		for i = 1, #one.points, 3 do
			local x, y, z = one.points[i], one.points[i + 1], one.points[i + 2] - cz
			local key = cell(math.atan2(x, z), y)
			reach[key] = math.max(reach[key] or 0, math.sqrt(x * x + z * z) + one.past)
		end
	end
	local function need(angle: number, y: number): number
		local most = 0
		for dy = -2, 2 do
			for da = -1, 1 do
				local r = reach[cell(angle + da * 2 * math.pi / TURNS, y + dy * STEP)]
				if r then
					most = math.max(most, r - math.max(0, math.abs(dy) - 1) * 0.02)
				end
			end
		end
		return most
	end
	local armpit = arms.Left[1].Y - 0.42 * size
	do
		local way = normals(m)
		for i, p in ipairs(m.p) do
			local at = p + way[i] * SHELL_EASE
			if at.Y < armpit then
				local flat = Vector3.new(at.X, 0, at.Z - cz)
				local r = flat.Magnitude
				local want = need(math.atan2(flat.X, flat.Z), at.Y) + UNDER_CLEAR
				if want > r and r > 0.05 then
					local more = (want - r) * smooth((armpit - at.Y) / (0.25 * size))
					at += flat.Unit * more
				end
			end
			m.p[i] = at
		end
		-- (above the armpits: off the straps, straight out from the cloth; the round measure above does not reach there)
		local NEAR = 0.16
		local by: { [Vector3]: { Vector3 } } = {}
		local past: { [Vector3]: number } = {}
		for _, one in ipairs(under) do
			for i = 1, #one.points, 3 do
				local u = Vector3.new(one.points[i], one.points[i + 1], one.points[i + 2])
				if u.Y > armpit - 0.35 * size then
					local key = Vector3.new(math.floor(u.X / NEAR), math.floor(u.Y / NEAR), math.floor(u.Z / NEAR))
					local list = by[key]
					if list == nil then
						list = {}
						by[key] = list
					end
					table.insert(list, u)
					past[u] = math.max(past[u] or 0, one.past)
				end
			end
		end
		local function offStraps()
			local out = normals(m)
			local push = table.create(#m.p, 0)
			for i, p in ipairs(m.p) do
				if p.Y > armpit - 0.30 * size then
					local cx, cy, cz_ = math.floor(p.X / NEAR), math.floor(p.Y / NEAR), math.floor(p.Z / NEAR)
					for dx = -1, 1 do
						for dy = -1, 1 do
							for dz = -1, 1 do
								for _, u in ipairs(by[Vector3.new(cx + dx, cy + dy, cz_ + dz)] or {}) do
									local d = u - p
									local high = d:Dot(out[i])
									if (d - out[i] * high).Magnitude < NEAR then
										push[i] = math.max(push[i], high + past[u] + UNDER_CLEAR)
									end
								end
							end
						end
					end
				end
			end
			for i, p in ipairs(m.p) do
				if push[i] > 0 then
					-- (none at the neck's edge: the collar lies over the straps there, and a pushed edge gave it lumps)
					local share = smooth((neck - 0.12 * size - p.Y) / (0.16 * size))
					m.p[i] = p + out[i] * math.min(push[i], 0.25 * size) * share
				end
			end
		end
		offStraps()
		-- (thick cloth goes straight over the hollows of a trained back: evened out, never in, only out)
		local beside: { { [number]: boolean } } = {}
		for i = 1, #m.p do
			beside[i] = {}
		end
		for _, face in ipairs(m.f) do
			for k = 1, 3 do
				local a, b = face[k], face[k % 3 + 1]
				beside[a][b], beside[b][a] = true, true
			end
		end
		for _ = 1, 10 do
			local new = table.clone(m.p)
			for i, p in ipairs(m.p) do
				local share = smooth((p.Z - cz - 0.02) / 0.25) * smooth((neck - 0.05 * size - p.Y) / (0.25 * size))
				if share > 0 then
					local sum, n = Vector3.zero, 0
					for j in pairs(beside[i]) do
						sum += m.p[j]
						n += 1
					end
					if n >= 5 then
						local move = (sum / n - p) * 0.6 * share
						local out = Vector3.new(p.X, 0, p.Z - cz)
						if out.Magnitude > 0.05 then
							local along = move:Dot(out.Unit)
							new[i] = p + move - out.Unit * math.min(along, 0) * 0.8
						end
					end
				end
			end
			m.p = new
		end
		offStraps()
	end
	task.wait()
	-- OPEN DOWN THE FRONT, and cut level at the waist, where the skirt starts
	local cutY = waist + 0.03 * size
	local function openAt(y: number): number
		if robe then
			local up = ((y - waist) / (neck - waist) - 0.50) / 0.46
			return if up <= 0 then -1 else 0.36 * size * math.min(up, 1) -- (closed below the crossing)
		end
		return (OPEN_WAIST + (OPEN_CHEST - OPEN_WAIST) * smooth((y - waist) / (1.1 * size))) * size
	end
	-- (the robe crosses left over right: below the crossing its collar runs on down to the wearer's right hip)
	local function middleAt(y: number): number
		return if robe then 0.46 * size * math.clamp(0.50 - (y - waist) / (neck - waist), 0, 0.5) / 0.5 else 0
	end
	m = clip(m, function(p)
		return if p.Z > cz then 1 else math.abs(p.X) - openAt(p.Y)
	end)
	m = clip(m, function(p)
		return p.Y - cutY
	end)
	-- (the shell's reach at the waist, by direction: the skirt's first row lies on it)
	local waistAt: { [number]: number } = {}
	for _, face in ipairs(m.f) do
		for k = 1, 3 do
			local p = m.p[face[k]]
			if p.Y < cutY + 0.10 * size then
				local key = math.floor(math.atan2(p.X, p.Z - cz) / (2 * math.pi) * TURNS) % TURNS
				waistAt[key] = math.max(waistAt[key] or 0, Vector3.new(p.X, 0, p.Z - cz).Magnitude)
			end
		end
	end
	local function waistReach(angle: number): number
		local at = angle / (2 * math.pi) * TURNS - 0.5
		local low = math.floor(at)
		local sum, share = 0, 0
		for d = -2, 3 do
			local r = waistAt[(low + d) % TURNS]
			if r then
				local w = math.max(0.02, 1 - math.abs(at - (low + d)) / 2.2)
				sum += r * w
				share += w
			end
		end
		return if share > 0 then sum / share else 0.8 * size
	end

	-- THE COLLAR AND LAPELS: along the whole opening, from one side of the waist round the neck to the other
	local used: { [number]: boolean } = {}
	for _, face in ipairs(m.f) do
		used[face[1]], used[face[2]], used[face[3]] = true, true, true
	end
	local shellPoints: { number } = {}
	for id in pairs(used) do
		table.insert(shellPoints, id)
	end
	local shellWay = normals(m)
	local edge = chains(m, function(a, b)
		return a.Y > cutY + 0.02 or b.Y > cutY + 0.02
	end)[1]
	if edge == nil or #edge < 12 then
		return nil
	end
	local EDGE_N = 96
	local line, lineFollow = even(m, edge, EDGE_N, false)
	line = soften(line, if robe then 2 else 8, false)
	local function nearest(p: Vector3): (Vector3, Vector3)
		local best, bestD = shellPoints[1], math.huge
		for _, id in ipairs(shellPoints) do
			local d = m.p[id] - p
			local dd = d:Dot(d)
			if dd < bestD then
				best, bestD = id, dd
			end
		end
		local n = shellWay[best]
		return p - n * (p - m.p[best]):Dot(n), n
	end
	local CROSS_N = 18 -- (the robe: this many of the collar's places are the run from the crossing down to the hip)
	if robe then
		-- (the opening's edge is one loop round the neck: it starts at the bottom of the V and goes up the wearer's left)
		local low = 1
		for k = 2, EDGE_N do
			if line[k].Y < line[low].Y and line[k].Z < cz then
				low = k
			end
		end
		local left = line[(low + 5) % EDGE_N + 1].X < line[(low - 7) % EDGE_N + 1].X
		local points: { Vector3 }, follows: { any } = {}, {}
		local foot = line[low]
		for k = 1, CROSS_N do
			local y = waist + 0.05 * size + (foot.Y - waist - 0.05 * size) * (k - 1) / CROSS_N
			local p = nearest(Vector3.new(middleAt(y), y, foot.Z))
			local best, bestD = shellPoints[1], math.huge
			for _, id in ipairs(shellPoints) do
				local d = (m.p[id] - p).Magnitude
				if d < bestD then
					best, bestD = id, d
				end
			end
			points[k], follows[k] = p, m.follow[best]
		end
		for k = CROSS_N + 1, EDGE_N do
			local at = math.floor((k - CROSS_N - 1) / (EDGE_N - CROSS_N - 1) * (EDGE_N - 1) + 0.5)
			local id = (low - 1 + (if left then at else -at)) % EDGE_N + 1
			points[k], follows[k] = line[id], lineFollow[id]
		end
		-- (the under side runs on a little way beneath the upper one)
		local tip, before = foot, points[EDGE_N - 6]
		for k = EDGE_N - 3, EDGE_N do
			points[k] = nearest(tip + (tip - before).Unit * (k - EDGE_N + 4) * 0.022 * size)
			follows[k] = follows[EDGE_N - 4]
		end
		line, lineFollow = soften(points, 2, false), follows
	end
	do
		local lift: { Vector3 }, into: { Vector3 } = {}, {}
		for k = 1, EDGE_N do
			local _, n = nearest(line[k])
			local along = line[math.min(k + 1, EDGE_N)] - line[math.max(k - 1, 1)]
			local t = n:Cross(along)
			t = if t.Magnitude > 1e-6 then t.Unit else Vector3.xAxis
			-- (into the cloth: away from the opening's middle line)
			local middle = Vector3.new(if robe and k <= CROSS_N + 4 then line[k].X + 1 else 0, line[k].Y, line[k].Z)
			if line[k].Y > neck - 0.25 * size then
				middle = Vector3.new(0, line[k].Y + 0.3, cz)
			end
			if t:Dot(line[k] - middle) < 0 then
				t = -t
			end
			lift[k], into[k] = n, t
		end
		lift, into = soften(lift, 4, false), soften(into, 4, false)
		local rows: { { Vector3 } } = { {}, {}, {}, {}, {}, {}, {} }
		local outs: { Vector3 } = {}
		for k = 1, EDGE_N do
			local p, n, t = line[k], lift[k].Unit, into[k].Unit
			local up = smooth((p.Y - (neck - 0.45 * size)) / (0.40 * size)) -- (1 round the neck, 0 at the chest)
			-- (the lapel: from nothing at the waist to a point high on the chest, then a notch, then the collar)
			local high = (p.Y - waist) / (neck - waist)
			local lapel = 0.04 + (LAPEL - 0.04) * smooth(high / 0.70) ^ 0.8
			local wide = lapel * (1 - smooth((high - 0.70) / 0.035)) + COLLAR * 0.62 * smooth((high - 0.70) / 0.035)
			if robe then
				wide, up = ROBE.collar, 0
				p -= t * 0.030 * size
				if k < EDGE_N / 2 and p.Z < cz then
					p += n * 0.045 -- (the upper side lies over the under side at the crossing)
				end
			end
			wide = if robe then wide * size else (wide + (COLLAR * 1.15 - COLLAR * 0.62) * smooth((high - 0.735) / 0.05) * math.max(up, 0.6)) * size
			local stand = 0.12 * up * size
			local third, thirdWay = nearest(p + t * wide * 0.33)
			local half, halfWay = nearest(p + t * wide * 0.67)
			local whole, wholeWay = nearest(p + t * wide)
			rows[1][k] = p - n * 0.045 + t * 0.10 * size
			rows[2][k] = p - n * 0.020
			rows[3][k] = p + n * 0.030 + Vector3.new(0, stand, 0)
			rows[4][k] = third + thirdWay * 0.085 + Vector3.new(0, stand * 0.9, 0)
			rows[5][k] = half + halfWay * 0.090 + Vector3.new(0, stand * 0.45, 0)
			rows[6][k] = whole + wholeWay * 0.070
			rows[7][k] = whole + wholeWay * 0.004 - t * 0.02
		end
		if robe then
			-- (the collar ends under the sash)
			for r = 1, 7 do
				for k, p in ipairs(rows[r]) do
					rows[r][k] = Vector3.new(p.X, math.max(p.Y, waist + 0.06 * size), p.Z)
				end
			end
		end
		for r = 1, 7 do
			-- (the outer edge lies over a trained chest's bumps: evened out more, or the lapel's edge goes in waves)
			rows[r] = soften(rows[r], if r >= 4 then 7 else 3, false)
		end
		for r = 1, 6 do
			for k = 1, EDGE_N do
				local n, t = lift[k].Unit, into[k].Unit
				table.insert(outs, if r == 1 then -n elseif r == 2 then -t elseif r == 6 then t else n)
			end
		end
		strip(m, rows, lineFollow, if robe then "Rope" else "Lining", false, outs)
	end
	task.wait()

	-- THE SKIRT
	local joints = table.clone(top.joints)
	local hips = table.find(joints, "LowerTorso")
	if hips == nil then
		table.insert(joints, "LowerTorso")
		hips = #joints
	end
	local hipJoint = (hips :: number) - 1
	local knee = jointAt.LeftKnee.Y
	local endY = knee * (1 - (if robe then ROBE.leg elseif aura then AURA.leg else SKIRT_LEG))
	local startY = cutY + 0.07 * size
	if aura then
		startY = waist - 0.46 * size -- (under the belt)
		m = { p = {}, follow = {}, f = {}, c = {} }
	end
	local long = startY - endY
	local function direction(angle: number): Vector3
		return Vector3.new(math.sin(angle), 0, math.cos(angle)) -- (0 = straight behind)
	end
	-- (how far out the legs, the hips and the clothes on them reach in each direction, row by row, never less than above)
	local rowsAt: { number } = {}
	for r = 1, SKIRT_ROWS do
		rowsAt[r] = startY - long * ((r - 1) / (SKIRT_ROWS - 1)) ^ 1.15
	end
	local solid: { { { number } } } = {}
	for r = 1, SKIRT_ROWS do
		solid[r] = {}
	end
	local function take(x: number, y: number, z: number, past: number)
		for r = 1, SKIRT_ROWS do
			local tall = if r < SKIRT_ROWS then rowsAt[r] - rowsAt[r + 1] else 0.2
			if math.abs(y - rowsAt[r]) <= tall then
				table.insert(solid[r], { x, z - cz, past })
			end
		end
	end
	for i = 1, #legs, 2 do
		take(legs[i].X, legs[i].Y, legs[i].Z, 0.03)
	end
	for _, one in ipairs(under) do
		for i = 1, #one.points, 3 do
			take(one.points[i], one.points[i + 1], one.points[i + 2], one.past)
		end
	end
	task.wait()
	local outer: { { Vector3 } }, inner: { { Vector3 } } = {}, {}
	local rowFollow: { { { number } } } = {}
	local last = table.create(SKIRT_K, 0)
	local base = #joints
	for _, level in ipairs({ "A", "B" }) do
		for _, name in ipairs(PANELS) do
			table.insert(joints, "Coat" .. name .. level)
		end
	end
	local angleAt: { { number } } = {}
	for r = 1, SKIRT_ROWS do
		local y = rowsAt[r]
		local t = (startY - y) / long
		outer[r], inner[r], rowFollow[r], angleAt[r] = {}, {}, {}, {}
		local rFront = waistReach(math.pi)
		local gap = if robe then -0.10 elseif aura then 0.42 + 0.34 * t else math.asin(math.clamp((openAt(waist) + 0.10 * t * size) / math.max(rFront, 0.3), 0.1, 0.9))
		for k = 1, SKIRT_K do
			local u = -1 + 2 * (k - 1) / (SKIRT_K - 1)
			local angle = u * (math.pi - gap)
			local d = direction(angle)
			angleAt[r][k] = angle
			local r0 = waistReach(angle) + 0.012
			local far = 0
			for _, one in ipairs(solid[r]) do
				local along = one[1] * d.X + one[2] * d.Z
				if along > 0 then
					far = math.max(far, along + one[3])
				end
			end
			local own = far + UNDER_CLEAR
			local radius
			if r == 1 then
				radius = if aura then own + 0.01 else r0
			else
				local drop = rowsAt[r - 1] - y
				radius = math.max(last[k] + FLARE * drop, if aura then own else r0 + (own - r0) * smooth(t / 0.10))
			end
			last[k] = radius
			-- (folds: none at the waist, deep at the hem, never inward)
			local fold = 0.5 + 0.5 * math.sin(u * math.pi * 7 + 0.6 * math.sin(u * 5)) * (0.75 + 0.25 * math.sin(u * 11 + 1))
			local at = radius + fold * 0.20 * size * smooth(t * 1.25)
			if robe then
				-- (pressed pleats: a sharp edge, then a flat, from just under the sash)
				local along = (u * 0.5 + 0.5) * ROBE.pleats % 1
				at = radius + (if along < 0.25 then along / 0.25 else 1 - (along - 0.25) / 0.75) * (0.05 + 0.08 * t) * size * smooth(t / 0.06)
				-- (its two front edges cross: the left one lies over the right one, all the way down)
				-- (only from below the sash: under it both lie flat)
				at += (0.09 * smooth((u - 0.80) / 0.12) - 0.02 * smooth((-u - 0.88) / 0.08)) * size * smooth((startY - y - 0.20 * size) / (0.35 * size))
			end
			local y = y
			if aura then
				at = radius + fold * 0.09 * size * smooth(t * 1.25)
				-- (tongues: long and short ones by turns, all leaning one way; the top edge licks up a little too)
				local along = (u * 0.5 + 0.5) * AURA.teeth
				local which = math.floor(along)
				local tooth = along - which
				tooth = if tooth < 0.62 then tooth / 0.62 else (1 - tooth) / 0.38
				local reachDown = 0.62 + tooth ^ 1.25 * (if which % 2 == 0 then 0.52 else 0.30)
				y = startY - (startY - y) * (1 + (reachDown - 1) * smooth(t * 1.1)) + (1 - tooth) * 0.16 * size * smooth(1 - t * 8)
			end
			outer[r][k] = Vector3.new(d.X * at, y, cz + d.Z * at)
			inner[r][k] = Vector3.new(d.X * (at - LINING_IN), y, cz + d.Z * (at - LINING_IN))
			-- (which joints carry it)
			local left, share = 1, 0
			for q = 1, #PANELS - 1 do
				if u >= PANEL_AT[q] then
					left = q
					share = math.clamp((u - PANEL_AT[q]) / (PANEL_AT[q + 1] - PANEL_AT[q]), 0, 1)
				end
			end
			share = smooth(share)
			local a: { number } = { base + left - 1, 1 - share, base + math.min(left, 4), share }
			local b: { number } = { base + 5 + left - 1, 1 - share, base + 5 + math.min(left, 4), share }
			local row = blend({ hipJoint, 1 }, a, smooth((t - 0.03) / 0.16))
			rowFollow[r][k] = blend(row, b, smooth((t - 0.40) / 0.25))
		end
	end
	local function skirtLayer(rows: { { Vector3 } }, colour: string, outward: number)
		local ids: { { number } } = {}
		for r = 1, SKIRT_ROWS do
			ids[r] = {}
			for k = 1, SKIRT_K do
				table.insert(m.p, rows[r][k])
				table.insert(m.follow, rowFollow[r][k])
				ids[r][k] = #m.p
			end
		end
		for r = 1, SKIRT_ROWS - 1 do
			for k = 1, SKIRT_K - 1 do
				local a, b, c, d = ids[r][k], ids[r][k + 1], ids[r + 1][k + 1], ids[r + 1][k]
				local face = (m.p[b] - m.p[a]):Cross(m.p[c] - m.p[a])
				if face:Dot(direction(angleAt[r][k])) * outward < 0 then
					b, d = d, b
				end
				table.insert(m.f, { a, b, c })
				table.insert(m.f, { a, c, d })
				table.insert(m.c, colour)
				table.insert(m.c, colour)
			end
		end
		return ids
	end
	local outIds = skirtLayer(outer, "Main", 1)
	local inIds = skirtLayer(inner, "Lining", -1)
	local function flat(a: number, b: number, c: number, colour: string)
		table.insert(m.f, { a, b, c })
		table.insert(m.c, colour)
	end
	for r = 1, SKIRT_ROWS - 1 do -- (the front edges closed)
		for _, k in ipairs({ 1, SKIRT_K }) do
			flat(outIds[r][k], outIds[r + 1][k], inIds[r + 1][k], "Lining")
			flat(outIds[r][k], inIds[r + 1][k], inIds[r][k], "Lining")
		end
	end
	-- (a drum major's hem: whole, two thick brass cords round it, one more up each front edge)
	if cut == "Major" or robe then
		for k = 1, SKIRT_K - 1 do
			local o1, o2, i1, i2 = outIds[SKIRT_ROWS][k], outIds[SKIRT_ROWS][k + 1], inIds[SKIRT_ROWS][k], inIds[SKIRT_ROWS][k + 1]
			flat(o1, i2, i1, "Lining")
			flat(o1, o2, i2, "Lining")
		end
		local SHAPE = { { -0.050, -0.012 }, { -0.036, 0.040 }, { 0.012, 0.052 }, { 0.050, -0.012 } }
		local function spotAt(r: number, k: number, up: number): (Vector3, { number })
			local a, b = outer[r][k], outer[r - 1][k]
			local t = math.clamp(up / math.max((a - b).Magnitude, 1e-3), 0, 1)
			return a:Lerp(b, t), blend(rowFollow[r][k], rowFollow[r - 1][k], t)
		end
		for _, up in ipairs(if robe then {} else { 0.03, 0.21 }) do
			local rows: { { Vector3 } } = { {}, {}, {}, {} }
			local follow: { { number } }, outs: { Vector3 } = {}, {}
			for k = 1, SKIRT_K do
				local d = direction(angleAt[SKIRT_ROWS][k])
				local p, carried = spotAt(SKIRT_ROWS, k, up * size)
				for q, shape in ipairs(SHAPE) do
					rows[q][k] = p + d * (shape[2] * size) - Vector3.new(0, shape[1] * size, 0)
				end
				follow[k] = carried
			end
			for _ = 1, 3 do
				for k = 1, SKIRT_K do
					table.insert(outs, direction(angleAt[SKIRT_ROWS][k]))
				end
			end
			strip(m, rows, follow, "Rope", false, outs)
		end
		for _, k in ipairs(if robe then {} else { 1, SKIRT_K }) do
			local rows: { { Vector3 } } = { {}, {}, {}, {} }
			local follow: { { number } }, outs: { Vector3 } = {}, {}
			local inward = if k == 1 then 2 else SKIRT_K - 1
			for r = 1, SKIRT_ROWS do
				local d = direction(angleAt[r][k])
				local along = (outer[r][inward] - outer[r][k]).Unit
				for q, shape in ipairs(SHAPE) do
					rows[q][r] = outer[r][k] + along * ((0.05 + shape[1]) * size) + d * (shape[2] * size)
				end
				follow[r] = rowFollow[r][k]
			end
			for _ = 1, 3 do
				for r = 1, SKIRT_ROWS do
					table.insert(outs, direction(angleAt[r][k]))
				end
			end
			strip(m, rows, follow, "Rope", false, outs)
		end
	else
		-- (the torn hem: tongues of cloth, long and short, some reaching two columns)
		local k = 1
		while k < SKIRT_K do
			local wide = math.min(rng:NextInteger(1, 2), SKIRT_K - k)
			local a, b = outIds[SKIRT_ROWS][k], outIds[SKIRT_ROWS][k + wide]
			local middle = (m.p[a] + m.p[b]) / 2 + (m.p[b] - m.p[a]) * rng:NextNumber(-0.28, 0.28)
			local tip = middle - Vector3.new(0, rng:NextNumber(0.10, 0.34) * size, 0)
			table.insert(m.p, tip)
			table.insert(m.follow, rowFollow[SKIRT_ROWS][k])
			local tipId = #m.p
			flat(a, b, tipId, "Main")
			for q = k, k + wide - 1 do
				local o1, o2 = outIds[SKIRT_ROWS][q], outIds[SKIRT_ROWS][q + 1]
				local i1, i2 = inIds[SKIRT_ROWS][q], inIds[SKIRT_ROWS][q + 1]
				flat(o1, i2, i1, "Lining")
				flat(o1, o2, i2, "Lining")
				if wide > 1 then
					flat(o1, o2, tipId, "Main")
				end
			end
			k += wide
		end
	end
	-- (the skirt goes on up inside the shell, so a bent back never opens a gap at the waist)
	do
		local rows: { { Vector3 } } = { {}, {} }
		local follow: { { number } }, outs: { Vector3 } = {}, {}
		for k = 1, SKIRT_K do
			local d = direction(angleAt[1][k])
			local p = outer[1][k]
			rows[1][k] = p + Vector3.new(0, 0.20 * size, 0) - d * 0.045
			rows[2][k] = p
			follow[k] = { hipJoint, 1 }
			outs[k] = d
		end
		strip(m, rows, follow, "Main", false, outs)
	end
	-- (a rope drawn through the waist at the back, over the join)
	if aura then
		-- (nothing round the waist: the belt and its own aura are there)
	elseif not robe then
		local n = 40
		local ropeTo = math.pi - math.asin(math.clamp(openAt(waist) / math.max(waistReach(math.pi), 0.3), 0.1, 0.9)) - 0.04
		local rows: { { Vector3 } } = { {}, {}, {}, {}, {} }
		local follow: { { number } }, outs: { Vector3 } = {}, {}
		for k = 1, n do
			local angle = (-1 + 2 * (k - 1) / (n - 1)) * ropeTo
			local d = direction(angle)
			local r = waistReach(angle)
			for q, shape in ipairs({ { -0.055, -0.01 }, { -0.045, 0.045 }, { 0, 0.070 }, { 0.045, 0.045 }, { 0.055, -0.01 } }) do
				local at = r + shape[2]
				rows[q][k] = Vector3.new(d.X * at, startY - 0.015 * size - shape[1] * size, cz + d.Z * at)
			end
			follow[k] = { hipJoint, 1 }
		end
		for _ = 1, 4 do
			for k = 1, n do
				table.insert(outs, direction((-1 + 2 * (k - 1) / (n - 1)) * ropeTo))
			end
		end
		strip(m, rows, follow, "Rope", false, outs)
	else
		-- (a wide white sash, closed all the way round; its bow and two tails at the middle of the front)
		local n = 48
		local tall = 0.17 * size
		local rows: { { Vector3 } } = { {}, {}, {}, {}, {}, {} }
		local follow: { { number } }, outs: { Vector3 } = {}, {}
		local function out(angle: number, y: number): number
			return math.max(waistReach(angle), need(angle, y) + UNDER_CLEAR)
		end
		for k = 1, n do
			local angle = -math.pi + 2 * math.pi * (k - 1) / n
			local d = direction(angle)
			local r = out(angle, startY)
			for q, shape in ipairs({ { -1, 0.02 }, { -0.94, 0.125 }, { -0.12, 0.145 }, { 0.12, 0.130 }, { 0.94, 0.145 }, { 1, 0.03 } }) do
				local at = r + shape[2]
				rows[q][k] = Vector3.new(d.X * at, startY + 0.02 * size - shape[1] * tall, cz + d.Z * at)
			end
			follow[k] = { hipJoint, 1 }
		end
		for _ = 1, 5 do
			for k = 1, n do
				table.insert(outs, direction(-math.pi + 2 * math.pi * (k - 1) / n))
			end
		end
		strip(m, rows, follow, "Rope", true, outs)
		local turn = math.pi
		local d = direction(turn)
		local side = Vector3.new(-d.Z, 0, d.X)
		local face = out(turn, startY) + 0.15
		local knot = Vector3.new(d.X * face, startY, cz + d.Z * face)
		-- (a flat piece of cloth as a closed strip: its middle line, half its width at each place)
		local function piece(places: { Vector3 }, half: { number }, across: Vector3, thick: number)
			local around: { { Vector3 } } = {}
			local rides: { { number } }, ways: { Vector3 } = {}, {}
			for q = 1, 4 do
				around[q] = {}
			end
			for k, p in ipairs(places) do
				around[1][k] = p - across * half[k] + d * thick
				around[2][k] = p + across * half[k] + d * thick
				around[3][k] = p + across * half[k] - d * thick
				around[4][k] = p - across * half[k] - d * thick
				rides[k] = { hipJoint, 1 }
			end
			for _, way in ipairs({ d, across, -d }) do
				for _ = 1, #places do
					table.insert(ways, way)
				end
			end
			strip(m, around, rides, "Rope", false, ways)
		end
		local down = Vector3.new(0, -1, 0)
		-- (the knot sits on the sash; the loops hang out and down below it, where the white shows on the black)
		piece({ knot + d * 0.05 - down * 0.15 * size, knot + d * 0.12, knot + d * 0.06 + down * 0.21 * size }, { 0.09 * size, 0.12 * size, 0.09 * size }, side, 0.06)
		knot += down * 0.14 * size
		for _, way in ipairs({ -1, 1 }) do
			local reach = side * way
			local slope = (reach * 0.80 + down * 0.60).Unit
			local across = (reach * -0.60 + down * 0.80).Unit
			piece({ knot + d * 0.06, knot + slope * 0.16 * size + d * 0.13, knot + slope * 0.33 * size + d * 0.15, knot + slope * 0.47 * size + d * 0.10, knot + slope * 0.54 * size + d * 0.06 },
				{ 0.045 * size, 0.115 * size, 0.150 * size, 0.115 * size, 0.03 * size }, across, 0.045)
			local long = (if way < 0 then 1.00 else 0.86) * size
			local places, half = {}, {}
			for k = 0, 4 do
				local t = k / 4
				table.insert(places, knot + reach * (0.05 + 0.10 * t) * size + down * long * t + d * (0.03 + 0.19 * t) * size)
				table.insert(half, (0.065 + 0.035 * t) * size)
			end
			piece(places, half, side, 0.022)
		end
	end
	-- the shell's own cloth is called Body on the shirt
	for f, colour in ipairs(m.c) do
		if colour == "Body" then
			m.c[f] = "Main"
		end
	end
	-- the skirt's joints: five round the hips, five round the knees
	local helpers: { [string]: MuscleGear.Helper } = table.clone(top.helpers or {})
	for l, level in ipairs({ "A", "B" }) do
		local y = if level == "A" then startY - 0.12 * long else startY - 0.52 * long
		local r = 1
		while r < SKIRT_ROWS and rowsAt[r + 1] > y do
			r += 1
		end
		for q, name in ipairs(PANELS) do
			local k = math.clamp(math.round((PANEL_AT[q] + 1) / 2 * (SKIRT_K - 1)) + 1, 1, SKIRT_K)
			local p = inner[r][k]
			local d = direction(angleAt[r][k])
			helpers["Coat" .. name .. level] = {
				["in"] = "LowerTorso", half_of = "LowerTorso", at = { p.X, y, p.Z },
				sway = { level = l, x = d.X, z = d.Z, long = if l == 1 then 0.40 * long else 0.48 * long },
			}
		end
	end
	local parts: { MuscleGear.Fit } = { { piece = toPiece(m), joints = joints, helpers = helpers } }
	for _, side in ipairs(if aura then {} else { "Left", "Right" }) do
		local made = sleeve((sleeves :: any)[side], arms[side][1], arms[side][2], arms[side][3], size, robe)
		for c, name in ipairs(made.piece.colours) do
			if name == "Body" then
				made.piece.colours[c] = "Main"
			end
		end
		table.insert(parts, made)
	end
	local piece, all, allHelpers = MuscleGear.join(parts)
	return { piece = piece, joints = all, helpers = allHelpers, triangles = #piece.faces // 4 }
end

return MuscleCoat
