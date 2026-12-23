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

local MuscleGearSkin = require(script.Parent:WaitForChild("MuscleGearSkin"))

local MuscleGearFit = {}

local KF = 72 -- angles the outline is read at
local DZ_FINE = 0.03 -- heights the outline is read at
local K = 32 -- the garment's own columns round the trunk
local M = 8 -- its faces along the line under the crotch
local EASE = 0.022 -- the cloth off the outline
local GROIN_EASE = 0.05
local SPAN = 0.16 -- hollows up to this tall (x class height) are bridged
local PIPE = 0.032
-- (a T-shirt's sleeve cap stands 0.014 to 0.016 off the arm and its faces are flat between its points: with the strap
--  0.030 above the arm's top, thin lines of the sleeve still stood through it on the 120 kg trained body, Studio)
local STRAP_OVER = 0.050 -- a singlet's strap lies this far above the upper arm's top (0.040 still let hairlines of a sleeve through)
local TANK_OVER = 0.030 -- ...and a tank's, which has no sleeve under it
-- A STRAP LIES FLAT ON THE BODY (user 2026-12-22, the big trained builds in a tank: "the straps look flared, rough
-- and rigid, instead of smooth and flat along the body"). The strap used to be lifted onto the shoulder muscle by up
-- to 0.40 x class height: in FRONT the muscle overhangs the chest by 0.1 to 0.5 studs, and the cloth under it went
-- straight up to the muscle's top, a ribbon hovering over the shoulder with its edge standing up, and the muscle cut
-- into the strap's edge along a ragged line. Now a strap is lifted only this little, onto the low inner edge of the
-- muscle, and wherever the muscle stands higher than that over the cloth the ARMHOLE moves in (armholeInset): the
-- strap's edge runs just inside the muscle, clear of it, as a tank's does on a big shoulder.
local STRAP_FLAT = 0.07 -- the most a strap is lifted onto the shoulder muscle (x class height)
local STRAP_MARGIN = 0.02 -- the armhole's edge stays this far inside where the muscle stands higher (the armhole's own measure)
local STRAP_DOWN = 0.12 -- the most a strap is laid down onto the top of the shoulder under it (x class height; strapLifts)
-- (A STRAP KEEPS ITS WIDTH: on the 120 kg trained body the muscle leaves 0.27 studs of bare trunk between the neck
--  opening and itself in front. A strap that narrow was all binding, and narrower than the cloth's own faces: its
--  edges came out as a row of teeth, Studio 2026-12-22. So the NECK OPENING narrows too, as far as STRAP_NECK_MIN,
--  until the strap is STRAP_WIDE again; only then does the muscle get to overlap the strap's edge.)
local STRAP_WIDE = 0.30 -- a strap's width on top of the shoulder once its armhole has moved in (x the shoulder joint's distance out)
local STRAP_MIN_W = 0.22 -- ...and never narrower than this, whatever the muscle covers
local STRAP_NECK_MIN = 0.58 -- the neck opening's least half-width (x the head's radius; 0.78 as drawn)
local ARMHOLE_BINS = 32 -- directions round the armhole, seen from the side, the edge is moved in by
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
-- JOGGERS (2026-12-22): the shorts' own seat, cut off part-way down the thigh, where MuscleGearLimbs.knee ("pant") takes over
-- with one long leg each down to the ankle (MuscleWear sews the three into one piece). Loose legs, round like cloth.
local JOG_LEG = 0.45 -- where the seat's own legs end, of the thigh from the hip
local JOG_EASE = 0.035 -- the legs off the thigh (the shorts' are 0.008: compression)
local SHORTS_LEG_SPAN = 0.06 -- (x class height: only small hollows on the thighs are bridged, so the cloth follows the muscles)
local HEM_EASE = 0.012 -- (studs: how close a singlet's leg hems sit on the thigh)
local HEM_GRIP, HEM_GRIP_ABOVE = 1.0, 0.3 -- (how far a leg's last ring, and the ring over it, are drawn in onto the thigh)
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
local WAIST_ROOM = 0.045 -- (x class height: a singlet round the waist stands this far off the skin near it)
local UNDER_BELT_ROOM, UNDER_BELT_NEAR = 0.03, 1 -- (...and this far under a belt; 1 = only the skin right behind it counts there)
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

local HIPS_UNDER_TOP, HIPS_UNDER_FRONT = 0.09, 0.50 -- how far up from the legs' division the hips' own under-cloth reaches,
-- all round and in front (x class height); all round to 0.60 cost 1,500 triangles, this about 550
local BELLY_SAY = 10 -- how much more the low belly in front carries its cloth than the hips under it do
local HIPS_UNDER_EASE = 0.008 -- how far off the skin it lies (x class height): under every other layer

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

-- The same on rows of one's own (the skin itself, its hollows not filled).
local function rawRadius(o: Outline, rows: { { number } }, angle: number, z: number): number
	return radius({ cx = o.cx, cy = o.cy, z0 = o.z0, n = o.n, rows = rows, raw = rows }, angle, z)
end

-- Moves cloth out where the body's skin comes through it: for each skin point over `zLow`, the cloth's face in front of
-- it, straight out from the body's middle line, is moved out until it stands `clear` off that point. Only small faults
-- (LIFT_MOST): a skin point further out than that is past the cloth's edge, not through it. Tool axes; changes `at`.
local LIFT_MOST = 0.05
local function liftOffSkin(at: { Vector3 }, faces: { number }, skin: { Vector3 }, cy: number, zLow: number, clear: number)
	local ANGLES, STEP = 90, 0.06
	local function angleStep(p: Vector3): number
		return math.atan2(p.Y - cy, p.X) / TAU * ANGLES
	end
	for _ = 1, 2 do
		local bins: { [number]: { number } } = {}
		for f = 1, #faces, 4 do
			local a, b, c = at[faces[f] + 1], at[faces[f + 1] + 1], at[faces[f + 2] + 1]
			local z1 = math.max(a.Z, b.Z, c.Z)
			if z1 > zLow then
				local ka = angleStep(a)
				local kb = ka + (angleStep(b) - ka + ANGLES / 2) % ANGLES - ANGLES / 2
				local kc = ka + (angleStep(c) - ka + ANGLES / 2) % ANGLES - ANGLES / 2
				local k0, k1 = math.min(ka, kb, kc), math.max(ka, kb, kc)
				if k1 - k0 < ANGLES / 4 then
					for zb = math.floor(math.min(a.Z, b.Z, c.Z) / STEP), math.floor(z1 / STEP) do
						for k = math.floor(k0), math.floor(k1) do
							local key = zb * ANGLES + k % ANGLES
							local list = bins[key]
							if list == nil then
								list = {}
								bins[key] = list
							end
							table.insert(list, f)
						end
					end
				end
			end
		end
		local move: { [number]: number } = {}
		for _, q in ipairs(skin) do
			local flat = Vector3.new(q.X, q.Y - cy, 0)
			local reach = flat.Magnitude
			if q.Z > zLow and reach > 0.1 then
				local dir, from = flat.Unit, Vector3.new(0, cy, q.Z)
				local best, bestFace = nil :: number?, 0
				for _, f in ipairs(bins[math.floor(q.Z / STEP) * ANGLES + math.floor(angleStep(q)) % ANGLES] or {}) do
					local a = at[faces[f] + 1]
					local e1, e2 = at[faces[f + 1] + 1] - a, at[faces[f + 2] + 1] - a
					local h = dir:Cross(e2)
					local det = e1:Dot(h)
					if math.abs(det) > 1e-9 then
						local s = from - a
						local u = s:Dot(h) / det
						local x = s:Cross(e1)
						local v = dir:Dot(x) / det
						local t = e2:Dot(x) / det
						if u >= 0 and v >= 0 and u + v <= 1 and t > 0 and (best == nil or t > best) then
							best, bestFace = t, f
						end
					end
				end
				if best and reach + clear > best and reach - best < LIFT_MOST then
					for e = 0, 2 do
						local i = faces[bestFace + e] + 1
						move[i] = math.max(move[i] or 0, reach + clear - best)
					end
				end
			end
		end
		for i, by in pairs(move) do
			local p = at[i]
			local flat = Vector3.new(p.X, p.Y - cy, 0)
			if flat.Magnitude > 1e-6 then
				at[i] = p + flat.Unit * by
			end
		end
		task.wait()
	end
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
	local function one(poly: Poly)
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
		local changes = 0
		for i = 1, n do
			if (vals[i] > 0) ~= (vals[i % n + 1] > 0) then
				changes += 1
			end
		end
		if under == 0 then
			table.insert(keep, poly)
		elseif above == 0 then
			table.insert(drop, poly)
		elseif changes > 2 then
			-- (A FACE THE LINE CROSSES MORE THAN TWICE: one that `conform` gave its neighbours' corners to can have
			--  the line in at one end, out along its side and in again at the other. Cut as one face, its two ends
			--  came out as ONE piece joined across the middle: a singlet's strap with a black bar of piping right
			--  across it, the 93 kg trained body, Studio 2026-12-22. It is cut into triangles round its own middle
			--  point first: a triangle is crossed twice at most.)
			local u, v = 0, 0
			for i = 1, n do
				u += poly[i][1]
				v += poly[i][2]
			end
			local mid: UV = { round(u / n, 6), round(v / n, 6) }
			for i = 1, n do
				one({ poly[i], poly[i % n + 1], mid })
			end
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
	for _, poly in ipairs(polys) do
		one(poly)
	end
	return keep, drop
end

-- THIN PARTS BETWEEN TWO CUTS (a singlet's strap between the neck and the armhole). `split` looks at a face's
-- corners and cuts along its edges: a face whose corners all lie on one side of a line is kept or dropped whole. On
-- a flat-topped shoulder (the 105 and 120 kg trained traps) the rings are close in height but far apart across the
-- top, so one face is as wide as the strap: its corners fell in the piping either side, or outside both cuts, and
-- whole faces of the strap came out as piping or were missing, a row of slivers (user 2026-12-22: "Make sure the
-- singlet straps are ontop and not getting phased through"). This looks INSIDE every face from `zFrom` up, along
-- five lines each way: where a line crosses one of the `levels` of `field` more than once, the face is cut into
-- smaller ones (about REFINE_EDGE across) on its own surface, so `split` then finds the lines. Faces without such a
-- thin part are returned as they are.
local REFINE_EDGE = 0.08
local function refine(g: Grid, polys: { Poly }, field: (Vector3) -> number, levels: { number }, zFrom: number): { Poly }
	local out: { Poly } = {}
	local f = table.create(25, 0)
	for n, poly in ipairs(polys) do
		local fine = false
		local u0, v0, u1, v1 = poly[1][1], poly[1][2], poly[3][1], poly[3][2]
		local p00, p10, p11, p01 = pos(g, u0, v0), pos(g, u1, v0), pos(g, u1, v1), pos(g, u0, v1)
		if #poly == 4 and math.max(p00.Z, p11.Z) >= zFrom then
			for j = 0, 4 do
				for i = 0, 4 do
					f[j * 5 + i + 1] = field(pos(g, u0 + (u1 - u0) * i / 4, v0 + (v1 - v0) * j / 4))
				end
			end
			for _, level in ipairs(levels) do
				for k = 0, 4 do
					for _, line in ipairs({ { k * 5 + 1, 1 }, { k + 1, 5 } }) do
						local changes = 0
						local side = f[line[1]] > level
						for m = 1, 4 do
							local now = f[line[1] + line[2] * m] > level
							if now ~= side then
								changes += 1
								side = now
							end
						end
						fine = fine or changes > 1
					end
				end
			end
		end
		if fine then
			local nu = math.clamp(math.ceil(math.max((p10 - p00).Magnitude, (p11 - p01).Magnitude) / REFINE_EDGE), 2, 6)
			local nv = math.clamp(math.ceil(math.max((p01 - p00).Magnitude, (p11 - p10).Magnitude) / REFINE_EDGE), 2, 6)
			for j = 0, nv - 1 do
				local va, vb = round(v0 + (v1 - v0) * j / nv, 6), round(v0 + (v1 - v0) * (j + 1) / nv, 6)
				for i = 0, nu - 1 do
					local ua, ub = round(u0 + (u1 - u0) * i / nu, 6), round(u0 + (u1 - u0) * (i + 1) / nu, 6)
					table.insert(out, { { ua, va }, { ub, va }, { ub, vb }, { ua, vb } })
				end
			end
		else
			table.insert(out, poly)
		end
		if n % 200 == 0 then
			task.wait()
		end
	end
	return out
end

-- EVERY FACE MEETS ITS NEIGHBOURS POINT FOR POINT. `refine` cuts some faces smaller than the face beside them, each
-- by its own size: the small faces' corners then lay part-way along the big face's side, which knew nothing of them.
-- The two sides are the same straight line, but they are drawn as different triangles, and their edges did not
-- quite meet: hairline cracks across a strap, skin showing through, and where one side was the binding (which
-- stands a little proud) a real gap (the 120 kg trained body in a tank, Studio 2026-12-22). Here every face takes
-- in, along each of its sides, the corners its neighbours have there. Run it right after `refine`, before `split`.
-- (A face that got such points is then drawn round its own middle point: see `straight`.)
local function conform(g: Grid, polys: { Poly }): { Poly }
	local function key(x: number): number
		return math.floor(x * 1e6 + 0.5)
	end
	local span = if g.wrap then g.cols * 1000000 else math.huge
	local onRow: { [number]: { number } } = {} -- (the points on each line across: where along it)
	local onCol: { [number]: { number } } = {} -- (...and on each line up)
	local seen: { [number]: boolean } = {}
	for _, poly in ipairs(polys) do
		for _, uv in ipairs(poly) do
			local ku, kv = key(uv[1]), key(uv[2])
			local id = ku * 134217728 + kv
			if not seen[id] then
				seen[id] = true
				local row = onRow[kv]
				if row == nil then
					row = {}
					onRow[kv] = row
				end
				table.insert(row, uv[1])
				local col = onCol[ku % span]
				if col == nil then
					col = {}
					onCol[ku % span] = col
				end
				table.insert(col, uv[2])
			end
		end
	end
	local out: { Poly } = table.create(#polys)
	for n, poly in ipairs(polys) do
		local more: Poly? = nil
		local count = #poly
		for i = 1, count do
			local a, b = poly[i], poly[i % count + 1]
			local between: { number }? = nil
			local alongU = key(a[2]) == key(b[2])
			if alongU or key(a[1]) == key(b[1]) then
				local from, to = if alongU then a[1] else a[2], if alongU then b[1] else b[2]
				local lo, hi = math.min(from, to) + 1e-6, math.max(from, to) - 1e-6
				if hi > lo then
					local list = if alongU then onRow[key(a[2])] else onCol[key(a[1]) % span]
					for _, x in ipairs(list or {}) do
						if x > lo and x < hi then
							between = between or {}
							table.insert(between :: { number }, x)
						end
					end
				end
			end
			if between then
				if more == nil then
					more = table.create(count + 4)
					for j = 1, i - 1 do
						table.insert(more :: Poly, poly[j])
					end
				end
				local up = (if alongU then b[1] else b[2]) > (if alongU then a[1] else a[2])
				table.sort(between, function(x, y)
					if up then
						return x < y
					end
					return x > y
				end)
				table.insert(more :: Poly, a)
				local last: number? = nil
				for _, x in ipairs(between) do
					if last == nil or math.abs(x - last) > 1e-6 then
						table.insert(more :: Poly, if alongU then { x, a[2] } else { a[1], x })
						last = x
					end
				end
			elseif more then
				table.insert(more, a)
			end
		end
		out[n] = more or poly
		if n % 400 == 0 then
			task.wait()
		end
	end
	return out
end

-- WHICH POINT TO DRAW A FACE FROM, as a fan. Three of a face's points in a row can lie on one straight line (in the
-- grid's own measure): a face `conform` gave a neighbour's corner to, or what `split` left of one. Drawn as a fan
-- from its first point, such a face can have a triangle with no area, and the extra corner then joins nothing.
-- Returns 1 for an ordinary face; else a point none of whose triangles is flat (the two points either side of it
-- are not in line with it); 0 where there is none: that face is drawn round its own middle point (`middle`).
local function inLine(a: UV, b: UV, c: UV): boolean
	return math.abs((b[1] - a[1]) * (c[2] - b[2]) - (b[2] - a[2]) * (c[1] - b[1])) < 1e-9
end
local function fanStart(poly: Poly): number
	local n = #poly
	if n < 4 then
		return 1
	end
	local any = false
	for i = 1, n do
		if inLine(poly[i], poly[i % n + 1], poly[(i + 1) % n + 1]) then
			any = true
			break
		end
	end
	if not any then
		return 1
	end
	for o = 1, n do
		if not inLine(poly[o], poly[o % n + 1], poly[(o + 1) % n + 1])
			and not inLine(poly[(o - 3) % n + 1], poly[(o - 2) % n + 1], poly[o]) then
			return o
		end
	end
	return 0
end
local function middle(poly: Poly): UV
	local u, v = 0, 0
	for _, uv in ipairs(poly) do
		u += uv[1]
		v += uv[2]
	end
	return { u / #poly, v / #poly }
end

-- THE ARMS' TOP SEEN FROM ABOVE: the highest point of the upper arms (both, mirrored onto the +X side, tool axes)
-- above `zFrom`, in cells ARM_CELL across; read between cells' middles. Returns the reader (nil where no arm is
-- under that place; give it |x|) and the arms' highest point.
-- `spread`: every cell takes the highest of itself and its neighbours, so the grooves between the shoulder's muscles
-- are bridged as a T-shirt's sleeve bridges them (a singlet's strap lies over that sleeve: read without it, specks of
-- the sleeve stood through the strap, Studio 2026-12-22).
local ARM_CELL = 0.06
local function armTops(pts: { Vector3 }, zFrom: number, spread: boolean?): ((number, number) -> number?, number)
	local raw: { [number]: number } = {}
	local high = -math.huge
	for _, p in ipairs(pts) do
		if p.Z > zFrom then
			local key = (math.floor(p.X / ARM_CELL) + 1024) * 4096 + math.floor(p.Y / ARM_CELL) + 1024
			raw[key] = math.max(raw[key] or -math.huge, p.Z)
			high = math.max(high, p.Z)
		end
	end
	-- (a cell no point fell in takes its neighbours' highest: the body's points are FILL apart, as wide as a cell)
	local filled: { [number]: number | boolean } = {}
	local function cell(ix: number, iy: number): number?
		local key = ix * 4096 + iy
		local have = filled[key]
		if have == nil then
			local best = raw[key]
			if best == nil or spread then
				for ax = ix - 1, ix + 1 do
					for ay = iy - 1, iy + 1 do
						local z = raw[ax * 4096 + ay]
						if z and (best == nil or z > best) then
							best = z
						end
					end
				end
			end
			filled[key] = if best then best else false
			return best
		end
		return if have == false then nil else have :: number
	end
	return function(x: number, y: number): number?
		local fx, fy = x / ARM_CELL - 0.5 + 1024, y / ARM_CELL - 0.5 + 1024
		local ix, iy = math.floor(fx), math.floor(fy)
		local tx, ty = fx - ix, fy - iy
		local sum, weight = 0, 0
		local z = cell(ix, iy)
		if z then
			sum += z * (1 - tx) * (1 - ty)
			weight += (1 - tx) * (1 - ty)
		end
		z = cell(ix + 1, iy)
		if z then
			sum += z * tx * (1 - ty)
			weight += tx * (1 - ty)
		end
		z = cell(ix, iy + 1)
		if z then
			sum += z * (1 - tx) * ty
			weight += (1 - tx) * ty
		end
		z = cell(ix + 1, iy + 1)
		if z then
			sum += z * tx * ty
			weight += tx * ty
		end
		return if weight > 1e-6 then sum / weight else nil
	end, high
end

-- A SINGLET'S STRAP LIES OVER THE TOP OF THE SHOULDER MUSCLE (user 2026-12-22: "Make sure the singlet straps are
-- ontop and not getting phased through or not being hidden by skin"). A big trained shoulder (93 kg and up) reaches
-- in over the trunk nearly to the neck: cloth that follows the trunk alone runs on UNDER it, and the muscle hid the
-- strap's outer half, piping and all. A point of the cloth with the arm's top a little above it is lifted onto the
-- arm's top (plus `over`), by at most STRAP_FLAT x class height: that is the muscle's low inner edge, level with the
-- trunk's top. Where the muscle stands higher over the cloth than that, the cloth is not lifted further: the armhole
-- is moved in instead (armholeInset), so no cloth is left under the muscle. The singlet rides the trunk: a raised arm
-- lifts its shoulder up beside the strap.
-- (HISTORY: lifted by up to 0.40 x class height at first, the strap left whole. In front of the shoulder, where the
--  muscle overhangs the chest, the cloth under it went straight up: a ribbon hovering over the shoulder with its edge
--  standing up, user 2026-12-22 "flared, rough and rigid". CUTTING the strap along the muscle's own outline was tried
--  before that: a zigzag edge, and on the 93 kg trained body a narrow notch its piping filled, a black triangle.)
-- How far above a point of the cloth the arm's top stands (plus `over`), 0 where it does not; it comes in gradually
-- above `zFrom`, so there is no step in the cloth at that height.
local function strapNeed(p: Vector3, top: (number, number) -> number?, hf: number, zFrom: number, over: number): number
	if p.Z <= zFrom then
		return 0
	end
	local h = top(math.abs(p.X), p.Y)
	if h == nil then
		return 0
	end
	return math.max(h + over - p.Z, 0) * smooth((p.Z - zFrom) / (0.15 * hf))
end

-- THE ARMHOLE MOVES IN WHERE THE SHOULDER MUSCLE STANDS OVER THE CLOTH. `nominal` is the armhole as drawn (> 0 where
-- the cloth stays, MuscleGearFit.singlet's fArm): wherever the muscle stands more than a strap is lifted
-- (STRAP_FLAT) above cloth the armhole would keep, the edge is moved in past that cloth. Not along the muscle's own
-- outline, which is ragged: by ONE SMOOTH AMOUNT PER DIRECTION round the armhole seen from the side (front, top,
-- back), the most any covered cloth in that direction needs, evened out round the armhole from above only. So the
-- edge is the armhole's own smooth curve, drawn larger where the muscle is. Returns how far the edge moves in at a
-- point (the armhole's own measure: subtract it from `nominal`), or nil where no muscle stands over the cloth (the
-- small and the untrained builds: their armholes stay as they were); and the most it moves in over the top of the
-- shoulder.
--   `g`      the cloth's own points; `shift`: read them this far further out from the body's middle line (a shirt
--            under a singlet asks about the singlet's cloth, which lies that far outside its own)
--   `limit`  the most the edge may move in (so a strap keeps its least width)
--   `lay`    the top of the whole body under the cloth (wholeTop): THE ARMHOLE ALSO MOVES IN PAST CLOTH WITH NOTHING
--            UNDER IT. The cloth's rings are as wide as the body is half a ring lower: on top of a shoulder that
--            is level and then falls away (the 120 kg half-trained body, whose trunk stands out over low arms) the
--            back of a strap reached out past the shoulder's edge, a flap in the air with daylight under it seen
--            from the side (Studio 2026-12-22). Cloth further above everything under it than a strap is laid down
--            (STRAP_DOWN) counts as covered too, so the edge runs where the strap can lie on the body.
local function armholeInset(g: Grid, shift: number, cy: number, nominal: (Vector3) -> number, top: (number, number) -> number?,
	hf: number, zFrom: number, over: number, armCz: number, limit: number, lay: ((number, number) -> number?)?): (((Vector3) -> number)?, number)
	if limit <= 0 then
		return nil, 0
	end
	local raw = table.create(ARMHOLE_BINS, 0)
	local any = false
	local flat = STRAP_FLAT * hf
	local down = STRAP_DOWN * hf
	local function binOf(p: Vector3): number
		return ((math.atan2(p.Z - armCz, p.Y - cy) + math.pi) / TAU * ARMHOLE_BINS - 0.5) % ARMHOLE_BINS
	end
	-- (read four times as closely as the cloth's own points round the body, twice as closely up it: on top of the
	--  shoulder two neighbouring columns are 30 degrees apart seen from the side)
	for j = 0, (g.rows - 1) * 2 do
		local v = j / 2
		if pos(g, 0, v).Z > zFrom then
			for i = 0, g.cols * 4 - 1 do
				local p = pos(g, i / 4, v)
				if shift ~= 0 then
					local dx, dy = p.X, p.Y - cy
					local r = math.sqrt(dx * dx + dy * dy)
					if r > 1e-6 then
						p += Vector3.new(dx / r, dy / r, 0) * shift
					end
				end
				local need = strapNeed(p, top, hf, zFrom, over)
				local covered = need > flat
				if not covered and lay and p.Z > zFrom + 0.15 * hf then
					local h = lay(math.abs(p.X), p.Y)
					covered = h ~= nil and p.Z + need - (h + over) > down
				end
				if covered then
					local f = nominal(p) + STRAP_MARGIN
					if f > 0 then
						local at = math.floor(binOf(p) + 0.5) % ARMHOLE_BINS + 1
						raw[at] = math.max(raw[at], math.min(f, limit))
						any = true
					end
				end
			end
		end
		if j % 16 == 0 then
			task.wait()
		end
	end
	if not any then
		return nil, 0
	end
	-- (evened out over about a quarter turn: the muscle stands over the cloth in FRONT of the shoulder and hardly at
	--  all on top of it. Evened out less, the strap was narrow up the front and jumped out to its full width on top,
	--  a tab standing out over the shoulder, Studio 2026-12-22. A strap is one even band from front to back.)
	local want = table.clone(raw)
	for _ = 1, 4 do
		for _ = 1, 12 do
			local even = table.create(ARMHOLE_BINS, 0)
			for i = 1, ARMHOLE_BINS do
				even[i] = (want[(i - 2) % ARMHOLE_BINS + 1] + 2 * want[i] + want[i % ARMHOLE_BINS + 1]) / 4
			end
			want = even
		end
		for i = 1, ARMHOLE_BINS do
			want[i] = math.max(want[i], raw[i])
		end
	end
	-- (...AND IT CHANGES ONLY GRADUALLY ROUND THE ARMHOLE: from one direction to the next by a tenth of its most at
	--  most, so from all to nothing takes a third of the way round. On the 105 kg untrained body, whose shoulders
	--  slope away, the front of the armhole moved in and the back did not: where the two met on top of the shoulder
	--  the strap's edge made a hooked notch. ONE width over the whole top cured that but left every strap narrow all
	--  the way over; this lets it widen toward the back, as it does on the trained builds. Studio 2026-12-22.)
	local most = 0
	for i = 1, ARMHOLE_BINS do
		most = math.max(most, want[i])
	end
	local step = most / 10
	for _ = 1, ARMHOLE_BINS do
		local changed = false
		for i = 1, ARMHOLE_BINS do
			local near = math.max(want[(i - 2) % ARMHOLE_BINS + 1], want[i % ARMHOLE_BINS + 1]) - step
			if near > want[i] + 1e-9 then
				want[i] = near
				changed = true
			end
		end
		if not changed then
			break
		end
	end
	most = 0
	for i = 1, ARMHOLE_BINS do
		local phi = -math.pi + TAU * (i - 0.5) / ARMHOLE_BINS
		if phi > math.pi / 9 and phi < math.pi * 8 / 9 then
			most = math.max(most, want[i])
		end
	end
	for _ = 1, 2 do
		local even = table.create(ARMHOLE_BINS, 0)
		for i = 1, ARMHOLE_BINS do
			even[i] = (want[(i - 2) % ARMHOLE_BINS + 1] + 2 * want[i] + want[i % ARMHOLE_BINS + 1]) / 4
		end
		for i = 1, ARMHOLE_BINS do
			want[i] = math.max(want[i], even[i])
		end
	end
	return function(p: Vector3): number
		local f = binOf(p)
		local i0 = math.floor(f)
		local t = f - i0
		return want[i0 % ARMHOLE_BINS + 1] * (1 - t) + want[(i0 + 1) % ARMHOLE_BINS + 1] * t
	end, most
end

-- A STRAP FITTED TO ITS SHOULDER: the armhole moved in clear of the shoulder muscle (armholeInset), and the neck
-- opening's half-width to use, narrower than `strapIn` where the strap would otherwise be left too narrow (see
-- STRAP_WIDE). `drawn` is the armhole as drawn, `strapOut` its edge on top of the shoulder, `s` the shoulder joint's
-- distance out, `rHead` the head's radius. nil and `strapIn` where no muscle stands over the cloth.
local function strapFit(g: Grid, shift: number, cy: number, drawn: (Vector3) -> number, top: (number, number) -> number?,
	hf: number, zFrom: number, over: number, armCz: number, zShoulder: number, strapIn: number, strapOut: number, s: number,
	rHead: number, lay: ((number, number) -> number?)?): (((Vector3) -> number)?, number)
	local least = math.min(strapIn, STRAP_NECK_MIN * rHead)
	local function onTop(x: number): number
		return drawn(Vector3.new(x, cy, zShoulder))
	end
	local inset, most = armholeInset(g, shift, cy, drawn, top, hf, zFrom, over, armCz, onTop(least + STRAP_MIN_W * s), lay)
	if inset == nil then
		return nil, strapIn
	end
	-- (where the strap's outer edge now lies on top of the shoulder: the armhole's measure falls from the neck out)
	local lo, hi = least, math.max(strapOut, least)
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if onTop(mid) > most then
			lo = mid
		else
			hi = mid
		end
	end
	return inset, math.clamp(lo - STRAP_WIDE * s, least, strapIn)
end

-- THE TOP OF THE WHOLE BODY UNDER A STRAP (strapLifts' `lay`): the arms' top (`pArm`: both arms on the +X side) and
-- the trunk's, both sides read as one. The trunk's is read `lower` further down than it is: a strap lies `over`
-- above the arms (a sleeve may be between) but nearer than that on the trunk itself.
-- (Each place takes the highest of the places round it, armTops' `spread`: the strap lies on a SMOOTHED top. Laid on
--  the body's top exactly as it is, to close the 0.04 to 0.15 studs a singlet's bare edge still stands off the skin
--  in places, the cloth took on every muscle's outline: wrinkles across the upper chest and back, and specks of skin
--  through the piping, the 93 kg trained and 120 kg half-trained bodies, Studio 2026-12-22.)
local function wholeTop(pArm: { Vector3 }, pUpper: { Vector3 }, zFrom: number, lower: number): (number, number) -> number?
	local whole = table.clone(pArm)
	for _, p in ipairs(pUpper) do
		table.insert(whole, Vector3.new(math.abs(p.X), p.Y, p.Z - lower))
	end
	return (armTops(whole, zFrom, true))
end

-- HOW FAR EACH POINT OF A TRUNK'S CLOTH GOES UP ONTO THE SHOULDER MUSCLES (strapNeed, at most STRAP_FLAT), as a grid to read between the
-- cloth's own points: so a face cut smaller than its neighbour still meets it along their shared side. Lifted point
-- by point, hairline cracks opened in the straps and the shirt under them showed through as thin white lines (Studio
-- 2026-12-22). nil where nothing is lifted.
-- THE STRAP CLIMBS ONTO THE MUSCLE GRADUALLY, as a strap pulled taut does: each point's lift is at least the
-- evened-out lift of the points round it. Lifted only where the muscle is right under it, the strap's edge went from
-- beside the muscle to on top of it in one step, and that step of piping showed as a black triangle in the strap in
-- front of the shoulder's top (the 93 kg trained body, Studio 2026-12-22).
-- `reach`: each point also takes the most of the points right round it before the evening-out (the singlet, whose
-- strap lies over a T-shirt's sleeve). A tank's strap lies on bare skin and takes only its own: reaching, its outer
-- edge stood up to 0.08 studs off the shoulder beside it, seen from the side (the 105 kg trained body, Studio).
-- `lay`: the top of the whole body there, trunk and arms (armTops' reader), for a strap that also LIES DOWN on it: a
-- point of the cloth standing more than `over` above everything under it comes down to that, by at most STRAP_DOWN.
-- The cloth is made of level rings round the trunk, each as wide as the body is half a ring below it: on top of a
-- shoulder, where the body's surface is nearly level, that left the strap 0.05 to 0.10 studs above the skin, and its
-- edge showed as a thick band from the side (the 105 kg trained body in a tank, Studio 2026-12-22).
local function strapLifts(rows: { { Vector3 } }, top: (number, number) -> number?, hf: number, zLift: number, over: number,
	reach: boolean, lay: ((number, number) -> number?)?): Grid?
	local count = #rows
	local liftRows: { { Vector3 } } = table.create(count)
	local flat = STRAP_FLAT * hf
	for i, row in ipairs(rows) do
		local lifts = table.create(K, Vector3.zero)
		for k = 1, K do
			lifts[k] = Vector3.new(0, 0, math.min(strapNeed(row[k], top, hf, zLift, over), flat))
		end
		liftRows[i] = lifts
	end
	local wide: { { number } } = table.create(count)
	local any = false
	for i = 1, count do
		local row = table.create(K, 0)
		for k = 1, K do
			local most = liftRows[i][k].Z
			if reach then
				for di = -1, 1 do
					local near = liftRows[math.clamp(i + di, 1, count)]
					for dk = -1, 1 do
						most = math.max(most, near[(k - 1 + dk) % K + 1].Z)
					end
				end
			end
			row[k] = most
			any = any or most > 0
		end
		wide[i] = row
	end
	if not any and lay == nil then
		return nil
	end
	for _ = 1, 2 do
		local even: { { number } } = table.create(count)
		for i = 1, count do
			local row = table.create(K, 0)
			local below, here, above = wide[math.max(i - 1, 1)], wide[i], wide[math.min(i + 1, count)]
			for k = 1, K do
				local a, c = (k - 2) % K + 1, k % K + 1
				row[k] = (below[a] + 2 * below[k] + below[c] + 2 * here[a] + 4 * here[k] + 2 * here[c]
					+ above[a] + 2 * above[k] + above[c]) / 16
			end
			even[i] = row
		end
		wide = even
	end
	for i = 1, count do
		for k = 1, K do
			if wide[i][k] > liftRows[i][k].Z then
				liftRows[i][k] = Vector3.new(0, 0, wide[i][k])
			end
		end
	end
	if lay then
		local most = STRAP_DOWN * hf
		local downs: { { number } } = table.create(count)
		for i, row in ipairs(rows) do
			local list = table.create(K, 0)
			for k = 1, K do
				local p = row[k]
				if p.Z > zLift then
					local h = lay(math.abs(p.X), p.Y)
					if h then
						list[k] = math.max(math.min(p.Z + liftRows[i][k].Z - (h + over), most) * smooth((p.Z - zLift) / (0.15 * hf)), 0)
					end
				end
			end
			downs[i] = list
		end
		-- (evened out, and never more than a point's own: beside the neck, which stands up through the cloth, one
		--  point came down 0.1 studs and the next not at all, and the face between them was twisted)
		for _ = 1, 2 do
			local even: { { number } } = table.create(count)
			for i = 1, count do
				local list = table.create(K, 0)
				local below, here, above = downs[math.max(i - 1, 1)], downs[i], downs[math.min(i + 1, count)]
				for k = 1, K do
					local a, c = (k - 2) % K + 1, k % K + 1
					list[k] = math.min(here[k], (below[a] + 2 * below[k] + below[c] + 2 * here[a] + 4 * here[k] + 2 * here[c]
						+ above[a] + 2 * above[k] + above[c]) / 16)
				end
				even[i] = list
			end
			downs = even
		end
		for i = 1, count do
			for k = 1, K do
				if downs[i][k] > 0 then
					liftRows[i][k] -= Vector3.new(0, 0, downs[i][k])
					any = true
				end
			end
		end
	end
	if not any then
		return nil
	end
	return newGrid(liftRows, true)
end

-- ---------------------------------------------------------------- the singlet

export type Fitted = {
	singlet: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } },
	joints: { string },
	helpers: { [string]: { ["in"]: string, half_of: string, at: { number }, share: number? } },
	-- (joggers only: each leg's bottom ring of points, in the game's frame, in order round the leg)
	hems: { [string]: { Vector3 } }?,
	-- (a top worn over shorts or joggers only: those bottoms without the part the shirt hides; see the end of `top`)
	bottoms: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } }?,
}

--[[
	The singlet for one body. `body` holds the finished pieces (LowerTorso, UpperTorso, LeftUpperLeg, RightUpperLeg as
	MeshParts), `rest` their rest places, `jointAt` the rest places of the joints Waist, LeftHip, LeftKnee,
	LeftShoulder and Neck, `classWidth` the class's width factor (MuscleBody.classSize(kg).X). Yields (it reads the
	pieces' meshes back). Returns the data MuscleGear.build takes.
]]
-- `cut`: nil or "singlet" for the singlet; "shorts" for the always-on shorts (GAME_DESIGN 38.8): the singlet's own
-- lower half, ended in a waistband just above the waist joint, with no side panel; "joggers" for the seat of the
-- joggers: the shorts with looser legs that stop part-way down the thigh, their bottom rings returned as `hems`.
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
	-- (joggers: the shorts in everything, but for their legs)
	local joggers = cut == "joggers"
	if joggers then
		cut = "shorts"
	end
	local hems: { [string]: { Vector3 } } = {} -- (joggers: each leg's bottom ring, where the long leg is sewn on)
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
	local zHem = hip.Z + (knee.Z - hip.Z) * (if joggers then JOG_LEG elseif cut == "shorts" then SHORTS_LEG else LEG_LENGTH)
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
			not joggers, if joggers then nil else SHORTS_LEG_SPAN)
	end
	-- (the thighs' own skin, hollows and all, made even the same way: for the hem's grip)
	local legRaws: { [string]: { { number } } } = { Left = {}, Right = {} }
	for i = 1, legs.Left.n do
		local a, b = legs.Left.raw[i], mirrored(legs.Right.raw[i])
		local both = table.create(KF, 0)
		for k = 1, KF do
			both[k] = math.max(a[k], b[k])
		end
		legRaws.Left[i], legRaws.Right[i] = both, mirrored(both)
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

	-- (the neck opening's half-width: `strapIn`, less where a strap would otherwise be left too narrow, strapFit)
	local neckIn = strapIn
	local function fNeck(p: Vector3): number
		local y = p.Y - cy
		local t = (y + dFront) / (dFront + dBack)
		local low = neckFront + (neckBack - neckFront) * clamp01(t)
		local rz = neckC - low
		local dz = math.min(0, p.Z - neckC) / rz
		return (math.sqrt((p.X / neckIn) ^ 2 + dz * dz) - 1) * math.min(neckIn, rz)
	end
	-- (THE ARMHOLE RUNS ON OVER THE TOP OF THE SHOULDER: from the shoulder's height up it keeps the shape it has
	--  there, so the strap has one outer edge from front to back. As a closed oval it ended a little above that
	--  height: on a body whose shoulders stand higher there (93 kg trained and up) the strap had no outer edge over
	--  the top and spread out to the trunk's own edge, and the armhole's top end showed as a black notch in the
	--  strap. The shoulder muscle used to hide it; lifted on top of the muscle (strapLifts) it showed, Studio
	--  2026-12-22. MuscleGearFit.top's tank and its cloth under a singlet use the same shape.)
	-- (...AND IT MOVES IN WHERE THE SHOULDER MUSCLE STANDS OVER THE CLOTH: armholeInset, known once the cloth's points are)
	local armInset: ((Vector3) -> number)? = nil
	local function fArmDrawn(p: Vector3): number
		local y = p.Y - cy
		local ry = if y < 0 then armRyF else armRyB
		local z = math.min(p.Z, zShoulder)
		local xc = wSide + armD + (strapOut - wSide) * (z - zPit) / (zShoulder - zPit)
		local e = math.sqrt(((math.abs(p.X) - xc) / armRx) ^ 2 + (y / ry) ^ 2 + ((z - armCz) / armRz) ^ 2)
		return (e - 1) * math.min(armRx, armRz)
	end
	local function fArm(p: Vector3): number
		return if armInset then fArmDrawn(p) - armInset(p) else fArmDrawn(p)
	end
	local shorts = cut == "shorts"
	-- (the straps and the shoulder muscles: strapLifts lifts the cloth onto the low inner edge of the arms' top)
	local armTopAt: ((number, number) -> number?)? = nil
	-- (...and the strap lies down on the top of the whole body under it: STRAP_OVER above the arms, where a T-shirt's
	--  sleeve may be between, and 0.03 above the trunk. MuscleGearFit.top's cloth under a singlet comes down with it.)
	local layAt: ((number, number) -> number?)? = nil
	if not shorts then
		local pArm, pArmRight = piece("LeftUpperArm"), piece("RightUpperArm")
		if pArm and pArmRight then
			for _, p in ipairs(pArmRight) do
				table.insert(pArm, Vector3.new(-p.X, p.Y, p.Z))
			end
			armTopAt = (armTops(pArm, zPit, true))
			layAt = wholeTop(pArm, pUpper, zPit, STRAP_OVER - 0.03)
		end
		task.wait()
	end
	local over = armTopAt
	local zLift = zPit + 0.15 * hf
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
	-- (how far each point of the trunk's cloth goes up onto the shoulder muscles: strapLifts)
	local liftGrid: Grid? = if over then strapLifts(trunkRows, over, hf, zLift, STRAP_OVER, true, layAt) else nil
	if over then
		armInset, neckIn = strapFit(trunkGrid, 0, cy, fArmDrawn, over, hf, zLift, STRAP_OVER, armCz, zShoulder, strapIn,
			strapOut, s, rHead, layAt)
	end
	type Face = { grid: Grid, poly: Poly }
	local faces: { [string]: { Face } } = { Main = {}, Panel = {}, Piping = {} }
	local function add(key: string, g: Grid, polys: { Poly })
		for _, poly in ipairs(polys) do
			table.insert(faces[key], { grid = g, poly = poly })
		end
	end
	local trunkQuads = quads(trunkGrid, false)
	if not shorts then
		-- (the straps: faces as wide as a strap are cut smaller first, so both its edges and both pipings are found)
		trunkQuads = conform(trunkGrid, refine(trunkGrid, trunkQuads, fEdge, { 0, PIPE * hf }, zPit - 0.10 * hf))
	end
	local kept = split(trunkGrid, trunkQuads, fEdge, 0)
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
		local legRaw = legRaws[side]
		local rows: { { Vector3 } } = { top }
		for n0, z in ipairs(legZs) do
			local n = n0 - 1
			local c = math.min(1, n / 3)
			local row = table.create(#top)
			local blend = smooth(math.min(1, (n + 1) / LEG_BLEND_ROWS))
			for i, t in ipairs(top) do
				local zz = math.min((1 - c) * (t.Z - (n + 1) * dzl) + c * z, t.Z - 0.3 * dzl)
				local hemRow = cut == "shorts" and not joggers and n + 1 == #legZs
				-- (the room: the hips' at the top of the leg, the compression ease below it)
				local ease = easeAt(zz, angs[i]) + (legEase or 0)
				ease = ease + ((if joggers then JOG_EASE else LEG_EASE) - EASE) * blend
				local p = point(o, angs[i], zz, if hemRow then SHORTS_EDGE_EASE else math.max(ease, if joggers then JOG_EASE else LEG_EASE), math.pi / #angs,
					if n + 1 < #legZs then dzl / 2 else 0, if hemRow then dzl / 6 else dzl / 2)
				-- (from the hips' width at the top ring to the thigh's own, never inside the thigh's outline)
				local rLeg = math.sqrt((p.X - o.cx) ^ 2 + (p.Y - o.cy) ^ 2)
				local rTop = math.sqrt((t.X - o.cx) ^ 2 + (t.Y - o.cy) ^ 2)
				local r = math.max(rLeg, rTop + (rLeg - rTop) * blend)
				row[i] = Vector3.new(o.cx + math.cos(angs[i]) * r, o.cy + math.sin(angs[i]) * r, zz)
			end
			local ring = clearChords(o, row, if n + 1 < #legZs then dzl / 2 else 0, dzl / 2)
			-- (THE HEM GRIPS THE THIGH, 2026-12-23: the outline above fills the thigh's hollows from the hem up, so at the
			--  outer back the hem stood 0.13 off the 83 kg and 120 kg trained thighs, and at the bottom of a squat its
			--  open inside edge hung there as a ragged flap. The last ring is drawn in onto the skin right at the hem,
			--  the ring over it part of the way)
			local grip = if shorts then 0 elseif n + 1 == #legZs then HEM_GRIP elseif n + 2 == #legZs then HEM_GRIP_ABOVE else 0
			if grip > 0 then
				local half = math.pi / #angs
				for i, q in ipairs(ring) do
					local skin = 0
					for step = -2, 2 do
						for dz = -1, 1 do
							skin = math.max(skin, rawRadius(o, legRaw, angs[i] + step * half / 2, q.Z + dz * DZ_FINE))
						end
					end
					local r = math.sqrt((q.X - o.cx) ^ 2 + (q.Y - o.cy) ^ 2)
					local snug = math.min(r, skin / math.cos(half) + HEM_EASE)
					local k = (r + (snug - r) * grip) / r
					ring[i] = Vector3.new(o.cx + (q.X - o.cx) * k, o.cy + (q.Y - o.cy) * k, q.Z)
				end
			end
			table.insert(rows, ring)
		end
		local g = newGrid(rows, true)
		g.leg = side
		local legBody, legPipe = split(g, quads(g, true), function(p)
			return p.Z - zHem
		end, PIPE * hf)
		table.insert(legBodies, { g = g, polys = legBody })
		-- (joggers have no hem here: the long leg goes on from this ring, in the cloth's own colour)
		table.insert(if joggers then legBodies else legPipes, { g = g, polys = legPipe })
		if joggers then
			local ring = table.create(#top)
			for i, p in ipairs(rows[#rows]) do
				ring[i] = Vector3.new(-p.X, p.Z, p.Y)
			end
			hems[side] = ring
		end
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
		-- (the straps, cut where they lay on the trunk, go up onto the shoulder muscles' inner edge and lie down on the
		--  shoulders' top: strapLifts)
		if liftGrid and g == trunkGrid then
			p += pos(liftGrid, uv[1], uv[2])
		end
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
					local count = #vs
					local start = fanStart(face.poly)
					if start ~= 1 and count ~= #face.poly then
						start = 0
					end
					if start == 0 then
						-- (round its own middle point: see `fanStart`)
						local mid = vert(face.grid, middle(face.poly))
						for k = 1, count do
							table.insert(outFaces, mid - 1)
							table.insert(outFaces, vs[k] - 1)
							table.insert(outFaces, vs[k % count + 1] - 1)
							table.insert(outFaces, slot - 1)
						end
					else
						for k = 1, count - 2 do -- (a fan: the faces are convex)
							table.insert(outFaces, vs[start] - 1)
							table.insert(outFaces, vs[(start + k - 1) % count + 1] - 1)
							table.insert(outFaces, vs[(start + k) % count + 1] - 1)
							table.insert(outFaces, slot - 1)
						end
					end
				end
			end
		end
	end

	-- THE HIPS' OWN UNDER-CLOTH (Studio 2026-12-23, lifters stepping away from a deadlift: a pale patch of skin at the
	-- front of the hip, 74, 93 and 105 kg). A thigh lifted forward takes its cloth up with it, and the hips' low front,
	-- between the legs, was left bare: the hidden layers ride the thighs. This one is the hips' own low surface, just off
	-- the skin, and stays on the hips whatever the legs do.
	do
		local lowPoints, lowFaces = MuscleGearSkin.low(body:FindFirstChild("LowerTorso") :: MeshPart, rest.LowerTorso.Position,
			zC + HIPS_UNDER_TOP * hf, zC + HIPS_UNDER_FRONT * hf, HIPS_UNDER_EASE * hf)
		local first = #vPos
		for _, p in ipairs(lowPoints) do
			table.insert(vPos, p)
			vRigid[#vPos] = "LowerTorso"
			vRing[#vPos] = -1
		end
		for _, triangle in ipairs(lowFaces) do
			for _, n in ipairs(triangle) do
				table.insert(outFaces, first + n - 1)
			end
			table.insert(outFaces, 0) -- (the main colour)
		end
	end

	-- (A STRIP TURNED IN TO THE BODY along the straps' open edges, as a plain top's edges have, was tried here: it closed
	--  the daylight under an edge standing off the skin, but in the piping's colour it doubled the piping's width, a
	--  heavy black rim round every strap, and cost 280 to 690 triangles. The straps are laid close onto the shoulder
	--  instead: strapLifts' `lay`. Studio 2026-12-22.)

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
			local room = if rU > 0 and rL > 0 and p.Z < waist then OVERLAP_ROOM * hf else 0
			local skin = math.max(rU, rL)
			if not shorts and skin > 0 then
				-- (A SINGLET ROUND THE WAIST, 2026-12-23: a stride opened a slit of skin just over the belt on the 120 kg
				--  untrained belly, and streaks showed under the belt on trained lifters leaning in. Measured with the
				--  skin turned through the lifts' poses, 41 spots, now 2 of 0.015: the cloth stands WAIST_ROOM off the
				--  furthest skin NEAR it, not only right behind it, which a bend slides along under the cloth)
				local near = skin
				local angle = math.atan2(p.Y - cy, p.X)
				local zb = math.floor(p.Z / radialStep)
				for d = -2, 2 do
					local a = math.floor((angle + math.pi) / (2 * math.pi) * RADIAL_ANGLES + d) % RADIAL_ANGLES
					for dz = -2, 2 do
						local key = (zb + dz) * RADIAL_ANGLES + a
						near = math.max(near, utRadial[key] or 0, ltRadial[key] or 0)
					end
				end
				-- (less of both where the belt goes, just over the waist: the cloth must stay under it)
				local underBelt = smooth((p.Z - waist) / (0.1 * hf))
				skin += (near - skin) * (1 - UNDER_BELT_NEAR * underBelt)
				local away = math.abs(p.Z - waist + 0.05 * hf)
				room = math.max(room, (WAIST_ROOM + (UNDER_BELT_ROOM - WAIST_ROOM) * underBelt) * hf * (1 - smooth((away - 0.5 * hf) / (0.2 * hf))))
			end
			if room > 0 and r > 0.1 * hf then
				-- (room for the apron to move: below the waist, where both pieces are under it, the cloth stands at least
				--  OVERLAP_ROOM off the outer skin; the tight shorts let it through even sharing the turn, Studio 2026-12-16)
				local need = skin + room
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
				if not shorts and p.Y < cy then
					-- (THE LOW BELLY, Studio 2026-12-23: folded forward, an untrained belly came out through cloth that split the
					--  difference with the hips. The hips have their own under-cloth in front now, so the cloth goes with the belly)
					local front = smooth(clamp01(2 * (cy - p.Y) / r - 0.4))
					sU *= 1 + (BELLY_SAY - 1) * front
				end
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
		hems = if joggers then hems else nil,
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

-- ---------------------------------------------------------------- plain tops: T-shirt, long sleeve, tank top

-- (2026-12-22: the CLOTHES page's shirts on the muscle body. No Blender tool stands behind these: this is the only copy.)
-- A LINE ROUND THE NECK, as numbers at LOOP even directions from -pi (the tool's x axis is 0, the back is +pi / 2).
local LOOP = 96
-- `list` = { { direction, value, value... } } in any order: its k-th value at the even directions, read straight
-- between the two entries either side of each.
local function loopFrom(list: { { number } }, k: number): { number }
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	local n = #list
	local out = table.create(LOOP, 0)
	local hiI = 1
	for i = 0, LOOP - 1 do
		local theta = -math.pi + TAU * (i + 0.5) / LOOP
		while hiI <= n and list[hiI][1] < theta do
			hiI += 1
		end
		local a, b = list[if hiI == 1 then n else hiI - 1], list[if hiI > n then 1 else hiI]
		local ta, tb = a[1], b[1]
		if hiI == 1 then
			ta -= TAU
		end
		if hiI > n then
			tb += TAU
		end
		local t = if tb > ta then (theta - ta) / (tb - ta) else 0
		out[i + 1] = a[k] + (b[k] - a[k]) * math.clamp(t, 0, 1)
	end
	return out
end
-- The line made the same left and right (direction i's mirror is LOOP / 2 - 1 - i), then smoothed round the loop.
local function loopEven(list: { number }, passes: number): { number }
	local even = table.create(LOOP, 0)
	for i = 0, LOOP - 1 do
		even[i + 1] = (list[i + 1] + list[(LOOP // 2 - 1 - i) % LOOP + 1]) / 2
	end
	for _ = 1, passes do
		local nextList = table.create(LOOP, 0)
		for i = 0, LOOP - 1 do
			nextList[i + 1] = (even[(i - 1) % LOOP + 1] + 2 * even[i + 1] + even[(i + 1) % LOOP + 1]) / 4
		end
		even = nextList
	end
	return even
end
local function loopAt(list: { number }, theta: number): number
	local f = ((theta + math.pi) / TAU * LOOP - 0.5) % LOOP
	local i0 = math.floor(f)
	local t = f - i0
	return list[i0 % LOOP + 1] * (1 - t) + list[(i0 + 1) % LOOP + 1] * t
end

local TOP_EASE = 0.030 -- a loose top: how far the cloth stands off the body's outline (the singlet's is 0.022)
local TOP_SEAT = 0.026 -- ...and where it lies over the shorts or joggers, this far off THEIR cloth (studs; see "IT LIES ON THE
-- SHORTS" in top)
local TOP_SEAT_WIDE = 0.70 -- (...on hips up to this far out; in step with their width beyond it: 0.052 at 1.4)
local TOP_FIT = 0.034 -- under a lever belt the cloth is pulled in to this
local TOP_SHOULDER = 0.018 -- over the shoulders, above where the body's side turns in toward the neck, it lies this close
local TOP_DRAW = 0.55 -- below the body's widest point the cloth comes in this far for each stud further down, front and back
local TOP_DRAW_SIDES = 1.30 -- ...and at the sides (see "WORN TO FIT" in MuscleGearFit.top)
local TOP_CLING = 0.85 -- how far the cloth goes from the body's bridged outline in to its own surface, in a hollow
local TOP_CLING_BROAD = 0.10 -- ...and this much further in a broad one (see "SHOWS A LITTLE OF THE BODY" in top)
local TOP_HEM = 0.09 -- the hem, below the waist joint (x torso size): just past the waistband's lower edge (0.05), ABOVE
-- where the shorts swell out over the hips (on the trained 59 kg body they are 0.69 a side 0.10 below the waist and 0.84
-- at 0.20). At 0.24 it lay on that swell and stuck out like a skirt; at 0.13 the whole shirt was a bell.
local TOP_WIDEN = 0.45 -- going DOWN to the hem the cloth gets wider by at most this for each stud (see "NO FLARE" in top)
local TOP_RIDE_FROM, TOP_RIDE_TO = -0.02, 0.26 -- the cloth rides the hips up to here and the upper body from there up, from
-- the waist joint (x torso size; see "WHAT THE CLOTH FOLLOWS" in top)
local TOP_TURN = math.rad(20) -- the twist at the waist it keeps clear of the skin at (see "ROOM TO TURN" in top)
local TOP_TURN_OFF = 0.016 -- (...by this much)
local TOP_TUCK = 0.03 -- the shorts are drawn this far up under the shirt's hem (x torso size) and no further (end of `top`)
local TOP_DIP, TOP_DIP_BELLY = 0.14, 0.38 -- ...and the hem dips this much lower in front (x torso size), up to the second under
-- a belly that hangs over the hips (see "THE HEM DIPS" in top)
local TOP_BEND = math.rad(22) -- the bend forward that dip is measured at
local TOP_COLLAR = 0.045 -- the collar's or binding's width (x class height)
local TOP_NECK_GAP = 0.07 -- a crew neck's opening, outside the neck itself at its sides (x class height)
local TOP_NECK_FRONT = 0.05 -- ...and this much further out in front (0.13 drew the round neck out into a V)
local TOP_NECK_BACK = 0.03 -- its opening behind the neck (x class height)
-- (...and never lower than a rounded line under the neck joint: on a flat-chested build the round hole alone ran down
--  the front as a deep V with a thin spike of collar under it, the lanky coach, Studio 2026-12-22)
local TOP_NECK_LOW_FRONT = 0.12 -- the collar's lowest point in front, under the neck joint (x torso size)
local TOP_NECK_LOW_BACK = 0.03 -- ...and behind
local TOP_NECK_RISE = 0.10 -- how much higher that line is at the neck's sides than at its middle (x torso size)
local TOP_LIP = 0.05 -- the edges turn in to the skin this far past the cloth's own ease (never a paper edge)
local TOP_SEAM = 0.030 -- the sleeve seam: a line this far outside the arm's own outline (the sleeve stands 0.014 off it)
local TOP_SUNK = 0.020 -- ...inside it the cloth lies this much deeper, under the sleeve
local TOP_SKIN_CLEAR = 0.004 -- the cloth beside and under the sleeve stands at least this far off the chest's skin
local TOP_SEAM_BAND = 0.09 -- ...and it goes down to that depth smoothly over this far outside the line (x torso size)
-- A CREW NECK ON BIG TRAPS (the 59 kg body fully trained: its traps stand 0.39 studs above the neck joint, right up
-- beside the head): the opening widens to this many times its width, and half that much more front to back, wherever
-- the cloth would lie more than TOP_NECK_UP (x torso size) above the neck joint. Bodies whose traps are lower keep
-- the opening they had.
local TOP_NECK_WIDE = 1.6
local TOP_NECK_UP = 0.12
local TOP_SPAN_FROM, TOP_SPAN_FULL = 0.50, 0.25 -- where the cloth spans the hollows near the neck, below the neck joint (x torso size)
local TOP_NECK_BRIDGE = 0.30 -- how far from the collar's edge the cloth is lifted across a hollow (x torso size)
local TOP_NECK_SMOOTH = 32 -- how smooth the opening's line is seen from above (passes over LOOP directions: about 15 degrees)
local TOP_INSIDE = 0.30 -- the cloth is two-sided this far up from the hem (studs): looking up under it shows cloth
-- THE SHOULDER LINE (the cloth drawn out from the collar onto the sleeve's top, MuscleGearFit.top):
local TOP_YOKE_FROM = 0.03 -- it starts this far outside the collar's edge (x torso size)
local TOP_YOKE_DEPTH = 0.20 -- the top of the sleeve is the arm's surface down to this far under its highest point (x torso size)
local TOP_YOKE_REACH = 0.10 -- ...and no further out than this past the middle of the arm (x torso size)
-- (IT LANDS ON THE SLEEVE AND LIES ON IT: the sleeve cap stands 0.014 to 0.016 off the arm. Ending 0.02 short of the
--  landing, the cloth's end hovered over the sleeve like a flap with its underside showing; landing INSIDE the
--  sleeve, 0.004 above the skin, the two crossed at a flat angle along a ragged line, Studio 2026-12-22. Its faces
--  are cut small and every point that would go under the sleeve is put on it.)
local TOP_YOKE_OVER = 0.030 -- the line lands, and the cloth lies, this far above the arm's skin
local TOP_YOKE_CLEAR = 0 -- ...and its last ring is this far above where it lands
local TOP_YOKE_TAPER = 3 -- columns at each end over which the shoulder line comes in (a fifth, three fifths, all)
local TOP_YOKE_DROP_NONE, TOP_YOKE_DROP_ALL = 0.09, 0.18 -- how far a line must drop to count at all, and fully (x torso size)
local TOP_YOKE_MIN = 0.09 -- ...and the least it may reach onto the sleeve (x torso size)
local TANK_FRONT = 0.30 -- a tank's scoop in front, under the neck joint (x class height)
local TANK_BACK = 0.14 -- ...and behind

--[[
	A plain top's BODY for one body (the sleeves are MuscleGearLimbs.sleeve): the singlet's own outline (the body's
	convex outline round the trunk, hollows bridged: cloth spans the muscles, it never copies the skin) as rings from
	the hem up, with the neck opening (and a tank's armholes) cut out as smooth curves, each edge bound in the trim
	colour and turned in to the skin.
	  `style`: "Tee" / "LongSleeve" (a crew neck) or "Tank" (a scoop neck and the singlet's armholes).
	  `mode`:  "loose"  worn alone: it stands off the body, is DRAWN IN to it below the chest and the back (see "WORN
	                    TO FIT" below; it hung like a box until 2026-12-22) and ends over the waistband;
	           "belted" under a lever belt: pulled in to the body where the belt lies, loose above and below it;
	           "under"  under a singlet: the bench shirt's close fit and short hem, ring for ring under the singlet's.
	Colours: Body, Trim. Same arguments and result as `singlet` (its piece under `singlet`).
]]
function MuscleGearFit.top(body: Instance, rest: { [string]: CFrame }, jointAt: { [string]: Vector3 }, classWidth: number,
	style: string, mode: string, bottoms: Fitted?): Fitted?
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
	local under, belted, tank = mode == "under", mode == "belted", style == "Tank"
	-- (THE TORSO'S OWN SIZE, 1 on the 59 kg body: the same number as hf on every player class, but a coach's legs are
	--  his own length and hf, read from his waist's height, is not his shirt's size: the collar and the hem go by this)
	local tf = math.max(jointAt.Neck.Y - waist, 0.5) / 1.84
	-- (the trunk's outline and ring heights: the bench shirt's own steps, which are the singlet's)
	local groinZ = math.huge
	for _, p in ipairs(pLower) do
		if math.abs(p.X) < 0.10 * hf then
			groinZ = math.min(groinZ, p.Z)
		end
	end
	local zC = groinZ + 0.02 * hf
	local zTop = -math.huge
	local mids: { number } = {}
	local headZ = jointAt.Neck.Y
	local neckX = 0 -- (the neck's own half-width, at the neck joint)
	local neckY0, neckY1 = math.huge, -math.huge -- (...and its front and back there)
	for _, p in ipairs(pUpper) do
		zTop = math.max(zTop, p.Z)
		if math.abs(p.Z - (waist + 0.6 * hf)) < 0.2 then
			table.insert(mids, p.Y)
		end
		if math.abs(p.Z - headZ) < 0.05 * hf then
			neckX = math.max(neckX, math.abs(p.X))
			neckY0, neckY1 = math.min(neckY0, p.Y), math.max(neckY1, p.Y)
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
	local rHead = 0.6 * classWidth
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
	local zHem = if under then math.max(waist + SHIRT_HEM * hf, hip.Z + 0.56 * hf) else waist - TOP_HEM * tf
	-- THE SHOULDER LINE FOLLOWS THE BODY'S OWN SLOPE (user 2026-12-22, the big untrained builds: "The arms are low,
	-- the torso is tall ... the top of torso should blend into the top of the shoulders like how the body traps would
	-- be"). The close rings started at zShoulder, the height where the body is half a shoulder wide: on a body whose
	-- shoulders SLOPE down from the neck to low arms (105 and 120 kg untrained) that is far up the slope, and the
	-- lower half of the slope got the coarse rings. Each ring takes in the body half a gap below it, so the cloth
	-- stood 0.13 to 0.16 studs above the slope and ended in a square corner above the sleeve (rays, Studio). The close
	-- rings now start just under where the body's side turns in toward the neck, wherever that is.
	local zFine = zShoulder - 0.18 * hf
	do
		local wide = 0
		for z = arm.Z - 0.30 * hf, arm.Z, DZ_FINE do
			wide = math.max(wide, radius(trunk, 0, z))
		end
		local z = arm.Z - 0.10 * hf
		while z < zShoulder do
			if radius(trunk, 0, z) < wide - 0.04 * hf then
				zFine = math.min(zFine, z - 0.06 * hf)
				break
			end
			z += DZ_FINE
		end
	end
	local ringZ: { number } = {}
	if under then
		-- (the singlet's own rings from the first one at or above the hem: its flat faces lie over this cloth's)
		local zs = { zC }
		while zs[#zs] < zTop - 1e-6 do
			local z = zs[#zs]
			local step = if z < zPit - dz then dz elseif z < zShoulder - 0.18 * hf then dz * 0.55 else dz * 0.25
			table.insert(zs, math.min(z + step, zTop))
		end
		for _, z in ipairs(zs) do
			if z >= zHem - 1e-6 then
				table.insert(ringZ, z)
			end
		end
	else
		-- (its own rings from the hem: finer up to above the belt, where the looseness changes)
		ringZ[1] = zHem
		while ringZ[#ringZ] < zTop - 1e-6 do
			local z = ringZ[#ringZ]
			local step = if z < waist + 0.6 * hf then dz * 0.5
				elseif z < zPit - dz then dz
				elseif z < zFine then dz * 0.55
				else dz * 0.25
			table.insert(ringZ, math.min(z + step, zTop))
		end
	end
	if #ringZ < 3 then
		return nil
	end
	-- how loose the cloth is at a height: 1 standing free, 0 pulled in (under a singlet everywhere; under a belt where
	-- the belt lies)
	local beltMid = waist + BELT_ABOVE_WAIST * hf
	local beltLow, beltHigh = beltMid - BELT_H / 2 - 0.03, beltMid + BELT_H / 2 + 0.03
	local function looseAt(z: number): number
		if under then
			return 0
		elseif belted then
			if z >= beltHigh then
				return smooth((z - beltHigh) / 0.30)
			elseif z <= beltLow then
				return smooth((beltLow - z) / 0.04) -- (out over the shorts at once below the belt)
			end
			return 0
		end
		return 1
	end
	local fit = if under then SHIRT_EASE else TOP_FIT
	-- WORN TO FIT (user 2026-12-22, on the coaches' tank tops: "The coach cloths look extremely boxy, and not worn to
	-- fit"). The cloth used to HANG: from the chest and the back straight down, 0.85 of the way out to the widest point
	-- above it, all the way to the hem, and 0.30 of the way at the sides from as high as the shoulder. On a big chest
	-- and wide back over a slim waist (the coaches; less so the players' thicker middles) that is a flat board in
	-- front and a box seen from the front, with a corner sticking out under each arm. Now the cloth is DRAWN IN to the
	-- body below its widest point: it comes in TOP_DRAW studs for every stud further down (front and back; a
	-- straight, taut line from the chest to the belly, never a shelf under the chest), TOP_DRAW_SIDES at the sides
	-- (close down the flank into the waist), and at the sides it starts only below the armpit.
	local zHangTop = arm.Z - 0.15 * hf -- (front and back: from the chest and the upper back, not from the shoulders)
	local zHangSide = zPit - 0.05 * hf -- (the sides: from under the arm)
	local hangTop, draw = table.create(K, 0), table.create(K, 0)
	for k = 0, K - 1 do
		local a = FRONT + TAU * k / K
		local w = smooth((math.abs(math.sin(a)) - 0.35) / 0.45) -- (1 in front and behind, 0 at the sides)
		hangTop[k + 1] = zHangSide + (zHangTop - zHangSide) * w
		draw[k + 1] = TOP_DRAW_SIDES + (TOP_DRAW - TOP_DRAW_SIDES) * w
	end
	-- the rings, made from the top down (each point hangs from the widest the body was above it)
	local n = #ringZ
	-- THE CLOTH SHOWS A LITTLE OF THE BODY UNDER IT (user 2026-12-22, asked whether shirts should show some of the
	-- chest's muscle shape to soften the fold across the short coach's chest: "Yes, try it"). The outline the cloth
	-- sits on was the body's rubber-band outline at each height, every hollow bridged: a chest and a back came out as
	-- flat panels with hard folds where they turn. Now the cloth goes part of the way from that outline in to the
	-- body's own surface: TOP_CLING of the way in a hollow at least three columns wide (the dip between the chest
	-- muscles, the hollow of the back; a narrower groove is still bridged), and TOP_CLING_BROAD more where it is at
	-- least seven wide (a whole chest or back lying behind the shoulders). Smoothed round the body and up and
	-- down, never past the body's own surface, and not over the shoulders, under a belt, over the waistband or under
	-- a singlet: there the cloth keeps the outline it had.
	local fitAt: { { number } }? = nil
	if not under then
		local skin = newOutline(trunkPts, 0, cy, zC - 0.1, zTop, true, hf, true)
		task.wait()
		local hullAt: { { number } }, gapAt: { { number } } = table.create(n), table.create(n)
		for i = 1, n do
			local z = ringZ[i]
			local low = if i > 1 then (z - ringZ[i - 1]) / 2 else 0
			local high = if i < n then (ringZ[i + 1] - z) / 2 else 0
			local wz = looseAt(z) * smooth((z - (waist + 0.05 * hf)) / (0.25 * hf))
				* (1 - smooth((z - (zFine - 0.20 * hf)) / (0.10 * hf)))
			local hullRow, gapRow = table.create(K, 0), table.create(K, 0)
			for k = 0, K - 1 do
				local a = FRONT + TAU * k / K
				local r, rs = 0, 0
				for _, ea in ipairs({ -math.pi / K, 0, math.pi / K }) do
					for _, ez in ipairs({ -low, 0, high }) do
						r = math.max(r, radius(trunk, a + ea, z + ez))
						rs = math.max(rs, radius(skin, a + ea, z + ez))
					end
				end
				hullRow[k + 1] = r
				gapRow[k + 1] = math.max(r - rs, 0) * wz
			end
			hullAt[i], gapAt[i] = hullRow, gapRow
			if i % 12 == 0 then
				task.wait()
			end
		end
		local function pick(src: { number }, reach: number, choose: (number, number) -> number): { number }
			local out = table.create(K, 0)
			for k = 1, K do
				local v = src[k]
				for d = -reach, reach do
					v = choose(v, src[(k - 1 + d) % K + 1])
				end
				out[k] = v
			end
			return out
		end
		local function blur(src: { number }): { number }
			local out = table.create(K, 0)
			for k = 1, K do
				out[k] = (src[(k - 2) % K + 1] + 2 * src[k] + src[k % K + 1]) / 4
			end
			return out
		end
		local sink: { { number } } = table.create(n)
		for i = 1, n do
			local gap = gapAt[i]
			-- (MEASURED on the short coach, 2026-12-22: the dip between the tops of his chest muscles is 0.15 to 0.23
			--  studs deep and three to five columns wide. Only what was left after narrowing the hollow by a column each
			--  side, smoothed twice, 0.35 of it: 0.02 studs, nothing to see. So the hollow is taken as it is, smoothed
			--  once; the cloth can still never pass the body, see `fitted` below)
			--  (...and taken as it is, a groove one or two columns wide sank too: a pit in the short coach's strap beside
			--  his chest muscle, Studio 2026-12-22. So a hollow counts only where it is at least three columns wide,
			--  at the depth it has there; a narrower groove is still bridged.)
			local fine = blur(pick(pick(gap, 1, math.min), 1, math.max))
			local broad = blur(pick(pick(gap, 3, math.min), 3, math.max))
			local row = table.create(K, 0)
			for k = 1, K do
				row[k] = TOP_CLING * fine[k] + TOP_CLING_BROAD * broad[k]
			end
			sink[i] = row
		end
		for _ = 1, 1 do
			local even: { { number } } = table.create(n)
			for i = 1, n do
				local a, b, c = sink[math.max(i - 1, 1)], sink[i], sink[math.min(i + 1, n)]
				local row = table.create(K, 0)
				for k = 1, K do
					row[k] = (a[k] + 2 * b[k] + c[k]) / 4
				end
				even[i] = row
			end
			sink = even
		end
		local fitted: { { number } } = table.create(n)
		for i = 1, n do
			local row = table.create(K, 0)
			for k = 1, K do
				row[k] = hullAt[i][k] - math.min(sink[i][k], gapAt[i][k])
			end
			fitted[i] = row
		end
		fitAt = fitted
	end
	-- IT LIES ON THE SHORTS (user 2026-12-23, on the hem hanging clear of the shorts: "anyway to just make the shirt
	-- fitted with the body, the gap is pretty weird"). Over the shorts the cloth is laid on the shorts' OWN cloth, the
	-- fitted piece itself (`bottoms`), TOP_SEAT off it all the way round, and each point there moves exactly as the
	-- shorts under it do (`follow`, below): so it can lie that close and nothing comes through when the body turns.
	-- (Before, it kept a guessed room over them, up to 0.125, and turned with the waist a little differently.)
	local SEAT_BINS = 96
	local seatBins: { [number]: { { any } } } = {}
	if bottoms and not under then
		local pts, fcs = bottoms.singlet.points, bottoms.singlet.faces
		for f = 1, #fcs, 4 do
			local ids = { fcs[f] + 1, fcs[f + 1] + 1, fcs[f + 2] + 1 }
			local c: { Vector3 } = {}
			for e = 1, 3 do
				c[e] = Vector3.new(-pts[ids[e] * 3 - 2], pts[ids[e] * 3] - cy, pts[ids[e] * 3 - 1])
			end
			if math.max(c[1].Z, c[2].Z, c[3].Z) > zHem - (TOP_DIP_BELLY + 0.12) * tf then
				local a1 = math.atan2(c[1].Y, c[1].X)
				local lo, hi = 0, 0
				for e = 2, 3 do
					local d = (math.atan2(c[e].Y, c[e].X) - a1 + math.pi) % TAU - math.pi
					lo, hi = math.min(lo, d), math.max(hi, d)
				end
				for b = math.floor((a1 + lo) / TAU * SEAT_BINS), math.floor((a1 + hi) / TAU * SEAT_BINS) do
					local key = b % SEAT_BINS
					local list = seatBins[key]
					if list == nil then
						list = {}
						seatBins[key] = list
					end
					table.insert(list, { c[1], c[2] - c[1], c[3] - c[1], ids })
				end
			end
		end
	end
	-- how far off the shorts it lies where they are `far` out: on a wide body more, the same turn slides its cloth further
	local function seatOff(far: number): number
		return TOP_SEAT * math.max(1, far / TOP_SEAT_WIDE)
	end
	-- how far out the shorts' outermost cloth is at an angle and a height (0: none there), and where on it that is
	local function seatAt(angle: number, z: number): (number, { any }?, number, number)
		local best, hit, hu, hv = 0, nil :: { any }?, 0, 0
		local dir = Vector3.new(math.cos(angle), math.sin(angle), 0)
		for _, tri in ipairs(seatBins[math.floor(angle / TAU * SEAT_BINS) % SEAT_BINS] or {}) do
			local h = dir:Cross(tri[3])
			local det = tri[2]:Dot(h)
			if math.abs(det) > 1e-9 then
				local o = Vector3.new(0, 0, z) - tri[1]
				local u = o:Dot(h) / det
				if u >= -1e-4 and u <= 1.0001 then
					local q = o:Cross(tri[2])
					local v = dir:Dot(q) / det
					if v >= -1e-4 and u + v <= 1.0001 then
						local d = tri[3]:Dot(q) / det
						if d > best then
							best, hit, hu, hv = d, tri, u, v
						end
					end
				end
			end
		end
		return best, hit, hu, hv
	end
	-- the shorts under one ring of the shirt, by column: the furthest out near each column (the cloth between two columns
	-- is a straight line), the same left and right, and eased round so the shorts' own steps do not show
	local function seatRow(z: number, low: number, high: number): { number }
		local far = table.create(K, 0)
		for k = 0, K - 1 do
			local r = 0
			for da = -2, 2 do
				for _, ez in ipairs({ -low, 0, high }) do
					r = math.max(r, (seatAt(FRONT + TAU * (k + da / 4) / K, z + ez)))
				end
			end
			far[k + 1] = r
		end
		for k = 1, K // 2 - 1 do
			local both = math.max(far[k + 1], far[K - k + 1])
			far[k + 1], far[K - k + 1] = both, both
		end
		local eased = table.create(K, 0)
		for k = 1, K do
			local a, b, c = far[(k - 2) % K + 1], far[k], far[k % K + 1]
			eased[k] = if a > 0 and b > 0 and c > 0 then math.max(b, (a + 2 * b + c) / 4) else b
		end
		return eased
	end
	-- (each trunk piece's furthest skin by direction and height, for the dip under a belly below)
	local trunkFar: { { [number]: number } } = {}
	local FAR_ANGLES, farStep = 72, 0.03 * hf
	if not under then
		for j, list in ipairs({ pUpper, pLower }) do
			local far: { [number]: number } = {}
			for _, q in ipairs(list) do
				local dy = q.Y - cy
				local a = math.floor((math.atan2(dy, q.X) + math.pi) / TAU * FAR_ANGLES) % FAR_ANGLES
				local key = math.floor(q.Z / farStep) * FAR_ANGLES + a
				far[key] = math.max(far[key] or 0, math.sqrt(q.X * q.X + dy * dy))
			end
			trunkFar[j] = far
		end
	end
	local function farAt(far: { [number]: number }, angle: number, z: number): number
		local a = math.floor((angle + math.pi) / TAU * FAR_ANGLES) % FAR_ANGLES
		local zb, r = math.floor(z / farStep), 0
		for dzb = -1, 1 do
			r = math.max(r, far[(zb + dzb) * FAR_ANGLES + a] or 0)
		end
		return r
	end
	-- where the cloth changes over from the hips to the upper body (see "WHAT THE CLOTH FOLLOWS" below)
	local rideFrom, rideTo = TOP_RIDE_FROM * tf, TOP_RIDE_TO * tf
	if belted then -- (the belt rides the upper body: the cloth has to be with it from its lower edge up)
		rideTo = math.min(rideTo, beltLow - waist + 0.02)
		rideFrom = math.min(rideFrom, rideTo - 0.12 * tf)
	end
	-- ROOM TO TURN (Studio 2026-12-23): between the two it turns by a share of the waist's twist, while the body under it
	-- is two stiff pieces, one turning all the way and one not at all, so their corners came through. How far out the skin
	-- can come under a place of the cloth, over a twist of TOP_TURN either way (the animations' own range, measured over
	-- all 307 clips: players up to 14 degrees, coaches 20).
	local function turnRoom(angle: number, z: number): number
		local u = smooth((z - (waist + rideFrom)) / (rideTo - rideFrom))
		local far = 0
		for _, part in ipairs({ -1, -0.5, 0.5, 1 }) do
			local turn = part * TOP_TURN
			far = math.max(far, farAt(trunkFar[1], angle - (1 - u) * turn, z), farAt(trunkFar[2], angle + u * turn, z))
		end
		return far
	end
	local rows: { { Vector3 } } = table.create(n)
	local run = table.create(K, 0)
	for i = n, 1, -1 do
		local z = ringZ[i]
		local low = if i > 1 then (z - ringZ[i - 1]) / 2 else 0
		local high = if i < n then (ringZ[i + 1] - z) / 2 else 0
		local loose = looseAt(z)
		local seat = if fitAt and z < waist + 0.40 * hf then seatRow(z, low, high) else nil
		local onShoulder = if under then 0 else smooth((z - (zFine - 0.10 * hf)) / (0.10 * hf))
		local row = table.create(K)
		for k = 0, K - 1 do
			local a = FRONT + TAU * k / K
			local r = 0
			if fitAt then
				r = fitAt[i][k + 1]
			else
				for _, ea in ipairs({ -math.pi / K, 0, math.pi / K }) do
					for _, ez in ipairs({ -low, 0, high }) do
						r = math.max(r, radius(trunk, a + ea, z + ez))
					end
				end
			end
			if z > hangTop[k + 1] or loose <= 0 then
				run[k + 1] = r -- (above the chest, and under a belt: the cloth starts afresh from here)
			else
				-- (drawn in toward the body by its slope for the way down from the ring above)
				local drawn = draw[k + 1] * (2 * high)
				run[k + 1] = math.max(run[k + 1] - drawn, r)
			end
			local off = fit
			if loose > 0 then
				local over = if seat and seat[k + 1] > 0 then math.max(seat[k + 1] + seatOff(seat[k + 1]) - r, TOP_SEAT) else TOP_EASE
				local hung = (run[k + 1] - r) + TOP_EASE
				off = fit + (math.max(over, hung) - fit) * loose
			end
			-- (over the shoulders the cloth lies on the body, as cloth pulled over a shoulder does)
			if onShoulder > 0 and off > TOP_SHOULDER then
				off += (TOP_SHOULDER - off) * onShoulder
			end
			r += off
			row[k + 1] = Vector3.new(math.cos(a) * r, cy + math.sin(a) * r, z)
		end
		rows[i] = row
		if i % 6 == 0 then
			task.wait()
		end
	end
	-- (the room to turn: what each place lacks, spread to its neighbours and evened out twice, so it never shows as lumps)
	if not under then
		local lacks: { { number } } = table.create(n)
		local last = 0
		for i = 1, n do
			local z = ringZ[i]
			local row = table.create(K, 0)
			if z < waist + 0.45 * hf then
				last = i
				if looseAt(z) > 0 then
					for k = 0, K - 1 do
						local p = rows[i][k + 1]
						local own = math.sqrt(p.X * p.X + (p.Y - cy) * (p.Y - cy))
						local angle = FRONT + TAU * k / K
						local room = math.max(turnRoom(angle, z), turnRoom(angle - math.pi / K, z), turnRoom(angle + math.pi / K, z))
						row[k + 1] = math.clamp(room + TOP_TURN_OFF - own, 0, 0.10)
					end
				end
			end
			lacks[i] = row
		end
		for pass = 1, 3 do
			local even: { { number } } = table.create(last)
			for i = 1, last do
				local row = table.create(K, 0)
				for k = 1, K do
					local most, sum, much = 0, 0, 0
					for di = -1, 1 do
						local near = lacks[math.clamp(i + di, 1, last)]
						for dk = -1, 1 do
							local v, w = near[(k + dk - 1) % K + 1], (2 - math.abs(di)) * (2 - math.abs(dk))
							most = math.max(most, v)
							sum += v * w
							much += w
						end
					end
					row[k] = if pass == 1 then most else sum / much
				end
				even[i] = row
			end
			for i = 1, last do
				lacks[i] = even[i]
			end
		end
		for i = 1, last do
			local w = looseAt(ringZ[i]) * (1 - smooth((ringZ[i] - (waist + 0.30 * hf)) / (0.15 * hf)))
			for k = 1, K do
				local p, more = rows[i][k], lacks[i][k] * w
				local own = math.sqrt(p.X * p.X + (p.Y - cy) * (p.Y - cy))
				if more > 0 and own > 1e-6 then
					rows[i][k] = Vector3.new(p.X * (1 + more / own), cy + (p.Y - cy) * (1 + more / own), p.Z)
				end
			end
		end
	end
	-- NO FLARE AT THE HEM (user 2026-12-22, on the trained 59 kg body in the grey tee: "There is a flare at the bottom of
	-- the shirt ... why would shirts just magically get bigger at the bottom and flare out"). The cloth hugged the waist
	-- and then stepped out over the shorts and the hips: 0.33 studs a side wider at the hem than at the waist, half of it
	-- in the last 0.08. So the hem ends above that swell (TOP_HEM), and the line down to it may open only so much
	-- (TOP_WIDEN): from the hem up, the cloth above is let out just enough. It was 0.10, a nearly straight hang from the
	-- chest, until the user wanted it on the body (2026-12-23, "IT LIES ON THE SHORTS" above): now the cloth follows the
	-- waist in and only rounds the step out onto the hips. Not where a belt pulls it in.
	if not under then
		for i = 2, n do
			local z, rise = ringZ[i], ringZ[i] - ringZ[i - 1]
			if z > zHangSide then
				break
			end
			if looseAt(z) >= 1 and looseAt(ringZ[i - 1]) >= 1 then
				for k = 1, K do
					local p, q = rows[i - 1][k], rows[i][k]
					local least = math.sqrt(p.X * p.X + (p.Y - cy) * (p.Y - cy)) - TOP_WIDEN * rise
					local own = math.sqrt(q.X * q.X + (q.Y - cy) * (q.Y - cy))
					if own < least and own > 1e-6 then
						rows[i][k] = Vector3.new(q.X * least / own, cy + (q.Y - cy) * least / own, z)
					end
				end
			end
		end
	end
	-- NO KINK WHERE THE TAUT LINE MEETS THE BODY AGAIN (under the chest, at the belly): each point's way out is rounded
	-- over the rings above and below it, only ever outward (never into the body), below the shoulders, and not where a
	-- belt pulls the cloth in. (It cannot soften an OUTWARD fold, a chest that is itself a flat slab with a sharp top
	-- edge, the short coach: the cloth lies on that edge. Open, 2026-12-22.)
	if not under then
		local function out(p: Vector3): number
			return math.sqrt(p.X * p.X + (p.Y - cy) * (p.Y - cy))
		end
		for _ = 1, 3 do
			local rounded: { [number]: { number } } = {}
			for i = 2, n - 1 do
				local z = ringZ[i]
				local w = looseAt(z) * (1 - smooth((z - (zFine - 0.10 * hf)) / (0.10 * hf)))
				if w > 0 then
					local ring = table.create(K, 0)
					for k = 1, K do
						local own = out(rows[i][k])
						local mean = 0.25 * out(rows[i - 1][k]) + 0.5 * own + 0.25 * out(rows[i + 1][k])
						ring[k] = own + math.max(mean - own, 0) * w
					end
					rounded[i] = ring
				end
			end
			for i, ring in pairs(rounded) do
				for k = 1, K do
					local a = FRONT + TAU * (k - 1) / K
					rows[i][k] = Vector3.new(math.cos(a) * ring[k], cy + math.sin(a) * ring[k], ringZ[i])
				end
			end
		end
	end
	-- THE CLOTH SPANS THE HOLLOWS NEAR THE NECK (a crew neck worn loose or under a belt): the groove down the middle of
	-- the back between the traps, and the notch at the base of the throat. Following the body into them, the cloth
	-- left a dark dent under the collar (Studio 2026-12-22); a shirt is pulled tight across them. Each ring of the
	-- cloth near the neck is drawn out to its own hull seen from above (a straight line between the highest points
	-- either side of a hollow), fully above TOP_SPAN_FULL below the neck joint, not at all below TOP_SPAN_FROM, and only
	-- across the middle of the body: the shoulders keep their own shape. Under a singlet the cloth stays on the body.
	if not tank and not under then
		local spanIn = TOP_NECK_WIDE * math.min(neckX + TOP_NECK_GAP * tf, 0.80 * strapIn)
		local z0, z1 = headZ - TOP_SPAN_FROM * tf, headZ - TOP_SPAN_FULL * tf
		for i = 1, n do
			local z = ringZ[i]
			local wz = smooth((z - z0) / (z1 - z0))
			if wz > 0 then
				local row = rows[i]
				local px, py = table.create(K, 0), table.create(K, 0)
				for k = 1, K do
					px[k], py[k] = row[k].X, row[k].Y - cy
				end
				for k = 0, K - 1 do
					local p = row[k + 1]
					local w = wz * smooth(1 - (math.abs(p.X) - 0.5 * spanIn) / (0.6 * spanIn))
					if w > 0 then
						local a = FRONT + TAU * k / K
						local dx, dy = math.cos(a), math.sin(a)
						local own = math.sqrt(px[k + 1] * px[k + 1] + py[k + 1] * py[k + 1])
						local far = own
						-- (every straight line between a point up to a quarter turn one side and one the other side)
						for i0 = k - K // 4, k - 1 do
							local ax, ay = px[i0 % K + 1], py[i0 % K + 1]
							for j0 = k + 1, k + K // 4 do
								local bx, by = px[j0 % K + 1] - ax, py[j0 % K + 1] - ay
								local den = dx * by - dy * bx
								if math.abs(den) > 1e-9 then
									local s = -(dx * ay - dy * ax) / den
									if s >= 0 and s <= 1 then
										far = math.max(far, (ax + bx * s) * dx + (ay + by * s) * dy)
									end
								end
							end
						end
						if far > own + 1e-5 then
							local r2 = own + (far - own) * w
							row[k + 1] = Vector3.new(dx * r2, cy + dy * r2, z)
						end
					end
				end
			end
			if i % 8 == 0 then
				task.wait()
			end
		end
	end
	local grid = newGrid(rows, true)

	-- the openings (each > 0 where the cloth stays, in studs)
	local dFront = radius(trunk, FRONT, arm.Z - 0.25 * hf)
	local dBack = radius(trunk, BACK, arm.Z - 0.25 * hf)
	-- (a tank's is `strapIn`, less where a strap would otherwise be left too narrow: strapFit, further down)
	local openIn = if tank then strapIn else math.min(neckX + TOP_NECK_GAP * tf, 0.80 * strapIn)
	local openFront = headZ - TANK_FRONT * hf
	local openBack = headZ - TANK_BACK * hf
	local openC = math.max(zShoulder - 0.02 * hf, openBack + 0.08 * hf)
	-- (a crew neck is a ROUND hole about the neck's own middle line, seen from above: the cloth ends wherever the body
	--  comes that near the neck, so the collar lies round the neck's base at whatever height the shoulders and traps
	--  are, a little further out in front than behind. A slot between two heights, tried first, left a square hole
	--  down the back between big traps, Studio 2026-12-22)
	local neckC = if neckY1 > neckY0 then (neckY0 + neckY1) / 2 else cy
	local neckDeep = if neckY1 > neckY0 then math.min((neckY1 - neckY0) / 2, openIn) else openIn
	local openF = neckDeep + (TOP_NECK_GAP + TOP_NECK_FRONT) * tf
	local openB = neckDeep + TOP_NECK_BACK * tf
	local function fNeck(p: Vector3): number
		if not tank then
			local y = p.Y - neckC
			local deep = if y < 0 then openF else openB
			local ux, uy = p.X / openIn, y / deep
			local e = math.sqrt(ux * ux + uy * uy)
			-- (a true width along each direction: the half-width across, the depth front to back)
			local round = if e < 1e-6 then -math.min(openIn, deep) else (e - 1) * (openIn * ux * ux + deep * uy * uy) / (e * e)
			-- (and the cloth stays below the collar's own line, however near the neck it comes there)
			local low = headZ - (TOP_NECK_LOW_FRONT + (TOP_NECK_LOW_BACK - TOP_NECK_LOW_FRONT) * smooth((y + openF) / (openF + openB))) * tf
				+ TOP_NECK_RISE * tf * ux * ux
			return math.max(round, low - p.Z)
		end
		if p.Z >= openC then
			return math.abs(p.X) - openIn
		end
		local t = (p.Y - cy + dFront) / (dFront + dBack)
		local low = openFront + (openBack - openFront) * smooth(t)
		local rz = math.max(openC - low, 0.02)
		local ux, uz = p.X / openIn, (openC - p.Z) / rz
		local e = math.sqrt(ux * ux + uz * uz)
		if e < 1e-6 then
			return -math.min(openIn, rz)
		end
		return (e - 1) * (openIn * ux * ux + rz * uz * uz) / (e * e)
	end
	-- (a tank's armholes: the singlet's own)
	local wSide = radius(trunk, 0, zPit)
	local armCz = (zShoulder + zPit) / 2
	local armRz = (zShoulder - zPit) / 2 * 1.15
	local armD = 0.20 * s
	local armRx = armD / math.sqrt(1 - (1 / 1.15) ^ 2)
	local armRyF, armRyB = 1.25 * dFront, 1.15 * dBack
	-- (...running on over the top of the shoulder, as the singlet's does, and moved in where the shoulder muscle stands
	--  over the cloth, as the singlet's is: see MuscleGearFit.singlet's fArm, and armholeInset)
	local armInset: ((Vector3) -> number)? = nil
	local function fArmDrawn(p: Vector3): number
		local y = p.Y - cy
		local ry = if y < 0 then armRyF else armRyB
		local z = math.min(p.Z, zShoulder)
		local xc = wSide + armD + (strapOut - wSide) * (z - zPit) / (zShoulder - zPit)
		local e = math.sqrt(((math.abs(p.X) - xc) / armRx) ^ 2 + (y / ry) ^ 2 + ((z - armCz) / armRz) ^ 2)
		return (e - 1) * math.min(armRx, armRz)
	end
	local function fArm(p: Vector3): number
		return if armInset then fArmDrawn(p) - armInset(p) else fArmDrawn(p)
	end
	local function fCut(p: Vector3): number
		return if tank then math.min(fNeck(p), fArm(p)) else fNeck(p)
	end
	-- (where the cloth is cut open, and where its binding ends: > 0 where the cloth, or its plain colour, is)
	local cut: (Vector3) -> number = fCut
	local trim: (Vector3) -> number = function(p: Vector3): number
		return fCut(p) - TOP_COLLAR * tf
	end
	-- A CREW NECK'S EDGE IS ONE SMOOTH LOOP SEEN FROM ABOVE (user 2026-12-22, pictures of their own 59 kg fully
	-- trained lifter: "fix these rigids, or unsmooth points, it makes the torso look weird"). fNeck's line is part
	-- round hole, part a level line across whatever the body does there: over big traps that level line wanders in
	-- and out (a wavy collar seen from above and behind), and where the traps stand higher than the round hole is
	-- wide the cloth climbed them to the top, a standing flap each side of the head. So fNeck only says roughly
	-- where the edge is: it is read down every column of the cloth, widened where the cloth would climb too high
	-- (TOP_NECK_WIDE, TOP_NECK_UP), made the same left and right, smoothed round the neck, and the cloth is then cut
	-- straight down along that one smooth line. The binding is the same line further out, by its own width measured
	-- along the cloth.
	-- (a crew neck's own line once it is known: how far outside it a point is, its direction round the neck, how far
	--  the point is below the part of the cloth the line cuts, > 0 = below, and the binding's width there)
	local collarAt: ((Vector3) -> (number, number, number, number))? = nil
	if not tank then
		-- (NOT WIDENED UNDER A SINGLET: the wider edge lies under the singlet's straps, and the cloth's faces along a
		--  cut edge are not the singlet's own faces there: dots of the shirt came through the strap tops on the
		--  120 kg trained body, Studio 2026-12-22. Under a singlet the opening keeps its own width, made smooth.)
		local wider = if under then 1 else TOP_NECK_WIDE
		local wideIn = openIn * wider
		local wideDeep = 1 + (wider - 1) / 2
		local capZ = headZ + TOP_NECK_UP * tf
		local function inHole(p: Vector3): boolean
			if fNeck(p) <= 0 then
				return true
			elseif p.Z <= capZ then
				return false
			end
			local y = p.Y - neckC
			local ux, uy = p.X / wideIn, y / ((if y < 0 then openF else openB) * wideDeep)
			return ux * ux + uy * uy < 1
		end
		-- (direction round the neck, the edge's distance out, the binding's far line's, the edge's height)
		local samples: { { number } } = {}
		local vTop = grid.rows - 1
		-- (down column u from the top: where the opening `hole` ends and the cloth begins, as a height in rows)
		local function edgeDown(u: number, hole: (Vector3) -> boolean): number?
			if not hole(pos(grid, u, vTop)) then
				return vTop
			end
			local prev, v = vTop, vTop - 0.25
			while v > 0 do
				if not hole(pos(grid, u, v)) then
					local lo, hi = v, prev -- (cloth at lo, the opening at hi)
					for _ = 1, 14 do
						local m = (lo + hi) / 2
						if hole(pos(grid, u, m)) then
							hi = m
						else
							lo = m
						end
					end
					return lo
				end
				prev = v
				v -= 0.25
			end
			return nil
		end
		for s = 0, K * 4 - 1 do
			local u = s / 4
			local v = edgeDown(u, inHole)
			if v then
				local e = pos(grid, u, v)
				-- (the binding's far line: its width further down the cloth from the edge)
				local want, gone = TOP_COLLAR * tf, 0
				local last, far, vv = e, e, v
				while vv > 0 and gone < want do
					vv = math.max(vv - 0.1, 0)
					local q = pos(grid, u, vv)
					local d = (q - last).Magnitude
					if gone + d >= want then
						far = last + (q - last) * ((want - gone) / math.max(d, 1e-6))
						gone = want
					else
						gone += d
						last = q
						far = q
					end
				end
				local ex, ey = e.X, e.Y - neckC
				local bx, by = far.X, far.Y - neckC
				table.insert(samples, { math.atan2(ey, ex), math.sqrt(ex * ex + ey * ey), math.sqrt(bx * bx + by * by), e.Z })
			end
		end
		if #samples >= 16 then
			local edge, band = loopFrom(samples, 2), loopFrom(samples, 3)
			for i = 1, LOOP do
				band[i] = math.max(band[i] - edge[i], 0.3 * TOP_COLLAR * tf)
			end
			edge, band = loopEven(edge, TOP_NECK_SMOOTH), loopEven(band, TOP_NECK_SMOOTH)
			local height = loopEven(loopFrom(samples, 4), TOP_NECK_SMOOTH)
			-- (only near the neck: further down, the body can lie nearer the neck's middle line than the collar does,
			--  a slim waist or the hollow of the back. So the cut ends this far below the edge's own height.)
			local guard = 0.20 * tf
			local function collar(p: Vector3): (number, number, number, number)
				local x, y = p.X, p.Y - neckC
				local theta = math.atan2(y, x)
				return math.sqrt(x * x + y * y) - loopAt(edge, theta), theta, loopAt(height, theta) - guard - p.Z, loopAt(band, theta)
			end
			collarAt = collar
			cut = function(p: Vector3): number
				local out, _theta, below = collar(p)
				return math.max(out, below)
			end
			-- (the binding is its width seen from above, and never deeper than its width below the
			--  edge: down the back of a thick neck the cloth stands nearly upright, and a width measured from above
			--  ran on down it as a dark tab, Studio 2026-12-22. The edge's height is read on the finished line.)
			local onLine: { { number } } = {}
			local function opening(p: Vector3): boolean
				local out, _theta, below = collar(p)
				return out < 0 and below < 0
			end
			for s = 0, K * 4 - 1 do
				local v = edgeDown(s / 4, opening)
				if v then
					local e = pos(grid, s / 4, v)
					table.insert(onLine, { math.atan2(e.Y - neckC, e.X), e.Z })
				end
			end
			local edgeZ = if #onLine >= 16 then loopEven(loopFrom(onLine, 2), 2) else height
			local deep = TOP_COLLAR * tf
			trim = function(p: Vector3): number
				local out, theta, below, wide = collar(p)
				return math.max(out - wide, below, loopAt(edgeZ, theta) - deep - p.Z)
			end
		end
		task.wait()
	end
	-- THE SLEEVE SEAM (a sleeved top): the sleeve (MuscleGearLimbs.sleeve) is its own piece, closed over the shoulder
	-- cap and riding the arm. Where it came out through this cloth, standing 0.030 off the body, the two crossed along
	-- a ragged line (Studio 2026-12-22). So near the arm this cloth lies DEEPER than the sleeve: `seam` is a smooth
	-- line round the shoulder cap just outside the sleeve (> 0 outside it); inside it the cloth is TOP_SUNK deeper,
	-- under the sleeve, and is what shows (never skin) if a raised arm turns the sleeve away; outside it the cloth
	-- comes up to its own height smoothly over TOP_SEAM_BAND. (The first build CUT the cloth along the line and
	-- closed the step with a short wall: a hard ridge round every shoulder, a point where it met the trap, user
	-- 2026-12-22.)
	local seam: ((Vector3) -> number)? = nil
	local pArm = piece("LeftUpperArm")
	-- (the sleeves are drawn round both arms, each mirrored onto the other, MuscleGearLimbs.sleeve: so is this line)
	local pArmRight = piece("RightUpperArm")
	if pArm and pArmRight then
		for _, p in ipairs(pArmRight) do
			table.insert(pArm, Vector3.new(-p.X, p.Y, p.Z))
		end
	end
	-- (A TANK'S STRAPS, as a singlet's: they lie flat on the body, their edge just inside the shoulder muscle and on
	--  its low inner edge, strapLifts and armholeInset. They ran on under the muscle on the trained builds at first;
	--  then, lifted onto its top, they hovered over it, user 2026-12-22 "flared, rough and rigid".)
	local tankLift: Grid? = nil
	local singletIn = strapIn -- (the singlet's neck opening's half-width, for `singletEdge`)
	if (tank or under) and pArm and #pArm > 0 then
		local armTopAt = (armTops(pArm, zPit, true))
		local zLift = zPit + 0.15 * hf
		if tank then
			-- (lifted onto the arm's top as it is; the armhole is moved in by its top with the grooves bridged, which
			--  reads a little wider: the edge stays clear of the muscle)
			-- (...and laid down onto the top of the whole body under it, trunk and arms)
			local layAt = wholeTop(pArm, pUpper, zPit, 0)
			tankLift = strapLifts(rows, (armTops(pArm, zPit, false)), hf, zLift, TANK_OVER, false, layAt)
			armInset, openIn = strapFit(grid, 0, cy, fArmDrawn, armTopAt, hf, zLift, TANK_OVER, armCz, zShoulder, strapIn,
				strapOut, s, rHead, layAt)
		else
			-- (under a singlet: the singlet's own armholes and neck opening, asked at the singlet's own cloth, which
			--  lies EASE off the body where this lies SHIRT_EASE off it; `singletEdge` below cuts this cloth's faces as
			--  the singlet's are)
			local layAt = wholeTop(pArm, pUpper, zPit, STRAP_OVER - 0.03)
			armInset, singletIn = strapFit(grid, EASE - SHIRT_EASE, cy, fArmDrawn, armTopAt, hf, zLift, STRAP_OVER, armCz,
				zShoulder, strapIn, strapOut, s, rHead, layAt)
			-- (...AND THIS CLOTH COMES DOWN WITH THE SINGLET: the singlet's straps are laid down onto the top of the
			--  shoulders, strapLifts' `lay`; left where it was, this cloth would stand through them. Each point comes
			--  down as far as the singlet's own point over it does; it is never lifted.)
			local over: { { Vector3 } } = table.create(n)
			for i = 1, n do
				local row = table.create(K)
				for k = 1, K do
					local p = rows[i][k]
					local dx, dy = p.X, p.Y - cy
					local r = math.sqrt(dx * dx + dy * dy)
					row[k] = if r > 1e-6 then p + Vector3.new(dx / r, dy / r, 0) * (EASE - SHIRT_EASE) else p
				end
				over[i] = row
			end
			local moves = strapLifts(over, armTopAt, hf, zLift, STRAP_OVER, true, layAt)
			if moves then
				local any = false
				for i = 1, n do
					for k = 1, K do
						local z = math.min(moves.pts[i][k].Z, 0)
						moves.pts[i][k] = Vector3.new(0, 0, z)
						any = any or z < 0
					end
				end
				if any then
					tankLift = moves
				end
			end
		end
	end
	if not tank and pArm and #pArm > 0 then
		local capX, capY, capN, armTop = 0, 0, 0, -math.huge
		for _, p in ipairs(pArm) do
			armTop = math.max(armTop, p.Z)
			if p.Z > zPit then
				capX += p.X
				capY += p.Y
				capN += 1
			end
		end
		if capN >= 6 then
			capX /= capN
			capY /= capN
			local armOutline = newOutline(pArm, capX, capY, zPit - 0.06, armTop, false, hf, false, 0.04)
			seam = function(p: Vector3): number
				local dx, dy = math.abs(p.X) - capX, p.Y - capY
				local out = math.sqrt(dx * dx + dy * dy) - (radius(armOutline, math.atan2(dy, dx), p.Z) + TOP_SEAM)
				return math.max(out, zPit - p.Z, p.Z - armTop - TOP_SEAM)
			end
		end
	end
	-- THE SHOULDER LINE RUNS STRAIGHT FROM THE COLLAR ONTO THE SLEEVE (a sleeved top worn loose or under a belt; user
	-- 2026-12-22, the big untrained builds: "The arms are low, the torso is tall and it makes the gap between the top
	-- of the torso and top of shoulders look weird, the top of torso should blend into the top of the shoulders like
	-- how the body traps would be"). On those bodies the trunk drops steeply from the neck to a low flat arm top;
	-- cloth that follows it makes a sharp inside corner where the sleeve begins: a tall box with the sleeves hung on
	-- lower down. A real shirt is pulled taut from the neck to the point of the shoulder. So along every direction out
	-- from the body's middle line that passes over the top of an arm, a straight line is laid from the cloth just
	-- outside the collar to where it first touches the top of the sleeve (the arm's highest point in each cell seen
	-- from above, plus TOP_YOKE_OVER), over whatever of the body's own slope stands higher, and each ring of the cloth
	-- between those two heights is drawn out to that line. The cloth there lies OVER the inner part of the sleeve
	-- cap and stays with the trunk: a raised arm lifts its sleeve up through it, never away from it. Bodies whose
	-- shoulder muscle stands as high as the collar (the trained builds) have nothing to span and are unchanged.
	local movedGrid: Grid? = nil
	local yokeTop: ((number, number) -> number?)? = nil
	if pArm and #pArm > 0 and not under and not tank then
		local capSum, capCount = 0, 0
		for _, p in ipairs(pArm) do
			if p.Z > zPit then
				capSum += p.X
				capCount += 1
			end
		end
		if capCount >= 6 then
			local capMid = capSum / capCount
			local armAt, armHigh = armTops(pArm, zPit)
			yokeTop = armAt
			local low = armHigh - TOP_YOKE_DEPTH * tf
			local movedRows: { { Vector3 } } = table.create(n)
			for i = 1, n do
				movedRows[i] = table.create(K, Vector3.zero)
			end
			-- (each column's line: the ring it starts under, where it leaves the body { out, height }, its slope, and the
			--  height it lands at)
			local lines: { [number]: { number } } = {}
			for k = 0, K - 1 do
				local a = FRONT + TAU * k / K
				local dx, dy = math.cos(a), math.sin(a)
				local function out(p: Vector3): number
					return p.X * dx + (p.Y - cy) * dy
				end
				-- (where the cloth begins, just outside the collar)
				local from: number? = nil
				if math.abs(dx) > 0.15 then
					for i = n, 1, -1 do
						if cut(rows[i][k + 1]) > TOP_YOKE_FROM * tf then
							from = i
							break
						end
					end
				end
				if from and from > 1 then
					-- (the cloth's own points below that, and the sleeve's top along this direction)
					local pts: { { number } } = {}
					for i = from - 1, 1, -1 do
						local p = rows[i][k + 1]
						if p.Z < low - 0.3 then
							break
						end
						table.insert(pts, { out(p), p.Z, 0 })
					end
					local rA, zA = out(rows[from][k + 1]), rows[from][k + 1].Z
					local found = false
					local r = rA + 0.03
					while r < rA + 1.6 do
						local x, y = math.abs(dx * r), cy + dy * r
						if x <= capMid + TOP_YOKE_REACH * tf then
							local z = armAt(x, y)
							if z and z >= low then
								table.insert(pts, { r, z + TOP_YOKE_OVER, 1 })
								found = true
							end
						end
						r += 0.03
					end
					if found then
						-- (a taut line: from each point on to whichever point further out it reaches first as it swings
						--  down, over the body's own points until it lands on the sleeve)
						for _ = 1, 40 do
							local best: { number }? = nil
							local bestSlope = -math.huge
							for _, q in ipairs(pts) do
								if q[1] > rA + 1e-3 then
									local s = (q[2] - zA) / (q[1] - rA)
									if s > bestSlope then
										best, bestSlope = q, s
									end
								end
							end
							if best == nil then
								break
							elseif best[3] == 1 then
								-- (only a line that goes DOWN to the sleeve has rings to draw out)
								if bestSlope < -0.05 then
									lines[k] = { from, rA, zA, bestSlope, best[2] }
								end
								break
							end
							rA, zA = best[1], best[2]
						end
					end
				end
				if k % 8 == 0 then
					task.wait()
				end
			end
			-- (THE ENDS TAPER: the first and last columns that have a line land a fifth of the way out, the next three
			--  fifths, the rest all the way. Ending at full width, the cloth stepped down onto the sleeve in front and
			--  behind: a small square tab on the shoulder, Studio 2026-12-22.)
			-- (ONLY WHERE THERE IS A GAP TO SPAN: a line counts by how far it DROPS from where it leaves the body to
			--  where it lands, as a share of the torso's size: not at all under TOP_YOKE_DROP_NONE, fully from
			--  TOP_YOKE_DROP_ALL. Measured in Studio 2026-12-22: 0.24 on the 105 kg untrained body, whose shoulders
			--  slope steeply to low arms, 0.06 to 0.10 on the trained builds, whose shoulder muscle stands nearly as
			--  high as the collar. Spanning those too laid a thin ragged lip of cloth along the sleeve where the shirt
			--  used to go in under it cleanly (74 kg half trained). A line that would reach less than TOP_YOKE_MIN
			--  onto the sleeve is left out as well.)
			for k = 0, K - 1 do
				local line = lines[k]
				if line then
					local a = FRONT + TAU * k / K
					local dx, dy = math.cos(a), math.sin(a)
					local from, rA, zA, slope, touch = line[1], line[2], line[3], line[4], line[5]
					-- (where the cloth itself is at the landing's height: the line's reach is measured from there)
					local inner = rA
					for i = from - 1, 1, -1 do
						local p = rows[i][k + 1]
						if p.Z <= touch then
							inner = math.max(inner, p.X * dx + (p.Y - cy) * dy)
							break
						end
					end
					local gain = smooth(((zA - touch) / tf - TOP_YOKE_DROP_NONE) / (TOP_YOKE_DROP_ALL - TOP_YOKE_DROP_NONE))
					if gain * (rA + (touch - zA) / slope - inner) < TOP_YOKE_MIN * tf then
						lines[k] = nil
					else
						line[6], line[7] = gain, inner
					end
				end
			end
			local lands: { [number]: { number } } = {} -- (each column: the ring that lands, how far out, at what height)
			local lowest = math.huge
			for k = 0, K - 1 do
				local line = lines[k]
				if line then
					local near = TOP_YOKE_TAPER
					for d = 1, TOP_YOKE_TAPER do
						if lines[(k - d) % K] == nil or lines[(k + d) % K] == nil then
							near = d
							break
						end
					end
					local a = FRONT + TAU * k / K
					local dx, dy = math.cos(a), math.sin(a)
					local from, rA, zA, slope, touch = line[1], line[2], line[3], line[4], line[5]
					local landAt = rA + (touch - zA) / slope
					local share = line[6] * (if near >= TOP_YOKE_TAPER then 1 else smooth(near / (TOP_YOKE_TAPER + 0.5)))
					local ok = true
					if share < 0.999 then
						-- (a line taking less than all of its reach still LANDS ON THE SLEEVE, only nearer: it goes to
						--  the sleeve's top that share of the way from where the cloth itself is at the landing's height
						--  out to the full landing. Taking that share of every point's way out instead, the tapering
						--  columns ended in mid-air above the sleeve, each at its own height: a stepped tab, Studio
						--  2026-12-22.)
						landAt = line[7] + (landAt - line[7]) * share
						local z = armAt(math.abs(dx * landAt), cy + dy * landAt)
						if z and landAt > rA + 0.02 and (z + TOP_YOKE_OVER - zA) / (landAt - rA) < -0.05 then
							touch = z + TOP_YOKE_OVER
							slope = (touch - zA) / (landAt - rA)
						else
							ok = false
						end
					end
					if ok then
						line[4], line[5] = slope, touch
						for i = from - 1, 1, -1 do
							if rows[i][k + 1].Z <= touch + TOP_YOKE_CLEAR then
								lands[k] = { i, landAt, touch }
								lowest = math.min(lowest, i)
								break
							end
						end
					end
				end
			end
			-- (THE LANDING ITSELF: every column's rings from the first one under its landing down to the lowest ring
			--  any column lands on go to the point where its own line lands. So the cloth ends ON the sleeve along one
			--  line from landing to landing, and goes in under the sleeve below the same ring all round. Ending each
			--  column at its own ring, a column that landed lower had cloth beside a column that had none at that
			--  height: a row of saw teeth across the shoulder, Studio 2026-12-22.)
			local any = false
			for k = 0, K - 1 do
				local line, land = lines[k], lands[k]
				if line and land then
					local a = FRONT + TAU * k / K
					local dx, dy = math.cos(a), math.sin(a)
					local from, rA, zA, slope = line[1], line[2], line[3], line[4]
					for i = from - 1, lowest, -1 do
						local p = rows[i][k + 1]
						local own = p.X * dx + (p.Y - cy) * dy
						if i <= land[1] then
							local more = land[2] - own
							if more > 1e-4 then
								rows[i][k + 1] = Vector3.new(p.X + dx * more, p.Y + dy * more, land[3])
								movedRows[i][k + 1] = Vector3.new(more, 1, 0)
								any = true
							end
						elseif p.Z < zA then
							local more = rA + (p.Z - zA) / slope - own
							if more > 1e-4 then
								rows[i][k + 1] = Vector3.new(p.X + dx * more, p.Y + dy * more, p.Z)
								movedRows[i][k + 1] = Vector3.new(more, 1, 0)
								any = true
							end
						end
					end
				end
			end
			if any then
				movedGrid = newGrid(movedRows, true)
			end
		end
	end
	local topQuads = quads(grid, false)
	if under then
		-- UNDER A SINGLET THIS CLOTH IS CUT INTO THE SAME FACES AS THE SINGLET OVER IT. The singlet cuts the faces its
		-- straps cross into smaller ones (`refine`); a face left whole here is two flat triangles under several smaller
		-- ones lying on a curved sheet, and on a flat shoulder its middle stood through them: white dashes in the strap
		-- tops of the 120 kg trained body (Studio 2026-12-22). So the same faces are cut the same way, chosen by the
		-- singlet's own openings (its scoop neck, its armholes) read at the singlet's own point over each point of this
		-- cloth.
		local sNeckFront, sNeckBack = headZ - 0.20 * hf, headZ - 0.06 * hf
		local sNeckC = math.max(zShoulder - 0.02 * hf, sNeckBack + 0.08 * hf)
		local function singletEdge(q: Vector3): number
			local a = math.atan2(q.Y - cy, q.X)
			local p = q + Vector3.new(math.cos(a), math.sin(a), 0) * (EASE - SHIRT_EASE)
			local t = (p.Y - cy + dFront) / (dFront + dBack)
			local low = sNeckFront + (sNeckBack - sNeckFront) * clamp01(t)
			local rz = sNeckC - low
			local dzN = math.min(0, p.Z - sNeckC) / rz
			return math.min((math.sqrt((p.X / singletIn) ^ 2 + dzN * dzN) - 1) * math.min(singletIn, rz), fArm(p))
		end
		topQuads = conform(grid, refine(grid, topQuads, singletEdge, { 0, PIPE * hf }, zPit - 0.10 * hf))
		-- UNDER THE SINGLET'S OWN CLOTH THIS SHIRT IS NOT MADE AT ALL. It could never be seen there: both ride the
		-- trunk, so what the singlet covers standing it covers in every pose. Made there, it only cost triangles and
		-- could only go wrong: on a strap laid down beside the neck, where a face is twisted, its corners stood
		-- through the singlet as white slivers (the 120 kg trained body in the meet kit, Studio 2026-12-22). Cutting
		-- it into the singlet's own faces instead cured that at 900 to 1,500 triangles a shirt. It now ends half a
		-- piping's width inside the singlet's edge, hidden under the piping, all the way round.
		local hidden = 0.5 * PIPE * hf
		topQuads = (split(grid, topQuads, function(q: Vector3): number
			return hidden - singletEdge(q)
		end, 0))
	end
	if tank then
		-- (a tank's straps are as narrow as a singlet's: faces as wide as a strap are cut smaller first, `refine`.
		--  On the 120 kg trained body the tops of its straps came out as a row of slivers, Studio 2026-12-22.)
		topQuads = conform(grid, refine(grid, topQuads, cut, { 0, TOP_COLLAR * tf }, zPit - 0.10 * hf))
	end
	if movedGrid then
		-- (the shoulder line's own faces, cut smaller: between two of the cloth's columns a face is flat and the
		--  sleeve under it is round, so its points in between are put on the sleeve one by one, below)
		-- (EVERY face between two columns the line runs along is cut in two across, from two rings under the lowest
		--  landing right up to the top. Cut face by face, each by its own size, a small face's side lay along a whole
		--  one's and the points put on the sleeve opened hairline cracks between them, skin showing through, Studio
		--  2026-12-22. Cut in whole bands, every face meets its neighbour point for point; the band's own sides are
		--  not cut, and its bottom lies where nothing moves the points afterwards.)
		local mg = movedGrid
		local across = table.create(K, false)
		local bottom = n
		for i = 1, n do
			for k = 1, K do
				if mg.pts[i][k].X > 0 then
					across[k] = true -- (the faces from this column on to the next: their first column, counted from 0, is k - 1)
					across[(k - 2) % K + 1] = true -- (...and from the column before to this one)
					bottom = math.min(bottom, i)
				end
			end
		end
		local finer: { Poly } = {}
		for _, poly in ipairs(topQuads) do
			local u0, v0, u1, v1 = poly[1][1], poly[1][2], poly[3][1], poly[3][2]
			if #poly == 4 and across[u0 + 1] and v0 >= bottom - 4 then
				local um = u0 + 0.5
				table.insert(finer, { { u0, v0 }, { um, v0 }, { um, v1 }, { u0, v1 } })
				table.insert(finer, { { um, v0 }, { u1, v0 }, { u1, v1 }, { um, v1 } })
			else
				table.insert(finer, poly)
			end
		end
		topQuads = finer
	end
	local kept = split(grid, topQuads, cut, 0)
	local bodyPolys, trimPolys = split(grid, kept, trim, 0)
	task.wait()

	-- the mesh: points (tool axes), triangles with a colour each
	local order = { "Body", "Trim" }
	local seenVert: { [string]: number } = {}
	local vPos: { Vector3 } = {}
	local vCut: { number } = {} -- (how far inside the cloth each point is from the nearest opening, as cut)
	local vUp: { number } = {} -- (how far each point was lifted onto the shoulder muscle: a tank's straps)
	local outFaces: { number } = {}
	local sunk = if under then 0.003 else TOP_SUNK
	local seamBand = TOP_SEAM_BAND * tf
	-- (which way "deeper" is at a point of the cloth: straight into the body, against the outline's own slope there.
	--  Toward the body's middle line, tried first, slid the cloth SIDEWAYS on top of the shoulder, where the surface
	--  faces up: a crumpled patch between collar and sleeve with the arms out, Studio 2026-12-22)
	local function deeper(p: Vector3): Vector3
		local a = math.atan2(p.Y - cy, p.X)
		local slope = (radius(trunk, a, p.Z + 0.04) - radius(trunk, a, p.Z - 0.04)) / 0.08
		return -Vector3.new(math.cos(a), math.sin(a), -slope).Unit
	end
	-- (near the sleeve the cloth goes down under it: all the way inside the seam's line, less and less out to the
	--  band's width from it. Worked out at the cloth's own points and read between them, so a face cut smaller than
	--  its neighbour still meets it along their shared side. Cloth drawn out over the sleeve's top, the shoulder
	--  line, stays where it is.)
	local sinkGrid: Grid? = nil
	if seam then
		local sinkRows: { { Vector3 } } = table.create(n)
		for i = 1, n do
			local row = table.create(K, Vector3.zero)
			for k = 1, K do
				local p = rows[i][k]
				local was = if movedGrid then movedGrid.pts[i][k].X else 0
				if was < 0.004 then
					local d = seam(p)
					if d < seamBand then
						row[k] = deeper(p) * (sunk * (1 - was / 0.004) * (if d <= 0 then 1 else smooth(1 - d / seamBand)))
					end
				end
			end
			sinkRows[i] = row
		end
		sinkGrid = newGrid(sinkRows, true)
	end
	local function vertAt(uv: UV): number
		local p = pos(grid, uv[1], uv[2])
		local key = string.format("%.4f,%.4f,%.4f", round(p.X, 4) + 0, round(p.Y, 4) + 0, round(p.Z, 4) + 0)
		local at = seenVert[key]
		if at == nil then
			table.insert(vCut, cut(p))
			local drawn = if movedGrid then pos(movedGrid, uv[1], uv[2]) else Vector3.zero
			if sinkGrid then
				p += pos(sinkGrid, uv[1], uv[2])
			end
			local up = 0
			if tankLift then
				local lift = pos(tankLift, uv[1], uv[2])
				p += lift
				up = lift.Z
			end
			-- (...and the shoulder line never goes in under the sleeve: where its straight line would, it lies
			--  on the sleeve instead, so its edge is a clean line on the shoulder like a sewn seam)
			if drawn.X >= 0.004 and yokeTop then
				local h = yokeTop(math.abs(p.X), p.Y)
				if h and p.Z < h + TOP_YOKE_OVER then
					p = Vector3.new(p.X, p.Y, h + TOP_YOKE_OVER)
				end
			end
			table.insert(vPos, p)
			at = #vPos
			vUp[at] = up
			seenVert[key] = at
		end
		return at
	end
	for slot, polys in ipairs({ bodyPolys, trimPolys }) do
		for _, poly in ipairs(polys) do
			local vs: { number } = {}
			for _, uv in ipairs(poly) do
				local at = vertAt(uv)
				if #vs == 0 or (at ~= vs[#vs] and at ~= vs[1]) then
					table.insert(vs, at)
				end
			end
			local count = #vs
			local start = fanStart(poly)
			if start ~= 1 and count ~= #poly then
				start = 0
			end
			if start == 0 and count >= 3 then
				-- (round its own middle point: see `fanStart`)
				local mid = vertAt(middle(poly))
				for k = 1, count do
					table.insert(outFaces, mid - 1)
					table.insert(outFaces, vs[k] - 1)
					table.insert(outFaces, vs[k % count + 1] - 1)
					table.insert(outFaces, slot - 1)
				end
			elseif start > 0 then
				for k = 1, count - 2 do
					table.insert(outFaces, vs[start] - 1)
					table.insert(outFaces, vs[(start + k - 1) % count + 1] - 1)
					table.insert(outFaces, vs[(start + k) % count + 1] - 1)
					table.insert(outFaces, slot - 1)
				end
			end
		end
	end
	-- THE COLLAR LIES LEVEL ACROSS THE HOLLOWS (a crew neck): where its line crosses the groove down the middle of the
	-- back, between the traps, or the notch at the base of the throat, the cloth followed the body down into it and the
	-- collar showed a V notch there (Studio 2026-12-22). A real collar is a band pulled tight: it bridges them. So the
	-- height of the edge, and of the binding's far line, is read round the neck, smoothed from above only (never lower
	-- than the cloth already is), and the cloth is lifted to it: between the two lines by both, beyond the binding less
	-- and less out to TOP_NECK_BRIDGE. Not under a singlet: there the cloth stays on the body, as the singlet's straps
	-- and neckline lying over it do. (The ragged strap seen on the 120 kg trained body in the meet kit is the
	-- singlet's own fault: it is the same with no shirt under it, Studio 2026-12-22.)
	if collarAt and not under then
		local at = collarAt
		local onEdge: { { number } }, onBand: { { number } } = {}, {}
		for _, p in ipairs(vPos) do
			local out, theta, below, wide = at(p)
			if below < 0 then
				if math.abs(out) < 2e-3 then
					table.insert(onEdge, { theta, p.Z })
				elseif math.abs(out - wide) < 2e-3 then
					table.insert(onBand, { theta, p.Z })
				end
			end
		end
		if #onEdge >= 16 and #onBand >= 16 then
			-- (the line's level height round the neck, and how far the cloth on it is below that)
			local function liftOf(found: { { number } }): ({ number }, { number })
				local actual = loopFrom(found, 2)
				local target = table.clone(actual)
				for _ = 1, 4 do
					target = loopEven(target, 12)
					for i = 1, LOOP do
						target[i] = math.max(target[i], actual[i])
					end
				end
				local lift = table.create(LOOP, 0)
				for i = 1, LOOP do
					lift[i] = target[i] - actual[i]
				end
				return target, lift
			end
			local levelEdge, liftEdge = liftOf(onEdge)
			local levelBand, liftBand = liftOf(onBand)
			local reach = TOP_NECK_BRIDGE * tf
			for i, p in ipairs(vPos) do
				local out, theta, below, wide = at(p)
				if below < 0 and out < wide + reach then
					local up
					-- (a point ON either line goes exactly to the line's level: a hollow one point wide lies between two
					--  of the directions the line is read at, and was only half lifted)
					if math.abs(out) < 2e-3 then
						up = loopAt(levelEdge, theta) - p.Z
					elseif math.abs(out - wide) < 2e-3 then
						up = loopAt(levelBand, theta) - p.Z
					elseif out <= wide then
						local t = math.clamp(out / wide, 0, 1)
						up = loopAt(liftEdge, theta) * (1 - t) + loopAt(liftBand, theta) * t
					else
						up = loopAt(liftBand, theta) * smooth(1 - (out - wide) / reach)
					end
					if up > 1e-4 then
						vPos[i] = p + Vector3.new(0, 0, up)
					end
				end
			end
		end
	end
	-- THE CHEST NEVER COMES THROUGH BESIDE THE SLEEVE (2026-12-23, trained 83 and 120 kg in a real squat: white specks of
	-- skin on the front of each shoulder). Under the sleeve the cloth lies deeper (TOP_SUNK), and a trained chest came up
	-- to 0.02 through it there: covered while the arms hang, bare once they turn back to hold a bar.
	if seam then
		liftOffSkin(vPos, outFaces, pUpper, cy, zPit - 0.15 * tf, TOP_SKIN_CLEAR)
	end
	-- THE EDGES TURN IN TO THE SKIN: every open edge (the collar, a tank's armholes, the hem) gets a strip from the edge
	-- in toward the body's middle line, so an opening shows the cloth's thickness and never a see-through paper edge.
	local edgeUse: { [number]: number } = {}
	local edgeFace: { [number]: { number } } = {}
	local nPts = #vPos
	for f = 1, #outFaces, 4 do
		local ids = { outFaces[f], outFaces[f + 1], outFaces[f + 2] }
		for e = 1, 3 do
			local a, b, c = ids[e], ids[e % 3 + 1], ids[(e + 1) % 3 + 1]
			local key = math.min(a, b) * nPts + math.max(a, b)
			edgeUse[key] = (edgeUse[key] or 0) + 1
			edgeFace[key] = { a, b, c, outFaces[f + 3] }
		end
	end
	local lipOf: { [number]: number } = {}
	local function lipPoint(i: number, depth: number, drop: number): number
		local have = lipOf[i]
		if have == nil then
			local p = vPos[i + 1]
			if tank and drop > 0 then
				-- (A TANK'S EDGES TURN STRAIGHT IN TO THE BODY, whichever way the body faces there. Turned in toward
				--  the body's middle line, as a collar's is, the strip at a strap's OUTER edge on top of the shoulder
				--  ran sideways under the strap: seen from the side the strap's edge stood off the shoulder with
				--  daylight under it, user 2026-12-22 "flared". Straight in, it ends under the skin all the way.)
				table.insert(vPos, p + deeper(p) * (TOP_EASE + (vUp[i + 1] or 0) + 0.035))
			else
				local inward = Vector3.new(-p.X, cy - p.Y, 0)
				local reach = math.min(depth, inward.Magnitude * 0.9)
				table.insert(vPos, p + (if inward.Magnitude > 1e-6 then inward.Unit * reach else Vector3.zero) - Vector3.new(0, 0, drop))
			end
			have = #vPos - 1
			lipOf[i] = have
		end
		return have
	end
	local lipSource: { [number]: number } = {} -- (a lip point follows what its edge point follows)
	for key, count in pairs(edgeUse) do
		if count == 1 then
			local e = edgeFace[key]
			local a, b, c, colour = e[1], e[2], e[3], e[4]
			local pa, pb = vPos[a + 1], vPos[b + 1]
			local hem = math.abs(pa.Z - zHem) < 1e-4 and math.abs(pb.Z - zHem) < 1e-4
			-- (under a singlet some faces are cut smaller than their neighbours: where a small face's side lies along
			--  a whole one's, the side counts once here without being an open edge. Open edges lie on a cut.)
			local open = hem or ((vCut[a + 1] or 1) < 3e-3 and (vCut[b + 1] or 1) < 3e-3)
			if open and not (hem and under) then -- (a hem under a singlet is never seen)
				-- (the cloth's own stand-off there, plus a little: the strip ends just under the skin)
				local depth = if hem then 0.03 elseif under then fit + 0.02 else TOP_EASE + TOP_LIP * tf
				local la, lb = lipPoint(a, depth, if hem then -0.012 else 0.015), lipPoint(b, depth, if hem then -0.012 else 0.015)
				lipSource[la], lipSource[lb] = a, b
				-- (the triangle's own winding runs a -> b with c on the cloth's side: the strip continues it over the edge)
				for _, tri in ipairs({ { b, a, la }, { b, la, lb } }) do
					table.insert(outFaces, tri[1])
					table.insert(outFaces, tri[2])
					table.insert(outFaces, tri[3])
					table.insert(outFaces, colour)
				end
			end
		end
	end
	-- (the binding stands a little proud of the cloth, a rolled edge)
	local rolled: { [number]: boolean } = {}
	for f = 1, #outFaces, 4 do
		if outFaces[f + 3] == 1 then
			for e = 0, 2 do
				local i = outFaces[f + e]
				if not rolled[i] and lipSource[i] == nil then
					rolled[i] = true
					local p = vPos[i + 1]
					local out = Vector3.new(p.X, p.Y - cy, 0)
					if out.Magnitude > 1e-6 then
						vPos[i + 1] = p + out.Unit * SHIRT_ROLL
					end
				end
			end
		end
	end
	-- THE INSIDE NEAR THE HEM (a loose top only): the cloth's faces there again, turned inward, on their own points.
	if not under then
		local copyOf: { [number]: number } = {}
		local function copied(i: number): number
			local c = copyOf[i]
			if c == nil then
				table.insert(vPos, vPos[i + 1])
				c = #vPos - 1
				copyOf[i] = c
				lipSource[c] = lipSource[i] or i
			end
			return c
		end
		for f = 1, #outFaces, 4 do
			local a, b, c = outFaces[f], outFaces[f + 1], outFaces[f + 2]
			if math.max(vPos[a + 1].Z, vPos[b + 1].Z, vPos[c + 1].Z) < zHem + TOP_INSIDE then
				table.insert(outFaces, copied(a))
				table.insert(outFaces, copied(c))
				table.insert(outFaces, copied(b))
				table.insert(outFaces, outFaces[f + 3])
			end
		end
	end
	-- THE HEM DIPS IN FRONT (2026-12-22), as a real shirt's does; the sides and the back stay up where the shorts are
	-- narrow (TOP_HEM). A level hem that high let the shorts' waistband out below the front of the shirt when the body
	-- bent forward, and a sliver of skin on the untrained 120 kg build. The cloth between the waist and the hem is
	-- drawn down, and out as far as the shorts under it need. (Behind, a dip of 0.05 drew the hem to a point, and the
	-- shorts reach higher there anyway.) A belly that hangs over the hips swings down past the waistband in a bend, skin
	-- and all, so the front reaches just below where it comes to: that is worked out from the body itself.
	local dip = TOP_DIP
	if not under then
		local c, s = math.cos(TOP_BEND), math.sin(TOP_BEND)
		local lowest = 0
		for _, q in ipairs(pUpper) do
			local dy, dz = q.Y - cy, q.Z - waist
			if dy < 0 and math.abs(q.X) < -1.2 * dy then
				local ny, nz = dy * c - dz * s, dz * c + dy * s
				if nz < lowest and math.sqrt(q.X * q.X + ny * ny) > farAt(trunkFar[2], math.atan2(ny, q.X), waist + nz) + 0.09 then
					lowest = nz
				end
			end
		end
		dip = math.clamp(0.12 - lowest / tf - TOP_HEM, TOP_DIP, TOP_DIP_BELLY)
	end
	local dipDown, dipOut = table.create(K, 0), table.create(K, 0)
	local dipTop = if belted then math.min(waist + 0.30 * hf, beltLow) else waist + 0.30 * hf
	if not under then
		for k = 0, K - 1 do
			local c = math.cos(TAU * k / K) -- (1 in front, -1 behind; begun nearer the sides, the dip lay out over the hips)
			dipDown[k + 1] = dip * smooth((c - 0.15) / 0.60) * tf
		end
		for step = 1, 4 do
			local z = zHem - dip * tf * step / 4
			local seat = seatRow(z, 0, 0)
			for k = 1, K do
				if z > zHem - dipDown[k] - 0.02 * hf then
					local p = rows[1][k]
					local own = math.sqrt(p.X * p.X + (p.Y - cy) * (p.Y - cy))
					dipOut[k] = math.max(dipOut[k], if seat[k] > 0 then seat[k] + seatOff(seat[k]) - own else 0)
				end
			end
		end
	end
	local function dipped(p: Vector3, from: Vector3): Vector3
		local w = clamp01((dipTop - from.Z) / (dipTop - zHem))
		local dx, dy = from.X, from.Y - cy
		local far = math.sqrt(dx * dx + dy * dy)
		if under or w <= 0 or far < 1e-6 then
			return p
		end
		local f = ((math.atan2(dy, dx) - FRONT) / TAU * K) % K
		local k0, t = math.floor(f), f % 1
		local function at(list: { number }): number
			return list[k0 % K + 1] * (1 - t) + list[(k0 + 1) % K + 1] * t
		end
		local out = at(dipOut) * w / far
		return p + Vector3.new(dx * out, dy * out, -at(dipDown) * w)
	end
	-- what each point follows, in the game's own frame: over the shorts, what the shorts' own cloth under it follows;
	-- above them the upper body (under a singlet, the singlet's waist blend)
	local waistBlend = WAIST_BLEND * hf
	local joints: { string } = { "LowerTorso", "UpperTorso" }
	local jointNo: { [string]: number } = { LowerTorso = 0, UpperTorso = 1 }
	local helpers: { [string]: any } = {}
	local function numberOf(name: string): number
		if jointNo[name] == nil then
			table.insert(joints, name)
			jointNo[name] = #joints - 1
			helpers[name] = if bottoms and bottoms.helpers then bottoms.helpers[name] else nil
		end
		return jointNo[name]
	end
	-- WHAT THE CLOTH FOLLOWS (Studio 2026-12-23). At the hem it rides the shorts' own cloth: of what that follows, only the
	-- hips and legs, evened out over the cloth round about (point by point the hem came out ragged). Going up it changes
	-- over to the upper body between TOP_RIDE_FROM and TOP_RIDE_TO, ABOVE the hem: while the change lay at the hem, a bend
	-- forward tucked the cloth just above the hem in under the shorts, and they showed over it.
	local SEAT_DIRS, SEAT_ROUND, SEAT_UP, seatStep = 2 * K, 3, 3, 0.03 * hf
	local rawShares: { [number]: { [string]: number } } = {}
	local evenShares: { [number]: { [string]: number } } = {}
	local function sharesRaw(d: number, h: number): { [string]: number }
		local key = h * SEAT_DIRS + d % SEAT_DIRS
		local got = rawShares[key]
		if got == nil then
			got = {}
			local _, tri, u, v = seatAt(TAU * (d % SEAT_DIRS) / SEAT_DIRS, h * seatStep)
			if tri and bottoms then
				for e, w in ipairs({ 1 - u - v, u, v }) do
					local theirs = bottoms.singlet.follow[tri[4][e]]
					for j = 1, #theirs, 2 do
						local name = bottoms.joints[theirs[j] + 1]
						if name == "UpperTorso" or name == "WaistHalf" then
							name = "LowerTorso"
						end
						got[name] = (got[name] or 0) + math.max(w, 0) * theirs[j + 1]
					end
				end
			else
				got.LowerTorso = 1 -- (above the shorts)
			end
			rawShares[key] = got
		end
		return got
	end
	local function sharesEven(d: number, h: number): { [string]: number }
		local key = h * SEAT_DIRS + d % SEAT_DIRS
		local got = evenShares[key]
		if got == nil then
			got = {}
			local total = 0
			for da = -SEAT_ROUND, SEAT_ROUND do
				for dh = -SEAT_UP, SEAT_UP do
					local much = (SEAT_ROUND + 1 - math.abs(da)) * (SEAT_UP + 1 - math.abs(dh))
					total += much
					for name, w in pairs(sharesRaw(d + da, h + dh)) do
						got[name] = (got[name] or 0) + much * w
					end
				end
			end
			for name, w in pairs(got) do
				got[name] = w / total
			end
			evenShares[key] = got
		end
		return got
	end
	local function seatShares(angle: number, z: number): { [string]: number }
		local upper = smooth((z - (waist + rideFrom)) / (rideTo - rideFrom))
		local all: { [string]: number } = { UpperTorso = upper }
		if upper < 1 then
			local d, h = angle / TAU * SEAT_DIRS, z / seatStep
			local d0, h0 = math.floor(d), math.floor(h)
			for a = 0, 1 do
				for b = 0, 1 do
					local much = (1 - upper) * (if a == 1 then d - d0 else 1 - d + d0) * (if b == 1 then h - h0 else 1 - h + h0)
					for name, w in pairs(sharesEven(d0 + a, h0 + b)) do
						all[name] = (all[name] or 0) + much * w
					end
				end
			end
		end
		return all
	end
	local points = table.create(#vPos * 3, 0)
	local follow: { { number } } = table.create(#vPos)
	for i, p in ipairs(vPos) do
		local source = lipSource[i - 1]
		local from = if source then vPos[source + 1] else p
		local at, edge = dipped(p, from), dipped(from, from)
		local row: { number } = {}
		if bottoms and not under and edge.Z < waist + 0.40 * hf then
			-- (never nearer the shorts than half of TOP_SEAT: between the hem and the waist the dip is a straight pull)
			local dx, dy = edge.X, edge.Y - cy
			local own = math.sqrt(dx * dx + dy * dy)
			local far = seatAt(math.atan2(dy, dx), edge.Z)
			local push = if far > 0 then far + 0.5 * seatOff(far) - own else 0
			if push > 0 and own > 1e-6 then
				at += Vector3.new(dx * push / own, dy * push / own, 0)
			end
			local shares = seatShares(math.atan2(dy, dx), edge.Z)
			local list = {}
			for name, w in pairs(shares) do
				table.insert(list, { name, w })
			end
			table.sort(list, function(a, b)
				return if a[2] == b[2] then a[1] < b[1] else a[2] > b[2]
			end)
			local total = 0
			for k = 1, math.min(4, #list) do
				total += list[k][2]
			end
			for k = 1, math.min(4, #list) do
				table.insert(row, numberOf(list[k][1]))
				table.insert(row, list[k][2] / total)
			end
		else
			local upper = if under or not bottoms then smooth((from.Z - (waist - waistBlend)) / (2 * waistBlend)) else 1
			if upper > 1e-3 then
				table.insert(row, 1)
				table.insert(row, upper)
			end
			if 1 - upper > 1e-3 then
				table.insert(row, 0)
				table.insert(row, 1 - upper)
			end
		end
		points[i * 3 - 2], points[i * 3 - 1], points[i * 3] = -at.X, at.Z, at.Y
		follow[i] = row
	end
	-- WHAT THE SHIRT HIDES IS NOT DRAWN: the shorts' waistband lies wholly under the shirt, 0.026 below it, and in a hard
	-- twist or bend of a heavy body slivers of it came through (Studio 2026-12-23). The shorts are handed back without
	-- what lies more than TOP_TUCK above the hem, front dip included; the skin there is never bare, the hips
	-- wear the cloth's colour (MuscleWear). The caller draws this piece instead of the whole shorts.
	local tucked: { points: { number }, faces: { number }, colours: { string }, follow: { { number } } }? = nil
	if bottoms and not under then
		local whole = bottoms.singlet
		local count = #whole.points // 3
		local over = table.create(count, 0) -- (how far above the line each point lies)
		for i = 1, count do
			local x, y = -whole.points[i * 3 - 2], whole.points[i * 3] - cy
			local f = ((math.atan2(y, x) - FRONT) / TAU * K) % K
			local k0, t = math.floor(f), f % 1
			local down = dipDown[k0 % K + 1] * (1 - t) + dipDown[(k0 + 1) % K + 1] * t
			over[i] = whole.points[i * 3 - 1] - (zHem - down + TOP_TUCK * tf)
		end
		local pts: { number }, fcs: { number }, rides: { { number } } = {}, {}, {}
		local newId: { [number]: number } = {}
		local function keep(id: number): number
			if newId[id] == nil then
				for c = 2, 0, -1 do
					table.insert(pts, whole.points[id * 3 - c])
				end
				table.insert(rides, whole.follow[id])
				newId[id] = #rides - 1
			end
			return newId[id]
		end
		-- (the point where the edge from a shown point to a hidden one crosses the line; it follows what the shown one does)
		local function cutAt(shown: number, hidden: number): number
			local key = shown * (count + 1) + hidden + count
			if newId[key] == nil then
				local t = over[shown] / (over[shown] - over[hidden])
				for c = 2, 0, -1 do
					local p, q = whole.points[shown * 3 - c], whole.points[hidden * 3 - c]
					table.insert(pts, p + (q - p) * t)
				end
				table.insert(rides, whole.follow[shown])
				newId[key] = #rides - 1
			end
			return newId[key]
		end
		for f = 1, #whole.faces, 4 do
			local ring: { number } = {}
			for e = 0, 2 do
				local a, b = whole.faces[f + e] + 1, whole.faces[f + (e + 1) % 3] + 1
				if over[a] <= 0 then
					table.insert(ring, keep(a))
				end
				if (over[a] < 0) ~= (over[b] < 0) and over[a] ~= 0 and over[b] ~= 0 then
					table.insert(ring, if over[a] < 0 then cutAt(a, b) else cutAt(b, a))
				end
			end
			for e = 3, #ring do
				for _, id in ipairs({ ring[1], ring[e - 1], ring[e], whole.faces[f + 3] }) do
					table.insert(fcs, id)
				end
			end
		end
		tucked = { points = pts, faces = fcs, colours = whole.colours, follow = rides }
	end
	return {
		singlet = { points = points, faces = outFaces, colours = order, follow = follow },
		joints = joints,
		helpers = helpers,
		bottoms = tucked,
	}
end

return MuscleGearFit
