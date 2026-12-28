--!strict
--!native
--!optimize 2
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

local OutlineMaths = require(script.Parent:WaitForChild("OutlineMaths"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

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
	-- (a jogger leg only: its top ring's points, 0-based, in order round the leg: MuscleWear sews the seat's hem to it)
	rim: { number }?,
	-- (how the limb runs, for a skin's picture round it: MuscleGear.bandUV; `outer` is the side away from the body, so
	--  the two sides of a pair are mirror images)
	frame: { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }?,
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
		at[id] = rest:PointToWorldSpace(em:GetPosition(id) * grow)
	end
	-- (only points of real surfaces, as MuscleGearFit.piecePoints: an upper arm's piece carries two invisible specks at
	--  opposite corners of its box, which hold its size. Counted as skin, the one above and behind the right shoulder
	--  pulled a sleeve out into a long thorn there: the bench shirt's right sleeve too, Studio 2026-12-22)
	local real: { [number]: boolean } = {}
	for _, face in ipairs(em:GetFaces()) do
		local ids = em:GetFaceVertices(face)
		local pa, pb, pc = at[ids[1]], at[ids[2]], at[ids[3]]
		if math.max((pb - pa).Magnitude, (pc - pb).Magnitude, (pa - pc).Magnitude) > 1e-3 then
			real[ids[1]], real[ids[2]], real[ids[3]] = true, true, true
		end
	end
	for _, id in ipairs(em:GetVertices()) do
		if real[id] then
			table.insert(out, at[id])
		end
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

-- A piece's points with the OTHER side's same piece mirrored onto it (left and right of the body are mirror images
-- across x = 0 at rest): what a garment that must be the same on both sides is drawn round.
local function bothSides(body: Instance, rest: { [string]: CFrame }, name: string): { Vector3 }
	local out = piecePoints(body:FindFirstChild(name), rest[name])
	local other = if string.sub(name, 1, 4) == "Left" then "Right" .. string.sub(name, 5) else "Left" .. string.sub(name, 6)
	for _, p in ipairs(piecePoints(body:FindFirstChild(other), rest[other])) do
		table.insert(out, Vector3.new(-p.X, p.Y, p.Z))
	end
	return out
end

-- (for what is made round a limb elsewhere: a boot's shaft, server MuscleGown)
function MuscleGearLimbs.around(body: Instance, rest: { [string]: CFrame }, name: string): { Vector3 }
	return bothSides(body, rest, name)
end

-- 2D convex hull (monotone chain); points { x, y }.
local hull = OutlineMaths.hull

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
		OutlineMaths.breathe()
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
type Ring = { s: number, off: number, fixed: number?, scale: number?, drop: number? } -- fixed: a radius of its own (the
-- lip's turn-in to the skin); scale: the outline's radius times this (a rounded end closing in); drop: the ring is
-- this much further along the limb on the `side` side, half of it at the front and back, nothing opposite (a slanted hem)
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
		local lean = 0.5 + 0.5 * math.sin(a)
		local s = (ra.s + (ra.drop or 0) * lean) * (1 - t) + (rb.s + (rb.drop or 0) * lean) * t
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

-- JOGGER LEGS (2026-12-22, kind "pant"): the knee sleeve's own tube and knee, made long and loose: from just under the
-- hem of the joggers' seat (MuscleGearFit.singlet, cut "joggers") down to a gathered cuff above the ankle.
local PANT_EASE = 0.035 -- loose (the seat's legs stand as far off the thigh: MuscleGearFit JOG_EASE)
local PANT_SEAM = 0.05 -- the leg's top ring sits this far under the seat's hem; a sewn band joins the two
local PANT_BOTTOM = 0.88 -- of the shin below the knee: the cuff ends just above the shoe
local PANT_CUFF = 0.12 -- the cuff's height (x leg size)
local PANT_CUFF_EASE = 0.014 -- the cuff gathers the cloth in to the ankle
local PANT_K = 20 -- points round the leg (about 1,300 triangles a leg; 24 and closer rings were 2,000 to 2,600)
-- A LONG SLEEVE'S LOWER HALF (2026-12-22, kind "arm"): the jogger leg's tube on the ARM, from the middle of the upper
-- arm over the elbow to a cuff at the wrist. An elbow is a knee turned round: the forearm folds FORWARD and the
-- joint's point sticks out BEHIND, so the arm's frame calls the arm's back its "front" and everything the knee does
-- for a kneecap (the band, the push, the two-sided cloth) serves the elbow's point.
local ARM_EASE = 0.020 -- slim (under a wrist wrap's 0.030)
local ARM_BOTTOM = 0.98 -- of the forearm below the elbow: the cuff reaches the hand (0.93 left a band of wrist skin)
-- (THE CROOK OF THE ELBOW: bent, the cloth above the joint on the arm's front turned with the forearm INTO the upper
--  arm, and a crescent of skin came through it on the heavy bodies, Studio 2026-12-22. On the crook's side the cloth
--  above the joint now starts turning only this share of the way up the band: it rides the upper arm almost to the
--  fold. And the whole band stands a share of the arm's own thickness further off: a sleeve bunches at the elbow.)
local ARM_CROOK_BAND = 0.2
local ARM_ELBOW_ROOM = 0.07
local ARM_CUFF = 0.08 -- the cuff's height (x arm size)
local ARM_K = 20 -- points round the arm (the upper half's too: MuscleGearLimbs.sleeve)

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

-- The arm as a leg frame (see ARM_EASE above): shoulder / elbow / wrist for hip / knee / ankle, `front` = the arm's BACK.
local function armFrame(rest: { [string]: CFrame }, joints: Joints, side: string)
	local shoulder = jointPlace(rest, joints, side .. "Shoulder", side .. "UpperArm")
	local elbow = jointPlace(rest, joints, side .. "Elbow", side .. "LowerArm")
	local wrist = jointPlace(rest, joints, side .. "Wrist", side .. "Hand")
	if not (shoulder and elbow and wrist) then
		return nil
	end
	local down = (wrist - shoulder).Unit
	local back = (Vector3.new(0, 0, 1) - down * down:Dot(Vector3.new(0, 0, 1))).Unit
	local out = if elbow.X >= 0 then 1 else -1
	local lateral = (Vector3.new(out, 0, 0) - down * down:Dot(Vector3.new(out, 0, 0)) - back * back:Dot(Vector3.new(out, 0, 0))).Unit
	return { hip = shoulder, knee = elbow, ankle = wrist, down = down, front = back, side = lateral,
		thigh = (elbow - shoulder).Magnitude, shin = (wrist - elbow).Magnitude }
end

-- The angle (0 front, TAU / 4 outer side, TAU / 2 back) wrapped to -pi .. pi.
local function wrapAngle(a: number): number
	return (a + math.pi) % TAU - math.pi
end

--[[
	A knee sleeve (kind "sleeve") or knee wrap (kind "wrap") for `side` ("Left" / "Right") of the body. Colours:
	sleeve Body, Stripes; wrap Body, Stripes, Accent (the shop's names).
]]
function MuscleGearLimbs.knee(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string, kind: string,
	hem: { Vector3 }?): Cloth?
	local arm = kind == "arm" -- (a long sleeve's lower half: the jogger leg's tube on the arm, see ARM_EASE)
	local f = if arm then armFrame(rest, joints, side) else legFrame(rest, joints, side)
	if f == nil then
		return nil
	end
	local upperName, lowerName = side .. (if arm then "UpperArm" else "UpperLeg"), side .. (if arm then "LowerArm" else "LowerLeg")
	-- (a jogger leg is drawn round both legs, the other one mirrored onto this: left and right exactly even)
	local even = kind == "pant" or arm
	local pts = if even then bothSides(body, rest, upperName) else piecePoints(body:FindFirstChild(upperName), rest[upperName])
	local thighCount = #pts -- (the thigh's points come first, then the shin's)
	for _, p in ipairs(if even then bothSides(body, rest, lowerName) else piecePoints(body:FindFirstChild(lowerName), rest[lowerName])) do
		table.insert(pts, p)
	end
	local wrap = kind == "wrap"
	local pant = kind == "pant" or arm
	local sTop = -(if wrap then WRAP_ABOVE else SLEEVE_TOP) * f.thigh
	local sBottom = (if wrap then WRAP_SPAN else SLEEVE_BOTTOM) * f.shin
	if pant then
		-- (a jogger leg: from just under the seat's hem, hem = that ring's points, to the ankle)
		local low = -math.huge
		for _, p in ipairs(hem or {}) do
			low = math.max(low, (p - f.knee):Dot(f.down))
		end
		if low == -math.huge then
			return nil
		end
		sTop = low + PANT_SEAM
		sBottom = (if arm then ARM_BOTTOM else PANT_BOTTOM) * f.shin
	end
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
	-- (how far above the joint the band reaches at angle a: all the way, but on an arm only ARM_CROOK_BAND of it on the
	--  crook's side, see there)
	local function topAt(a: number?): number
		if not arm or a == nil then
			return bendTop
		end
		return bendTop * math.clamp(0.5 + math.cos(a), ARM_CROOK_BAND, 1)
	end
	local function turnAt(s: number, a: number?): number -- (how far, 0 .. 1 of the knee's bend, the cloth at s has turned)
		s = shifted(s, a)
		return if s < 0 then 0.5 * (1 - math.clamp(s / topAt(a), 0, 1)) else 0.5 + 0.5 * math.clamp(s / bottomAt(a), 0, 1)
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
	local turnSign = if arm then 1 else -1 -- (an elbow folds the other way: the forearm turns about +X by plus the bend)
	local reachTop, reachBottom = sTop * MuscleGearLimbs.BentReach.top, sBottom * MuscleGearLimbs.BentReach.bottom
	if not wrap then
		reachTop, reachBottom = bendTop, bendBottom -- (a sleeve: only the knee band shares the bend)
	end
	local skinCount = #pts -- (the skin itself; the bent points follow)
	-- (where the skin at a bend sits under the cloth at rest: the calf turned about the knee, then everything turned
	--  back by as far as the cloth over it turns)
	local function underCloth(p: Vector3, i: number, bend: number): Vector3
		local q = if i > thighCount then f.knee + CFrame.fromAxisAngle(hinge, turnSign * bend):VectorToWorldSpace(p - f.knee) else p
		local back = q
		for _ = 1, 3 do
			local s = (back - f.knee):Dot(f.down)
			back = f.knee + CFrame.fromAxisAngle(hinge, -turnSign * bend * turnAt(s, angleOf(back))):VectorToWorldSpace(q - f.knee)
		end
		return back
	end
	for _, degrees in ipairs(if wrap then MuscleGearLimbs.KneeBends else MuscleGearLimbs.SleeveBends) do
		OutlineMaths.breathe()
		local bend = math.rad(degrees)
		for i = 1, skinCount do
			if i % 200 == 0 then
				OutlineMaths.breathe()
			end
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
	-- (a jogger leg has helpers of its own: its kneecap's push is its own, and a knee sleeve may be on the same leg)
	local tag = if arm then "SleeveElbow" elseif pant then "PantKnee" else "Knee"
	local helper = side .. tag .. "Half"
	local jointNames = { upperName, lowerName, helper }
	local capHelper = side .. tag .. "Cap"
	local quarter, threeQuarter = side .. tag .. "Quarter", side .. tag .. "ThreeQuarter"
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
	local stripColours: { string }? = nil
	if wrap then
		local built = wrapStrap(o, f, sTop, sBottom, follow)
		return {
			piece = built,
			joints = jointNames,
			helpers = { [helper] = { ["in"] = upperName, half_of = lowerName, at = { f.knee.X, f.knee.Y, f.knee.Z } } },
			triangles = #built.faces // 4,
			frame = { at = f.knee, down = f.down, front = f.front, outer = f.side },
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
	if pant then
		-- (no markings; rings close together round the knee, wide apart elsewhere; the cloth gathered into a cuff)
		marks = {}
		K = if arm then ARM_K else PANT_K
		local size = (f.thigh + f.shin) / (if arm then 1.74 else 2.05) -- (1 on the 59 kg body's legs / arms)
		local cuffTop = sBottom - (if arm then ARM_CUFF else PANT_CUFF) * size
		local gatherTop = cuffTop - 0.06 * size
		local loose = if arm then ARM_EASE else PANT_EASE
		local main, band = if arm then "Body" else "Main", if arm then "Trim" else "Piping"
		rings = { { s = sTop, off = loose } }
		local strips: { string } = {}
		local s = sTop
		while s < gatherTop - 1e-4 do
			local fine = s > bendTop * 1.6 - 0.05 and s < bendBottom * 1.6 + 0.05
			s = math.min(s + (if fine then (if arm then 0.07 else 0.055) else 0.14), gatherTop)
			table.insert(rings, { s = s, off = loose })
			table.insert(strips, main)
		end
		for _, ring in ipairs({
			{ s = cuffTop, off = PANT_CUFF_EASE + 0.004, colour = main }, -- (the gather)
			{ s = cuffTop + 0.010, off = PANT_CUFF_EASE + 0.012, colour = band }, -- (the cuff: a ribbed band, a little proud)
			{ s = sBottom - 0.010, off = PANT_CUFF_EASE + 0.012, colour = band },
			{ s = sBottom + 0.003, off = PANT_CUFF_EASE + 0.007, colour = band },
			{ s = sBottom - 0.012, off = 0, fixed = 0.004, colour = band }, -- (turned in to the skin)
		}) do
			table.insert(rings, { s = ring.s, off = ring.off, fixed = ring.fixed })
			table.insert(strips, ring.colour)
		end
		stripColours = strips
		if arm then
			-- (room round the elbow: a share of the arm's own thickness there, fading out over twice the band)
			bump = function(a: number, sAt: number): number
				local w = 1 - math.clamp(sAt / ((if sAt < 0 then bendTop else bendBottom) * 2), 0, 1)
				return ARM_ELBOW_ROOM * sample(o, a, sAt, 0) * w * w * (3 - 2 * w)
			end
		end
	end
	local points, faces, colours, followOf = tube(o, f.knee, f.down, f.front, f.side, K, rings, marks, follow, bump, stripColours)
	-- (a jogger leg's top ring, in order round the leg: the seat's hem is sewn to it)
	local rim: { number }? = nil
	if pant then
		local found: { { number } } = {}
		for id = 0, #points // 3 - 1 do
			local d = Vector3.new(points[id * 3 + 1], points[id * 3 + 2], points[id * 3 + 3]) - f.knee
			if math.abs(d:Dot(f.down) - sTop) < 1e-4 then
				table.insert(found, { id, math.atan2(d:Dot(f.side), d:Dot(f.front)) })
			end
		end
		table.sort(found, function(a, b)
			return a[2] < b[2]
		end)
		rim = table.create(#found, 0)
		for i, entry in ipairs(found) do
			(rim :: { number })[i] = entry[1]
		end
	end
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
		frame = { at = f.knee, down = f.down, front = f.front, outer = f.side },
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
		rim = rim,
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
		{ s = sApex - 0.016, off = 0, scale = 0 }, -- (closed at the top: see MuscleGearLimbs.sleeve)
		{ s = sApex - 0.012, off = 0, scale = 0.25 }, -- (the top, closing over the shoulder cap)
		{ s = sApex + 0.006, off = e * 0.6, scale = 0.8 },
		{ s = sApex + 0.03, off = e },
	}
	local colours: { string } = { "Shoulder", "Shoulder", "Shoulder" }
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

-- ---------------------------------------------------------------- plain sleeves (T-shirt, long sleeve)

-- (2026-12-22, the CLOTHES page's shirts on the muscle body; their body is MuscleGearFit.top)
local SLEEVE_TOP_EASE = 0.014 -- over the shoulder cap: close, so it lies under a singlet's strap as the bench shirt's does
local SLEEVE_LOOSE = 0.026 -- further down the cloth stands off the arm (a real sleeve, not a skin copy)
-- HOW FAR THE SLEEVE HANGS STRAIGHT below the shoulder muscle instead of following the arm in (0 = the arm's own
-- outline, 1 = straight down from the shoulder's widest ring). It was 1; on the trained bodies that changes little
-- (their arm under the shoulder is nearly as wide as the hull), so this is only a little slack.
local SLEEVE_HANG = 0.50
-- THE HEM IS LOWER ON THE OUTSIDE OF THE ARM than at the armpit, as a real T-shirt's sleeve is cut (long over the
-- shoulder, short under the arm): by this share of the torso's height on the outside, half of it in front and
-- behind, nothing at the armpit. The hem was square to the arm: the arms hang turned out, so it sat HIGHER on the
-- outside, right under the shoulder muscle, and the sleeve was a round cap on a ball with the arm coming out under
-- it (user 2026-12-22, looking at the game: "shoulder look a little too round like its armor"). The same share on
-- every build and both sides, so sleeves stay even.
local SLEEVE_DROP = 0.08
-- A T-SHIRT'S SLEEVE IS AS LONG AS THE SHIRT IS BIG (user 2026-12-22, looking at the coach bodies: "make sure sleeves
-- are all even, cs the skinny build sleeves cover more than the other people sleev"): its length is a share of the
-- TORSO's height (waist joint to shoulder joint), as a real shirt's sleeve goes with its size, not a share of the arm.
-- It was 0.52 of the upper arm: on every player build and three coaches that is 23 to 26% of the torso, but on the
-- lanky coach (long arms, short torso) 39%, a sleeve reaching far down his arm. Kept between two shares of the upper
-- arm so no arm is left bare to the shoulder or covered to the elbow.
local SLEEVE_SHORT_TORSO = 0.287 -- (0.45 studs on the 59 kg body, where it was approved by eye: 0.52 of its upper arm)
local SLEEVE_SHORT_MIN, SLEEVE_SHORT_MAX = 0.30, 0.62 -- (of the upper arm, from the shoulder joint)
local SLEEVE_HEM = 0.0255 -- the hem band's height (x the torso's height)
local SLEEVE_LONG_EASE = 0.020 -- a long sleeve below the shoulder: slim, and under a wrist wrap's 0.030 (ARM_EASE is its lower half's)

--[[
	A plain shirt's sleeve for `side`: closed over the shoulder cap like the bench shirt's sleeve, then a tube that
	hangs a little off the arm (SLEEVE_HANG), ending in a hem band turned in to the skin; a T-shirt's hem is lower on
	the outside of the arm than at the armpit (SLEEVE_DROP). "Tee": to mid upper arm, riding the upper arm exactly as its skin does. "LongSleeve":
	the same down to the middle of the upper arm, then a lower half sewn on that crosses the elbow like a knee
	sleeve's knee (MuscleGearLimbs.knee, kind "arm") down to a cuff at the wrist. Colours: Body, Trim.
]]
function MuscleGearLimbs.sleeve(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string, style: string): Cloth?
	local armName, foreName = side .. "UpperArm", side .. "LowerArm"
	local shoulder = jointPlace(rest, joints, side .. "Shoulder", armName)
	local elbow = jointPlace(rest, joints, side .. "Elbow", foreName)
	local wrist = jointPlace(rest, joints, side .. "Wrist", side .. "Hand")
	if not (shoulder and elbow and wrist) then
		return nil
	end
	local long = style == "LongSleeve"
	local down = (elbow - shoulder).Unit
	local front = (Vector3.new(0, 0, -1) - down * down:Dot(Vector3.new(0, 0, -1))).Unit
	local out = if shoulder.X >= 0 then 1 else -1
	local lateral = (Vector3.new(out, 0, 0) - down * down:Dot(Vector3.new(out, 0, 0)) - front * front:Dot(Vector3.new(out, 0, 0))).Unit
	-- (LEFT AND RIGHT EXACTLY EVEN: the sleeve is drawn round this arm AND the other arm mirrored onto it, so both
	--  sleeves are one shape, mirrored, and each covers its own arm; the stored arms differ by a few hundredths)
	local pts = bothSides(body, rest, armName)
	if #pts == 0 then
		return nil
	end
	local sApex = math.huge
	for _, p in ipairs(pts) do
		sApex = math.min(sApex, (p - shoulder):Dot(down))
	end
	local armLength = (elbow - shoulder).Magnitude
	local waistAt = jointPlace(rest, joints, "Waist", "UpperTorso")
	local torso = if waistAt then math.max(shoulder.Y - waistAt.Y, 0.5) else armLength * 1.8
	local shortEnd = math.clamp(SLEEVE_SHORT_TORSO * torso, SLEEVE_SHORT_MIN * armLength, SLEEVE_SHORT_MAX * armLength)
	-- (a long sleeve's upper half stops at the middle of the upper arm, where its lower half is sewn on)
	local sEnd = if long then 0.5 * armLength else shortEnd
	-- (the hem's slant, SLEEVE_DROP: never nearer the elbow than a fifth of the upper arm; a long sleeve has none)
	local drop = if long then 0 else math.clamp(SLEEVE_DROP * torso, 0, math.max(0.80 * armLength - sEnd, 0))
	local o = limbOutline(pts, shoulder, down, front, lateral, sApex - 0.05, sEnd + drop + 0.1)
	if o == nil then
		return nil
	end
	-- (straightened only SLEEVE_HANG of the way: the rest of the way the cloth follows the arm in under the shoulder)
	do
		local own: { { number } } = table.create(o.n)
		for i = 1, o.n do
			own[i] = table.clone(o.rows[i])
		end
		straighten(o)
		for i = 1, o.n do
			local row, was = o.rows[i], own[i]
			for k = 1, KF do
				row[k] = was[k] + (row[k] - was[k]) * SLEEVE_HANG
			end
		end
	end
	local hem = if long then 0 else SLEEVE_HEM * torso
	local rings: { Ring } = {
		-- (CLOSED AT THE TOP: a ring drawn in to one point. Without it the cap ended in a small open ring, and the
		--  shoulder showed through it as a round dot whenever the top of the arm faced the camera, Studio 2026-12-22)
		{ s = sApex - 0.016, off = 0, scale = 0 },
		{ s = sApex - 0.012, off = 0, scale = 0.25 }, -- (the top, closing over the shoulder cap)
		{ s = sApex + 0.006, off = SLEEVE_TOP_EASE * 0.6, scale = 0.8 },
		{ s = sApex + 0.03, off = SLEEVE_TOP_EASE },
	}
	local colours: { string } = { "Body", "Body", "Body" }
	local from, to = sApex + 0.03, sEnd - hem
	-- (a short sleeve loosens toward its hem; a long one stays as slim as its lower half)
	local looseTo = if long then SLEEVE_LONG_EASE else SLEEVE_LOOSE
	local function easeAt(s: number): number
		return SLEEVE_TOP_EASE + (looseTo - SLEEVE_TOP_EASE) * math.clamp((s - from) / math.max(shortEnd - from, 0.05), 0, 1)
	end
	do
		-- (the slant grows from the shoulder joint's height to the hem, so the rings fan out evenly down the outside)
		local slantFrom = math.max(from, 0)
		local n = math.max(2, math.ceil((to - from + drop) / 0.07))
		for i = 1, n do
			local s = from + (to - from) * i / n
			table.insert(rings, { s = s, off = easeAt(s), drop = drop * math.clamp((s - slantFrom) / math.max(to - slantFrom, 0.05), 0, 1) })
			table.insert(colours, "Body")
		end
	end
	if not long then
		local e = easeAt(sEnd)
		for _, ring in ipairs({
			{ s = sEnd - hem + 0.004, off = e + 0.005, drop = drop }, -- (the hem band: a little proud of the sleeve)
			{ s = sEnd - 0.004, off = e + 0.005, drop = drop },
			{ s = sEnd + 0.002, off = e + 0.002, drop = drop },
			{ s = sEnd - 0.012, off = 0, fixed = 0.004, drop = drop }, -- (turned in to the skin)
		}) do
			table.insert(rings, ring :: Ring)
			table.insert(colours, "Trim")
		end
	end
	local K = if long then ARM_K else 24
	local points, faces, colourNames, followOf = tube(o, shoulder, down, front, lateral, K, rings, {}, function(_s: number): { number }
		return { 0, 1 }
	end, nil, colours)
	if not long then
		return {
			piece = { points = points, faces = faces, colours = colourNames, follow = followOf },
			joints = { armName },
			helpers = {},
			triangles = #faces // 4,
			frame = { at = shoulder, down = down, front = front, outer = lateral },
		}
	end
	-- A LONG SLEEVE'S LOWER HALF: the jogger leg's own tube on the arm (MuscleGearLimbs.knee, kind "arm": the elbow
	-- crossed like a knee, with the elbow's point for a kneecap), from the upper half's bottom ring to a cuff at the
	-- wrist; the two halves sewn into one piece. (The first long sleeve was one plain tube sharing the bend round the
	-- elbow: bent, the upper arm's end and the forearm came through it, Studio 2026-12-22.)
	local ring: { { number } } = {}
	for id = 0, #points // 3 - 1 do
		local d = Vector3.new(points[id * 3 + 1], points[id * 3 + 2], points[id * 3 + 3]) - shoulder
		if math.abs(d:Dot(down) - sEnd) < 1e-4 then
			table.insert(ring, { id, math.atan2(d:Dot(lateral), d:Dot(front)) })
		end
	end
	table.sort(ring, function(a, b)
		return a[2] < b[2]
	end)
	local hemIds: { number } = table.create(#ring, 0)
	local hemPoints: { Vector3 } = table.create(#ring)
	for i, entry in ipairs(ring) do
		hemIds[i] = entry[1]
		hemPoints[i] = Vector3.new(points[entry[1] * 3 + 1], points[entry[1] * 3 + 2], points[entry[1] * 3 + 3])
	end
	local lower = MuscleGearLimbs.knee(body, rest, joints, side, "arm", hemPoints)
	if lower == nil or lower.rim == nil then
		return nil
	end
	-- (the lower half's joints start with the upper arm, as this half's only joint does: one list serves both)
	local whole: Built = { points = points, faces = faces, colours = colourNames, follow = followOf }
	local base = #points // 3
	merge(whole, lower.piece.points, lower.piece.faces, lower.piece.colours, lower.piece.follow)
	local rim = table.create(#lower.rim, 0)
	for i, id in ipairs(lower.rim) do
		rim[i] = id + base
	end
	MuscleGear.sew(whole :: any, hemIds, rim, "Body")
	return {
		piece = whole,
		joints = lower.joints,
		helpers = lower.helpers,
		triangles = #whole.faces // 4,
		frame = { at = shoulder, down = down, front = front, outer = lateral },
	}
end

-- ---------------------------------------------------------------- sneakers

-- (2026-12-22, the CLOTHES page's shoes on the muscle body)
local SHOE_EASE = 0.028 -- the upper off the foot
local SHOE_SOLE = 0.085 -- the sole's height (x foot size: 1 on the 59 kg foot)
local SHOE_SOLE_OUT = 0.018 -- the sole stands out past the upper all round (a small welt: 0.03 past a narrower upper read as a flipper)
local SHOE_COLLAR = 0.07 -- the collar's top, above the ankle joint (x foot size)
local SHOE_STEP = 0.035 -- the upper's rings, this far apart up the shoe (x foot size)
local SHOE_K = 28 -- points round the shoe
-- (THE SHIN STANDS IN THE SHOE: the lower leg's piece reaches down to the floor as the heel, and turns about the ankle
--  joint while the shoe rides the foot. The shoe is fitted round the shin's bottom as it stands AND turned these many
--  degrees either way, so a walking or squatting ankle stays inside the heel and the collar. Read at fit time.)
MuscleGearLimbs.ShoeBends = { -25, -12, 12, 25 }

-- (on: the body piece the shoe is welded to; joints: what its points follow, the foot and, for the heel cup, the shin)
export type Stiff = { piece: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } }, on: string,
	joints: { string }, triangles: number }

--[[
	A sneaker for `side`: one piece riding the foot. Built in level rings round the foot from the floor up: a
	sole standing out past the upper, the upper narrowing over the toes and the instep to a padded collar round the
	ankle that turns in to the skin. Each ring is the convex outline of everything at and above its height, so the shoe
	never overhangs. Colours: Sole; Upper; Trim (the toe cap, the heel tab and the collar); Lace (the strip up the
	instep).
	THE HEEL CUP: the body's heel is the bottom of the SHIN's piece, and turns about the ankle while the shoe rides the
	foot: lifting the heel in a stride swung it out through the sole (a spot of skin under the shoe, Studio 2026-12-22).
	So inside the shoe a close cup in the shoe's own colours wraps the shin's bottom and rides the SHIN: whatever the
	ankle does, what comes through the shoe there is more shoe, never skin.
]]
function MuscleGearLimbs.shoe(body: Instance, rest: { [string]: CFrame }, joints: Joints, side: string): Stiff?
	local footName, legName = side .. "Foot", side .. "LowerLeg"
	local ankle = jointPlace(rest, joints, side .. "Ankle", footName)
	-- (drawn round both feet and shins, the other side mirrored onto this: left and right shoes exactly even)
	local footPts = bothSides(body, rest, footName)
	if ankle == nil or #footPts == 0 then
		return nil
	end
	local y0, zToe, zHeel, x0, x1 = math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, p in ipairs(footPts) do
		y0 = math.min(y0, p.Y)
		zToe, zHeel = math.min(zToe, p.Z), math.max(zHeel, p.Z)
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
	end
	local size = (zHeel - zToe) / 0.837
	local yCollar = ankle.Y + SHOE_COLLAR * size
	local pts: { Vector3 } = table.clone(footPts)
	local bends = { 0 }
	for _, degrees in ipairs(MuscleGearLimbs.ShoeBends) do
		table.insert(bends, degrees)
	end
	local shin: { Vector3 } = {} -- (the shin's bottom as it stands: the heel cup is drawn round it)
	for _, p in ipairs(bothSides(body, rest, legName)) do
		if p.Y < yCollar + 0.2 * size then
			table.insert(shin, p)
			for _, degrees in ipairs(bends) do
				local q = ankle + CFrame.fromAxisAngle(Vector3.xAxis, math.rad(degrees)):VectorToWorldSpace(p - ankle)
				-- (not what the turn swings under the floor: a planted heel cannot go there, and counted, it stretched
				--  the sole out behind the shoe like a flipper)
				if q.Y < yCollar + 0.03 and q.Y > y0 - 0.01 then
					table.insert(pts, q)
					zHeel = math.max(zHeel, q.Z)
					x0, x1 = math.min(x0, q.X), math.max(x1, q.X)
				end
			end
		end
	end
	local cx, cz = (x0 + x1) / 2, ankle.Z
	local sx, sFront, sBack = (x1 - x0) / 2, cz - zToe, zHeel - cz
	-- (the directions the rings' points lie in: close together toward the toe and the heel, where the outline is far)
	local dirs: { Vector2 } = table.create(SHOE_K)
	for k = 0, SHOE_K - 1 do
		local phi = TAU * k / SHOE_K
		dirs[k + 1] = Vector2.new(math.sin(phi) * sx, -math.cos(phi) * (if math.cos(phi) > 0 then sFront else sBack)).Unit
	end
	-- how far the convex outline of the points at or above `yFrom` reaches from the middle, in each direction
	-- (rom and yTo: of other points, and only up to a height: the heel cup's rings)
	local function reach(yFrom: number, from: { Vector3 }?, yTo: number?): { number }
		local flat: { { number } } = {}
		for _, p in ipairs(from or pts) do
			if p.Y >= yFrom and (yTo == nil or p.Y <= yTo) then
				table.insert(flat, { p.X - cx, p.Z - cz })
			end
		end
		local out = table.create(SHOE_K, 0)
		if #flat < 3 then
			return out
		end
		local poly = hull(flat)
		local n = #poly
		for k, d in ipairs(dirs) do
			local best = 0
			for i = 1, n do
				local a, b = poly[i], poly[i % n + 1]
				local ex, ey = b[1] - a[1], b[2] - a[2]
				local den = d.X * ey - d.Y * ex
				if math.abs(den) >= 1e-9 then
					local t = (a[1] * ey - a[2] * ex) / den
					local u = (a[1] * d.Y - a[2] * d.X) / den
					if t > 0 and u >= -1e-6 and u <= 1 + 1e-6 then
						best = math.max(best, t)
					end
				end
			end
			out[k] = best
		end
		return out
	end
	-- the rings, from the sole's underside up over the collar: { height, each point's distance out, colour of the strip
	-- from this ring to the next }
	type ShoeRing = { y: number, r: { number }, strip: string, upper: number? }
	local rings: { ShoeRing } = {}
	local function ring(y: number, base: { number }, add: number, strip: string, upper: number?)
		local r = table.create(SHOE_K, 0)
		for k = 1, SHOE_K do
			r[k] = math.max(base[k] + add, 0.01)
		end
		table.insert(rings, { y = y, r = r, strip = strip, upper = upper })
	end
	local all = reach(-math.huge)
	local soleTop = y0 + SHOE_SOLE * size
	local soleOut = SHOE_EASE + SHOE_SOLE_OUT * size
	ring(y0 - 0.004, all, soleOut - 0.014, "Sole")
	ring(y0 + 0.014, all, soleOut, "Sole")
	ring(soleTop, all, soleOut, "Sole")
	local step = SHOE_STEP * size
	local count = math.max(2, math.ceil((yCollar - soleTop) / step))
	for i = 0, count do
		local y = soleTop + (yCollar - soleTop) * i / count
		-- (the outline of everything from half a step under this ring up: its flat faces stay outside the foot)
		-- (the upper leaves the sole straight up, as wide as the foot's whole print, and narrows from the next ring)
		-- (a whole step under the ring, not half: a point of the foot between two rings is then inside both rings' outlines,
		--  so inside the flat faces between them; with half a step a speck of the foot's side came through, Studio 2026-12-22)
		ring(y, if i == 0 then all else reach(y - step), SHOE_EASE + (if i == count then 0.008 else 0),
			if i >= count - 1 then "Trim" else "Upper", i)
	end
	do
		-- (the collar turns in and down to the skin)
		local top = rings[#rings]
		local r = table.create(SHOE_K, 0)
		for k = 1, SHOE_K do
			r[k] = math.max((top.r[k] - SHOE_EASE - 0.008) * 0.72, 0.01)
		end
		table.insert(rings, { y = yCollar - 0.02 * size, r = r, strip = "Trim" })
	end
	local points: { number } = {}
	local faces: { number } = {}
	local colours: { string } = {}
	local function colourOf(name: string): number
		local at = table.find(colours, name)
		if at == nil then
			table.insert(colours, name)
			at = #colours
		end
		return (at :: number) - 1
	end
	for _, rg in ipairs(rings) do
		for k = 1, SHOE_K do
			table.insert(points, cx + dirs[k].X * rg.r[k])
			table.insert(points, rg.y)
			table.insert(points, cz + dirs[k].Y * rg.r[k])
		end
	end
	local function at(id: number): Vector3
		return Vector3.new(points[id * 3 + 1], points[id * 3 + 2], points[id * 3 + 3])
	end
	-- (which way round the faces go: from the sole's wall, against the shoe's middle line)
	local flip
	do
		local a, b, c = at(SHOE_K), at(SHOE_K + 1), at(2 * SHOE_K + 1)
		flip = (b - a):Cross(c - a):Dot((a + b + c) / 3 - Vector3.new(cx, a.Y, cz)) < 0
	end
	local function triangle(a: number, b: number, c: number, colour: number)
		table.insert(faces, a)
		table.insert(faces, if flip then c else b)
		table.insert(faces, if flip then b else c)
		table.insert(faces, colour)
	end
	for j = 1, #rings - 1 do
		local rg = rings[j]
		for k = 0, SHOE_K - 1 do
			local k1 = (k + 1) % SHOE_K
			local a, b = (j - 1) * SHOE_K + k, (j - 1) * SHOE_K + k1
			local c, d = j * SHOE_K + k1, j * SHOE_K + k
			local name = rg.strip
			if name == "Upper" and rg.upper then
				-- (the strip's middle direction: the toe is phi 0, the heel phi pi)
				local phi = TAU * (k + 0.5) / SHOE_K
				local fromToe = math.min(phi, TAU - phi)
				if fromToe < math.rad(52) and rg.upper < 2 then
					name = "Trim" -- (the toe cap)
				elseif fromToe < TAU / SHOE_K * 1.01 and rg.upper >= 2 then
					name = "Lace" -- (the strip up the instep)
				elseif math.pi - fromToe < math.rad(27) then
					name = "Trim" -- (the heel tab)
				end
			end
			local colour = colourOf(name)
			triangle(a, b, c, colour)
			triangle(a, c, d, colour)
		end
	end
	-- (the sole's underside: a fan from its middle; seen when the foot lifts)
	table.insert(points, cx)
	table.insert(points, y0 - 0.004)
	table.insert(points, cz)
	local middle = #points // 3 - 1
	local sole = colourOf("Sole")
	for k = 0, SHOE_K - 1 do
		triangle(middle, (k + 1) % SHOE_K, k, sole)
	end
	-- everything so far rides the foot
	local follow: { { number } } = table.create(#points // 3)
	for i = 1, #points // 3 do
		follow[i] = { 0, 1 }
	end
	-- THE HEEL CUP (see above): rings round the shin's bottom from the floor to just under the collar, close on the
	-- skin, each the outline of the shin within a step of its height; a floor under it. It rides the shin.
	if #shin >= 6 then
		local base = #points // 3
		local cupTop = yCollar - 0.02 * size
		local heights = { y0 - 0.002, y0 + SHOE_SOLE * size * 0.5, soleTop }
		local cupCount = 2 -- (hidden inside the shoe: a few rings are enough)
		for i = 1, cupCount do
			table.insert(heights, soleTop + (cupTop - soleTop) * i / cupCount)
		end
		for _, y in ipairs(heights) do
			local r = reach(y - step, shin, y + step)
			for k = 1, SHOE_K do
				local out = math.max(r[k] + 0.012, 0.01)
				table.insert(points, cx + dirs[k].X * out)
				table.insert(points, y)
				table.insert(points, cz + dirs[k].Y * out)
				table.insert(follow, { 1, 1 })
			end
		end
		for j = 1, #heights - 1 do
			for k = 0, SHOE_K - 1 do
				local k1 = (k + 1) % SHOE_K
				local a, b = base + (j - 1) * SHOE_K + k, base + (j - 1) * SHOE_K + k1
				local c, d = base + j * SHOE_K + k1, base + j * SHOE_K + k
				local phi = TAU * (k + 0.5) / SHOE_K
				local name = if heights[j] < soleTop - 1e-4 then "Sole"
					elseif math.pi - math.min(phi, TAU - phi) < math.rad(27) then "Trim"
					else "Upper"
				local colour = colourOf(name)
				triangle(a, b, c, colour)
				triangle(a, c, d, colour)
			end
		end
		table.insert(points, cx)
		table.insert(points, y0 - 0.002)
		table.insert(points, cz)
		table.insert(follow, { 1, 1 })
		local under = #points // 3 - 1
		for k = 0, SHOE_K - 1 do
			triangle(under, base + (k + 1) % SHOE_K, base + k, sole)
		end
	end
	return { piece = { points = points, faces = faces, colours = colours, follow = follow }, on = footName,
		joints = { footName, legName }, triangles = #faces // 4 }
end

-- ---------------------------------------------------------------- wrist wraps

local WRIST_EASE = 0.022 -- tight on the wrist (user 2026-12-26 of the loose tube before it: "that is not wrist wraps")
local WRIST_LIP = 0.008
local WRIST_ONTO_HAND = 0.07 -- of the hand's length past the wrist: over the joint, not out over the palm (it flared there)
local WRIST_UP_ARM = 0.36 -- of the forearm above the wrist ("well up the forearm")
-- Wound round and round, like the real thing: each turn lies on the one before it, its edge a step running slantwise.
local WRIST_TURNS = 2.7 -- turns seen between the two ends
local WRIST_LAYER = 0.026 -- how far each turn stands off the one under it

--[[
	A wrist wrap for `side`. Colours: Body, Stripes (one bold line woven along the wrap, so it winds round with it), Seam
	(the edge of each turn).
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
		if (p - wristAt):Dot(down) < WRIST_ONTO_HAND * handLength + 0.03 then
			table.insert(pts, p)
		end
	end
	local sTop = -WRIST_UP_ARM * forearm
	local sBottom = WRIST_ONTO_HAND * handLength
	local o = limbOutline(pts, wristAt, down, front, lateral, sTop - 0.09, sBottom + 0.03)
	if o == nil then
		return nil
	end
	local helper = side .. "WristHalf"
	local len = sBottom - sTop
	-- (which turn a point is on, counted from the top, and how far down that turn: 0 at its own upper edge, 1 at the next's)
	local function turn(a: number, s: number): (number, number)
		local h = (sBottom - s) / len * WRIST_TURNS + (a % TAU) / TAU
		local whole = math.floor(h)
		return whole, h - whole
	end
	local marks: { Mark } = {
		{ name = "Seam", field = function(a, s)
			local _whole, f = turn(a, s)
			return 0.085 - math.min(f, 1 - f)
		end },
		{ name = "Stripes", field = function(a, s)
			local _whole, f = turn(a, s)
			return 0.13 - math.abs(f - 0.5)
		end },
	}
	local rings = ringsFor(sTop, sBottom, 0.024, WRIST_EASE, WRIST_LIP)
	local bump = function(a: number, s: number): number
		-- (each turn: highest at its lower edge, sinking to nothing where the next one covers it)
		local _whole, f = turn(a, s)
		return WRIST_LAYER * math.min(1 - f, f / 0.10)
	end
	local follow = crossing(0, 2, 1, 0.03, 0.12)
	local points, faces, colours, followOf = tube(o, wristAt, down, front, lateral, 36, rings, marks, follow, bump)
	return {
		piece = { points = points, faces = faces, colours = colours, follow = followOf },
		frame = { at = wristAt, down = down, front = front, outer = lateral },
		joints = { armName, handName, helper },
		helpers = { [helper] = { ["in"] = armName, half_of = handName, at = { wristAt.X, wristAt.Y, wristAt.Z } } },
		triangles = #faces // 4,
	}
end

return MuscleGearLimbs
