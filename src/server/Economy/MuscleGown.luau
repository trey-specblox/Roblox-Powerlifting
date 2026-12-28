--!strict
--[[
	MuscleGown
	Server / Economy

	A DRESS on any muscle body (Brunhild's set, References/Brunhild Study.md "Second look"; approved by the user 2026-12-25
	from art/ui/women/brunhild_outfits_03.png). Her two sets of gear before it were turned down: "just looks like a recolor of
	the sun wukong", then "it just looks like its glued on ... not even pretty for a female audience". So here:

	  * THE PATTERN IS IN THE CLOTH: the fitted singlet, shirt, sleeves and wraps keep their smooth shape, nothing is stuck on
	    them; each takes its place in a drawn garment picture (`cover`), so the drawing follows the seams on every body.
	  * ONLY REAL PARTS OF A DRESS STAND OUT: a skirt (`skirt`: petals, crystal panels, feathers or tulle), sleeves (`puff`; `cap` =
	    crystals or feathers over a short sleeve; `long`), a satin bow (inside `skirt`), a collar or a fur one, boots (`boot`).

	Left and right are always the same: a picture holds half a figure, from the middle of the front to the middle of the back.
	Everything returns a piece for MuscleGear and what each triangle reads from the picture ("At", three places in it).
	PERFORMANCE: made once per body, then copied (MuscleWear), as every skinned piece. The whole dress is about 12,000 triangles.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local MuscleGear = require(script.Parent:WaitForChild("MuscleGear"))

local MuscleGown = {}

type Rect = { number } -- u from, v from, u to, v to
export type Frame = { at: Vector3, down: Vector3, front: Vector3, outer: Vector3 }
export type Look = GearSkinConfig.Gown
export type Made = { piece: MuscleGear.Piece, reads: { { any } } }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function pointsOf(piece: MuscleGear.Piece): { Vector3 }
	local out = table.create(#piece.points // 3, Vector3.zero)
	for i = 1, #piece.points // 3 do
		out[i] = Vector3.new(piece.points[i * 3 - 2], piece.points[i * 3 - 1], piece.points[i * 3])
	end
	return out
end

-- A mesh being made.
local function newMesh()
	local points: { number }, faces: { number }, follow: { { number } }, reads: { { any } } = {}, {}, {}, {}
	local places: { Vector3 } = {}
	local mesh = {}
	function mesh.point(p: Vector3, ride: { number }): number
		table.insert(points, p.X)
		table.insert(points, p.Y)
		table.insert(points, p.Z)
		table.insert(follow, ride)
		table.insert(places, p)
		return #places - 1
	end
	-- (`out`: the side it is seen from; each corner with its place in the picture)
	function mesh.triangle(a: number, b: number, c: number, out: Vector3, ua: number, va: number, ub: number, vb: number, uc: number, vc: number)
		local n = (places[b + 1] - places[a + 1]):Cross(places[c + 1] - places[a + 1])
		if n.Magnitude < 1e-9 then
			return
		end
		if n:Dot(out) < 0 then
			b, c, ub, vb, uc, vc = c, b, uc, vc, ub, vb
		end
		for _, x in ipairs({ a, b, c, 0 }) do
			table.insert(faces, x)
		end
		table.insert(reads, { "At", ua, va, ub, vb, uc, vc })
	end
	-- A sheet of rows: ids[row][column], uv(row, column), out(row, column) = its outside there
	function mesh.sheet(ids: { { number } }, closed: boolean, uv: (number, number) -> (number, number), out: (number, number) -> Vector3)
		for r = 1, #ids - 1 do
			local wide = #ids[r]
			for c = 1, if closed then wide else wide - 1 do
				local d = c % wide + 1
				-- (`d` only wraps for a closed one: its picture place is asked for as wide + 1)
				local ua, va = uv(r, c)
				local ub, vb = uv(r, c + 1)
				local uc, vc = uv(r + 1, c + 1)
				local ud, vd = uv(r + 1, c)
				local o = out(r, c)
				mesh.triangle(ids[r][c], ids[r][d], ids[r + 1][d], o, ua, va, ub, vb, uc, vc)
				mesh.triangle(ids[r][c], ids[r + 1][d], ids[r + 1][c], o, ua, va, uc, vc, ud, vd)
			end
		end
	end
	function mesh.done(): Made
		return { piece = { points = points, faces = faces, colours = { "Lava" }, follow = follow }, reads = reads }
	end
	return mesh
end

local function inRect(rect: Rect, u: number, v: number): (number, number)
	return rect[1] + (rect[3] - rect[1]) * math.clamp(u, 0, 1), rect[2] + (rect[4] - rect[2]) * math.clamp(v, 0, 1)
end

--------------------------------------------------------------------------------------------------------------------------
-- A FITTED PIECE IN ITS DRAWN PICTURE. The shape is not touched. `spotsOf`: colour name -> a flat spot of the picture instead.
-- (`belt`, a singlet: the heights the belt covers, low and high; its picture is 0.8 above the belt's middle, the rest below)
function MuscleGown.cover(piece: MuscleGear.Piece, frame: Frame, rect: Rect, spotsOf: { [string]: { number } }, belt: { number }?, sweet: { share: number, spot: { number } }?,
	ends: number?): Made
	local P = pointsOf(piece)
	local top, bottom = math.huge, -math.huge
	local z0, z1, widest = math.huge, -math.huge, 0
	for _, p in ipairs(P) do
		local d = p - frame.at
		local y = d:Dot(frame.down)
		top, bottom = math.min(top, y), math.max(bottom, y)
		z0, z1 = math.min(z0, d:Dot(frame.front)), math.max(z1, d:Dot(frame.front))
		widest = math.max(widest, math.abs(d:Dot(frame.outer)))
	end
	local middle = if belt then (z0 + z1) / 2 else 0
	local waist = if belt then (frame.at.Y - (belt[1] + belt[2]) / 2) else bottom
	local function place(p: Vector3): (number, number)
		local d = p - frame.at
		local y = d:Dot(frame.down)
		local a = math.atan2(math.abs(d:Dot(frame.outer)), d:Dot(frame.front) - middle)
		local v = if belt == nil then (y - top) / (bottom - top)
			elseif y < waist then 0.8 * (y - top) / (waist - top) else 0.8 + 0.2 * (y - waist) / math.max(bottom - waist, 0.01)
		return a / math.pi, v
	end
	local all, faces: { number }, reads: { { any } } = piece.faces, {}, {}
	-- (`ends`: nothing of it below this height, where another piece takes over. And EVERY FACE ONCE: at an elbow and a knee the plain
	--  cloth has each face a second time, turned round; a dress is drawn from both sides already, and the twins fought over which was
	--  seen: a line across the knee, and a sheer sleeve twice as thick below the elbow, Studio 2026-12-25)
	local had: { [string]: boolean } = {}
	local function twin(a: number, b: number, c: number): boolean
		local keys = { tostring(P[a + 1]), tostring(P[b + 1]), tostring(P[c + 1]) }
		table.sort(keys)
		local key = table.concat(keys, "|")
		local before = had[key] == true
		had[key] = true
		return before
	end
	for f = 1, #all, 4 do
		if twin(all[f], all[f + 1], all[f + 2]) then
			continue
		end
		if ends == nil or math.max((P[all[f] + 1] - frame.at):Dot(frame.down), (P[all[f + 1] + 1] - frame.at):Dot(frame.down), (P[all[f + 2] + 1] - frame.at):Dot(frame.down)) < ends then
			table.move(all, f, f + 3, #faces + 1, faces)
		end
	end
	for f = 1, #faces, 4 do
		local name = piece.colours[faces[f + 3] + 1]
		local a, b, c = P[faces[f] + 1], P[faces[f + 1] + 1], P[faces[f + 2] + 1]
		local spot = spotsOf[name]
		if spot and sweet then
			-- (the binding at the bust is the blouse's: the dress ends below it in a heart)
			local m = (a + b + c) / 3 - frame.at
			if m:Dot(frame.front) > middle and math.abs(m:Dot(frame.outer)) < widest * sweet.share and m:Dot(frame.down) < waist * 0.6 then
				spot = sweet.spot
			end
		end
		if spot then
			reads[#reads + 1] = { "At", spot[1], spot[2], spot[1], spot[2], spot[1], spot[2] }
		else
			local ua, va = place(a)
			local ub, vb = place(b)
			local uc, vc = place(c)
			ua, va = inRect(rect, ua, va)
			ub, vb = inRect(rect, ub, vb)
			uc, vc = inRect(rect, uc, vc)
			reads[#reads + 1] = { "At", ua, va, ub, vb, uc, vc }
		end
		faces[f + 3] = 0
	end
	return { piece = { points = piece.points, faces = faces, colours = { "Lava" }, follow = piece.follow, on = piece.on }, reads = reads }
end

--------------------------------------------------------------------------------------------------------------------------
-- FUR ON A FITTED PIECE (the Santa set, 2026-12-27, picture art/ui/winter/santa_concept_01.png): soft rolls round its openings, and
-- down the front of a singlet a flat strip with gold buttons. Part of the same mesh, riding on the same joints as the cloth under it.
local ROLL = 7

-- (what a point rides on, from a few others with shares)
local function mixRide(rows: { { number } }, shares: { number }): { number }
	local sum: { [number]: number }, all = {}, 0
	for i, row in ipairs(rows) do
		for k = 1, #row, 2 do
			sum[row[k]] = (sum[row[k]] or 0) + row[k + 1] * shares[i]
			all += row[k + 1] * shares[i]
		end
	end
	local list = {}
	for joint, share in pairs(sum) do
		table.insert(list, { joint, share })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local out: { number } = {}
	for i = 1, math.min(4, #list) do
		table.insert(out, list[i][1])
		table.insert(out, list[i][2] / math.max(all, 1e-6))
	end
	return out
end

-- (one opening: a ring of places with the way out of the cloth there, from the faces round it)
type Spot = { p: Vector3, n: Vector3, w: number, ride: { number } }
local function ringOf(spots: { Spot }, axis: Vector3, count: number): { Spot }?
	local middle, all = Vector3.zero, 0
	for _, s in ipairs(spots) do
		middle += s.p * s.w
		all += s.w
	end
	middle /= math.max(all, 1e-6)
	local x = (if math.abs(axis.X) > 0.7 then Vector3.zAxis else Vector3.xAxis)
	x = (x - axis * x:Dot(axis)).Unit
	local y = axis:Cross(x)
	-- (round the middle of the opening itself, not of its cloth)
	local sums: { { p: Vector3, n: Vector3, w: number, best: number, ride: { number } } } = {}
	for i = 1, count do
		sums[i] = { p = Vector3.zero, n = Vector3.zero, w = 0, best = 0, ride = {} }
	end
	for _, s in ipairs(spots) do
		local d = s.p - middle
		local t = math.atan2(d:Dot(y), d:Dot(x)) / (2 * math.pi) * count
		for k = math.floor(t - 0.8), math.ceil(t + 0.8) do
			local near = math.max(0, 1 - math.abs(t - k) / 1.6) * s.w
			local at = sums[k % count + 1]
			at.p += s.p * near
			at.n += s.n * near
			at.w += near
			if near > at.best then
				at.best, at.ride = near, s.ride
			end
		end
	end
	local ring: { Spot } = {}
	local seen = 0
	for i = 1, count do
		if sums[i].w > 0 then
			seen += 1
		end
	end
	if seen < count * 0.7 then
		return nil
	end
	for i = 1, count do
		-- (a gap: from the nearest places on both sides)
		local a, b = i, i
		local before, after = 0, 0
		while sums[a].w == 0 do
			a = (a - 2) % count + 1
			before += 1
		end
		while sums[b].w == 0 do
			b = b % count + 1
			after += 1
		end
		local k = if before + after == 0 then 0 else before / (before + after)
		ring[i] = { p = (sums[a].p / sums[a].w):Lerp(sums[b].p / sums[b].w, k), n = (sums[a].n / sums[a].w):Lerp(sums[b].n / sums[b].w, k), w = 1,
			ride = mixRide({ sums[a].ride, sums[b].ride }, { 1 - k + 0.001, k }) }
	end
	for _ = 1, 3 do
		local last = table.clone(ring)
		for i = 1, count do
			local a, m, b = last[(i - 2) % count + 1], last[i], last[i % count + 1]
			ring[i] = { p = (a.p + m.p * 2 + b.p) / 4, n = (a.n + m.n * 2 + b.n) / 4, w = 1, ride = mixRide({ a.ride, m.ride, b.ride }, { 1, 2, 1 }) }
		end
	end
	return ring
end

-- (a roll lying on that ring: `wide` along the cloth, `high` off it)
local function furRoll(mesh: any, ring: { Spot }, wide: number, high: number, rect: Rect)
	local count = #ring
	local rows: { { number } } = {}
	local outs: { { Vector3 } } = {}
	for r = 0, ROLL do
		rows[r + 1], outs[r + 1] = {}, {}
	end
	for i, spot in ipairs(ring) do
		local along = (ring[i % count + 1].p - ring[(i - 2) % count + 1].p).Unit
		local n = (spot.n - along * spot.n:Dot(along)).Unit
		local side = along:Cross(n)
		for r = 0, ROLL do
			local b = 2 * math.pi * r / ROLL
			local soft = 1 + 0.10 * math.sin(i * 2.4 + r * 1.7) + 0.07 * math.sin(i * 5.1 - r * 2.9)
			local way = side * math.cos(b) * wide + n * math.sin(b) * high
			rows[r + 1][i] = mesh.point(spot.p + n * high * 0.35 + way * soft, spot.ride)
			outs[r + 1][i] = (side * math.cos(b + math.pi / ROLL) + n * math.sin(b + math.pi / ROLL))
		end
	end
	mesh.sheet(rows, true, function(r, c)
		return inRect(rect, math.abs((c - 1) / count * 6 % 2 - 1), math.abs((r - 1) / ROLL * 2 - 1))
	end, function(r, c)
		return outs[r][c]
	end)
end

-- `made` = the piece already in its picture (`cover`); `kind` "Singlet": its binding (the colour Piping) is under the rolls, and the strip
-- goes from the neck down to the belt. "Knees": one roll round its top.
function MuscleGown.furred(made: Made, piece: MuscleGear.Piece, frame: Frame, kind: string, belt: { number }?, fur: GearSkinConfig.Fur): Made
	local P = pointsOf(piece)
	local mesh = newMesh()
	local none = { 0, 1 }
	local rideOf = function(i: number): { number }
		return if piece.follow then piece.follow[i] else none
	end
	local open: { { spots: { Spot }, axis: Vector3 } } = {}
	local function spotOf(a: number, b: number, c: number): Spot?
		local n = (P[b] - P[a]):Cross(P[c] - P[a])
		if n.Magnitude < 1e-9 then
			return nil
		end
		return { p = (P[a] + P[b] + P[c]) / 3, n = n.Unit, w = n.Magnitude, ride = mixRide({ rideOf(a), rideOf(b), rideOf(c) }, { 1, 1, 1 }) }
	end
	if kind == "Singlet" then
		-- (every opening's binding is a group of faces that touch)
		local edge = (table.find(piece.colours, "Piping") or 0) - 1
		local parent: { [string]: string } = {}
		local function root(k: string): string
			while parent[k] ~= k do
				parent[k] = parent[parent[k]]
				k = parent[k]
			end
			return k
		end
		local faces: { { any } } = {}
		for f = 1, #piece.faces, 4 do
			if piece.faces[f + 3] == edge then
				local a, b, c = piece.faces[f] + 1, piece.faces[f + 1] + 1, piece.faces[f + 2] + 1
				local keys = {}
				for k, i in ipairs({ a, b, c }) do
					local p = P[i]
					local key = string.format("%d,%d,%d", math.round(p.X * 200), math.round(p.Y * 200), math.round(p.Z * 200))
					parent[key] = parent[key] or key
					keys[k] = key
				end
				for k = 2, 3 do
					local x, y = root(keys[1]), root(keys[k])
					if x ~= y then
						parent[x] = y
					end
				end
				table.insert(faces, { a, b, c, keys[1] })
			end
		end
		local groups: { [string]: { Spot } } = {}
		for _, face in ipairs(faces) do
			local spot = spotOf(face[1], face[2], face[3])
			if spot then
				local key = root(face[4])
				groups[key] = groups[key] or {}
				table.insert(groups[key], spot)
			end
		end
		for _, spots in pairs(groups) do
			if #spots >= 24 then
				local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
				for _, s in ipairs(spots) do
					low, high = low:Min(s.p), high:Max(s.p)
				end
				local size, mid = high - low, (high + low) / 2
				-- (an armhole is seen from the side; the neck and the legs from above)
				local arm = mid.Y > frame.at.Y - 1.2 and math.abs(mid.X - frame.at.X) > 0.35 and size.X < size.Z * 1.4
				table.insert(open, { spots = spots, axis = if arm then Vector3.xAxis else Vector3.yAxis })
			end
		end
	else
		local top = math.huge
		for _, p in ipairs(P) do
			top = math.min(top, (p - frame.at):Dot(frame.down))
		end
		local spots = {}
		for f = 1, #piece.faces, 4 do
			local spot = spotOf(piece.faces[f] + 1, piece.faces[f + 1] + 1, piece.faces[f + 2] + 1)
			if spot and (spot.p - frame.at):Dot(frame.down) < top + fur.deep then
				local out = spot.p - frame.at
				out -= frame.down * out:Dot(frame.down)
				if spot.n:Dot(out) > 0 and math.abs(spot.n:Dot(frame.down)) < 0.7 then
					table.insert(spots, spot)
				end
			end
		end
		table.insert(open, { spots = spots, axis = Vector3.yAxis })
	end
	local neck: { Spot }? = nil
	for _, one in ipairs(open) do
		local ring = ringOf(one.spots, one.axis, fur.around)
		if ring then
			furRoll(mesh, ring, fur.wide, fur.high, fur.rect)
			if kind == "Singlet" and one.axis == Vector3.yAxis and ring[1].p.Y > frame.at.Y - 1.2 then
				neck = ring
			end
		end
	end
	if kind == "Singlet" and neck and belt then
		-- THE STRIP: over the cloth's own front, from the neck's lowest point there to the belt
		local from = math.huge
		for _, s in ipairs(neck) do
			if (s.p - frame.at):Dot(frame.front) > 0 and math.abs(s.p.X - frame.at.X) < 0.2 then
				from = math.min(from, s.p.Y)
			end
		end
		local to = belt[2] - 0.05
		local front: { { any } } = {}
		for f = 1, #piece.faces, 4 do
			local a, b, c = piece.faces[f] + 1, piece.faces[f + 1] + 1, piece.faces[f + 2] + 1
			local m = (P[a] + P[b] + P[c]) / 3 - frame.at
			if m:Dot(frame.front) > 0 and math.abs(m.X) < 0.6 and m.Y + frame.at.Y > to - 0.4 then
				table.insert(front, { a, b, c })
			end
		end
		-- (how far out the cloth is at x, y, and what it rides on)
		local function cloth(x: number, y: number): (number?, { number })
			local best: number?, ride = nil, none
			for _, t in ipairs(front) do
				local a, b, c = P[t[1]], P[t[2]], P[t[3]]
				local d = (b.X - a.X) * (c.Y - a.Y) - (c.X - a.X) * (b.Y - a.Y)
				if math.abs(d) > 1e-8 then
					local u = ((x - a.X) * (c.Y - a.Y) - (c.X - a.X) * (y - a.Y)) / d
					local v = ((b.X - a.X) * (y - a.Y) - (x - a.X) * (b.Y - a.Y)) / d
					if u > -0.01 and v > -0.01 and u + v < 1.01 then
						local z = ((a + (b - a) * u + (c - a) * v) - frame.at):Dot(frame.front)
						if best == nil or z > best then
							best, ride = z, mixRide({ rideOf(t[1]), rideOf(t[2]), rideOf(t[3]) }, { math.max(0, 1 - u - v), math.max(0, u), math.max(0, v) })
						end
					end
				end
			end
			return best, ride
		end
		local ROWS, WIDE = 16, 6
		local depth: { { number } }, rides: { { { number } } } = {}, {}
		local whole = from < math.huge and from - to > 0.4
		for r = 0, ROWS do
			local row, ride = {}, {}
			local y = from + (to - from) * r / ROWS
			local last = nil
			for c = 0, WIDE do
				local z, on = cloth(frame.at.X + (c / WIDE * 2 - 1) * fur.strip, y)
				z = z or last
				if z == nil then
					whole = false
					z = 0
				end
				last = z
				row[c + 1], ride[c + 1] = z :: number, on
			end
			depth[r + 1], rides[r + 1] = row, ride
		end
		if whole then
			-- (fur bridges the groove between the chest muscles)
			for _ = 1, 3 do
				local was = {}
				for r = 1, ROWS + 1 do
					was[r] = table.clone(depth[r])
				end
				for r = 1, ROWS + 1 do
					for c = 1, WIDE + 1 do
						local up, low = was[math.max(1, r - 1)][c], was[math.min(ROWS + 1, r + 1)][c]
						local left, right = was[r][math.max(1, c - 1)], was[r][math.min(WIDE + 1, c + 1)]
						depth[r][c] = math.max(was[r][c], (up + low + left + right) / 4)
					end
				end
			end
			local function off(c: number): number
				local x = c / WIDE * 2 - 1
				return fur.high * 0.95 * math.sqrt(math.max(0, 1 - x ^ 4)) - 0.02
			end
			local ids: { { number } } = {}
			for r = 0, ROWS do
				ids[r + 1] = {}
				for c = 0, WIDE do
					local edge = if c == 0 or c == WIDE then 0.10 * math.sin(r * 2.1 + c) else 0
					local bump = 1 + 0.10 * math.sin(r * 2.4 + c * 1.7)
					ids[r + 1][c + 1] = mesh.point(Vector3.new(frame.at.X + (c / WIDE * 2 - 1) * fur.strip * (1 + edge), from + (to - from) * r / ROWS, frame.at.Z)
						+ frame.front * (depth[r + 1][c + 1] + off(c) * bump), rides[r + 1][c + 1])
				end
			end
			mesh.sheet(ids, false, function(r, c)
				return inRect(fur.rect, math.abs((r - 1) / ROWS * 3 % 2 - 1), (c - 1) / WIDE)
			end, function()
				return frame.front
			end)
			-- the buttons
			for _, share in ipairs({ 0.24, 0.53, 0.82 }) do
				local r = share * ROWS + 1
				local r0 = math.floor(r)
				local z = depth[r0][WIDE // 2 + 1] * (1 - (r - r0)) + depth[r0 + 1][WIDE // 2 + 1] * (r - r0) + off(WIDE // 2) - 0.01
				local at = Vector3.new(frame.at.X, from + (to - from) * share, frame.at.Z) + frame.front * z
				local ride = rides[r0][WIDE // 2 + 1]
				local rows: { { number } } = {}
				local SHAPE = { { 1.0, 0 }, { 1.0, 0.35 }, { 0.80, 0.52 }, { 0.72, 0.44 }, { 0.40, 0.56 }, { 0.01, 0.60 } }
				for k, s in ipairs(SHAPE) do
					rows[k] = {}
					for c = 0, 11 do
						local a = 2 * math.pi * c / 12
						rows[k][c + 1] = mesh.point(at + (Vector3.new(math.cos(a), math.sin(a), 0) * s[1] + frame.front * s[2]) * fur.button, ride)
					end
				end
				mesh.sheet(rows, true, function()
					return fur.gold[1], fur.gold[2]
				end, function(k, c)
					local a = 2 * math.pi * (c - 0.5) / 12
					return Vector3.new(math.cos(a), math.sin(a), 0) * (if k == 1 then 1 else 0.2) + frame.front * (if k == 1 then 0.1 else 1)
				end)
			end
		end
	end
	-- (all in one mesh)
	local extra = mesh.done()
	local count = #made.piece.points // 3
	local points, faces, follow, reads = table.clone(made.piece.points), table.clone(made.piece.faces), nil :: { { number } }?, table.clone(made.reads)
	table.move(extra.piece.points, 1, #extra.piece.points, #points + 1, points)
	for f = 1, #extra.piece.faces, 4 do
		for k = 0, 2 do
			table.insert(faces, extra.piece.faces[f + k] + count)
		end
		table.insert(faces, 0)
	end
	table.move(extra.reads, 1, #extra.reads, #reads + 1, reads)
	if made.piece.follow then
		local list = table.clone(made.piece.follow)
		table.move(extra.piece.follow :: any, 1, #(extra.piece.follow :: any), #list + 1, list)
		follow = list
	end
	return { piece = { points = points, faces = faces, colours = made.piece.colours, follow = follow, on = made.piece.on }, reads = reads }
end

--------------------------------------------------------------------------------------------------------------------------
-- How far the shape reaches round an axis: rows of `around` directions, `y0` to `y1` down from frame.at.
type Shape = { read: (turn: number, y: number) -> number, cx: (y: number) -> number, cz: (y: number) -> number }
local function shapeOf(P: { Vector3 }, frame: Frame, y0: number, y1: number, rows: number, around: number, own: boolean): Shape
	local sums: { { number } } = {}
	for r = 0, rows do
		sums[r] = { math.huge, -math.huge, math.huge, -math.huge }
	end
	local flat: { { number } } = {}
	for _, p in ipairs(P) do
		local d = p - frame.at
		local r = (d:Dot(frame.down) - y0) / (y1 - y0) * rows
		if r > -1 and r < rows + 1 then
			local x, z = d:Dot(frame.outer), d:Dot(frame.front)
			table.insert(flat, { r, x, z })
			for q = math.max(0, math.floor(r)), math.min(rows, math.ceil(r)) do
				local s = sums[q]
				s[1], s[2], s[3], s[4] = math.min(s[1], x), math.max(s[2], x), math.min(s[3], z), math.max(s[4], z)
			end
		end
	end
	local function middle(q: number, k: number): number
		local s = sums[q]
		return if s[1] == math.huge or not (own or k == 3) then 0 else (s[k] + s[k + 1]) / 2
	end
	local far: { { number } } = {}
	for r = 0, rows do
		far[r] = table.create(around, 0)
	end
	for _, one in ipairs(flat) do
		for q = math.max(0, math.floor(one[1])), math.min(rows, math.ceil(one[1])) do
			local x, z = one[2] - middle(q, 1), one[3] - middle(q, 3)
			local turn = math.atan2(x, z) / (2 * math.pi) * around
			local size = math.sqrt(x * x + z * z)
			for k = math.floor(turn - 1.2), math.ceil(turn + 1.2) do
				far[q][k % around + 1] = math.max(far[q][k % around + 1], size)
			end
		end
	end
	for q = 0, rows do
		-- (holes filled from beside them, then evened out; never further in than the shape)
		for _ = 1, 3 do
			local last = table.clone(far[q])
			for k = 1, around do
				far[q][k] = math.max(last[k], (last[(k - 2) % around + 1] + last[k] * 2 + last[k % around + 1]) / 4)
			end
		end
	end
	local function between(y: number, get: (number) -> number): number
		local r = math.clamp((y - y0) / (y1 - y0) * rows, 0, rows)
		local q = math.min(rows - 1, math.floor(r))
		return get(q) * (1 - (r - q)) + get(q + 1) * (r - q)
	end
	return {
		read = function(turn, y)
			local k = (turn % 1) * around
			local k0 = math.floor(k)
			return between(y, function(q)
				return far[q][k0 % around + 1] * (1 - (k - k0)) + far[q][(k0 + 1) % around + 1] * (k - k0)
			end)
		end,
		cx = function(y)
			return between(y, function(q) return middle(q, 1) end)
		end,
		cz = function(y)
			return between(y, function(q) return middle(q, 3) end)
		end,
	}
end

-- (the piece's points, and points over its faces, so no direction is missed)
local function filled(piece: MuscleGear.Piece): { Vector3 }
	local P = pointsOf(piece)
	local out = table.clone(P)
	for f = 1, #piece.faces, 4 do
		local a, b, c = P[piece.faces[f] + 1], P[piece.faces[f + 1] + 1], P[piece.faces[f + 2] + 1]
		table.insert(out, (a + b + c) / 3)
	end
	return out
end

--------------------------------------------------------------------------------------------------------------------------
-- A SATIN BOW: two puffed loops pinched at the knot, two tails with cut ends. `side`, `up`, `out` = its directions; `size` = one
-- loop's length. `lay(p)` = a tail's point laid where it belongs, with what it rides on.
type Mesh = typeof(newMesh())
local function bow(mesh: Mesh, at: Vector3, side: Vector3, up: Vector3, out: Vector3, size: number, ride: { number }, rect: Rect, tails: number,
	lay: ((Vector3, number) -> (Vector3, { number }))?)
	for _, s in ipairs({ 1, -1 }) do
		local way = (side * s + up * 0.20).Unit
		local tall = out:Cross(way).Unit * s
		if tall:Dot(up) < 0 then
			tall = -tall
		end
		local ROWS, ROUND = 9, 16
		local ids: { { number } } = {}
		local mids: { Vector3 } = {}
		for r = 0, ROWS do
			local q = r / ROWS
			local x = 0.05 + 0.95 * q
			-- (narrow at the knot, full at two thirds, round at the end)
			local full = math.max(0.02, math.sin(math.pi * math.clamp(x, 0, 1) ^ 1.35) ^ 0.62)
			local high = size * (0.10 * (1 - q) + 0.44 * full)
			local deep = size * (0.07 * (1 - q) + 0.21 * full)
			local mid = at + way * size * x + out * size * 0.10 * math.sin(math.pi * q)
			mids[r + 1] = mid
			local row = {}
			for k = 0, ROUND - 1 do
				local a = 2 * math.pi * k / ROUND
				-- (gathers running out from the knot)
				local crease = 1 - 0.20 * (1 - q) ^ 1.5 * (0.5 + 0.5 * math.cos(a * 6)) - 0.10 * (1 - q) * math.abs(math.sin(a * 2))
				row[k + 1] = mesh.point(mid + tall * high * math.sin(a) * crease + out * deep * math.cos(a) * crease, ride)
			end
			ids[r + 1] = row
		end
		mesh.sheet(ids, true, function(r, c)
			local a = (c - 1) / ROUND
			return inRect(rect, (r - 1) / ROWS, 0.03 + 0.5 * math.abs(a * 2 - 1))
		end, function(r, c)
			local a = 2 * math.pi * (c - 0.5) / ROUND
			return tall * math.sin(a) + out * math.cos(a)
		end)
	end
	-- the knot
	do
		local ids: { { number } } = {}
		local r0 = size * 0.17
		for r = 0, 6 do
			local t = math.pi * r / 6
			local row = {}
			for k = 0, 9 do
				local a = 2 * math.pi * k / 10
				row[k + 1] = mesh.point(at + out * size * 0.07 + up * r0 * 1.15 * math.cos(t) + (side * math.cos(a) * r0 + out * math.sin(a) * r0 * 1.05) * math.max(0.02, math.sin(t)) ^ 0.7, ride)
			end
			ids[r + 1] = row
		end
		mesh.sheet(ids, true, function(r, c)
			return inRect(rect, 0.15 + 0.3 * math.abs((c - 1) / 5 - 1), 0.2 + 0.3 * r / 7)
		end, function(r, c)
			local a = 2 * math.pi * (c - 0.5) / 10
			local t = math.pi * (r - 0.5) / 6
			return up * math.cos(t) + (side * math.cos(a) + out * math.sin(a)) * math.sin(t)
		end)
	end
	if tails <= 0 then
		return
	end
	for _, s in ipairs({ 1, -1 }) do
		local ROWS, ACROSS = 9, 6
		local ids: { { number } } = {}
		for r = 0, ROWS do
			local q = r / ROWS
			local row = {}
			for c = 0, ACROSS do
				local u = c / ACROSS * 2 - 1
				local half = size * (0.09 + 0.17 * smooth(q * 1.3))
				-- (the end cut in a swallow's tail)
				local down_ = tails * (q - (if r == ROWS then 0.15 * (1 - math.abs(u)) else 0))
				local p = at - up * down_ + side * (s * (size * 0.10 + tails * 0.30 * q ^ 0.9) + u * half)
				local fold = size * (0.035 * math.cos(u * math.pi * 1.5) * (1 - 0.4 * q) + 0.05)
				local on, rides = p, ride
				if lay then
					on, rides = lay(p, q)
				end
				row[c + 1] = mesh.point(on + out * (fold + 0.02 * s * 0.5), rides)
			end
			ids[r + 1] = row
		end
		mesh.sheet(ids, false, function(r, c)
			return inRect(rect, (c - 1) / ACROSS, 0.55 + 0.45 * (r - 1) / ROWS)
		end, function()
			return out
		end)
	end
end

--------------------------------------------------------------------------------------------------------------------------
--[[
	THE SKIRT: layers of big petals hanging from under the belt, each lying over the next, standing out from the hips and the
	thighs. They ride on the hips above and on the leg on their side below, so they move with a step and lie over the thighs
	when she sits or squats. `singlet` is the fitted garment, `belt` the heights the belt covers (or where one would be).
]]
-- `hip`: where a hip joint is at rest.
function MuscleGown.skirt(singlet: MuscleGear.Piece, joints: { string }, frame: Frame, belt: { number }, look: Look, hip: Vector3): Made?
	local want = look.skirt
	if want == nil then
		return nil
	end
	local at, down, front, outer = frame.at, frame.down, frame.front, frame.outer
	local P = filled(singlet)
	local hem, crotch, legSum, legCount = -math.huge, -math.huge, 0, 0
	for _, p in ipairs(P) do
		local d = p - at
		local y = d:Dot(down)
		hem = math.max(hem, y)
		if math.abs(d:Dot(outer)) < 0.07 then
			crotch = math.max(crotch, y)
		end
	end
	for _, p in ipairs(P) do
		if (p - at):Dot(down) > crotch + 0.05 then
			legSum += math.abs((p - at):Dot(outer))
			legCount += 1
		end
	end
	local legX = if legCount > 0 then legSum / legCount else 0.5
	local top = at.Y - belt[1] - 0.10 -- (its first row lies under the belt)
	local bottom = hem + want.long
	local ROWS = 7
	local shape = shapeOf(P, frame, top, hem, ROWS, 72, false)
	local size = legX / 0.62 -- (a 93 kg lifter's)
	-- (it hangs: never further in than above it, but for the round of the hips)
	local AROUND, LEVELS = 72, 12
	local hang: { { number } } = {}
	for r = 0, LEVELS do
		hang[r] = {}
		for k = 0, AROUND - 1 do
			local y = top + (bottom - top) * r / LEVELS
			local own = shape.read(k / AROUND, math.min(y, hem))
			hang[r][k] = if r == 0 then own else math.max(own, hang[r - 1][k] - 0.012)
		end
		for _ = 1, 6 do
			local last = table.clone(hang[r])
			last[0] = hang[r][0]
			for k = 0, AROUND - 1 do
				hang[r][k] = math.max(last[k], (last[(k - 1) % AROUND] + 2 * last[k] + last[(k + 1) % AROUND]) / 4)
			end
		end
	end
	local index: { [string]: number } = {}
	for i, name in ipairs(joints) do
		index[name] = i - 1
	end
	local cz = shape.cz((top + crotch) / 2)
	local hipDown, hipAhead = (hip - at):Dot(down), (hip - at):Dot(front)
	local room = hipDown - (at.Y - belt[1]) - 0.03 -- (from the hip joint up to the belt's lower edge)
	-- turn: 0 = the middle of the front, 0.25 = her right; t: 0 under the belt, 1 at the lower edge; `off` = off the hanging line
	local function spot(turn: number, t: number, off: number): (Vector3, { number }, Vector3)
		local r = math.clamp(t, 0, 1) * LEVELS
		local r0 = math.min(LEVELS - 1, math.floor(r))
		local k = (turn % 1) * AROUND
		local k0 = math.floor(k)
		local function read(q: number): number
			return hang[q][k0 % AROUND] * (1 - (k - k0)) + hang[q][(k0 + 1) % AROUND] * (k - k0)
		end
		local a = turn * 2 * math.pi
		local ahead = math.cos(a) ^ 2
		local far = read(r0) * (1 - (r - r0)) + read(r0 + 1) * (r - r0) + off
			+ size * (want.sides + (want.flare - want.sides) * ahead) * smooth(t) ^ 0.8
		local way = outer * math.sin(a) + front * math.cos(a)
		local x = far * math.sin(a)
		-- How much of a lifted thigh's turn it takes. With the thigh level (she sits) what was `ahead` of the hip joint stands that
		-- high over it: a flared front taking all of the turn stood up over the belt, a smaller share for all of it came half
		-- through the thighs in scraps, and laid ON a big thigh it is over the belt again, the thigh stands that high itself
		-- (Studio 2026-12-25). So each point's share is the one that folds it away just inside the thigh; the sides and the back show.
		local y = top + (bottom - top) * t
		local under = y - hipDown
		local before = cz + far * math.cos(a) - hipAhead
		local share = 0.92
		if before > 0 and before + under > 0.05 then
			local thigh = cz + shape.read((turn % 1), math.min(y, hem)) * math.cos(a) - hipAhead
			local high = math.min(before, thigh - 0.16 + 0.20 * math.max(0, off), room)
			share = math.clamp((high + under) / (before + under), 0.30, 0.92)
		end
		local leg = smooth(t * (1.10 + 0.9 * math.max(0, math.cos(a)))) * share
		local right = math.clamp(0.5 + x / (legX * 1.1) * 0.5, 0, 1)
		local ride: { number } = {}
		for _, one in ipairs({ { index.LowerTorso, 1 - leg }, { index.RightUpperLeg, leg * right }, { index.LeftUpperLeg, leg * (1 - right) } }) do
			if one[1] and one[2] > 0.01 then
				table.insert(ride, one[1])
				table.insert(ride, one[2])
			end
		end
		return at + front * cz + way * far + down * (top + (bottom - top) * t), ride, way
	end
	local mesh = newMesh()
	for _, layer in ipairs(want.layers) do
		local rect = look.rects[layer.rect]
		if layer.cut == "Tulle" then
			-- (one floating cloth all the way round, gathered at the waist, its lower edge in soft points: `count` of them)
			local ROUND, DOWN = 96, 6
			local ids: { { number } } = {}
			for r = 0, DOWN do
				local q = r / DOWN
				local row = {}
				for c = 0, ROUND - 1 do
					local a = 2 * math.pi * c / ROUND
					local point_ = 0.5 + 0.5 * math.cos(a * layer.count + layer.turn * 2 * math.pi)
					local t = layer.long * q * (1 - 0.13 * (1 - point_) * q)
					local off = layer.out * size + size * (0.045 * math.cos(a * 24) * (0.35 + 0.65 * q) + 0.07 * (point_ - 0.5) * q + 0.10 * math.max(0, q - 0.5) ^ 1.5)
					local p, ride = spot(c / ROUND, t, -0.03 + (0.06 + off) * smooth(t * 5))
					row[c + 1] = mesh.point(p, ride)
				end
				ids[r + 1] = row
			end
			mesh.sheet(ids, true, function(r, c)
				return inRect(rect, math.abs(((c - 1) / ROUND * 4) % 2 - 1), (r - 1) / DOWN)
			end, function(_, c)
				local a = 2 * math.pi * (c - 0.5) / ROUND
				return outer * math.sin(a) + front * math.cos(a)
			end)
			continue
		elseif layer.cut then
			-- (panels with straight sides to a point, a ridge down the middle: cut crystal, or a feather, slimmer and bent a little)
			local feather = layer.cut == "Feather"
			local DOWN = if feather then { 0, 0.22, 0.5, 0.76, 0.92, 1 } else { 0, 0.3, 0.62, 1 }
			local WIDTH = if feather then { 0.62, 0.9, 1, 0.82, 0.45, 0.04 } else { 0.62, 0.86, 1, 0.03 }
			for i = 0, layer.count - 1 do
				local turn = (i + layer.turn) / layer.count
				local half = layer.wide / layer.count
				-- (no two quite the same length)
				local long = layer.long * (1 - 0.10 * (0.5 + 0.5 * math.sin(i * 2.4 + layer.turn * 5)))
				local ids: { { number } } = {}
				for r, q in ipairs(DOWN) do
					local row = {}
					for c = -1, 1 do
						local t = long * q
						local off = layer.out * size + size * ((if c == 0 then 0.055 else 0) * math.sin(math.pi * math.min(1, 0.15 + q * 0.8)) + 0.022 * c * (0.3 + 0.7 * q)
							+ 0.10 * math.max(0, q - 0.4) ^ 1.4)
						local p, ride = spot(turn + c * half * WIDTH[r] + (if feather then 0.10 * half * math.sin(i * 1.9) * q * q else 0), t, -0.03 + (0.06 + off) * smooth(t * 5))
						row[c + 2] = mesh.point(p, ride)
					end
					ids[r] = row
				end
				local way = outer * math.sin(turn * 2 * math.pi) + front * math.cos(turn * 2 * math.pi)
				mesh.sheet(ids, false, function(r, c)
					return inRect(rect, 0.5 + (c - 2) * 0.5 * (if feather then 0.25 + 0.75 * WIDTH[r] else 1), DOWN[r])
				end, function()
					return way - down * 0.05
				end)
			end
			continue
		end
		for i = 0, layer.count - 1 do
			local turn = (i + layer.turn) / layer.count
			local ACROSS, DOWN = 6, 7
			local half = layer.wide / layer.count
			local ids: { { number } } = {}
			for r = 0, DOWN do
				local q = r / DOWN
				-- (the outline: full to two thirds, then round to a soft point)
				local w = if q < 0.62 then 0.70 + 0.30 * smooth(q / 0.62) else math.sqrt(math.max(0, 1 - ((q - 0.62) / 0.38) ^ 2.1)) * (1 - 0.10 * (q - 0.62) / 0.38)
				local row = {}
				for c = 0, ACROSS do
					local u = c / ACROSS * 2 - 1
					local t = layer.long * (q + (if q > 0.62 then -0.02 * u * u else 0))
					-- (cupped like a petal, one side over its neighbour, the tip curling out)
					local off = layer.out * size + size * (0.075 * (1 - u * u) * math.sin(math.pi * math.min(1, q * 0.95 + 0.05)) + 0.030 * u * (0.3 + 0.7 * q) + 0.13 * math.max(0, q - 0.55) ^ 1.6
						+ 0.02 * math.sin(u * 5 + i * 1.7) * q)
					local p, ride = spot(turn + u * half * w, t, -0.03 + (0.06 + off) * smooth(t * 5)) -- (its top edge tucked in under the belt)
					row[c + 1] = mesh.point(p, ride)
				end
				ids[r + 1] = row
			end
			local way = outer * math.sin(turn * 2 * math.pi) + front * math.cos(turn * 2 * math.pi)
			mesh.sheet(ids, false, function(r, c)
				return inRect(rect, (c - 1) / ACROSS, (r - 1) / DOWN)
			end, function()
				return way - down * 0.05
			end)
		end
	end
	if look.bow then
		local most = 0
		for _, layer in ipairs(want.layers) do
			most = math.max(most, layer.out)
		end
		local p, _, way = spot(0.5, 0.10, 0.10 + most * size)
		local ride: { number } = { index.LowerTorso or 0, 1 }
		bow(mesh, p + way * 0.10 * size, outer, -down, way, 0.82 * size, ride, look.rects.Satin, (bottom - top) * 0.80, function(q0: Vector3, q: number)
			-- (a tail lies on the petals under it, whichever way they hang)
			local d = q0 - at
			local t = (d:Dot(down) - top) / (bottom - top)
			local turn = 0.5
			for _ = 1, 2 do
				local s = spot(turn, t, 0.16 + most * size)
				local far = math.max(0.3, ((s - at) - front * cz - down * (s - at):Dot(down)).Magnitude)
				turn = 0.5 - math.asin(math.clamp(d:Dot(outer) / far, -0.9, 0.9)) / (2 * math.pi)
			end
			local s, rides = spot(turn, t, (0.10 + 0.06 * (1 - q)) * size + most * size)
			return s, rides
		end)
	end
	return mesh.done()
end

--------------------------------------------------------------------------------------------------------------------------
-- A PUFF SLEEVE in place of the shirt's own: gathered over the shoulder, full in the middle, gathered again into a gold ribbon with a
-- short frill under it. `sleeve` = the shirt's fitted sleeve, all of it riding the upper arm (joint 0).
function MuscleGown.puff(sleeve: MuscleGear.Piece, frame: Frame, look: Look): Made
	local at, down, front, outer = frame.at, frame.down, frame.front, frame.outer
	local P = filled(sleeve)
	local y0, y1 = math.huge, -math.huge
	for _, p in ipairs(P) do
		local y = (p - at):Dot(down)
		y0, y1 = math.min(y0, y), math.max(y1, y)
	end
	local tall = y1 - y0
	local band = y0 + tall * 0.80
	local shape = shapeOf(P, frame, y0 + tall * 0.12, y1, 8, 32, true)
	local size = tall / 1.0
	local mesh = newMesh()
	local ride = { 0, 1 }
	local ROUND, PLEATS = 44, 11
	local function ring(y: number, share: number, puff: number, pleat: number, wave: number): { number }
		local row = {}
		local cx, cz = shape.cx(y), shape.cz(y)
		for k = 0, ROUND - 1 do
			local a = 2 * math.pi * k / ROUND
			local out = math.sin(a) -- (1 = away from the body)
			-- (less of it under the arm and against the chest)
			local r = (shape.read(k / ROUND, math.max(y, y0 + tall * 0.12)) + puff * (0.62 + 0.38 * math.max(-0.6, out))) * share
			r *= 1 + pleat * math.cos(a * PLEATS)
			row[k + 1] = mesh.point(at + down * (y + wave * math.cos(a * PLEATS)) + outer * (cx + math.sin(a) * r) + front * (cz + math.cos(a) * r), ride)
		end
		return row
	end
	local ids: { { number } } = {}
	local vs: { number } = {}
	local ROWS = 10
	local rise = 0.10 * size
	for r = 0, ROWS do
		local t = r / ROWS
		local e = 1 - (1 - t) ^ 1.7 * (1 - t * 0.2)
		local y = y0 - rise + (band - y0 + rise) * e
		local cap = if t < 0.60 then math.sqrt(1 - (1 - math.max(t, 0.004) / 0.60) ^ 2) else 1
		local full = math.sin(math.pi * math.clamp(e * 0.93 + 0.05, 0, 1)) ^ 0.75
		local gather = 0.010 + 0.038 * math.max(0, e - 0.55) / 0.45 + 0.028 * math.max(0, 0.35 - e) / 0.35
		ids[r + 1] = ring(y, cap, size * (0.02 + 0.17 * full), if r == 0 then 0 else gather, 0)
		vs[r + 1] = e
	end
	local cloth = look.rects.Blouse
	local function outAt(_: number, c: number): Vector3
		local a = 2 * math.pi * (c - 0.5) / ROUND
		return outer * math.sin(a) + front * math.cos(a)
	end
	mesh.sheet(ids, true, function(r, c)
		return inRect(cloth, math.abs((c - 1) / ROUND * 2 - 1), vs[r])
	end, function(r, c)
		return outAt(r, c) - down * (if vs[r] < 0.35 then 1.2 else 0)
	end)
	-- (the shirt's own sleeve stays inside as a lining: no skin ever shows through the top of the shoulder)
	do
		local own = pointsOf(sleeve)
		local inner = {}
		for i, p in ipairs(own) do
			inner[i] = mesh.point(p, ride)
		end
		local u, v = inRect(cloth, 0.5, 0.45)
		for f = 1, #sleeve.faces, 4 do
			local a, b, c = sleeve.faces[f] + 1, sleeve.faces[f + 1] + 1, sleeve.faces[f + 2] + 1
			if (own[a] - at):Dot(down) < y0 + tall * 0.6 then -- (the rest is never seen)
				mesh.triangle(inner[a], inner[b], inner[c], (own[b] - own[a]):Cross(own[c] - own[a]), u, v, u, v, u, v)
			end
		end
	end
	-- the ribbon
	local gold = look.spots.Gold
	local wide = 0.075 * size
	local ribbon = { ring(band - 0.01, 1, 0.012, 0, 0), ring(band, 1, 0.045 * size, 0, 0), ring(band + wide, 1, 0.045 * size, 0, 0), ring(band + wide + 0.01, 1, 0.012, 0, 0) }
	mesh.sheet(ribbon, true, function()
		return gold[1], gold[2]
	end, outAt)
	-- the frill
	local frill = { ring(band + wide, 1, 0.014, 0.008, 0), ring(band + wide + 0.05 * size, 1, 0.045 * size, 0.030, 0), ring(band + wide + 0.115 * size, 1, 0.090 * size, 0.055, 0.012 * size) }
	mesh.sheet(frill, true, function(r, c)
		return inRect(cloth, math.abs((c - 1) / ROUND * 2 - 1), 0.80 + 0.09 * (r - 1))
	end, outAt)
	-- a small bow on the ribbon, outside and a little to the front
	local a = math.rad(58)
	local r = shape.read(a / (2 * math.pi), band) + 0.055 * size
	local way = outer * math.sin(a) + front * math.cos(a)
	bow(mesh, at + down * (band + wide / 2) + outer * (shape.cx(band) + math.sin(a) * r) + front * (shape.cz(band) + math.cos(a) * r), way:Cross(down).Unit, -down, way,
		0.17 * size, ride, look.rects.GoldSatin, 0.20 * size, nil)
	return mesh.done()
end

--------------------------------------------------------------------------------------------------------------------------
-- A CAP SLEEVE: the shirt's short sleeve in the dress's cloth with rows of panels over it, hanging down and out along the arm, all round
-- but under the arm. "Crystal": cut panels, kept low, so a squat's bar lies on cloth. "Feather": from the top of the shoulder down.
function MuscleGown.cap(sleeve: MuscleGear.Piece, frame: Frame, look: Look, cut: string): Made
	local at, down, front, outer = frame.at, frame.down, frame.front, frame.outer
	local P = filled(sleeve)
	local y0, y1 = math.huge, -math.huge
	for _, p in ipairs(P) do
		local y = (p - at):Dot(down)
		y0, y1 = math.min(y0, y), math.max(y1, y)
	end
	local tall = y1 - y0
	local shape = shapeOf(P, frame, y0 + tall * 0.12, y1, 8, 32, true)
	local mesh = newMesh()
	local ride = { 0, 1 }
	local own, ids = pointsOf(sleeve), {}
	for i, p in ipairs(own) do
		ids[i] = mesh.point(p, ride)
	end
	local gold = look.spots.Gold
	for f = 1, #sleeve.faces, 4 do
		local a, b, c = sleeve.faces[f] + 1, sleeve.faces[f + 1] + 1, sleeve.faces[f + 2] + 1
		local function place(p: Vector3): (number, number)
			local d = p - at
			local y = d:Dot(down)
			if sleeve.colours[sleeve.faces[f + 3] + 1] == "Trim" then
				return gold[1], gold[2]
			end
			local turn = math.atan2(d:Dot(outer) - shape.cx(y), d:Dot(front) - shape.cz(y)) / (2 * math.pi)
			return inRect(look.rects.Blouse, math.abs(((turn * 2) + 1) % 2 - 1), (y - y0) / tall)
		end
		local ua, va = place(own[a])
		local ub, vb = place(own[b])
		local uc, vc = place(own[c])
		mesh.triangle(ids[a], ids[b], ids[c], (own[b] - own[a]):Cross(own[c] - own[a]), ua, va, ub, vb, uc, vc)
	end
	local feather = cut == "Feather"
	-- each row: where it begins (share of the sleeve), how long (the same), how far its points stand out, panels, picture
	local ROWS: { { any } } = if feather
		then { { 0.52, 0.86, 0.17, 10, "Petal3" }, { 0.30, 0.76, 0.17, 9, "Petal2" }, { 0.10, 0.66, 0.15, 8, "Petal1" }, { -0.02, 0.46, 0.10, 7, "Petal1" } }
		else { { 0.52, 0.62, 0.20, 7, "Petal2" }, { 0.38, 0.52, 0.26, 6, "Petal3" } }
	local DOWN = if feather then { 0, 0.3, 0.62, 0.86, 1 } else { 0, 0.36, 0.66, 1 }
	local WIDTH = if feather then { 0.55, 0.95, 1, 0.62, 0.04 } else { 0.62, 0.92, 1, 0.03 }
	-- (round the arm from its front, over the outside, to its back; not where the arm meets the chest, or they stand in the dress)
	local FROM, TO = math.rad(-34), math.rad(214)
	for n, row in ipairs(ROWS) do
		local count: number = row[4]
		for i = 0, count - 1 do
			local a = FROM + (TO - FROM) * (i + 0.5) / count
			local half = (TO - FROM) / count * (if feather then 0.68 else 0.60)
			local out = math.max(0.25, math.sin(a)) -- (less of it toward the chest and the back)
			local panel: { { number } } = {}
			for r, q in ipairs(DOWN) do
				local line = {}
				for c = -1, 1 do
					local b = a + c * half * WIDTH[r]
					local y = y0 + tall * (row[1] + row[2] * q)
					-- (the top of the shoulder is round: the first rows lie on it)
					local lie = math.clamp((y - y0) / (tall * 0.40), 0.04, 1)
					local round_ = math.sqrt(1 - (1 - lie) ^ 2)
					local r_ = shape.read(b / (2 * math.pi), math.clamp(y, y0 + tall * 0.12, y1)) * (if lie < 1 then math.max(0.30, round_) else 1)
						+ 0.03 + 0.012 * (#ROWS - n) + tall * row[3] * q ^ 1.3 * out + (if c == 0 then 0.030 else 0) * math.sin(math.pi * math.min(1, 0.1 + q * 0.85)) + 0.010 * c
					line[c + 2] = mesh.point(at + down * y + outer * (shape.cx(y) + math.sin(b) * r_) + front * (shape.cz(y) + math.cos(b) * r_), ride)
				end
				panel[r] = line
			end
			local way = outer * math.sin(a) + front * math.cos(a)
			mesh.sheet(panel, false, function(r, c)
				return inRect(look.rects[row[5]], 0.5 + (c - 2) * 0.5 * (if feather then 0.25 + 0.75 * WIDTH[r] else 1), DOWN[r])
			end, function()
				return way - down * 0.4
			end)
		end
	end
	return mesh.done()
end

--------------------------------------------------------------------------------------------------------------------------
-- A STANDING COLLAR on the blouse's own neckline, with a small gold bow at the throat. `top` = the fitted shirt (its colour `Trim` is
-- the collar's band), `neck` = where the neck joint is. It rides on the chest (joint 0).
function MuscleGown.collar(top: MuscleGear.Piece, neck: Vector3, look: Look): Made?
	local P = pointsOf(top)
	local ROUND = 40
	local far, high = table.create(ROUND, 0), table.create(ROUND, 0)
	local trim = (table.find(top.colours, "Trim") or 0) - 1
	local highest = -math.huge
	for f = 1, #top.faces, 4 do
		if top.faces[f + 3] == trim then
			for k = 0, 2 do
				local p = P[top.faces[f + k] + 1]
				if math.abs(p.Y - neck.Y) < 0.9 and Vector3.new(p.X - neck.X, 0, p.Z - neck.Z).Magnitude < 0.95 then
					local turn = math.atan2(p.X - neck.X, -(p.Z - neck.Z)) / (2 * math.pi) * ROUND
					for q = math.floor(turn), math.ceil(turn) do
						local i = q % ROUND + 1
						local r = Vector3.new(p.X - neck.X, 0, p.Z - neck.Z).Magnitude
						if far[i] == 0 or r < far[i] then
							far[i], high[i] = r, p.Y
						end
					end
					highest = math.max(highest, p.Y)
				end
			end
		end
	end
	local seen = 0
	for i = 1, ROUND do
		if far[i] > 0 then
			seen += 1
		end
	end
	if seen < ROUND * 0.6 then
		return nil
	end
	for _ = 1, 12 do
		local f0, h0 = table.clone(far), table.clone(high)
		for i = 1, ROUND do
			local a, b = (i - 2) % ROUND + 1, i % ROUND + 1
			if f0[i] == 0 then
				if f0[a] > 0 or f0[b] > 0 then
					far[i] = math.max(f0[a], f0[b])
					high[i] = if f0[a] >= f0[b] then h0[a] else h0[b]
				end
			elseif f0[a] > 0 and f0[b] > 0 then
				far[i], high[i] = (f0[a] + 2 * f0[i] + f0[b]) / 4, (h0[a] + 2 * h0[i] + h0[b]) / 4
			end
		end
	end
	local mesh = newMesh()
	local ride = { 0, 1 }
	local tall = 0.15
	local function ring(up: number, off: number): { number }
		local row = {}
		for k = 0, ROUND - 1 do
			local a = 2 * math.pi * k / ROUND
			-- (its top edge nearly level, a little lower in front)
			local low = high[k + 1] - 0.03
			local edge = low + (highest - low) * 0.55 + tall
			row[k + 1] = mesh.point(Vector3.new(neck.X + math.sin(a) * (far[k + 1] + off), low + (edge - low) * up, neck.Z - math.cos(a) * (far[k + 1] + off)), ride)
		end
		return row
	end
	if look.collar == "Fur" then
		-- (a soft roll of fur lying round the neckline, a little fuller in front than behind, where she lies on it)
		local ROLL, FINE = 9, 80
		local rows: { { number } } = {}
		for k = 0, ROLL do
			local b = 2 * math.pi * k / ROLL
			local row = {}
			for c = 0, FINE - 1 do
				local a = 2 * math.pi * c / FINE
				local i = c / FINE * ROUND
				local i0 = math.floor(i)
				local function read(list: { number }): number
					return list[i0 % ROUND + 1] * (1 - (i - i0)) + list[(i0 + 1) % ROUND + 1] * (i - i0)
				end
				local ahead = 0.5 + 0.5 * math.cos(a)
				local fat = (0.105 + 0.045 * ahead) * (1 + 0.12 * math.sin(c * 2.4 + k * 1.7) + 0.08 * math.sin(c * 5.1 - k * 2.9))
				local r = read(far) + 0.10 + 0.03 * ahead + math.cos(b) * fat * 1.15
				row[c + 1] = mesh.point(Vector3.new(neck.X + math.sin(a) * r, read(high) - 0.005 - 0.04 * ahead + math.sin(b) * fat, neck.Z - math.cos(a) * r), ride)
			end
			rows[k + 1] = row
		end
		mesh.sheet(rows, true, function(r, c)
			return inRect(look.rects.GoldSatin, math.abs((c - 1) / FINE * 8 % 2 - 1), math.abs((r - 1) / ROLL * 2 - 1))
		end, function(r, c)
			local a = 2 * math.pi * (c - 0.5) / FINE
			local b = 2 * math.pi * (r - 0.5) / ROLL
			return Vector3.new(math.sin(a), 0, -math.cos(a)) * math.cos(b) + Vector3.yAxis * math.sin(b)
		end)
		return mesh.done()
	end
	local rows = { ring(0, 0.035), ring(0.35, 0.030), ring(0.86, 0.022), ring(0.87, 0.034), ring(1, 0.032), ring(1.0, 0.002), ring(0.4, 0.0) }
	local cloth, gold = look.rects.Blouse, look.spots.Gold
	mesh.sheet(rows, true, function(r, c)
		if r == 4 or r == 5 then
			return gold[1], gold[2]
		end
		return inRect(cloth, math.abs((c - 1) / ROUND * 2 - 1), 0.1 + 0.03 * r)
	end, function(r, c)
		local a = 2 * math.pi * (c - 0.5) / ROUND
		local way = Vector3.new(math.sin(a), 0, -math.cos(a))
		return if r >= 6 then -way elseif r == 5 then Vector3.yAxis else way
	end)
	if look.collar == "Bow" then
		local low = high[1] - 0.03
		bow(mesh, Vector3.new(neck.X, low + 0.05, neck.Z - far[1] - 0.06), Vector3.xAxis, Vector3.yAxis, Vector3.new(0, 0, -1), 0.20, ride, look.rects.GoldSatin, 0.24, nil)
	end
	return mesh.done()
end

--------------------------------------------------------------------------------------------------------------------------
-- A BOOT: the fitted shoe in the dress's colours, and a shaft up the shin with a turned-down cuff. `shin` = the lower leg's own points.
-- The shoe's joints are the foot (0) and the shin (1).
function MuscleGown.boot(shoe: MuscleGear.Piece, shin: { Vector3 }, look: Look): Made
	local P = pointsOf(shoe)
	local collar, floor = -math.huge, math.huge
	for _, p in ipairs(P) do
		collar, floor = math.max(collar, p.Y), math.min(floor, p.Y)
	end
	local mesh = newMesh()
	local ids = {}
	for i, p in ipairs(P) do
		ids[i] = mesh.point(p, if shoe.follow then shoe.follow[i] else { 0, 1 })
	end
	local lowX, highX = math.huge, -math.huge
	for f = 1, #shoe.faces, 4 do
		if shoe.colours[shoe.faces[f + 3] + 1] == "Lace" then
			for k = 0, 2 do
				local x = P[shoe.faces[f + k] + 1].X
				lowX, highX = math.min(lowX, x), math.max(highX, x)
			end
		end
	end
	local toeX, laceHalf = (lowX + highX) / 2, math.max(0.02, (highX - lowX) / 2)
	local spotFor = { Upper = look.spots.Boot, Trim = look.spots.BootTrim, Sole = look.spots.Sole }
	for f = 1, #shoe.faces, 4 do
		local a, b, c = shoe.faces[f] + 1, shoe.faces[f + 1] + 1, shoe.faces[f + 2] + 1
		local name = shoe.colours[shoe.faces[f + 3] + 1]
		local s = spotFor[name] or look.spots.Boot
		if name == "Trim" and math.min(P[a].Y, P[b].Y, P[c].Y) > collar - 0.16 then
			s = look.spots.Boot -- (no band where the shaft begins)
		elseif name == "Lace" then
			-- (the laces go on down the instep)
			local function laced(p: Vector3): (number, number)
				return inRect(look.rects.Boot, 0.24 * math.clamp(math.abs(p.X - toeX) / laceHalf, 0, 1), (collar - p.Y) / 0.55)
			end
			local ua, va = laced(P[a])
			local ub, vb = laced(P[b])
			local uc, vc = laced(P[c])
			mesh.triangle(ids[a], ids[b], ids[c], (P[b] - P[a]):Cross(P[c] - P[a]), ua, va, ub, vb, uc, vc)
			continue
		end
		-- (its own way round: it is already turned out)
		mesh.triangle(ids[a], ids[b], ids[c], (P[b] - P[a]):Cross(P[c] - P[a]), s[1], s[2], s[1], s[2], s[1], s[2])
	end
	local highest = -math.huge
	for _, p in ipairs(shin) do
		highest = math.max(highest, p.Y)
	end
	local tall = math.min((highest - collar) * 0.30, (collar - floor) * 0.80)
	local cx, n = 0, 0
	for _, p in ipairs(shin) do
		if p.Y > collar and p.Y < collar + tall then
			cx += p.X
			n += 1
		end
	end
	cx /= math.max(1, n)
	local frame: Frame = { at = Vector3.new(cx, 0, 0), down = -Vector3.yAxis, front = Vector3.new(0, 0, -1), outer = Vector3.new(if cx >= 0 then 1 else -1, 0, 0) }
	local shape = shapeOf(shin, frame, -(collar + tall + 0.05), -(collar - 0.12), 7, 32, true)
	local ROUND = 36
	local ride = { 1, 1 }
	local function ring(up: number, off: number, wave: number): { number }
		local row = {}
		local y = collar + up
		for k = 0, ROUND - 1 do
			local a = 2 * math.pi * k / ROUND
			local r = shape.read(k / ROUND, -y) + off
			row[k + 1] = mesh.point(Vector3.new(cx, y + wave * math.cos(a * 9), 0) + frame.outer * (shape.cx(-y) + math.sin(a) * r) + frame.front * (shape.cz(-y) + math.cos(a) * r), ride)
		end
		return row
	end
	local function outAt(_: number, c: number): Vector3
		local a = 2 * math.pi * (c - 0.5) / ROUND
		return frame.outer * math.sin(a) + frame.front * math.cos(a)
	end
	local rows = {}
	local LEVELS = 6
	for r = 0, LEVELS do
		rows[r + 1] = ring(-0.10 + (tall + 0.10) * r / LEVELS, 0.050 + 0.012 * r / LEVELS, 0)
	end
	local rect = look.rects.Boot
	mesh.sheet(rows, true, function(r, c)
		return inRect(rect, math.abs(((c - 1) / ROUND * 2 + 1) % 2 - 1), 1 - (r - 1) / LEVELS)
	end, outAt)
	if look.boots == "Fur" then
		local ROLL = 8
		local roll: { { number } } = {}
		for k = 0, ROLL do
			local b = 2 * math.pi * k / ROLL
			local row = ring(tall - 0.05 + 0.105 * math.sin(b), 0.085 + 0.085 * math.cos(b), 0)
			roll[k + 1] = row
		end
		mesh.sheet(roll, true, function(r, c)
			return inRect(look.rects.GoldSatin, math.abs((c - 1) / ROUND * 6 % 2 - 1), math.abs((r - 1) / ROLL * 2 - 1))
		end, function(r, c)
			local b = 2 * math.pi * (r - 0.5) / ROLL
			return outAt(r, c) * math.cos(b) + Vector3.yAxis * math.sin(b)
		end)
		return mesh.done()
	end
	-- the cuff, turned down over the top
	local cuff = { ring(tall - 0.01, 0.004, 0), ring(tall + 0.015, 0.045, 0), ring(tall, 0.080, 0), ring(tall - 0.08, 0.088, 0), ring(tall - 0.14, 0.092, 0.018), ring(tall - 0.135, 0.06, 0.018) }
	local rose, gold = look.spots.BootTrim, look.spots.Gold
	mesh.sheet(cuff, true, function(r)
		local s = if r >= 5 then gold else rose
		return s[1], s[2]
	end, function(r, c)
		return if r <= 2 then outAt(r, c) * 0.2 + Vector3.yAxis elseif r >= 5 then outAt(r, c) * 0.1 - Vector3.yAxis else outAt(r, c)
	end)
	return mesh.done()
end

--------------------------------------------------------------------------------------------------------------------------
-- THE SET'S OWN BELT: the lever belt as it is (MuscleGearFit.belt: same shape, size, lever and place), its leather and metal from
-- the set's picture (the user, 2026-12-25: "Yes, theme them"; art/scripts/make_set_belts_01.py). The leather is a strip laid round
-- each half from the middle of the front to the middle of the back, by the way round the waist, so no body stretches the pattern
-- more at its sides than at its back. The badge says CENTRAL.
local BELT_SPARE = 0.06 -- (the strip goes on this far past both middles)
function MuscleGown.belt(piece: MuscleGear.Piece, frame: Frame, look: GearSkinConfig.Belt): Made
	local P = pointsOf(piece)
	local BINS = 48
	local x, y, z = table.create(#P, 0), table.create(#P, 0), table.create(#P, 0)
	local z0, z1 = math.huge, -math.huge
	for i, p in ipairs(P) do
		local d = p - frame.at
		x[i], y[i], z[i] = d:Dot(frame.outer), d:Dot(frame.down), d:Dot(frame.front)
		z0, z1 = math.min(z0, z[i]), math.max(z1, z[i])
	end
	local middle = (z0 + z1) / 2
	local far = table.create(BINS + 1, 0)
	local top, bottom = math.huge, -math.huge
	local badge = { math.huge, -math.huge, math.huge, -math.huge }
	for f = 1, #piece.faces, 4 do
		local name = piece.colours[piece.faces[f + 3] + 1]
		for k = 0, 2 do
			local i = piece.faces[f + k] + 1
			if name == "Outer" then
				top, bottom = math.min(top, y[i]), math.max(bottom, y[i])
				local bin = math.round(math.atan2(math.abs(x[i]), z[i] - middle) / math.pi * BINS) + 1
				far[bin] = math.max(far[bin], math.sqrt(x[i] ^ 2 + (z[i] - middle) ^ 2))
			elseif name == "Badge" then
				badge[1], badge[2] = math.min(badge[1], x[i]), math.max(badge[2], x[i])
				badge[3], badge[4] = math.min(badge[3], y[i]), math.max(badge[4], y[i])
			end
		end
	end
	-- (how far round the waist each angle is, 0 to 1; an empty bin is as far out as the one before it)
	local way = table.create(BINS + 1, 0)
	for b = 2, BINS + 1 do
		if far[b] == 0 then
			far[b] = far[b - 1]
		end
		if far[b - 1] == 0 then
			far[b - 1] = far[b]
		end
		local step = math.pi / BINS
		local ax, az, bx, bz = far[b - 1], 0, far[b] * math.cos(step), far[b] * math.sin(step)
		way[b] = way[b - 1] + math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end
	local whole = math.max(way[BINS + 1], 0.001)
	-- (just past a middle it goes on the same way, so the motif on the back is whole)
	local function round(a: number): number
		if a < 0 then
			return -round(-a)
		elseif a > math.pi then
			return 2 - round(2 * math.pi - a)
		end
		local q = a / math.pi * BINS
		local b = math.min(math.floor(q), BINS - 1)
		return (way[b + 1] + (way[b + 2] - way[b + 1]) * (q - b)) / whole
	end
	local reads: { { any } } = {}
	for f = 1, #piece.faces, 4 do
		local name = piece.colours[piece.faces[f + 3] + 1]
		local read: { any } = { "At" }
		local spot = look.spots[name]
		if spot then
			for _ = 1, 3 do
				table.insert(read, spot[1])
				table.insert(read, spot[2])
			end
		else
			local first: number?, side = nil, 1
			local angles = {}
			for k = 0, 2 do
				local i = piece.faces[f + k] + 1
				local a = math.atan2(x[i], z[i] - middle)
				if first then -- (all three corners on the same turn)
					a += 2 * math.pi * math.round((first - a) / (2 * math.pi))
				else
					first = a
				end
				angles[k + 1] = a
			end
			if angles[1] + angles[2] + angles[3] < 0 then
				side = -1
			end
			for k = 0, 2 do
				local i = piece.faces[f + k] + 1
				local u, v
				if name == "Badge" then
					-- (read from in front: the wearer's right is the reader's left)
					u, v = inRect(look.badge, (badge[2] - x[i]) / (badge[2] - badge[1]), (y[i] - badge[3]) / (badge[4] - badge[3]))
				else
					u, v = inRect(look.rect, (round(angles[k + 1] * side) + BELT_SPARE) / (1 + 2 * BELT_SPARE), (y[i] - top) / (bottom - top))
				end
				table.insert(read, u)
				table.insert(read, v)
			end
		end
		table.insert(reads, read)
	end
	-- (one colour for the whole of it: the picture has them all)
	local faces = table.clone(piece.faces)
	for f = 4, #faces, 4 do
		faces[f] = 0
	end
	return { piece = { points = piece.points, faces = faces, colours = { "Lava" }, follow = piece.follow }, reads = reads }
end

return MuscleGown
