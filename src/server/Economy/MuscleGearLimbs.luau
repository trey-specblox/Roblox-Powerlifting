--!strict
--[[
	MuscleGearLimbs: the gear worn round a LIMB of the muscle body, fitted to that body at run time (GAME_DESIGN §38.2,
	§38.8): knee sleeves, knee wraps and wrist wraps. The torso garments (singlet, shorts) and the belt are
	MuscleGearFit's; this file uses the same idea for tubes round an arm or a leg (2026-12-11, user: refit everything
	for the muscle bodies, "You can publish without fully refitting everything").

	A limb garment is ONE design drawn on whatever body it is given:
	  * OUTLINE: round the limb's own axis (hip to ankle, elbow to the hand), at every DS along it, the CONVEX outline
	    of the limb's pieces as a radius at KF angles; small hollows along the limb are bridged (closing). The garment
	    spans muscles: it never copies the skin.
	  * TUBE: rings of points on that outline plus an ease (the cloth's own thickness), each end rolled into a lip that
	    turns in to the skin, so an open end shows the cloth's thickness, never a paper edge.
	  * JOINTS: the tube crosses a joint (the knee, the wrist). Points above it ride the upper piece, points below the
	    lower one, and the ring at the joint rides a HELPER joint that turns half as far as the lower piece (the same
	    half-turn helper the singlet's seat rides, MuscleGear / client MuscleGearJoints): one smooth bend, no gap.
	  * MARKINGS are colours of the faces, cut along their own lines (clean edges, not stair steps).

	Worn-gear rules (memory "worn-gear-style", user photos 2026-11-13): knee sleeves are ONE thin snug tube from
	mid-thigh to mid-shin, two short accent stripes angled toward the back (one under the top edge, one over the bottom
	edge), a logo low on the front; wrist wraps cover the whole wrist, a wide thick band from the base of the hand well
	up the forearm; knee wraps are a strap wound round the knee, thick and rough. The CENTRAL logos are a later pass
	(decals, with the singlet's chest logo): no empty logo boxes are drawn meanwhile (memory "gear-brand-central").

	Returns pieces in MuscleGear.build's form, plus the joints and helpers MuscleGear.attach wants. Yields (it reads
	the pieces' meshes back). Rest places are the body's (Roblox axes, studs, y up from the floor, facing -Z).
]]

local AssetService = game:GetService("AssetService")

local MuscleGearLimbs = {}

local TAU = 2 * math.pi
local KF = 72 -- angles the outline is read at
local DS = 0.03 -- the outline's rings along the limb
local FILL = 0.06 -- the body's big triangles are filled with points this far apart before its outline is read
local CLOSE = 2 -- rings each side bridged by the closing

export type Cloth = {
	piece: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } },
	joints: { string },
	helpers: { [string]: { ["in"]: string, half_of: string, at: { number }, push: { number }?, pushFrom: number?,
		pushTo: number?, share: number? } },
	triangles: number,
}

type Joints = { [string]: { inChild: Vector3 } }

-- ---------------------------------------------------------------- reading the body

local function piecePoints(part: Instance?, rest: CFrame?): { Vector3 }
	local out: { Vector3 } = {}
	if not (part and part:IsA("MeshPart") and rest) then
		return out
	end
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local grow = if part.MeshSize.Magnitude > 0 then part.Size / part.MeshSize else Vector3.one
	local at: { [number]: Vector3 } = {}
	for _, id in ipairs(em:GetVertices()) do
		local p = rest:PointToWorldSpace(em:GetPosition(id) * grow)
		at[id] = p
		table.insert(out, p)
	end
	for _, face in ipairs(em:GetFaces()) do
		local ids = em:GetFaceVertices(face)
		local pa, pb, pc = at[ids[1]], at[ids[2]], at[ids[3]]
		local n = math.ceil(math.max((pb - pa).Magnitude, (pc - pb).Magnitude, (pa - pc).Magnitude) / FILL)
		if n > 1 then
			for i = 0, n do
				for j = 0, n - i do
					if not ((i == 0 and j == 0) or (i == n and j == 0) or (i == 0 and j == n)) then
						table.insert(out, pa + (pb - pa) * (i / n) + (pc - pa) * (j / n))
					end
				end
			end
		end
	end
	em:Destroy()
	return out
end

-- 2D convex hull (monotone chain); points { x, y }.
local function hull(pts: { { number } }): { { number } }
	table.sort(pts, function(a, b)
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	if #pts < 3 then
		return pts
	end
	local function cross(o, a, b)
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local lower: { { number } }, upper: { { number } } = {}, {}
	for _, p in ipairs(pts) do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do
			table.remove(lower)
		end
		table.insert(lower, p)
	end
	for i = #pts, 1, -1 do
		local p = pts[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do
			table.remove(upper)
		end
		table.insert(upper, p)
	end
	table.remove(lower)
	table.remove(upper)
	for _, p in ipairs(upper) do
		table.insert(lower, p)
	end
	return lower
end

-- The polygon's radius from (cx, cy) along each of the KF angles (0 = +x of the plane, counter-clockwise).
local function radial(poly: { { number } }, cx: number, cy: number): { number }
	local out = table.create(KF, 0)
	local n = #poly
	for k = 0, KF - 1 do
		local a = TAU * k / KF
		local dx, dy = math.cos(a), math.sin(a)
		local best = 0
		for i = 1, n do
			local p, q = poly[i], poly[i % n + 1]
			local x1, y1 = p[1] - cx, p[2] - cy
			local ex, ey = q[1] - cx - x1, q[2] - cy - y1
			local den = dx * ey - dy * ex
			if math.abs(den) >= 1e-9 then
				local t = (x1 * ey - y1 * ex) / den
				local u = (x1 * dy - y1 * dx) / den
				if t > 0 and u >= -1e-6 and u <= 1 + 1e-6 then
					best = math.max(best, t)
				end
			end
		end
		out[k + 1] = best
	end
	return out
end

--[[
	The limb's outline round an axis: `origin` and `down` (unit) give the axis, `front` and `side` (unit, square to it)
	the plane's directions (angle 0 = front, TAU / 4 = side). Rings from s0 to s1 (along `down` from origin). Each
	ring's middle is its outline's own (smoothed along the limb), so the tube follows a limb that is not straight.
]]
type LimbOutline = { s0: number, n: number, cx: { number }, cy: { number }, rows: { { number } } }

local function limbOutline(pts: { Vector3 }, origin: Vector3, down: Vector3, front: Vector3, side: Vector3, s0: number,
	s1: number): LimbOutline?
	local n = math.ceil((s1 - s0) / DS) + 1
	local buckets: { { { number } } } = table.create(n)
	for i = 1, n do
		buckets[i] = {}
	end
	for _, p in ipairs(pts) do
		local d = p - origin
		local s = d:Dot(down)
		local g = (s - s0) / DS
		if g > -1.5 and g < n + 0.5 then
			local x, y = d:Dot(front), d:Dot(side)
			for i = math.max(0, math.ceil(g - 1)), math.min(n - 1, math.floor(g + 1)) do
				table.insert(buckets[i + 1], { x, y })
			end
		end
	end
	local hulls: { { { number } }? } = table.create(n)
	local known: { number } = {}
	for i = 1, n do
		if #buckets[i] >= 6 then
			hulls[i] = hull(buckets[i])
			table.insert(known, i)
		end
	end
	if #known == 0 then
		return nil
	end
	-- (each ring's middle: the middle of its outline's box, then smoothed along the limb)
	local cx, cy = table.create(n, 0), table.create(n, 0)
	for i = 1, n do
		local best = known[1]
		for _, j in ipairs(known) do
			if math.abs(j - i) < math.abs(best - i) then
				best = j
			end
		end
		local h = hulls[best] :: { { number } }
		local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in ipairs(h) do
			x0, x1 = math.min(x0, p[1]), math.max(x1, p[1])
			y0, y1 = math.min(y0, p[2]), math.max(y1, p[2])
		end
		cx[i], cy[i] = (x0 + x1) / 2, (y0 + y1) / 2
		hulls[i] = h
	end
	for _ = 1, 4 do
		local nx, ny = table.clone(cx), table.clone(cy)
		for i = 2, n - 1 do
			nx[i] = (cx[i - 1] + 2 * cx[i] + cx[i + 1]) / 4
			ny[i] = (cy[i - 1] + 2 * cy[i] + cy[i + 1]) / 4
		end
		cx, cy = nx, ny
	end
	local rows: { { number } } = table.create(n)
	for i = 1, n do
		rows[i] = radial(hulls[i] :: { { number } }, cx[i], cy[i])
	end
	-- (closing: a max then a min over CLOSE rings each side bridges short hollows, the back of a knee or a wrist)
	local function window(src: { { number } }, pick: (number, number) -> number): { { number } }
		local out: { { number } } = table.create(n)
		for i = 1, n do
			local row = table.clone(src[math.clamp(i - CLOSE, 1, n)])
			for j = i - CLOSE + 1, i + CLOSE do
				local other = src[math.clamp(j, 1, n)]
				for k = 1, KF do
					row[k] = pick(row[k], other[k])
				end
			end
			out[i] = row
		end
		return out
	end
	local closed = window(window(rows, math.max), math.min)
	for i = 1, n do
		local row = closed[i]
		local out = table.create(KF, 0)
		for k = 1, KF do
			out[k] = math.max(row[k], (row[(k - 2) % KF + 1] + 2 * row[k] + row[k % KF + 1]) / 4)
		end
		closed[i] = out
	end
	return { s0 = s0, n = n, cx = cx, cy = cy, rows = closed }
end

-- (radius, centre x, centre y) at angle `a` and s, interpolated; `reach` = the largest radius within +-reach of a.
local function sample(o: LimbOutline, a: number, s: number, reach: number): (number, number, number)
	local g = math.clamp((s - o.s0) / DS, 0, o.n - 1)
	local i0 = math.min(math.floor(g), o.n - 2)
	local t = g - i0
	local function at(angle: number): number
		local f = ((angle / TAU) % 1) * KF
		local fl = math.floor(f)
		local k0, k1, w = fl % KF, (fl + 1) % KF, f - fl
		local ra = o.rows[i0 + 1][k0 + 1] * (1 - w) + o.rows[i0 + 1][k1 + 1] * w
		local rb = o.rows[i0 + 2][k0 + 1] * (1 - w) + o.rows[i0 + 2][k1 + 1] * w
		return ra * (1 - t) + rb * t
	end
	local r = math.max(at(a - reach), at(a), at(a + reach))
	return r, o.cx[i0 + 1] * (1 - t) + o.cx[i0 + 2] * t, o.cy[i0 + 1] * (1 - t) + o.cy[i0 + 2] * t
end

-- Makes each angle's radius run STRAIGHT along the limb (the upper hull of radius against s): no dips between the
-- bumps of the skin under it (a knee sleeve, user 2026-12-15: "a dent in between").
local function straighten(o: LimbOutline)
	for k = 1, KF do
		local hull: { { number } } = {}
		for i = 1, o.n do
			local p = { (i - 1) * DS, o.rows[i][k] }
			while #hull >= 2 do
				local a, b = hull[#hull - 1], hull[#hull]
				-- (b under the line from a to p: drop it)
				if (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1]) >= 0 then
					table.remove(hull)
				else
					break
				end
			end
			table.insert(hull, p)
		end
		local j = 1
		for i = 1, o.n do
			local s = (i - 1) * DS
			while j < #hull - 1 and hull[j + 1][1] < s do
				j += 1
			end
			local a, b = hull[j], hull[math.min(j + 1, #hull)]
			local t = if b[1] > a[1] then (s - a[1]) / (b[1] - a[1]) else 0
			o.rows[i][k] = math.max(o.rows[i][k], a[2] + (b[2] - a[2]) * math.clamp(t, 0, 1))
		end
	end
end

-- ---------------------------------------------------------------- faces cut along a colour's own line

type UV = { number }
type Poly = { UV }

-- (the parts of each face where field(u, v) > 0, the parts where it is not), cut along field = 0.
local function split(polys: { Poly }, field: (number, number) -> number): ({ Poly }, { Poly })
	local keep: { Poly }, drop: { Poly } = {}, {}
	for _, poly in ipairs(polys) do
		local n = #poly
		local vals = table.create(n, 0)
		local above = 0
		for i = 1, n do
			vals[i] = field(poly[i][1], poly[i][2])
			if vals[i] > 0 then
				above += 1
			end
		end
		if above == n then
			table.insert(keep, poly)
		elseif above == 0 then
			table.insert(drop, poly)
		else
			local aSide: Poly, bSide: Poly = {}, {}
			for i = 1, n do
				local p, q = poly[i], poly[i % n + 1]
				local fp, fq = vals[i], vals[i % n + 1]
				table.insert(if fp > 0 then aSide else bSide, p)
				if (fp > 0) ~= (fq > 0) then
					local lo, hi = 0, 1
					for _ = 1, 16 do
						local m = (lo + hi) / 2
						local fm = field(p[1] + (q[1] - p[1]) * m, p[2] + (q[2] - p[2]) * m)
						if (fm > 0) == (fp > 0) then
							lo = m
						else
							hi = m
						end
					end
					local m = (lo + hi) / 2
					local c = { p[1] + (q[1] - p[1]) * m, p[2] + (q[2] - p[2]) * m }
					table.insert(aSide, c)
					table.insert(bSide, c)
				end
			end
			if #aSide >= 3 then
				table.insert(keep, aSide)
			end
			if #bSide >= 3 then
				table.insert(drop, bSide)
			end
		end
	end
	return keep, drop
end

-- ---------------------------------------------------------------- the tube

--[[
	One tube. `u` runs round (0 .. K, angle = TAU * u / K from the front toward `side`), `v` along the rings of `ringS`
	(their s and how far each stands off the outline). `marks` = { { name, field(angle, s) } }: a face where a field is
	positive takes that colour (first match wins), else "Body". `follow(s)` = the joint weights of a point at s.
]]
type Ring = { s: number, off: number, fixed: number?, scale: number? } -- fixed: a radius of its own (the lip's turn-in to
-- the skin); scale: the outline's radius times this (a rounded end closing in)
type Mark = { name: string, field: (number, number) -> number }

local function tube(o: LimbOutline, origin: Vector3, down: Vector3, front: Vector3, side: Vector3, K: number, rings: { Ring },
	marks: { Mark }, follow: (number, number?) -> { number }, bump: ((number, number) -> number)?,
	ringColours: { string }?): ({ number }, { number }, { string }, { { number } })
	local grow = 1 / math.cos(math.pi / K) -- (a flat face between two points stays outside the round outline)
	local reach = math.pi / K
	local nr = #rings
	local function place(u: number, v: number): (Vector3, number, number)
		local a = TAU * u / K
		local j0 = math.clamp(math.floor(v), 0, nr - 2)
		local t = v - j0
		local ra, rb = rings[j0 + 1], rings[j0 + 2]
		local s = ra.s * (1 - t) + rb.s * t
		local r, cx, cy = sample(o, a, s, reach)
		local function radiusOf(ring: Ring): number
			if ring.fixed then
				return r + ring.fixed
			end
			if ring.scale then
				return r * ring.scale + ring.off
			end
			return r * grow + ring.off + (if bump then bump(a, s) else 0)
		end
		local rad = radiusOf(ra) * (1 - t) + radiusOf(rb) * t
		local p = origin + down * s + front * (cx + math.cos(a) * rad) + side * (cy + math.sin(a) * rad)
		return p, a, s
	end
	local polys: { Poly } = {}
	for j = 0, nr - 2 do
		for i = 0, K - 1 do
			table.insert(polys, { { i, j }, { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } })
		end
	end
	local groups: { { name: string, polys: { Poly } } } = {}
	if ringColours then
		-- (a colour per strip between two rings: lines that run round the tube, drawn exactly on its rings)
		local byName: { [string]: { Poly } } = {}
		for _, poly in ipairs(polys) do
			local name = ringColours[poly[1][2] + 1] or "Body"
			if byName[name] == nil then
				byName[name] = {}
				table.insert(groups, { name = name, polys = byName[name] })
			end
			table.insert(byName[name], poly)
		end
	else
		local rest = polys
		for _, mark in ipairs(marks) do
			local keep, drop = split(rest, function(u, v)
				local _p, a, s = place(u, v)
				return mark.field(a, s)
			end)
			table.insert(groups, { name = mark.name, polys = keep })
			rest = drop
		end
		table.insert(groups, { name = "Body", polys = rest })
	end
	-- (which way round the faces go: decided once from a face on the tube's outside)
	local mid = math.max(1, nr // 2)
	local pa = place(0, mid - 1)
	local pb = place(1, mid - 1)
	local pc = place(1, mid)
	local centre = origin + down * ((rings[mid].s + rings[mid + 1].s) / 2)
	local flip = (pb - pa):Cross(pc - pa):Dot((pa + pb + pc) / 3 - centre) < 0
	local points: { number } = {}
	local faces: { number } = {}
	local colours: { string } = {}
	local followOf: { { number } } = {}
	local index: { [string]: number } = {}
	local colourIndex: { [string]: number } = {}
	local function vertex(uv: UV): number
		local u = uv[1] % K
		local key = string.format("%.5f,%.5f", u, uv[2])
		local have = index[key]
		if have then
			return have
		end
		local p, a, s = place(u, uv[2])
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		table.insert(followOf, follow(s, a))
		local id = #points // 3 - 1
		index[key] = id
		return id
	end
	for _, group in ipairs(groups) do
		if #group.polys > 0 then
			local c = colourIndex[group.name]
			if c == nil then
				table.insert(colours, group.name)
				c = #colours - 1
				colourIndex[group.name] = c
			end
			for _, poly in ipairs(group.polys) do
				local ids = {}
				for _, uv in ipairs(poly) do
					table.insert(ids, vertex(uv))
				end
				for k = 2, #ids - 1 do
					local a, b, d = ids[1], ids[k], ids[k + 1]
					if a ~= b and b ~= d and a ~= d then
						if flip then
							table.insert(faces, a)
							table.insert(faces, d)
							table.insert(faces, b)
						else
							table.insert(faces, a)
							table.insert(faces, b)
							table.insert(faces, d)
						end
						table.insert(faces, c)
					end
				end
			end
		end
	end
	return points, faces, colours, followOf
end

--[[
	A strap wound up a limb: rows that climb as they go round, so the strap's own lines and its turns' edges lie ON the
	rows and are drawn exactly, never cut across a coarse grid (cut lines were drawn as broken dashes, user 2026-12-12).
	`rows` is one turn of strap from its lower edge (q 0) up: each row's place across the strap, how far it stands off
	the outline, and the colour of the strip from it to the next row. A row repeated at the same q with more `off` makes
	a step: the turn's edge lying over the turn below. Each turn climbs one `band`; `tilt` (studs) leans the strap up
	across the front, as a strap pulled on at an angle does. Cut to `sLo` .. `sHi`.
]]
type HelixRow = { q: number, off: number, colour: string }

local function helix(o: LimbOutline, origin: Vector3, down: Vector3, front: Vector3, side: Vector3, K: number, band: number,
	rows: { HelixRow }, sLo: number, sHi: number, tilt: number, follow: (number) -> { number })
	: ({ number }, { number }, { string }, { { number } })
	local m = #rows
	local grow = 1 / math.cos(math.pi / K)
	local reach = math.pi / K
	local sFrom = sLo - band - tilt
	local turns = math.ceil((sHi + tilt - sFrom) / band) + 1
	local function rowAt(j: number): (number, HelixRow)
		return j // m, rows[j % m + 1]
	end
	local function sOf(u: number, j: number): number
		local turn, row = rowAt(j)
		return sFrom + band * (turn + row.q + u / K) + tilt * math.sin(TAU * u / K)
	end
	local function place(u: number, v: number): (Vector3, number)
		local j = math.floor(v)
		local t = v - j
		local s = sOf(u, j) * (1 - t) + sOf(u, j + 1) * t
		local _, ra = rowAt(j)
		local _, rb = rowAt(j + 1)
		local a = TAU * u / K
		local r, cx, cy = sample(o, a, s, reach)
		local rad = r * grow + ra.off * (1 - t) + rb.off * t
		return origin + down * s + front * (cx + math.cos(a) * rad) + side * (cy + math.sin(a) * rad), s
	end
	local byName: { [string]: { Poly } } = {}
	local order: { string } = {}
	for j = 0, turns * m - 1 do
		local _, row = rowAt(j)
		local list = byName[row.colour]
		if list == nil then
			list = {}
			byName[row.colour] = list
			table.insert(order, row.colour)
		end
		for i = 0, K - 1 do
			table.insert(list :: { Poly }, { { i, j }, { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } })
		end
	end
	local points: { number }, faces: { number }, colours: { string }, followOf: { { number } } = {}, {}, {}, {}
	local index: { [string]: number } = {}
	local function vertex(uv: UV): number
		local u, v = uv[1], uv[2]
		if u >= K - 1e-7 then -- (once round is the same place as one turn up: the strap has no seam)
			u -= K
			v += m
		end
		local key = string.format("%.5f,%.5f", u, v)
		local have = index[key]
		if have then
			return have
		end
		local p, s = place(u, v)
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		table.insert(followOf, follow(s))
		local id = #points // 3 - 1
		index[key] = id
		return id
	end
	-- (which way round: from a plain face of the strap, against the limb's middle line)
	local pa = place(0, m + 2)
	local pb = place(1, m + 2)
	local pc = place(1, m + 3)
	local _, sMid = place(0.5, m + 2.5)
	local flip = (pb - pa):Cross(pc - pa):Dot((pa + pb + pc) / 3 - (origin + down * sMid)) < 0
	for _, name in ipairs(order) do
		-- (cut to sLo .. sHi)
		local keep = split(byName[name], function(u, v)
			local _, s = place(u, v)
			return s - sLo
		end)
		keep = split(keep, function(u, v)
			local _, s = place(u, v)
			return sHi - s
		end)
		if #keep > 0 then
			table.insert(colours, name)
			local c = #colours - 1
			for _, poly in ipairs(keep) do
				local ids = {}
				for _, uv in ipairs(poly) do
					table.insert(ids, vertex(uv))
				end
				for k = 2, #ids - 1 do
					local a, b, d = ids[1], ids[k], ids[k + 1]
					if a ~= b and b ~= d and a ~= d then
						if flip then
							table.insert(faces, a)
							table.insert(faces, d)
							table.insert(faces, b)
						else
							table.insert(faces, a)
							table.insert(faces, b)
							table.insert(faces, d)
						end
						table.insert(faces, c)
					end
				end
			end
		end
	end
	return points, faces, colours, followOf
end

-- Several built pieces as one: points, faces (a, b, c, colour), colour names, follow rows.
type Built = { points: { number }, faces: { number }, colours: { string }, follow: { { number } } }

local function merge(into: Built, points: { number }, faces: { number }, colours: { string }, follow: { { number } })
	local base = #into.points // 3
	for _, x in ipairs(points) do
		table.insert(into.points, x)
	end
	for _, row in ipairs(follow) do
		table.insert(into.follow, row)
	end
	local remap: { number } = {}
	for c, name in ipairs(colours) do
		local at = table.find(into.colours, name)
		if at == nil then
			table.insert(into.colours, name)
			at = #into.colours
		end
		remap[c] = (at :: number) - 1
	end
	for f = 1, #faces, 4 do
		table.insert(into.faces, faces[f] + base)
		table.insert(into.faces, faces[f + 1] + base)
		table.insert(into.faces, faces[f + 2] + base)
		table.insert(into.faces, remap[faces[f + 3] + 1])
	end
end

-- Rings from sTop to sBottom about `step` apart, each end rolled into a lip (`lip` out, then in to the skin).
local function ringsFor(sTop: number, sBottom: number, step: number, ease: number, lip: number): { Ring }
	local rings: { Ring } = {}
	local len = sBottom - sTop
	local n = math.max(2, math.ceil(len / step))
	table.insert(rings, { s = sTop + 0.012, off = 0, fixed = 0.004 }) -- (the turn-in, under the lip, near the skin)
	table.insert(rings, { s = sTop - 0.004, off = ease + lip * 0.6 })
	table.insert(rings, { s = sTop + 0.01, off = ease + lip })
	for i = 1, n - 1 do
		table.insert(rings, { s = sTop + len * i / n, off = ease })
	end
	table.insert(rings, { s = sBottom - 0.01, off = ease + lip })
	table.insert(rings, { s = sBottom + 0.004, off = ease + lip * 0.6 })
	table.insert(rings, { s = sBottom - 0.012, off = 0, fixed = 0.004 })
	return rings
end

-- A joint's place in the rest frame: the child piece's rest place plus the joint's offset in it.
local function jointPlace(rest: { [string]: CFrame }, joints: Joints, joint: string, child: string): Vector3?
	local r, j = rest[child], joints[joint]
	if r == nil or j == nil then
		return nil
	end
	return r.Position + j.inChild
end

-- (weights along s for a tube crossing a joint at s = 0: `upper` above, `lower` below, the half-turn helper at it)
local function crossing(upper: number, helper: number, lower: number, near: number, far: number): (number) -> { number }
	return function(s: number): { number }
		local d = math.abs(s)
		if d <= near then
			return { helper, 1 }
		end
		local w = math.clamp((d - near) / (far - near), 0, 1)
		w = w * w * (3 - 2 * w)
		local other = if s < 0 then upper else lower
		if w >= 1 then
			return { other, 1 }
		end
		return { helper, 1 - w, other, w }
	end
end

-- ---------------------------------------------------------------- knee sleeves and knee wraps

local SLEEVE_EASE = 0.016 -- thin and snug (user photos 2026-11-13): the kneecap and calf read through it
local SLEEVE_LIP = 0.010
local SLEEVE_TOP = 0.36 -- of the thigh above the knee (mid-thigh; 0.45 met the singlet's short legs, Studio 2026-12-12: skin must show between)
local SLEEVE_BOTTOM = 0.45 -- of the shin below the knee (mid-shin)
-- KNEE WRAPS (rebuilt to the user's photos 2026-12-12: a strap wound up the knee, each turn's lower edge standing out
-- over the turn below, lines along the strap, a flat turn to start and to finish, the loose end hanging at the outer
-- side; GAME_DESIGN §35.12 "a thick strap wound in overlapping turns, each turn's edge standing out")
local WRAP_EASE = 0.016 -- off the skin under the strap (tight: the leg's shape reads through; 0.026 stood off the big thighs like a funnel, user 2026-12-12)
local WRAP_SPAN = 0.27 -- of the shin below the knee
local WRAP_ABOVE = 0.19 -- of the thigh above the knee (0.27 reached where the thighs touch: the two wraps met, Studio 2026-12-12)
local WRAP_TURNS = 3 -- wound turns between the two flat turns (4 read as a stack of thin stripes, Studio 2026-12-12)
local WRAP_THICK = 0.024 -- the strap's thickness (x leg size): each turn's edge stands out by about 0.6 of it
local WRAP_TILT = 0.6 -- of a turn: how far the strap leans up across the front of the knee
local WRAP_K = 30 -- points round the leg (about 4,300 triangles a wrap, inside the 5,000 budget)
-- (one turn of strap from its lower edge (q 0) up: { q, off x thickness, colour of the strip to the next row }. Two
--  Stripes lines and an Accent line down the middle: the red wrap's white lines and yellow middle, the navy wrap's
--  blue lines and red middle, like the user's photos)
local STRAP: { { any } } = {
	{ 0.00, 0.25, "Edge" }, -- (the end of the turn below, under this turn's edge: the step up, in its shadow colour)
	{ 0.00, 0.85, "Edge" }, -- (a dark edge along each turn, as the classic wraps' black edges: every turn reads)
	{ 0.06, 1.00, "Body" },
	{ 0.18, 0.98, "Stripes" },
	{ 0.26, 0.95, "Body" },
	{ 0.45, 0.82, "Accent" },
	{ 0.55, 0.75, "Body" },
	{ 0.74, 0.58, "Stripes" },
	{ 0.82, 0.52, "Body" },
	{ 0.95, 0.42, "Edge" },
}
-- (the same lines on the flat turns, which run straight round: { q, colour of the strip from q up })
local FLAT_LINES: { { any } } = {
	{ 0.06, "Body" }, { 0.18, "Stripes" }, { 0.26, "Body" }, { 0.45, "Accent" }, { 0.55, "Body" }, { 0.74, "Stripes" },
	{ 0.82, "Body" }, { 0.94, "Edge" },
}

-- The knee wrap on outline `o` of leg frame `f` from sTop to sBottom: flat turn, wound turns, flat turn, loose end.
local function wrapStrap(o: LimbOutline, f: any, sTop: number, sBottom: number, follow: (number) -> { number }): Built
	local size = (f.thigh + f.shin) / 2.54 -- (1 on the 120 kg body's legs)
	local thick = WRAP_THICK * size
	local len = sBottom - sTop
	local band = len / (WRAP_TURNS + 2)
	local out: Built = { points = {}, faces = {}, colours = {}, follow = {} }
	-- (the wound turns, cut where the flat turns lie over them)
	local rows: { HelixRow } = {}
	for _, row in ipairs(STRAP) do
		table.insert(rows, { q = row[1], off = WRAP_EASE + thick * row[2], colour = row[3] })
	end
	local p, fc, c, fo = helix(o, f.knee, f.down, f.front, f.side, WRAP_K, band, rows, sTop + band - 0.008,
		sBottom - band + 0.008, WRAP_TILT * band, follow)
	merge(out, p, fc, c, fo)
	-- (a flat turn from a to b: standing over the wound turns' cut edges, each edge rolled in to the skin)
	local flatOff = WRAP_EASE + thick * 1.1
	local lip = thick * 0.35
	local function flat(a: number, b: number)
		local h = b - a
		local rings: { Ring } = {
			{ s = a + 0.012, off = 0, fixed = 0.004 },
			{ s = a - 0.003, off = flatOff + lip * 0.5 },
			{ s = a + 0.006, off = flatOff + lip },
		}
		local cols: { string } = { "Edge", "Edge", "Edge" }
		for _, line in ipairs(FLAT_LINES) do
			table.insert(rings, { s = a + h * line[1], off = flatOff })
			table.insert(cols, line[2])
		end
		table.insert(rings, { s = b - 0.006, off = flatOff + lip })
		table.insert(rings, { s = b + 0.003, off = flatOff + lip * 0.5 })
		table.insert(rings, { s = b - 0.012, off = 0, fixed = 0.004 })
		table.insert(cols, "Edge")
		table.insert(cols, "Edge")
		local tp, tf, tc, tfo = tube(o, f.knee, f.down, f.front, f.side, WRAP_K, rings, {}, follow, nil, cols)
		merge(out, tp, tf, tc, tfo)
	end
	flat(sTop, sTop + band)
	flat(sBottom - band, sBottom)
	-- (the loose end: a short length of strap hanging down and back from the outer side of the last turn)
	local reach = math.pi / WRAP_K
	local aT = TAU / 4 + 0.35
	local sB = sBottom - band * 0.4
	local r, cx, cy = sample(o, aT, sB, reach)
	local normal = (f.front * math.cos(aT) + f.side * math.sin(aT)).Unit
	local around = (f.side * math.cos(aT) - f.front * math.sin(aT)).Unit
	local surface = f.knee + f.down * sB + f.front * cx + f.side * cy + normal * (r / math.cos(math.pi / WRAP_K) + flatOff + lip)
	local along = (f.down * 0.95 + around * 0.3 + normal * 0.07).Unit -- (close along the leg: standing out it read as a prong)
	local across = along:Cross(normal).Unit
	local thickDir = across:Cross(along).Unit
	if thickDir:Dot(normal) < 0 then
		thickDir = -thickDir
	end
	local width, length, t = band * 1.0, band * 1.1, thick * 0.8
	local pts: { Vector3 } = {}
	local cols: { string } = {}
	-- (three strips across the end, the middle one Accent like the strap's middle line; two layers, its thickness)
	local cuts = { -0.5, -0.08, 0.08, 0.5 }
	local function corner(x: number, y: number, z: number): number
		local w = width * (1 - 0.15 * y) -- (a little narrower at its end)
		local q = surface + across * (x * w) + along * (y * length) + thickDir * (z * t)
		table.insert(pts, q)
		return #pts - 1
	end
	local quads: { { any } } = {}
	for k = 1, 3 do
		local x0, x1 = cuts[k], cuts[k + 1]
		local colour = if k == 2 then "Accent" else "Body"
		local o00, o10, o11, o01 = corner(x0, 0, 0.5), corner(x1, 0, 0.5), corner(x1, 1, 0.5), corner(x0, 1, 0.5)
		local i00, i10, i11, i01 = corner(x0, 0, -0.5), corner(x1, 0, -0.5), corner(x1, 1, -0.5), corner(x0, 1, -0.5)
		table.insert(quads, { o00, o10, o11, o01, thickDir, colour })
		table.insert(quads, { i00, i10, i11, i01, -thickDir, "Body" })
		table.insert(quads, { o01, o11, i11, i01, along, "Body" }) -- (the end)
		if k == 1 then
			table.insert(quads, { o00, o01, i01, i00, -across, "Body" })
		elseif k == 3 then
			table.insert(quads, { o10, o11, i11, i10, across, "Body" })
		end
	end
	local tailPoints: { number }, tailFaces: { number }, tailFollow: { { number } } = {}, {}, {}
	local tailColours: { string } = {}
	for _, q in ipairs(pts) do
		table.insert(tailPoints, q.X)
		table.insert(tailPoints, q.Y)
		table.insert(tailPoints, q.Z)
		table.insert(tailFollow, follow((q - f.knee):Dot(f.down)))
	end
	for _, quad in ipairs(quads) do
		local ci = table.find(tailColours, quad[6])
		if ci == nil then
			table.insert(tailColours, quad[6])
			ci = #tailColours
		end
		local a, b, d, e = quad[1], quad[2], quad[3], quad[4]
		local pa, pb, pd = pts[a + 1], pts[b + 1], pts[d + 1]
		local outward = (pb - pa):Cross(pd - pa):Dot(quad[5]) > 0
		for _, tri in ipairs({ { a, b, d }, { a, d, e } }) do
			if outward then
				table.insert(tailFaces, tri[1])
				table.insert(tailFaces, tri[2])
				table.insert(tailFaces, tri[3])
			else
				table.insert(tailFaces, tri[1])
				table.insert(tailFaces, tri[3])
				table.insert(tailFaces, tri[2])
			end
			table.insert(tailFaces, (ci :: number) - 1)
		end
	end
	merge(out, tailPoints, tailFaces, tailColours, tailFollow)
	return out
end
-- (knee bends the cloth is also fitted round: the standing idle bends the knee about 32 degrees, and the thigh and calf
--  pieces then bulge out at the back of the knee; fitted at rest only, the skin came through there and the faces
--  folded inside out, which read as torn cloth: user 2026-12-12)
-- (degrees; read at fit time. Only skin within `BentReach` of the cloth's half-length from the knee counts: the calf
--  turned 40 degrees rises behind the thigh, and counted at the wrap's top it flared it out like a lampshade, Studio
--  2026-12-12)
MuscleGearLimbs.KneeBends = { 20, 40 }
MuscleGearLimbs.BentReach = { top = 0.5, bottom = 1 } -- (top 0.5: no flared top; bottom 1: the calf, pushed out by the bend, stays under the strap's lower turns, Studio 2026-12-12)
-- (how far above and below the knee, x thigh / shin, the cloth shares out the bend: a knee wrap is short, and its own
--  length squeezed the back of the knee until it folded; the bend may spread past the cloth's ends, whose skin
--  stays covered because the outline above is read with the same sharing. Read at fit time: tune from Studio)
MuscleGearLimbs.BendSpan = { wrap = 0.55, sleeve = 0 } -- (0.55: no faces fold up to a 60 degree bend on the 120 kg body)
-- KNEE SLEEVES RIDE THE LEG (user 2026-12-15: walking and squatting "the skin goes through the knee sleeves a lot of
-- the time", and "the knee sleeves kind of makes the leg just look always bent ... morphing more forward"): the bend
-- shared along the WHOLE sleeve turned its top with the shin and its bottom with the thigh, and the room fitted for
-- that (the skin at 20 and 40 degree bends) was a forward bulge at the top that made a straight leg look bent; past
-- 40 degrees the room ran out. Now the sleeve's top rides the thigh and its bottom the shin EXACTLY, as their skin
-- does, and only a short band round the knee shares the bend (x thigh above, x shin below); the bent skin is fitted
-- in that band alone (SleeveBends), and the band's cloth is two-sided for the deep bends past them.
MuscleGearLimbs.SleeveBand = { top = 0.12, bottom = 0.12 }
-- ROUND 3 (user 2026-12-15: still "two points of the leg stick out, and one dent in the middle ... it should be where
-- the crater is"): round 2 moved the front of the band down below the thigh's end, so the front bent near the sleeve's
-- BOTTOM: a rigid top that read as a kneecap (1), the real knee left as a dent (2), and the kneecap push at the bottom,
-- sticking far out in a squat (3). Now the band is centred on the knee JOINT all round, long enough below it to reach
-- past the thigh piece's end; nothing of any bend is built into the resting shape (no bent skin fitted: a straight
-- tube); and the kneecap at the joint covers the bends, coming out as the knee bends.
MuscleGearLimbs.SleeveBends = {} -- (20 and 45 degree skin fitted in made the bulges; 70+ all round a flap behind)
-- STRAIGHT AT REST, A KNEECAP WHEN BENT (user 2026-12-15 on the first ride-the-leg sleeve: a bump at the top, "a dent in
-- between", and at the bottom "another knee, sticking out"): the sleeve followed the skin's dip at the knee, and the
-- room for deep bends was built into its resting shape (0.38 out over a 0.16-0.23 shin, 59 kg). Now its outline runs
-- STRAIGHT along the leg at every angle (a hull along the limb: no dips), only the 20 and 45 degree bends are fitted
-- in, and the deep bends are met by a KNEECAP helper at the front of the knee band that pushes the cloth out along the
-- half-turned front only while the knee bends (none below SleeveCapFrom, all of it by SleeveCapTo), as far as the
-- skin at SleeveCapBends needs (measured per body).
MuscleGearLimbs.SleeveCapBends = { 20, 45, 70, 100, 135 }
MuscleGearLimbs.SleeveCapFrom = math.rad(10)
MuscleGearLimbs.SleeveCapTo = math.rad(135)
MuscleGearLimbs.SleeveCapMax = 0.6 -- (studs: the most the kneecap may push, whatever the skin asks)
-- (the band's points ride FIVE turns, the thigh's, a quarter, a half (or the kneecap), three quarters and the shin's,
--  each point between the two nearest: blended between the thigh, the half and the shin the cloth shrank in at a deep
--  bend, about 17% at 135 degrees, and the skin came through at the bottom of a squat)
-- (the thigh piece reaches a third of a stud and more below the knee joint, and bent deep the front of the knee IS that
--  thigh end: the shin's front turns down and away. So at the front the band moves down below that end (measured on
--  each body), fading out toward the sides; at the back it shares the bend from the joint. Walk and squat bottom, Studio 2026-12-15)
-- (the knee band's cloth is two-sided: bent, the back of the knee squeezes the cloth until it folds over itself, and a
--  folded face, seen from behind, showed the skin through jagged holes; its back face now shows the cloth)
MuscleGearLimbs.SleeveBackReach = 1.6 -- (x the band, round the knee)

local function legFrame(rest: { [string]: CFrame }, joints: Joints, side: string)
	local hip = jointPlace(rest, joints, side .. "Hip", side .. "UpperLeg")
	local knee = jointPlace(rest, joints, side .. "Knee", side .. "LowerLeg")
	local ankle = jointPlace(rest, joints, side .. "Ankle", side .. "Foot")
	if not (hip and knee and ankle) then
		return nil
	end
	local down = (ankle - hip).Unit
	local front = (Vector3.new(0, 0, -1) - down * down:Dot(Vector3.new(0, 0, -1))).Unit
	local out = if knee.X >= 0 then 1 else -1 -- (the outer side of this leg)
	local lateral = (Vector3.new(out, 0, 0) - down * down:Dot(Vector3.new(out, 0, 0)) - front * front:Dot(Vector3.new(out, 0, 0))).Unit
	return { hip = hip, knee = knee, ankle = ankle, down = down, front = front, side = lateral,
		thigh = (knee - hip).Magnitude, shin = (ankle - knee).Magnitude }
end

-- The angle (0 front, TAU / 4 outer side, TAU / 2 back) wrapped to -pi .. pi.
local function wrapAngle(a: number): number
	return (a + math.pi) % TAU - math.pi
end

--[[
	A knee sleeve (kind "sleeve") or knee wrap (kind "wrap") for `side` ("Left" / "Right") of the body. Colours:
	sleeve Body, Stripes; wrap Body, Stripes, Accent (the shop's names).
]]
function MuscleGearLimbs.knee(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string, kind: string): Cloth?
	local f = legFrame(rest, joints, side)
	if f == nil then
		return nil
	end
	local upperName, lowerName = side .. "UpperLeg", side .. "LowerLeg"
	local pts = piecePoints(body:FindFirstChild(upperName), rest[upperName])
	local thighCount = #pts -- (the thigh's points come first, then the shin's)
	for _, p in ipairs(piecePoints(body:FindFirstChild(lowerName), rest[lowerName])) do
		table.insert(pts, p)
	end
	local wrap = kind == "wrap"
	local sTop = -(if wrap then WRAP_ABOVE else SLEEVE_TOP) * f.thigh
	local sBottom = (if wrap then WRAP_SPAN else SLEEVE_BOTTOM) * f.shin
	-- (the bend spread evenly over the whole tube: the half-turn helper at the knee, going over to the thigh at the
	--  top and to the shin at the bottom. The old narrow blend, 0.05 to 0.22 studs, squeezed the back of the knee so
	--  hard that its faces folded inside out: 167 of them at a 32 degree bend, against 9 now)
	local span = MuscleGearLimbs.BendSpan[if wrap then "wrap" else "sleeve"] or 0
	local bendTop = if wrap then math.min(sTop, -span * f.thigh) else -MuscleGearLimbs.SleeveBand.top * f.thigh
	local bendBottom = if wrap then math.max(sBottom, span * f.shin) else MuscleGearLimbs.SleeveBand.bottom * f.shin
	local backBottom = bendBottom -- (behind the knee the band stays short: see bottomAt)
	if not wrap then
		-- (the band reaches past the thigh piece's own end below the joint, front and sides: bent, that end is the
		--  front of the knee, and below the band the cloth has turned all the way with the shin)
		local lip = 0
		for i = 1, thighCount do
			local d = pts[i] - f.knee
			if d:Dot(f.front) > -0.2 * d.Magnitude then
				lip = math.max(lip, d:Dot(f.down))
			end
		end
		bendBottom = math.min(math.max(bendBottom, lip + 0.05), sBottom * 0.85)
	end
	local function shifted(s: number, _a: number?): number -- (kept for the callers: the band is not moved any more)
		return s
	end
	-- (how far below the joint the band reaches at angle a: past the thigh's end at the front and sides, only the short
	--  band behind the knee: reaching down there too, the calf under cloth that had not turned all the way with the
	--  shin came through the back of the sleeve walking and squatting, user 2026-12-15)
	local function bottomAt(a: number?): number
		if a == nil then
			return bendBottom
		end
		return backBottom + (bendBottom - backBottom) * math.clamp(0.5 + math.cos(a), 0, 1)
	end
	local function turnAt(s: number, a: number?): number -- (how far, 0 .. 1 of the knee's bend, the cloth at s has turned)
		s = shifted(s, a)
		return if s < 0 then 0.5 * (1 - math.clamp(s / bendTop, 0, 1)) else 0.5 + 0.5 * math.clamp(s / bottomAt(a), 0, 1)
	end
	local function angleOf(p: Vector3): number
		local d = p - f.knee
		return math.atan2(d:Dot(f.side), d:Dot(f.front))
	end
	-- (the kneecap's share of the helpers at angle a: the front, fading out by the sides; none on a wrap)
	local function capShare(a: number?): number
		return if wrap or a == nil then 0 else math.clamp(1.25 * math.cos(a), 0, 1) -- (front and well round the sides)
	end
	-- (joints by how far they turn: thigh 0, quarter 0.25 (index 4), half 0.5 (2, or the kneecap 3), three quarters
	--  0.75 (5), shin 1; a wrap has only the half)
	local steps = if wrap then { { 0, 0 }, { 0.5, 2 }, { 1, 1 } } else { { 0, 0 }, { 0.25, 4 }, { 0.5, 2 }, { 0.75, 5 }, { 1, 1 } }
	local follow = function(s: number, a: number?): { number }
		local tau = turnAt(s, a)
		local cap = capShare(a)
		local out = {}
		local function add(joint: number, w: number)
			if w <= 0 then
				return
			end
			if joint == 2 and cap > 0 then
				table.insert(out, 3)
				table.insert(out, w * cap)
				w *= 1 - cap
				if w <= 0 then
					return
				end
			end
			table.insert(out, joint)
			table.insert(out, w)
		end
		for k = 1, #steps - 1 do
			local lo, hi = steps[k], steps[k + 1]
			if tau <= hi[1] or k == #steps - 1 then
				local t = math.clamp((tau - lo[1]) / (hi[1] - lo[1]), 0, 1)
				add(lo[2], 1 - t)
				add(hi[2], t)
				break
			end
		end
		return out
	end
	-- (how far in the blended cloth stays at a bend: between two joints a step of the turn apart, the point sits on the
	--  chord, not the arc)
	local function shrinkAt(tau: number, bend: number): number
		local step = 1 / (#steps - 1)
		local t = (tau / step) % 1
		return math.sqrt(t * t + (1 - t) * (1 - t) + 2 * t * (1 - t) * math.cos(bend * step))
	end
	-- (the skin at each of KNEE_BENDS, taken back to where it sits under the cloth at rest, joins the outline: the
	--  calf turned about the knee, then everything turned back by as far as the cloth over it turns)
	local bentPts: { Vector3 } = {}
	local hinge = Vector3.xAxis -- (both knees: the lower leg turns about +X by minus the bend, as the game's idle does)
	local reachTop, reachBottom = sTop * MuscleGearLimbs.BentReach.top, sBottom * MuscleGearLimbs.BentReach.bottom
	if not wrap then
		reachTop, reachBottom = bendTop, bendBottom -- (a sleeve: only the knee band shares the bend)
	end
	local skinCount = #pts -- (the skin itself; the bent points follow)
	-- (where the skin at a bend sits under the cloth at rest: the calf turned about the knee, then everything turned
	--  back by as far as the cloth over it turns)
	local function underCloth(p: Vector3, i: number, bend: number): Vector3
		local q = if i > thighCount then f.knee + CFrame.fromAxisAngle(hinge, -bend):VectorToWorldSpace(p - f.knee) else p
		local back = q
		for _ = 1, 3 do
			local s = (back - f.knee):Dot(f.down)
			back = f.knee + CFrame.fromAxisAngle(hinge, bend * turnAt(s, angleOf(back))):VectorToWorldSpace(q - f.knee)
		end
		return back
	end
	for _, degrees in ipairs(if wrap then MuscleGearLimbs.KneeBends else MuscleGearLimbs.SleeveBends) do
		local bend = math.rad(degrees)
		for i = 1, skinCount do
			local back = underCloth(pts[i], i, bend)
			local sBack = (back - f.knee):Dot(f.down)
			local sBand = if wrap then sBack else shifted(sBack, angleOf(back))
			if sBand >= reachTop and sBand <= reachBottom then
				table.insert(bentPts, back)
			end
		end
	end
	for _, p in ipairs(bentPts) do
		table.insert(pts, p)
	end
	local o = limbOutline(pts, f.knee, f.down, f.front, f.side, sTop - 0.1, sBottom + 0.1)
	if o == nil then
		return nil
	end
	local helper = side .. "KneeHalf"
	local jointNames = { upperName, lowerName, helper }
	local capHelper = side .. "KneeCap"
	local quarter, threeQuarter = side .. "KneeQuarter", side .. "KneeThreeQuarter"
	local capPush = 0
	if not wrap then
		straighten(o)
		jointNames = { upperName, lowerName, helper, capHelper, quarter, threeQuarter }
		-- (the kneecap's push: the most any front skin at SleeveCapBends stands out of the straight outline, over the
		--  share of the push that bend gets and the point's share of the kneecap)
		for _, degrees in ipairs(MuscleGearLimbs.SleeveCapBends) do
			local bend = math.rad(degrees)
			local share = math.clamp((bend - MuscleGearLimbs.SleeveCapFrom)
				/ (MuscleGearLimbs.SleeveCapTo - MuscleGearLimbs.SleeveCapFrom), 0, 1)
			for i = 1, skinCount do
				local back = underCloth(pts[i], i, bend)
				local d = back - f.knee
				local sBack = d:Dot(f.down)
				local a = angleOf(back)
				local weight = math.max(0, 1 - math.abs(turnAt(sBack, a) - 0.5) / 0.25) * capShare(a) -- (the kneecap's own weight)
				if weight > 0.25 and share > 0 and sBack >= sTop and sBack <= sBottom then
					local _, cx, cy = sample(o, a, sBack, 0)
					local x, y = d:Dot(f.front) - cx, d:Dot(f.side) - cy
					local r = sample(o, math.atan2(y, x), sBack, 0) * shrinkAt(turnAt(sBack, a), bend)
					local excess = math.sqrt(x * x + y * y) - r
					if excess > 0 then
						capPush = math.max(capPush, excess / (share * weight))
					end
				end
			end
		end
		capPush = math.min(capPush, MuscleGearLimbs.SleeveCapMax)
	end
	local marks: { Mark } = {}
	local bump: ((number, number) -> number)? = nil
	local rings: { Ring }
	local K: number
	if wrap then
		local built = wrapStrap(o, f, sTop, sBottom, follow)
		return {
			piece = built,
			joints = jointNames,
			helpers = { [helper] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z } } },
			triangles = #built.faces // 4,
		}
	else
		-- (two short accent stripes on the outer side angled toward the back: one under the top edge, one over the
		--  bottom edge, the knee between them)
		local len = sBottom - sTop
		local width = 0.035 * len
		local function stripe(sAt: number, slope: number): (number, number) -> number
			return function(a: number, s: number): number
				local x = wrapAngle(a - TAU / 4) -- (0 = the outer side, positive toward the back)
				local along = math.min(x + 0.55, 1.15 - x) -- (from just in front of the side to well round the back)
				local line = sAt + slope * len * (x + 0.55) / 1.7
				return math.min(along, width - math.abs(s - line))
			end
		end
		marks = {
			{ name = "Stripes", field = stripe(sTop + 0.13 * len, 0.10) },
			{ name = "Stripes", field = stripe(sBottom - 0.13 * len, -0.10) },
		}
		K = 36
		rings = ringsFor(sTop, sBottom, 0.045, SLEEVE_EASE, SLEEVE_LIP)
	end
	local points, faces, colours, followOf = tube(o, f.knee, f.down, f.front, f.side, K, rings, marks, follow, bump)
	-- (back faces on the knee band: own copies of its points, so each side is lit as it faces)
	local copies: { [number]: number } = {}
	local reachUp, reachDown = bendTop * MuscleGearLimbs.SleeveBackReach, bendBottom * MuscleGearLimbs.SleeveBackReach
	local function near(id: number): boolean -- (points: x, y, z of each point in turn; ids from 0)
		local at = Vector3.new(points[id * 3 + 1], points[id * 3 + 2], points[id * 3 + 3])
		local sAt = shifted((at - f.knee):Dot(f.down), angleOf(at))
		return sAt >= reachUp and sAt <= reachDown
	end
	local function copied(id: number): number
		local c = copies[id]
		if c == nil then
			table.insert(points, points[id * 3 + 1])
			table.insert(points, points[id * 3 + 2])
			table.insert(points, points[id * 3 + 3])
			table.insert(followOf, followOf[id + 1])
			c = #points // 3 - 1
			copies[id] = c
		end
		return c
	end
	local frontFaces = #faces
	for i = 1, frontFaces, 4 do
		local a, b, c = faces[i], faces[i + 1], faces[i + 2]
		if near(a) or near(b) or near(c) then
			local colour = faces[i + 3]
			table.insert(faces, copied(a))
			table.insert(faces, copied(c))
			table.insert(faces, copied(b))
			table.insert(faces, colour)
		end
	end
	local front = f.front * capPush
	return {
		piece = { points = points, faces = faces, colours = colours, follow = followOf },
		joints = jointNames,
		helpers = {
			[helper] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z } },
			[capHelper] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z },
				push = { front.X, front.Y, front.Z }, pushFrom = MuscleGearLimbs.SleeveCapFrom,
				pushTo = MuscleGearLimbs.SleeveCapTo },
			[quarter] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z }, share = 0.25 },
			[threeQuarter] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z }, share = 0.75 },
		},
		triangles = #faces // 4,
	}
end

-- ---------------------------------------------------------------- bench shirt sleeves

local SHIRT_SLEEVE_EASE = 0.012 -- skin-tight (the bench shirt has no gap anywhere, GAME_DESIGN §35.12)
local SHIRT_SLEEVE_END = 0.80 -- of the upper arm, from the shoulder joint: just above the elbow
local SHIRT_CUFF = 0.09 -- the thick dark cuff's height (studs at 59 kg, x arm length / 1.3)
local SHIRT_CUFF_T = 0.016 -- how far the cuff stands out

--[[
	A bench shirt sleeve for `side` (2026-12-12): over the whole shoulder cap (a rounded top closing over the deltoid) down
	to just above the elbow, ending in a thick dark cuff. It rides the upper arm rigidly, exactly as that piece's skin does,
	so the arm held forward or up to the bar never comes through it; where it meets the shirt's body at the shoulder the
	two cross as the arm and the torso themselves do. Colours: Shoulder (the sleeve), Trim (the cuff).
]]
function MuscleGearLimbs.shirtSleeve(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string): Cloth?
	local armName = side .. "UpperArm"
	local shoulder = jointPlace(rest, joints, side .. "Shoulder", armName)
	local elbow = jointPlace(rest, joints, side .. "Elbow", side .. "LowerArm")
	if not (shoulder and elbow) then
		return nil
	end
	local down = (elbow - shoulder).Unit
	local front = (Vector3.new(0, 0, -1) - down * down:Dot(Vector3.new(0, 0, -1))).Unit
	local out = if shoulder.X >= 0 then 1 else -1
	local lateral = (Vector3.new(out, 0, 0) - down * down:Dot(Vector3.new(out, 0, 0)) - front * front:Dot(Vector3.new(out, 0, 0))).Unit
	local pts = piecePoints(body:FindFirstChild(armName), rest[armName])
	if #pts == 0 then
		return nil
	end
	local sApex = math.huge
	for _, p in ipairs(pts) do
		sApex = math.min(sApex, (p - shoulder):Dot(down))
	end
	local armLength = (elbow - shoulder).Magnitude
	local sEnd = SHIRT_SLEEVE_END * armLength
	local o = limbOutline(pts, shoulder, down, front, lateral, sApex - 0.05, sEnd + 0.1)
	if o == nil then
		return nil
	end
	local e = SHIRT_SLEEVE_EASE
	local cuff = SHIRT_CUFF * armLength / 1.3
	local rings: { Ring } = {
		{ s = sApex - 0.012, off = 0, scale = 0.25 }, -- (the top, closing over the shoulder cap)
		{ s = sApex + 0.006, off = e * 0.6, scale = 0.8 },
		{ s = sApex + 0.03, off = e },
	}
	local colours: { string } = { "Shoulder", "Shoulder" }
	local from, to = sApex + 0.03, sEnd - cuff
	local n = math.max(2, math.ceil((to - from) / 0.045))
	for i = 1, n do
		table.insert(rings, { s = from + (to - from) * i / n, off = e })
		table.insert(colours, "Shoulder")
	end
	-- (the cuff: stands out, rolled in to the skin at its end)
	local t = SHIRT_CUFF_T
	for _, ring in ipairs({
		{ s = sEnd - cuff + 0.006, off = e + t },
		{ s = sEnd - 0.006, off = e + t },
		{ s = sEnd + 0.004, off = e + t * 0.6 },
		{ s = sEnd - 0.012, off = 0, fixed = 0.004 },
	}) do
		table.insert(rings, ring :: Ring)
		table.insert(colours, "Trim")
	end
	local follow = function(_s: number): { number }
		return { 0, 1 }
	end
	local points, faces, colourNames, followOf = tube(o, shoulder, down, front, lateral, 28, rings, {}, follow, nil, colours)
	return {
		piece = { points = points, faces = faces, colours = colourNames, follow = followOf },
		joints = { armName },
		helpers = {},
		triangles = #faces // 4,
	}
end

-- ---------------------------------------------------------------- wrist wraps

local WRIST_EASE = 0.030 -- a thick band (user photos: "never a thin ring")
local WRIST_LIP = 0.010
local WRIST_ONTO_HAND = 0.30 -- of the hand's length past the wrist (the base of the hand)
local WRIST_UP_ARM = 0.38 -- of the forearm above the wrist ("well up the forearm")

--[[
	A wrist wrap for `side`. Colours: Body, Stripes (two rings near the edges), Tail (the wrap's loose end, a tab on the
	back of the wrist with its own edge).
]]
function MuscleGearLimbs.wrist(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string): Cloth?
	local armName, handName = side .. "LowerArm", side .. "Hand"
	local elbow = jointPlace(rest, joints, side .. "Elbow", armName)
	local wristAt = jointPlace(rest, joints, side .. "Wrist", handName)
	local handPart = body:FindFirstChild(handName)
	if not (elbow and wristAt and handPart and handPart:IsA("BasePart") and rest[handName]) then
		return nil
	end
	local down = (wristAt - elbow).Unit
	local front = (Vector3.new(0, 0, -1) - down * down:Dot(Vector3.new(0, 0, -1))).Unit
	local out = if wristAt.X >= 0 then 1 else -1
	local lateral = (Vector3.new(out, 0, 0) - down * down:Dot(Vector3.new(out, 0, 0)) - front * front:Dot(Vector3.new(out, 0, 0))).Unit
	local forearm = (wristAt - elbow).Magnitude
	local handLength = handPart.Size.Y
	local pts = piecePoints(body:FindFirstChild(armName), rest[armName])
	-- (the hand: only its base, where the wrap closes over it; the fist's knuckles would blow the outline up)
	for _, p in ipairs(piecePoints(handPart, rest[handName])) do
		if (p - wristAt):Dot(down) < WRIST_ONTO_HAND * handLength + 0.06 then
			table.insert(pts, p)
		end
	end
	local sTop = -WRIST_UP_ARM * forearm
	local sBottom = WRIST_ONTO_HAND * handLength
	local o = limbOutline(pts, wristAt, down, front, lateral, sTop - 0.09, sBottom + 0.06)
	if o == nil then
		return nil
	end
	local helper = side .. "WristHalf"
	local len = sBottom - sTop
	local marks: { Mark } = {
		{ name = "Tail", field = function(a, s)
			-- (on the back of the wrist, BACK = TAU / 2 from the front: the wrap's end, from the top band down)
			local x = wrapAngle(a - math.pi)
			return math.min(0.55 - math.abs(x), (s - (sTop + 0.16 * len)) , (sTop + 0.62 * len) - s)
		end },
		{ name = "Stripes", field = function(_a, s)
			return 0.035 * len - math.min(math.abs(s - (sTop + 0.10 * len)), math.abs(s - (sBottom - 0.10 * len)))
		end },
	}
	local rings = ringsFor(sTop, sBottom, 0.035, WRIST_EASE, WRIST_LIP)
	local bump = function(a: number, s: number): number
		-- (the tail stands proud of the band under it)
		local x = math.abs(wrapAngle(a - math.pi))
		local inS = (s > sTop + 0.16 * len) and (s < sTop + 0.62 * len)
		return if inS and x < 0.55 then 0.010 * math.clamp((0.55 - x) / 0.12, 0, 1) else 0
	end
	local follow = crossing(0, 2, 1, 0.03, 0.12)
	local points, faces, colours, followOf = tube(o, wristAt, down, front, lateral, 32, rings, marks, follow, bump)
	return {
		piece = { points = points, faces = faces, colours = colours, follow = followOf },
		joints = { armName, handName, helper },
		helpers = { [helper] = { ["in"] = armName, half_of = handName, at = { wristAt.X, wristAt.Y, wristAt.Z } } },
		triangles = #faces // 4,
	}
end

return MuscleGearLimbs
