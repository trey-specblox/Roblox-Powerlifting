--!strict
--[[
	MuscleGearFit: fits worn gear to ONE muscle body at run time (GAME_DESIGN §38.2). The muscle body has no fixed
	builds, so a garment is not a model per build: it is one DESIGN, drawn afresh on whatever body it is given, from
	that body's own outline. MuscleGear.luau then builds the result into a MeshPart.

	THIS FILE IS A STEP-FOR-STEP COPY of art/scripts/muscle_singlet_fit_01.py (the Blender tool the look was approved
	on; every "why" is written there, with what was tried and dropped). The two must give the same cloth for the same
	body: the tool's SINGLET_GAME mode writes its result for a body read from this game's own data, to hold against
	this module's (tools/studio/MuscleGearFitCheck.luau). Change one, change the other, run the check.

	It works in the tool's axes (z up, facing -y, the lifter's left at +x); the game's (X, Y, Z) is (-x, z, y) there.
	Everything is read from the body's finished pieces (MuscleBody.templatesFor), at rest.

	The singlet in short (the tool has the long version):
	  * OUTLINE: round the trunk and round each thigh, at every 0.03 of height, the body's CONVEX outline as a radius
	    at 72 angles; hollows up to 0.16 tall are bridged. Cloth spans muscles, it never copies the skin.
	  * SHEET: rings round the trunk that divide into two legs at the groin, as trousers are cut.
	  * CUTS: the neck hole and the armholes are rounded solids taken out of the sheet; the faces are clipped along
	    them, so every edge is a smooth curve. Piping and side panels are the same clipping with the colour changed.
	  * HIPS: the trunk of the sheet rides on the hips and chest; each leg goes over to its thigh through a helper
	    joint that turns half as far as the thigh (MuscleGear / MuscleGearJoints); hidden under-layers on the helper
	    and on each thigh's top keep the seat one smooth shape, with no skin, when the hips bend.
]]

local AssetService = game:GetService("AssetService")

local MuscleGearFit = {}

local KF = 72 -- angles the outline is read at
local DZ_FINE = 0.03 -- heights the outline is read at
local K = 32 -- the garment's own columns round the trunk
local M = 8 -- its faces along the line under the crotch
local EASE = 0.022 -- the cloth off the outline
local GROIN_EASE = 0.05
local SPAN = 0.16 -- hollows up to this tall (x class height) are bridged
local PIPE = 0.032
local LEG_LENGTH = 0.50
local SHORTS_LEG = 0.75 -- the shorts' legs are longer than the singlet's (user 2026-12-09: "also make shorts longer")
local HIP_EASE = 0.015
-- (the always-on shorts get more room at the hips: with 0.015 the tops of the thighs came through the front of the shorts
--  in the standing pose, user 2026-12-14 "why am i seeing spikes growing from the side")
local SHORTS_HIP_EASE = 0.035 -- (0.06 until 2026-12-15: the hips read round over the legs, user "the hips are round and the legs are boxy")
-- COMPRESSION LEGS (user 2026-12-15: "the singlet is hovering the leg skin, and not compressing on the skin"): both cuts'
-- legs follow the thigh's own muscles (the singlet's were a convex hull bridging big hollows) this close to the skin,
-- below the top of the leg, and go over from the hips' width to the thigh's over LEG_BLEND_ROWS rings (it jumped in one
-- ring: the sharp point where the seat met the leg)
local LEG_EASE = 0.008
local LEG_BLEND_ROWS = 3
local SHORTS_LEG_SPAN = 0.06 -- (x class height: only small hollows on the thighs are bridged, so the cloth follows the muscles)
local SHORTS_EDGE_EASE = 0.006 -- (studs: the shorts' waistband and hems sit this close on the skin, no gap to see into)
local SHORTS_BACK_ROOM = 0.25 -- (share of the shorts' extra hip room at the back; all of it at the front)
local SHORTS_ROOM_DOWN = 0.14 -- (x class height: how far below the crotch the extra room has faded out)
local DZ_TRUNK = 0.14
local DZ_LEG = 0.09
local UNDER = 0.014
local KU = 24 -- (the hidden thigh covers: enough points round that their flat faces stay outside a thick thigh)
local COVER_STEP = 0.09
local BOWL_EASE = 0.018
local KB = 8
local SHORTS_TOP = 0.02 -- the shorts' waistband ends this far above the waist joint (x class height; 0.30 covered the
-- bottom ab row, user 2026-12-14 "now your covering the bottom abb": the LowerTorso's top is tucked in instead, MuscleBody)
local SHORTS_BAND = 0.07 -- the waistband's height (x class height)
-- (THE WAISTBAND RISES AT THE BACK AND SIDES, user 2026-12-17 "the skinnier build butt its spikes", standing: the upper
--  body's outer skin ends in a jagged rim 0.06-0.08 studs above the old band top all round the 59 kg waist (rays,
--  Studio), and from above its square corners hid bits of the band's grey top. The band now covers that rim behind and
--  at the sides; the front keeps SHORTS_TOP, where a higher band covered the bottom ab row)
local SHORTS_BACK_RISE = 0.11 -- (x class height, added to SHORTS_TOP behind and at the sides; shortsRiseAt)
local CHORD_SAMPLES = 3
local CHORD_KEEP = 0.009 -- how much of the sheet's ease a flat face may lose
local HIDE = 0.008 -- the hidden layers stay this far under the standing sheet
local BALL_EASE = 0.015
local WAIST_BLEND = 0.16
local OVERLAP_ROOM = 0.06 -- (x class height: below the waist, cloth over both trunk pieces stands this far off the outer one)
local SKIRT_HUG = 0.04 -- (x class height: a shorts leg point this far off its thigh still rides it fully)
local SKIRT_FREE = 0.12 -- (x class height: ...and this much further off it rides the hips, sharing SKIRT_FAR_RING of the turn)
local SKIRT_FAR_RING = 0 -- (a leg ring number, 0.5 = a quarter of the hip's turn: tried 2026-12-17, the run's forward thigh
-- came through less (20 -> 12 spots) but the standing idle showed more hip (21-47 -> 38-64); the idle is what players see)
local OUTER_SKIN = 0.05 -- (x class height: where the upper body and hips overlap, a skin within this under the cloth shares
-- in carrying it, by how near it is; fading out to none at twice this)
local FILL = 0.06 -- the body's big triangles are filled with points this far apart before its outline is read
local FRONT, BACK = -math.pi / 2, math.pi / 2
local TAU = 2 * math.pi

type Outline = { cx: number, cy: number, z0: number, n: number, rows: { { number } }, raw: { { number } }? }
type UV = { number } -- { u, v }
type Poly = { UV }
type Grid = { pts: { { Vector3 } }, wrap: boolean, rows: number, cols: number, rigid: string?, leg: string? }

local function round(x: number, places: number): number
	local m = 10 ^ places
	return math.floor(x * m + 0.5) / m
end

local function clamp01(t: number): number
	return math.clamp(t, 0, 1)
end

local function smooth(t: number): number
	t = clamp01(t)
	return t * t * (3 - 2 * t)
end

-- how much of SHORTS_BACK_RISE the waistband takes at this angle round the trunk (front is -Y, the back +Y): none over
-- the front's middle (+-30 degrees), all of it from a little in front of the sides round the back (the trunk's middle
-- sits behind the hips' sides, so "the side" reads a little to the front; at sin 0 the rim still showed there, Studio)
local function shortsRiseAt(angle: number): number
	return smooth((math.sin(angle) + 0.85) / 0.5)
end

-- ---------------------------------------------------------------- the body's pieces, as points in the tool's axes

-- A finished piece's points at rest, its big triangles filled (the body is thinned: its points alone no longer trace
-- its surface; the tool does the same, FILL).
local function piecePoints(part: MeshPart, restAt: Vector3): { Vector3 }
	local em = AssetService:CreateEditableMeshAsync(part.MeshContent)
	local at: { [number]: Vector3 } = {}
	local out: { Vector3 } = {}
	-- (a piece resized after it was made, a coach's own body: its mesh drawn at the part's size)
	local grow = if part.MeshSize.Magnitude > 0 then part.Size / part.MeshSize else Vector3.one
	for _, id in ipairs(em:GetVertices()) do
		at[id] = em:GetPosition(id) * grow + restAt
	end
	-- (only points of real surfaces: MuscleBody.tuckLowerTop keeps the LowerTorso's box with two invisible specks at
	--  its old corners, and the shorts wrapped round them, a bulge where the old glutes were, user 2026-12-14)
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
			local p = at[id]
			table.insert(out, Vector3.new(-p.X, p.Z, p.Y))
		end
	end
	for _, face in ipairs(em:GetFaces()) do
		local ids = em:GetFaceVertices(face)
		local pa, pb, pc = at[ids[1]], at[ids[2]], at[ids[3]]
		local longest = math.max((pb - pa).Magnitude, (pc - pb).Magnitude, (pa - pc).Magnitude)
		local n = math.ceil(longest / FILL)
		if n > 1 then
			for i = 0, n do
				for j = 0, n - i do
					if not ((i == 0 and j == 0) or (i == n and j == 0) or (i == 0 and j == n)) then
						local p = pa + (pb - pa) * (i / n) + (pc - pa) * (j / n)
						table.insert(out, Vector3.new(-p.X, p.Z, p.Y))
					end
				end
			end
		end
	end
	em:Destroy()
	return out
end

-- ---------------------------------------------------------------- outlines

-- 2D convex hull (monotone chain), counter-clockwise; points as { x, y }.
local function hull(pts: { { number } }): { { number } }
	table.sort(pts, function(a, b)
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	local uniq: { { number } } = {}
	for _, p in ipairs(pts) do
		local last = uniq[#uniq]
		if not (last and last[1] == p[1] and last[2] == p[2]) then
			table.insert(uniq, p)
		end
	end
	if #uniq < 3 then
		return uniq
	end
	local function cross(o, a, b)
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local lower: { { number } }, upper: { { number } } = {}, {}
	for _, p in ipairs(uniq) do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do
			table.remove(lower)
		end
		table.insert(lower, p)
	end
	for i = #uniq, 1, -1 do
		local p = uniq[i]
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

-- The polygon's radius from (cx, cy) along each of the KF angles.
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

local function mirrored(row: { number }): { number }
	local out = table.create(KF, 0)
	for k = 0, KF - 1 do
		out[k + 1] = row[(KF // 2 - k) % KF + 1]
	end
	return out
end

-- Radii round a vertical axis: rows DZ_FINE apart from z0; hollows bridged along the height.
-- `star`: each slice read as the furthest point at each angle (follows the muscles' shape round the leg) instead of
-- its convex hull (a rubber band round it: the shorts' legs came out "extremely round", user 2026-12-14); `span`
-- overrides SPAN.
local function starRow(pts: { { number } }, cx: number, cy: number): { number }
	local out = table.create(KF, 0)
	for _, p in ipairs(pts) do
		local dx, dy = p[1] - cx, p[2] - cy
		local k = math.floor(((math.atan2(dy, dx) / TAU) % 1) * KF + 0.5) % KF
		out[k + 1] = math.max(out[k + 1], math.sqrt(dx * dx + dy * dy))
	end
	-- (empty angles: the nearest filled ones either side, blended)
	local filled = table.clone(out)
	for k = 1, KF do
		if out[k] <= 0 then
			local a, b, da, db = 0, 0, 0, 0
			for d = 1, KF // 2 do
				if a <= 0 and out[(k - 1 - d) % KF + 1] > 0 then
					a, da = out[(k - 1 - d) % KF + 1], d
				end
				if b <= 0 and out[(k - 1 + d) % KF + 1] > 0 then
					b, db = out[(k - 1 + d) % KF + 1], d
				end
			end
			filled[k] = if a > 0 and b > 0 then (a * db + b * da) / (da + db) else math.max(a, b)
		end
	end
	-- (a light smoothing that never goes inside the points)
	local sm = table.create(KF, 0)
	for k = 1, KF do
		local v = (filled[(k - 2) % KF + 1] + 2 * filled[k] + filled[k % KF + 1]) / 4
		sm[k] = math.max(filled[k], v)
	end
	return sm
end

local function newOutline(pts: { Vector3 }, cx: number, cy: number, z0: number, z1: number, mirror: boolean, hf: number,
	star: boolean?, span: number?): Outline
	local n = math.ceil((z1 - z0) / DZ_FINE) + 1
	local buckets: { { { number } } } = table.create(n)
	for i = 1, n do
		buckets[i] = {}
	end
	for _, p in ipairs(pts) do
		local g = (p.Z - z0) / DZ_FINE
		for i = math.max(0, math.ceil(g - 1 - 1e-9)), math.min(n - 1, math.floor(g + 1 + 1e-9)) do
			if math.abs(p.Z - (z0 + i * DZ_FINE)) <= DZ_FINE then
				table.insert(buckets[i + 1], { round(p.X, 5), round(p.Y, 5) })
			end
		end
	end
	local rows: { { number }? } = table.create(n)
	local known: { number } = {}
	for i = 1, n do
		if #buckets[i] >= 6 then
			rows[i] = if star then starRow(buckets[i], cx, cy) else radial(hull(buckets[i]), cx, cy)
			table.insert(known, i)
		end
	end
	local t: { { number } } = table.create(n)
	for i = 1, n do
		local best = known[1]
		for _, j in ipairs(known) do
			if math.abs(j - i) < math.abs(best - i) then
				best = j
			end
		end
		t[i] = rows[best] :: { number }
	end
	if mirror then
		local even: { { number } } = table.create(n)
		for i = 1, n do
			local row, other = t[i], mirrored(t[i])
			local out = table.create(KF, 0)
			for k = 1, KF do
				out[k] = math.max(row[k], other[k])
			end
			even[i] = out
		end
		t = even
	end
	local w = math.max(1, math.floor((span or SPAN) * hf / DZ_FINE / 2 + 0.5))
	local function window(src: { { number } }, pick: (number, number) -> number): { { number } }
		local out: { { number } } = table.create(n)
		for i = 1, n do
			local row = table.clone(src[math.clamp(i - w, 1, n)])
			for j = i - w + 1, i + w do
				local other = src[math.clamp(j, 1, n)]
				for k = 1, KF do
					row[k] = pick(row[k], other[k])
				end
			end
			out[i] = row
		end
		return out
	end
	local closed = window(window(t, math.max), math.min)
	for i = 1, n do
		local row = closed[i]
		local out = table.create(KF, 0)
		for k = 1, KF do
			local sm = (row[(k - 2) % KF + 1] + 2 * row[k] + row[k % KF + 1]) / 4
			out[k] = math.max(row[k], sm)
		end
		closed[i] = out
	end
	return { cx = cx, cy = cy, z0 = z0, n = n, rows = closed, raw = t }
end

local function radius(o: Outline, angle: number, z: number): number
	local f = ((angle / TAU) % 1) * KF
	local fl = math.floor(f)
	local k0 = fl % KF
	local t = f - fl
	local g = math.clamp((z - o.z0) / DZ_FINE, 0, o.n - 1)
	local i0 = math.min(math.floor(g), o.n - 2)
	local s = g - i0
	local a, b = o.rows[i0 + 1], o.rows[i0 + 2]
	local k1 = (k0 + 1) % KF
	return (a[k0 + 1] * (1 - t) + a[k1 + 1] * t) * (1 - s) + (b[k0 + 1] * (1 - t) + b[k1 + 1] * t) * s
end

-- The cloth's point; with da / dz it takes the largest radius in that neighbourhood (its faces are flat between its
-- points, and a bulge between two rings otherwise stood through them).
local function point(o: Outline, angle: number, z: number, ease: number, da: number, dzLow: number, dzHigh: number, grow: number?): Vector3
	local r = radius(o, angle, z)
	if da ~= 0 or dzLow ~= 0 or dzHigh ~= 0 then
		for _, ea in ipairs({ -da, 0, da }) do
			for _, ez in ipairs({ -dzLow, 0, dzHigh }) do
				r = math.max(r, radius(o, angle + ea, z + ez))
			end
		end
	end
	r = r * (grow or 1) + ease -- (grow: 1 / cos(half the angle between points) keeps a flat face outside a round thigh)
	return Vector3.new(o.cx + math.cos(angle) * r, o.cy + math.sin(angle) * r, z)
end

-- ---------------------------------------------------------------- grids of points, clipped along the cuts

local function newGrid(pts: { { Vector3 } }, wrap: boolean): Grid
	return { pts = pts, wrap = wrap, rows = #pts, cols = #pts[1] }
end

local function pos(g: Grid, u: number, v: number): Vector3
	local i0 = math.min(math.floor(u), g.cols - (if g.wrap then 1 else 2))
	local j0 = math.min(math.floor(v), g.rows - 2)
	local s, t = u - i0, v - j0
	local i1 = (i0 + 1) % g.cols
	local r0, r1 = g.pts[j0 + 1], g.pts[j0 + 2]
	local a = i0 % g.cols
	return (r0[a + 1] * (1 - s) + r0[i1 + 1] * s) * (1 - t) + (r1[a + 1] * (1 - s) + r1[i1 + 1] * s) * t
end

local function quads(g: Grid, flip: boolean): { Poly }
	local out: { Poly } = {}
	for j = 0, g.rows - 2 do
		for i = 0, (if g.wrap then g.cols else g.cols - 1) - 1 do
			if flip then
				table.insert(out, { { i, j + 1 }, { i + 1, j + 1 }, { i + 1, j }, { i, j } })
			else
				table.insert(out, { { i, j }, { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } })
			end
		end
	end
	return out
end

local function uvKey(uv: UV): number
	return math.floor(uv[1] * 1e6 + 0.5) * 134217728 + math.floor(uv[2] * 1e6 + 0.5)
end

-- (the parts of each face where field > level, the parts where it is under), cut along the field's own line.
local function split(g: Grid, polys: { Poly }, field: (Vector3) -> number, level: number): ({ Poly }, { Poly })
	local cache: { [number]: number } = {}
	local function val(uv: UV): number
		local key = uvKey(uv)
		local v = cache[key]
		if v == nil then
			v = field(pos(g, uv[1], uv[2])) - level
			cache[key] = v
		end
		return v
	end
	local function cross(a: UV, b: UV): UV
		if b[1] < a[1] or (b[1] == a[1] and b[2] < a[2]) then -- (one answer per edge, whichever face asks)
			a, b = b, a
		end
		local fa = val(a)
		local lo, hi = 0, 1
		for _ = 1, 14 do
			local t = (lo + hi) / 2
			local fm = field(pos(g, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)) - level
			if (fm > 0) == (fa > 0) then
				lo = t
			else
				hi = t
			end
		end
		local t = (lo + hi) / 2
		return { round(a[1] + (b[1] - a[1]) * t, 6), round(a[2] + (b[2] - a[2]) * t, 6) }
	end
	local keep: { Poly }, drop: { Poly } = {}, {}
	for _, poly in ipairs(polys) do
		local n = #poly
		local vals = table.create(n, 0)
		local above, under = 0, 0
		for i = 1, n do
			vals[i] = val(poly[i])
			if vals[i] > 0 then
				above += 1
			else
				under += 1
			end
		end
		if under == 0 then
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
					local c = cross(p, q)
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

-- ---------------------------------------------------------------- the singlet

export type Fitted = {
	singlet: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } },
	joints: { string },
	helpers: { [string]: { ["in"]: string, half_of: string, at: { number }, share: number? } },
}

--[[
	The singlet for one body. `body` holds the finished pieces (LowerTorso, UpperTorso, LeftUpperLeg, RightUpperLeg as
	MeshParts), `rest` their rest places, `jointAt` the rest places of the joints Waist, LeftHip, LeftKnee,
	LeftShoulder and Neck, `classWidth` the class's width factor (MuscleBody.classSize(kg).X). Yields (it reads the
	pieces' meshes back). Returns the data MuscleGear.build takes.
]]
-- `cut`: nil or "singlet" for the singlet; "shorts" for the always-on shorts (GAME_DESIGN 38.8): the singlet's own
-- lower half, ended in a waistband just above the waist joint, with no side panel.
-- `legEase` (studs, coaches only, CoachBodyConfig): the legs of the cloth stand this much further off the thigh, so a
-- thigh squashed short and round (its top bulging just under the hem) stays inside. nil for players (unchanged).
function MuscleGearFit.singlet(body: Instance, rest: { [string]: CFrame }, jointAt: { [string]: Vector3 }, classWidth: number, cut: string?,
	legEase: number?): Fitted?
	local function piece(name: string): { Vector3 }?
		local part = body:FindFirstChild(name)
		local at = rest[name]
		if part and part:IsA("MeshPart") and at then
			return piecePoints(part, at.Position)
		end
		return nil
	end
	local pLower, pUpper = piece("LowerTorso"), piece("UpperTorso")
	local pLeft, pRight = piece("LeftUpperLeg"), piece("RightUpperLeg")
	if not (pLower and pUpper and pLeft and pRight) then
		return nil
	end
	local function tool(p: Vector3): Vector3
		return Vector3.new(-p.X, p.Z, p.Y)
	end
	local hip, knee, arm = tool(jointAt.LeftHip), tool(jointAt.LeftKnee), tool(jointAt.LeftShoulder)
	local waist = jointAt.Waist.Y
	local hf = waist / 2.76
	local s = arm.X
	local pLeg: { [string]: { Vector3 } } = { Left = pLeft, Right = pRight }
	local sides = { "Left", "Right" }

	-- the groin: the body's lowest point between the legs
	local groinZ = math.huge
	for _, p in ipairs(pLower) do
		if math.abs(p.X) < 0.10 * hf then
			groinZ = math.min(groinZ, p.Z)
		end
	end
	local zC = groinZ + 0.02 * hf
	local zHem = hip.Z + (knee.Z - hip.Z) * (if cut == "shorts" then SHORTS_LEG else LEG_LENGTH)
	local zTop = -math.huge
	local mids: { number } = {}
	for _, p in ipairs(pUpper) do
		zTop = math.max(zTop, p.Z)
		if math.abs(p.Z - (waist + 0.6 * hf)) < 0.2 then
			table.insert(mids, p.Y)
		end
	end
	table.sort(mids)
	local cy = if #mids % 2 == 1 then mids[(#mids + 1) // 2] else (mids[#mids // 2] + mids[#mids // 2 + 1]) / 2
	local trunkPts: { Vector3 } = {}
	for _, list in ipairs({ pLower, pUpper }) do
		table.move(list, 1, #list, #trunkPts + 1, trunkPts)
	end
	-- (only the thighs' tops that SHOW outside the hips: the parts hidden up inside the hips made the hips' outline a
	--  wide round box round both legs, user 2026-12-15 "the hips are round and the legs are boxy")
	-- (read with the SAME hollow bridging as the trunk below: with the taller default bridging the 120 kg untrained
	--  belly's underside counted as hips down to the crease, the thigh tops there were skipped, and the shorts, bridging
	--  less, ran inside them: skin through the front of the shorts seen from below, user 2026-12-17)
	local hipsOnly = newOutline(pLower, 0, cy, zC - 0.1, zTop, true, hf, false, if cut == "shorts" then SHORTS_LEG_SPAN else nil)
	for _, side in ipairs(sides) do
		for _, p in ipairs(pLeg[side]) do
			if p.Z > zC - 0.1 then
				local a = math.atan2(p.Y - cy, p.X)
				local r = math.sqrt(p.X * p.X + (p.Y - cy) ^ 2)
				if p.Z < hip.Z - 0.05 * hf or r > radius(hipsOnly, a, p.Z) - 0.02 * hf then
					table.insert(trunkPts, p)
				end
			end
		end
	end
	-- (the hips read like a band round each height, as before: following every dip, the shorts showed the groove between
	--  the glutes as two humps with a gap, user 2026-12-14 "a wider gap between the two points that stick out"; the
	--  shorts' LEGS still follow the thighs' own shape. The shorts bridge only small hollows up and down: the widest of
	--  the hips no longer carries down over the top of the legs)
	local trunk = newOutline(trunkPts, 0, cy, zC - 0.1, zTop, true, hf, false, if cut == "shorts" then SHORTS_LEG_SPAN else nil)
	-- (the same, without the hollows bridged: the shorts' waistband sits on the waist itself, not on the hips below it;
	--  it stood off the body and you could see down inside, user 2026-12-14 "fill in these pants gap")
	-- (read round each height like a band, so it skips the fold between belly and thigh: following every dip it dipped
	--  in there and its inside showed as a black sliver)
	-- (and from the torso alone: the thighs' hidden tops reach up inside the hips and are wider than a thin waist, so the
	--  band stood far off the 59 kg waist with a wide grey ring inside it, user 2026-12-14 "the pants are thicker than
	--  the body")
	local torsoPts: { Vector3 } = {}
	for _, list in ipairs({ pLower, pUpper }) do
		table.move(list, 1, #list, #torsoPts + 1, torsoPts)
	end
	local trunkRaw: Outline = if cut == "shorts" then newOutline(torsoPts, 0, cy, zC - 0.1, zTop, true, hf, false, 0.01)
		else trunk
	task.wait()
	local legs: { [string]: Outline } = {}
	-- (both legs measured round ONE front-to-back middle, the average of the two: each read round its own middle and
	--  then moved to the left one's, the back of a thigh that sits further back came through the cloth, a hole at
	--  the back of the right leg on 120 kg untrained, Studio 2026-12-14; the stored body's legs are not quite even)
	local lows: { [string]: { Vector3 } } = {}
	local cySum = 0
	for _, side in ipairs(sides) do
		local low: { Vector3 } = {}
		local yLo, yHi = math.huge, -math.huge
		for _, p in ipairs(pLeg[side]) do
			if p.Z < zC + 0.1 then
				table.insert(low, p)
				yLo, yHi = math.min(yLo, p.Y), math.max(yHi, p.Y)
			end
		end
		lows[side] = low
		cySum += (yLo + yHi) / 2
	end
	local legCy = cySum / #sides
	for _, side in ipairs(sides) do
		legs[side] = newOutline(lows[side], if side == "Left" then hip.X else -hip.X, legCy, zHem - 0.15, zC + 0.1, false, hf,
			true, SHORTS_LEG_SPAN)
	end
	-- (the two thighs made even: the left one's radii mirrored onto the right)
	for i = 1, legs.Left.n do
		local a, b = legs.Left.rows[i], mirrored(legs.Right.rows[i])
		local both = table.create(KF, 0)
		for k = 1, KF do
			both[k] = math.max(a[k], b[k])
		end
		legs.Left.rows[i] = both
		legs.Right.rows[i] = mirrored(both)
	end
	legs.Right.cy = legs.Left.cy
	task.wait()

	-- the cuts (each > 0 where the cloth stays, in studs)
	local zPit = arm.Z - 0.40 * hf
	local dFront = radius(trunk, FRONT, arm.Z - 0.25 * hf)
	local dBack = radius(trunk, BACK, arm.Z - 0.25 * hf)
	local wSide = radius(trunk, 0, zPit)
	local rHead, headZ = 0.6 * classWidth, jointAt.Neck.Y
	local strapIn = 0.78 * rHead
	local strapOut = math.max(0.93 * s, strapIn + 0.15 * s)
	local xMid = (strapIn + strapOut) / 2
	local zShoulder = arm.Z
	for i = trunk.n - 1, 1, -1 do
		if radius(trunk, 0, trunk.z0 + i * DZ_FINE) >= xMid then
			zShoulder = trunk.z0 + i * DZ_FINE
			break
		end
	end
	local neckFront = headZ - 0.20 * hf
	local neckBack = headZ - 0.06 * hf
	local neckC = math.max(zShoulder - 0.02 * hf, neckBack + 0.08 * hf)
	local armCz = (zShoulder + zPit) / 2
	local armRz = (zShoulder - zPit) / 2 * 1.15
	local armD = 0.20 * s
	local armRx = armD / math.sqrt(1 - (1 / 1.15) ^ 2)
	local armRyF, armRyB = 1.25 * dFront, 1.15 * dBack
	local panelW = math.rad(21)
	local zPanel = hip.Z + 0.32 * hf
	local panelTaper = 0.75 * hf

	local function fNeck(p: Vector3): number
		local y = p.Y - cy
		local t = (y + dFront) / (dFront + dBack)
		local low = neckFront + (neckBack - neckFront) * clamp01(t)
		local rz = neckC - low
		local dz = math.min(0, p.Z - neckC) / rz
		return (math.sqrt((p.X / strapIn) ^ 2 + dz * dz) - 1) * math.min(strapIn, rz)
	end
	local function fArm(p: Vector3): number
		local y = p.Y - cy
		local ry = if y < 0 then armRyF else armRyB
		local xc = wSide + armD + (strapOut - wSide) * (p.Z - zPit) / (zShoulder - zPit)
		local e = math.sqrt(((math.abs(p.X) - xc) / armRx) ^ 2 + (y / ry) ^ 2 + ((p.Z - armCz) / armRz) ^ 2)
		return (e - 1) * math.min(armRx, armRz)
	end
	local shorts = cut == "shorts"
	local zBand = waist + SHORTS_TOP * hf -- the top of the shorts' waistband at the front (higher behind: zBandAt)
	local zBandHigh = zBand + SHORTS_BACK_RISE * hf
	local function zBandAt(angle: number): number
		return zBand + SHORTS_BACK_RISE * hf * shortsRiseAt(angle)
	end
	local function fEdge(p: Vector3): number
		if shorts then
			return zBandAt(math.atan2(p.Y - cy, p.X)) - p.Z
		end
		return math.min(fNeck(p), fArm(p))
	end
	local function fPanel(p: Vector3): number
		local r = math.sqrt(p.X * p.X + (p.Y - cy) ^ 2)
		local across = math.abs(math.atan2(p.Y - cy, math.abs(p.X))) * r
		local t = clamp01((p.Z - zPanel) / panelTaper)
		local half = panelW * r * math.sin(t * math.pi / 2)
		return math.min(half - across, armCz - p.Z, p.Z - zPanel)
	end
	local function easeAt(z: number, angle: number?): number
		local t = clamp01((hip.Z + 0.55 * hf - z) / (0.25 * hf))
		local h = clamp01((z - zHem) / (0.18 * hf))
		if shorts then
			-- (the extra room mostly at the FRONT, where the thighs' tops came through: all round, it stood the cloth
			--  off the glutes as a bump at the back, user 2026-12-14 "it still just sticks out, I dont want a bump")
			local front = if angle then math.max(0, -math.sin(angle)) else 1
			local share = SHORTS_BACK_ROOM + (1 - SHORTS_BACK_ROOM) * front
			-- (the shorts' extra room only at the top of the thighs, where they came through in the standing pose; down
			--  the leg the cloth follows the thigh: with the room all the way down the legs looked "extremely round",
			--  user 2026-12-14 "make the shorts form around the legs")
			local top = clamp01((z - (zC - SHORTS_ROOM_DOWN * hf)) / (0.10 * hf))
			return EASE + SHORTS_HIP_EASE * share * t * t * (3 - 2 * t) * top * top * (3 - 2 * top)
		end
		return EASE + HIP_EASE * t * t * (3 - 2 * t) * h * h * (3 - 2 * h)
	end

	-- the trunk: rings from the crotch to above the shoulders
	local dz = DZ_TRUNK * hf
	local zs = { zC }
	while zs[#zs] < zTop - 1e-6 do
		local z = zs[#zs]
		local step = if z < zPit - dz then dz elseif z < zShoulder - 0.18 * hf then dz * 0.55 else dz * 0.25
		if shorts and z > zBand - 5 * SHORTS_BAND * hf then
			step = math.min(step, dz * 0.3) -- (finer rings where the shorts go from the hips in to the waist)
		end
		table.insert(zs, math.min(z + step, zTop))
		if shorts and zs[#zs] > zBandHigh then -- (shorts: one ring above the waistband is enough)
			break
		end
	end
	-- Move a ring's points out until the FLAT FACES between them clear the outline too, from the hips down (round the
	-- side of a big thigh a face ran 0.02 inside the round, and the hidden layers stood through it).
	local function clearChords(o: Outline, row: { Vector3 }, low: number, high: number): { Vector3 }
		local n = #row
		local ang, rad, scale = table.create(n, 0), table.create(n, 0), table.create(n, 1)
		for i, p in ipairs(row) do
			ang[i] = math.atan2(p.Y - o.cy, p.X - o.cx)
			rad[i] = math.sqrt((p.X - o.cx) ^ 2 + (p.Y - o.cy) ^ 2)
		end
		for i = 1, n do
			local j = i % n + 1
			local d = (ang[j] - ang[i]) % TAU
			if d >= 1e-4 and d <= math.pi / 2 then
				local need = 1
				for m = 1, CHORD_SAMPLES do
					local f = d * m / (CHORD_SAMPLES + 1)
					local flat = rad[i] * rad[j] * math.sin(d) / (rad[i] * math.sin(d - f) + rad[j] * math.sin(f))
					for _, q in ipairs({ i, j }) do
						local z = row[q].Z
						local a = ang[i] + f
						local r = math.max(radius(o, a, z - low), radius(o, a, z), radius(o, a, z + high))
						need = math.max(need, (r + easeAt(z, a) - CHORD_KEEP) / flat)
					end
				end
				scale[i], scale[j] = math.max(scale[i], need), math.max(scale[j], need)
			end
		end
		local out = table.create(n)
		for i, p in ipairs(row) do
			local t = clamp01((hip.Z + 0.55 * hf - p.Z) / (0.25 * hf))
			local k = 1 + (scale[i] - 1) * t * t * (3 - 2 * t)
			out[i] = Vector3.new(o.cx + (p.X - o.cx) * k, o.cy + (p.Y - o.cy) * k, p.Z)
		end
		return out
	end
	local trunkRows: { { Vector3 } } = {}
	for i, z in ipairs(zs) do
		local row = table.create(K)
		local low = if i > 1 then (z - zs[i - 1]) / 2 else 0
		local high = if i < #zs then (zs[i + 1] - z) / 2 else 0
		local extra = 0
		if i == 1 and legEase then
			-- (a coach's short round thighs are widest right at the crotch: the bottom ring also takes in the thigh
			-- just under it, so the cloth from it down to the legs stays outside)
			low, extra = 0.1, legEase
		end
		-- (from loose over the hips to close on the waist over a tall stretch: a sudden step left a shelf at the front
		--  of each hip that showed as a black sliver inside the band)
		local bandW = 0
		if cut == "shorts" then
			local u = clamp01((z - (zBand - 4 * SHORTS_BAND * hf)) / (2.5 * SHORTS_BAND * hf))
			bandW = u * u * (3 - 2 * u)
		end
		for k = 0, K - 1 do
			local a = FRONT + TAU * k / K
			local loose = point(trunk, a, z, easeAt(z, a) + extra, math.pi / K, low, high)
			if bandW > 0 then
				local close = point(trunkRaw, a, z, SHORTS_EDGE_EASE, math.pi / K, 0, 0)
				row[k + 1] = loose:Lerp(close, bandW)
			else
				row[k + 1] = loose
			end
		end
		trunkRows[i] = if z < hip.Z + 0.55 * hf then clearChords(trunk, row, low, high) else row
	end
	local trunkGrid = newGrid(trunkRows, true)
	type Face = { grid: Grid, poly: Poly }
	local faces: { [string]: { Face } } = { Main = {}, Panel = {}, Piping = {} }
	local function add(key: string, g: Grid, polys: { Poly })
		for _, poly in ipairs(polys) do
			table.insert(faces[key], { grid = g, poly = poly })
		end
	end
	local kept = split(trunkGrid, quads(trunkGrid, false), fEdge, 0)
	local bodyPolys, pipePolys = split(trunkGrid, kept, fEdge, if shorts then SHORTS_BAND * hf else PIPE * hf)
	local panelPolys: { Poly }, mainPolys: { Poly } = {}, bodyPolys
	if not shorts then
		panelPolys, mainPolys = split(trunkGrid, bodyPolys, fPanel, 0)
	end
	add("Piping", trunkGrid, pipePolys)
	if shorts then
		-- THE WAISTBAND'S INNER LIP (user 2026-12-14: "fill in these pants gap where u can see underneath the shorts"):
		-- from the band's top edge in to the skin just under it, all the way round, so looking down past the band you
		-- never see into the shorts (at the front of each hip the band can't follow the groove, a black sliver showed)
		local skin: Outline = { cx = trunk.cx, cy = trunk.cy, z0 = trunk.z0, n = trunk.n, rows = trunk.raw or trunk.rows }
		local lipTop, lipIn = table.create(K), table.create(K)
		for k = 0, K - 1 do
			local a = FRONT + TAU * k / K
			-- (exactly on the band's own top edge, and from there in almost flat: sloping down, the skin got in under its
			--  edge and showed as a thin line between band and lip)
			--  (and a little outside and above it: the band's edge is cut between two rings and lands a little off, so
			--  the lip rolls over it like the band's rolled top, the same grey)
			local zb = zBandAt(a)
			lipTop[k + 1] = point(trunkRaw, a, zb + 0.003 * hf, SHORTS_EDGE_EASE + 0.02, math.pi / K, 0, 0)
			local zi = zb - 0.008 * hf
			local top = lipTop[k + 1]
			local rTop = math.sqrt((top.X - skin.cx) ^ 2 + (top.Y - skin.cy) ^ 2)
			-- (well in under the skin: placed just at the skin, a thin gap stayed at the front of each hip where the
			--  thigh's top moves in the standing pose; the part under the skin is hidden)
			local r = math.max(0.1, rTop - 0.18)
			lipIn[k + 1] = Vector3.new(skin.cx + math.cos(a) * r, skin.cy + math.sin(a) * r, zi)
		end
		local lip = newGrid({ lipTop, lipIn }, true)
		add("Piping", lip, quads(lip, false))
	end
	add("Panel", trunkGrid, panelPolys)
	add("Main", trunkGrid, mainPolys)
	task.wait()

	-- the line under the crotch, from the trunk's front middle to its back middle
	local frontPt, backPt = trunkRows[1][1], trunkRows[1][K // 2 + 1]
	local gusset: { Vector3 } = {}
	for m = 1, M - 1 do
		local t = m / M
		local p = backPt:Lerp(frontPt, t)
		table.insert(gusset, Vector3.new(0, p.Y, zC - (zC - groinZ + GROIN_EASE) * math.sin(math.pi * t) ^ 0.7))
	end
	local dzl = DZ_LEG * hf
	local legZs: { number } = {}
	do
		local z = zC - dzl
		while z > zHem + 0.4 * dzl do
			table.insert(legZs, z)
			z -= dzl
		end
		table.insert(legZs, zHem)
	end
	local legBodies: { { g: Grid, polys: { Poly } } } = {}
	local legPipes: { { g: Grid, polys: { Poly } } } = {}
	for _, side in ipairs(sides) do
		local top: { Vector3 } = {}
		if side == "Left" then
			for k = 0, K // 2 do
				table.insert(top, trunkRows[1][k + 1])
			end
			for _, p in ipairs(gusset) do
				table.insert(top, p)
			end
		else
			for k = K // 2, K do
				table.insert(top, trunkRows[1][k % K + 1])
			end
			for i = #gusset, 1, -1 do
				table.insert(top, gusset[i])
			end
		end
		local o = legs[side]
		local angs = table.create(#top, 0)
		for i, p in ipairs(top) do
			angs[i] = math.atan2(p.Y - o.cy, p.X - o.cx)
			if i > 1 then
				while angs[i] < angs[i - 1] do
					angs[i] += TAU
				end
			end
		end
		local rows: { { Vector3 } } = { top }
		for n0, z in ipairs(legZs) do
			local n = n0 - 1
			local c = math.min(1, n / 3)
			local row = table.create(#top)
			local blend = smooth(math.min(1, (n + 1) / LEG_BLEND_ROWS))
			for i, t in ipairs(top) do
				local zz = math.min((1 - c) * (t.Z - (n + 1) * dzl) + c * z, t.Z - 0.3 * dzl)
				local hemRow = cut == "shorts" and n + 1 == #legZs
				-- (the room: the hips' at the top of the leg, the compression ease below it)
				local ease = easeAt(zz, angs[i]) + (legEase or 0)
				ease = ease + (LEG_EASE - EASE) * blend
				local p = point(o, angs[i], zz, if hemRow then SHORTS_EDGE_EASE else math.max(ease, LEG_EASE), math.pi / #angs,
					if n + 1 < #legZs then dzl / 2 else 0, if hemRow then dzl / 6 else dzl / 2)
				-- (from the hips' width at the top ring to the thigh's own, never inside the thigh's outline)
				local rLeg = math.sqrt((p.X - o.cx) ^ 2 + (p.Y - o.cy) ^ 2)
				local rTop = math.sqrt((t.X - o.cx) ^ 2 + (t.Y - o.cy) ^ 2)
				local r = math.max(rLeg, rTop + (rLeg - rTop) * blend)
				row[i] = Vector3.new(o.cx + math.cos(angs[i]) * r, o.cy + math.sin(angs[i]) * r, zz)
			end
			table.insert(rows, clearChords(o, row, if n + 1 < #legZs then dzl / 2 else 0, dzl / 2))
		end
		local g = newGrid(rows, true)
		g.leg = side
		local legBody, legPipe = split(g, quads(g, true), function(p)
			return p.Z - zHem
		end, PIPE * hf)
		table.insert(legBodies, { g = g, polys = legBody })
		table.insert(legPipes, { g = g, polys = legPipe })
	end
	for _, entry in ipairs(legBodies) do
		add("Main", entry.g, entry.polys)
	end
	for _, entry in ipairs(legPipes) do
		add("Piping", entry.g, entry.polys)
	end
	task.wait()

	-- How far from the trunk's axis the standing SHEET itself is, in this direction at this height (its flat faces).
	local function sheetRadius(angle: number, z: number): number
		local i = 1
		while i + 2 <= #zs and zs[i + 1] < z do
			i += 1
		end
		local s = clamp01((z - zs[i]) / (zs[i + 1] - zs[i]))
		local step = TAU / K
		local f = ((angle - FRONT) % TAU) / step
		local k = math.floor(f) % K
		f = (f - math.floor(f)) * step
		local got = { 0, 0 }
		for n = 1, 2 do
			local row = trunkRows[i + n - 1]
			local a, b = row[k + 1], row[(k + 1) % K + 1]
			local ra, rb = math.sqrt(a.X * a.X + (a.Y - cy) ^ 2), math.sqrt(b.X * b.X + (b.Y - cy) ^ 2)
			got[n] = ra * rb * math.sin(step) / (ra * math.sin(step - f) + rb * math.sin(f))
		end
		return got[1] * (1 - s) + got[2] * s
	end
	-- Draw a hidden layer's points in under the standing sheet, above the legs' division (a thigh's side falls away
	-- steeply toward its top, and the hidden layers came out past the sheet there on the big trained bodies).
	local function tuck(rows: { { Vector3 } }): { { Vector3 } }
		for _, row in ipairs(rows) do
			for i, q in ipairs(row) do
				if q.Z >= zC then
					local r = math.sqrt(q.X * q.X + (q.Y - cy) ^ 2)
					local limit = sheetRadius(math.atan2(q.Y - cy, q.X), q.Z) - HIDE
					if limit > 0 and r > limit then
						row[i] = Vector3.new(q.X * limit / r, cy + (q.Y - cy) * limit / r, q.Z)
					end
				end
			end
		end
		return rows
	end
	-- the under-cloth: a close cover over each thigh's top, riding on the thigh
	local capLeft: { { number } }? = nil
	for _, side in ipairs(sides) do
		local zLow = zHem + 0.05 * hf
		local zCap = -math.huge
		local above: { Vector3 } = {}
		for _, p in ipairs(pLeg[side]) do
			zCap = math.max(zCap, p.Z)
			if p.Z > zLow - 0.1 then
				table.insert(above, p)
			end
		end
		if shorts then
			-- (never up to the waistband: its tip poked out inside the band as a black hook once the band sat close on
			--  the waist, user 2026-12-14 "fill in these pants gap")
			zCap = math.min(zCap, zBand - 1.5 * SHORTS_BAND * hf)
		end
		local cx = if side == "Left" then hip.X else -hip.X
		local ccy = legs[side].cy
		local o = newOutline(above, cx, ccy, zLow, zCap, false, hf)
		if side == "Right" and capLeft then
			for i = 1, math.min(o.n, #capLeft) do
				o.rows[i] = mirrored(capLeft[i])
			end
		else
			capLeft = o.rows
		end
		local step = COVER_STEP * hf
		local uz = { zLow }
		while uz[#uz] < zCap - 1e-6 do
			table.insert(uz, math.min(uz[#uz] + step, zCap))
		end
		local rows: { { Vector3 } } = {}
		for _, z in ipairs(uz) do
			local row = table.create(KU)
			local ease = 0.003 + (UNDER - 0.003) * clamp01((z - zHem - 0.05 * hf) / (0.2 * hf))
			for k = 0, KU - 1 do
				row[k + 1] = point(o, FRONT + TAU * k / KU, z, ease, math.pi / KU, step / 2, step / 2)
			end
			table.insert(rows, row)
		end
		table.insert(rows, table.create(KU, Vector3.new(cx, ccy, zCap + UNDER)))
		local g = newGrid(tuck(rows), true)
		g.rigid = side .. "UpperLeg"
		add("Main", g, quads(g, false))
	end
	-- the under-seat: the standing thigh's own shape, cut off by a ball round the hip joint, riding on the helper
	for _, side in ipairs(sides) do
		local o = legs[side]
		local ball = 0
		for _, p in ipairs(pLeg[side]) do
			if p.Z > hip.Z - 0.15 * hf then
				ball = math.max(ball, math.sqrt((p.Y - hip.Y) ^ 2 + (p.Z - hip.Z) ^ 2))
			end
		end
		ball += BALL_EASE
		local zT, zB = zC + 0.14 * hf, hip.Z - ball
		if shorts then
			zT = math.min(zT, zBand - 1.5 * SHORTS_BAND * hf) -- (never up inside the waistband: a black sliver showed there)
		end
		if legEase then
			-- (a coach's short thigh: the ball reaches below the hem, and this hidden layer hung out under it as yellow
			-- bulbs with skin between them; it stops at the hem)
			zB = math.max(zB, zHem + 0.02 * hf)
		end
		local spread = math.pi / (K // 2 + M) -- (only as far round as the leg of the sheet over it reaches)
		local rows: { { Vector3 } } = {}
		for _, t in ipairs({ 0, 0.25, 0.5, 0.72, 0.9 }) do
			local z = zT + (zB - zT) * t
			local reach = math.sqrt(math.max(ball * ball - (z - hip.Z) ^ 2, 0))
			local row = table.create(2 * KB)
			local k = clamp01((z - zHem) / (0.22 * hf))
			for j = 0, 2 * KB - 1 do
				local a = math.rad(360 * j / (2 * KB))
				local r = math.max(radius(o, a - spread, z), radius(o, a, z), radius(o, a + spread, z))
				r = math.min(r + BOWL_EASE * k - 0.04 * hf * (1 - k), reach)
				row[j + 1] = Vector3.new(o.cx + math.cos(a) * r, o.cy + math.sin(a) * r, z)
			end
			table.insert(rows, row)
		end
		table.insert(rows, table.create(2 * KB, Vector3.new(o.cx, o.cy, zB)))
		local g = newGrid(tuck(rows), true)
		g.rigid = side .. "HipHalf"
		add("Main", g, quads(g, true))
	end
	task.wait()

	-- the mesh, as plain lists
	local JOINTS = { "LowerTorso", "UpperTorso", "LeftUpperLeg", "RightUpperLeg", "LeftHipHalf", "RightHipHalf",
		"LeftHipQuarter", "RightHipQuarter", "LeftHipThreeQuarter", "RightHipThreeQuarter", "WaistHalf" }
	local jointIndex: { [string]: number } = {}
	for i, name in ipairs(JOINTS) do
		jointIndex[name] = i - 1
	end
	local seenVert: { [string]: number } = {}
	local vPos: { Vector3 } = {}
	local vRigid: { string | boolean } = {}
	local vRing: { number } = {}
	local vLeg: { [number]: string } = {}
	local function vert(g: Grid, uv: UV): number
		local p = pos(g, uv[1], uv[2])
		local key = string.format("%.4f,%.4f,%.4f,%s", round(p.X, 4) + 0, round(p.Y, 4) + 0, round(p.Z, 4) + 0, g.rigid or "")
		local at = seenVert[key]
		if at == nil then
			table.insert(vPos, p)
			at = #vPos
			seenVert[key] = at
			local legSide = if g.leg and uv[2] > 1e-6 then g.leg else nil
			vRigid[at] = g.rigid or (if legSide then legSide .. "UpperLeg" else false)
			vRing[at] = if legSide then uv[2] else -1
			vLeg[at] = g.leg
		end
		return at
	end
	local order = { "Main", "Panel", "Piping" }
	local seenFace: { [string]: boolean } = {}
	local outFaces: { number } = {}
	for slot, key in ipairs(order) do
		for _, face in ipairs(faces[key]) do
			local vs: { number } = {}
			for _, uv in ipairs(face.poly) do
				local v = vert(face.grid, uv)
				if #vs == 0 or (v ~= vs[#vs] and v ~= vs[1]) then
					table.insert(vs, v)
				end
			end
			if #vs >= 3 then
				local sorted = table.clone(vs)
				table.sort(sorted)
				local fkey = table.concat(sorted, ",")
				if not seenFace[fkey] then
					seenFace[fkey] = true
					for k = 2, #vs - 1 do -- (a fan: the faces are convex)
						table.insert(outFaces, vs[1] - 1)
						table.insert(outFaces, vs[k] - 1)
						table.insert(outFaces, vs[k + 1] - 1)
						table.insert(outFaces, slot - 1)
					end
				end
			end
		end
	end

	-- what each point follows, and the points in the game's own frame
	local waistBlend = WAIST_BLEND * hf
	local points = table.create(#vPos * 3, 0)
	local follow: { { number } } = table.create(#vPos)
	-- THE HIPS' SWING (user 2026-12-15: "when players walk the skin goes through the pants"): each leg's own tube shares
	-- its hip's turn over its first two rings and rides its thigh from the third down, as before, but now through
	-- quarter-turn steps (a blend between joints far apart shrinks the cloth in at a big swing, as at the knee). The body
	-- of the cloth rides the hips (sharing the legs' swing by height was tried: the cloth beside big hips slid off them).
	local steps = { { 0, "LowerTorso" }, { 0.25, "HipQuarter" }, { 0.5, "HipHalf" }, { 0.75, "HipThreeQuarter" },
		{ 1, "UpperLeg" } }
	local function legShares(side: string, ring: number, into: { [string]: number })
		local tau = clamp01(ring / 2)
		for k = 1, #steps - 1 do
			local lo, hi = steps[k], steps[k + 1]
			if tau <= hi[1] or k == #steps - 1 then
				local t = clamp01((tau - lo[1]) / (hi[1] - lo[1]))
				for _, pair in ipairs({ { lo[2], 1 - t }, { hi[2], t } }) do
					local name = if pair[1] == "LowerTorso" then "LowerTorso" else side .. pair[1]
					into[name] = (into[name] or 0) + (pair[2] :: number)
				end
				break
			end
		end
	end
	-- (the four largest shares, scaled back to one: a point can ride four joints at most)
	local function rowOf(shares: { [string]: number }): { number }
		local list = {}
		for name, w in pairs(shares) do
			if w > 1e-3 then
				table.insert(list, { name, w })
			end
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		local total = 0
		for k = 1, math.min(4, #list) do
			total += list[k][2]
		end
		local row: { number } = {}
		for k = 1, math.min(4, #list) do
			table.insert(row, jointIndex[list[k][1]])
			table.insert(row, list[k][2] / total)
		end
		return row
	end
	-- (each trunk piece's furthest skin from the body's middle, by angle and height: how deep each lies under the cloth)
	local RADIAL_ANGLES, radialStep = 72, 0.03 * hf
	local function radial(list: { Vector3 }): { [number]: number }
		local t: { [number]: number } = {}
		for _, q in ipairs(list) do
			local dx, dy = q.X, q.Y - cy
			local a = math.floor((math.atan2(dy, dx) + math.pi) / (2 * math.pi) * RADIAL_ANGLES) % RADIAL_ANGLES
			local key = math.floor(q.Z / radialStep) * RADIAL_ANGLES + a
			t[key] = math.max(t[key] or 0, math.sqrt(dx * dx + dy * dy))
		end
		return t
	end
	local utRadial, ltRadial = radial(pUpper), radial(pLower)
	local function radialAt(t: { [number]: number }, q: Vector3): number
		local dx, dy = q.X, q.Y - cy
		local a = math.floor((math.atan2(dy, dx) + math.pi) / (2 * math.pi) * RADIAL_ANGLES) % RADIAL_ANGLES
		local zb = math.floor(q.Z / radialStep)
		local r = 0
		for dz = -1, 1 do
			r = math.max(r, t[(zb + dz) * RADIAL_ANGLES + a] or 0)
		end
		return r
	end
	for i, p in ipairs(vPos) do
		points[i * 3 - 2], points[i * 3 - 1], points[i * 3] = -p.X, p.Z, p.Y
		local rigid = vRigid[i]
		if rigid and (string.find(rigid :: string, "HipHalf") ~= nil) then
			follow[i] = { jointIndex[rigid :: string], 1 } -- (the seat's bowl rides the half turn)
		elseif rigid then
			-- (the leg from the point's own grid, else from the joint it rides; neither: that joint alone, as before)
			local side = vLeg[i] or string.match(rigid :: string, "^(Left)") or string.match(rigid :: string, "^(Right)")
			if side and vRing[i] >= 0 then
				local shares: { [string]: number } = {}
				-- (THE SKIRT UNDER A BELLY, user 2026-12-17 "the 120kg body phases through the shorts": under a big
				--  belly a leg's top rings sweep in from the belly's width to the thigh; riding the thigh there, a small
				--  bend of the hip in the idle swung that wide skirt off the hips' front and the hips' skin showed.
				--  Where a point stands well off its thigh it rides the hips instead, by how far off: the thigh can't
				--  reach it there, except a little at the front of a running stride. FRONT ONLY: behind, under the
				--  glutes, a deep squat swings the thigh far up into that skirt, so it keeps riding the thigh there)
				local ring = vRing[i]
				local front = smooth(clamp01(-math.sin(math.atan2(p.Y - cy, p.X)) * 2))
				if shorts and front > 0 then
					local o = legs[side]
					local dx, dy = p.X - o.cx, p.Y - o.cy
					local off = math.sqrt(dx * dx + dy * dy) - radius(o, math.atan2(dy, dx), p.Z)
					local free = front * smooth(clamp01((off - SKIRT_HUG * hf) / (SKIRT_FREE * hf)))
					ring = ring * (1 - free) + math.min(ring, SKIRT_FAR_RING) * free
				end
				legShares(side, ring, shares)
				follow[i] = rowOf(shares)
			else
				follow[i] = { jointIndex[rigid :: string], 1 }
			end
		else
			local upper = smooth((p.Z - (waist - waistBlend)) / (2 * waistBlend))
			if shorts then
				-- (the shorts' band sits on the UpperTorso's skin: it follows that fully, easing into the hips below; half
				--  and half, the standing pose's lean opened a gap at the front of each hip, user 2026-12-14)
				upper = smooth((p.Z - (zBand - 4 * SHORTS_BAND * hf)) / (3.5 * SHORTS_BAND * hf))
			end
			-- (THE WAIST'S TURN SHARED TOO, user 2026-12-15, a walk: the hips' top, tucked inside the upper body at rest,
			--  swung out through a band that rode the upper body alone; the shorts' band now rides HALF the waist's
			--  turn, its top edge the upper body's. NOT the singlet: riding half the turn there, the belly of a big
			--  body folded into the thighs at a squat's bottom came through it; it keeps its upper body / hips blend)
			local top = 1
			if shorts then
				local zb = zBandAt(math.atan2(p.Y - cy, p.X))
				top = smooth((p.Z - (zb - 0.15 * SHORTS_BAND * hf)) / (0.3 * SHORTS_BAND * hf))
			end
			-- (BOTH SKINS CLOSE UNDER THE CLOTH, Studio 2026-12-16, a 120 kg untrained stride, the waist bent 15 degrees:
			--  a heavy upper body hangs over the hips like an apron, 0.35 below the waist behind, 0.06 under cloth that
			--  rode the hips alone, and came through it. Where both pieces' skin is near the cloth, it rides each by how
			--  near: the nearer skin moves least against it; a skin further than OUTER_SKIN under it has no say)
			local r = math.sqrt(p.X * p.X + (p.Y - cy) ^ 2)
			local rU, rL = radialAt(utRadial, p), radialAt(ltRadial, p)
			if rU > 0 and rL > 0 and p.Z < waist and r > 0.1 * hf then
				-- (room for the apron to move: below the waist, where both pieces are under it, the cloth stands at least
				--  OVERLAP_ROOM off the outer skin; the tight shorts let it through even sharing the turn, Studio 2026-12-16)
				local need = math.max(rU, rL) + OVERLAP_ROOM * hf
				if r < need then
					local out = Vector3.new(p.X, p.Y - cy, 0).Unit * (need - r)
					points[i * 3 - 2], points[i * 3 - 1], points[i * 3] = -(p.X + out.X), p.Z, p.Y + out.Y
					r = need
				end
			end
			if rU > 0 and rL > 0 then
				local function say(rSkin: number): number
					local gap = math.max(r - rSkin, 0.004 * hf)
					return (1 - smooth((gap - OUTER_SKIN * hf) / (OUTER_SKIN * hf))) / gap
				end
				local sU, sL = say(rU), say(rL)
				if sU + sL > 0 then
					upper = sU / (sU + sL)
					top = 1 -- (the shorts too: under the band, riding the waist's half turn, the apron came through behind)
				end
			end
			-- (the body of the cloth rides the hips, as before: sharing the legs' swing by height made the cloth beside
			--  big hips slide off them at a stride, the hips came through the 83 kg untrained singlet, Studio 2026-12-15)
			local shares: { [string]: number } = { UpperTorso = upper * top, WaistHalf = upper * (1 - top),
				LowerTorso = 1 - upper }
			follow[i] = rowOf(shares)
		end
	end
	return {
		singlet = { points = points, faces = outFaces, colours = order, follow = follow },
		joints = JOINTS,
		helpers = {
			LeftHipHalf = { ["in"] = "LowerTorso", half_of = "LeftUpperLeg", at = { -hip.X, hip.Z, hip.Y } },
			RightHipHalf = { ["in"] = "LowerTorso", half_of = "RightUpperLeg", at = { hip.X, hip.Z, hip.Y } },
			LeftHipQuarter = { ["in"] = "LowerTorso", half_of = "LeftUpperLeg", at = { -hip.X, hip.Z, hip.Y }, share = 0.25 },
			RightHipQuarter = { ["in"] = "LowerTorso", half_of = "RightUpperLeg", at = { hip.X, hip.Z, hip.Y }, share = 0.25 },
			LeftHipThreeQuarter = { ["in"] = "LowerTorso", half_of = "LeftUpperLeg", at = { -hip.X, hip.Z, hip.Y },
				share = 0.75 },
			RightHipThreeQuarter = { ["in"] = "LowerTorso", half_of = "RightUpperLeg", at = { hip.X, hip.Z, hip.Y },
				share = 0.75 },
			WaistHalf = { ["in"] = "LowerTorso", half_of = "UpperTorso",
				at = { jointAt.Waist.X, jointAt.Waist.Y, jointAt.Waist.Z } },
		},
	}
end

-- ---------------------------------------------------------------- the bench shirt's body

local SHIRT_EASE = 0.006 -- under the singlet (EASE 0.022): the shirt is worn under it (GAME_DESIGN §35.12)
local SHIRT_HEM = 0.10 -- the hem, above the waist joint (x class height): under the belt and the singlet
-- (REDESIGNED from the user's photos 2026-12-12: "it still just looks like a normal shirt". A real bench shirt has a
--  wide, low opening: across the upper chest, over the tops of the shoulders and round the upper back, so the traps
--  and the top of the chest are bare and the singlet's straps lie on the bare traps. One solid colour.)
local SHIRT_COLLAR = 0.045 -- the binding along the opening's edge (x class height), the body colour a shade darker
local SHIRT_OPEN_WIDE = 0.86 -- the opening's half-width, x the shoulder joint's distance from the middle
local SHIRT_OPEN_FRONT = 0.20 -- its low point in front, under the shoulder joints (x class height): the upper chest
local SHIRT_OPEN_BACK = 0.13 -- its low point behind (x class height)
local SHIRT_OPEN_TOP = 0.03 -- where it opens straight up, above the shoulder joints (x class height)
local SHIRT_ROLL = 0.006 -- how far the binding stands proud of the shirt, in studs (0.010 x class height plus 0.011 of ease
-- came through the singlet's chest, user 2026-12-12: ease + roll must stay well under the singlet's EASE)

--[[
	The bench shirt's body (2026-12-12): the singlet's own outline and rings, from the hem under the belt up to a high crew
	neck with a thick dark collar, no armholes (the sleeves, MuscleGearLimbs.shirtSleeve, cover the arms and lie over the
	shoulders). Every point stands at the same angle and height as the singlet's, SHIRT_EASE off the outline instead of
	EASE, so the singlet over it never has the shirt come through. Colours: Body (the front), Panel (the back and sides),
	Trim (the collar). Same arguments and result as `singlet` (its piece under `singlet`).
]]
function MuscleGearFit.benchShirt(body: Instance, rest: { [string]: CFrame }, jointAt: { [string]: Vector3 }, classWidth: number): Fitted?
	local function piece(name: string): { Vector3 }?
		local part = body:FindFirstChild(name)
		local at = rest[name]
		if part and part:IsA("MeshPart") and at then
			return piecePoints(part, at.Position)
		end
		return nil
	end
	local pLower, pUpper = piece("LowerTorso"), piece("UpperTorso")
	local pLeft, pRight = piece("LeftUpperLeg"), piece("RightUpperLeg")
	if not (pLower and pUpper and pLeft and pRight) then
		return nil
	end
	local function tool(p: Vector3): Vector3
		return Vector3.new(-p.X, p.Z, p.Y)
	end
	local hip, arm = tool(jointAt.LeftHip), tool(jointAt.LeftShoulder)
	local waist = jointAt.Waist.Y
	local hf = waist / 2.76
	local s = arm.X
	-- (from here to the rings: the singlet's own steps, so the outline and the rings are the same as the singlet's)
	local groinZ = math.huge
	for _, p in ipairs(pLower) do
		if math.abs(p.X) < 0.10 * hf then
			groinZ = math.min(groinZ, p.Z)
		end
	end
	local zC = groinZ + 0.02 * hf
	local zTop = -math.huge
	local mids: { number } = {}
	for _, p in ipairs(pUpper) do
		zTop = math.max(zTop, p.Z)
		if math.abs(p.Z - (waist + 0.6 * hf)) < 0.2 then
			table.insert(mids, p.Y)
		end
	end
	table.sort(mids)
	local cy = if #mids % 2 == 1 then mids[(#mids + 1) // 2] else (mids[#mids // 2] + mids[#mids // 2 + 1]) / 2
	local trunkPts: { Vector3 } = {}
	for _, list in ipairs({ pLower, pUpper }) do
		table.move(list, 1, #list, #trunkPts + 1, trunkPts)
	end
	for _, list in ipairs({ pLeft, pRight }) do
		for _, p in ipairs(list) do
			if p.Z > zC - 0.1 then
				table.insert(trunkPts, p)
			end
		end
	end
	local trunk = newOutline(trunkPts, 0, cy, zC - 0.1, zTop, true, hf)
	task.wait()
	local zPit = arm.Z - 0.40 * hf
	local rHead, headZ = 0.6 * classWidth, jointAt.Neck.Y
	local strapIn = 0.78 * rHead
	local strapOut = math.max(0.93 * s, strapIn + 0.15 * s)
	local xMid = (strapIn + strapOut) / 2
	local zShoulder = arm.Z
	for i = trunk.n - 1, 1, -1 do
		if radius(trunk, 0, trunk.z0 + i * DZ_FINE) >= xMid then
			zShoulder = trunk.z0 + i * DZ_FINE
			break
		end
	end
	local dz = DZ_TRUNK * hf
	local zs = { zC }
	while zs[#zs] < zTop - 1e-6 do
		local z = zs[#zs]
		local step = if z < zPit - dz then dz elseif z < zShoulder - 0.18 * hf then dz * 0.55 else dz * 0.25
		table.insert(zs, math.min(z + step, zTop))
	end
	-- (the shirt's rings: the singlet's from the first one at or above the hem; above the hips the singlet's ease is
	--  the plain EASE there, so the shirt at SHIRT_EASE stays EASE - SHIRT_EASE under it everywhere)
	local zHem = math.max(waist + SHIRT_HEM * hf, hip.Z + 0.56 * hf)
	local rows: { { Vector3 } } = {}
	local ringZ: { number } = {}
	for i, z in ipairs(zs) do
		if z >= zHem - 1e-6 then
			local low = if i > 1 then (z - zs[i - 1]) / 2 else 0
			local high = if i < #zs then (zs[i + 1] - z) / 2 else 0
			local row = table.create(K)
			for k = 0, K - 1 do
				row[k + 1] = point(trunk, FRONT + TAU * k / K, z, SHIRT_EASE, math.pi / K, low, high)
			end
			table.insert(rows, row)
			table.insert(ringZ, z)
		end
	end
	if #rows < 3 then
		return nil
	end
	local grid = newGrid(rows, true)
	-- the opening: a wide bowl round the neck, low over the upper chest in front, less low behind, out over the tops of
	-- the shoulders (the singlet's neck hole, much wider and lower)
	local dFront = radius(trunk, FRONT, arm.Z - 0.25 * hf)
	local dBack = radius(trunk, BACK, arm.Z - 0.25 * hf)
	local openIn = SHIRT_OPEN_WIDE * s
	local openFront = arm.Z - SHIRT_OPEN_FRONT * hf
	local openBack = arm.Z - SHIRT_OPEN_BACK * hf
	local openC = arm.Z + SHIRT_OPEN_TOP * hf
	local function fNeck(p: Vector3): number
		local y = p.Y - cy
		local t = (y + dFront) / (dFront + dBack)
		local low = openFront + (openBack - openFront) * smooth(t)
		local rz = math.max(openC - low, 0.02)
		local dzN = math.min(0, p.Z - openC) / rz
		return (math.sqrt((p.X / openIn) ^ 2 + dzN * dzN) - 1) * math.min(openIn, rz)
	end
	local kept = split(grid, quads(grid, false), fNeck, 0)
	local bodyPolys, collarPolys = split(grid, kept, fNeck, SHIRT_COLLAR * hf)
	local order = { "Body", "Trim" }
	local groups = { bodyPolys, collarPolys }
	local seenVert: { [string]: number } = {}
	local vPos: { Vector3 } = {}
	local outFaces: { number } = {}
	for slot, polys in ipairs(groups) do
		for _, poly in ipairs(polys) do
			local vs: { number } = {}
			for _, uv in ipairs(poly) do
				local p = pos(grid, uv[1], uv[2])
				local key = string.format("%.4f,%.4f,%.4f", round(p.X, 4) + 0, round(p.Y, 4) + 0, round(p.Z, 4) + 0)
				local at = seenVert[key]
				if at == nil then
					if slot == 2 then
						-- (the binding stands a little proud, a rolled edge: in one colour the opening reads by its shape)
						local out = Vector3.new(p.X, p.Y - cy, 0)
						if out.Magnitude > 1e-6 then
							p += out.Unit * SHIRT_ROLL
						end
					end
					table.insert(vPos, p)
					at = #vPos
					seenVert[key] = at
				end
				if #vs == 0 or (at ~= vs[#vs] and at ~= vs[1]) then
					table.insert(vs, at)
				end
			end
			for k = 2, #vs - 1 do
				table.insert(outFaces, vs[1] - 1)
				table.insert(outFaces, vs[k] - 1)
				table.insert(outFaces, vs[k + 1] - 1)
				table.insert(outFaces, slot - 1)
			end
		end
	end
	-- what each point follows (the singlet's waist blend), in the game's own frame
	local JOINTS = { "LowerTorso", "UpperTorso" }
	local waistBlend = WAIST_BLEND * hf
	local points = table.create(#vPos * 3, 0)
	local follow: { { number } } = table.create(#vPos)
	for i, p in ipairs(vPos) do
		points[i * 3 - 2], points[i * 3 - 1], points[i * 3] = -p.X, p.Z, p.Y
		local upper = smooth((p.Z - (waist - waistBlend)) / (2 * waistBlend))
		local row: { number } = {}
		if upper > 1e-3 then
			table.insert(row, 1)
			table.insert(row, upper)
		end
		if 1 - upper > 1e-3 then
			table.insert(row, 0)
			table.insert(row, 1 - upper)
		end
		follow[i] = row
	end
	return {
		singlet = { points = points, faces = outFaces, colours = order, follow = follow },
		joints = JOINTS,
		helpers = {},
	}
end

-- ---------------------------------------------------------------- the lever belt

local BELT_K = 72
local BELT_H = 0.44 -- 10 cm on this body
local BELT_T = 0.057 -- 13 mm
local BELT_SEG = 36
local BELT_ABOVE_WAIST = 0.29
local BELT_MAX_LEAN = 0.15
local CHAMFER = 0.012
local SUEDE = 0.30
local U_LEFT = -0.96
local U_TIP = U_LEFT + 0.835
local RAMP = 0.55
local U_UNDER = U_LEFT - 0.32

export type FittedPiece = { points: { number }, faces: { number }, colours: { string }, on: string }

--[[
	The lever belt for one body: a stiff straight band at the navel, the approved one-to-one belt (one strap that
	overlaps itself at the front, suede inside, two stitch rows along each edge, two rows of holes, the three-piece
	steel lever with its oval badge). A step-for-step copy of art/scripts/muscle_belt_fit_01.py. `clear` is how far its
	inner face stands off the body's outline: 0.02 on a bare trunk, 0.045 over a singlet. Rides on the UpperTorso.
]]
function MuscleGearFit.belt(body: Instance, rest: { [string]: CFrame }, jointAt: { [string]: Vector3 }, clear: number): FittedPiece?
	local pts: { Vector3 } = {}
	for _, name in ipairs({ "LowerTorso", "UpperTorso" }) do
		local part = body:FindFirstChild(name)
		local at = rest[name]
		if not (part and part:IsA("MeshPart") and at) then
			return nil
		end
		local list = piecePoints(part, at.Position)
		table.move(list, 1, #list, #pts + 1, pts)
	end
	local waist = jointAt.Waist.Y
	local mid = waist + BELT_ABOVE_WAIST * (waist / 2.76)

	-- the band's shape: at each angle the straight line that sits closest outside the outline over the belt's height
	local rowH: { number } = {}
	local rowHull: { { { number } } } = {}
	do
		local z = mid - 0.24
		while z <= mid + 0.24 + 1e-6 do
			local sl: { { number } } = {}
			for _, p in ipairs(pts) do
				if math.abs(p.Z - z) <= 0.03 then
					table.insert(sl, { round(p.X, 5), round(p.Y, 5) })
				end
			end
			if #sl >= 8 then
				table.insert(rowH, z - mid)
				table.insert(rowHull, hull(sl))
			end
			z += 0.03
		end
	end
	if #rowH == 0 then
		return nil
	end
	local cy = 0
	for _, poly in ipairs(rowHull) do
		local sum = 0
		for _, q in ipairs(poly) do
			sum += q[2]
		end
		cy += sum / #poly
	end
	cy /= #rowHull
	local rowR: { { number } } = {}
	for i, poly in ipairs(rowHull) do
		rowR[i] = radial(poly, 0, cy)
	end
	local aOf, bOf = table.create(BELT_K, 0), table.create(BELT_K, 0)
	for k = 1, BELT_K do
		local bestCost, bestA, bestB = math.huge, 0, 0
		for step = -math.floor(BELT_MAX_LEAN * 100), math.floor(BELT_MAX_LEAN * 100) do
			local b = step * 0.01
			local a = -math.huge
			for i, h in ipairs(rowH) do
				a = math.max(a, rowR[i][k] - b * h)
			end
			local cost = 0
			for i, h in ipairs(rowH) do
				cost += a + b * h - rowR[i][k]
			end
			if cost < bestCost then
				bestCost, bestA, bestB = cost, a, b
			end
		end
		aOf[k], bOf[k] = bestA, bestB
	end
	local aS, bS = table.create(BELT_K, 0), table.create(BELT_K, 0)
	for k = 0, BELT_K - 1 do
		local sumB, sumA = 0, 0
		for d = -4, 4 do
			sumB += bOf[(k + d) % BELT_K + 1]
		end
		for d = -3, 3 do
			sumA += aOf[(k + d) % BELT_K + 1]
		end
		bS[k + 1], aS[k + 1] = sumB / 9, sumA / 7
	end
	for k = 1, BELT_K do
		for i, h in ipairs(rowH) do
			aS[k] = math.max(aS[k], rowR[i][k] - bS[k] * h)
		end
	end
	for k = 0, BELT_K - 1 do -- mirror-even: the same numbers on both sides
		local m = (BELT_K // 2 - k) % BELT_K
		local a = math.max(aS[k + 1], aS[m + 1])
		aS[k + 1], aS[m + 1] = a, a
		local b = (bS[k + 1] + bS[m + 1]) / 2
		bS[k + 1], bS[m + 1] = b, b
	end
	local function interp(values: { number }, angle: number): number
		local f = ((angle / TAU) % 1) * BELT_K
		local fl = math.floor(f)
		local i = fl % BELT_K
		local t = f - fl
		return values[i + 1] * (1 - t) + values[(i + 1) % BELT_K + 1] * t
	end
	local function beltPoint(angle: number, h: number, n: number): Vector3
		local a, b = interp(aS, angle), interp(bS, angle)
		local k = 1 / math.sqrt(1 + b * b)
		local r = a + b * h + clear + n * k
		return Vector3.new(math.cos(angle) * r, cy + math.sin(angle) * r, mid + h - n * b * k)
	end
	local H, T = BELT_H, BELT_T
	local rFront = interp(aS, FRONT) + clear + T

	-- distances along the strap are true lengths on its outer face, measured from the front's middle
	local STEPS = 720
	local lenTable: { { number } } = { { 0, FRONT } }
	for _, sign in ipairs({ 1, -1 }) do
		local length, prev = 0, beltPoint(FRONT, 0, T)
		for i = 1, STEPS // 2 do
			local a = FRONT + sign * TAU * i / STEPS
			local q = beltPoint(a, 0, T)
			length += (q - prev).Magnitude
			prev = q
			table.insert(lenTable, { sign * length, a })
		end
	end
	table.sort(lenTable, function(x, y)
		return x[1] < y[1]
	end)
	local function ang(u: number): number
		local d = u * H
		local lo, hi = 1, #lenTable
		while hi - lo > 1 do
			local m = (lo + hi) // 2
			if lenTable[m][1] <= d then
				lo = m
			else
				hi = m
			end
		end
		local p0, p1 = lenTable[lo], lenTable[hi]
		return p0[2] + (p1[2] - p0[2]) * (d - p0[1]) / math.max(p1[1] - p0[1], 1e-9)
	end
	local UP = Vector3.new(0, 0, 1)
	local function frame(a: number): (Vector3, Vector3)
		local t = beltPoint(a + 0.02, 0, T) - beltPoint(a - 0.02, 0, T)
		t = Vector3.new(t.X, t.Y, 0).Unit
		return t, t:Cross(UP)
	end
	local riseTop = ang(U_UNDER) + TAU
	local function rise(a: number): number
		if a <= riseTop - RAMP then
			return 0
		end
		if a >= riseTop then
			return T + 0.003
		end
		local k = (a - (riseTop - RAMP)) / RAMP
		return (T + 0.003) * k * k * (3 - 2 * k)
	end
	local function at(a: number, h: number, n: number): Vector3
		return beltPoint(a, h, n + rise(a))
	end

	local colours = { "Outer", "Lining", "Stitch", "Holes", "Lever", "Bright", "Badge" }
	local colourOf: { [string]: number } = {}
	for i, name in ipairs(colours) do
		colourOf[name] = i - 1
	end
	local outPts: { Vector3 } = {}
	local outFaces: { number } = {}
	local function addPoint(p: Vector3): number
		table.insert(outPts, p)
		return #outPts
	end
	-- a flat face (a fan of triangles), turned to face AWAY from `inside`
	local function addFace(ids: { number }, colour: string, inside: Vector3)
		local a, b, c = outPts[ids[1]], outPts[ids[2]], outPts[ids[3]]
		local mean = Vector3.zero
		for _, id in ipairs(ids) do
			mean += outPts[id]
		end
		mean /= #ids
		local use = ids
		if (b - a):Cross(c - a):Dot(mean - inside) < 0 then
			use = table.create(#ids, 0)
			for i = 1, #ids do
				use[i] = ids[#ids + 1 - i]
			end
		end
		for k = 2, #use - 1 do
			table.insert(outFaces, use[1] - 1)
			table.insert(outFaces, use[k] - 1)
			table.insert(outFaces, use[k + 1] - 1)
			table.insert(outFaces, colourOf[colour])
		end
	end

	-- the strap: one band going once round and overlapping itself at the front
	local h0 = H / 2
	local sN = T * SUEDE
	local profile = {
		{ 0, -h0 }, { sN, -h0 }, { T - CHAMFER, -h0 }, { T, -h0 + CHAMFER },
		{ T, h0 - CHAMFER }, { T - CHAMFER, h0 }, { sN, h0 }, { 0, h0 },
	}
	local lining = { [0] = true, [6] = true, [7] = true } -- (the suede: the inner face and its edge top and bottom)
	local a0, a1 = ang(U_UNDER), ang(U_TIP) + TAU
	local count = math.max(8, math.floor(BELT_SEG * (a1 - a0) / TAU + 0.5)) + 1
	local P = #profile
	local ring: { { number } } = {}
	local ringMid: { Vector3 } = {}
	local ringAngle: { number } = {}
	for i = 0, count - 1 do
		local a = a0 + (a1 - a0) * i / (count - 1)
		local ids = table.create(P, 0)
		for k, nh in ipairs(profile) do
			ids[k] = addPoint(at(a, nh[2], nh[1]))
		end
		ring[i + 1], ringMid[i + 1], ringAngle[i + 1] = ids, at(a, 0, T / 2), a
	end
	for i = 1, count - 1 do
		local inside = (ringMid[i] + ringMid[i + 1]) / 2
		for k = 0, P - 1 do
			local k1 = (k + 1) % P
			addFace({ ring[i][k + 1], ring[i][k1 + 1], ring[i + 1][k1 + 1], ring[i + 1][k + 1] },
				if lining[k] then "Lining" else "Outer", inside)
		end
	end
	addFace(table.clone(ring[count]), "Outer", ringMid[count - 1]) -- end A's square tip (end B's is hidden under A)

	-- double stitching along both edges: four fine raised lines on the outer face
	local axis = Vector3.new(0, cy, mid)
	local function awayFromAxis(p: Vector3): Vector3
		return Vector3.new(axis.X, axis.Y, p.Z)
	end
	for _, row in ipairs({ h0 - 0.045, h0 - 0.075, -h0 + 0.045, -h0 + 0.075 }) do
		local prevLow: number?, prevHigh: number? = nil, nil
		for i = 1, count do
			local a = ringAngle[i]
			local low, high = addPoint(at(a, row - 0.006, T + 0.004)), addPoint(at(a, row + 0.006, T + 0.004))
			if prevLow and prevHigh then
				addFace({ prevLow, low, high, prevHigh }, "Stitch", awayFromAxis(outPts[low]))
			end
			prevLow, prevHigh = low, high
		end
	end

	-- the holes: two rows on end B past the lever (dark six-sided dots just proud of the leather)
	for _, rowSpec in ipairs({ { 0.22 * H, 1.62 }, { -0.165 * H, 2.02 } }) do
		local u = rowSpec[2]
		while u <= 3.45 do
			local aC = ang(U_LEFT + u)
			local c = at(aC, rowSpec[1], T + 0.006)
			local tangent = frame(aC)
			local centre = addPoint(c)
			local rim = table.create(6, 0)
			for k = 0, 5 do
				local t = TAU * k / 6
				rim[k + 1] = addPoint(c + tangent * (0.04 * H * math.cos(t)) + UP * (0.04 * H * math.sin(t)))
			end
			for k = 0, 5 do
				addFace({ centre, rim[k + 1], rim[(k + 1) % 6 + 1] }, "Holes", awayFromAxis(c))
			end
			u += 0.2
		end
	end

	-- the lever: rigid flat steel pieces, each lying on the strap at its own middle (steel does not bend)
	local function plate(u0: number, u1: number, hh0: number, hh1: number, n0: number, thick: number, roundEnd: boolean)
		local aC = ang(U_LEFT + (u0 + u1) / 2)
		local tangent, out = frame(aC)
		local sag = if n0 == 0 then ((u1 - u0) * H / 2) ^ 2 / (2 * rFront) else 0
		local base = beltPoint(aC, 0, T + (T + 0.003) + n0)
		local c = base + out * ((thick - sag) / 2) + UP * ((hh0 + hh1) / 2 * H)
		local hx, hy, hz = (u1 - u0) * H / 2, (thick + sag) / 2, (hh0 - hh1) * H / 2
		local v: { number } = {}
		for _, sx in ipairs({ -1, 1 }) do
			for _, sy in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					table.insert(v, addPoint(c + tangent * (sx * hx) + out * (sy * hy) + UP * (sz * hz)))
				end
			end
		end
		for _, f in ipairs({ { 1, 2, 4, 3 }, { 5, 7, 8, 6 }, { 1, 5, 6, 2 }, { 3, 4, 8, 7 }, { 1, 3, 7, 5 }, { 2, 6, 8, 4 } }) do
			addFace({ v[f[1]], v[f[2]], v[f[3]], v[f[4]] }, "Lever", c)
		end
		if roundEnd then
			local e = c + tangent * hx
			local half = hz
			local back, front = table.create(7, 0), table.create(7, 0)
			for k = 0, 6 do
				local t = -math.pi / 2 + math.pi * k / 6
				local q = e + tangent * (half * 0.55 * math.cos(t)) + UP * (half * math.sin(t))
				back[k + 1] = addPoint(q - out * (thick / 2))
				front[k + 1] = addPoint(q + out * (thick / 2))
			end
			local inside = e + tangent * (half * 0.2)
			for k = 1, 6 do
				addFace({ back[k], back[k + 1], front[k + 1], front[k] }, "Lever", inside)
			end
			addFace(table.clone(back), "Lever", inside)
			addFace(table.clone(front), "Lever", inside)
		end
	end
	plate(0.00, 0.76, 0.30, -0.33, 0, 0.022, false) -- base plate
	for _, b in ipairs({ { 0.00, 0.76, 0.30, 0.245 }, { 0.00, 0.76, -0.275, -0.33 }, { 0.00, 0.055, 0.245, -0.275 } }) do
		plate(b[1], b[2], b[3], b[4], 0.022, 0.012, false) -- its raised border (open on the right)
	end
	plate(0.73, 1.52, 0.27, -0.33, 0, 0.055, false) -- lever body
	plate(1.04, 1.86, 0.15, -0.235, 0.055, 0.026, true) -- arm, lying on the body, rounded end
	plate(1.10, 1.42, 0.05, -0.13, 0.081, 0.014, false) -- finger tab
	-- the oval badge on the base plate: a bright rim round a dark face (the CENTRAL logo goes on that face)
	do
		local aC = ang(U_LEFT + 0.40)
		local tangent, out = frame(aC)
		local c = beltPoint(aC, 0, T + (T + 0.003) + 0.022) + UP * (-0.015 * H)
		for _, spec in ipairs({ { "Bright", 1.0, 0.006 }, { "Badge", 0.74, 0.010 } }) do
			local ids = table.create(12, 0)
			for k = 0, 11 do
				ids[k + 1] = addPoint(c + out * (spec[3] :: number) + tangent * (0.27 * H * (spec[2] :: number) * math.cos(TAU * k / 12))
					+ UP * (0.135 * H * (spec[2] :: number) * math.sin(TAU * k / 12)))
			end
			addFace(ids, spec[1] :: string, c - out)
		end
	end

	local points = table.create(#outPts * 3, 0)
	for i, p in ipairs(outPts) do
		points[i * 3 - 2], points[i * 3 - 1], points[i * 3] = -p.X, p.Z, p.Y
	end
	return { points = points, faces = outFaces, colours = colours, on = "UpperTorso" }
end

return MuscleGearFit
